// Dart adaptation of Fluent-Steam-Lua kernel management (zlib).
// Copyright (c) 2024 SteamLuaManager. See assets/licenses/Fluent-Steam-Lua-zlib.txt.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../core/app_paths.dart';
import '../../core/download_manager.dart';
import '../../core/path_links.dart';
import '../../core/release_repository.dart';
import '../../core/resource_coordinator.dart';
import '../library/lua_resources.dart';
import '../../core/settings_store.dart';
import '../../core/steam_process_actions.dart';
import '../../core/task_center.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../content_sources/content_models.dart';
import '../network/network_preferences.dart';
import '../family_sharing/family_sharing_controller.dart';
import 'kernel_models.dart';
import 'kernel_config.dart';
import 'kernel_install_paths.dart';
import 'local_toml_builder.dart';
import 'steam_signature_files.dart';

export 'kernel_models.dart';

part 'kernel_recovery.dart';
part 'kernel_purification.dart';
part 'steam_signature_updates.dart';

typedef KernelFileWriter = Future<void> Function(File file, List<int> bytes);

typedef ManifestCodeSourceProvider = List<ContentSourceDefinition> Function();

typedef ManifestRequestCodeResolver = Future<String?> Function({
  required String sourceId,
  required int appId,
  required int depotId,
  required String gid,
});

typedef LocalTomlBuilderRunner = Future<LocalTomlBuildReport> Function({
  required String steamPath,
  String? configRoot,
  void Function(LocalTomlBuildEvent event)? onEvent,
});

typedef _SignatureLocation = ({
  String steam,
  String install,
  String storageRoot,
});

const kernelManifestProxyBase = 'http://127.0.0.1:47831/manifest';

const _manifestLuaSource = r'''-- Managed by FlSteamLua.
function fetch_manifest_code_ex(app_id, depot_id, gid)
  local gid_text = string.format("%u", gid)
  local url = "http://127.0.0.1:47831/manifest/"
    .. tostring(app_id) .. "/"
    .. tostring(depot_id) .. "/"
    .. gid_text
  local body, status = http_get(url)
  if status == 200 and body then
    local code = string.match(body, "^%s*(%d+)%s*$")
    if code then
      return code
    end
  end
  return nil
end
''';

const kernelManifestProviders = <String, String>{
  '20770407': '20770407',
  'opensteamtool': 'OpenSteamTool',
  'steamrun': 'SteamRun',
  'wudrm': 'Wudrm',
  'SDM': 'SDM (993499094)',
  'manifestdex': 'ManifestDeX',
};

const _installNames = {
  'opensteamtool.dll': 'OpenSteamTool.dll',
  'xinput1_4.dll': 'xinput1_4.dll',
  'dwmapi.dll': 'dwmapi.dll',
  'version.dll': 'version.dll',
  'dwmapi.dll.disabled': 'dwmapi.dll.disabled',
  'version.dll.disabled': 'version.dll.disabled',
};

const _tomlTargets = [
  ('pattern', 'steamclient'),
  ('pattern', 'steamui'),
  ('ipc', 'steamclient'),
];
const _foreignKernelFiles = {
  'wsock32.dll': 'KeySteamTool / MoeGhost',
  'hid.dll': 'SteamTools',
  'zlib1.dll': 'SteamTools',
  'user32.dll': 'TB/BIAO',
  'midimap.dll': 'TB/BIAO',
  'winmm.dll': 'TB/BIAO',
  'CaigamerQ.dll': 'TB/BIAO',
  'bin/winmm.dll': 'TB/BIAO',
};
const _suffixes = ['', '.disabled', '.off'];
const _maxPackageBytes = 200 * 1024 * 1024;
const _maxUncompressedBytes = 512 * 1024 * 1024;
const _legacyVersionHashes = {
  '115ec256c7c5b066926015a24120cf6e7d9e5a7a5b87441817c2de11cc3f9fec': 'v1.2.0',
  '494bc762351b4dc80ca2f36cc005fc89b976f24e6e77c12945229e3e05502e93': 'v1.3.0',
  '8d4cb44bc57565e8183b9dab72eda873305c4257e080e29d57bbfda4cc755585': 'v1.3.1',
  '6daeef8b0a085c22ca43a6efeceee1f8547c3044573c394ec7cd4945fba13430': 'v1.3.2',
  'a1c4ffc819d96d9c397d132cb718aa7d7d44651375845e4bb9258499e643857d': 'v1.4.0',
  '550f9edfede4a4403f7aefdd5c4a40fdd92be22135443857fd997b415d7ced1e': 'v1.4.1',
  '962f5c7700a0ddde46cd419763ed15f95baf5a4a93525559f7bb6453aa1b1aac': 'v1.4.2',
  'd578da0170d18cd8f7cdee36a617a80147bddc8945701e3d5d1f11315d7e36fd': 'v1.4.3',
  '9113dce46b7a807e30abc018ee8469f188c51e2d277279c2f15427efc2f52226': 'v1.4.4',
  '5ec8351d5949c10c97210759efb5d618741d8414d67ff650e328d036e352c10c': 'v1.4.5',
  'cd7266e06d7416d3b02335386c54b909df68e2e0605941f70bb21ed392ee639f': 'v1.4.6',
  '9a2c459ad5124eeb48e4a1c7ac9808e5fad6eda54f7df8ad4b2e4465818f50f7':
      'v1.4.6-fix',
  '09d26118c7cf796cf37562c4cb965d1b213f5866c02ca04fe0fafc4c2f22b0bc': 'v1.4.7',
};

Future<void> _writeFile(File file, List<int> bytes) async {
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes, flush: true);
}

Future<bool> _steamRunning() async {
  if (!Platform.isWindows) return false;
  final result = await Process.run('tasklist', [
    '/FI',
    'IMAGENAME eq steam.exe',
    '/FO',
    'CSV',
    '/NH',
  ]);
  if (result.exitCode != 0) {
    throw ProcessException(
      'tasklist',
      const [],
      '${result.stderr}',
      result.exitCode,
    );
  }
  return '${result.stdout}'.toLowerCase().contains('"steam.exe"');
}

Future<Map<String, List<int>>> _decodePackageAsync(List<int> bytes) =>
    Isolate.run(() => _decodePackage(bytes));

Map<String, List<int>> _decodePackage(List<int> bytes) {
  if (bytes.length > _maxPackageBytes) {
    throw const FormatException('Kernel ZIP exceeds 200 MB');
  }
  final archive = ZipDecoder().decodeBytes(bytes, verify: true);
  final result = <String, List<int>>{};
  var total = 0;
  for (final entry in archive.files) {
    final normalized = entry.name.replaceAll('\\', '/');
    final segments = normalized.split('/');
    if (normalized.startsWith('/') ||
        normalized.contains(':') ||
        segments.contains('..') ||
        entry.isSymbolicLink) {
      throw FormatException('Unsafe kernel ZIP entry: ${entry.name}');
    }
    if (!entry.isFile) continue;
    total += entry.size;
    if (total > _maxUncompressedBytes) {
      throw const FormatException('Uncompressed kernel ZIP exceeds 512 MB');
    }
    final name = _installNames[segments.last.toLowerCase()];
    if (name == null) continue;
    if (result.containsKey(name)) {
      throw FormatException('Duplicate kernel DLL in ZIP: $name');
    }
    final contents = entry.content;
    if (contents.isEmpty) throw FormatException('Empty kernel DLL: $name');
    result[name] = contents;
  }
  if (result.isEmpty) {
    throw const FormatException('ZIP contains no supported kernel DLLs');
  }
  return result;
}

class KernelService extends ChangeNotifier {
  KernelService({
    required this.paths,
    required this.settings,
    http.Client? client,
    Future<bool> Function()? isSteamRunning,
    KernelFileWriter? fileWriter,
    ManifestCodeSourceProvider? manifestCodeSources,
    ManifestRequestCodeResolver? resolveManifestRequestCode,
    LocalTomlBuilderRunner? localTomlBuilderRunner,
    String? dedicatedRoot,
    this.createDedicatedShortcut,
    this.removeDedicatedShortcut,
  }) : _client = client ?? NetworkHttpClient(settings: settings),
       _ownsClient = client == null,
       _isSteamRunning = isSteamRunning ?? _steamRunning,
       _fileWriter = fileWriter ?? _writeFile,
       _dedicatedRoot = dedicatedRoot == null
           ? null
           : p.normalize(p.absolute(dedicatedRoot)),
       _manifestCodeSources = manifestCodeSources ?? _noManifestCodeSources,
       _resolveManifestRequestCode =
           resolveManifestRequestCode ?? _noManifestRequestCode,
       _localTomlBuilderRunner = localTomlBuilderRunner ?? buildLocalSteamTomls;

  final AppPaths paths;
  final SettingsStore settings;
  final http.Client _client;
  final bool _ownsClient;
  late final DownloadManager _downloads = DownloadManager(_client);
  final Future<bool> Function() _isSteamRunning;
  final KernelFileWriter _fileWriter;
  final String? _dedicatedRoot;
  final Future<String> Function()? createDedicatedShortcut;
  final Future<void> Function()? removeDedicatedShortcut;
  final ManifestCodeSourceProvider _manifestCodeSources;
  final ManifestRequestCodeResolver _resolveManifestRequestCode;
  final LocalTomlBuilderRunner _localTomlBuilderRunner;
  final List<KernelPackage> _packages = [];
  final List<String> _warnings = [];
  List<KernelBackup> _backups = [];
  KernelInstallation _installed = const KernelInstallation();
  KernelUpdateInfo? _updateInfo;
  SteamSignatureUpdates? _signatureUpdates;
  SteamSignatureUpdates get signatureUpdates =>
      _signatureUpdates ??= SteamSignatureUpdates._(this);
  Map<String, KernelResidualItem> _lastResidualItems = {};
  String? _lastResidualRoot;
  String? _activePackageId;
  KernelRepositoryInfo? _repositoryInfo;
  HttpServer? _manifestProxyServer;
  int _configurationRevision = 0;
  final _familySharing = <String, FamilySharingController>{};

  String get steamRoot => settings.steamPath;
  AppLocalizations get _texts => localizationsFor(settings.language);
  String get dedicatedRoot =>
      _dedicatedRoot ?? defaultDedicatedKernelRoot(paths);
  KernelInstallMode get installMode => kernelInstallModeOf(settings);
  String get installRoot => installMode == KernelInstallMode.dedicatedDirectory
      ? dedicatedRoot
      : steamRoot;
  int get configurationRevision => _configurationRevision;

  FamilySharingController get familySharing {
    final root = installRoot.isEmpty
        ? ''
        : p.normalize(p.absolute(installRoot));
    final key = Platform.isWindows ? root.toLowerCase() : root;
    return _familySharing.putIfAbsent(
      key,
      () => FamilySharingController(
        root: key,
        read: () => _readFamilyShareSettings(root),
        save: (value) => _saveFamilyShareSettings(root, value),
      ),
    );
  }

  Future<void> flushFamilySharing() async {
    await Future.wait(
      _familySharing.values.map((controller) => controller.flush()),
    );
  }

  static List<ContentSourceDefinition> _noManifestCodeSources() => const [];

  static Future<String?> _noManifestRequestCode({
    required String sourceId,
    required int appId,
    required int depotId,
    required String gid,
  }) async => null;

  List<KernelPackage> get packages => List.unmodifiable(_packages);
  List<String> get warnings => List.unmodifiable(_warnings);
  List<KernelBackup> get backups => List.unmodifiable(_backups);
  int get backupRetentionCount {
    final value = settings.get<int>('kernelBackupRetentionCount', 10);
    return value >= 1 && value <= 100 ? value : 10;
  }

  Future<void> setBackupRetentionCount(int value) async {
    if (value < 1 || value > 100) {
      throw RangeError.range(value, 1, 100, 'backupRetentionCount');
    }
    await settings.set('kernelBackupRetentionCount', value);
    notifyListeners();
  }

  Future<int> pruneBackups() => _exclusive(() async {
    try {
      return await _pruneBackups();
    } finally {
      notifyListeners();
    }
  });

  Future<void> deleteBackup(String id) => _exclusive(() async {
    _backups = await _readBackups();
    final backup = _backups.where((backup) => backup.id == id).firstOrNull;
    if (backup == null) throw ArgumentError.value(id, 'id', 'Unknown backup');
    await _deleteBackupDirectory(backup);
    _backups.remove(backup);
    notifyListeners();
  });
  KernelInstallation get installed => _installed;
  bool get supportsFamilySharing {
    final installation = installed;
    final version = installation.version;
    return installation.installed &&
        version != null &&
        _compareVersions(version, familyShareMinimumKernelVersion) >= 0;
  }

  KernelUpdateInfo? get updateInfo => _updateInfo;
  String? get activePackageId => _activePackageId;
  KernelRepositoryInfo? get repositoryInfo => _repositoryInfo;
  List<ContentSourceDefinition> get manifestCodeSources =>
      _manifestCodeSources();
  KernelSourceMode get sourceMode {
    final value = settings.get<String>(
      'kernelSourceMode',
      KernelSourceMode.repository.name,
    );
    return KernelSourceMode.values
            .where((mode) => mode.name == value)
            .firstOrNull ??
        KernelSourceMode.repository;
  }

  String get repositorySlug {
    final value = settings.get<String>(
      'kernelRepository',
      kernelDefaultRepository,
    );
    return ReleaseRepository.parse(value).value;
  }

  Future<String> createDedicatedLaunchShortcut() {
    if (installMode != KernelInstallMode.dedicatedDirectory) {
      throw StateError('Select the FlSteamLua directory installation first');
    }
    final create = createDedicatedShortcut;
    if (create == null) {
      throw StateError('Dedicated launch shortcuts are unavailable');
    }
    return create();
  }

