import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'steam_signature_files.dart';

part 'local_toml_image.dart';
part 'local_toml_patterns.dart';
part 'local_toml_ipc.dart';
part 'local_toml_x64.dart';

enum LocalTomlBuildEventKind {
  dllLocated,
  hashComputed,
  patternScan,
  hookResolved,
  hookMissing,
  componentWritten,
  componentRejected,
  ipcWrapper,
  ipcVtable,
  completed,
}

class LocalTomlBuildEvent {
  const LocalTomlBuildEvent({
    required this.kind,
    this.component = '',
    this.name = '',
    this.value = '',
    this.size = 0,
    this.resolved = 0,
    this.total = 0,
  });

  final LocalTomlBuildEventKind kind;
  final String component;
  final String name;
  final String value;
  final int size;
  final int resolved;
  final int total;

  Map<String, Object> toMap() => {
    'kind': kind.name,
    'component': component,
    'name': name,
    'value': value,
    'size': size,
    'resolved': resolved,
    'total': total,
  };

  factory LocalTomlBuildEvent.fromMap(Map<dynamic, dynamic> map) =>
      LocalTomlBuildEvent(
        kind: LocalTomlBuildEventKind.values.byName(map['kind'] as String),
        component: map['component'] as String? ?? '',
        name: map['name'] as String? ?? '',
        value: map['value'] as String? ?? '',
        size: map['size'] as int? ?? 0,
        resolved: map['resolved'] as int? ?? 0,
        total: map['total'] as int? ?? 0,
      );
}

class LocalTomlComponentResult {
  const LocalTomlComponentResult({
    required this.component,
    required this.success,
    required this.written,
    required this.resolved,
    required this.total,
    this.error = '',
  });

  final String component;
  final bool success;
  final bool written;
  final int resolved;
  final int total;
  final String error;

  Map<String, Object> toMap() => {
    'component': component,
    'success': success,
    'written': written,
    'resolved': resolved,
    'total': total,
    'error': error,
  };

  factory LocalTomlComponentResult.fromMap(Map<dynamic, dynamic> map) =>
      LocalTomlComponentResult(
        component: map['component'] as String,
        success: map['success'] as bool,
        written: map['written'] as bool,
        resolved: map['resolved'] as int,
        total: map['total'] as int,
        error: map['error'] as String? ?? '',
      );
}

class LocalTomlBuildReport {
  const LocalTomlBuildReport({
    required this.clientSha,
    required this.uiSha,
    required this.components,
  });

  final String clientSha;
  final String uiSha;
  final List<LocalTomlComponentResult> components;

  int get writtenCount => components.where((item) => item.written).length;

  Map<String, Object> toMap() => {
    'clientSha': clientSha,
    'uiSha': uiSha,
    'components': components.map((item) => item.toMap()).toList(),
  };

  factory LocalTomlBuildReport.fromMap(Map<dynamic, dynamic> map) =>
      LocalTomlBuildReport(
        clientSha: map['clientSha'] as String,
        uiSha: map['uiSha'] as String,
        components: (map['components'] as List)
            .cast<Map<Object?, Object?>>()
            .map(LocalTomlComponentResult.fromMap)
            .toList(growable: false),
      );
}

Future<LocalTomlBuildReport> buildLocalSteamTomls({
  required String steamPath,
  String? configRoot,
  void Function(LocalTomlBuildEvent event)? onEvent,
}) async {
  final port = ReceivePort();
  final isolate = await Isolate.spawn(_localTomlBuildWorker, [
    port.sendPort,
    steamPath,
    configRoot ?? steamPath,
  ]);
  try {
    await for (final message in port) {
      if (message is! Map) continue;
      switch (message['kind']) {
        case 'event':
          onEvent?.call(LocalTomlBuildEvent.fromMap(message['event'] as Map));
          break;
        case 'done':
          return LocalTomlBuildReport.fromMap(message['report'] as Map);
        case 'error':
          throw StateError(message['message'] as String);
      }
    }
    throw StateError('Local TOML builder stopped without a result');
  } finally {
    isolate.kill(priority: Isolate.immediate);
    port.close();
  }
}

void _localTomlBuildWorker(List<Object> args) async {
  final send = args[0] as SendPort;
  final steamPath = args[1] as String;
  final configRoot = args[2] as String;
  try {
    final report = await _LocalTomlBuilder(steamPath, configRoot, (event) {
      send.send({'kind': 'event', 'event': event.toMap()});
    }).build();
    send.send({'kind': 'done', 'report': report.toMap()});
  } catch (error) {
    send.send({'kind': 'error', 'message': '$error'});
  }
}

