import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:win32/win32.dart' show WindowsException;
import 'package:win32_registry/win32_registry.dart';

import '../../core/settings_store.dart';

enum DartProxyMode { system, manual, direct }

class DartProxySettings {
  static const modeKey = 'dartProxyMode';
  static const manualUrlKey = 'dartProxyManualUrl';
  static _WindowsProxyConfig? _cachedWindowsConfig;
  static DateTime? _cachedWindowsAt;

  static DartProxyMode modeFor(SettingsStore settings) =>
      switch (settings.get<String>(modeKey, 'system')) {
        'manual' => DartProxyMode.manual,
        'direct' => DartProxyMode.direct,
        _ => DartProxyMode.system,
      };

  static String manualProxyFor(SettingsStore settings) =>
      settings.get<String>(manualUrlKey, '').trim();

  static Future<void> setMode(SettingsStore settings, DartProxyMode mode) =>
      settings.set(modeKey, mode.name);

  static Future<void> setManualProxy(
    SettingsStore settings,
    String value,
  ) async {
    final normalized = normalizeManualProxy(value);
    if (normalized == null) {
      throw const FormatException('Invalid proxy URL');
    }
    await settings.set(manualUrlKey, normalized);
  }

  static String? normalizeManualProxy(String value) {
    final text = value.trim();
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text.contains('://') ? text : 'http://$text');
    if (uri == null ||
        !{'http', 'https'}.contains(uri.scheme.toLowerCase()) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment) {
      return null;
    }
    final scheme = uri.scheme.toLowerCase();
    final port = uri.hasPort
        ? uri.port
        : scheme == 'https'
        ? 443
        : 80;
    return Uri(scheme: scheme, host: uri.host, port: port).toString();
  }

  static String findProxyFor(
    SettingsStore settings,
    Uri uri, {
    String Function(Uri uri)? systemResolver,
  }) {
    switch (modeFor(settings)) {
      case DartProxyMode.direct:
        return 'DIRECT';
      case DartProxyMode.manual:
        final normalized = normalizeManualProxy(manualProxyFor(settings));
        if (normalized == null) return 'DIRECT';
        final proxy = Uri.parse(normalized);
        return 'PROXY ${_authority(proxy)}';
      case DartProxyMode.system:
        return (systemResolver ?? _windowsSystemProxy)(uri);
    }
  }

  static bool hasEnabledSystemProxy() {
    if (!Platform.isWindows) return false;
    final config = _windowsConfig();
    return config != null &&
        (config.enabled && config.server.isNotEmpty ||
            config.autoConfigUrl.isNotEmpty);
  }

  static String _windowsSystemProxy(Uri uri) {
    if (Platform.isWindows) {
      final config = _windowsConfig();
      if (config != null && config.enabled && config.server.isNotEmpty) {
        if (_bypasses(config.override, uri)) return 'DIRECT';
        final proxy = _proxyForScheme(config.server, uri.scheme);
        if (proxy != null) return 'PROXY $proxy';
      }
    }
    return HttpClient.findProxyFromEnvironment(uri);
  }

  static _WindowsProxyConfig? _windowsConfig() {
    final now = DateTime.now();
    if (_cachedWindowsConfig != null &&
        _cachedWindowsAt != null &&
        now.difference(_cachedWindowsAt!) < const Duration(seconds: 2)) {
      return _cachedWindowsConfig;
    }
    try {
      final key = Registry.openPath(
        RegistryHive.currentUser,
        path: r'Software\Microsoft\Windows\CurrentVersion\Internet Settings',
      );
      try {
        _cachedWindowsConfig = _WindowsProxyConfig(
          enabled: key.getIntValue('ProxyEnable') == 1,
          server: key.getStringValue('ProxyServer')?.trim() ?? '',
          override: key.getStringValue('ProxyOverride')?.trim() ?? '',
          autoConfigUrl: key.getStringValue('AutoConfigURL')?.trim() ?? '',
        );
        _cachedWindowsAt = now;
        return _cachedWindowsConfig;
      } finally {
        key.close();
      }
    } on WindowsException {
      _cachedWindowsConfig = null;
      _cachedWindowsAt = now;
      return null;
    }
  }

  static String? _proxyForScheme(String value, String scheme) {
    String? fallback;
    for (final part in value.split(';')) {
      final entry = part.trim();
      if (entry.isEmpty) continue;
      final equals = entry.indexOf('=');
      if (equals < 0) {
        fallback ??= _proxyAuthority(entry);
        continue;
      }
      final key = entry.substring(0, equals).trim().toLowerCase();
      final proxy = _proxyAuthority(entry.substring(equals + 1));
      if (proxy == null) continue;
      if (key == scheme.toLowerCase()) return proxy;
      if (key == 'http') fallback ??= proxy;
    }
    return fallback;
  }

  static String? _proxyAuthority(String value) {
    var text = value.trim();
    if (text.isEmpty) return null;
    final schemeEnd = text.indexOf('://');
    if (schemeEnd >= 0) text = text.substring(schemeEnd + 3);
    text = text.split('/').first.trim();
    if (text.isEmpty ||
        text.toLowerCase() == 'direct' ||
        text.toLowerCase().startsWith('socks')) {
      return null;
    }
    return text;
  }

  static bool _bypasses(String override, Uri uri) {
    if (override.isEmpty) return false;
    final host = uri.host.toLowerCase();
    for (final raw in override.split(';')) {
      final entry = raw.trim().toLowerCase();
      if (entry.isEmpty) continue;
      if (entry == '<local>') {
        if (!host.contains('.')) return true;
        continue;
      }
      if (entry == '*') return true;
      var pattern = entry;
      final colon = pattern.lastIndexOf(':');
      if (colon > 0 && int.tryParse(pattern.substring(colon + 1)) != null) {
        if (uri.port != int.parse(pattern.substring(colon + 1))) continue;
        pattern = pattern.substring(0, colon);
      }
      pattern = pattern.replaceFirst(RegExp(r'^\*\.'), '');
      if (host == pattern || host.endsWith('.$pattern')) return true;
    }
    return false;
  }

  static String _authority(Uri uri) =>
      '${uri.host.contains(':') ? '[${uri.host}]' : uri.host}:${uri.port}';

  @visibleForTesting
  static void resetWindowsProxyCacheForTest() {
    _cachedWindowsConfig = null;
    _cachedWindowsAt = null;
  }
}

class AppHttpOverrides extends HttpOverrides {
  AppHttpOverrides(this.settings, {this.previous});

  final SettingsStore settings;
  final HttpOverrides? previous;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client =
        previous?.createHttpClient(context) ?? super.createHttpClient(context);
    client.findProxy = (uri) => DartProxySettings.findProxyFor(settings, uri);
    return client;
  }
}

class _WindowsProxyConfig {
  const _WindowsProxyConfig({
    required this.enabled,
    required this.server,
    required this.override,
    required this.autoConfigUrl,
  });

  final bool enabled;
  final String server;
  final String override;
  final String autoConfigUrl;
}
