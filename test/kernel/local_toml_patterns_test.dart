import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_steam_lua/features/kernel/local_toml_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _hook = 'AddProtobufAsBinary';

Uint8List _anchorImage({
  required int textRva,
  bool duplicateAnchor = false,
  bool chainedAnchor = false,
}) {
  final bytes = Uint8List(0xc00);
  final data = ByteData.sublistView(bytes);
  void u16(int offset, int value) =>
      data.setUint16(offset, value, Endian.little);
  void u32(int offset, int value) =>
      data.setUint32(offset, value, Endian.little);
  final stringRva = textRva + 0x1000;
  final pdataRva = textRva + 0x2000;

  u16(0, 0x5a4d);
  u32(0x3c, 0x80);
  u32(0x80, 0x4550);
  u16(0x84, 0x8664);
  u16(0x86, 3);
  u16(0x94, 0xf0);
  const optional = 0x98;
  u16(optional, 0x20b);
  data.setUint64(optional + 24, 0x180000000, Endian.little);
  u32(optional + 32, 0x1000);
  u32(optional + 36, 0x200);
  u32(optional + 56, pdataRva + 0x1000);
  u32(optional + 60, 0x400);
  u32(optional + 108, 16);
  u32(optional + 112 + 24, pdataRva);
  u32(optional + 112 + 28, 24);
  for (final entry in [
    ('.text', textRva, 0x400, 0x400),
    ('.rdata', stringRva, 0x800, 0x200),
    ('.pdata', pdataRva, 0xa00, 0x200),
  ].indexed) {
    final offset = 0x188 + entry.$1 * 40;
    final section = entry.$2;
    bytes.setAll(offset, ascii.encode(section.$1));
    u32(offset + 8, section.$4);
    u32(offset + 12, section.$2);
    u32(offset + 16, section.$4);
    u32(offset + 20, section.$3);
    u32(offset + 36, entry.$1 == 0 ? 0x60000020 : 0x40000040);
  }
  bytes.fillRange(0x400, 0x800, 0xcc);
  bytes.setAll(0x800, ascii.encode('CJSMethodArgs::AddProtobufAsBinary\x00'));

  for (var index = 0; index < 2; index++) {
    final relative = 0x40 + index * 0x100;
    final entryRva = textRva + relative;
    final offset = 0x400 + relative;
    // Both entries share 24 bytes. Byte 25 distinguishes them independently
    // of the string reference at +0x30; the resolver must extend its signature.
    bytes.fillRange(offset, offset + 24, 0x90);
    bytes[offset + 24] = index == 0 ? 0x41 : 0x42;
    bytes[offset + 25] = 0x90;
    if (index == 0 || duplicateAnchor) {
      bytes.setAll(offset + 0x30, [0x48, 0x8d, 0x0d]);
      data.setInt32(
        offset + 0x33,
        stringRva - (entryRva + 0x37),
        Endian.little,
      );
    }
    bytes[offset + 0x3f] = 0xc3;
    u32(0xa00 + index * 12, entryRva);
    u32(0xa00 + index * 12 + 4, entryRva + 0x40);
    u32(0xa00 + index * 12 + 8, stringRva + 0x100);
  }
  bytes[0x900] = 1;
  if (chainedAnchor) {
    u32(0xa08, stringRva + 0x140);
    bytes.setAll(0x940, [0x21, 4, 1, 0]);
    u32(0x948, textRva + 0x140);
    u32(0x94c, textRva + 0x180);
    u32(0x950, stringRva + 0x100);
  }
  return bytes;
}

List<int> _call(int source, int target) => [
  0xe8,
  ...(ByteData(
    4,
  )..setInt32(0, target - source - 5, Endian.little)).buffer.asUint8List(),
];

List<int> _lea(int source, int target) => [
  0x48,
  0x8d,
  0x0d,
  ...(ByteData(
    4,
  )..setInt32(0, target - source - 7, Endian.little)).buffer.asUint8List(),
];