  List<KernelPackage> get visiblePackages =>
      sourceMode == KernelSourceMode.local
      ? _packages
            .where((package) => package.source == KernelSource.local)
            .toList()
      : _packages;

  Future<void> setSourceMode(KernelSourceMode mode) async {
    await settings.set('kernelSourceMode', mode.name);
    _updateInfo = null;
    notifyListeners();
  }

  Future<void> setRepository(String value) async {
    await settings.set(
      'kernelRepository',
      ReleaseRepository.parse(value).value,
    );
    _repositoryInfo = null;
    _updateInfo = null;
    notifyListeners();
  }

  String get repositoryRoot => paths.file('kernel-packages');
  String get _packagesDir => p.join(repositoryRoot, 'packages');
  String get _backupDir => p.join(repositoryRoot, 'backup');
  String get backupDirectory => _backupDir;
  void _notifyRecoveryChanged() {
    _configurationRevision++;
    notifyListeners();
  }

  File get _stateFile => File(p.join(repositoryRoot, 'state.json'));
  bool isCached(KernelPackage package) =>
      File(_zipPath(package.id)).existsSync();

  String _key(String id) =>
      sha256.convert(utf8.encode(id)).toString().substring(0, 24);
  String _zipPath(String id) => p.join(_packagesDir, '${_key(id)}.zip');
  String _metaPath(String id) => p.join(_packagesDir, '${_key(id)}.json');

  String _residualId(String fullPath) => sha256
      .convert(utf8.encode(p.normalize(fullPath).toLowerCase()))
      .toString()
      .substring(0, 16);

  bool _isUnderRoot(String path, String root) {
    final full = p.normalize(p.absolute(path));
    final base = p.normalize(p.absolute(root));
    final comparableFull = Platform.isWindows ? full.toLowerCase() : full;
    final comparableBase = Platform.isWindows ? base.toLowerCase() : base;
    return comparableFull.startsWith('$comparableBase${p.separator}');
  }

  Future<(int, int)> _measureResidual(
    String path, {
    required bool directory,
  }) async {
    if (!directory) {
      final file = File(path);
      return (await file.length(), 1);
    }
    var bytes = 0;
    var files = 0;
    try {
      await for (final entity in Directory(
        path,
      ).list(recursive: true, followLinks: false)) {
        if (entity is File) {
          files++;
          try {
            bytes += await entity.length();
          } catch (_) {}
        }
      }
    } catch (_) {
      return (bytes, files);
    }
    return (bytes, files);
  }

  Future<void> _rejectDirectoryLinks(String path) async {
    await for (final entity in Directory(
      path,
    ).list(recursive: true, followLinks: false)) {
      final type = await FileSystemEntity.type(entity.path, followLinks: false);
      if (type == FileSystemEntityType.link) {
        throw FileSystemException(
          'Residual directory contains a link',
          entity.path,
        );
      }
    }
  }

  Future<void> _copyResidualDirectory(String source, String target) async {
    await Directory(target).create(recursive: true);
    await for (final entity in Directory(source).list(followLinks: false)) {
      final name = p.basename(entity.path);
      final destination = p.join(target, name);
      final type = await FileSystemEntity.type(entity.path, followLinks: false);
      switch (type) {
        case FileSystemEntityType.file:
          await File(entity.path).copy(destination);
        case FileSystemEntityType.directory:
          await _copyResidualDirectory(entity.path, destination);
        case FileSystemEntityType.link:
          throw FileSystemException(
            'Residual directory contains a link',
            entity.path,
          );
        default:
          break;
      }
    }
  }

  Future<void> setInstallMode(KernelInstallMode mode, {TaskContext? context}) =>
      _exclusive(() async {
        final steam = await _requireStoppedSteam();
        final current = installMode;
        if (current == mode) return;
        final from = current == KernelInstallMode.dedicatedDirectory
            ? dedicatedRoot
            : steam;
        final to = mode == KernelInstallMode.dedicatedDirectory
            ? dedicatedRoot
            : steam;
        if (p.equals(to, from) ||
            _isUnderRoot(to, from) ||
            _isUnderRoot(from, to)) {
          throw FileSystemException('Installation roots overlap', to);
        }
        final migratedConfig = await _kernelConfigForMigration(
          from,
          targetMode: mode,
        );
        const extraFiles = {
          'opensteamtool.toml',
          'opensteamtool.toml.bak',
          'cloud_redirect.dll',
          'cloud_redirect.dll.bak',
          'cloud_redirect.log',
          'OpenSteamTool.dll.bak',
          'xinput1_4.dll.bak',
          'dwmapi.dll.bak',
          'version.dll.bak',
          'bin/dwmapi.dll.bak',
          'bin/version.dll.bak',
        };
        const directories = ['opensteamtool', 'cloud_redirect'];
        final files = {
          ...await _existingManaged(from),
          for (final name in extraFiles)
            if (await File(p.join(from, name)).exists()) name,
        }.toList()..sort();
        final directoryNames = <String>[];
        for (final name in directories) {
          if (await Directory(p.join(from, name)).exists()) {
            directoryNames.add(name);
          }
        }

        await Directory(to).create(recursive: true);
        final replacementNames = {
          ...files,
          ...directoryNames,
          'opensteamtool.toml',
        };
        final migrationBackup = await _backupMigrationTarget(
          to,
          replacementNames,
          context: context,
        );
        Directory? stagedSource;
        final movedFiles = <String>[];
        final movedDirectories = <String>[];
        try {
          context?.report(_texts.kernelProgressMigratingFiles);
          for (final name in files) {
            context?.checkCancelled();
            final source = File(p.join(from, name));
            final target = File(p.join(to, name));
            await target.parent.create(recursive: true);
            final type = await FileSystemEntity.type(
              target.path,
              followLinks: false,
            );
            if (type == FileSystemEntityType.directory) {
              await Directory(target.path).delete(recursive: true);
            } else if (type != FileSystemEntityType.notFound) {
              await target.delete();
            }
            await source.copy(target.path);
            if (await source.length() != await target.length()) {
              throw FileSystemException('Kernel file copy did not match', name);
            }
          }
          for (final name in directoryNames) {
            context?.checkCancelled();
            final source = Directory(p.join(from, name));
            final target = Directory(p.join(to, name));
            await _rejectDirectoryLinks(source.path);
            final type = await FileSystemEntity.type(
              target.path,
              followLinks: false,
            );
            if (type == FileSystemEntityType.file) {
              await File(target.path).delete();
            } else if (type == FileSystemEntityType.directory) {
              await target.delete(recursive: true);
            } else if (type == FileSystemEntityType.link) {
              throw FileSystemException(
                'Target installation path is a link',
                target.path,
              );
            }
            await _copyResidualDirectory(source.path, target.path);
            if (await _measureResidual(source.path, directory: true) !=
                await _measureResidual(target.path, directory: true)) {
              throw FileSystemException(
                'Kernel directory copy did not match',
                name,
              );
            }
          }
          final config = File(p.join(to, 'opensteamtool.toml'));
          if (await Directory(config.path).exists()) {
            await Directory(config.path).delete(recursive: true);
          }
          await _atomicBytes(config, utf8.encode(migratedConfig));
          context?.checkCancelled();
          if (files.isNotEmpty || directoryNames.isNotEmpty) {
            stagedSource = await Directory(from)
                .createTemp('.flsteamlua-install-mode-');
          }
          for (final name in files) {
            context?.checkCancelled();
            final staged = File(p.join(stagedSource!.path, name));
            await staged.parent.create(recursive: true);
            await File(p.join(from, name)).rename(staged.path);
            movedFiles.add(name);
          }
          for (final name in directoryNames) {
            context?.checkCancelled();
            await Directory(p.join(from, name))
                .rename(p.join(stagedSource!.path, name));
            movedDirectories.add(name);
          }
          context?.checkCancelled();
          await settings.set('kernelInstallMode', mode.name);
        } catch (_) {
          if (stagedSource != null) {
            for (final name in movedDirectories.reversed) {
              await Directory(p.join(stagedSource.path, name))
                  .rename(p.join(from, name));
            }
            for (final name in movedFiles.reversed) {
              await File(p.join(stagedSource.path, name))
                  .rename(p.join(from, name));
            }
            await stagedSource.delete(recursive: true);
          }
          await _restoreMigrationTarget(to, replacementNames, migrationBackup);
          rethrow;
        }

        if (stagedSource != null) {
          await stagedSource.delete(recursive: true);
        }
        if (mode == KernelInstallMode.steamDirectory) {
          await removeDedicatedShortcut?.call();
          final launchConfig = File(p.join(dedicatedRoot, 'launch.ini'));
          if (await launchConfig.exists()) await launchConfig.delete();
        }
        await _detectInstalled();
        notifyListeners();
      });

  Future<String?> _backupMigrationTarget(
    String targetRoot,
    Set<String> names, {
    TaskContext? context,
  }) async {
    final conflicts = <String>[];
    for (final name in names.toList()..sort()) {
      final type = await FileSystemEntity.type(
        p.join(targetRoot, name),
        followLinks: false,
      );
      if (type != FileSystemEntityType.notFound) conflicts.add(name);
    }
    if (conflicts.isEmpty) return null;
    final root = paths.file(
      p.join(
        'backups',
        'kernel-install-mode',
        '${DateTime.now().microsecondsSinceEpoch}',
      ),
    );
    await Directory(root).create(recursive: true);
    for (final name in conflicts) {
      context?.report(_texts.kernelProgressBackingUpInactiveData);
      final sourcePath = p.join(targetRoot, name);
      final backupPath = p.join(root, name);
      final type = await FileSystemEntity.type(sourcePath, followLinks: false);
      switch (type) {
        case FileSystemEntityType.file:
          await File(backupPath).parent.create(recursive: true);
          await File(sourcePath).copy(backupPath);
        case FileSystemEntityType.directory:
          await _rejectDirectoryLinks(sourcePath);
          await _copyResidualDirectory(sourcePath, backupPath);
        case FileSystemEntityType.link:
          throw FileSystemException(
            'Inactive installation path is a link',
            sourcePath,
          );
        default:
          break;
      }
    }
    await _atomicJson(File(p.join(root, 'migration.json')), {
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'targetRoot': targetRoot,
      'items': conflicts,
    });
    await _writeRecoveryManifest(
      root,
      targetRoot,
      KernelRecoveryKind.installation,
      await _recoveryItems(root, conflicts),
    );
    return root;
  }

  Future<void> _restoreMigrationTarget(
    String targetRoot,
    Set<String> names,
    String? backupRoot,
  ) async {
    for (final name in names.toList()..sort()) {
      final targetPath = p.join(targetRoot, name);
      final targetType = await FileSystemEntity.type(
        targetPath,
        followLinks: false,
      );
      if (targetType == FileSystemEntityType.directory) {
        await Directory(targetPath).delete(recursive: true);
      } else if (targetType == FileSystemEntityType.file) {
        await File(targetPath).delete();
      } else if (targetType == FileSystemEntityType.link) {
        await Link(targetPath).delete();
      }
      if (backupRoot == null) continue;
      final sourcePath = p.join(backupRoot, name);
      final sourceType = await FileSystemEntity.type(
        sourcePath,
        followLinks: false,
      );
      switch (sourceType) {
        case FileSystemEntityType.file:
          final target = File(targetPath);
          await target.parent.create(recursive: true);
          await File(sourcePath).copy(target.path);
        case FileSystemEntityType.directory:
          await _copyResidualDirectory(sourcePath, targetPath);
        case FileSystemEntityType.link:
          throw FileSystemException(
            'Installation backup unexpectedly contains a link',
            sourcePath,
          );
        default:
          break;
      }
    }
  }

  Future<String> _kernelConfigForMigration(
    String root, {
    required KernelInstallMode targetMode,
  }) async {
    final config = KernelConfig(root);
    final bytes = await config.file.exists()
        ? await config.file.readAsBytes()
        : <int>[];
    final hasBom =
        bytes.length >= 3 &&
        bytes[0] == 0xef &&
        bytes[1] == 0xbb &&
        bytes[2] == 0xbf;
    final original = '${hasBom ? '\uFEFF' : ''}${utf8.decode(bytes)}';
    final document = KernelConfig.decode(original);
    final luaTable = document['lua'];
    final raw = luaTable is Map ? luaTable['paths'] : null;
    if (raw != null && raw is! List) {
      throw const FormatException(
        'lua.paths must be an array of non-empty paths',
      );
    }
    final paths = <String>[];
    for (final value in raw is List ? raw : const []) {
      if (value is! String || value.trim().isEmpty) {
        throw const FormatException(
          'lua.paths must be an array of non-empty paths',
        );
      }
      final normalized = p.normalize(
        p.isAbsolute(value) ? value : p.join(root, value),
      );
      if (!paths.any((path) => p.equals(path, normalized))) {
        paths.add(normalized);
      }
    }
    final implicit = p.normalize(p.join(root, 'config', 'lua'));
    if (!paths.any((path) => p.equals(path, implicit))) {
      paths.add(implicit);
    }
    var updated = KernelConfig.updateText(original, 'lua', {'paths': paths});
    final cloudTable = document['cloud'];
    final library = cloudTable is Map ? cloudTable['library'] : null;
    if (library is String && library.trim().isNotEmpty) {
      final resolved = p.normalize(
        p.isAbsolute(library) ? library : p.join(root, library),
      );
      if (p.equals(p.dirname(resolved), root) || _isUnderRoot(resolved, root)) {
        updated = KernelConfig.updateText(updated, 'cloud', {
          'library': p.relative(resolved, from: root),
        });
      }
    }
    return KernelConfig.updateText(updated, 'diversion', {
      'enabled': targetMode == KernelInstallMode.dedicatedDirectory,
    });
  }