class _LocalTomlBuilder {
  _LocalTomlBuilder(this.steamPath, this.configRoot, this.onEvent);

  final String steamPath;
  final String configRoot;
  final void Function(LocalTomlBuildEvent event) onEvent;

  Future<LocalTomlBuildReport> build() async {
    final client = File(p.join(steamPath, 'steamclient64.dll'));
    final ui = File(p.join(steamPath, 'SteamUI.dll'));
    if (!await client.exists() || !await ui.exists()) {
      throw StateError('steamclient64.dll or SteamUI.dll is missing');
    }
    final clientSize = await client.length();
    final uiSize = await ui.length();
    onEvent(
      LocalTomlBuildEvent(
        kind: LocalTomlBuildEventKind.dllLocated,
        component: 'steamclient',
        name: p.basename(client.path),
        value: client.path,
        size: clientSize,
      ),
    );
    onEvent(
      LocalTomlBuildEvent(
        kind: LocalTomlBuildEventKind.dllLocated,
        component: 'steamui',
        name: p.basename(ui.path),
        value: ui.path,
        size: uiSize,
      ),
    );

    final clientSha = (await sha256.bind(client.openRead()).first).toString();
    final uiSha = (await sha256.bind(ui.openRead()).first).toString();
    onEvent(
      LocalTomlBuildEvent(
        kind: LocalTomlBuildEventKind.hashComputed,
        component: 'steamclient',
        name: p.basename(client.path),
        value: clientSha,
      ),
    );
    onEvent(
      LocalTomlBuildEvent(
        kind: LocalTomlBuildEventKind.hashComputed,
        component: 'steamui',
        name: p.basename(ui.path),
        value: uiSha,
      ),
    );

    final clientBytes = await client.readAsBytes();
    final uiBytes = await ui.readAsBytes();
    final components = <LocalTomlComponentResult>[];
    components.add(
      await _buildPatternComponent(
        module: 'steamclient',
        sha: clientSha,
        bytes: clientBytes,
      ),
    );
    components.add(
      await _buildPatternComponent(
        module: 'steamui',
        sha: uiSha,
        bytes: uiBytes,
      ),
    );
    components.add(
      await _buildIpcComponent(sha: clientSha, bytes: clientBytes),
    );
    onEvent(
      LocalTomlBuildEvent(
        kind: LocalTomlBuildEventKind.completed,
        resolved: components.where((item) => item.written).length,
        total: components.length,
      ),
    );
    return LocalTomlBuildReport(
      clientSha: clientSha,
      uiSha: uiSha,
      components: List.unmodifiable(components),
    );
  }

  Future<LocalTomlComponentResult> _buildPatternComponent({
    required String module,
    required String sha,
    required Uint8List bytes,
  }) async {
    final total = module == 'steamclient' ? 28 : 10;
    try {
      onEvent(
        LocalTomlBuildEvent(
          kind: LocalTomlBuildEventKind.patternScan,
          component: module,
        ),
      );
      final resolution = _resolveSteamPatterns(_PeImage.parse(bytes), module);
      for (final entry in resolution.found.entries) {
        onEvent(
          LocalTomlBuildEvent(
            kind: LocalTomlBuildEventKind.hookResolved,
            component: module,
            name: entry.key,
            value: _hex(entry.value.rva),
            size: entry.value.signature.split(' ').length,
          ),
        );
      }
      for (final entry in resolution.failures.entries) {
        onEvent(
          LocalTomlBuildEvent(
            kind: LocalTomlBuildEventKind.hookMissing,
            component: module,
            name: entry.key,
            value: entry.value,
          ),
        );
      }
      final count = resolution.found.length;
      if (resolution.failures.isNotEmpty) {
        final error = resolution.failures.entries
            .map((entry) => '${entry.key}: ${entry.value}')
            .join('; ');
        onEvent(
          LocalTomlBuildEvent(
            kind: LocalTomlBuildEventKind.componentRejected,
            component: module,
            resolved: count,
            total: total,
          ),
        );
        return LocalTomlComponentResult(
          component: module,
          success: false,
          written: false,
          resolved: count,
          total: total,
          error: error,
        );
      }
      final target = File(
        p.join(configRoot, 'opensteamtool', 'pattern', module, '$sha.toml'),
      );
      await writeSteamSignatureFile(
        target,
        utf8.encode(_patternToml(module, sha, resolution.found)),
      );
      onEvent(
        LocalTomlBuildEvent(
          kind: LocalTomlBuildEventKind.componentWritten,
          component: module,
          resolved: count,
          total: total,
        ),
      );
      return LocalTomlComponentResult(
        component: module,
        success: true,
        written: true,
        resolved: count,
        total: total,
      );
    } catch (error) {
      onEvent(
        LocalTomlBuildEvent(
          kind: LocalTomlBuildEventKind.componentRejected,
          component: module,
          total: total,
        ),
      );
      return LocalTomlComponentResult(
        component: module,
        success: false,
        written: false,
        resolved: 0,
        total: total,
        error: '$error',
      );
    }
  }