List<int> _body(int size, Map<int, List<int>> instructions) {
  final bytes = Uint8List(size)..fillRange(0, size, 0x90);
  for (final entry in instructions.entries) {
    bytes.setAll(entry.key, entry.value);
  }
  return bytes;
}

Uint8List _patternImage({
  required Map<int, (int, List<int>)> functions,
  required Map<int, String> strings,
  Map<int, int> parents = const {},
}) {
  final bytes = Uint8List(0x5400);
  final data = ByteData.sublistView(bytes);
  void u16(int at, int value) => data.setUint16(at, value, Endian.little);
  void u32(int at, int value) => data.setUint32(at, value, Endian.little);
  int offset(int rva) => rva < 0x4000 ? rva - 0xc00 : rva - 0x1c00;
  u16(0, 0x5a4d);
  u32(0x3c, 0x80);
  u32(0x80, 0x4550);
  u16(0x84, 0x8664);
  u16(0x86, 3);
  u16(0x94, 0xf0);
  const optional = 0x98;
  u16(optional, 0x20b);
  data.setUint64(optional + 24, 0x180000000, Endian.little);
  u32(optional + 32, 0x1000);
  u32(optional + 36, 0x200);
  u32(optional + 56, 0x7000);
  u32(optional + 60, 0x400);
  u32(optional + 108, 16);
  u32(optional + 112 + 24, 0x6000);
  u32(optional + 112 + 28, functions.length * 12);
  for (final entry in [
    ('.text', 0x1000, 0x3000),
    ('.rdata', 0x5000, 0x1000),
    ('.pdata', 0x6000, 0x1000),
  ].indexed) {
    final at = 0x188 + entry.$1 * 40;
    bytes.setAll(at, ascii.encode(entry.$2.$1));
    u32(at + 8, entry.$2.$3);
    u32(at + 12, entry.$2.$2);
    u32(at + 16, entry.$2.$3);
    u32(at + 20, offset(entry.$2.$2));
    u32(at + 36, entry.$1 == 0 ? 0x60000020 : 0x40000040);
  }
  bytes.fillRange(0x400, 0x3400, 0xcc);
  for (final entry in strings.entries) {
    bytes.setAll(offset(entry.key), ascii.encode('${entry.value}\x00'));
  }
  final entries = functions.keys.toList()..sort();
  final unwind = {for (final entry in entries) entry: 0x5f00};
  for (final entry in parents.keys.indexed) {
    unwind[entry.$2] = 0x5800 + entry.$1 * 0x20;
  }
  bytes[offset(0x5f00)] = 1;
  for (final entry in entries.indexed) {
    final function = functions[entry.$2]!;
    bytes.setAll(offset(entry.$2), function.$2);
    final at = offset(0x6000) + entry.$1 * 12;
    u32(at, entry.$2);
    u32(at + 4, function.$1);
    u32(at + 8, unwind[entry.$2]!);
  }
  for (final entry in parents.entries.indexed) {
    final at = offset(unwind[entry.$2.key]!);
    bytes.setAll(at, [0x21, 4, entry.$1.isEven ? 1 : 2, 0]);
    u32(at + 8, entry.$2.value);
    u32(at + 12, functions[entry.$2.value]!.$1);
    u32(at + 16, unwind[entry.$2.value]!);
  }
  return bytes;
}

