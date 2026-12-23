import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:pointycastle/export.dart';

import 'ticket_authorization.dart';

const authorizationTicketExtensions = ['txt', 'cw'];

bool isAuthorizationTicketFile(String path) => authorizationTicketExtensions
    .contains(p.extension(path).replaceFirst('.', '').toLowerCase());

Future<AuthorizationTicket> readAuthorizationTicketFile(String path) async {
  final file = File(path);
  if (await file.length() > 2 * 1024 * 1024) {
    throw const FormatException('Ticket file exceeds 2 MiB');
  }
  return parseAuthorizationTicketFile(path, await file.readAsBytes());
}

AuthorizationTicket parseAuthorizationTicketFile(String path, List<int> bytes) {
  if (bytes.length > 2 * 1024 * 1024) {
    throw const FormatException('Ticket file exceeds 2 MiB');
  }
  return switch (p.extension(path).toLowerCase()) {
    '.txt' => AuthorizationTicket.parse(utf8.decode(bytes)),
    '.cw' => CwAuthorizationFile.parse(Uint8List.fromList(bytes)),
    _ => throw const FormatException('Unsupported ticket file type'),
  };
}

class CwAuthorizationFile {
  static const magic = 'CWSQ';
  static const formatVersion = '3.0';
  static const _keySeed =
      'af0a3329787c9e6a6f3a1b69f841fd09a67cdfcade8b182d67a4442357815f60';

  static AuthorizationTicket parse(Uint8List bytes) {
    if (bytes.length < 48 || (bytes.length - 16) % 16 != 0) {
      throw const CwAuthorizationException(CwAuthorizationFailure.invalidFile);
    }

    late final Uint8List clear;
    try {
      final cipher =
          PaddedBlockCipherImpl(PKCS7Padding(), CBCBlockCipher(AESEngine()))
            ..init(
              false,
              PaddedBlockCipherParameters<ParametersWithIV<KeyParameter>, Null>(
                ParametersWithIV(
                  KeyParameter(_key),
                  Uint8List.sublistView(bytes, 0, 16),
                ),
                null,
              ),
            );
      clear = cipher.process(Uint8List.sublistView(bytes, 16));
    } catch (_) {
      throw const CwAuthorizationException(CwAuthorizationFailure.decrypt);
    }

    if (clear.length < 16 ||
        ascii.decode(clear.sublist(0, 4), allowInvalid: true) != magic) {
      throw const CwAuthorizationException(CwAuthorizationFailure.decrypt);
    }
    final header = ByteData.sublistView(clear);
    final headerCreatedAt = _dateTime(header.getUint64(4, Endian.little));
    final jsonLength = header.getUint32(12, Endian.little);
    if (jsonLength != clear.length - 16) {
      throw const CwAuthorizationException(CwAuthorizationFailure.invalidFile);
    }

    final Map<String, dynamic> json;
    try {
      final decoded = jsonDecode(utf8.decode(clear.sublist(16)));
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('CW JSON root must be an object');
      }
      json = decoded;
    } catch (_) {
      throw const CwAuthorizationException(CwAuthorizationFailure.invalidFile);
    }
    if (json['format_version'] != formatVersion) {
      throw const CwAuthorizationException(
        CwAuthorizationFailure.unsupportedVersion,
      );
    }

    final metadata = _map(json['metadata']);
    final authData = _map(json['auth_data']);
    final appId = _integer(metadata['appid']);
    final accountId = _bigInteger(metadata['steam_id']);
    final createdAt = _dateTime(_integer(metadata['created_timestamp']));
    final expiresAt = _dateTime(_integer(metadata['expires_timestamp']));
    if (appId > 0xffffffff ||
        createdAt != headerCreatedAt ||
        expiresAt.isBefore(createdAt)) {
      throw const CwAuthorizationException(CwAuthorizationFailure.invalidFile);
    }

    final appTicket = _hexBytes(authData['app_ticket']);
    final eTicket = _hexBytes(authData['encrypted_ticket']);
    final sizes = _map(authData['ticket_sizes']);
    if (_integer(sizes['app_ticket']) != appTicket.length ||
        _integer(sizes['encrypted_ticket']) != eTicket.length) {
      throw const CwAuthorizationException(CwAuthorizationFailure.invalidFile);
    }