  Future<LocalTomlComponentResult> _buildIpcComponent({
    required String sha,
    required Uint8List bytes,
  }) async {
    final total = _ipcInterfaces.fold<int>(
      0,
      (sum, interface) => sum + interface.methods.length,
    );
    try {
      final resolved = _resolveSteamIpc(_PeImage.parse(bytes));
      for (final entry in resolved.interfaces.entries) {
        final interface = entry.value;
        for (final method in interface.methods.entries) {
          onEvent(
            LocalTomlBuildEvent(
              kind: LocalTomlBuildEventKind.ipcWrapper,
              component: 'ipc/steamclient',
              name: method.key,
              value: _hex(method.value.wrapperRva),
            ),
          );
        }
        onEvent(
          LocalTomlBuildEvent(
            kind: LocalTomlBuildEventKind.ipcVtable,
            component: 'ipc/steamclient',
            name: entry.key,
            value: _hex(interface.vtableRva),
            resolved: interface.methods.length,
            total: interface.methods.length,
          ),
        );
      }
      final count = resolved.interfaces.values.fold<int>(
        0,
        (sum, interface) => sum + interface.methods.length,
      );
      final target = File(
        p.join(configRoot, 'opensteamtool', 'ipc', 'steamclient', '$sha.toml'),
      );
      await writeSteamSignatureFile(
        target,
        utf8.encode(_ipcToml(sha, resolved)),
      );
      onEvent(
        LocalTomlBuildEvent(
          kind: LocalTomlBuildEventKind.componentWritten,
          component: 'ipc/steamclient',
          resolved: count,
          total: total,
        ),
      );
      return LocalTomlComponentResult(
        component: 'ipc/steamclient',
        success: true,
        written: true,
        resolved: count,
        total: total,
      );
    } catch (error) {
      onEvent(
        LocalTomlBuildEvent(
          kind: LocalTomlBuildEventKind.componentRejected,
          component: 'ipc/steamclient',
          total: total,
        ),
      );
      return LocalTomlComponentResult(
        component: 'ipc/steamclient',
        success: false,
        written: false,
        resolved: 0,
        total: total,
        error: '$error',
      );
    }
  }
}

String _patternToml(
  String module,
  String sha,
  Map<String, _ResolvedPattern> resolved,
) {
  final output = StringBuffer()
    ..writeln('# Generated locally by FlSteamLua')
    ..writeln('# Steam $module $sha')
    ..writeln();
  final names = resolved.keys.toList()..sort();
  for (final name in names) {
    final pattern = resolved[name]!;
    output
      ..writeln('[${_hex32(_fnv1a32(name))}]')
      ..writeln('name = "$name"')
      ..writeln('rva = "${_hex(pattern.rva)}"')
      ..writeln('sig = "${pattern.signature}"')
      ..writeln();
  }
  return output.toString();
}

int _fnv1a32(String value) {
  var hash = 0x811c9dc5;
  for (final byte in value.codeUnits) {
    hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
  }
  return hash;
}

String _hex(int value) => '0x${value.toRadixString(16).toUpperCase()}';

String _hex32(int value) =>
    '0x${value.toRadixString(16).toUpperCase().padLeft(8, '0')}';

Uint8List _signatureBytes(String value) => Uint8List.fromList(
  value
      .trim()
      .split(RegExp(r'\s+'))
      .map((part) => int.parse(part, radix: 16))
      .toList(),
);

bool _matchesAt(Uint8List source, int offset, Uint8List pattern) {
  if (offset + pattern.length > source.length) return false;
  for (var index = 0; index < pattern.length; index++) {
    if (source[offset + index] != pattern[index]) return false;
  }
  return true;
}
