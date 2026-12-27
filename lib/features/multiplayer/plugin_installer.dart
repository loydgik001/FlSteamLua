import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../core/download_manager.dart';
import '../../core/path_links.dart';
import '../../core/release_repository.dart';
import '../../core/task_center.dart';
import '../../l10n/localization.dart';
import '../network/network_preferences.dart';
import '../patching/patching_service.dart' show validateArchivePath;
import '../tasks/progress_task_activity.dart';
import 'multiplayer_service.dart';

const _receipt = '.flsteamlua-release.json';
const _maxZipBytes = 256 * 1024 * 1024;

enum PluginInstallError implements Exception {
  invalidRepository,
  missingRelease,
  rateLimited,
  download,
  package,
  conflict,
  locked;

  String message(AppLocalizations text) => switch (this) {
    invalidRepository => text.mpInvalidRepo,
    missingRelease => text.mpReleaseMissing,
    rateLimited => text.mpGithubRateLimited,
    download => text.mpDownloadFailed,
    package => text.mpPackageInvalid,
    conflict => text.mpPluginConflict,
    locked => text.mpPluginLocked,
  };
}

enum PluginInstallResult { installed, updated, current, cancelled }

enum _PluginOperation { github, local, uninstall }

typedef PluginOrigin = ({
  ReleaseRepository repository,
  String tag,
  int assetId,
});
typedef PluginPreview = ({
  MultiplayerPlugin plugin,
  MultiplayerPlugin? previous,
  String source,
  String? releaseTag,
  String destination,
  Future<void> cancelled,
});
typedef ConfirmPlugin = Future<bool> Function(PluginPreview preview);

extension PluginPreviewState on PluginPreview {
  bool get replacing => previous != null;
}

class PluginInstaller {
  PluginInstaller(this.service, [this._client]);

  final MultiplayerService service;
  final http.Client? _client;
  AppLocalizations get _text => localizationsFor(service.settings.language);
  bool get busy =>
      service.tasks.activities.any((task) => task.details is _PluginOperation);
  String get _bundled =>
      p.join(p.dirname(service.engine), 'data', 'multiplayer');

  Future<T> _run<T>(
    _PluginOperation operation,
    String title,
    Future<T> Function(TaskContext) action,
  ) async {
    if (busy) throw PluginInstallError.locked;
    return service.tasks.run(
      title,
      (task) async {
        try {
          task.checkCancelled();
          _checkIdle();
          return await action(task);
        } on TaskCancelled {
          task.report(_text.operationCancelled);
          rethrow;
        } on PluginInstallError catch (error) {
          task.log(error.message(_text));
          rethrow;
        } on MultiplayerFailure catch (error) {
          task.log(switch (error.code) {
            'manifest' => _text.mpPackageInvalid,
            'runtime' => _text.mpRuntimeError,
            _ => _text.mpProtocolError,
          });
          rethrow;
        }
      },
      details: operation,
      activity: operation == _PluginOperation.github
          ? ProgressTaskActivity.download
          : ProgressTaskActivity.update,
    );
  }

  bool isExternal(MultiplayerPlugin plugin) {
    final root = p.dirname(p.dirname(plugin.path));
    return p.equals(root, service.pluginFolder) && !p.equals(root, _bundled);
  }

