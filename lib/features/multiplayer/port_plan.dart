import 'dart:io';

import 'package:path/path.dart' as p;

typedef PortRule = ({String protocol, String address, int port, int exposed});

bool isLocalPortAddress(String address) {
  final ip = InternetAddress.tryParse(address);
  if (ip == null || ip.type != InternetAddressType.IPv4) return false;
  final octets = ip.rawAddress;
  if (octets.join('.') != address) return false;
  return ip.isLoopback ||
      ip.isLinkLocal ||
      octets[0] == 10 ||
      (octets[0] == 172 && octets[1] >= 16 && octets[1] <= 31) ||
      (octets[0] == 192 && octets[1] == 168);
}

int? parsePortNumber(String value) {
  final number = int.tryParse(value, radix: 10);
  return number != null && number > 0 && number <= 65535 ? number : null;
}

bool validPortExclusions(String text) {
  for (final item in text.split(',')) {
    if (item.trim().isEmpty) continue;
    final bounds = item.split('-');
    if (bounds.length > 2) return false;
    final first = parsePortNumber(bounds.first);
    final last = parsePortNumber(bounds.last);
    if (first == null || last == null || first > last) return false;
  }
  return true;
}

bool _executable(String path) =>
    p.windows.isAbsolute(path) && path.toLowerCase().endsWith('.exe');

PortRule _readPort(Object? value) {
  if (value
      case {
        'protocol': String protocol,
        'address': String address,
        'port': int port,
        'exposed': int exposed,
      }
      when value.length == 4 &&
          (protocol == 'tcp' || protocol == 'udp') &&
          isLocalPortAddress(address) &&
          port > 0 &&
          port <= 65535 &&
          exposed > 0 &&
          exposed <= 65535) {
    return (protocol: protocol, address: address, port: port, exposed: exposed);
  }
  throw const FormatException();
}

enum PortPlanError { conflict, limit }

class PortPlan {
  PortPlan();

  factory PortPlan.fromJson(Map<String, dynamic> json) {
    final plan = PortPlan();
    if (json.isEmpty) return plan;
    if (json
        case {
          'manual': List<Object?> manual,
          'track': List<Object?> track,
          'exclude': String exclude,
        }
        when json.length == 3 &&
            manual.length <= maxPorts &&
            track.length <= maxPrograms &&
            validPortExclusions(exclude)) {
      for (final path in track) {
        if (path is! String || !_executable(path)) {
          throw const FormatException();
        }
        plan.tracked[path.toLowerCase()] = path;
      }
      if (plan.add(manual.map(_readPort)) != null ||
          plan.manual.length != manual.length) {
        throw const FormatException();
      }
      plan.exclude = exclude;
      return plan;
    }
    throw const FormatException();
  }

  static const maxPorts = 128;
  static const maxPrograms = 32;
  final manual = <PortRule>{};
  final tracked = <String, String>{};
  String exclude = '';

  int get count => manual.length + tracked.length;

  PortPlanError? add(Iterable<PortRule> ports) {
    final combined = {...manual, ...ports};
    if (combined.length > maxPorts) return PortPlanError.limit;
    final endpoints = {
      for (final rule in combined) (rule.protocol, rule.exposed),
    };
    if (endpoints.length != combined.length) return PortPlanError.conflict;
    manual.addAll(combined);
    return null;
  }

  Map<String, dynamic> toJson() => {
    'manual': [
      for (final rule in manual)
        {
          'protocol': rule.protocol,
          'address': rule.address,
          'port': rule.port,
          'exposed': rule.exposed,
        },
    ],
    'track': tracked.values.toList(),
    'exclude': exclude.trim(),
  };
}

class ListeningProcess {
  ListeningProcess._(
    this.name,
    this.path,
    this.pid,
    this.memory,
    this.background,
    this.ports,
  );

  factory ListeningProcess.fromJson(Map<String, dynamic> json) {
    if (json
        case {
          'name': String name,
          'path': String path,
          'pid': int pid,
          'memory': int memory,
          'background': bool background,
          'ports': List<Object?> ports,
        }
        when name.isNotEmpty && pid >= 0 && memory >= 0) {
      return ListeningProcess._(
        name,
        path,
        pid,
        memory,
        background,
        ports.map(_readPort).toList(),
      );
    }
    throw const FormatException();
  }

  final String name;
  final String path;
  final int pid;
  final int memory;
  final bool background;
  final List<PortRule> ports;

  bool get canTrack => _executable(path);

  List<PortRule> matchingPorts(String query, bool hideTemporary) {
    final matchName = name.toLowerCase().contains(query);
    return [
      for (final port in ports)
        if ((!hideTemporary || port.port < 49152) &&
            (matchName || port.port.toString().contains(query)))
          port,
    ];
  }
}
