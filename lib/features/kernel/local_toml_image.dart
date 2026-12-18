// PE indexes adapted from steam-monitor tools/migrate_patterns.py and
// tools/resolve_patterns.py at ac09fad0496f351e2752f0b1bdd8bed4157f25aa.
part of 'local_toml_builder.dart';

class _PeImage {
  _PeImage._({
    required this.bytes,
    required this.imageBase,
    required this.sections,
    required this.functions,
    required this.functionRoots,
    required this.imports,
  });

  factory _PeImage.parse(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    void requireRange(int offset, int length, String label) {
      if (offset < 0 || length < 0 || offset > bytes.length - length) {
        throw FormatException('Truncated PE $label');
      }
    }

    requireRange(0, 0x40, 'DOS header');
    if (data.getUint16(0, Endian.little) != 0x5a4d) {
      throw const FormatException('Not a PE image');
    }
    final peOffset = data.getUint32(0x3c, Endian.little);
    requireRange(peOffset, 24, 'COFF header');
    if (data.getUint32(peOffset, Endian.little) != 0x4550 ||
        data.getUint16(peOffset + 4, Endian.little) != 0x8664) {
      throw const FormatException('Expected an x64 PE image');
    }
    final sectionCount = data.getUint16(peOffset + 6, Endian.little);
    final optionalSize = data.getUint16(peOffset + 20, Endian.little);
    final optionalOffset = peOffset + 24;
    requireRange(optionalOffset, optionalSize, 'optional header');
    if (optionalSize < 144 ||
        data.getUint16(optionalOffset, Endian.little) != 0x20b) {
      throw const FormatException('Expected a PE32+ image');
    }
    final directoryCount = data.getUint32(optionalOffset + 108, Endian.little);
    if (directoryCount <= 3 || directoryCount > (optionalSize - 112) ~/ 8) {
      throw const FormatException('Invalid PE data directories');
    }
    final sectionOffset = optionalOffset + optionalSize;
    requireRange(sectionOffset, sectionCount * 40, 'section table');
    final sections = <_PeSection>[];
    for (var i = 0; i < sectionCount; i++) {
      final offset = sectionOffset + i * 40;
      var nameEnd = offset;
      while (nameEnd < offset + 8 && bytes[nameEnd] != 0) {
        nameEnd++;
      }
      final section = _PeSection(
        name: String.fromCharCodes(bytes, offset, nameEnd),
        virtualAddress: data.getUint32(offset + 12, Endian.little),
        virtualSize: data.getUint32(offset + 8, Endian.little),
        rawOffset: data.getUint32(offset + 20, Endian.little),
        rawSize: data.getUint32(offset + 16, Endian.little),
      );
      requireRange(
        section.rawOffset,
        section.rawSize,
        '${section.name} section',
      );
      sections.add(section);
    }
    if (sections.where((section) => section.name == '.text').length != 1) {
      throw const FormatException('PE code section is unavailable');
    }

    int mapped(int rva, int length, String label) {
      for (final section in sections) {
        final relative = rva - section.virtualAddress;
        if (relative >= 0 &&
            relative < section.rawSize &&
            length <= section.rawSize - relative) {
          return section.rawOffset + relative;
        }
      }
      throw FormatException('Unmapped PE $label');
    }

    String cString(int rva, String label) {
      final start = mapped(rva, 1, label);
      final section = sections.firstWhere(
        (section) =>
            start >= section.rawOffset &&
            start < section.rawOffset + section.rawSize,
      );
      var end = start;
      final limit = section.rawOffset + section.rawSize;
      while (end < limit && bytes[end] != 0) {
        end++;
      }
      if (end == limit) throw FormatException('Unterminated PE $label');
      return String.fromCharCodes(bytes, start, end);
    }

    final directories = optionalOffset + 112;
    final exceptionRva = data.getUint32(directories + 3 * 8, Endian.little);
    final exceptionSize = data.getUint32(
      directories + 3 * 8 + 4,
      Endian.little,
    );
    if (exceptionSize == 0 || exceptionSize % 12 != 0) {
      throw const FormatException('PE exception directory is unavailable');
    }
    final exceptionOffset = mapped(
      exceptionRva,
      exceptionSize,
      'exception directory',
    );
    final functionsByStart = <int, _PeFunction>{};
    for (var i = 0; i < exceptionSize; i += 12) {
      final begin = data.getUint32(exceptionOffset + i, Endian.little);
      final end = data.getUint32(exceptionOffset + i + 4, Endian.little);
      if (begin == 0 && end == 0) continue;
      if (end <= begin) {
        throw const FormatException('Invalid PE function range');
      }
      mapped(begin, end - begin, 'function range');
      final unwind = data.getUint32(exceptionOffset + i + 8, Endian.little);
      int? parent;
      if (unwind != 0 && unwind & 0x80000000 == 0) {
        final unwindOffset = mapped(unwind, 4, 'unwind header');
        final flags = bytes[unwindOffset] >> 3;
        if (flags & 4 != 0) {
          if (flags & 3 != 0) {
            throw const FormatException('Invalid PE chained unwind flags');
          }
          final slots = (bytes[unwindOffset + 2] + 1) & ~1;
          final chainOffset = mapped(
            unwind + 4 + slots * 2,
            12,
            'chained runtime function',
          );
          parent = data.getUint32(chainOffset, Endian.little);
        }
      }
      functionsByStart[begin] = _PeFunction(begin, end, parent: parent);
    }
    if (functionsByStart.isEmpty) {
      throw const FormatException('PE function entries are unavailable');
    }
    final functions = functionsByStart.values.toList()
      ..sort((left, right) => left.begin.compareTo(right.begin));
    final functionRoots = <int, int>{};
    for (final function in functions) {
      final chain = <int>[];
      final seen = <int>{};
      var current = function.begin;
      while (!functionRoots.containsKey(current)) {
        if (!seen.add(current)) {
          throw const FormatException('Cyclic PE chained runtime functions');
        }
        final record = functionsByStart[current];
        if (record == null) {
          throw const FormatException('Missing PE chained runtime function');
        }
        chain.add(current);
        final parent = record.parent;
        if (parent == null) {
          functionRoots[current] = current;
          break;
        }
        current = parent;
      }
      final root = functionRoots[current]!;
      for (final fragment in chain) {
        functionRoots[fragment] = root;
      }
    }

    final imports = <(String, String, int)>[];
    final importRva = data.getUint32(directories + 8, Endian.little);
    final importSize = data.getUint32(directories + 12, Endian.little);
    if (importRva != 0 && importSize != 0) {
      final importOffset = mapped(importRva, importSize, 'import directory');
      for (var i = 0; i + 20 <= importSize; i += 20) {
        final descriptor = importOffset + i;
        final nameRva = data.getUint32(descriptor + 12, Endian.little);
        if (nameRva == 0) break;
        final dll = cString(nameRva, 'import DLL name');
        final originalThunk = data.getUint32(descriptor, Endian.little);
        final firstThunk = data.getUint32(descriptor + 16, Endian.little);
        final lookup = originalThunk == 0 ? firstThunk : originalThunk;
        for (var index = 0; ; index++) {
          final offset = mapped(lookup + index * 8, 8, 'import thunk');
          final thunk = data.getUint64(offset, Endian.little);
          if (thunk == 0) break;
          final slot = firstThunk + index * 8;
          mapped(slot, 8, 'import address slot');
          if (thunk & 0x8000000000000000 != 0) continue;
          mapped(thunk, 2, 'import hint');
          imports.add((dll, cString(thunk + 2, 'import symbol'), slot));
        }
      }
    }
    return _PeImage._(
      bytes: bytes,
      imageBase: data.getUint64(optionalOffset + 24, Endian.little),
      sections: List.unmodifiable(sections),
      functions: List.unmodifiable(functions),
      functionRoots: Map.unmodifiable(functionRoots),
      imports: imports,
    );
  }