  Future<PluginOrigin?> origin(MultiplayerPlugin plugin) async {
    final file = File(p.join(p.dirname(plugin.path), _receipt));
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await file.length() > 4096) {
      return null;
    }
    try {
      if (jsonDecode(await file.readAsString()) case {
        'repository': final String slug,
        'tag': final String tag,
        'assetId': final int id,
      }) {
        final repository = ReleaseRepository.tryParse(slug);
        if (repository != null &&
            repository.host == RepositoryHost.github &&
            _validTag(tag) &&
            id > 0) {
          return (repository: repository, tag: tag, assetId: id);
        }
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  Future<PluginInstallResult> installGithub(
    String input, {
    required ConfirmPlugin confirm,
    MultiplayerPlugin? target,
  }) {
    final repository = ReleaseRepository.tryParse(input);
    final title = target == null ? _text.mpInstallGithub : _text.mpUpdatePlugin;
    return _install(
      _PluginOperation.github,
      repository == null ? title : '$title · ${repository.slug}',
      target: target,
      confirm: confirm,
      prepare: (task, stage) async {
        if (repository == null || repository.host != RepositoryHost.github) {
          throw PluginInstallError.invalidRepository;
        }
        final client = _client ?? NetworkHttpClient(settings: service.settings);
        final downloads = DownloadManager(client);
        try {
          task.report(_text.mpCheckingRelease);
          final release = await _latest(repository, downloads, task);
          task.checkCancelled();
          if (target != null) {
            final previous = await origin(target);
            task.checkCancelled();
            if (previous?.assetId == release.origin.assetId &&
                previous?.repository.slug == repository.slug) {
              return null;
            }
          }
          final zip = File(p.join(stage.path, 'plugin.zip'));
          final label = _text.downloadingPatch(release.url.pathSegments.last);
          task.report(label);
          await downloads.file(
            release.url,
            zip,
            task: task,
            label: label,
            expectedBytes: release.size,
            maxBytes: _maxZipBytes,
            headers: const {'User-Agent': 'FlSteamLua'},
            verify: release.digest == null
                ? null
                : (file) async {
                    task.checkCancelled();
                    task.report(_text.lanVerifying);
                    final hash = await sha256.bind(file.openRead()).single;
                    return 'sha256:$hash' == release.digest;
                  },
          );
          // The ZIP is temporary. Only the installed folder can be opened later.
          task.task.outputPath = null;
          return (
            path: zip.path,
            source: release.url.toString(),
            origin: release.origin,
          );
        } on TaskCancelled {
          rethrow;
        } on FileSystemException {
          rethrow;
        } on PluginInstallError {
          rethrow;
        } on DownloadHttpException catch (error) {
          task.log('HTTP ${error.statusCode}');
          if (error.statusCode == HttpStatus.tooManyRequests ||
              error.statusCode == HttpStatus.forbidden &&
                  error.headers['x-ratelimit-remaining'] == '0') {
            throw PluginInstallError.rateLimited;
          }
          throw PluginInstallError.download;
        } on Exception catch (error) {
          task.checkCancelled();
          task.log(switch (error) {
            TimeoutException() => _text.mpTimeout,
            FormatException() => _text.steamVersionChecksumFailed,
            _ => error.runtimeType.toString(),
          });
          throw PluginInstallError.download;
        } finally {
          if (_client == null) client.close();
        }
      },
    );
  }

  Future<_Release> _latest(
    ReleaseRepository repository,
    DownloadManager downloads,
    TaskContext task,
  ) async {
    final Object? data;
    try {
      final bytes = await downloads.bytes(
        repository.api('/releases/latest'),
        task: task,
        progressEnd: 0,
        headers: repository.headers,
        maxBytes: 4 * 1024 * 1024,
      );
      task.checkCancelled();
      data = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      task.log(_text.mpProtocolError);
      throw PluginInstallError.download;
    }
    if (data is! JsonObject ||
        data['draft'] == true ||
        data['prerelease'] == true) {
      throw PluginInstallError.missingRelease;
    }
    final tag = data['tag_name'];
    final assets = data['assets'];
    if (tag is! String || !_validTag(tag) || assets is! List<dynamic>) {
      throw PluginInstallError.missingRelease;
    }
    final candidates = <_Release>[];
    final windowsX64 = RegExp(
      r'(?:^|[._-])(?:win64|win(?:dows)?[._-]?(?:x64|amd64|x86_64)|(?:x64|amd64|x86_64)[._-](?:pc[._-])?windows)(?:[._-]|$)',
      caseSensitive: false,
    );
    for (final asset in assets) {
      if (asset case {
        'name': final String name,
        'id': final int id,
        'size': final int size,
        'browser_download_url': final String link,
      }) {
        final url = Uri.tryParse(link);
        if (!name.toLowerCase().endsWith('.zip') ||
            !windowsX64.hasMatch(name) ||
            url == null ||
            !repository.ownsReleaseAsset(url) ||
            url.pathSegments.length != 6 ||
            url.pathSegments[4] != tag ||
            url.pathSegments.last != name ||
            id <= 0 ||
            size <= 0 ||
            size > _maxZipBytes) {
          continue;
        }
        final digest = asset['digest'];
        if (digest != null &&
            (digest is! String ||
                !RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(digest))) {
          throw PluginInstallError.download;
        }
        candidates.add((
          origin: (repository: repository, tag: tag, assetId: id),
          url: url,
          size: size,
          digest: digest as String?,
        ));
      }
    }
    if (candidates.length != 1) throw PluginInstallError.missingRelease;
    return candidates.single;
  }

  Future<PluginInstallResult> installLocal(
    String path, {
    required ConfirmPlugin confirm,
    MultiplayerPlugin? target,
  }) {
    final source = p.absolute(path);
    final title = target == null ? _text.mpInstallPlugin : _text.mpUpdatePlugin;
    return _install(
      _PluginOperation.local,
      '$title · ${p.basename(source)}',
      target: target,
      confirm: confirm,
      prepare: (_, _) async => (path: source, source: source, origin: null),
    );
  }

  Future<PluginInstallResult> _install(
    _PluginOperation operation,
    String title, {
    required MultiplayerPlugin? target,
    required ConfirmPlugin confirm,
    required _PreparePackage prepare,
  }) async {
    try {
      return await _run(
        operation,
        title,
        (task) => _installPackage(task, target, confirm, prepare),
      );
    } on TaskCancelled {
      return PluginInstallResult.cancelled;
    }
  }

  Future<PluginInstallResult> _installPackage(
    TaskContext task,
    MultiplayerPlugin? target,
    ConfirmPlugin confirm,
    _PreparePackage prepare,
  ) async {
    final root = Directory(service.pluginFolder);
    if (await pathContainsLink(root.path) || p.equals(root.path, _bundled)) {
      throw PluginInstallError.conflict;
    }
    await root.create(recursive: true);
    // Keep staged manifests and backups outside the live catalog, on the same volume.
    final stage = await root.parent.createTemp('.multiplayer-');
    final backup = Directory(p.join(stage.path, 'previous'));
    var rollbackPending = false;
    try {
      task.checkCancelled();
      final package = await prepare(task, stage);
      task.checkCancelled();
      if (package == null) {
        task.report(_text.mpPluginCurrent);
        return PluginInstallResult.current;
      }
      task.report(_text.mpCheckingPackage);
      final payload = await _stage(package.path, stage);
      task.checkCancelled();
      if (package.origin case final origin?) {
        await File(p.join(payload.path, _receipt)).writeAsString(
          jsonEncode({
            'repository': origin.repository.slug,
            'tag': origin.tag,
            'assetId': origin.assetId,
          }),
        );
      }
      final plugin = await service.inspectPlugin(payload.parent.path);
      task.checkCancelled();
      _checkIdle();
      final previous = service.plugins
          .where((item) => item.id == plugin.id)
          .firstOrNull;
      if ((target != null && previous != target) ||
          (previous != null && !isExternal(previous))) {
        throw PluginInstallError.conflict;
      }
      final destination = previous == null
          ? p.join(root.path, validateArchivePath(plugin.id))
          : p.dirname(previous.path);
      task.report('${_text.mpConfirmInstall} · ${plugin.id}');
      await _confirm(
        task,
        (cancelled) => confirm((
          plugin: plugin,
          previous: previous,
          source: package.source,
          releaseTag: package.origin?.tag,
          destination: destination,
          cancelled: cancelled,
        )),
      );
      task.report(_text.kernelProgressInstalling(plugin.id));
      if (await pathContainsLink(destination) ||
          !p.equals(service.pluginFolder, root.path)) {
        throw PluginInstallError.conflict;
      }
      if (previous == null) {
        task.checkCancelled();
        _checkIdle();
        if (FileSystemEntity.typeSync(destination, followLinks: false) !=
            FileSystemEntityType.notFound) {
          throw PluginInstallError.conflict;
        }
        payload.renameSync(destination);
      } else {
        await _verifyInstalled(previous);
        task.checkCancelled();
        Directory(destination).renameSync(backup.path);
        rollbackPending = true;
        try {
          payload.renameSync(destination);
        } catch (_) {
          backup.renameSync(destination);
          rollbackPending = false;
          rethrow;
        }
        rollbackPending = false;
      }
      await _refresh(task);
      final result = previous == null ? _text.mpInstalled : _text.mpUpdated;
      task.setOutputPath(destination);
      task.report(result);
      task.setResultSummary(result);
      return previous == null
          ? PluginInstallResult.installed
          : PluginInstallResult.updated;
    } finally {
      if (!rollbackPending) await stage.delete(recursive: true);
    }
  }

  Future<void> _confirm(
    TaskContext task,
    Future<bool> Function(Future<void>) show,
  ) async {
    task.checkCancelled();
    final cancelled = Completer<void>();
    void onCancel() {
      if (task.isCancelled && !cancelled.isCompleted) cancelled.complete();
    }

    service.tasks.addListener(onCancel);
    try {
      final accepted = await Future.any([
        show(cancelled.future),
        cancelled.future.then((_) => false),
      ]);
      if (!accepted) throw const TaskCancelled();
      task.checkCancelled();
    } finally {
      service.tasks.removeListener(onCancel);
    }
  }

  Future<void> _refresh(TaskContext task) async {
    task.report(_text.mpRefresh);
    await service.refresh();
    if (service.error != null) task.log(_text.mpInvalid);
  }

  Future<void> uninstall(MultiplayerPlugin plugin) => _run(
    _PluginOperation.uninstall,
    '${_text.mpUninstallPlugin} · ${plugin.id}',
    (task) => _uninstall(plugin, task),
  );

  Future<void> _uninstall(MultiplayerPlugin plugin, TaskContext task) async {
    task.report(_text.mpCheckingPackage);
    final path = p.dirname(plugin.path);
    if (!isExternal(plugin) || await pathContainsLink(path)) {
      throw PluginInstallError.conflict;
    }
    final stage = await Directory(service.pluginFolder).parent
        .createTemp('.multiplayer-');
    try {
      await _verifyInstalled(plugin);
      task.report(_text.kernelProgressRemovingItem(plugin.id));
      task.checkCancelled();
      Directory(path).renameSync(p.join(stage.path, 'removed'));
      await _refresh(task);
      task.report(_text.mpUninstalled);
    } finally {
      await stage.delete(recursive: true);
    }
  }

  Future<void> _verifyInstalled(MultiplayerPlugin expected) async {
    final MultiplayerPlugin current;
    try {
      current = await service.inspectPlugin(
        service.pluginFolder,
        manifestPath: expected.path,
      );
    } on MultiplayerFailure catch (error) {
      if (error.code == 'manifest') throw PluginInstallError.conflict;
      rethrow;
    }
    _checkIdle();
    if (!service.plugins.contains(expected) ||
        current.id != expected.id ||
        current.version != expected.version ||
        current.entryType != expected.entryType ||
        current.entryPath != expected.entryPath) {
      throw PluginInstallError.conflict;
    }
  }

  void _checkIdle() {
    if (service.locked) throw PluginInstallError.locked;
  }
}

typedef _Package = ({String path, String source, PluginOrigin? origin});
typedef _PreparePackage = Future<_Package?> Function(TaskContext, Directory);
typedef _Release = ({PluginOrigin origin, Uri url, int size, String? digest});

bool _validTag(String tag) =>
    tag.isNotEmpty &&
    tag.length <= 256 &&
    !RegExp(r'[\x00-\x1f\x7f]').hasMatch(tag);

Future<Directory> _stage(String source, Directory stage) async {
  if (await pathContainsLink(source) || p.isWithin(source, stage.path)) {
    throw PluginInstallError.package;
  }
  try {
    return await Isolate.run(() => _copyPackage(source, stage));
  } on FileSystemException {
    rethrow;
  } on Exception {
    throw PluginInstallError.package;
  }
}

Directory _copyPackage(String source, Directory stage) {
  final payload = Directory(p.join(stage.path, 'payload'))..createSync();
  final names = <String>{};
  var total = 0;
  File? manifest;
  File? output(String raw, int size) {
    final name = validateArchivePath(raw);
    total += size;
    if (!names.add(name.toLowerCase()) ||
        names.length > 4096 ||
        size < 0 ||
        total > 512 * 1024 * 1024) {
      throw PluginInstallError.package;
    }
    final basename = p.basename(name).toLowerCase();
    if (basename == _receipt) return null;
    final file = File(p.join(payload.path, name));
    if (basename == 'plugin.toml') {
      if (manifest != null) throw PluginInstallError.package;
      manifest = file;
    }
    file.parent.createSync(recursive: true);
    return file;
  }

  final folder = Directory(source);
  if (folder.existsSync()) {
    for (final entity in folder.listSync(recursive: true, followLinks: false)) {
      if (entity is Directory) continue;
      if (entity is! File) throw PluginInstallError.package;
      final file = output(
        p.relative(entity.path, from: source),
        entity.lengthSync(),
      );
      if (file != null) entity.copySync(file.path);
    }
  } else {
    final zip = File(source);
    if (!source.toLowerCase().endsWith('.zip') ||
        zip.lengthSync() > _maxZipBytes) {
      throw PluginInstallError.package;
    }
    ZipDecoder().decodeBytes(
      zip.readAsBytesSync(),
      verify: true,
      callback: (entry) {
        if (entry.isSymbolicLink || entry.isHardLink) {
          throw PluginInstallError.package;
        }
        if (entry.isFile) {
          output(entry.name, entry.size)?.writeAsBytesSync(entry.content);
        }
      },
    );
  }
  if (manifest == null) throw PluginInstallError.package;
  return manifest!.parent;
}