    late final AuthorizationTicket ticket;
    try {
      ticket = AuthorizationTicket.fromCw(
        appId: appId,
        appTicket: appTicket,
        eTicket: eTicket,
        formatVersion: formatVersion,
        createdAt: createdAt,
        expiresAt: expiresAt,
      );
    } on FormatException {
      throw const CwAuthorizationException(CwAuthorizationFailure.invalidFile);
    }
    if (ticket.steamId != accountId) {
      throw const CwAuthorizationException(CwAuthorizationFailure.invalidFile);
    }
    return ticket;
  }

  static Uint8List encode(
    AuthorizationTicket ticket, {
    DateTime? createdAt,
    Uint8List? iv,
  }) {
    final created = _seconds((createdAt ?? DateTime.now()).toUtc());
    final expires = created.add(AuthorizationTicket.eticketValidity);
    final json = utf8.encode(
      jsonEncode({
        'format_version': formatVersion,
        'metadata': {
          'appid': ticket.appId,
          'steam_id': ticket.steamId.toInt(),
          'created_timestamp': created.millisecondsSinceEpoch ~/ 1000,
          'expires_timestamp': expires.millisecondsSinceEpoch ~/ 1000,
        },
        'auth_data': {
          'app_ticket': _hex(ticket.appTicket),
          'encrypted_ticket': _hex(ticket.eTicket),
          'ticket_sizes': {
            'app_ticket': ticket.appTicket.length,
            'encrypted_ticket': ticket.eTicket.length,
          },
        },
        'lua_script': {'enabled': false, 'content': ''},
        'extensions': <String, Object?>{},
      }),
    );
    final header = ByteData(16)
      ..buffer.asUint8List().setAll(0, ascii.encode(magic))
      ..setUint64(4, created.millisecondsSinceEpoch ~/ 1000, Endian.little)
      ..setUint32(12, json.length, Endian.little);
    final clear = Uint8List.fromList([...header.buffer.asUint8List(), ...json]);
    final fileIv = iv ?? _randomIv();
    final cipher =
        PaddedBlockCipherImpl(PKCS7Padding(), CBCBlockCipher(AESEngine()))
          ..init(
            true,
            PaddedBlockCipherParameters<ParametersWithIV<KeyParameter>, Null>(
              ParametersWithIV(KeyParameter(_key), fileIv),
              null,
            ),
          );
    final encrypted = cipher.process(clear);
    return Uint8List.fromList([...fileIv, ...encrypted]);
  }

  static Uint8List get _key =>
      Uint8List.fromList(sha256.convert(ascii.encode(_keySeed)).bytes);

  static DateTime _seconds(DateTime value) =>
      DateTime.fromMillisecondsSinceEpoch(
        (value.millisecondsSinceEpoch ~/ 1000) * 1000,
        isUtc: true,
      );

  static Uint8List _randomIv() {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(16, (_) => random.nextInt(256)),
    );
  }

  static Map<String, dynamic> _map(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const CwAuthorizationException(CwAuthorizationFailure.invalidFile);
    }
    return value;
  }

  static int _integer(Object? value) {
    if (value is! int) {
      throw const CwAuthorizationException(CwAuthorizationFailure.invalidFile);
    }
    return value;
  }

  static BigInt _bigInteger(Object? value) {
    final parsed = switch (value) {
      int number => BigInt.from(number),
      String text => BigInt.tryParse(text),
      _ => null,
    };
    if (parsed == null || parsed <= BigInt.zero) {
      throw const CwAuthorizationException(CwAuthorizationFailure.invalidFile);
    }
    return parsed;
  }

  static DateTime _dateTime(int seconds) {
    if (seconds <= 0 || seconds > 253402300799) {
      throw const CwAuthorizationException(CwAuthorizationFailure.invalidFile);
    }
    return DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
  }

  static Uint8List _hexBytes(Object? value) {
    if (value is! String ||
        value.isEmpty ||
        value.length.isOdd ||
        !RegExp(r'^[0-9a-f]+$', caseSensitive: false).hasMatch(value)) {
      throw const CwAuthorizationException(CwAuthorizationFailure.invalidFile);
    }
    return Uint8List.fromList([
      for (var offset = 0; offset < value.length; offset += 2)
        int.parse(value.substring(offset, offset + 2), radix: 16),
    ]);
  }

  static String _hex(Uint8List bytes) =>
      bytes.map((value) => value.toRadixString(16).padLeft(2, '0')).join();
}

enum CwAuthorizationFailure { invalidFile, decrypt, unsupportedVersion }

class CwAuthorizationException extends FormatException {
  const CwAuthorizationException(this.failure) : super('Invalid CW file');

  final CwAuthorizationFailure failure;
}
