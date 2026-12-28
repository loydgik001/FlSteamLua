import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;
import 'package:win32/win32.dart'
    show
        FILE_ATTRIBUTE_READONLY,
        FILE_ATTRIBUTE_REPARSE_POINT,
        GetFileAttributes,
        GetLastError,
        SetFileAttributes,
        WindowsException;

import '../../core/task_center.dart';

class SteamPurificationFileException implements Exception {
  const SteamPurificationFileException(this.code, this.path);

  final String code;
  final String path;

  @override
  String toString() => 'SteamPurificationFileException($code, $path)';
}

enum SteamPurificationEntryKind { file, directory, link }

class SteamPurificationEntry {
  const SteamPurificationEntry._(this.path, this.kind, this._scope);

  final String path;
  final SteamPurificationEntryKind kind;
  final String _scope;
}

class SteamPurificationPlan {
  SteamPurificationPlan._(
    this.steamPath,
    Iterable<SteamPurificationEntry> items,
  ) : deletions = List.unmodifiable(items);

  final String steamPath;
  final List<SteamPurificationEntry> deletions;
  int get deletionCount => deletions.length;
}

class SteamPurificationFileResult {
  const SteamPurificationFileResult({
    required this.deletedCount,
    required this.skippedCount,
  });

  final int deletedCount;
  final int skippedCount;
}

class SteamPurificationFiles {
  const SteamPurificationFiles();

  static const _wholeDirectories = [
    ['steamapps'],
    ['userdata'],
    ['depotcache'],
    ['cloud_redirect'],
    ['steam', 'games'],
    ['config', 'avatarcache'],
    ['config', 'depotcache'],
    ['config', 'ststeam'],
  ];
  static const _files = [
    ['steam.exe'],
    ['opensteamtool.toml'],
    ['config', 'config.vdf'],
    ['config', 'libraryfolders.vdf'],
    ['config', 'loginusers.vdf'],
    ['config', 'remoteclients.vdf'],
    ['config', 'autoexec.lua'],
    ['package', 'beta'],
  ];
  static const _appCacheTargets = {
    'httpcache',
    'appinfo',
    'appinfo.vdf',
    'librarycache',
  };

  Future<SteamPurificationPlan> prepare({
    required String steamPath,
    Iterable<String> protectedPaths = const [],
    String? stoolPath,
  }) async {
    final root = await _validateSteamDirectory(steamPath);
    final protected = <String>[];
    for (final path in protectedPaths) {
      if (!p.isAbsolute(path)) {
        throw SteamPurificationFileException('invalidProtectedPath', path);
      }
      protected.add(p.normalize(path));
    }
    final items = <SteamPurificationEntry>[];
    await _collect(root, root, items, protected: protected);
    if (stoolPath != null) {
      if (!p.isAbsolute(stoolPath) ||
          p.basename(p.normalize(stoolPath)).toLowerCase() != 'stool') {
        throw SteamPurificationFileException('invalidStoolPath', stoolPath);
      }
      final stool = p.normalize(stoolPath);
      if (_equals(stool, root) ||
          _within(root, stool) ||
          _within(stool, root)) {
        throw SteamPurificationFileException('invalidStoolPath', stool);
      }
      if (!protected.any(
        (value) => _equals(value, stool) || _within(value, stool),
      )) {
        await _assertDirectoryChain(p.dirname(stool));
        final kind = await _kind(stool);
        if (kind == SteamPurificationEntryKind.directory) {
          await _collect(
            stool,
            stool,
            items,
            protected: protected,
            steamRules: false,
          );
        }
        if (kind != null && !protected.any((value) => _within(stool, value))) {
          items.add(SteamPurificationEntry._(stool, kind, stool));
        }
      }
    }
    return SteamPurificationPlan._(root, items);
  }

  Future<SteamPurificationFileResult> clean(
    SteamPurificationPlan plan, {
    TaskContext? context,
  }) async {
    context?.checkCancelled();
    await _validateSteamDirectory(plan.steamPath);
    var deleted = 0;
    var skipped = 0;
    for (final item in plan.deletions) {
      context?.checkCancelled();
      try {
        if (!_equals(item.path, item._scope) &&
            !_within(item._scope, item.path)) {
          throw SteamPurificationFileException('outsideDirectory', item.path);
        }
        await _assertDirectoryChain(p.dirname(item.path));
        final kind = await _kind(item.path);
        if (kind == null) continue;
        if (kind != item.kind) {
          throw SteamPurificationFileException('targetChanged', item.path);
        }
        switch (kind) {
          case SteamPurificationEntryKind.file:
            _clearReadOnly(item.path);
            await File(item.path).delete();
          case SteamPurificationEntryKind.directory:
            // A later-created child must survive the prepared cleanup plan.
            await Directory(item.path).delete();
          case SteamPurificationEntryKind.link:
            await Link(item.path).delete();
        }
        deleted++;
      } on FileSystemException catch (error) {
        skipped++;
        context?.log('$error');
      } on WindowsException catch (error) {
        skipped++;
        context?.log('${item.path}: $error');
      } on SteamPurificationFileException catch (error) {
        skipped++;
        context?.log('$error');
      }
    }
    return SteamPurificationFileResult(
      deletedCount: deleted,
      skippedCount: skipped,
    );
  }