  final Uint8List bytes;
  final int imageBase;
  final List<_PeSection> sections;
  final List<_PeFunction> functions;
  final Map<int, int> functionRoots;
  late final Map<int, _PeFunction> functionsByStart = {
    for (final function in functions) function.begin: function,
  };
  final List<(String, String, int)> imports;
  late final _PeSection text = sections.firstWhere(
    (section) => section.name == '.text',
  );

  Iterable<_X64Instruction> instructions(_PeFunction function) sync* {
    final start = rvaToOffset(function.begin)!;
    final end = rvaToOffset(function.end - 1)! + 1;
    var at = start;
    while (at < end) {
      final _X64Instruction instruction;
      try {
        instruction = _decodeX64Instruction(bytes, at, end);
      } on FormatException {
        // A pdata span can end in inline jump-table data. Linear disassembly
        // stops at undecodable bytes rather than treating data as instructions.
        break;
      }
      yield instruction;
      at = instruction.end;
    }
  }

  int? rvaToOffset(int rva) {
    for (final section in sections) {
      final relative = rva - section.virtualAddress;
      if (relative >= 0 && relative < section.rawSize) {
        return section.rawOffset + relative;
      }
    }
    return null;
  }

  List<int> scan(Uint8List pattern) {
    if (pattern.isEmpty) return [];
    final result = <int>[];
    final end = text.rawOffset + text.rawSize;
    for (
      var offset = text.rawOffset;
      offset + pattern.length <= end;
      offset++
    ) {
      if (bytes[offset] == pattern[0] && _matchesAt(bytes, offset, pattern)) {
        result.add(text.virtualAddress + offset - text.rawOffset);
      }
    }
    return result;
  }
}

