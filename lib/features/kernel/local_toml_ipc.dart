part of 'local_toml_builder.dart';

// RTTI and method-name lookup follow steam-monitor/tools/resolve_ipc.py
// at ac09fad0496f351e2752f0b1bdd8bed4157f25aa.
const _ipcInterfaces = <_IpcInterfaceSpec>[
  _IpcInterfaceSpec('IClientUser', 1, '.?AVIClientUserMap@@', [
    _IpcMethodSpec('GetSteamID', 0),
    _IpcMethodSpec('GetAppOwnershipTicketExtendedData', 2),
    _IpcMethodSpec('RequestEncryptedAppTicket', 2),
    _IpcMethodSpec('GetEncryptedAppTicket', 1),
  ]),
  _IpcInterfaceSpec('IClientUtils', 4, '.?AVIClientUtilsMap@@', [
    _IpcMethodSpec('GetAppID', 0),
    _IpcMethodSpec('GetAPICallResult', 3),
  ]),
];

class _IpcInterfaceSpec {
  const _IpcInterfaceSpec(this.name, this.id, this.typeName, this.methods);
  final String name;
  final int id;
  final String typeName;
  final List<_IpcMethodSpec> methods;
}

class _IpcMethodSpec {
  const _IpcMethodSpec(this.name, this.argc);
  final String name;
  final int argc;
}

class _IpcResolution {
  const _IpcResolution(this.interfaces);
  final Map<String, _IpcInterfaceResolution> interfaces;
}

class _IpcInterfaceResolution {
  const _IpcInterfaceResolution({
    required this.vtableRva,
    required this.methods,
  });
  final int vtableRva;
  final Map<String, _IpcMethodResolution> methods;
}

class _IpcMethodResolution {
  const _IpcMethodResolution({
    required this.methodIndex,
    required this.wrapperRva,
    required this.funcHash,
    required this.fencepost,
  });
  final int methodIndex;
  final int wrapperRva;
  final int funcHash;
  final int fencepost;
}

_IpcResolution _resolveSteamIpc(_PeImage image) {
  final reader = _IpcImageReader(image);
  final interfaces = <String, _IpcInterfaceResolution>{};
  for (final spec in _ipcInterfaces) {
    final type = reader.typeDescriptor(spec);
    final vtable = reader.vtable(spec, type);
    final wanted = spec.methods.map((method) => method.name).toSet();
    final wrappers = <String, (int, _PeFunction)>{};
    for (var index = 0; index < 192; index++) {
      final pointer = reader.u64(vtable + index * 8);
      if (pointer == null) break;
      final function = image.functionsByStart[pointer - image.imageBase];
      if (function == null) continue;
      final name = reader.methodName(function, wanted);
      if (name == null) continue;
      if (wrappers.containsKey(name)) {
        throw FormatException(
          'IPC ${spec.name} $name has duplicate wrapper slots',
        );
      }
      wrappers[name] = (index, function);
    }
    final methods = <String, _IpcMethodResolution>{};
    for (final method in spec.methods) {
      final wrapper = wrappers[method.name];
      if (wrapper == null) {
        throw FormatException(
          'IPC ${spec.name} ${method.name} not found by name',
        );
      }
      methods[method.name] = reader.wireConstants(
        method,
        wrapper.$1,
        wrapper.$2,
      );
    }
    interfaces[spec.name] = _IpcInterfaceResolution(
      vtableRva: vtable,
      methods: methods,
    );
  }
  return _IpcResolution(interfaces);
}

class _IpcImageReader {
  _IpcImageReader(this.image)
    : data = ByteData.sublistView(image.bytes),
      context = _PatternContext(image);
  final _PeImage image;
  final ByteData data;
  final _PatternContext context;

  Iterable<_PeSection> get dataSections => image.sections.where(
    (section) => section.name == '.rdata' || section.name == '.data',
  );

  int? _offset(int rva, int width) {
    final start = image.rvaToOffset(rva);
    final last = image.rvaToOffset(rva + width - 1);
    return start != null && last == start + width - 1 ? start : null;
  }

  int? u64(int rva) {
    final offset = _offset(rva, 8);
    return offset == null ? null : data.getUint64(offset, Endian.little);
  }

  int typeDescriptor(_IpcInterfaceSpec spec) {
    final name = Uint8List.fromList([...spec.typeName.codeUnits, 0]);
    final candidates = <int>{};
    for (final section in dataSections) {
      final end = section.rawOffset + section.rawSize;
      for (var at = section.rawOffset + 16; at + name.length <= end; at++) {
        if (_ipcMatches(image.bytes, at, name)) {
          candidates.add(section.virtualAddress + at - section.rawOffset - 16);
        }
      }
    }
    if (candidates.length != 1) {
      throw FormatException(
        'IPC ${spec.name} has ${candidates.length} RTTI type descriptors',
      );
    }
    return candidates.single;
  }

