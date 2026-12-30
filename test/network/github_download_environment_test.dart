import 'dart:async';

import 'package:fl_steam_lua/features/network/github_download_environment.dart';
import 'package:fl_steam_lua/features/network/network_proxy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('SystemGithubDownloadEnvironment', () {
    test('system proxy forces direct before VPN or country checks', () async {
      var vpnChecks = 0;
      var ipChecks = 0;
      final environment = SystemGithubDownloadEnvironment(
        systemProxyEnabled: () => true,
        vpnRouteActive: () async {
          vpnChecks++;
          return false;
        },
        ipCountryEndpoints: [Uri.parse('https://geo.test/')],
      );
      final client = MockClient((_) async {
        ipChecks++;
        return http.Response('{"country":"CN"}', 200);
      });

      expect(await environment.shouldForceDirect(client), isTrue);
      expect(vpnChecks, 0);
      expect(ipChecks, 0);
    });

    test('direct Dart proxy ignores the Windows system proxy switch', () async {
      var ipChecks = 0;
      final environment = SystemGithubDownloadEnvironment(
        systemProxyEnabled: () => true,
        vpnRouteActive: () async => false,
        ipCountryEndpoints: [Uri.parse('https://geo.test/')],
      );
      final client = MockClient((_) async {
        ipChecks++;
        return http.Response('{"country":"CN"}', 200);
      });

      expect(
        await environment.shouldForceDirect(
          client,
          proxyMode: DartProxyMode.direct,
        ),
        isFalse,
      );
      expect(ipChecks, 1);
    });

    test(
      'manual Dart proxy forces direct before VPN or country checks',
      () async {
        var vpnChecks = 0;
        var ipChecks = 0;
        final environment = SystemGithubDownloadEnvironment(
          systemProxyEnabled: () => false,
          vpnRouteActive: () async {
            vpnChecks++;
            return false;
          },
          ipCountryEndpoints: [Uri.parse('https://geo.test/')],
        );
        final client = MockClient((_) async {
          ipChecks++;
          return http.Response('{"country":"CN"}', 200);
        });

        expect(
          await environment.shouldForceDirect(
            client,
            proxyMode: DartProxyMode.manual,
          ),
          isTrue,
        );
        expect(vpnChecks, 0);
        expect(ipChecks, 0);
      },
    );

    test('active VPN route forces direct before country lookup', () async {
      var ipChecks = 0;
      final environment = SystemGithubDownloadEnvironment(
        systemProxyEnabled: () => false,
        vpnRouteActive: () async => true,
        ipCountryEndpoints: [Uri.parse('https://geo.test/')],
      );
      final client = MockClient((_) async {
        ipChecks++;
        return http.Response('{"country":"CN"}', 200);
      });

      expect(await environment.shouldForceDirect(client), isTrue);
      expect(ipChecks, 0);
    });

    test('China public IP enables mirrors and is cached', () async {
      var now = DateTime(2026, 1, 1);
      var ipChecks = 0;
      final environment = SystemGithubDownloadEnvironment(
        systemProxyEnabled: () => false,
        vpnRouteActive: () async => false,
        ipCountryEndpoints: [Uri.parse('https://geo.test/')],
        clock: () => now,
      );
      final client = MockClient((_) async {
        ipChecks++;
        return http.Response('{"country":"CN"}', 200);
      });

      expect(await environment.shouldForceDirect(client), isFalse);
      expect(await environment.shouldForceDirect(client), isFalse);
      expect(ipChecks, 1);
      now = now.add(const Duration(seconds: 31));
      expect(await environment.shouldForceDirect(client), isFalse);
      expect(ipChecks, 2);
    });

    test('non-China IP and unresolved IP force direct', () async {
      final environment = SystemGithubDownloadEnvironment(
        systemProxyEnabled: () => false,
        vpnRouteActive: () async => false,
        ipCountryEndpoints: [
          Uri.parse('https://first.test/'),
          Uri.parse('https://second.test/'),
        ],
      );
      final client = MockClient((request) async {
        if (request.url.host == 'first.test') {
          return http.Response('Unavailable', 503);
        }
        return http.Response('{"country":"SG"}', 200);
      });

      expect(await environment.shouldForceDirect(client), isTrue);
    });

    test('falls back to the China location endpoint', () async {
      final environment = SystemGithubDownloadEnvironment(
        systemProxyEnabled: () => false,
        vpnRouteActive: () async => false,
        ipCountryEndpoints: [
          Uri.parse('https://first.test/'),
          Uri.parse('https://second.test/'),
        ],
      );
      final client = MockClient((request) async {
        if (request.url.host == 'first.test') {
          return http.Response('Unavailable', 503);
        }
        return http.Response(
          '{"ret":"ok","data":{"location":["中国","四川","成都"]}}',
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      expect(await environment.shouldForceDirect(client), isFalse);
    });

    test('country lookup failure fails closed to direct', () async {
      var now = DateTime(2026, 1, 1);
      var ipChecks = 0;
      final environment = SystemGithubDownloadEnvironment(
        systemProxyEnabled: () => false,
        vpnRouteActive: () async => false,
        ipCountryEndpoints: [Uri.parse('https://geo.test/')],
        clock: () => now,
      );
      final client = MockClient((_) async {
        ipChecks++;
        return http.Response('not-json', 200);
      });

      expect(await environment.shouldForceDirect(client), isTrue);
      expect(await environment.shouldForceDirect(client), isTrue);
      expect(ipChecks, 1);
      now = now.add(const Duration(seconds: 31));
      expect(await environment.shouldForceDirect(client), isTrue);
      expect(ipChecks, 2);
    });
  });

  group('activeVpnRouteDetected', () {
    test('detects an active WireGuard default route', () {
      expect(
        activeVpnRouteDetected(
          _routeTable('''
 16...........................WireGuard Tunnel
  9...b4 45 06 c5 34 38 ......Killer Wi-Fi
===========================================================================
IPv4 Route Table
===========================================================================
Active Routes:
Network Destination        Netmask          Gateway       Interface  Metric
          0.0.0.0          0.0.0.0         On-link          10.7.0.3      0
          0.0.0.0          0.0.0.0    10.18.213.254    10.18.213.203     55
===========================================================================
IPv6 Route Table
===========================================================================
Active Routes:
 If Metric Network Destination      Gateway
 16      0 ::/0                     On-link
'''),
          {
            16: ['10.7.0.3'],
            9: ['10.18.213.203'],
          },
        ),
        isTrue,
      );
    });

    test(
      'ignores a disconnected TAP adapter without an active default route',
      () {
        expect(
          activeVpnRouteDetected(
            _routeTable('''
  4...00 ff 24 0d 01 93 ......TAP-Windows Adapter V9
  9...b4 45 06 c5 34 38 ......Killer Wi-Fi
===========================================================================
IPv4 Route Table
===========================================================================
Active Routes:
Network Destination        Netmask          Gateway       Interface  Metric
          0.0.0.0          0.0.0.0    10.18.213.254    10.18.213.203     55
'''),
            {
              4: ['10.0.0.1'],
              9: ['10.18.213.203'],
            },
          ),
          isFalse,
        );
      },
    );

    test('detects split 0/1 and 128/1 routes on a VPN adapter', () {
      expect(
        activeVpnRouteDetected(
          _routeTable('''
 16...........................Meta
===========================================================================
IPv4 Route Table
===========================================================================
Active Routes:
Network Destination        Netmask          Gateway       Interface  Metric
          0.0.0.0        128.0.0.0         On-link          198.18.0.1      0
        128.0.0.0        128.0.0.0         On-link          198.18.0.1      0
'''),
          {
            16: ['198.18.0.1'],
          },
        ),
        isTrue,
      );
    });

    test('does not treat persistent routes as active', () {
      expect(
        activeVpnRouteDetected(
          _routeTable('''
  4...00 ff 24 0d 01 93 ......TAP-Windows Adapter V9
===========================================================================
IPv4 Route Table
===========================================================================
Active Routes:
Network Destination        Netmask          Gateway       Interface  Metric
     192.168.1.0    255.255.255.0         On-link       192.168.1.2    281
===========================================================================
Persistent Routes:
  Network Address          Netmask  Gateway Address  Metric
          0.0.0.0          0.0.0.0         10.0.0.0       1
'''),
          {
            4: ['10.0.0.0'],
          },
        ),
        isFalse,
      );
    });

    test('excludes Microsoft Teredo tunneling routes', () {
      expect(
        activeVpnRouteDetected(
          _routeTable('''
 14...00 00 00 00 00 00 00 e0 Microsoft Teredo Tunneling Adapter
===========================================================================
IPv6 Route Table
===========================================================================
Active Routes:
 If Metric Network Destination      Gateway
 14    331 ::/0                     On-link
'''),
          const {},
        ),
        isFalse,
      );
    });

    test('detects an IPv6 default route on WireGuard', () {
      expect(
        activeVpnRouteDetected(
          _routeTable('''
 16...........................WireGuard Tunnel
===========================================================================
IPv6 Route Table
===========================================================================
Active Routes:
 If Metric Network Destination      Gateway
 16      0 ::/0                     On-link
'''),
          const {},
        ),
        isTrue,
      );
    });
  });

  test('cancellation propagates from the IP lookup', () async {
    final cancelled = Completer<void>();
    final started = Completer<void>();
    final environment = SystemGithubDownloadEnvironment(
      systemProxyEnabled: () => false,
      vpnRouteActive: () async => false,
      ipCountryEndpoints: [Uri.parse('https://geo.test/')],
    );
    final client = _InspectClient((request) async {
      await request.finalize().drain<void>();
      started.complete();
      await (request as http.Abortable).abortTrigger;
      throw http.RequestAbortedException(request.url);
    });

    final pending = environment.shouldForceDirect(
      client,
      cancelled: cancelled.future,
    );
    final rejected = expectLater(
      pending,
      throwsA(isA<http.RequestAbortedException>()),
    );
    await started.future;
    cancelled.complete();
    await rejected;
  });
}

String _routeTable(String body) =>
    '''
===========================================================================
Interface List
$body
''';

class _InspectClient extends http.BaseClient {
  _InspectClient(this.handle);
  final Future<http.StreamedResponse> Function(http.BaseRequest) handle;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      handle(request);
}
