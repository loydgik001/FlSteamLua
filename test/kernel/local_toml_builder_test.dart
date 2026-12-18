import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_steam_lua/features/kernel/local_toml_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:toml/toml.dart';

const _base = 0x180000000;
const _methods = [
  ('IClientUser', 'GetSteamID', 10, 0, 0xD6FC3200, 0xD7058CA5),
  (
    'IClientUser',
    'GetAppOwnershipTicketExtendedData',
    106,
    2,
    0x5578709F,
    0x55D3418F,
  ),
  ('IClientUser', 'RequestEncryptedAppTicket', 121, 2, 0xBBB80477, 0xBC2703B9),
  ('IClientUser', 'GetEncryptedAppTicket', 122, 1, 0x25D6BB1C, 0x2646F563),
  ('IClientUtils', 'GetAppID', 19, 0, 0x09607EC2, 0x0AFEF352),
  ('IClientUtils', 'GetAPICallResult', 24, 3, 0x2D3D3979, 0x2EDFDD1A),
];

Uint8List _ipcImage({
  bool duplicateVtable = false,
  bool missingFencepost = false,
  bool compactStores = false,
  bool splitWrappers = false,
  bool duplicateMethod = false,
  bool missingMethodName = false,
}) {
  final bytes = Uint8List(0x3000);
  final data = ByteData.sublistView(bytes);
  void u16(int at, int value) => data.setUint16(at, value, Endian.little);
  void u32(int at, int value) => data.setUint32(at, value, Endian.little);
  void u64(int at, int value) => data.setUint64(at, value, Endian.little);
  int offset(int rva) => rva - 0xc00;

  u16(0, 0x5a4d);
  u32(0x3c, 0x80);
  u32(0x80, 0x4550);
  u16(0x84, 0x8664);
  u16(0x86, 3);
  u16(0x94, 0xf0);
  u16(0x96, 0x2002);
  const optional = 0x98;
  u16(optional, 0x20b);
  u64(optional + 24, _base);
  u32(optional + 32, 0x1000);
  u32(optional + 36, 0x200);
  u32(optional + 56, 0x4000);
  u32(optional + 60, 0x400);
  u32(optional + 108, 16);
  u32(optional + 112 + 24, 0x3000);
  u32(optional + 112 + 28, _methods.length * (splitWrappers ? 24 : 12));
  for (final entry in [
    ('.text', 0x1000, 0x1000),
    ('.rdata', 0x2000, 0x1000),
    ('.pdata', 0x3000, 0x200),
  ].indexed) {
    final section = 0x188 + entry.$1 * 40;
    bytes.setAll(section, ascii.encode(entry.$2.$1));
    u32(section + 8, entry.$2.$3);
    u32(section + 12, entry.$2.$2);
    u32(section + 16, entry.$2.$3);
    u32(section + 20, offset(entry.$2.$2));
    u32(section + 36, entry.$1 == 0 ? 0x60000020 : 0x40000040);
  }
  bytes.fillRange(offset(0x1000), offset(0x2000), 0xcc);
  for (final entry in [
    ('IClientUser', 0x2100, 0x2200, 0x2400),
    ('IClientUtils', 0x2140, 0x2240, 0x2900),
  ]) {
    bytes.setAll(
      offset(entry.$2 + 16),
      ascii.encode('.?AV${entry.$1}Map@@\x00'),
    );
    u32(offset(entry.$3), 1);
    u32(offset(entry.$3 + 12), entry.$2);
    u32(offset(entry.$3 + 20), entry.$3);
    u64(offset(entry.$4 - 8), _base + entry.$3);
  }
  if (duplicateVtable) u64(offset(0x2c00 - 8), _base + 0x2200);

  for (final entry in _methods.indexed) {
    final index = entry.$1;
    final method = entry.$2;
    final wrapper = 0x1000 + index * 0x100;
    final vtable = method.$1 == 'IClientUser' ? 0x2400 : 0x2900;
    u64(offset(vtable + method.$3 * 8), _base + wrapper);
    final record = offset(0x3000) + index * (splitWrappers ? 24 : 12);
    u32(record, wrapper);
    u32(record + 4, wrapper + (splitWrappers ? 0x20 : 0xf0));
    u32(record + 8, 0x2f00);
    bytes[offset(0x2f00)] = 1;
    if (splitWrappers) {
      final unwind = 0x2f20 + index * 0x20;
      u32(record + 12, wrapper + 0x20);
      u32(record + 16, wrapper + 0xf0);
      u32(record + 20, unwind);
      bytes.setAll(offset(unwind), [0x21, 4, 1, 0]);
      u32(offset(unwind + 8), wrapper);
      u32(offset(unwind + 12), wrapper + 0x20);
      u32(offset(unwind + 16), 0x2f00);
    }
    final nameRva = 0x2d00 + index * 0x50;
    bytes.setAll(offset(nameRva), ascii.encode('${method.$2}\x00'));
    if (!missingMethodName || index != 1) {
      final relative = splitWrappers ? 0x50 : 8;
      bytes.setAll(offset(wrapper + relative), [0x48, 0x8d, 0x0d]);
      data.setInt32(
        offset(wrapper + relative + 3),
        nameRva - (wrapper + relative + 7),
        Endian.little,
      );
    }
    // An immediate contains a C7 lookalike; it is not a wire-constant store.
    bytes.setAll(offset(wrapper + 0x10), [
      0x48,
      0xb8,
      0xc7,
      0x45,
      0x80,
      4,
      3,
      2,
      1,
      0,
    ]);
    if (duplicateMethod && index == 0) {
      u64(offset(vtable + 17 * 8), _base + wrapper);
    }

    void append(
      int relative,
      int value, {
      required bool rsp,
      required int slot,
    }) {
      if (compactStores) {
        final displacement = (ByteData(
          4,
        )..setInt32(0, slot, Endian.little)).buffer.asUint8List();
        final prefix = switch (index % 4) {
          0 => [0xc7, 0x85, ...displacement],
          1 => [0xc7, 0x44, 0x24, 0x30],
          2 => [0xc7, 0x84, 0x24, ...displacement],
          _ => [0xc7, 0x45, slot],
        };
        bytes.setAll(offset(wrapper + relative), [
          ...prefix,
          ...(ByteData(
            4,
          )..setUint32(0, value, Endian.little)).buffer.asUint8List(),
          0x90,
          0x41,
          0xb8,
          4,
          0,
          0,
          0,
        ]);
        return;
      }
      final code = <int>[0x41, 0xb8, 4, 0, 0, 0];
      if (rsp) {
        code.addAll([0xc7, 0x84, 0x24, slot, 0, 0, 0]);
      } else {
        code.addAll([0xc7, 0x45, slot]);
      }
      code.addAll(
        (ByteData(4)..setUint32(0, value, Endian.little)).buffer.asUint8List(),
      );
      code.addAll(
        rsp
            ? [
                0x48,
                0x8d,
                0x94,
                0x24,
                slot,
                0,
                0,
                0,
                0x48,
                0x8d,
                0x4c,
                0x24,
                0x30,
              ]
            : [0x48, 0x8d, 0x55, slot, 0x48, 0x8d, 0x4d, 0xd0],
      );
      code.add(0xe8);
      final displacement = 0x1f00 - (wrapper + relative + code.length + 4);
      code.addAll(
        (ByteData(
          4,
        )..setInt32(0, displacement, Endian.little)).buffer.asUint8List(),
      );
      bytes.setAll(offset(wrapper + relative), code);
    }

    append(0x20, method.$5, rsp: index.isOdd, slot: index.isOdd ? 0x80 : 0x38);
    if (!missingFencepost || index != 1) {
      append(
        0x70,
        method.$6,
        rsp: index.isOdd,
        slot: index.isOdd ? 0x88 : 0x50,
      );
    }
    bytes[offset(wrapper + 0xef)] = 0xc3;
  }
  return bytes;
}