class _PeSection {
  const _PeSection({
    required this.name,
    required this.virtualAddress,
    required this.virtualSize,
    required this.rawOffset,
    required this.rawSize,
  });

  final String name;
  final int virtualAddress;
  final int virtualSize;
  final int rawOffset;
  final int rawSize;
}

class _PeFunction {
  const _PeFunction(this.begin, this.end, {this.parent});
  final int begin;
  final int end;
  final int? parent;
}

final _patternSourceRoot = RegExp(
  r'^[A-Za-z]:\\buildworker\\[^\\]+\\build\\src\\',
);
String _canonicalPatternString(String value) =>
    value.replaceFirst(_patternSourceRoot, '<SRC>\\');

class _PatternContext {
  _PatternContext(this.image) {
    entries = image.functions.map((function) => function.begin).toList();
    entrySet = entries.toSet();
    for (var i = 0; i < entries.length; i++) {
      _sizes[entries[i]] = i + 1 < entries.length
          ? entries[i + 1] - entries[i]
          : 0;
    }
    final bytes = image.bytes;
    for (final section in image.sections.where(
      (section) => section.name == '.rdata',
    )) {
      final limit = section.rawOffset + section.rawSize;
      var offset = section.rawOffset;
      while (offset < limit) {
        if (bytes[offset] < 32 || bytes[offset] >= 127) {
          offset++;
          continue;
        }
        var end = offset + 1;
        while (end < limit && bytes[end] >= 32 && bytes[end] < 127) {
          end++;
        }
        if (end - offset >= 5 && (end == limit || bytes[end] == 0)) {
          final rva = section.virtualAddress + offset - section.rawOffset;
          final value = String.fromCharCodes(bytes, offset, end);
          strings[rva] = value;
          canonText
              .putIfAbsent(_canonicalPatternString(value), () => [])
              .add(rva);
        }
        offset = end;
      }
    }
  }

  final _PeImage image;
  late final List<int> entries;
  late final Set<int> entrySet;
  final Map<int, String> strings = {};
  final Map<String, List<int>> canonText = {};
  final Map<int, int> _sizes = {};
  Map<int, Set<int>>? _xrefs;
  Map<int, Set<int>>? _callers;
  Map<int, List<String>>? _refsByFunction;
  final Map<int, Map<int, int>> _callees = {};
  final Map<int, Map<String, List<int>>> _prefixes = {};
  final Map<int, List<_X64Instruction>> _instructions = {};
  List<(int, List<int>)>? _vtableRuns;