  Future<void> refreshInstallation() async {
    await _detectInstalled();
    notifyListeners();
  }

  Future<void> loadLocal() async {
    await Directory(_packagesDir).create(recursive: true);
    await Directory(_backupDir).create(recursive: true);
    _warnings.clear();
    _packages.clear();
    await for (final entity in Directory(_packagesDir).list()) {
      if (entity is! File || p.extension(entity.path) != '.json') continue;
      try {
        final json =
            jsonDecode(await entity.readAsString()) as Map<String, dynamic>;
        final id = json['id'] as String;
        if (entity.path != _metaPath(id)) {
          throw const FormatException(
            'Metadata filename does not match package ID',
          );
        }
        _packages.add(
          KernelPackage.fromJson(
            json,
            zipPath: await File(_zipPath(id)).exists() ? _zipPath(id) : null,
          ),
        );
      } catch (error) {
        _warnings.add('${p.basename(entity.path)}: $error');
      }
    }
    _activePackageId = null;
    if (await _stateFile.exists()) {
      try {
        final state =
            jsonDecode(await _stateFile.readAsString()) as Map<String, dynamic>;
        _activePackageId = state['activeId'] as String?;
      } catch (error) {
        _warnings.add('state.json: $error');
      }
    }
    _backups = await _readBackups();
    await _detectInstalled();
    _sortPackages();
    notifyListeners();
  }