void main() {
  late Directory temporary;
  late Directory steam;
  late Directory output;

  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('local-toml-ipc-');
    steam = await Directory(p.join(temporary.path, 'steam')).create();
    output = await Directory(p.join(temporary.path, 'output')).create();
  });
  tearDown(() => temporary.delete(recursive: true));

  Future<LocalTomlBuildReport> build(Uint8List client) async {
    await File(p.join(steam.path, 'steamclient64.dll')).writeAsBytes(client);
    await File(p.join(steam.path, 'SteamUI.dll')).writeAsBytes(client);
    return buildLocalSteamTomls(steamPath: steam.path, configRoot: output.path);
  }

  File ipcFile(LocalTomlBuildReport report) => File(
    p.join(
      output.path,
      'opensteamtool',
      'ipc',
      'steamclient',
      '${report.clientSha}.toml',
    ),
  );

  for (final (compactStores, splitWrappers) in const [
    (false, false),
    (true, false),
    (true, true),
  ]) {
    test(
      'IPC resolves moved slots by name with compact stores $compactStores and split wrappers $splitWrappers',
      () async {
        final old = File(
          p.join(
            output.path,
            'opensteamtool',
            'ipc',
            'steamclient',
            'old.toml',
          ),
        );
        await old.parent.create(recursive: true);
        await old.writeAsString('old signature');
        final keep = File(p.join(old.parent.path, 'notes.txt'));
        await keep.writeAsString('keep');
        final report = await build(
          _ipcImage(compactStores: compactStores, splitWrappers: splitWrappers),
        );
        final ipc = report.components.singleWhere(
          (item) => item.component == 'ipc/steamclient',
        );
        expect(ipc.success, isTrue, reason: ipc.error);
        expect(ipc.written, isTrue);
        expect(await old.exists(), isFalse);
        expect(await keep.readAsString(), 'keep');
        expect(ipc.resolved, 6);
        final document = TomlDocument.parse(
          await ipcFile(report).readAsString(),
        ).toMap();
        expect(document['IClientUser']['vtable_rva'], '0x2400');
        expect(document['IClientUtils']['vtable_rva'], '0x2900');
        for (final entry in _methods.indexed) {
          final spec = entry.$2;
          final method = document[spec.$1][spec.$2] as Map;
          expect(
            method['wrapper_rva'],
            '0x${(0x1000 + entry.$1 * 0x100).toRadixString(16).toUpperCase()}',
          );
          expect(
            method['funcHash'],
            '0x${spec.$5.toRadixString(16).toUpperCase().padLeft(8, '0')}',
          );
          expect(
            method['fencepost'],
            '0x${spec.$6.toRadixString(16).toUpperCase().padLeft(8, '0')}',
          );
          expect(method['method_index'], spec.$3);
          expect(method['argc'], spec.$4);
        }
      },
    );
  }

  test(
    'IPC rejects two RTTI vtable references without writing a TOML',
    () async {
      final old = File(
        p.join(output.path, 'opensteamtool', 'ipc', 'steamclient', 'old.toml'),
      );
      await old.parent.create(recursive: true);
      await old.writeAsString('old signature');
      final report = await build(_ipcImage(duplicateVtable: true));
      final ipc = report.components.singleWhere(
        (item) => item.component == 'ipc/steamclient',
      );
      expect(ipc.success, isFalse);
      expect(ipc.error, contains('vtable'));
      expect(ipc.error, contains('2'));
      expect(await ipcFile(report).exists(), isFalse);
      expect(await old.readAsString(), 'old signature');
    },
  );

  test('IPC rejects a wrapper without its second wire constant', () async {
    final report = await build(_ipcImage(missingFencepost: true));
    final ipc = report.components.singleWhere(
      (item) => item.component == 'ipc/steamclient',
    );
    expect(ipc.success, isFalse);
    expect(ipc.error, contains('GetAppOwnershipTicketExtendedData'));
    expect(ipc.error, contains('wire constants'));
    expect(await ipcFile(report).exists(), isFalse);
  });

  test(
    'IPC rejects duplicate method slots without replacing the old signature',
    () async {
      final old = File(
        p.join(output.path, 'opensteamtool', 'ipc', 'steamclient', 'old.toml'),
      );
      await old.parent.create(recursive: true);
      await old.writeAsString('old signature');
      final report = await build(_ipcImage(duplicateMethod: true));
      final ipc = report.components.singleWhere(
        (item) => item.component == 'ipc/steamclient',
      );
      expect(ipc.success, isFalse);
      expect(ipc.error, contains('GetSteamID'));
      expect(ipc.error, contains('duplicate'));
      expect(await ipcFile(report).exists(), isFalse);
      expect(await old.readAsString(), 'old signature');
    },
  );

  test(
    'IPC rejects a method without a name even when its old slot is readable',
    () async {
      final report = await build(_ipcImage(missingMethodName: true));
      final ipc = report.components.singleWhere(
        (item) => item.component == 'ipc/steamclient',
      );
      expect(ipc.success, isFalse);
      expect(ipc.error, contains('GetAppOwnershipTicketExtendedData'));
      expect(ipc.error, contains('not found by name'));
      expect(await ipcFile(report).exists(), isFalse);
    },
  );
}