  int _upperBound(int value) {
    var low = 0;
    var high = entries.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (entries[middle] <= value) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  int? funcOf(int rva) {
    final index = _upperBound(rva) - 1;
    return index < 0 ? null : entries[index];
  }

  Map<int, Set<int>> xrefMap() {
    if (_xrefs != null) return _xrefs!;
    final result = <int, Set<int>>{};
    final bytes = image.bytes;
    final data = ByteData.sublistView(bytes);
    final text = image.text;
    final end = text.rawOffset + text.rawSize;
    for (var offset = text.rawOffset; offset + 7 <= end; offset++) {
      if (!_ripReferenceAt(offset)) continue;
      final source = text.virtualAddress + offset - text.rawOffset;
      final target = source + 7 + data.getInt32(offset + 3, Endian.little);
      if (!strings.containsKey(target)) continue;
      final function = funcOf(source);
      if (function != null) result.putIfAbsent(target, () => {}).add(function);
    }
    return _xrefs = result;
  }

  bool _ripReferenceAt(int offset) {
    final bytes = image.bytes;
    return (bytes[offset] == 0x48 ||
            bytes[offset] == 0x4c ||
            bytes[offset] == 0x4d) &&
        (bytes[offset + 1] == 0x8d || bytes[offset + 1] == 0x8b) &&
        bytes[offset + 2] & 0xc7 == 0x05;
  }

  Map<int, List<String>> refsByFunc() {
    if (_refsByFunction != null) return _refsByFunction!;
    final result = <int, List<String>>{};
    final xrefs = xrefMap();
    for (final entry in strings.entries) {
      for (final function in xrefs[entry.key] ?? const <int>{}) {
        result
            .putIfAbsent(function, () => [])
            .add(_canonicalPatternString(entry.value));
      }
    }
    return _refsByFunction = result;
  }

  Set<int> referencingFuncs(String text) {
    final xrefs = xrefMap();
    return {
      for (final rva
          in canonText[_canonicalPatternString(text)] ?? const <int>[])
        ...?xrefs[rva],
    };
  }

  int funcSize(int function) => _sizes[function] ?? 0;

  List<_X64Instruction> instructions(int function) => _instructions.putIfAbsent(
    function,
    () => image.instructions(image.functionsByStart[function]!).toList(),
  );

  List<int> functionChunks(int function) {
    final root = image.functionRoots[function]!;
    final chained = image.functions
        .where((entry) => image.functionRoots[entry.begin] == root)
        .map((entry) => entry.begin)
        .toList();
    if (chained.length > 1) return chained;

    final result = [root];
    var current = root;
    final data = ByteData.sublistView(image.bytes);
    for (var count = 0; count < 12; count++) {
      final end = image.functionsByStart[current]!.end;
      if (!entrySet.contains(end)) break;
      final last = instructions(current).lastOrNull;
      if (last != null) {
        if (last.isReturn) break;
        if (last.isDirectJump) {
          final source = current + last.offset - image.rvaToOffset(current)!;
          if (!entrySet.contains(last.relativeTarget(source, data))) break;
        }
      }
      result.add(end);
      current = end;
    }
    return result;
  }

  Map<int, int> directCallees(int function) {
    final result = <int, int>{};
    final start = image.rvaToOffset(function)!;
    final data = ByteData.sublistView(image.bytes);
    for (final instruction in instructions(function)) {
      if (!instruction.isDirectCall) continue;
      final target = instruction.relativeTarget(
        function + instruction.offset - start,
        data,
      );
      if (entrySet.contains(target)) {
        result.update(target, (count) => count + 1, ifAbsent: () => 1);
      }
    }
    return result;
  }

  int _functionEndOffset(int function, int start) {
    final nextIndex = _upperBound(function);
    final next = nextIndex < entries.length
        ? image.rvaToOffset(entries[nextIndex])
        : null;
    final limit = image.text.rawOffset + image.text.rawSize;
    final end = next ?? start + 0x2000;
    return end < limit ? end : limit;
  }

  Map<int, int> callees(int function) => _callees.putIfAbsent(function, () {
    final result = <int, int>{};
    final start = image.rvaToOffset(function)!;
    final end = _functionEndOffset(function, start);
    final data = ByteData.sublistView(image.bytes);
    for (var offset = start; offset + 5 < end; offset++) {
      final opcode = image.bytes[offset];
      if (opcode != 0xe8 && opcode != 0xe9) continue;
      final target =
          function +
          offset -
          start +
          5 +
          data.getInt32(offset + 1, Endian.little);
      if (entrySet.contains(target)) {
        result.update(target, (count) => count + 1, ifAbsent: () => 1);
      }
    }
    return result;
  });

  Map<int, Set<int>> callersMap() {
    if (_callers != null) return _callers!;
    final result = <int, Set<int>>{};
    final text = image.text;
    final data = ByteData.sublistView(image.bytes);
    final end = text.rawOffset + text.rawSize;
    for (var offset = text.rawOffset; offset + 5 < end; offset++) {
      final opcode = image.bytes[offset];
      if (opcode != 0xe8 && opcode != 0xe9) continue;
      final source = text.virtualAddress + offset - text.rawOffset;
      final target = source + 5 + data.getInt32(offset + 1, Endian.little);
      if (!entrySet.contains(target)) continue;
      final function = funcOf(source);
      if (function != null) result.putIfAbsent(target, () => {}).add(function);
    }
    return _callers = result;
  }

  Set<int> e8Srcs(int target) {
    final result = <int>{};
    final text = image.text;
    final data = ByteData.sublistView(image.bytes);
    final end = text.rawOffset + text.rawSize;
    for (var offset = text.rawOffset; offset + 5 < end; offset++) {
      if (image.bytes[offset] != 0xe8) continue;
      final source = text.virtualAddress + offset - text.rawOffset;
      if (source + 5 + data.getInt32(offset + 1, Endian.little) != target) {
        continue;
      }
      final function = funcOf(source);
      if (function == null) continue;
      final start = image.rvaToOffset(function)!;
      if (start <= offset && offset < _functionEndOffset(function, start)) {
        result.add(function);
      }
    }
    return result;
  }

  Map<int, int> e8CountMany(Set<int> targets) {
    final result = {for (final target in targets) target: 0};
    final text = image.text;
    final data = ByteData.sublistView(image.bytes);
    final end = text.rawOffset + text.rawSize;
    for (var offset = text.rawOffset; offset + 5 < end; offset++) {
      if (image.bytes[offset] != 0xe8) continue;
      final target =
          text.virtualAddress +
          offset -
          text.rawOffset +
          5 +
          data.getInt32(offset + 1, Endian.little);
      if (result.containsKey(target)) result[target] = result[target]! + 1;
    }
    return result;
  }

  int e8Count(int target) => e8CountMany({target})[target]!;

  List<int> iatSlots(String dllSub, String name) => [
    for (final (dll, symbol, slot) in image.imports)
      if (dll.toLowerCase().contains(dllSub.toLowerCase()) && symbol == name)
        slot,
  ];

  Map<int, Set<int>> ff15Refs(Set<int> slots) {
    final result = <int, Set<int>>{};
    final text = image.text;
    final data = ByteData.sublistView(image.bytes);
    final end = text.rawOffset + text.rawSize;
    for (var offset = text.rawOffset; offset + 6 < end; offset++) {
      if (image.bytes[offset] != 0xff || image.bytes[offset + 1] != 0x15) {
        continue;
      }
      final source = text.virtualAddress + offset - text.rawOffset;
      final target = source + 6 + data.getInt32(offset + 2, Endian.little);
      if (!slots.contains(target)) continue;
      final function = funcOf(source);
      if (function != null) result.putIfAbsent(target, () => {}).add(function);
    }
    return result;
  }

  List<(int, List<int>)> vtableRuns({int minLength = 4}) {
    if (_vtableRuns == null) {
      final runs = <(int, List<int>)>[];
      final data = ByteData.sublistView(image.bytes);
      for (final section in image.sections.where(
        (section) => section.name == '.rdata',
      )) {
        final end = section.rawOffset + section.rawSize;
        var offset = section.rawOffset;
        while (offset + 8 <= end) {
          final value = data.getUint64(offset, Endian.little) - image.imageBase;
          if (!entrySet.contains(value)) {
            offset += 8;
            continue;
          }
          final start = offset;
          final functions = <int>[];
          while (offset + 8 <= end) {
            final function =
                data.getUint64(offset, Endian.little) - image.imageBase;
            if (!entrySet.contains(function)) break;
            functions.add(function);
            offset += 8;
          }
          runs.add((
            section.virtualAddress + start - section.rawOffset,
            functions,
          ));
        }
      }
      _vtableRuns = runs;
    }
    return _vtableRuns!.where((run) => run.$2.length >= minLength).toList();
  }

  Map<String, List<int>> prefixIndex(int length) =>
      _prefixes.putIfAbsent(length, () {
        final result = <String, List<int>>{};
        for (final entry in entries) {
          final offset = image.rvaToOffset(entry)!;
          final end = offset + length < image.bytes.length
              ? offset + length
              : image.bytes.length;
          final key = String.fromCharCodes(image.bytes, offset, end);
          result.putIfAbsent(key, () => []).add(entry);
        }
        return result;
      });
}
