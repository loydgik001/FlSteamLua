part of 'kernel_service.dart';

class _SteamSignatureCandidate {
  _SteamSignatureCandidate({
    required this.steam,
    required this.source,
    required this.location,
    required this.configuration,
    required this.key,
    required this.files,
    required this.allAvailable,
  });

  final SteamDllTomlInfo steam;
  final KernelTomlChannelSettings source;
  final _SignatureLocation location;
  final String configuration;
  final String key;
  final Map<String, List<int>> files;
  final bool allAvailable;

  SteamSignatureUpdateInfo get info => SteamSignatureUpdateInfo(
    steam: steam,
    repository: source.repository,
    files: files.keys.toList(),
  );
}

class SteamSignatureUpdates extends ChangeNotifier {
  SteamSignatureUpdates._(this._kernel) {
    _observedConfiguration = _configuration;
    _kernel.settings.addListener(_settingsChanged);
  }

  final KernelService _kernel;
  _SteamSignatureCandidate? _candidate;
  Future<void>? _checkWork;
  Future<int>? _updateWork;
  late String _observedConfiguration;
  bool _disposed = false;
  int _generation = 0;

  SteamSignatureUpdateInfo? get updateInfo => _candidate?.info;
  bool get isUpdating => _updateWork != null;

  String get _configuration => jsonEncode([
    _generation,
    _kernel.steamRoot,
    _kernel.installRoot,
    _kernel.paths.root,
    _kernel.settings.get<String>(
      'kernelTomlRepository',
      kernelDefaultTomlRepository,
    ),
    _kernel.settings.get<String>('kernelTomlChannel', 'main'),
    _kernel.settings.get<String>(
      'kernelTomlChannelMode',
      KernelTomlChannelMode.directory.name,
    ),
    _kernel.settings.get<bool>('autoCheckSteamSignatureUpdate', true),
  ]);

  bool _current(String configuration) =>
      !_disposed && _configuration == configuration;

  void _settingsChanged() {
    final configuration = _configuration;
    if (configuration == _observedConfiguration) return;
    _observedConfiguration = configuration;
    _replaceCandidate(null);
  }

  void _replaceCandidate(_SteamSignatureCandidate? candidate) {
    if (_disposed || identical(candidate, _candidate)) return;
    _candidate = candidate;
    notifyListeners();
  }

  void _invalidate() {
    _generation++;
    _observedConfiguration = _configuration;
    _replaceCandidate(null);
  }

  String _versionKey(
    SteamDllTomlInfo steam,
    KernelTomlChannelSettings source,
    _SignatureLocation location,
  ) => sha256
      .convert(
        utf8.encode(
          jsonEncode([
            p.normalize(p.absolute(location.steam)),
            p.normalize(p.absolute(location.install)),
            p.normalize(p.absolute(location.storageRoot)),
            steam.buildId,
            steam.clientSha,
            steam.uiSha,
            source.urlTemplate,
          ]),
        ),
      )
      .toString();

  Future<void> checkForUpdate({TaskContext? context, bool force = false}) {
    if (_disposed ||
        !_kernel.settings.get<bool>('autoCheckSteamSignatureUpdate', true)) {
      return Future.value();
    }
    if (_updateWork case final updating?) return updating.then<void>((_) {});
    return _checkWork ??= _check(context: context, force: force).whenComplete(
      () {
        _checkWork = null;
      },
    );
  }

  Future<void> _check({TaskContext? context, required bool force}) async {
    final configuration = _configuration;
    final location = _kernel._signatureLocation;
    if (location.steam.isEmpty ||
        !p.isAbsolute(location.steam) ||
        !await File(p.join(location.steam, 'steam.exe')).exists()) {
      return;
    }
    final source = _kernel.tomlChannelSettings;
    final steam = await _kernel.detectSteamDllInfo();
    if (!_current(configuration)) return;
    if (steam == null) {
      _replaceCandidate(null);
      return;
    }
    final key = _versionKey(steam, source, location);
    if (_candidate?.key != key) _replaceCandidate(null);
    final missing = await _kernel._missingSignatureFiles(
      location.install,
      steam,
    );
    if (!_current(configuration)) return;
    if (!force &&
        missing.isEmpty &&
        _kernel.settings.get<String>('steamSignatureCheckedVersion', '') ==
            key) {
      var stale = false;
      for (final target in _kernel._signatureTargets(steam, source)) {
        if (await hasOtherSteamSignatureFiles(
          File(p.join(location.install, target.relative)),
        )) {
          stale = true;
          break;
        }
      }
      if (!stale) return;
    }

    final files = <String, List<int>>{};
    var allAvailable = true;
    for (final target in _kernel._signatureTargets(steam, source)) {
      context?.checkCancelled();
      context?.report(
        _kernel._texts.kernelProgressFetchingFile(target.relative),
      );
      final bytes = await _kernel._fetchSignatureBytes(target.uri);
      if (!_current(configuration)) return;
      if (bytes == null) {
        allAvailable = false;
      } else if (!await _matchesLocal(location, target.relative, bytes)) {
        files[target.relative] = bytes;
      }
    }
    context?.checkCancelled();
    if (!_current(configuration)) return;
    if (files.isEmpty) {
      if (allAvailable) {
        await _kernel.settings.set('steamSignatureCheckedVersion', key);
      }
      if (_current(configuration)) _replaceCandidate(null);
      return;
    }
    _replaceCandidate(
      _SteamSignatureCandidate(
        steam: steam,
        source: source,
        location: location,
        configuration: configuration,
        key: key,
        files: Map.unmodifiable(files),
        allAvailable: allAvailable,
      ),
    );
  }

