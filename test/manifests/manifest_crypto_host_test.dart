import 'dart:convert';

import 'package:fl_steam_lua/features/manifests/manifest_crypto_host.dart';
import 'package:flutter_test/flutter_test.dart';

List<int> hex(String value) => [
  for (var i = 0; i < value.length; i += 2)
    int.parse(value.substring(i, i + 2), radix: 16),
];

void main() {
  const host = ManifestCryptoHost();

  test(
    'randomHex uses requested byte count and rejects invalid bounds',
    () async {
      for (final count in [1, 32, 64]) {
        final value = await host.invoke('randomHex', count) as String;
        expect(value, matches(RegExp('^[0-9a-f]{${count * 2}}\$')));
      }
      for (final count in [null, '32', 0, -1, 65, 1.5]) {
        await expectLater(
          host.invoke('randomHex', count),
          throwsFormatException,
        );
      }
    },
  );

  test('SHA-256 matches abc vector for all three input encodings', () async {
    for (final input in [
      {'data': 'abc', 'encoding': 'utf8'},
      {'data': '616263', 'encoding': 'hex'},
      {'data': 'YWJj', 'encoding': 'base64'},
    ]) {
      expect(
        await host.invoke('sha256', input),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
    }
  });

  test('HMAC-SHA256 matches RFC 4231 test case 1', () async {
    expect(
      await host.invoke('hmacSha256', {
        'keyHex': List.filled(20, '0b').join(),
        'data': 'Hi There',
        'encoding': 'utf8',
      }),
      'b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7',
    );
  });

  const aesIv = '101112131415161718191a1b1c1d1e1f';
  String aesKey(int length) => List.generate(
    length,
    (index) => index.toRadixString(16).padLeft(2, '0'),
  ).join();

  test(
    'AES-CBC decrypts independent PKCS7 vectors and empty plaintext',
    () async {
      for (final (length, ciphertext, emptyCiphertext) in [
        (16, 'SXiKpzg4Jg7xHVWEjDcx2w==', 'CpQLtUFu8EXxw5RYxlPqWg=='),
        (24, 'Lf0ywNzXo4JBacsKbnt9sA==', 'AGC//kaDS7jaXPmmH/Igrg=='),
        (32, '74zqUgNoVCmBw3ht5NjYUw==', 'Wm4EVwj7cZbwLlU9AsOmkg=='),
      ]) {
        final argument = {'keyHex': aesKey(length), 'ivHex': aesIv};
        expect(
          await host.invoke('decryptAesCbc', {
            ...argument,
            'dataBase64': ciphertext,
          }),
          base64.encode(utf8.encode('SAI decoder')),
        );
        expect(
          await host.invoke('decryptAesCbc', {
            ...argument,
            'dataBase64': emptyCiphertext,
          }),
          '',
        );
      }
    },
  );

  test('AES-CBC rejects damaged padding without echoing ciphertext', () async {
    const ciphertext = 'SXiKpzg4Jg7xHVWEjDcx2w==';
    await expectLater(
      host.invoke('decryptAesCbc', {
        'keyHex': aesKey(16),
        'ivHex': '101112131415161718191a1b1c1d1e1e',
        'dataBase64': ciphertext,
      }),
      throwsA(
        isA<StateError>().having(
          (error) => error.toString(),
          'redacted error',
          isNot(contains(ciphertext)),
        ),
      ),
    );
  });

  // Independent Node/OpenSSL vectors with synthetic keys and authenticated data.
  const gcmNonce = '101112131415161718191a1b';
  Map<String, String> gcmArguments(String ciphertext, {int keyLength = 32}) => {
    'keyHex': aesKey(keyLength),
    'nonceHex': gcmNonce,
    'dataBase64': ciphertext,
    'aadBase64': base64.encode(utf8.encode('fixture-aad')),
  };

  test('AES-GCM decrypts independent vectors and empty plaintext', () async {
    for (final (length, ciphertext, emptyCiphertext) in [
      (
        16,
        'o0ttyn0m1c9WmA7YgGSmeg75YMeUtsXmr0QlrCgGSA==',
        'M+FNOSWWYX6gapN7GVYvqA==',
      ),
      (
        24,
        'UTJJcHHhoNihw4yhF59k0985RgLIgSZjnPsQCf1sGg==',
        'DrewqlSxNPr025OWHnKK6A==',
      ),
      (
        32,
        'Gpv2czugWZOLMFswSDok2NbRBPm8tFqMa6j7RESbyQ==',
        'nGUAjLkY76OP4OvP37CEuw==',
      ),
    ]) {
      expect(
        await host.invoke(
          'decryptAesGcm',
          gcmArguments(ciphertext, keyLength: length),
        ),
        base64.encode(utf8.encode('generic AES-GCM')),
      );
      expect(
        await host.invoke(
          'decryptAesGcm',
          gcmArguments(emptyCiphertext, keyLength: length),
        ),
        '',
      );
    }
  });

  test('AES-GCM rejects changed ciphertext, tag, nonce and AAD', () async {
    const ciphertext = 'Gpv2czugWZOLMFswSDok2NbRBPm8tFqMa6j7RESbyQ==';
    final bytes = base64.decode(ciphertext);
    final cases = [
      for (final position in [0, bytes.length - 1])
        gcmArguments(base64.encode([...bytes]..[position] ^= 1)),
      {...gcmArguments(ciphertext), 'nonceHex': '101112131415161718191a1c'},
      {
        ...gcmArguments(ciphertext),
        'aadBase64': base64.encode([1, 2, 3]),
      },
    ];
    for (final argument in cases) {
      await expectLater(
        host.invoke('decryptAesGcm', argument),
        throwsStateError,
      );
    }
  });

  // RFC 8032 section 7.1, Ed25519 test 1 (empty message).
  const publicKey =
      'd75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a';
  const signatureHex =
      'e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e06522490155'
      '5fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b';

  test(
    'Ed25519 accepts RFC 8032 signature and rejects changed message',
    () async {
      final argument = {
        'publicKeyHex': publicKey,
        'message': '',
        'signatureBase64': base64.encode(hex(signatureHex)),
      };
      expect(await host.invoke('verifyEd25519', argument), isTrue);
      expect(
        await host.invoke('verifyEd25519', {...argument, 'message': 'changed'}),
        isFalse,
      );
      final changedSignature = hex(signatureHex)..[0] ^= 1;
      expect(
        await host.invoke('verifyEd25519', {
          ...argument,
          'signatureBase64': base64.encode(changedSignature),
        }),
        isFalse,
      );
    },
  );

  // RFC 8439 section 2.8.2, AEAD_CHACHA20_POLY1305.
  const key =
      '808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9f';
  const nonce = '070000004041424344454647';
  const aad = '50515253c0c1c2c3c4c5c6c7';
  const plain =
      "Ladies and Gentlemen of the class of '99: If I could offer you only one "
      'tip for the future, sunscreen would be it.';
  const cipherAndTag =
      'd31a8d34648e60db7b86afbc53ef7ec2a4aded51296e08fea9e2b5a736ee62d6'
      '3dbea45e8ca9671282fafb69da92728b1a71de0a9e060b2905d6a5b67ecd3b36'
      '92ddbd7f2d778b8c9803aee328091b58fab324e4fad675945585808b4831d7bc'
      '3ff4def08e4b7a9de576d26586cec64b61161ae10b594f09e26a7e902ecbd0600691';

  Map<String, String> aeadArguments(String dataBase64) => {
    'keyHex': key,
    'nonceHex': nonce,
    'dataBase64': dataBase64,
    'aadBase64': base64.encode(hex(aad)),
  };

  test('ChaCha20-Poly1305 encrypts the RFC 8439 vector', () async {
    expect(
      await host.invoke(
        'encryptChaCha20Poly1305',
        aeadArguments(base64.encode(utf8.encode(plain))),
      ),
      base64.encode(hex(cipherAndTag)),
    );
  });

  test('ChaCha20-Poly1305 decrypts the independent RFC vector', () async {
    expect(
      await host.invoke(
        'decryptChaCha20Poly1305',
        aeadArguments(base64.encode(hex(cipherAndTag))),
      ),
      base64.encode(utf8.encode(plain)),
    );
  });

  test('ChaCha20-Poly1305 rejects changed ciphertext, tag and AAD', () async {
    final bytes = hex(cipherAndTag);
    for (final position in [0, bytes.length - 1]) {
      final changed = [...bytes]..[position] ^= 1;
      await expectLater(
        host.invoke(
          'decryptChaCha20Poly1305',
          aeadArguments(base64.encode(changed)),
        ),
        throwsStateError,
      );
    }
    await expectLater(
      host.invoke('decryptChaCha20Poly1305', {
        ...aeadArguments(base64.encode(bytes)),
        'aadBase64': base64.encode([1, 2, 3]),
      }),
      throwsStateError,
    );
  });

  test('malformed JS arguments fail without echoing input values', () async {
    const secret = 'private-input-not-to-be-logged';
    final cases = <(String, Object?)>[
      ('sha256', null),
      ('sha256', {'data': secret, 'encoding': 'unsupported'}),
      ('sha256', {'data': secret, 'encoding': 'hex'}),
      ('sha256', {'data': '0', 'encoding': 'hex'}),
      ('sha256', {'data': 'a\n', 'encoding': 'hex'}),
      ('sha256', {'data': '$secret!', 'encoding': 'base64'}),
      ('sha256', {'data': 'YQ%3D%3D', 'encoding': 'base64'}),
      ('sha256', {'data': 1, 'encoding': 'utf8'}),
      (
        'verifyEd25519',
        {'publicKeyHex': '00', 'message': secret, 'signatureBase64': ''},
      ),
      (
        'verifyEd25519',
        {'publicKeyHex': publicKey, 'message': secret, 'signatureBase64': ''},
      ),
      ('encryptChaCha20Poly1305', {...aeadArguments(''), 'keyHex': '00'}),
      ('encryptChaCha20Poly1305', {...aeadArguments(''), 'nonceHex': '00'}),
      ('decryptChaCha20Poly1305', aeadArguments(base64.encode([1]))),
      ('decryptAesGcm', {...gcmArguments(''), 'keyHex': '00'}),
      ('decryptAesGcm', {...gcmArguments(''), 'nonceHex': '00'}),
      ('decryptAesGcm', gcmArguments(base64.encode([1]))),
      ('decryptAesCbc', {'keyHex': '00', 'ivHex': aesIv, 'dataBase64': ''}),
      (
        'decryptAesCbc',
        {'keyHex': aesKey(16), 'ivHex': '00', 'dataBase64': ''},
      ),
      (
        'decryptAesCbc',
        {'keyHex': aesKey(16), 'ivHex': aesIv, 'dataBase64': ''},
      ),
      (
        'decryptAesCbc',
        {
          'keyHex': aesKey(16),
          'ivHex': aesIv,
          'dataBase64': base64.encode([1]),
        },
      ),
      ('unsupported-operation', <String, Object?>{}),
    ];
    for (final (operation, argument) in cases) {
      await expectLater(
        host.invoke(operation, argument),
        throwsA(
          isA<FormatException>().having(
            (error) => error.toString(),
            'redacted error',
            isNot(contains(secret)),
          ),
        ),
      );
    }
  });
}