  Future<void> _collect(
    String scope,
    String directory,
    List<SteamPurificationEntry> items, {
    List<String> protected = const [],
    bool steamRules = true,
  }) async {
    await _assertDirectoryChain(directory);
    await for (final child in Directory(directory).list(followLinks: false)) {
      final path = p.normalize(child.path);
      if (!_within(scope, path)) {
        throw SteamPurificationFileException('outsideDirectory', path);
      }
      final segments = p
          .split(p.relative(path, from: scope))
          .map((part) => part.toLowerCase())
          .toList(growable: false);
      if (protected.any(
            (value) => _equals(value, path) || _within(value, path),
          ) ||
          steamRules && _preserved(segments)) {
        continue;
      }
      final kind = await _kind(path);
      if (kind == null) continue;
      if (kind == SteamPurificationEntryKind.directory) {
        await _collect(
          scope,
          path,
          items,
          protected: protected,
          steamRules: steamRules,
        );
        if (steamRules && _container(segments) ||
            protected.any((value) => _within(path, value))) {
          continue;
        }
      }
      items.add(SteamPurificationEntry._(path, kind, scope));
    }
  }

  bool _preserved(List<String> parts) {
    if (_wholeDirectories.any((path) => _prefix(path, parts)) ||
        _files.any((path) => _sameParts(path, parts))) {
      return true;
    }
    if (parts case ['appcache', final name, ...]) {
      return !_appCacheTargets.contains(name);
    }
    if (parts case ['config', 'stplug-in', final name, ...]) {
      return !name.contains('steamtool') &&
          {'.lua', '.ks'}.contains(p.extension(name));
    }
    return switch (parts) {
      ['config', final name]
          when name.contains('dialogconfig') && p.extension(name) == '.vdf' =>
        true,
      _ => false,
    };
  }

  bool _container(List<String> parts) =>
      _sameParts(parts, const ['appcache']) ||
      _sameParts(parts, const ['config', 'stplug-in']) ||
      [
        ..._wholeDirectories,
        ..._files,
      ].any((path) => parts.length < path.length && _prefix(parts, path));

  static bool _prefix(List<String> prefix, List<String> value) {
    if (prefix.length > value.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if (prefix[i] != value[i]) return false;
    }
    return true;
  }

  static bool _sameParts(List<String> left, List<String> right) =>
      left.length == right.length && _prefix(left, right);

  static String _key(String path) =>
      Platform.isWindows ? path.toLowerCase() : path;
  static bool _equals(String left, String right) =>
      p.equals(_key(left), _key(right));
  static bool _within(String parent, String path) =>
      p.isWithin(_key(parent), _key(path));

  Future<String> _validateSteamDirectory(String path) async {
    if (!p.isAbsolute(path)) {
      throw SteamPurificationFileException('invalidDirectory', path);
    }
    final root = p.normalize(path);
    if (_equals(root, p.dirname(root))) {
      throw SteamPurificationFileException('invalidDirectory', root);
    }
    if (Platform.isWindows) {
      final windows = Platform.environment['SystemRoot'];
      if (windows != null &&
          (_equals(windows, root) || _within(windows, root))) {
        throw SteamPurificationFileException('invalidDirectory', root);
      }
      for (final key in [
        'ProgramFiles',
        'ProgramFiles(x86)',
        'ProgramData',
        'USERPROFILE',
        'APPDATA',
        'LOCALAPPDATA',
      ]) {
        final system = Platform.environment[key];
        if (system != null && _equals(p.normalize(system), root)) {
          throw SteamPurificationFileException('invalidDirectory', root);
        }
      }
    }
    await _assertDirectoryChain(root);
    if (await _kind(p.join(root, 'steam.exe')) !=
        SteamPurificationEntryKind.file) {
      throw SteamPurificationFileException('invalidDirectory', root);
    }
    return root;
  }

  Future<void> _assertDirectoryChain(String directory) async {
    var current = directory;
    while (true) {
      if (await _kind(current) != SteamPurificationEntryKind.directory) {
        throw SteamPurificationFileException('unsafeDirectory', current);
      }
      final parent = p.dirname(current);
      if (_equals(parent, current)) return;
      current = parent;
    }
  }

  Future<SteamPurificationEntryKind?> _kind(String path) async {
    final type = await FileSystemEntity.type(path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return null;
    if (type == FileSystemEntityType.link ||
        _attributes(path) & FILE_ATTRIBUTE_REPARSE_POINT != 0) {
      return SteamPurificationEntryKind.link;
    }
    if (type == FileSystemEntityType.directory) {
      return SteamPurificationEntryKind.directory;
    }
    if (type == FileSystemEntityType.file) {
      return SteamPurificationEntryKind.file;
    }
    throw SteamPurificationFileException('unsupportedFile', path);
  }

  static int _attributes(String path) {
    if (!Platform.isWindows) return 0;
    final native = path.toNativeUtf16();
    try {
      final attributes = GetFileAttributes(native);
      if (attributes == -1) throw WindowsException(GetLastError());
      return attributes;
    } finally {
      malloc.free(native);
    }
  }

  static void _clearReadOnly(String path) {
    if (!Platform.isWindows) return;
    final attributes = _attributes(path);
    if (attributes & FILE_ATTRIBUTE_READONLY == 0) return;
    final native = path.toNativeUtf16();
    try {
      if (SetFileAttributes(native, attributes & ~FILE_ATTRIBUTE_READONLY) ==
          0) {
        throw WindowsException(GetLastError());
      }
    } finally {
      malloc.free(native);
    }
  }
}