Uint8List _runFrameImage({bool cyclic = false}) => _patternImage(
  functions: {
    0x1000: (
      0x1080,
      _body(0x80, {
        0: [0x48, 0x83, 0xec, 0x28],
        0x10: _lea(0x1010, 0x5000),
        0x40: _call(0x1040, 0x1200),
      }),
    ),
    0x1100: (
      0x1180,
      _body(0x80, {
        0: [0x48, 0x83, 0xec, 0x38],
        0x10: _lea(0x1110, 0x5080),
        0x40: _call(0x1140, 0x1000),
      }),
    ),
    0x1200: (
      0x1210,
      _body(0x10, {
        0: [0x48, 0x8b, 0xc1, 0xc3],
      }),
    ),
    0x1300: (0x1309, [0x55, 0x48, 0x89, 0xe5, 0x48, 0x83, 0xec, 0x20, 0x90]),
    0x1309: (0x1324, _body(0x1b, {})),
    0x1324: (
      0x1380,
      _body(0x5c, {
        0x10: _lea(0x1334, 0x5100),
        0x20: _lea(0x1344, 0x5180),
        0x30: _call(0x1354, 0x1200),
      }),
    ),
    for (var index = 0; index < 100; index++)
      0x2000 + index * 0x20: (
        0x2010 + index * 0x20,
        _body(0x10, {
          0: _call(0x2000 + index * 0x20, 0x1200),
          15: [0xc3],
        }),
      ),
  },
  strings: {
    0x5000: 'CSteamUIAppController::FillInAppOverview',
    0x5080: 'BuildCompleteAppOverviewChange',
    0x5100: r'<SRC>\public\tier1\utlrbtree.h',
    0x5180: 'IsValidIndex( elem )',
  },
  parents: {0x1309: cyclic ? 0x1309 : 0x1300, 0x1324: 0x1309},
);

Uint8List _depotImage({bool ambiguous = false}) => _patternImage(
  functions: {
    0x1000: (
      0x1010,
      _body(0x10, {
        0: [0x48, 0x83, 0xec, 0x48],
      }),
    ),
    0x1010: (
      0x1080,
      _body(0x70, {0x10: _lea(0x1020, 0x5000), 0x20: _call(0x1030, 0x1400)}),
    ),
    0x1080: (
      0x1100,
      _body(0x80, {
        // A byte scan sees the fake E8 inside mov rax,imm64 as another call.
        0x10: ambiguous
            ? _call(0x1090, 0x1300)
            : [0x48, 0xb8, ..._call(0x1092, 0x1300), 0x90, 0x90, 0x90],
        0x30: _call(0x10b0, 0x1200),
      }),
    ),
    0x1200: (
      0x1280,
      _body(0x80, {
        0: [0x55, 0x48, 0x89, 0xe5],
        0x10: _call(0x1210, 0x1400),
        0x7f: [0xc3],
      }),
    ),
    0x1300: (
      0x1380,
      _body(0x80, {
        0: [
          0x40,
          0x55,
          0x53,
          0x56,
          0x57,
          0x41,
          0x54,
          0x41,
          0x55,
          0x41,
          0x56,
          0x41,
          0x57,
          0x48,
          0x8b,
          0xec,
          0x48,
          0x83,
          0xec,
          0x68,
          0x45,
          0x8b,
          0xf0,
          0x4c,
          0x8b,
          0xc0,
        ],
        0x30: _call(0x1330, 0x1400),
        0x50: [0x07, 0, 0, 0],
        0x7f: [0xc3],
      }),
    ),
    0x1400: (
      0x1480,
      _body(0x80, {
        0: [0x8b, 0xc2, 0xc3],
      }),
    ),
  },
  strings: {0x5000: 'CUserAppManager::BuildDepotDependency'},
  parents: {0x1010: 0x1000, 0x1080: 0x1010},
);

