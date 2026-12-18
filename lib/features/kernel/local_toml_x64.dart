part of 'local_toml_builder.dart';

class _X64Instruction {
  const _X64Instruction({
    required this.offset,
    required this.end,
    required this.opcode,
    required this.modRm,
    required this.immediateOffset,
    required this.immediateSize,
    required this.rexW,
  });

  final int offset;
  final int end;
  final int opcode;
  final int? modRm;
  final int immediateOffset;
  final int immediateSize;
  final bool rexW;

  bool get isDirectCall => opcode == 0xe8;
  bool get isDirectJump => opcode == 0xe9 || opcode == 0xeb;
  bool get isReturn => const {0xc2, 0xc3, 0xca, 0xcb, 0xcf}.contains(opcode);
  bool get isDwordStore =>
      opcode == 0xc7 &&
      !rexW &&
      immediateSize == 4 &&
      modRm! >> 6 != 3 &&
      ((modRm! >> 3) & 7) == 0;

  int relativeTarget(int rva, ByteData data) =>
      rva +
      end -
      offset +
      (immediateSize == 1
          ? data.getInt8(immediateOffset)
          : data.getInt32(immediateOffset, Endian.little));
}

_X64Instruction _decodeX64Instruction(Uint8List bytes, int start, int end) {
  var at = start;
  void require(int length) {
    if (at > end - length) {
      throw const FormatException('Truncated x64 instruction');
    }
  }

  var operand16 = false;
  var address32 = false;
  var rexW = false;
  var prefix = 0;
  while (true) {
    require(1);
    final byte = bytes[at];
    if (const {
      0xf0,
      0xf2,
      0xf3,
      0x2e,
      0x36,
      0x3e,
      0x26,
      0x64,
      0x65,
      0x66,
      0x67,
    }.contains(byte)) {
      if (byte == 0x66) operand16 = true;
      if (byte == 0x67) address32 = true;
      if (byte == 0x66 || byte == 0xf2 || byte == 0xf3) prefix = byte;
      rexW = false;
      at++;
    } else if (byte >= 0x40 && byte <= 0x4f) {
      rexW = byte & 8 != 0;
      at++;
    } else {
      break;
    }
    if (at - start >= 15) {
      throw const FormatException('Invalid x64 instruction length');
    }
  }

  var opcode = bytes[at++];
  var map = 0;
  var vector = false;
  if (opcode == 0xc5) {
    require(2);
    vector = true;
    map = 1;
    prefix = const [0, 0x66, 0xf3, 0xf2][bytes[at++] & 3];
    rexW = false;
    opcode = bytes[at++];
    operand16 = false;
  } else if (opcode == 0xc4 || opcode == 0x62) {
    final evex = opcode == 0x62;
    require(evex ? 4 : 3);
    vector = true;
    map = bytes[at++] & (evex ? 7 : 31);
    rexW = bytes[at] & 0x80 != 0;
    prefix = const [0, 0x66, 0xf3, 0xf2][bytes[at++] & 3];
    if (evex) at++;
    opcode = bytes[at++];
    operand16 = false;
  } else if (opcode == 0x0f) {
    require(1);
    map = 1;
    opcode = bytes[at++];
    if (opcode == 0x38 || opcode == 0x3a) {
      map = opcode == 0x38 ? 2 : 3;
      require(1);
      opcode = bytes[at++];
    }
  }

  final operandSize = operand16 && !rexW ? 2 : 4;
  final (hasModRm, immediate) = _x64Operands(
    map,
    opcode,
    operandSize,
    address32: address32,
    rexW: rexW,
    prefix: prefix,
  );
  var immediateSize = immediate;
  int? modRm;
  if (hasModRm) {
    require(1);
    modRm = bytes[at++];
    final mod = modRm >> 6;
    final rm = modRm & 7;
    var displacement = mod == 1 ? 1 : (mod == 2 ? 4 : 0);
    if (mod != 3 && rm == 4) {
      require(1);
      final sib = bytes[at++];
      if (mod == 0 && (sib & 7) == 5) displacement = 4;
    } else if (mod == 0 && rm == 5) {
      displacement = 4;
    }
    require(displacement);
    at += displacement;
    if (map == 0 && (opcode == 0xf6 || opcode == 0xf7)) {
      immediateSize = ((modRm >> 3) & 7) <= 1
          ? (opcode == 0xf6 ? 1 : operandSize)
          : 0;
    }
  }
  final immediateOffset = at;
  require(immediateSize);
  at += immediateSize;
  if (at - start > 15) {
    throw const FormatException('Invalid x64 instruction length');
  }
  final encodedOpcode = vector
      ? 0x100000 | (map << 8) | opcode
      : switch (map) {
          0 => opcode,
          1 => 0x0f00 | opcode,
          2 => 0x0f3800 | opcode,
          _ => 0x0f3a00 | opcode,
        };
  return _X64Instruction(
    offset: start,
    end: at,
    opcode: encodedOpcode,
    modRm: modRm,
    immediateOffset: immediateOffset,
    immediateSize: immediateSize,
    rexW: rexW,
  );
}

