import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';

class ManifestCryptoHost {
  const ManifestCryptoHost();

  Future<Object?> invoke(String operation, Object? argument) async {
    if (operation == 'randomHex') {
      if (argument is! int || argument < 1 || argument > 64) {
        throw const FormatException(
          'Random byte count must be between 1 and 64',
        );
      }
      final random = Random.secure();
      return _hex(List.generate(argument, (_) => random.nextInt(256)));
    }
    if (argument is! Map) {
      throw const FormatException('Cryptographic arguments must be an object');
    }
    switch (operation) {
      case 'sha256':
        return crypto.sha256.convert(_data(argument)).toString();
      case 'hmacSha256':
        final key = _hexBytes(_string(argument, 'keyHex'));
        return crypto.Hmac(
          crypto.sha256,
          key,
        ).convert(_data(argument)).toString();
      case 'decryptAesCbc':
        final key = _hexBytes(_string(argument, 'keyHex'));
        if (key.length != 16 && key.length != 24 && key.length != 32) {
          throw const FormatException(
            'AES key must contain 16, 24 or 32 bytes',
          );
        }
        final iv = _hexBytes(_string(argument, 'ivHex'), length: 16);
        final data = _base64Bytes(_string(argument, 'dataBase64'));
        if (data.isEmpty || data.length % 16 != 0) {
          throw const FormatException(
            'AES ciphertext must contain complete 16-byte blocks',
          );
        }
        final algorithm = Cryptography.instance.aesCbc(
          macAlgorithm: MacAlgorithm.empty,
          paddingAlgorithm: PaddingAlgorithm.pkcs7,
          secretKeyLength: key.length,
        );
        try {
          final plain = await algorithm.decrypt(
            SecretBox(data, nonce: iv, mac: Mac.empty),
            secretKey: SecretKey(key),
          );
          return base64.encode(plain);
        } on SecretBoxPaddingError {
          throw StateError('AES ciphertext padding is invalid');
        }
      case 'verifyEd25519':
        final publicKey = _hexBytes(
          _string(argument, 'publicKeyHex'),
          length: 32,
        );
        final signature = _base64Bytes(_string(argument, 'signatureBase64'));
        if (signature.length != 64) {
          throw const FormatException(
            'Ed25519 signature must contain 64 bytes',
          );
        }
        return Ed25519().verify(
          utf8.encode(_string(argument, 'message')),
          signature: Signature(
            signature,
            publicKey: SimplePublicKey(publicKey, type: KeyPairType.ed25519),
          ),
        );
      case 'encryptChaCha20Poly1305':
      case 'decryptChaCha20Poly1305':
      case 'decryptAesGcm':
        final aes = operation == 'decryptAesGcm';
        final key = _hexBytes(
          _string(argument, 'keyHex'),
          length: aes ? null : 32,
        );
        if (aes && key.length != 16 && key.length != 24 && key.length != 32) {
          throw const FormatException(
            'AES key must contain 16, 24 or 32 bytes',
          );
        }
        final nonce = _hexBytes(_string(argument, 'nonceHex'), length: 12);
        final data = _base64Bytes(_string(argument, 'dataBase64'));
        final aad = _base64Bytes(_string(argument, 'aadBase64'));
        final Cipher algorithm = aes
            ? Cryptography.instance.aesGcm(secretKeyLength: key.length)
            : Chacha20.poly1305Aead();
        if (operation == 'encryptChaCha20Poly1305') {
          final box = await algorithm.encrypt(
            data,
            secretKey: SecretKey(key),
            nonce: nonce,
            aad: aad,
          );
          return base64.encode([...box.cipherText, ...box.mac.bytes]);
        }
        if (data.length < 16) {
          throw const FormatException('Ciphertext must include a 16-byte tag');
        }
        final box = SecretBox(
          data.sublist(0, data.length - 16),
          nonce: nonce,
          mac: Mac(data.sublist(data.length - 16)),
        );
        try {
          return base64.encode(
            await algorithm.decrypt(box, secretKey: SecretKey(key), aad: aad),
          );
        } on SecretBoxAuthenticationError {
          throw StateError('Ciphertext authentication failed');
        }
      default:
        throw const FormatException('Unsupported cryptographic operation');
    }
  }
}

String _string(Map<Object?, Object?> argument, String field) {
  final value = argument[field];
  if (value is! String) {
    throw FormatException('Cryptographic field $field must be a string');
  }
  return value;
}

List<int> _data(Map<Object?, Object?> argument) {
  final data = _string(argument, 'data');
  return switch (_string(argument, 'encoding')) {
    'utf8' => utf8.encode(data),
    'hex' => _hexBytes(data),
    'base64' => _base64Bytes(data),
    _ => throw const FormatException('Unsupported data encoding'),
  };
}

Uint8List _hexBytes(String value, {int? length}) {
  if (value.length.isOdd ||
      RegExp(r'[^0-9a-fA-F]').hasMatch(value) ||
      length != null && value.length != length * 2) {
    throw const FormatException('Invalid hexadecimal data or byte length');
  }
  return Uint8List.fromList([
    for (var i = 0; i < value.length; i += 2)
      int.parse(value.substring(i, i + 2), radix: 16),
  ]);
}

Uint8List _base64Bytes(String value) {
  try {
    final bytes = base64.decode(value);
    if (base64.encode(bytes) != value) {
      throw const FormatException('Invalid base64 data');
    }
    return bytes;
  } on FormatException {
    throw const FormatException('Invalid base64 data');
  }
}

String _hex(List<int> bytes) =>
    bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
