import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'network_proxy.dart';

abstract interface class GithubDownloadEnvironment {
  Future<bool> shouldForceDirect(
    http.Client client, {
    DartProxyMode proxyMode = DartProxyMode.system,
    Future<void>? cancelled,
  });
}

class SystemGithubDownloadEnvironment implements GithubDownloadEnvironment {
  SystemGithubDownloadEnvironment({
    bool Function()? systemProxyEnabled,
    Future<bool> Function()? vpnRouteActive,
    List<Uri>? ipCountryEndpoints,
    this.ipLookupTimeout = const Duration(seconds: 2),
    DateTime Function()? clock,
  }) : _systemProxyEnabled =
           systemProxyEnabled ?? DartProxySettings.hasEnabledSystemProxy,
       _vpnRouteActive = vpnRouteActive ?? SystemVpnDetector().hasActiveRoute,
       _ipCountryEndpoints = ipCountryEndpoints ?? defaultIpCountryEndpoints,
       _clock = clock ?? DateTime.now;

  static final defaultIpCountryEndpoints = <Uri>[
    Uri.parse('https://api.country.is/'),
    Uri.parse('https://ipwho.is/'),
    Uri.parse('https://myip.ipip.net/json'),
  ];
  static const _vpnCacheDuration = Duration(seconds: 2);
  static const _countryCacheDuration = Duration(seconds: 30);

  final bool Function() _systemProxyEnabled;
  final Future<bool> Function() _vpnRouteActive;
  final List<Uri> _ipCountryEndpoints;
  final Duration ipLookupTimeout;
  final DateTime Function() _clock;
  DateTime? _vpnCheckedAt;
  bool? _vpnActive;
  Future<bool>? _vpnPending;
  DateTime? _countryCheckedAt;
  bool? _chinaIp;

  @override
  Future<bool> shouldForceDirect(
    http.Client client, {
    DartProxyMode proxyMode = DartProxyMode.system,
    Future<void>? cancelled,
  }) async {
    if (proxyMode == DartProxyMode.manual ||
        proxyMode == DartProxyMode.system && _systemProxyEnabled()) {
      return true;
    }
    if (await _hasActiveVpnRoute()) return true;
    return !await _hasChinaIp(client, cancelled: cancelled);
  }

  Future<bool> _hasActiveVpnRoute() async {
    final now = _clock();
    final checkedAt = _vpnCheckedAt;
    if (_vpnActive case final active?
        when checkedAt != null &&
            now.difference(checkedAt) < _vpnCacheDuration) {
      return active;
    }
    final pending = _vpnPending;
    if (pending != null) return pending;
    final request = _loadVpnRoute();
    _vpnPending = request;
    try {
      return await request;
    } finally {
      if (identical(_vpnPending, request)) _vpnPending = null;
    }
  }

  Future<bool> _loadVpnRoute() async {
    var active = false;
    try {
      active = await _vpnRouteActive();
    } catch (_) {
      active = false;
    }
    _vpnActive = active;
    _vpnCheckedAt = _clock();
    return active;
  }

  Future<bool> _hasChinaIp(
    http.Client client, {
    Future<void>? cancelled,
  }) async {
    final now = _clock();
    final checkedAt = _countryCheckedAt;
    if (_chinaIp case final cached?
        when checkedAt != null &&
            now.difference(checkedAt) < _countryCacheDuration) {
      return cached;
    }
    for (final endpoint in _ipCountryEndpoints) {
      try {
        final country = await _countryCode(
          client,
          endpoint,
          cancelled: cancelled,
        );
        if (country == null) continue;
        final china = country == 'CN';
        _chinaIp = china;
        _countryCheckedAt = _clock();
        return china;
      } on http.RequestAbortedException {
        rethrow;
      } catch (_) {
        continue;
      }
    }
    _chinaIp = false;
    _countryCheckedAt = _clock();
    return false;
  }

  Future<String?> _countryCode(
    http.Client client,
    Uri endpoint, {
    Future<void>? cancelled,
  }) async {
    final abort = Completer<void>();
    cancelled?.then((_) {
      if (!abort.isCompleted) abort.complete();
    });
    final request = http.AbortableRequest(
      'GET',
      endpoint,
      abortTrigger: abort.future,
    );
    final response = await client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(
          ipLookupTimeout,
          onTimeout: () {
            if (!abort.isCompleted) abort.complete();
            throw TimeoutException(null, ipLookupTimeout);
          },
        );
    if (response.statusCode != 200) {
      throw http.ClientException('HTTP ${response.statusCode}', endpoint);
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) return null;
    final value = decoded['country_code'] ?? decoded['country'];
    if (value is String) {
      final country = value.trim().toUpperCase();
      return RegExp(r'^[A-Z]{2}$').hasMatch(country) ? country : null;
    }
    final data = decoded['data'];
    final location = data is Map<String, dynamic> ? data['location'] : null;
    if (location is List && location.isNotEmpty && location.first is String) {
      return (location.first as String).trim().startsWith('中国') ? 'CN' : 'XX';
    }
    return null;
  }
}

class SystemVpnDetector {
  SystemVpnDetector({
    Future<String> Function()? routeTableReader,
    Future<Map<int, List<String>>> Function()? interfaceAddressReader,
  }) : _routeTableReader = routeTableReader ?? _readRouteTable,
       _interfaceAddressReader = interfaceAddressReader ?? _readAddresses;