  Future<List<KernelPackage>> refresh({TaskContext? context}) async {
    await loadLocal();
    if (sourceMode == KernelSourceMode.local) {
      _repositoryInfo = null;
      notifyListeners();
      return visiblePackages;
    }
    context?.checkCancelled();
    final slug = repositorySlug;
    final source = ReleaseRepository.parse(slug);
    context?.report(_texts.kernelProgressFetchingRepository(slug));
    try {
      if (source.host == RepositoryHost.gitee) {
        try {
          await _refreshGiteePage(source, slug, context: context);
          notifyListeners();
          return packages;
        } catch (_) {}
      }
      final repositoryResponse = await _client
          .get(source.api(), headers: source.headers)
          .timeout(const Duration(seconds: 30));
      if (repositoryResponse.statusCode != 200) {
        throw HttpException('Repository HTTP ${repositoryResponse.statusCode}');
      }
      final repository = jsonDecode(utf8.decode(repositoryResponse.bodyBytes));
      if (repository is! Map<String, dynamic>) {
        throw const FormatException('Invalid repository metadata');
      }
      _repositoryInfo = KernelRepositoryInfo(
        slug: slug,
        fork: repository['fork'] == true,
        defaultBranch: repository['default_branch'] as String? ?? 'main',
        archived: repository['archived'] == true,
        parent: (repository['parent'] as Map?)?['full_name'] as String?,
        pushedAt: DateTime.tryParse(repository['pushed_at'] as String? ?? ''),
      );
      final uri = source.releases();
      final response = await _client
          .get(uri, headers: source.headers)
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw HttpException(
          'Repository releases HTTP ${response.statusCode}',
          uri: uri,
        );
      }
      final releases = jsonDecode(utf8.decode(response.bodyBytes));
      if (releases is! List) {
        throw const FormatException('Invalid release list');
      }
      _packages.removeWhere(
        (package) =>
            package.source == KernelSource.official &&
            package.repository != null &&
            package.repository != slug,
      );
      for (final item in releases) {
        context?.checkCancelled();
        if (item is! Map<String, dynamic> || item['draft'] == true) continue;
        final tag = item['tag_name'];
        if (tag is! String || tag.isEmpty) continue;
        final id = '${source.webUrl}@$tag';
        if (_packages.any(
          (package) =>
              package.source == KernelSource.official &&
              package.repository == slug &&
              package.version == tag,
        )) {
          continue;
        }
        final assets = item['assets'];
        if (assets is! List) continue;
        Map<String, dynamic>? zip;
        for (final asset in assets) {
          if (asset is! Map<String, dynamic>) continue;
          final name = asset['name'];
          if (name is String &&
              name.contains('-Release') &&
              name.toLowerCase().endsWith('.zip') &&
              _isReleaseZip(asset, source)) {
            zip = asset;
            break;
          }
        }
        if (zip == null) {
          for (final asset in assets) {
            if (asset is! Map<String, dynamic>) continue;
            if (_isReleaseZip(asset, source)) {
              zip = asset;
              break;
            }
          }
        }
        if (zip == null || zip['browser_download_url'] is! String) continue;
        final digest = zip['digest'];
        _packages.add(
          KernelPackage(
            id: id,
            version: tag,
            displayName: tag,
            source: KernelSource.official,
            repository: slug,
            releaseNotes: item['body'] as String? ?? '',
            downloadUrl: zip['browser_download_url'] as String,
            releaseUrl: source.releasePage(tag).toString(),
            sizeBytes: (zip['size'] as num?)?.toInt() ?? 0,
            publishedAt: DateTime.tryParse(
              (source.host == RepositoryHost.gitee
                          ? item['created_at']
                          : item['published_at'])
                      as String? ??
                  '',
            ),
            sha256Digest: digest is String && digest.startsWith('sha256:')
                ? digest.substring(7)
                : null,
          ),
        );
      }
      _sortPackages();
    } on TaskCancelled {
      rethrow;
    } catch (error) {
      _warnings.add('Repository releases unavailable: $error');
    }
    notifyListeners();
    return packages;
  }

  Future<void> _refreshGiteePage(
    ReleaseRepository source,
    String slug, {
    TaskContext? context,
  }) async {
    final response = await _client
        .get(
          source.releasesPage,
          headers: const {'User-Agent': 'FlSteamLua', 'Accept': 'text/html'},
        )
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw HttpException(
        'Repository ${response.statusCode}',
        uri: source.releasesPage,
      );
    }
    final document = html.parse(utf8.decode(response.bodyBytes));
    final releases = document.querySelectorAll('.release-tag-item');
    if (releases.isEmpty &&
        document.querySelector('.releases-layout') == null) {
      throw const FormatException('Invalid Gitee release page');
    }
    _repositoryInfo = KernelRepositoryInfo(
      slug: slug,
      fork: slug == kernelCommunityRepository,
      defaultBranch: 'main',
      archived: slug == kernelArchivedOfficialRepository,
      parent: slug == kernelCommunityRepository
          ? kernelArchivedOfficialRepository
          : null,
    );
    _packages.removeWhere(
      (package) =>
          package.source == KernelSource.official &&
          package.repository != null &&
          package.repository != slug,
    );
    for (final release in releases) {
      context?.checkCancelled();
      final tag = release.attributes['data-tag'];
      if (tag == null || tag.isEmpty) continue;
      final links = release.querySelectorAll(
        '.releases-download-list .item a[href]',
      );
      Uri? zipUrl;
      String? zipName;
      for (final link in links) {
        final href = link.attributes['href'];
        final name = link.text.trim();
        final lower = name.toLowerCase();
        if (href == null ||
            !lower.endsWith('.zip') ||
            lower.contains('source')) {
          continue;
        }
        final parsed = Uri.tryParse(href);
        final uri = parsed == null ? null : source.webUrl.resolveUri(parsed);
        if (uri == null || !source.ownsReleaseAsset(uri)) continue;
        if (zipUrl == null || lower.contains('-release')) {
          zipUrl = uri;
          zipName = name;
        }
        if (lower.contains('-release')) break;
      }
      if (zipUrl == null || zipName == null) continue;
      final id = '${source.webUrl}@$tag';
      if (_packages.any(
        (package) =>
            package.source == KernelSource.official &&
            package.repository == slug &&
            package.version == tag,
      )) {
        continue;
      }
      _packages.add(
        KernelPackage(
          id: id,
          version: tag,
          displayName: tag,
          source: KernelSource.official,
          repository: slug,
          releaseNotes: release.querySelector('textarea')?.text.trim() ?? '',
          downloadUrl: zipUrl.toString(),
          releaseUrl: source.releasePage(tag).toString(),
        ),
      );
    }
    _sortPackages();
  }

  Future<KernelUpdateInfo?> checkForUpdate({TaskContext? context}) async {
    if (sourceMode == KernelSourceMode.local) {
      _updateInfo = null;
      notifyListeners();
      return null;
    }
    await refresh(context: context);
    final warning = _warnings
        .where(
          (warning) => warning.startsWith('Repository releases unavailable:'),
        )
        .firstOrNull;
    if (warning != null) {
      throw StateError(warning);
    }
    final remote = _packages
        .where((package) => package.source == KernelSource.official)
        .firstOrNull;
    if (remote == null) {
      _updateInfo = null;
      notifyListeners();
      return null;
    }
    final local = _installed.version;
    final info = KernelUpdateInfo(
      localVersion: local,
      package: remote,
      hasUpdate: local == null || _isVersionOlder(local, remote.version),
    );
    _updateInfo = info;
    notifyListeners();
    return info;
  }

  static bool _isReleaseZip(
    Map<String, dynamic> asset,
    ReleaseRepository source,
  ) {
    final name = asset['name'];
    final url = asset['browser_download_url'];
    if (name is! String || url is! String) return false;
    final lower = name.toLowerCase();
    final uri = Uri.tryParse(url);
    return lower.endsWith('.zip') &&
        !lower.contains('source') &&
        uri != null &&
        source.ownsReleaseAsset(uri);
  }

  Future<KernelPackage> importLocal(
    String zipPath, {
    TaskContext? context,
  }) async {
    context?.checkCancelled();
    final file = File(zipPath);
    if (await file.length() > _maxPackageBytes) {
      throw const FormatException('Kernel ZIP exceeds 200 MB');
    }
    final bytes = await file.readAsBytes();
    final entries = await _decodePackageAsync(bytes);
    context?.checkCancelled();
    final digest = sha256.convert(bytes).toString();
    final id = 'local-${digest.substring(0, 10)}';
    await Directory(_packagesDir).create(recursive: true);
    await _atomicBytes(File(_zipPath(id)), bytes);
    final package = KernelPackage(
      id: id,
      version: p.basenameWithoutExtension(zipPath),
      displayName: p.basenameWithoutExtension(zipPath),
      source: KernelSource.local,
      zipPath: _zipPath(id),
      sizeBytes: bytes.length,
      importedAt: DateTime.now(),
      sha256Digest: digest,
    );
    await _writeMeta(package);
    _replacePackage(package);
    final entryNames = entries.keys.map(_managedPath).toSet();
    if (_availableInjectionEntries(entryNames).isEmpty) {
      _warnings.add(
        'Imported package has no injection entry; switching requires an existing compatible entry.',
      );
    }
    notifyListeners();
    return package;
  }

  Future<KernelPackage> download(
    KernelPackage package, {
    TaskContext? context,
  }) async {
    if (isCached(package)) {
      final cached = package.copyWith(zipPath: _zipPath(package.id));
      context?.setOutputPath(cached.zipPath!);
      return cached;
    }
    final uri = Uri.tryParse(package.downloadUrl ?? '');
    final expectedRepository = ReleaseRepository.parse(
      package.repository ?? repositorySlug,
    );
    if (uri == null || !expectedRepository.ownsReleaseAsset(uri)) {
      throw const FormatException(
        'Kernel download must be from the subscribed repository releases',
      );
    }
    final expectedBytes = package.sizeBytes > 0 ? package.sizeBytes : null;
    final bytes = await _downloads.bytes(
      uri,
      task: context,
      headers: expectedRepository.headers,
      expectedBytes: expectedBytes,
      maxBytes: _maxPackageBytes,
      label: _texts.kernelProgressDownloading(package.version),
    );
    await _decodePackageAsync(bytes);
    final digest = sha256.convert(bytes).toString();
    if (package.sha256Digest != null && package.sha256Digest != digest) {
      throw const FormatException('Kernel release SHA256 does not match');
    }
    context?.checkCancelled();
    await Directory(_packagesDir).create(recursive: true);
    await _atomicBytes(File(_zipPath(package.id)), bytes);
    final cached = package.copyWith(
      zipPath: _zipPath(package.id),
      sizeBytes: bytes.length,
      importedAt: DateTime.now(),
      sha256Digest: digest,
    );
    await _writeMeta(cached);
    _replacePackage(cached);
    context?.setOutputPath(cached.zipPath!);
    notifyListeners();
    return cached;
  }

  Future<KernelSwitchResult> switchTo(
    KernelPackage package, {
    TaskContext? context,
  }) async {
    if (!isCached(package)) {
      package = await download(package, context: context);
    }
    context?.checkCancelled();
    final zip = File(_zipPath(package.id));
    final bytes = await zip.readAsBytes();
    if (package.sha256Digest != null &&
        sha256.convert(bytes).toString() != package.sha256Digest) {
      throw const FormatException('Cached kernel package checksum changed');
    }
    final entries = await _decodePackageAsync(bytes);
    return _exclusive(() async {
      final steam = await _requireStoppedSteam();
      final install = installRoot;
      context?.checkCancelled();
      final priorEntry = _currentInjectionEntry(install);
      final priorBackup = _backupEntryPresentOnDisk(install)
          ? _backupEntryEnabledOnDisk(install)
          : null;
      await _ensureSteamSignatures(steam, context: context);
      final backup = await _createBackup(
        install,
        'Switch to ${package.displayName}',
        includeForeignKernels: installMode == KernelInstallMode.steamDirectory,
      );
      KernelResidualCleanupPlan? keySteamCleanup;
      try {
        if (installMode == KernelInstallMode.dedicatedDirectory &&
            await FileSystemEntity.type(
                  p.join(steam, 'wsock32.dll'),
                  followLinks: false,
                ) ==
                FileSystemEntityType.file) {
          final scan = await scanResiduals(context: context);
          keySteamCleanup = createResidualCleanupPlan(
            scan.items
                .where((item) => item.relativePath == 'wsock32.dll')
                .map((item) => item.id),
          );
          final cleanup = await _executeResidualCleanup(
            keySteamCleanup,
            context: context,
          );
          if (!cleanup.success) throw StateError(cleanup.message);
        }
        context?.report(_texts.kernelProgressInstalling(package.displayName));
        for (final name in await _existingManaged(install)) {
          context?.checkCancelled();
          await File(p.join(install, name)).delete();
        }
        if (installMode == KernelInstallMode.steamDirectory) {
          await _removeForeignKernelFiles(steam, context: context);
        }
        for (final entry in entries.entries) {
          context?.checkCancelled();
          await _fileWriter(File(p.join(install, entry.key)), entry.value);
        }
        if (installMode == KernelInstallMode.steamDirectory) {
          final available = _availableInjectionEntries(
            entries.keys.map(_managedPath),
          );
          final mainEntries = available
              .where((entry) => !entry.isBackup)
              .toList();
          final targetEntry =
              priorEntry != null && mainEntries.contains(priorEntry)
              ? priorEntry
              : mainEntries.firstOrNull;
          final backupAvailable = available.contains(InjectionEntry.xinput1_4);
          if (targetEntry == null && !backupAvailable) {
            throw StateError('Package is missing all supported entries');
          }
          final backupEnabled = backupAvailable ? (priorBackup ?? true) : false;
          await _normalizeEntry(
            install,
            targetEntry,
            backupEntryEnabled: backupEnabled,
          );
        }
        await _syncInstallationModeFlag();
        await _writeState(package.id);
        await _detectInstalled();
        await _completeBackup(backup);
        notifyListeners();
        return KernelSwitchResult(
          success: true,
          message: 'Kernel switched to ${package.displayName}',
          backupId: backup.id,
        );
      } catch (error) {
        var restored = true;
        Object? restoreError;
        try {
          await _applyBackup(install, backup);
        } catch (error) {
          restored = false;
          restoreError = error;
        }
        if (keySteamCleanup != null &&
            await FileSystemEntity.type(
                  p.join(steam, 'wsock32.dll'),
                  followLinks: false,
                ) ==
                FileSystemEntityType.notFound &&
            await File(p.join(keySteamCleanup.backupRoot, 'recovery.json'))
                .exists()) {
          try {
            final recovery = (await recoveryBackups())
                .where(
                  (item) => p.equals(item.path, keySteamCleanup!.backupRoot),
                )
                .firstOrNull;
            if (recovery == null) {
              throw StateError(
                localizationsFor(settings.language).kernelRecoveryInvalidBackup,
              );
            }
            await _restoreRecovery(await previewRecovery(recovery));
          } catch (error) {
            restored = false;
            restoreError = error;
          }
        }
        await _detectInstalled();
        _backups = await _readBackups();
        notifyListeners();
        if (error is TaskCancelled && restored) rethrow;
        return KernelSwitchResult(
          success: false,
          backupId: backup.id,
          rollbackSucceeded: restored,
          message: restored
              ? 'Switch failed; previous files restored: $error'
              : 'Switch failed: $error. Restore failed: $restoreError. Backup: ${backup.id}',
        );
      }
    });
  }

  Future<void> deletePackage(KernelPackage package) async {
    if (_activePackageId == package.id) {
      throw StateError('The active kernel package cannot be deleted');
    }
    for (final path in [_zipPath(package.id), _metaPath(package.id)]) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
    _packages.removeWhere((item) => item.id == package.id);
    notifyListeners();
  }

  Future<KernelSwitchResult> restore(
    String backupId, {
    TaskContext? context,
  }) async {
    return _exclusive(() async {
      await _requireStoppedSteam();
      final install = installRoot;
      final backup = (await _readBackups())
          .where((item) => item.id == backupId)
          .firstOrNull;
      if (backup == null) {
        throw ArgumentError.value(backupId, 'backupId', 'Unknown backup');
      }
      final current = await _createBackup(
        install,
        'Before restoring $backupId',
      );
      try {
        context?.checkCancelled();
        await _applyBackup(install, backup);
        await _detectInstalled();
        await _completeBackup(current);
        notifyListeners();
        return KernelSwitchResult(
          success: true,
          message: 'Kernel backup restored',
          backupId: current.id,
        );
      } catch (error) {
        await _applyBackup(install, current);
        await _detectInstalled();
        _backups = await _readBackups();
        notifyListeners();
        rethrow;
      }
    });
  }

  Future<List<String>> previewUninstall() async {
    final root = installRoot;
    if (root.isEmpty) return [];
    return _existingManaged(root);
  }

  Future<String> uninstall() async => _exclusive(() async {
    await _requireStoppedSteam();
    final install = installRoot;
    final files = await _existingManaged(install);
    if (files.isEmpty) throw StateError('No installed kernel files');
    final backup = await _createBackup(install, 'Uninstall kernel');
    try {
      for (final name in files) {
        await File(p.join(install, name)).delete();
      }
      await _writeState(null);
    } catch (_) {
      await _applyBackup(install, backup);
      rethrow;
    }
    await _detectInstalled();
    await _completeBackup(backup);
    notifyListeners();
    return backup.id;
  });

  Future<int> setEnabled(bool enabled) async => _exclusive(() async {
    await _requireStoppedSteam();
    final install = installRoot;
    final mainEntry = _currentInjectionEntry(install);
    final backupEnabled = _backupEntryEnabledOnDisk(install);
    if (enabled && mainEntry == null && !backupEnabled) {
      throw StateError('No injection entry is available');
    }
    final activeEntryNames = {
      for (final entry in InjectionEntry.values)
        if (_entryActiveOnDisk(install, entry))
          ...entry.files.map(_managedPath),
    };
    final selectedEntryNames = {
      if (mainEntry != null) ...mainEntry.files.map(_managedPath),
      if (backupEnabled) ...InjectionEntry.xinput1_4.files.map(_managedPath),
    };
    final backup = await _createBackup(
      install,
      enabled ? 'Enable kernel' : 'Disable kernel',
    );
    var changed = 0;
    try {
      final targets = enabled
          ? ['OpenSteamTool.dll', ...selectedEntryNames]
          : ['OpenSteamTool.dll', ...activeEntryNames];
      for (final name in targets) {
        final path = _managedPath(name);
        final from = File(p.join(install, '$path${enabled ? '.off' : ''}'));
        final to = File(p.join(install, '$path${enabled ? '' : '.off'}'));
        if (!await from.exists()) continue;
        if (await to.exists()) {
          if (enabled) {
            await from.delete();
          } else {
            await to.delete();
          }
          changed++;
          if (enabled) continue;
        }
        await from.rename(to.path);
        changed++;
      }
      if (changed == 0) {
        throw StateError(
          enabled ? 'No disabled kernel files' : 'No enabled kernel files',
        );
      }
      if (enabled && installMode != KernelInstallMode.dedicatedDirectory) {
        await _normalizeEntry(
          install,
          mainEntry,
          backupEntryEnabled: backupEnabled,
        );
      }
    } catch (_) {
      await _applyBackup(install, backup);
      rethrow;
    }
    await _detectInstalled();
    await _completeBackup(backup);
    notifyListeners();
    return changed;
  });

  Future<void> setInjectionEntry(
    InjectionEntry entry,
  ) async => _exclusive(() async {
    await _requireStoppedSteam();
    final install = installRoot;
    if (entry.isBackup) {
      throw ArgumentError.value(entry, 'entry', 'Expected a primary entry');
    }
    if (installMode == KernelInstallMode.dedicatedDirectory) {
      throw StateError(
        'FlSteamLua directory installation uses external injection',
      );
    }
    if (!_installed.installed ||
        !File(p.join(install, 'OpenSteamTool.dll')).existsSync()) {
      throw StateError('Enable the kernel before changing injection entry');
    }
    if (!_entryPresentOnDisk(install, entry)) {
      throw StateError('Injection entry ${entry.fileName} is not installed');
    }
    final backupEnabled = _backupEntryEnabledOnDisk(install);
    final backup = await _createBackup(install, 'Change injection entry');
    try {
      await _normalizeEntry(install, entry, backupEntryEnabled: backupEnabled);
    } catch (_) {
      await _applyBackup(install, backup);
      rethrow;
    }
    await _detectInstalled();
    await _completeBackup(backup);
    notifyListeners();
  });

  Future<void> setBackupEntryEnabled(bool enabled) async => _exclusive(
    () async {
      await _requireStoppedSteam();
      final install = installRoot;
      if (installMode == KernelInstallMode.dedicatedDirectory) {
        throw StateError(
          'FlSteamLua directory installation uses external injection',
        );
      }
      if (!_installed.installed ||
          !File(p.join(install, 'OpenSteamTool.dll')).existsSync()) {
        throw StateError('Enable the kernel before changing injection entry');
      }
      if (!_entryPresentOnDisk(install, InjectionEntry.xinput1_4)) {
        throw StateError('Backup injection entry is not installed');
      }
      final mainEntry = _currentInjectionEntry(install);
      final backup = await _createBackup(
        install,
        enabled
            ? 'Enable backup injection entry'
            : 'Disable backup injection entry',
      );
      try {
        await _normalizeEntry(install, mainEntry, backupEntryEnabled: enabled);
      } catch (_) {
        await _applyBackup(install, backup);
        rethrow;
      }
      await _detectInstalled();
      await _completeBackup(backup);
      notifyListeners();
    },
  );

  Future<List<ForeignKernelFile>> scanForeignKernels() async {
    final steam = settings.steamPath;
    if (steam.isEmpty || !await Directory(steam).exists()) return [];
    return [
      for (final name in await _existingForeignKernelFiles(steam))
        ForeignKernelFile(name, _foreignKernelOwner(name)),
    ];
  }

  Future<KernelCleanupResult> cleanupForeign(
    List<String> selected,
  ) async => _exclusive(() async {
    final steam = await _requireStoppedSteam();
    final found = {
      for (final item in await scanForeignKernels()) item.relativePath: item,
    };
    for (final name in selected) {
      if (!found.containsKey(name)) {
        throw ArgumentError.value(
          name,
          'selected',
          'Not a detected kernel file',
        );
      }
    }
    final id = '${DateTime.now().microsecondsSinceEpoch}-foreign';
    final backupDir = Directory(p.join(_backupDir, id));
    await backupDir.create(recursive: true);
    final removed = <String>[];
    final failed = <String, String>{};
    for (final name in selected) {
      final file = File(p.join(steam, name));
      try {
        await _assertRegularFile(file);
        final target = File(p.join(backupDir.path, name));
        await target.parent.create(recursive: true);
        await file.copy(target.path);
        await file.delete();
        removed.add(name);
      } catch (error) {
        failed[name] = '$error';
      }
    }
    return KernelCleanupResult(removed: removed, failed: failed, backupId: id);
  });

  static const _residualFiles =
      <
        ({
          String name,
          KernelResidualCategory category,
          KernelResidualSeverity severity,
          String description,
          bool canClean,
        })
      >[
        (
          name: 'OpenSteamTool.dll',
          category: KernelResidualCategory.openSteamTool,
          severity: KernelResidualSeverity.high,
          description: 'OpenSteamTool core DLL',
          canClean: true,
        ),
        (
          name: 'opensteamtool.toml',
          category: KernelResidualCategory.openSteamTool,
          severity: KernelResidualSeverity.info,
          description: 'OpenSteamTool configuration used by this app',
          canClean: false,
        ),
        (
          name: 'wsock32.dll',
          category: KernelResidualCategory.keySteam,
          severity: KernelResidualSeverity.high,
          description: 'KeySteamTool / MoeGhost',
          canClean: true,
        ),
        (
          name: 'hid.dll',
          category: KernelResidualCategory.steamTools,
          severity: KernelResidualSeverity.high,
          description: 'SteamTools injection DLL',
          canClean: true,
        ),
        (
          name: 'zlib1.dll',
          category: KernelResidualCategory.steamTools,
          severity: KernelResidualSeverity.high,
          description: 'SteamTools injection DLL',
          canClean: true,
        ),
        (
          name: 'user32.dll',
          category: KernelResidualCategory.tbBiao,
          severity: KernelResidualSeverity.high,
          description: 'TB/BIAO injection DLL',
          canClean: true,
        ),
        (
          name: 'midimap.dll',
          category: KernelResidualCategory.tbBiao,
          severity: KernelResidualSeverity.high,
          description: 'TB/BIAO injection DLL',
          canClean: true,
        ),
        (
          name: 'xinput1_4.dll',
          category: KernelResidualCategory.tbBiao,
          severity: KernelResidualSeverity.high,
          description: 'TB/BIAO injection DLL',
          canClean: true,
        ),
        (
          name: 'dwmapi.dll',
          category: KernelResidualCategory.tbBiao,
          severity: KernelResidualSeverity.high,
          description: 'TB/BIAO injection DLL',
          canClean: true,
        ),
        (
          name: 'version.dll',
          category: KernelResidualCategory.tbBiao,
          severity: KernelResidualSeverity.high,
          description: 'TB/BIAO injection DLL',
          canClean: true,
        ),
        (
          name: 'winmm.dll',
          category: KernelResidualCategory.tbBiao,
          severity: KernelResidualSeverity.high,
          description: 'TB/BIAO injection DLL',
          canClean: true,
        ),
        (
          name: 'CaigamerQ.dll',
          category: KernelResidualCategory.tbBiao,
          severity: KernelResidualSeverity.warning,
          description: 'TB/BIAO companion DLL',
          canClean: true,
        ),
        (
          name: 'steam.cfg',
          category: KernelResidualCategory.steamConfig,
          severity: KernelResidualSeverity.info,
          description: 'Steam configuration; review before removing',
          canClean: true,
        ),
      ];

  static const _residualDirectories =
      <({String name, KernelResidualCategory category, String description})>[
        (
          name: 'opensteamtool',
          category: KernelResidualCategory.openSteamTool,
          description: 'OpenSteamTool data directory',
        ),
        (
          name: 'stplug-in',
          category: KernelResidualCategory.steamTools,
          description: 'SteamTools Lua plugin directory',
        ),
        (
          name: 'TB',
          category: KernelResidualCategory.tbBiao,
          description: 'TB kernel directory',
        ),
        (
          name: 'BIAO',
          category: KernelResidualCategory.tbBiao,
          description: 'BIAO kernel directory',
        ),
      ];

  Future<KernelScanResult> scanResiduals({TaskContext? context}) async {
    final steam = settings.steamPath;
    if (steam.isEmpty || !await Directory(steam).exists()) {
      _lastResidualItems = {};
      _lastResidualRoot = null;
      return KernelScanResult(scannedAt: DateTime.now(), items: const []);
    }
    final root = p.normalize(p.absolute(steam));
    final items = <KernelResidualItem>[];
    final seen = <String>{};

    Future<void> add(
      String path, {
      required KernelResidualCategory category,
      required KernelResidualSeverity severity,
      required String description,
      required bool canClean,
      required bool directory,
    }) async {
      context?.checkCancelled();
      final type = await FileSystemEntity.type(path, followLinks: false);
      if (directory
          ? type != FileSystemEntityType.directory
          : type != FileSystemEntityType.file) {
        return;
      }
      final full = p.normalize(p.absolute(path));
      if (!seen.add(full.toLowerCase())) return;
      final measured = await _measureResidual(full, directory: directory);
      items.add(
        KernelResidualItem(
          id: _residualId(full),
          category: category,
          displayName: p.basename(full),
          relativePath: p.relative(full, from: root),
          fullPath: full,
          isDirectory: directory,
          sizeBytes: measured.$1,
          fileCount: measured.$2,
          severity: severity,
          description: description,
          canClean: canClean,
        ),
      );
    }

    for (final directory in _residualDirectories) {
      await add(
        p.join(root, directory.name),
        category: directory.category,
        severity: KernelResidualSeverity.warning,
        description: directory.description,
        canClean: true,
        directory: true,
      );
    }
    for (final file in _residualFiles) {
      await add(
        p.join(root, file.name),
        category: file.category,
        severity: file.severity,
        description: file.category == KernelResidualCategory.keySteam
            ? localizationsFor(settings.language)
                  .kernelResidualKeySteamDescription
            : file.description,
        canClean: file.canClean,
        directory: false,
      );
    }
    for (final name in ['dwmapi.dll', 'version.dll', 'winmm.dll']) {
      await add(
        p.join(root, 'bin', name),
        category: KernelResidualCategory.tbBiao,
        severity: KernelResidualSeverity.high,
        description: 'TB/BIAO DLL found under bin',
        canClean: true,
        directory: false,
      );
    }
    if (await Directory(root).exists()) {
      await for (final entity in Directory(root).list(followLinks: false)) {
        context?.checkCancelled();
        if (entity is File &&
            RegExp(
              r'^greenluma.*\.dll$',
              caseSensitive: false,
            ).hasMatch(p.basename(entity.path))) {
          await add(
            entity.path,
            category: KernelResidualCategory.tbBiao,
            severity: KernelResidualSeverity.high,
            description: 'GreenLuma injection DLL',
            canClean: true,
            directory: false,
          );
        }
      }
    }
    items.sort((a, b) {
      final category = a.category.index.compareTo(b.category.index);
      return category != 0
          ? category
          : a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
    });
    _lastResidualItems = {for (final item in items) item.id: item};
    _lastResidualRoot = root;
    return KernelScanResult(
      steamPath: root,
      scannedAt: DateTime.now(),
      items: List.unmodifiable(items),
    );
  }

  KernelResidualCleanupPlan createResidualCleanupPlan(
    Iterable<String> itemIds,
  ) {
    final root = _lastResidualRoot;
    if (root == null) {
      return const KernelResidualCleanupPlan(
        items: [],
        backupRoot: '',
        totalBytes: 0,
      );
    }
    final ids = itemIds.toSet();
    final stamp = DateTime.now().toIso8601String().replaceAll(
      RegExp(r'[:.]'),
      '-',
    );
    final backupRoot = p.join(_backupDir, 'residual-$stamp');
    final items = <KernelResidualCleanupItem>[];
    var totalBytes = 0;
    for (final item in _lastResidualItems.values) {
      if (!ids.contains(item.id) ||
          !item.canClean ||
          !_isUnderRoot(item.fullPath, root)) {
        continue;
      }
      final relative = p.relative(item.fullPath, from: root);
      items.add(
        KernelResidualCleanupItem(
          itemId: item.id,
          fullPath: item.fullPath,
          isDirectory: item.isDirectory,
          displayName: item.displayName,
          backupPath: p.join(backupRoot, relative),
          sizeBytes: item.sizeBytes,
        ),
      );
      totalBytes += item.sizeBytes;
    }
    return KernelResidualCleanupPlan(
      items: List.unmodifiable(items),
      backupRoot: backupRoot,
      totalBytes: totalBytes,
    );
  }

  Future<KernelResidualCleanupResult> executeResidualCleanup(
    KernelResidualCleanupPlan plan, {
    TaskContext? context,
  }) => _exclusive(() => _executeResidualCleanup(plan, context: context));

  Future<KernelResidualCleanupResult> _executeResidualCleanup(
    KernelResidualCleanupPlan plan, {
    TaskContext? context,
  }) async {
    final steam = await _requireStoppedSteam();
    final root = p.normalize(p.absolute(steam));
    if (plan.isEmpty) {
      return const KernelResidualCleanupResult(
        success: false,
        backupRoot: '',
        deletedCount: 0,
        failedCount: 0,
        errors: ['No selected residual items'],
        message: 'No selected residual items',
      );
    }
    await Directory(plan.backupRoot).create(recursive: true);
    final errors = <String>[];
    final removedIds = <String>{};
    final recoveryItems = <Map<String, dynamic>>[];
    var deleted = 0;
    for (final item in plan.items) {
      context?.checkCancelled();
      try {
        if (!_isUnderRoot(item.fullPath, root)) {
          throw FileSystemException(
            'Residual path is outside the Steam root',
            item.fullPath,
          );
        }
        final type = await FileSystemEntity.type(
          item.fullPath,
          followLinks: false,
        );
        if (type == FileSystemEntityType.notFound) {
          continue;
        }
        if (item.isDirectory) {
          if (type != FileSystemEntityType.directory) {
            throw FileSystemException(
              'Residual directory changed type',
              item.fullPath,
            );
          }
          await _rejectDirectoryLinks(item.fullPath);
          context?.report(_texts.kernelProgressBackingUpItem(item.displayName));
          await _copyResidualDirectory(item.fullPath, item.backupPath);
          final original = await _measureResidual(
            item.fullPath,
            directory: true,
          );
          final backup = await _measureResidual(
            item.backupPath,
            directory: true,
          );
          if (original != backup) {
            throw FileSystemException(
              'Residual directory backup does not match',
              item.fullPath,
            );
          }
          final saved = await _recoveryItem(
            plan.backupRoot,
            p.relative(item.fullPath, from: root),
          );
          recoveryItems.add({...saved, 'removed': false});
          await _writeRecoveryManifest(
            plan.backupRoot,
            root,
            KernelRecoveryKind.residual,
            recoveryItems,
          );
          context?.report(_texts.kernelProgressRemovingItem(item.displayName));
          await Directory(item.fullPath).delete(recursive: true);
        } else {
          if (type != FileSystemEntityType.file) {
            throw FileSystemException(
              'Residual item changed type',
              item.fullPath,
            );
          }
          final source = File(item.fullPath);
          final backup = File(item.backupPath);
          await backup.parent.create(recursive: true);
          context?.report(_texts.kernelProgressBackingUpItem(item.displayName));
          await source.copy(backup.path);
          if (await source.length() != await backup.length()) {
            throw FileSystemException(
              'Residual file backup does not match',
              item.fullPath,
            );
          }
          final saved = await _recoveryItem(
            plan.backupRoot,
            p.relative(item.fullPath, from: root),
          );
          recoveryItems.add({...saved, 'removed': false});
          await _writeRecoveryManifest(
            plan.backupRoot,
            root,
            KernelRecoveryKind.residual,
            recoveryItems,
          );
          context?.report(_texts.kernelProgressRemovingItem(item.displayName));
          await source.delete();
        }
        recoveryItems.last['removed'] = true;
        await _writeRecoveryManifest(
          plan.backupRoot,
          root,
          KernelRecoveryKind.residual,
          recoveryItems,
        );
        deleted++;
        removedIds.add(item.itemId);
      } on TaskCancelled {
        rethrow;
      } catch (error) {
        errors.add('${item.displayName}: $error');
      }
    }
    final success = errors.isEmpty;
    final result = KernelResidualCleanupResult(
      success: success,
      backupRoot: plan.backupRoot,
      deletedCount: deleted,
      failedCount: errors.length,
      errors: List.unmodifiable(errors),
      message: success
          ? 'Backed up and removed $deleted residual items'
          : 'Removed $deleted residual items; ${errors.length} failed',
    );
    _lastResidualItems.removeWhere((id, _) => removedIds.contains(id));
    notifyListeners();
    return result;
  }

  Future<List<TomlFetchResult>> fetchTomlFiles({
    TaskContext? context,
    SteamDllTomlInfo? info,
  }) async {
    final location = _signatureLocation;
    await _requireStoppedSteam();
    _checkSignatureLocation(location);
    final resolved = info ?? await detectSteamDllInfo();
    if (resolved == null) {
      throw StateError('Steam DLL fingerprints are unavailable');
    }
    final results = <TomlFetchResult>[];
    for (final target in _signatureTargets(resolved, tomlChannelSettings)) {
      context?.checkCancelled();
      context?.report(_texts.kernelProgressFetchingFile(target.relative));
      try {
        final bytes = await _fetchSignatureBytes(target.uri);
        if (bytes == null) {
          results.add(
            TomlFetchResult(
              relativePath: target.relative,
              success: false,
              notFound: true,
              error: 'No signatures for this Steam build',
            ),
          );
        } else {
          context?.checkCancelled();
          final file = File(p.join(location.install, target.relative));
          await ResourceCoordinator.shared.run(
            _signatureResources(location, [file.parent.path]),
            () async {
              _checkSignatureLocation(location);
              context?.checkCancelled();
              await _requireStoppedSteam();
              _checkSignatureLocation(location);
              await writeSteamSignatureFile(file, bytes);
            },
          );
          results.add(
            TomlFetchResult(relativePath: target.relative, success: true),
          );
        }
      } on TaskCancelled {
        rethrow;
      } catch (error) {
        results.add(
          TomlFetchResult(
            relativePath: target.relative,
            success: false,
            error: '$error',
          ),
        );
      }
    }
    await _signatureUpdates?.refreshLocalState();
    return results;
  }

  Iterable<({String relative, Uri uri})> _signatureTargets(
    SteamDllTomlInfo info,
    KernelTomlChannelSettings source,
  ) sync* {
    for (final target in _tomlTargets) {
      final fingerprint = target.$2 == 'steamui' ? info.uiSha : info.clientSha;
      yield (
        relative: 'opensteamtool/${target.$1}/${target.$2}/$fingerprint.toml',
        uri: Uri.parse(
          source.urlTemplate
              .replaceAll('{channel}', target.$1)
              .replaceAll('{component}', target.$2)
              .replaceAll('{sha256}', fingerprint),
        ),
      );
    }
  }

  Future<List<int>?> _fetchSignatureBytes(Uri uri) async {
    final response = await _client
        .get(uri)
        .timeout(const Duration(seconds: 30));
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw HttpException('Signatures HTTP ${response.statusCode}', uri: uri);
    }
    final bytes = response.bodyBytes;
    if (bytes.isEmpty || bytes.length > 4 * 1024 * 1024) {
      throw const FormatException('Invalid signature file size');
    }
    if (KernelConfig.decode(utf8.decode(bytes)).isEmpty) {
      throw const FormatException('Empty Steam signature data');
    }
    return bytes;
  }

  Future<void> _ensureSteamSignatures(
    String steam, {
    TaskContext? context,
  }) async {
    final location = (
      steam: steam,
      install: installRoot,
      storageRoot: paths.root,
    );
    final install = location.install;
    final info = await detectSteamDllInfo();
    if (info == null) return;
    var missing = await _missingSignatureFiles(install, info);
    if (missing.isEmpty) return;

    context?.report(_texts.kernelProgressDownloadingSignatures);
    await fetchTomlFiles(context: context, info: info);
    missing = await _missingSignatureFiles(install, info);
    if (missing.isEmpty) return;

    Object? localError;
    context?.report(_texts.kernelProgressBuildingSignatures);
    try {
      await _buildLocalTomlFilesAt(location);
    } catch (error) {
      localError = error;
    }
    missing = await _missingSignatureFiles(install, info);
    if (missing.isEmpty) return;
    final localeText = localizationsFor(settings.language);
    throw StateError(
      localeText.kernelSignaturesUnavailable(
        info.buildId ?? localeText.unknownVersion,
        missing.join(', '),
        localError?.toString() ?? localeText.kernelSignatureFallbackUnavailable,
      ),
    );
  }

  Future<List<String>> _missingSignatureFiles(
    String steam,
    SteamDllTomlInfo info,
  ) async {
    final missing = <String>[];
    for (final target in _tomlTargets) {
      final sha = target.$2 == 'steamui' ? info.uiSha : info.clientSha;
      final file = File(
        p.join(steam, 'opensteamtool', target.$1, target.$2, '$sha.toml'),
      );
      if (!await file.exists() || await file.length() == 0) {
        missing.add('${target.$1}/${target.$2}/$sha.toml');
      }
    }
    return missing;
  }

  Future<LocalTomlBuildReport> buildLocalTomlFiles({
    void Function(LocalTomlBuildEvent event)? onEvent,
  }) async {
    final report = await _buildLocalTomlFilesAt(
      _signatureLocation,
      onEvent: onEvent,
    );
    await _signatureUpdates?.refreshLocalState();
    return report;
  }

  Future<int> clearSteamSignatures({TaskContext? context}) async {
    final location = _signatureLocation;
    final directories = [
      for (final target in _tomlTargets)
        Directory(
          p.join(location.install, 'opensteamtool', target.$1, target.$2),
        ),
    ];
    final count = await ResourceCoordinator.shared.run(
      _signatureResources(
        location,
        directories.map((directory) => directory.path),
      ),
      () async {
        _checkSignatureLocation(location);
        await _requireStoppedSteam();
        _checkSignatureLocation(location);
        _signatureUpdates?._invalidate();
        var deleted = 0;
        for (final directory in directories) {
          context?.checkCancelled();
          context?.report(_texts.deleteSteamSignatures);
          deleted += await deleteSteamSignatureFiles(directory);
        }
        return deleted;
      },
    );
    await settings.set('steamSignatureCheckedVersion', '');
    context?.setResultSummary(_texts.steamSignaturesDeleted(count));
    return count;
  }

  _SignatureLocation get _signatureLocation =>
      (steam: steamRoot, install: installRoot, storageRoot: paths.root);

  void _checkSignatureLocation(_SignatureLocation location) {
    if (steamRoot != location.steam ||
        installRoot != location.install ||
        paths.root != location.storageRoot) {
      throw StateError(_texts.kernelInstallationChanged);
    }
  }

  Iterable<ResourceAccess> _signatureResources(
    _SignatureLocation location,
    Iterable<String> outputs,
  ) {
    final root = p.normalize(p.absolute(location.install));
    return [
      ResourceAccess.read(
        ResourceScope.named('lua', [
          Platform.isWindows ? root.toLowerCase() : root,
          'signatures',
        ]),
      ),
      for (final path in outputs)
        ResourceAccess.write(ResourceScope.file(path)),
    ];
  }

  Future<LocalTomlBuildReport> _buildLocalTomlFilesAt(
    _SignatureLocation location, {
    void Function(LocalTomlBuildEvent event)? onEvent,
  }) => ResourceCoordinator.shared.run(
    [
      ..._signatureResources(location, [
        for (final target in _tomlTargets)
          p.join(location.install, 'opensteamtool', target.$1, target.$2),
      ]),
      ResourceAccess.read(
        ResourceScope.file(p.join(location.steam, 'steamclient64.dll')),
      ),
      ResourceAccess.read(
        ResourceScope.file(p.join(location.steam, 'SteamUI.dll')),
      ),
    ],
    () async {
      _checkSignatureLocation(location);
      await _requireStoppedSteam();
      _checkSignatureLocation(location);
      return _localTomlBuilderRunner(
        steamPath: location.steam,
        configRoot: location.install,
        onEvent: onEvent,
      );
    },
  );

  File? get _kernelTomlFile {
    final root = installRoot;
    if (root.isEmpty) return null;
    return File(p.join(root, 'opensteamtool.toml'));
  }

  File? get _manifestLuaFile {
    final steam = settings.steamPath;
    if (steam.isEmpty) return null;
    return File(p.join(steam, 'config', 'lua', 'flsteamlua_manifest.lua'));
  }

  Future<void> _installManifestLuaBridge() async {
    final file = _manifestLuaFile;
    if (file == null) {
      throw StateError('Select your Steam folder first');
    }
    await file.parent.create(recursive: true);
    await file.writeAsString(_manifestLuaSource, flush: true);
  }

  Future<void> _removeManifestLuaBridge() async {
    final file = _manifestLuaFile;
    if (file != null && await file.exists()) {
      await file.delete();
    }
  }

  Future<KernelFamilyShareSettings> readFamilyShareSettings() async {
    final controller = familySharing;
    await controller.load(refresh: true);
    return controller.confirmed!;
  }

  Future<KernelFamilyShareSettings> _readFamilyShareSettings(
    String root,
  ) async {
    if (root.isEmpty) return KernelFamilyShareSettings();
    final file = KernelConfig(root).file;
    final source = await file.exists()
        ? await file.readAsString(encoding: utf8)
        : '';
    final family = KernelConfig.decode(source)['family_share'];
    if (family == null) return KernelFamilyShareSettings();
    final localeText = localizationsFor(settings.language);
    if (family is! Map ||
        (family.containsKey('enabled') && family['enabled'] is! bool) ||
        (family.containsKey('appids') && family['appids'] is! List)) {
      throw FormatException(localeText.familySharingInvalidConfig);
    }
    final appIds = <int>{};
    for (final appId in family['appids'] as List? ?? const []) {
      if (appId is! int || appId <= 0 || appId > 0xFFFFFF || appId == 480) {
        throw FormatException(localeText.familyShareInvalidAppId);
      }
      appIds.add(appId);
    }
    return KernelFamilyShareSettings(
      enabled: family['enabled'] as bool? ?? false,
      appIds: appIds.toList(),
    );
  }

  Future<void> saveFamilyShareSettings(KernelFamilyShareSettings value) =>
      familySharing.replace(value);

  Future<void> _saveFamilyShareSettings(
    String root,
    KernelFamilyShareSettings value,
  ) async {
    final selectedRoot = installRoot;
    final selected = selectedRoot.isEmpty
        ? null
        : ResourceScope.file(selectedRoot);
    final expected = root.isEmpty ? null : ResourceScope.file(root);
    if (selected != expected) {
      throw StateError(_texts.kernelInstallationChanged);
    }
    if (!supportsFamilySharing) {
      throw StateError(
        localizationsFor(settings.language)
            .familySharingRequiresKernel(familyShareMinimumKernelVersion),
      );
    }
    // Validate the current file at the persistence boundary before editing.
    // An invalid externally edited list must not be silently replaced.
    await _readFamilyShareSettings(root);
    await KernelConfig(root).update('family_share', {
      'enabled': value.enabled,
      'appids': value.appIds.toSet().toList(),
    });
    notifyListeners();
  }

  Future<KernelManifestSettings> readManifestSettings() async {
    final file = _kernelTomlFile;
    final source = file != null && await file.exists()
        ? await file.readAsString()
        : '';
    final url = _tomlValue(source, 'manifest', 'url') ?? '20770407';
    final failover =
        (_tomlValue(source, 'manifest', 'failover') ?? 'true') != 'false';
    final storedMode = settings.get<String>('kernelManifestMode', '');
    final legacyMode = url.startsWith(kernelManifestProxyBase)
        ? KernelManifestMode.localProxy
        : url.startsWith('http://') || url.startsWith('https://')
        ? KernelManifestMode.custom
        : KernelManifestMode.builtIn;
    final mode =
        KernelManifestMode.values
            .where((value) => value.name == storedMode)
            .firstOrNull ??
        legacyMode;
    final header = settings.get<String>(
      'kernelManifestCustomHeader',
      _tomlValue(source, 'manifest', 'header') ?? '',
    );
    final formatValue = settings.get<String>(
      'kernelManifestFormat',
      _tomlValue(source, 'manifest', 'format') ?? '',
    );
    final format =
        KernelManifestFormat.values
            .where((value) => value.name == formatValue)
            .firstOrNull ??
        KernelManifestFormat.plain;
    final provider = mode == KernelManifestMode.builtIn
        ? url
        : settings.get<String>('kernelManifestProvider', '20770407');
    final storedCustomUrl = settings.get<String>('kernelManifestCustomUrl', '');
    final sourceIds = settings
        .get<List<dynamic>>('kernelManifestSourceIds', const [])
        .whereType<String>()
        .toList();
    return KernelManifestSettings(
      mode: mode,
      provider: provider,
      customUrl: mode == KernelManifestMode.custom && storedCustomUrl.isEmpty
          ? url
          : storedCustomUrl,
      customHeader: header,
      format: format,
      failover: failover,
      sourceIds: sourceIds,
    );
  }

  KernelTomlChannelSettings get tomlChannelSettings =>
      KernelTomlChannelSettings(
        repository: ReleaseRepository.parse(
          settings.get<String>(
            'kernelTomlRepository',
            kernelDefaultTomlRepository,
          ),
        ).value,
        channel: settings.get<String>('kernelTomlChannel', 'main'),
        mode:
            KernelTomlChannelMode.values
                .where(
                  (value) =>
                      value.name ==
                      settings.get<String>(
                        'kernelTomlChannelMode',
                        KernelTomlChannelMode.directory.name,
                      ),
                )
                .firstOrNull ??
            KernelTomlChannelMode.directory,
      );

  Future<void> saveTomlChannelSettings(KernelTomlChannelSettings value) async {
    final normalized = KernelTomlChannelSettings(
      repository: ReleaseRepository.parse(value.repository).value,
      channel: value.channel.trim(),
      mode: value.mode,
    );
    if (value.mode == KernelTomlChannelMode.directory &&
        !RegExp(r'^[A-Za-z0-9_.\-/]+$').hasMatch(value.channel)) {
      throw const FormatException('Invalid metadata branch');
    }
    await KernelConfig(installRoot)
        .update('remote', {'url_template': normalized.urlTemplate});
    await settings.set('kernelTomlRepository', normalized.repository);
    await settings.set('kernelTomlChannel', value.channel.trim());
    await settings.set('kernelTomlChannelMode', value.mode.name);
    notifyListeners();
  }

  Future<void> saveManifestSettings(KernelManifestSettings value) async {
    if (value.mode == KernelManifestMode.custom) {
      final uri = Uri.tryParse(value.customUrl);
      if (uri == null ||
          !{'http', 'https'}.contains(uri.scheme) ||
          !value.customUrl.contains(RegExp(r'\{(?:gid|manifestId)\}'))) {
        throw const FormatException(
          'Custom manifest URL must include {gid} or {manifestId}',
        );
      }
    }
    if (value.mode == KernelManifestMode.localProxy &&
        value.sourceIds.isEmpty) {
      throw const FormatException(
        'Select at least one manifest request-code source',
      );
    }
    final fallbackProvider = kernelManifestProviders.containsKey(value.provider)
        ? value.provider
        : '20770407';
    await settings.set('kernelManifestMode', value.mode.name);
    await settings.set('kernelManifestProvider', fallbackProvider);
    await settings.set('kernelManifestCustomUrl', value.customUrl.trim());
    await settings.set('kernelManifestCustomHeader', value.customHeader.trim());
    await settings.set('kernelManifestFormat', value.format.name);
    await settings.set('kernelManifestFailover', value.failover);
    await settings.set('kernelManifestSourceIds', value.sourceIds);
    final url = switch (value.mode) {
      KernelManifestMode.builtIn => fallbackProvider,
      KernelManifestMode.custom ||
      KernelManifestMode.localProxy => fallbackProvider,
    };
    final file = _kernelTomlFile;
    if (file == null) {
      throw StateError('Select your Steam folder first');
    }
    await KernelConfig(installRoot)
        .update('manifest', {'url': url, 'failover': value.failover});
    if (value.mode == KernelManifestMode.builtIn) {
      await _removeManifestLuaBridge();
    } else {
      await ensureManifestProxy();
    }
    notifyListeners();
  }

  Future<void> syncManifestConfiguration() async {
    final value = await readManifestSettings();
    if (value.mode == KernelManifestMode.builtIn) {
      await _removeManifestLuaBridge();
    } else {
      await ensureManifestProxy();
    }
    await _syncInstallationModeFlag();
  }

  Future<void> _syncInstallationModeFlag() async {
    final root = installRoot;
    if (root.isEmpty) return;
    final file = File(p.join(root, 'opensteamtool.toml'));
    if (!await file.exists() &&
        installMode != KernelInstallMode.dedicatedDirectory) {
      return;
    }
    await KernelConfig(root).update('diversion', {
      'enabled': installMode == KernelInstallMode.dedicatedDirectory,
    });
  }

  Future<void> ensureManifestProxy() async {
    await _installManifestLuaBridge();
    if (_manifestProxyServer != null) return;
    final server = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      47831,
      shared: false,
    );
    _manifestProxyServer = server;
    server.listen((request) {
      unawaited(_handleManifestProxy(request));
    });
  }

  Future<void> _handleManifestProxy(HttpRequest request) async {
    final response = request.response;
    try {
      if (request.method != 'GET' || request.uri.pathSegments.length != 4) {
        response.statusCode = HttpStatus.notFound;
        return;
      }
      final segments = request.uri.pathSegments;
      final appId = int.tryParse(segments[1]);
      final depotId = int.tryParse(segments[2]);
      final gid = segments[3];
      if (segments.first != 'manifest' ||
          appId == null ||
          appId <= 0 ||
          depotId == null ||
          depotId <= 0 ||
          !RegExp(r'^[1-9]\d*$').hasMatch(gid)) {
        response.statusCode = HttpStatus.badRequest;
        return;
      }
      final code = await fetchManifestCode(
        appId: appId,
        depotId: depotId,
        gid: gid,
      );
      response.headers.contentType = ContentType.text;
      response.write(code);
    } catch (error) {
      response.statusCode = HttpStatus.badGateway;
      response.write('$error');
    } finally {
      await response.close();
    }
  }

  Future<String> fetchManifestCode({
    required int appId,
    required int depotId,
    required String gid,
  }) async {
    final config = await readManifestSettings();
    if (config.mode == KernelManifestMode.builtIn) {
      final preferred = config.provider;
      final providers = [
        preferred,
        if (config.failover)
          ...kernelManifestProviders.keys.where((value) => value != preferred),
      ];
      Object? lastError;
      for (final provider in providers) {
        final endpoint = _builtInManifestUrl(provider, appId, depotId, gid);
        if (endpoint == null) continue;
        try {
          final response = await _client
              .get(endpoint, headers: _manifestHeaders(config, provider))
              .timeout(const Duration(seconds: 15));
          if (response.statusCode != 200) {
            throw HttpException(
              'Manifest provider HTTP ${response.statusCode}',
              uri: endpoint,
            );
          }
          final code = _manifestCodeAuto(response.body);
          if (code != null) return code;
          throw const FormatException('Manifest provider returned no code');
        } catch (error) {
          lastError = error;
        }
      }
      throw StateError(
        'No manifest provider returned a valid code: $lastError',
      );
    }
    if (config.mode == KernelManifestMode.localProxy) {
      Object? lastError;
      for (final sourceId in config.sourceIds) {
        try {
          final code = await _resolveManifestRequestCode(
            sourceId: sourceId,
            appId: appId,
            depotId: depotId,
            gid: gid,
          );
          if (code != null) return code;
          lastError = StateError('$sourceId returned no request code');
        } catch (error) {
          lastError = error;
        }
        if (!config.failover) break;
      }
      throw StateError(
        'No manifest content source returned a valid request code: $lastError',
      );
    }
    final endpoint = Uri.tryParse(
      _manifestUrl(config.customUrl, appId, depotId, gid),
    );
    if (endpoint == null || !endpoint.hasAuthority) {
      throw const FormatException('Manifest source URL is not configured');
    }
    final response = await _client
        .get(endpoint, headers: _manifestHeaders(config))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw HttpException(
        'Manifest source HTTP ${response.statusCode}',
        uri: endpoint,
      );
    }
    final code = _manifestCode(response.body, config.format);
    if (code == null) {
      throw const FormatException('Manifest source returned no code');
    }
    return code;
  }

  Map<String, String> _manifestHeaders(
    KernelManifestSettings config, [
    String? provider,
  ]) {
    final headers = <String, String>{
      'User-Agent': 'FlSteamLua',
      'Accept': 'application/vnd.github+json',
    };
    if (provider == 'manifestdex') {
      headers['User-Agent'] = 'ManifestDeX/1.0';
    }
    if (config.mode != KernelManifestMode.builtIn &&
        config.customHeader.trim().isNotEmpty) {
      final split = config.customHeader.indexOf(':');
      if (split > 0) {
        headers[config.customHeader.substring(0, split).trim()] = config
            .customHeader
            .substring(split + 1)
            .trim();
      }
    }
    return headers;
  }

  Uri? _builtInManifestUrl(
    String provider,
    int appId,
    int depotId,
    String gid,
  ) {
    final template = switch (provider) {
      '20770407' => 'https://20770407.xyz/manifest/{depotId}/{gid}',
      'opensteamtool' => 'https://manifest.opensteamtool.com/{gid}',
      'steamrun' => 'https://manifest.steam.run/api/manifest/{gid}',
      'wudrm' => 'http://gmrc.wudrm.com/manifest/{gid}',
      'SDM' => 'https://steamapi.993499094.xyz/manifest/{depotId}/{gid}',
      'manifestdex' => 'https://manifest.manifestdex.com/{gid}',
      _ => null,
    };
    return template == null
        ? null
        : Uri.tryParse(_manifestUrl(template, appId, depotId, gid));
  }

  String _manifestUrl(String template, int appId, int depotId, String gid) =>
      template
          .replaceAll('{gid}', Uri.encodeComponent(gid))
          .replaceAll('{manifestId}', Uri.encodeComponent(gid))
          .replaceAll('{appId}', '$appId')
          .replaceAll('{appid}', '$appId')
          .replaceAll('{depotId}', '$depotId')
          .replaceAll('{depotid}', '$depotId');

  String? _manifestCode(String body, KernelManifestFormat format) {
    final text = body.trim();
    if (format == KernelManifestFormat.plain) {
      return RegExp(r'^[1-9]\d*$').hasMatch(text) ? text : null;
    }
    return _jsonManifestCode(text);
  }

  String? _manifestCodeAuto(String body) {
    final text = body.trim();
    if (RegExp(r'^[1-9]\d*$').hasMatch(text)) return text;
    return _jsonManifestCode(text);
  }

  String? _jsonManifestCode(String text) {
    try {
      final value = jsonDecode(text);
      if (value is Map) {
        for (final key in ['content', 'manifestId', 'manifest_id', 'code']) {
          final code = value[key]?.toString().trim();
          if (code != null && RegExp(r'^[1-9]\d*$').hasMatch(code)) {
            return code;
          }
        }
      }
    } on FormatException {
      // Fall through to the content regex for non-standard JSON wrappers.
    }
    final match = RegExp(r'"content"\s*:\s*"([1-9]\d*)"').firstMatch(text);
    return match?.group(1);
  }

  static String? _tomlValue(String source, String section, String key) {
    final table = KernelConfig.decode(source)[section];
    return table is Map ? table[key]?.toString() : null;
  }

  Future<SteamDllTomlInfo?> detectSteamDllInfo() async {
    final steam = settings.steamPath;
    if (steam.isEmpty) return null;
    final client = File(p.join(steam, 'steamclient64.dll'));
    final ui = File(p.join(steam, 'steamui.dll'));
    if (!await client.exists() || !await ui.exists()) return null;
    final clientSha = (await sha256.bind(client.openRead()).first).toString();
    final uiSha = (await sha256.bind(ui.openRead()).first).toString();
    return SteamDllTomlInfo(
      clientSha: clientSha,
      uiSha: uiSha,
      clientSize: await client.length(),
      uiSize: await ui.length(),
      buildId: await _readInstalledBuildId(steam),
    );
  }

  Future<String> _requireStoppedSteam() async {
    final steam = settings.steamPath;
    if (steam.isEmpty || !await File(p.join(steam, 'steam.exe')).exists()) {
      throw StateError('Set a valid Steam folder containing steam.exe first');
    }
    if (await _isSteamRunning()) {
      throw const SteamRunningException();
    }
    final install = installRoot;
    if (install.isEmpty || !p.isAbsolute(install)) {
      throw StateError('Kernel installation directory is unavailable');
    }
    for (final name in await _existingManaged(install)) {
      await _assertRegularFile(File(p.join(install, name)));
    }
    return steam;
  }

  Future<void> _assertRegularFile(File file) async {
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type != FileSystemEntityType.file) {
      throw FileSystemException(
        'Kernel target is not a regular file',
        file.path,
      );
    }
  }

  List<String> get _managedNames => [
    for (final base in [
      'OpenSteamTool.dll',
      for (final entry in InjectionEntry.values) ...entry.files,
    ])
      for (final suffix in _suffixes) '${_managedPath(base)}$suffix',
  ];

  static String _managedPath(String value) => p.joinAll(value.split('/'));

  Future<List<String>> _existingForeignKernelFiles(String steam) async {
    final result = <String>{};
    for (final name in _foreignKernelFiles.keys) {
      final path = p.joinAll(name.split('/'));
      if (await FileSystemEntity.type(
            p.join(steam, path),
            followLinks: false,
          ) ==
          FileSystemEntityType.file) {
        result.add(path);
      }
    }
    await for (final entity in Directory(steam).list(followLinks: false)) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (RegExp(r'^greenluma.*\.dll$', caseSensitive: false).hasMatch(name)) {
        result.add(name);
      }
    }
    return result.toList()..sort();
  }

  static String _foreignKernelOwner(String name) {
    final normalized = name.replaceAll('\\', '/');
    final known = _foreignKernelFiles[normalized];
    if (known != null) return known;
    return RegExp(
          r'^greenluma.*\.dll$',
          caseSensitive: false,
        ).hasMatch(p.basename(normalized))
        ? 'GreenLuma'
        : 'Unknown';
  }

  Future<void> _removeForeignKernelFiles(
    String steam, {
    TaskContext? context,
  }) async {
    for (final name in await _existingForeignKernelFiles(steam)) {
      context?.checkCancelled();
      final file = File(p.join(steam, name));
      await _assertRegularFile(file);
      context?.report(_texts.kernelProgressRemovingConflict(name));
      await file.delete();
    }
  }

  Future<List<String>> _existingManaged(String steam) async {
    final result = <String>[];
    for (final name in _managedNames) {
      if (await FileSystemEntity.type(
            p.join(steam, name),
            followLinks: false,
          ) !=
          FileSystemEntityType.notFound) {
        result.add(name);
      }
    }
    return result;
  }

  List<InjectionEntry> _availableInjectionEntries(Iterable<String> files) {
    final normalized = files.map(_managedPath).toSet();
    return [
      for (final entry in InjectionEntry.values)
        if (entry.files.any((name) {
          final path = _managedPath(name);
          return _suffixes.any((suffix) => normalized.contains('$path$suffix'));
        }))
          entry,
    ];
  }

  bool _entryPresentOnDisk(String steam, InjectionEntry entry) =>
      entry.files.any((name) {
        final path = _managedPath(name);
        return _suffixes.any(
          (suffix) => File(p.join(steam, '$path$suffix')).existsSync(),
        );
      });

  bool _entryActiveOnDisk(String steam, InjectionEntry entry) => entry.files
      .any((name) => File(p.join(steam, _managedPath(name))).existsSync());

  bool _backupEntryPresentOnDisk(String steam) =>
      _entryPresentOnDisk(steam, InjectionEntry.xinput1_4);

  bool _backupEntryEnabledOnDisk(String steam) {
    if (_entryActiveOnDisk(steam, InjectionEntry.xinput1_4)) return true;
    return InjectionEntry.xinput1_4.files.any(
      (name) => File(p.join(steam, '${_managedPath(name)}.off')).existsSync(),
    );
  }

  InjectionEntry? _currentInjectionEntry(String steam) {
    final available = [
      for (final entry in InjectionEntry.values)
        if (!entry.isBackup && _entryPresentOnDisk(steam, entry)) entry,
    ];
    if (available.isEmpty) return null;
    final active = available
        .where((entry) => _entryActiveOnDisk(steam, entry))
        .toList();
    if (active.length == 1) return active.single;
    final stored = settings.get<String>('kernelInjectionMode', '');
    final storedEntry = InjectionEntry.values
        .where((entry) => !entry.isBackup && entry.name == stored)
        .firstOrNull;
    if (storedEntry != null && available.contains(storedEntry)) {
      return storedEntry;
    }
    if (active.isNotEmpty) return active.first;
    final off = available.where(
      (entry) => entry.files.any(
        (name) => File(p.join(steam, '${_managedPath(name)}.off')).existsSync(),
      ),
    );
    return off.firstOrNull ?? available.first;
  }

  Future<void> _normalizeEntry(
    String steam,
    InjectionEntry? mainEntry, {
    required bool backupEntryEnabled,
  }) async {
    if (mainEntry != null) {
      if (mainEntry.isBackup) {
        throw ArgumentError.value(
          mainEntry,
          'mainEntry',
          'Expected a primary entry',
        );
      }
      final active = await _activateEntry(
        steam,
        mainEntry.files.map(_managedPath).toList(),
      );
      if (active == null) {
        throw StateError(
          'Package is missing required entry ${mainEntry.fileName}',
        );
      }
    }
    for (final entry in InjectionEntry.values) {
      if (entry.isBackup || entry == mainEntry) continue;
      await _deactivateEntries(steam, entry.files.map(_managedPath).toList());
    }
    if (backupEntryEnabled) {
      final active = await _activateEntry(
        steam,
        InjectionEntry.xinput1_4.files.map(_managedPath).toList(),
      );
      if (active == null) {
        throw StateError('Package is missing backup entry xinput1_4.dll');
      }
    } else {
      await _deactivateEntries(
        steam,
        InjectionEntry.xinput1_4.files.map(_managedPath).toList(),
      );
    }
    await settings.set('kernelInjectionMode', mainEntry?.name ?? '');
  }

  Future<String?> _activateEntry(String steam, List<String> names) async {
    for (final name in names) {
      final active = File(p.join(steam, _managedPath(name)));
      if (await active.exists()) {
        for (final suffix in const ['.disabled', '.off']) {
          final inactive = File('${active.path}$suffix');
          if (await inactive.exists()) await inactive.delete();
        }
        return name;
      }
    }
    for (final name in names) {
      final active = File(p.join(steam, _managedPath(name)));
      for (final suffix in const ['.disabled', '.off']) {
        final inactive = File('${active.path}$suffix');
        if (await inactive.exists()) {
          await inactive.rename(active.path);
          return name;
        }
      }
    }
    return null;
  }

  Future<void> _deactivateEntries(String steam, List<String> names) async {
    for (final name in names) {
      final active = File(p.join(steam, _managedPath(name)));
      final disabled = File('${active.path}.disabled');
      final off = File('${active.path}.off');
      if (await active.exists()) {
        if (await disabled.exists()) await disabled.delete();
        await active.rename(disabled.path);
      }
      if (await off.exists() && !await disabled.exists()) {
        await off.rename(disabled.path);
      }
    }
  }

  Future<KernelBackup> _createBackup(
    String steam,
    String reason, {
    bool includeForeignKernels = false,
  }) async {
    final id =
        '${DateTime.now().microsecondsSinceEpoch}-${_key(reason).substring(0, 6)}';
    final directory = Directory(p.join(_backupDir, id));
    await directory.create(recursive: true);
    final files = {
      ...await _existingManaged(steam),
      if (includeForeignKernels) ...await _existingForeignKernelFiles(steam),
    }.toList()..sort();
    for (final name in files) {
      final file = File(p.join(steam, name));
      await _assertRegularFile(file);
      final target = File(p.join(directory.path, name));
      await target.parent.create(recursive: true);
      await file.copy(target.path);
    }
    final now = DateTime.now();
    final backup = KernelBackup(
      id: id,
      createdAt: now,
      reason: reason,
      files: files,
      activePackageId: _activePackageId,
      protectedFromCleanup: true,
    );
    await _writeBackupManifest(backup, protectedFromCleanup: true);
    return backup;
  }

  Future<void> _writeBackupManifest(
    KernelBackup backup, {
    required bool protectedFromCleanup,
  }) => _atomicJson(File(p.join(_backupDir, backup.id, 'snapshot.json')), {
    'id': backup.id,
    'createdAt': backup.createdAt.toIso8601String(),
    'reason': backup.reason,
    'files': backup.files,
    'activeId': backup.activePackageId,
    'protectedFromCleanup': protectedFromCleanup,
  });

  Future<void> _completeBackup(KernelBackup backup) async {
    // Retention is housekeeping after a committed operation. Its failure must
    // never roll an installed/restored kernel back to the previous version.
    try {
      await _writeBackupManifest(backup, protectedFromCleanup: false);
      await _pruneBackups(keepId: backup.id);
    } catch (error) {
      _warnings.add(
        localizationsFor(settings.language).kernelBackupCleanupFailed('$error'),
      );
    }
  }

  Future<int> _pruneBackups({String? keepId}) async {
    _backups = await _readBackups();
    final candidates = _backups
        .where((backup) => !backup.protectedFromCleanup)
        .toList();
    final keep = <String>{?keepId};
    for (final backup in candidates) {
      if (keep.length >= backupRetentionCount) break;
      keep.add(backup.id);
    }
    var removed = 0;
    for (final backup in candidates) {
      if (keep.contains(backup.id)) continue;
      await _deleteBackupDirectory(backup);
      _backups.remove(backup);
      removed++;
    }
    return removed;
  }

  Future<void> _deleteBackupDirectory(KernelBackup backup) async {
    final directory = Directory(p.join(_backupDir, backup.id));
    final root = await Directory(_backupDir).resolveSymbolicLinks();
    final target = await directory.resolveSymbolicLinks();
    if (await FileSystemEntity.type(directory.path, followLinks: false) !=
            FileSystemEntityType.directory ||
        !p.equals(p.dirname(target), root)) {
      throw FileSystemException(
        'Backup is outside the backup directory',
        target,
      );
    }
    // Directory.delete removes links inside the snapshot without following them.
    await directory.delete(recursive: true);
  }

  Future<List<KernelBackup>> _readBackups() async {
    final result = <KernelBackup>[];
    final rootType = await FileSystemEntity.type(
      _backupDir,
      followLinks: false,
    );
    if (rootType == FileSystemEntityType.notFound) return result;
    if (rootType != FileSystemEntityType.directory) {
      throw FileSystemException(
        'Backup directory is not a regular directory',
        _backupDir,
      );
    }
    await for (final entry in Directory(_backupDir).list(followLinks: false)) {
      if (entry is! Directory) continue;
      final file = File(p.join(entry.path, 'snapshot.json'));
      if (!await file.exists()) continue;
      try {
        await _assertRegularFile(file);
        final json =
            jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        final id = json['id'] as String;
        final files = (json['files'] as List).cast<String>();
        if (id != p.basename(entry.path) ||
            files.any((name) => !_isRestorableBackupFile(name))) {
          throw const FormatException('Invalid kernel backup manifest');
        }
        result.add(
          KernelBackup(
            id: id,
            createdAt: DateTime.parse(json['createdAt'] as String),
            reason: json['reason'] as String,
            files: files,
            activePackageId: json['activeId'] as String?,
            protectedFromCleanup:
                json['protectedFromCleanup'] as bool? ?? false,
          ),
        );
      } catch (error) {
        _warnings.add('Invalid backup ${p.basename(entry.path)}: $error');
      }
    }
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  Future<void> _applyBackup(String steam, KernelBackup backup) async {
    final contents = <String, List<int>>{};
    for (final name in backup.files) {
      final file = File(p.join(_backupDir, backup.id, name));
      await _assertRegularFile(file);
      contents[name] = await file.readAsBytes();
    }
    for (final name in {...await _existingManaged(steam), ...backup.files}) {
      final file = File(p.join(steam, name));
      if (await file.exists()) {
        await _assertRegularFile(file);
        await file.delete();
      }
    }
    for (final entry in contents.entries) {
      await _writeFile(File(p.join(steam, entry.key)), entry.value);
    }
    await _writeState(backup.activePackageId);
  }

  bool _isRestorableBackupFile(String name) {
    final normalized = p.normalize(name);
    if (p.isAbsolute(normalized) ||
        normalized == '..' ||
        normalized.startsWith('..${p.separator}')) {
      return false;
    }
    if (_managedNames.contains(normalized)) return true;
    final portable = normalized.replaceAll('\\', '/');
    if (_foreignKernelFiles.containsKey(portable)) return true;
    return p.dirname(normalized) == '.' &&
        RegExp(
          r'^greenluma.*\.dll$',
          caseSensitive: false,
        ).hasMatch(normalized);
  }

  Future<void> _detectInstalled() async {
    final root = installRoot;
    if (root.isEmpty || !await Directory(root).exists()) {
      _installed = const KernelInstallation();
      _reconcileUpdateInfo();
      return;
    }
    final files = await _existingManaged(root);
    final available = _availableInjectionEntries(files);
    final activeMain = available
        .where((entry) => !entry.isBackup && _hasActiveEntry(files, entry))
        .toList();
    final backupActive = _hasActiveEntry(files, InjectionEntry.xinput1_4);
    final backupEnabled =
        backupActive ||
        InjectionEntry.xinput1_4.files.any(
          (name) => files.contains('${_managedPath(name)}.off'),
        );
    final conflict = activeMain.length > 1;
    InjectionEntry? selected;
    if (activeMain.length == 1) {
      selected = activeMain.single;
    } else {
      final stored = settings.get<String>('kernelInjectionMode', '');
      selected = available
          .where((entry) => !entry.isBackup && entry.name == stored)
          .firstOrNull;
      selected ??= activeMain.firstOrNull;
      selected ??= available.where((entry) => !entry.isBackup).firstOrNull;
    }
    final bodyPresent =
        files.contains('OpenSteamTool.dll') ||
        files.contains('OpenSteamTool.dll.off');
    final disabled = files.contains('OpenSteamTool.dll.off');
    final core = File(
      p.join(
        root,
        files.contains('OpenSteamTool.dll')
            ? 'OpenSteamTool.dll'
            : 'OpenSteamTool.dll.off',
      ),
    );
    String? localVersion;
    if (await core.exists()) {
      final bytes = await core.readAsBytes();
      localVersion = await Isolate.run(() => _extractVersion(bytes));
    }
    final external = installMode == KernelInstallMode.dedicatedDirectory;
    final entryState = external && bodyPresent && !disabled
        ? InjectionEntryState.external
        : conflict
        ? InjectionEntryState.conflict
        : activeMain.isNotEmpty || backupActive
        ? InjectionEntryState.active
        : InjectionEntryState.none;
    _installed = KernelInstallation(
      installed: bodyPresent,
      enabled:
          bodyPresent &&
          !disabled &&
          (external || !conflict && (activeMain.isNotEmpty || backupActive)),
      entryState: entryState,
      injectionEntry: selected,
      availableInjectionEntries: available,
      backupEntryEnabled: backupEnabled,
      version: localVersion,
      files: files,
    );
    _reconcileUpdateInfo();
  }

  void _reconcileUpdateInfo() {
    final info = _updateInfo;
    if (info == null) return;
    final local = _installed.version;
    _updateInfo = KernelUpdateInfo(
      localVersion: local,
      package: info.package,
      hasUpdate: local == null || _isVersionOlder(local, info.package.version),
    );
  }

  static bool _hasActiveEntry(List<String> files, InjectionEntry entry) =>
      entry.files.any((name) => files.contains(_managedPath(name)));

  static String? _extractVersion(List<int> bytes) {
    final legacy = _legacyVersionHashes[sha256.convert(bytes).toString()];
    if (legacy != null) return legacy;
    const marker = [255, 255, 255, 255, 0, 0, 0, 0];
    for (var i = 0; i <= bytes.length - marker.length - 1; i++) {
      var matches = true;
      for (var j = 0; j < marker.length; j++) {
        if (bytes[i + j] != marker[j]) {
          matches = false;
          break;
        }
      }
      if (!matches) continue;
      final start = i + marker.length;
      var end = start;
      while (end < bytes.length && bytes[end] != 0 && end - start < 64) {
        end++;
      }
      final text = ascii.decode(bytes.sublist(start, end), allowInvalid: true);
      if (RegExp(r'^v?\d+\.\d+\.\d+').hasMatch(text)) return text;
    }
    return null;
  }

  Future<void> _writeState(String? id) async {
    await _atomicJson(_stateFile, {'activeId': id});
    _activePackageId = id;
  }

  Future<void> _writeMeta(KernelPackage package) =>
      _atomicJson(File(_metaPath(package.id)), package.toJson());

  Future<void> _atomicJson(File file, Map<String, dynamic> json) =>
      _atomicBytes(
        file,
        utf8.encode(const JsonEncoder.withIndent('  ').convert(json)),
      );

  Future<void> _atomicBytes(File file, List<int> bytes) async {
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    try {
      await temp.writeAsBytes(bytes, flush: true);
      await temp.rename(file.path);
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }

  void _replacePackage(KernelPackage package) {
    _packages.removeWhere((item) => item.id == package.id);
    _packages.add(package);
    _sortPackages();
  }

  void _sortPackages() => _packages.sort((a, b) {
    if (a.source != b.source) return a.source == KernelSource.local ? -1 : 1;
    if (a.source == KernelSource.official) {
      // Download time says when a package was cached, not which release is newer.
      final version = _compareVersions(b.version, a.version);
      if (version != 0) return version;
      return (b.publishedAt ?? DateTime(1970)).compareTo(
        a.publishedAt ?? DateTime(1970),
      );
    }
    return (b.publishedAt ?? b.importedAt ?? DateTime(1970)).compareTo(
      a.publishedAt ?? a.importedAt ?? DateTime(1970),
    );
  });

  Future<String?> _readInstalledBuildId(String steam) async {
    final manifests =
        [
          File(p.join(steam, 'package', 'steam_client_win64.manifest')),
          File(
            p.join(steam, 'package', 'steam_client_publicbeta_win64.manifest'),
          ),
        ].where((file) => file.existsSync()).toList()..sort(
          (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
        );
    final versionPattern = RegExp(r'"version"\s+"(\d+)"');
    for (final manifest in manifests) {
      try {
        final match = versionPattern.firstMatch(await manifest.readAsString());
        if (match != null) return match.group(1);
      } catch (_) {}
    }
    try {
      final log = File(p.join(steam, 'logs', 'connection_log.txt'));
      if (!await log.exists()) return null;
      final pattern = RegExp(r'Client version:\s*(\d+)');
      String? latest;
      for (final line in await log.readAsLines()) {
        final match = pattern.firstMatch(line);
        if (match != null) latest = match.group(1);
      }
      return latest;
    } catch (_) {
      return null;
    }
  }

  bool _isVersionOlder(String local, String remote) =>
      _compareVersions(local, remote) < 0;

  static int _compareVersions(String leftVersion, String rightVersion) {
    List<int> parts(String value) =>
        RegExp(r'\d+')
            .allMatches(value)
            .map((match) => int.parse(match.group(0)!))
            .toList();
    final current = parts(leftVersion.trim().replaceFirst(RegExp('^[vV]'), ''));
    final next = parts(rightVersion.trim().replaceFirst(RegExp('^[vV]'), ''));
    final length = current.length > next.length ? current.length : next.length;
    for (var index = 0; index < length; index++) {
      final left = index < current.length ? current[index] : 0;
      final right = index < next.length ? next[index] : 0;
      if (right != left) return left.compareTo(right);
    }
    return 0;
  }

  @override
  void notifyListeners() =>
      ResourceCoordinator.shared.publish(super.notifyListeners);

  Future<T> _exclusive<T>(Future<T> Function() operation) {
    final steam = steamRoot;
    final dedicated = dedicatedRoot;
    final mode = installMode;
    String normalized(String root) {
      final path = p.normalize(p.absolute(root));
      return Platform.isWindows ? path.toLowerCase() : path;
    }

    return ResourceCoordinator.shared.run(
      [
        if (steam.isNotEmpty) ...[
          ResourceAccess.write(ResourceScope.file(steam)),
          ResourceAccess.write(LuaResources.root(normalized(steam))),
        ],
        ResourceAccess.write(ResourceScope.file(dedicated)),
        ResourceAccess.write(LuaResources.root(normalized(dedicated))),
        ResourceAccess.write(ResourceScope.file(_packagesDir)),
        ResourceAccess.write(
          ResourceScope.file(p.join(paths.defaultRoot, 'settings.json')),
        ),
      ],
      () {
        if (steamRoot != steam ||
            dedicatedRoot != dedicated ||
            installMode != mode) {
          throw StateError(_texts.kernelInstallationChanged);
        }
        return operation();
      },
    );
  }

  @override
  void dispose() {
    _signatureUpdates?.dispose();
    for (final controller in _familySharing.values) {
      controller.dispose();
    }
    final proxy = _manifestProxyServer;
    _manifestProxyServer = null;
    if (proxy != null) unawaited(proxy.close(force: true));
    if (_ownsClient) _client.close();
    super.dispose();
  }
}