void main() {
  late Directory temporary;
  late Directory steam;
  late Directory output;
  late List<LocalTomlBuildEvent> events;

  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('local-toml-anchors-');
    steam = await Directory(p.join(temporary.path, 'steam')).create();
    output = await Directory(p.join(temporary.path, 'output')).create();
    events = [];
  });
  tearDown(() => temporary.delete(recursive: true));

  Future<LocalTomlBuildReport> build(Uint8List image) async {
    await File(p.join(steam.path, 'steamclient64.dll')).writeAsBytes(image);
    await File(p.join(steam.path, 'SteamUI.dll')).writeAsBytes(image);
    return buildLocalSteamTomls(
      steamPath: steam.path,
      configRoot: output.path,
      onEvent: events.add,
    );
  }

  for (final textRva in [0x1000, 0x5000]) {
    test(
      'string anchor resolves relocated entry at $textRva and extends a duplicate 24-byte prefix',
      () async {
        await build(_anchorImage(textRva: textRva));
        final resolved = events.where(
          (event) =>
              event.kind == LocalTomlBuildEventKind.hookResolved &&
              event.component == 'steamui' &&
              event.name == _hook,
        );

        expect(resolved, hasLength(1));
        expect(
          resolved.single.value,
          '0x${(textRva + 0x40).toRadixString(16).toUpperCase()}',
        );
        expect(
          resolved.single.size,
          25,
          reason: 'Signature size is the actual byte count, not its formatted string length',
        );
      },
    );
  }

  test(
    'two functions referencing the same anchor are rejected without writing',
    () async {
      final report = await build(
        _anchorImage(textRva: 0x1000, duplicateAnchor: true),
      );
      expect(
        events.where(
          (event) =>
              event.kind == LocalTomlBuildEventKind.hookMissing &&
              event.component == 'steamui' &&
              event.name == _hook,
        ),
        hasLength(1),
      );
      expect(
        events.where(
          (event) =>
              event.kind == LocalTomlBuildEventKind.hookResolved &&
              event.component == 'steamui' &&
              event.name == _hook,
        ),
        isEmpty,
      );
      final component = report.components.singleWhere(
        (item) => item.component == 'steamui',
      );
      expect(component.success, isFalse);
      expect(component.written, isFalse);
      expect(
        await File(
          p.join(
            output.path,
            'opensteamtool',
            'pattern',
            'steamui',
            '${report.uiSha}.toml',
          ),
        ).exists(),
        isFalse,
      );
    },
  );

  test('a string anchor in a chained fragment is rejected', () async {
    await build(_anchorImage(textRva: 0x1000, chainedAnchor: true));
    final missing = events.singleWhere(
      (event) =>
          event.kind == LocalTomlBuildEventKind.hookMissing &&
          event.component == 'steamui' &&
          event.name == _hook,
    );
    expect(missing.value, contains('Chained pdata fragment'));
    expect(missing.value, contains('0x1140'));
    expect(
      events.where(
        (event) =>
            event.kind == LocalTomlBuildEventKind.hookResolved &&
            event.component == 'steamui' &&
            event.name == _hook,
      ),
      isEmpty,
    );
  });

  test(
    'RunFrame follows odd and even unwind slots back to its main prologue',
    () async {
      await build(_runFrameImage());
      final resolved = events.singleWhere(
        (event) =>
            event.kind == LocalTomlBuildEventKind.hookResolved &&
            event.component == 'steamui' &&
            event.name == 'CSteamUIAppControllerRunFrame',
      );
      expect(resolved.value, '0x1300');
    },
  );

  test(
    'cyclic unwind chains reject the component without replacing signatures',
    () async {
      final old = File(
        p.join(output.path, 'opensteamtool', 'pattern', 'steamui', 'old.toml'),
      );
      await old.parent.create(recursive: true);
      await old.writeAsString('old signature');
      final report = await build(_runFrameImage(cyclic: true));
      final component = report.components.singleWhere(
        (item) => item.component == 'steamui',
      );
      expect(component.success, isFalse);
      expect(component.error, contains('Cyclic PE chained'));
      expect(await old.readAsString(), 'old signature');
    },
  );

  test('DepotLicenseGate follows chained calls and ignores calls inside immediates', () async {
    await build(_depotImage());
    final resolved = events.singleWhere(
      (event) =>
          event.kind == LocalTomlBuildEventKind.hookResolved &&
          event.component == 'steamclient' &&
          event.name == 'DepotLicenseGate',
    );
    expect(resolved.value, '0x1200');
  });

  test('ambiguous DepotLicenseGate calls reject the component', () async {
    final report = await build(_depotImage(ambiguous: true));
    final missing = events.singleWhere(
      (event) =>
          event.kind == LocalTomlBuildEventKind.hookMissing &&
          event.component == 'steamclient' &&
          event.name == 'DepotLicenseGate',
    );
    expect(missing.value, contains('2 DepotLicenseGate candidates'));
    expect(
      report.components
          .singleWhere((item) => item.component == 'steamclient')
          .written,
      isFalse,
    );
  });
}