(bool, int) _x64Operands(
  int map,
  int opcode,
  int operandSize, {
  required bool address32,
  required bool rexW,
  required int prefix,
}) {
  if (map == 2) return (true, 0);
  if (map == 3) return (true, 1);
  if (map == 1) {
    if (opcode >= 0x80 && opcode <= 0x8f) return (false, 4);
    if (opcode >= 0xc8 && opcode <= 0xcf) return (false, 0);
    if (const {
      0x05,
      0x06,
      0x07,
      0x08,
      0x09,
      0x0b,
      0x0e,
      0x30,
      0x31,
      0x32,
      0x33,
      0x34,
      0x35,
      0x37,
      0x77,
      0xa0,
      0xa1,
      0xa2,
      0xa8,
      0xa9,
      0xaa,
    }.contains(opcode)) {
      return (false, 0);
    }
    if (const {
      0x04,
      0x0a,
      0x0c,
      0x24,
      0x25,
      0x26,
      0x27,
      0x36,
      0x39,
      0x3b,
      0x3c,
      0x3d,
      0x3e,
      0x3f,
      0x7a,
      0x7b,
    }.contains(opcode)) {
      throw FormatException('Unsupported x64 opcode 0F ${_hex(opcode)}');
    }
    if (opcode == 0x78 && (prefix == 0x66 || prefix == 0xf2)) {
      return (true, 2);
    }
    return (
      true,
      const {
            0x0f,
            0x70,
            0x71,
            0x72,
            0x73,
            0xa4,
            0xac,
            0xba,
            0xc2,
            0xc4,
            0xc5,
            0xc6,
          }.contains(opcode)
          ? 1
          : 0,
    );
  }
  if (map != 0) throw FormatException('Unsupported x64 opcode map $map');
  if (opcode < 0x40) {
    return switch (opcode & 7) {
      <= 3 => (true, 0),
      4 => (false, 1),
      5 => (false, operandSize),
      _ => throw FormatException('Unsupported x64 opcode ${_hex(opcode)}'),
    };
  }
  if (opcode >= 0x50 && opcode <= 0x5f) return (false, 0);
  if (opcode >= 0x70 && opcode <= 0x7f) return (false, 1);
  if (opcode >= 0x84 && opcode <= 0x8f) return (true, 0);
  if (opcode >= 0x90 && opcode <= 0x9f && opcode != 0x9a) return (false, 0);
  if (opcode >= 0xa0 && opcode <= 0xa3) return (false, address32 ? 4 : 8);
  if (opcode >= 0xa4 && opcode <= 0xaf) {
    return (false, opcode == 0xa8 ? 1 : (opcode == 0xa9 ? operandSize : 0));
  }
  if (opcode >= 0xb0 && opcode <= 0xb7) return (false, 1);
  if (opcode >= 0xb8 && opcode <= 0xbf) {
    return (false, rexW ? 8 : operandSize);
  }
  if (opcode >= 0xd8 && opcode <= 0xdf) return (true, 0);
  if (opcode >= 0xe0 && opcode <= 0xe7) return (false, 1);
  if (opcode >= 0xec && opcode <= 0xef) return (false, 0);
  if (opcode >= 0xf8 && opcode <= 0xfd) return (false, 0);
  return switch (opcode) {
    0x63 ||
    0xd0 ||
    0xd1 ||
    0xd2 ||
    0xd3 ||
    0xf6 ||
    0xf7 ||
    0xfe ||
    0xff => (true, 0),
    0x69 || 0x81 || 0xc7 => (true, operandSize),
    0x6b || 0x80 || 0x83 || 0xc0 || 0xc1 || 0xc6 => (true, 1),
    0x68 => (false, operandSize),
    0x6a || 0xcd || 0xeb => (false, 1),
    0xc2 || 0xca => (false, 2),
    0xc8 => (false, 3),
    0xe8 || 0xe9 => (false, 4),
    0x6c ||
    0x6d ||
    0x6e ||
    0x6f ||
    0xc3 ||
    0xc9 ||
    0xcb ||
    0xcc ||
    0xcf ||
    0xd7 ||
    0xf1 ||
    0xf4 ||
    0xf5 => (false, 0),
    _ => throw FormatException('Unsupported x64 opcode ${_hex(opcode)}'),
  };
}