  Future<bool> _matchesLocal(
    _SignatureLocation location,
    String relative,
    List<int> bytes,
  ) async {
    final file = File(p.join(location.install, relative));
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return false;
    if (type != FileSystemEntityType.file) {
      throw FileSystemException(
        'Steam signature is not a regular file',
        file.path,
      );
    }
    return await sha256.bind(file.openRead()).first == sha256.convert(bytes) &&
        !await hasOtherSteamSignatureFiles(file);
  }

  Future<void> refreshLocalState() async {
    final candidate = _candidate;
    if (candidate == null || !_current(candidate.configuration)) return;
    final remaining = <String, List<int>>{};
    for (final entry in candidate.files.entries) {
      if (!await _matchesLocal(candidate.location, entry.key, entry.value)) {
        remaining[entry.key] = entry.value;
      }
    }
    if (!_current(candidate.configuration) ||
        !identical(candidate, _candidate)) {
      return;
    }
    if (remaining.isEmpty) {
      if (candidate.allAvailable) {
        await _kernel.settings.set(
          'steamSignatureCheckedVersion',
          candidate.key,
        );
      }
      if (_current(candidate.configuration) &&
          identical(candidate, _candidate)) {
        _replaceCandidate(null);
      }
    } else if (remaining.length != candidate.files.length) {
      _replaceCandidate(
        _SteamSignatureCandidate(
          steam: candidate.steam,
          source: candidate.source,
          location: candidate.location,
          configuration: candidate.configuration,
          key: candidate.key,
          files: Map.unmodifiable(remaining),
          allAvailable: candidate.allAvailable,
        ),
      );
    }
  }

  Future<int> applyUpdate({TaskContext? context}) {
    if (_updateWork case final updating?) return updating;
    _updateWork = _apply(context).whenComplete(() {
      _updateWork = null;
      if (!_disposed) notifyListeners();
    });
    if (!_disposed) notifyListeners();
    return _updateWork!;
  }

  Future<int> _apply(TaskContext? context) async {
    await _checkWork;
    final candidate = _candidate;
    if (candidate == null) {
      throw StateError(_kernel._texts.steamSignatureUpdateChanged);
    }
    await ResourceCoordinator.shared.run(
      [
        ..._kernel._signatureResources(candidate.location, [
          for (final relative in candidate.files.keys)
            p.dirname(p.join(candidate.location.install, relative)),
        ]),
        ResourceAccess.read(
          ResourceScope.file(
            p.join(candidate.location.steam, 'steamclient64.dll'),
          ),
        ),
        ResourceAccess.read(
          ResourceScope.file(p.join(candidate.location.steam, 'SteamUI.dll')),
        ),
      ],
      () async {
        if (!_current(candidate.configuration)) {
          throw StateError(_kernel._texts.steamSignatureUpdateChanged);
        }
        await _kernel._requireStoppedSteam();
        final steam = await _kernel.detectSteamDllInfo();
        if (steam == null ||
            _versionKey(steam, candidate.source, candidate.location) !=
                candidate.key) {
          _replaceCandidate(null);
          throw StateError(_kernel._texts.steamSignatureUpdateChanged);
        }
        for (final entry in candidate.files.entries) {
          context?.checkCancelled();
          _kernel._checkSignatureLocation(candidate.location);
          if (!_current(candidate.configuration)) {
            throw StateError(_kernel._texts.steamSignatureUpdateChanged);
          }
          final file = File(p.join(candidate.location.install, entry.key));
          context?.report(_kernel._texts.kernelProgressFetchingFile(entry.key));
          await writeSteamSignatureFile(file, entry.value);
        }
      },
    );
    await refreshLocalState();
    final count = candidate.files.length;
    context?.setResultSummary(_kernel._texts.steamSignaturesUpdated(count));
    return count;
  }

  @override
  void dispose() {
    _disposed = true;
    _kernel.settings.removeListener(_settingsChanged);
    _candidate = null;
    super.dispose();
  }
}