  final Future<String> Function() _routeTableReader;
  final Future<Map<int, List<String>>> Function() _interfaceAddressReader;

  Future<bool> hasActiveRoute() async {
    if (!Platform.isWindows) return false;
    final routeTable = await _routeTableReader();
    final addresses = await _interfaceAddressReader();
    return activeVpnRouteDetected(routeTable, addresses);
  }

  static Future<String> _readRouteTable() async {
    final systemRoot = Platform.environment['SystemRoot'];
    final executable = systemRoot == null || systemRoot.isEmpty
        ? 'route.exe'
        : '$systemRoot\\System32\\route.exe';
    final process = await Process.start(executable, const [
      'print',
    ], runInShell: false);
    final stdout = systemEncoding.decodeStream(process.stdout);
    final stderr = systemEncoding.decodeStream(process.stderr);
    int exitCode;
    try {
      exitCode = await process.exitCode.timeout(const Duration(seconds: 3));
    } on TimeoutException {
      process.kill();
      await process.exitCode;
      await Future.wait([stdout, stderr]);
      rethrow;
    }
    final output = await stdout;
    final errors = await stderr;
    if (exitCode != 0) {
      throw ProcessException(executable, const ['print'], errors, exitCode);
    }
    return output;
  }

  static Future<Map<int, List<String>>> _readAddresses() async {
    final interfaces = await NetworkInterface.list(
      includeLoopback: false,
      type: InternetAddressType.IPv4,
    );
    return {
      for (final interface in interfaces)
        interface.index: [
          for (final address in interface.addresses)
            if (address.type == InternetAddressType.IPv4) address.address,
        ],
    };
  }
}

@visibleForTesting
bool activeVpnRouteDetected(
  String routeTable,
  Map<int, List<String>> addressesByInterface,
) {
  final descriptions = <int, String>{};
  final interfacePattern = RegExp(r'^\s*(\d+)\.{2,}(.*)$');
  for (final line in const LineSplitter().convert(routeTable)) {
    final match = interfacePattern.firstMatch(line);
    if (match == null) continue;
    descriptions[int.parse(match.group(1)!)] = match.group(2)!.trim();
  }

  final indexByAddress = <String, Set<int>>{};
  for (final entry in addressesByInterface.entries) {
    for (final address in entry.value) {
      indexByAddress.putIfAbsent(address, () => <int>{}).add(entry.key);
    }
  }

  final ipv4Routes = <int, Set<(String, String)>>{};
  final ipv6Defaults = <int>{};
  final ipv4 = RegExp(r'^\d{1,3}(?:\.\d{1,3}){3}$');
  for (final line in const LineSplitter().convert(routeTable)) {
    final parts = line.trim().split(RegExp(r'\s+'));
    if (parts.length >= 5 &&
        ipv4.hasMatch(parts[0]) &&
        ipv4.hasMatch(parts[1]) &&
        ipv4.hasMatch(parts[parts.length - 2]) &&
        int.tryParse(parts.last) != null) {
      final address = parts[parts.length - 2];
      for (final index in indexByAddress[address] ?? const <int>{}) {
        ipv4Routes.putIfAbsent(index, () => <(String, String)>{}).add((
          parts[0],
          parts[1],
        ));
      }
      continue;
    }
    if (parts.length >= 3 && parts[2] == '::/0') {
      final index = int.tryParse(parts[0]);
      if (index != null && int.tryParse(parts[1]) != null) {
        ipv6Defaults.add(index);
      }
    }
  }

  bool coversIpv4(int index) {
    final routes = ipv4Routes[index];
    if (routes == null) return false;
    return routes.contains(('0.0.0.0', '0.0.0.0')) ||
        (routes.contains(('0.0.0.0', '128.0.0.0')) &&
            routes.contains(('128.0.0.0', '128.0.0.0')));
  }

  for (final index in {...ipv4Routes.keys, ...ipv6Defaults}) {
    final description = descriptions[index];
    if (description == null || !isVpnAdapterDescription(description)) {
      continue;
    }
    if (coversIpv4(index) || ipv6Defaults.contains(index)) return true;
  }
  return false;
}

@visibleForTesting
bool isVpnAdapterDescription(String description) {
  if (_nonVpnAdapter.hasMatch(description)) return false;
  return _vpnAdapter.hasMatch(description);
}

final _nonVpnAdapter = RegExp(
  r'teredo|isatap|6to4|loopback|pseudo-interface|wi-fi direct|'
  r'ip-https|kernel debug',
  caseSensitive: false,
);

final _vpnAdapter = RegExp(
  r'wireguard|wintun|tap-windows|tap-win32|openvpn|clash|mihomo|'
  r'sing-box|singbox|v2ray|xray|nekoray|hysteria|tailscale|zerotier|'
  r'netbird|cloudflare warp|\bwarp\b|fortinet|anyconnect|globalprotect|'
  r'pulse secure|sangfor|easyconnect|softether|\bppp\b|pptp|l2tp|sstp|'
  r'ikev2|ipsec|vpn|tunnel|\bmeta\b',
  caseSensitive: false,
);