  int vtable(_IpcInterfaceSpec spec, int typeRva) {
    final locators = <int>{};
    for (final section in dataSections) {
      final end = section.rawOffset + section.rawSize;
      for (var at = section.rawOffset; at + 24 <= end; at += 4) {
        if (data.getUint32(at, Endian.little) == 1 &&
            data.getUint32(at + 12, Endian.little) == typeRva) {
          locators.add(
            image.imageBase + section.virtualAddress + at - section.rawOffset,
          );
        }
      }
    }
    final candidates = <int>{};
    for (final section in dataSections) {
      final end = section.rawOffset + section.rawSize;
      for (var at = section.rawOffset; at + 16 <= end; at += 8) {
        if (locators.contains(data.getUint64(at, Endian.little))) {
          candidates.add(section.virtualAddress + at - section.rawOffset + 8);
        }
      }
    }
    if (candidates.length != 1) {
      throw FormatException(
        'IPC ${spec.name} has ${candidates.length} vtable candidates',
      );
    }
    return candidates.single;
  }

  String? methodName(_PeFunction function, Set<String> wanted) {
    final start = image.rvaToOffset(function.begin)!;
    final textEnd = image.text.virtualAddress + image.text.rawSize;
    final limit = textEnd < function.begin + 0x120
        ? textEnd
        : function.begin + 0x120;
    final end = image.rvaToOffset(limit - 1)! + 1;
    final names = <String>{};
    final bytes = image.bytes;
    List<_PeFunction>? chunks;
    for (var at = start; at + 7 <= end; at++) {
      if (!const {0x48, 0x49, 0x4c, 0x4d}.contains(bytes[at]) ||
          bytes[at + 1] != 0x8d ||
          bytes[at + 2] & 0xc7 != 0x05) {
        continue;
      }
      final target =
          function.begin +
          at -
          start +
          7 +
          data.getInt32(at + 3, Endian.little);
      for (final name in wanted) {
        final offset = _offset(target, name.length + 1);
        if (offset != null &&
            bytes[offset + name.length] == 0 &&
            _ipcMatches(bytes, offset, name.codeUnits)) {
          chunks ??= context
              .functionChunks(function.begin)
              .map((begin) => image.functionsByStart[begin]!)
              .toList();
          final source = function.begin + at - start;
          if (chunks.any(
            (chunk) => source >= chunk.begin && source + 7 <= chunk.end,
          )) {
            names.add(name);
          }
        }
      }
    }
    if (names.length > 1) {
      throw const FormatException(
        'IPC wrapper references multiple method names',
      );
    }
    return names.firstOrNull;
  }

  _IpcMethodResolution wireConstants(
    _IpcMethodSpec method,
    int index,
    _PeFunction function,
  ) {
    final values = <int>[];
    final limit = function.begin + 0x400;
    for (final begin in context.functionChunks(function.begin)) {
      if (begin < function.begin || begin >= limit) continue;
      final start = image.rvaToOffset(begin)!;
      for (final instruction in image.instructions(
        image.functionsByStart[begin]!,
      )) {
        if (begin + instruction.end - start > limit) break;
        if (!instruction.isDwordStore) continue;
        values.add(data.getUint32(instruction.immediateOffset, Endian.little));
        if (values.length == 2) {
          return _IpcMethodResolution(
            methodIndex: index,
            wrapperRva: function.begin,
            funcHash: values[0],
            fencepost: values[1],
          );
        }
      }
    }
    throw FormatException(
      'IPC wrapper ${method.name} requires two wire constants',
    );
  }
}

bool _ipcMatches(Uint8List bytes, int offset, List<int> expected) {
  if (offset + expected.length > bytes.length) return false;
  for (var index = 0; index < expected.length; index++) {
    if (bytes[offset + index] != expected[index]) return false;
  }
  return true;
}

String _ipcToml(String sha, _IpcResolution resolution) {
  final output = StringBuffer()
    ..writeln('# Generated locally by FlSteamLua')
    ..writeln('# Temporary signatures for Steam steamclient $sha')
    ..writeln();
  for (final interface in _ipcInterfaces) {
    final result = resolution.interfaces[interface.name]!;
    output
      ..writeln('[${interface.name}]')
      ..writeln('interface_id = ${interface.id}')
      ..writeln('vtable_rva = "${_hex(result.vtableRva)}"')
      ..writeln();
    for (final method in interface.methods) {
      final resolved = result.methods[method.name]!;
      output
        ..writeln('[${interface.name}.${method.name}]')
        ..writeln('method_index = ${resolved.methodIndex}')
        ..writeln('funcHash = "${_hex32(resolved.funcHash)}"')
        ..writeln('wrapper_rva = "${_hex(resolved.wrapperRva)}"')
        ..writeln('fencepost = "${_hex32(resolved.fencepost)}"')
        ..writeln('argc = ${method.argc}')
        ..writeln();
    }
  }
  return output.toString();
}
