import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../core/app_paths.dart';
import '../../core/resource_coordinator.dart';
import '../../core/settings_store.dart';
import '../../core/task_center.dart';
import '../../l10n/localization.dart';
import '../../platform/windows/dpapi.dart';
import '../library/kv1.dart';
import 'app_info.dart';
import 'auth/steam_auth_client.dart';
import 'cm_client.dart';
import 'manifest/depot_manifest.dart';
import 'steam_extraction_progress.dart';
import 'wire/protobuf.dart';

export 'app_info.dart';
export 'steam_extraction_progress.dart';
export 'auth/steam_auth_client.dart' show SteamAuthException;
export 'cm_client.dart' show SteamProtocolException;

class SteamGuardPrompt {
  const SteamGuardPrompt(this.type, this.message);
  final int type;
  final String message;
  bool get needsCode => type == 2 || type == 3;
}

class SteamExtractionResult {
  const SteamExtractionResult({
    required this.appName,
    required this.luaFile,
    required this.keyCount,
    required this.manifests,
    required this.warnings,
  });
  final String appName;
  final String luaFile;
  final int keyCount;
  final List<String> manifests;
  final List<String> warnings;
}

class SteamPublishedFile {
  const SteamPublishedFile({
    required this.fileId,
    required this.url,
    required this.filename,
    required this.size,
  });

  final BigInt fileId;
  final String url;
  final String filename;
  final int size;
}

class SteamCustomStatus {
  const SteamCustomStatus({required this.appId, required this.text});
  final int appId;
  final String text;
}

class SteamCustomStatusException implements Exception {
  const SteamCustomStatusException(this.code);
  final String code;
  @override
  String toString() => 'SteamCustomStatusException($code)';
}

class SteamProtocolService extends ChangeNotifier {
  SteamProtocolService({
    required this.paths,
    required this.settings,
    http.Client? httpClient,
    SteamCmClient? accountClient,
    SteamCmClient? anonymousClient,
    String Function(String)? protect,
    String Function(String)? unprotect,
    this.localSessionFile,
    this.saveAsDefault = true,
    List<int> Function(Uint8List, Uint8List)? decryptLocalToken,
  }) : _http = httpClient ?? http.Client(),
       _ownsHttp = httpClient == null,
       _decryptLocalToken =
           decryptLocalToken ??
           ((bytes, entropy) =>
               WindowsDpapi.unprotectBytes(bytes, entropy: entropy)),
       _protect =
           protect ??
           ((value) => WindowsDpapi.protectString(
             value,
             entropy: 'FlSteamLua:steam-session',
           )),
       _unprotect =
           unprotect ??
           ((value) => WindowsDpapi.unprotectString(
             value,
             entropy: 'FlSteamLua:steam-session',
           )) {
    _account = accountClient ?? SteamCmClient(_http);
    _account.onStateChanged = _changed;
    _anonymous = anonymousClient ?? SteamCmClient(_http);
    _auth = SteamAuthClient(
      _http,
      transport: (method, payload) async {
        final packet = await _account.unified(
          'Authentication.$method#1',
          ProtoWriter.fromBytes(payload),
          authenticated: _account.isLoggedOn,
        );
        return SteamAuthResponse(
          packet.body,
          result: packet.header.intValue(13, defaultValue: 1),
          message: packet.header.stringValue(14),
        );
      },
    );
  }

  final AppPaths paths;
  final SettingsStore settings;
  final http.Client _http;
  final bool _ownsHttp;
  final File? localSessionFile;
  final bool saveAsDefault;
  final List<int> Function(Uint8List, Uint8List) _decryptLocalToken;
  final String Function(String) _protect;
  final String Function(String) _unprotect;
  late final SteamCmClient _account;
  late final SteamCmClient _anonymous;
  late final SteamAuthClient _auth;
  String? _accountName;
  bool _authenticating = false;
  bool _disposed = false;
  Future<void>? _closing;
  final _accountOperations = <Future<void>>{};
  SteamCustomStatus? _customStatus;

  bool get isLoggedOn => _account.isLoggedOn;
  bool get isAuthenticating => _authenticating;
  SteamCustomStatus? get customStatus => _customStatus;
  bool get isPlayingBlocked => _account.isPlayingBlocked;
  int get playingAppId => _account.playingAppId;
  String? get currentAccountName => isLoggedOn ? _accountName : null;
  String? get savedAccountName {
    final name = settings.get<String>('steamAccountName', '');
    return name.isEmpty ? null : name;
  }

  bool get hasSavedSession =>
      settings.get<String>('steamSession', '').isNotEmpty;

  List<String> get savedAccountNames => {
    ?savedAccountName,
    ...settings.get<Map<String, dynamic>>('steamAccountSessions', {}).keys,
  }.toList();

  bool hasSessionFor(String accountName) =>
      _savedSession(accountName).isNotEmpty;

  String _savedSession(String? accountName) {
    if (accountName == null ||
        savedAccountName?.toLowerCase() == accountName.toLowerCase()) {
      return settings.get<String>('steamSession', '');
    }
    final sessions = settings.get<Map<String, dynamic>>(
      'steamAccountSessions',
      {},
    );
    final entry = sessions.entries
        .where((entry) => entry.key.toLowerCase() == accountName.toLowerCase())
        .firstOrNull;
    if (entry == null) return '';
    if (entry.value is! String) {
      throw const FormatException('Invalid saved Steam session');
    }
    return entry.value as String;
  }

  void _checkOpen() {
    if (_disposed || _closing != null) throw const TaskCancelled();
  }

  Future<T> _accountOperation<T>(Future<T> Function() action) {
    _checkOpen();
    final done = Completer<void>();
    _accountOperations.add(done.future);
    return Future<T>.sync(action).whenComplete(() {
      _accountOperations.remove(done.future);
      done.complete();
    });
  }

  void _changed() {
    if (!_account.isLoggedOn || _account.isPlayingBlocked) {
      if (_customStatus != null &&
          _account.isLoggedOn &&
          _account.isPlayingBlocked &&
          _account.isConnected) {
        _withdrawCustomStatus();
      }
      _customStatus = null;
    }
    if (!_disposed && _closing == null) notifyListeners();
  }

  /// Connects only when explicitly requested by the user. The returned account
  /// must be shown before [setCustomStatus] broadcasts anything.
  Future<bool> prepareCustomStatus() async {
    if (isLoggedOn) return true;
    if (await restoreLocalSession()) return true;
    if (!hasSavedSession) return false;
    await restoreSession();
    return isLoggedOn;
  }

  /// Goes online for the broadcast in this session and publishes its games list.
  Future<void> setCustomStatus({
    required int appId,
    required String text,
  }) async {
    if (!isLoggedOn) {
      throw const SteamCustomStatusException('notConnected');
    }
    if (isPlayingBlocked) {
      throw const SteamCustomStatusException('playingElsewhere');
    }
    if (appId < 0 || appId > 0xffffff) {
      throw const SteamCustomStatusException('invalidAppId');
    }
    final display = text.trim();
    if (display.isEmpty) {
      throw const SteamCustomStatusException('emptyText');
    }
    // node-steam-user's custom-name GamesPlayed representation. The shortcut
    // game ID is uint64 and must not pass through a signed Dart int.
    final gameId = appId == 0
        ? BigInt.parse('15190414816125648896')
        : BigInt.from(appId);
    final game = ProtoWriter()
      ..fixed64(2, gameId)
      ..string(7, display);
    if (_customStatus == null) {
      _account.send(716, ProtoWriter()..varint(1, 1)); // Online
    }
    _account.send(5410, ProtoWriter()..message(1, game));
    _customStatus = SteamCustomStatus(appId: appId, text: display);
    _changed();
  }

  void _withdrawCustomStatus() {
    _account.send(5410, ProtoWriter());
    _account.send(716, ProtoWriter()..varint(1, 0)); // Offline
  }

  Future<void> stopCustomStatus() async {
    if (_customStatus == null) return;
    if (_account.isLoggedOn && _account.isConnected) {
      _withdrawCustomStatus();
    }
    _customStatus = null;
    _changed();
  }

  Future<void> loginWithCredentials(
    String username,
    String password, {
    required Future<String?> Function(SteamGuardPrompt) onGuard,
    TaskContext? task,
  }) => _accountOperation(
    () =>
        _loginWithCredentials(username, password, onGuard: onGuard, task: task),
  );

  Future<void> _loginWithCredentials(
    String username,
    String password, {
    required Future<String?> Function(SteamGuardPrompt) onGuard,
    TaskContext? task,
  }) async {
    if (_authenticating) {
      throw StateError('Steam authentication is already running');
    }
    _authenticating = true;
    _changed();
    try {
      if (_account.isLoggedOn) {
        await stopCustomStatus();
        await _account.close();
      }
      task?.report('Connecting to Steam');
      final challenge = await _auth.beginCredentials(
        username,
        password,
        guardData: _savedGuardData(username),
      );
      _checkOpen();
      task?.checkCancelled();
      final codeConfirmations = challenge.allowedConfirmations
          .where((c) => c.needsCode)
          .toList();
      final approval = challenge.allowedConfirmations
          .where((c) => c.needsApproval)
          .toList();
      if (approval.isNotEmpty) {
        final type = approval.first;
        final accepted = await onGuard(
          SteamGuardPrompt(type.type, type.message),
        );
        if (accepted == null) throw const TaskCancelled();
      } else if (codeConfirmations.isNotEmpty) {
        final type = codeConfirmations.first;
        final code = await onGuard(SteamGuardPrompt(type.type, type.message));
        if (code == null) throw const TaskCancelled();
        _checkOpen();
        await _auth.submitGuard(challenge, code, type.type);
      } else if (!challenge.allowedConfirmations.any((c) => c.type == 1)) {
        throw const SteamProtocolException(
          'Steam requires an unsupported authentication confirmation',
        );
      }
      task?.report('Waiting for Steam authentication');
      final tokens = await _auth.waitForTokens(
        challenge,
        isCancelled: () =>
            _disposed || _closing != null || (task?.isCancelled ?? false),
      );
      _checkOpen();
      task?.checkCancelled();
      await _account.logOn(
        accountName: tokens.accountName,
        refreshToken: tokens.refreshToken,
        userSteamId: tokens.steamId,
      );
      if (_disposed || _closing != null) {
        await _account.close();
        throw const TaskCancelled();
      }
      _accountName = tokens.accountName;
      await _saveTokens(tokens);
    } on SteamAuthException catch (error) {
      if (error.result == 52 && (task?.isCancelled ?? false)) {
        throw const TaskCancelled();
      }
      rethrow;
    } finally {
      _authenticating = false;
      _changed();
    }
  }

  String? _savedGuardData(String username) {
    final encrypted = _savedSession(username);
    if (encrypted.isEmpty) return null;
    final session = jsonDecode(_unprotect(encrypted)) as Map<String, dynamic>;
    return session['guardData'] as String?;
  }

  Future<void> restoreSession({String? accountName}) =>
      _accountOperation(() => _restoreSession(accountName));

  Future<void> _restoreSession(String? accountName) async {
    if (isLoggedOn &&
        (accountName == null ||
            currentAccountName?.toLowerCase() == accountName.toLowerCase())) {
      return;
    }
    if (isLoggedOn) await logOff(forget: false);
    final encrypted = _savedSession(accountName);
    if (encrypted.isEmpty) {
      throw const SteamProtocolException(
        'No saved Steam session; sign in first',
      );
    }
    final session = jsonDecode(_unprotect(encrypted));
    if (session is! Map ||
        session['accountName'] is! String ||
        session['refreshToken'] is! String) {
      throw const FormatException('Invalid saved Steam session');
    }
    final username = session['accountName'] as String;
    if (accountName != null &&
        username.toLowerCase() != accountName.toLowerCase()) {
      throw const FormatException(
        'Saved Steam session belongs to another account',
      );
    }
    var token = session['refreshToken'] as String;
    await _account.logOn(
      accountName: username,
      refreshToken: token,
      userSteamId: jwtSteamId(token),
    );
    _checkOpen();
    _accountName = username;
    final expiry = _jwtExpiry(token);
    if (expiry != null &&
        expiry.isBefore(DateTime.now().toUtc().add(const Duration(days: 30)))) {
      final renewed = await _auth.renew(_account.steamId, token);
      _checkOpen();
      token = renewed.refreshToken;
      await _saveTokens(
        SteamAuthTokens(
          accountName: username,
          accessToken: renewed.accessToken,
          refreshToken: token,
          guardData: session['guardData'] as String?,
        ),
      );
    }
    _changed();
  }

  /// Restores the selected Steam account from local.vdf independently of the client.
  ///
  /// Steam stores refresh-token blobs protected with DPAPI and the account
  /// name as entropy. This never prompts for a password and does not bypass
  /// the account's own Steam login.
  Future<bool> restoreLocalSession({String? accountName, TaskContext? task}) =>
      _accountOperation(() => _restoreLocalSession(accountName, task));

  Future<bool> _restoreLocalSession(
    String? accountName,
    TaskContext? task,
  ) async {
    if (isLoggedOn &&
        (accountName == null ||
            currentAccountName?.toLowerCase() == accountName.toLowerCase())) {
      return true;
    }
    if (isLoggedOn) await logOff(forget: false);
    if (localSessionFile == null && !Platform.isWindows) return false;
    final localAppData = Platform.environment['LOCALAPPDATA'];
    if (localSessionFile == null &&
        (localAppData == null || localAppData.isEmpty)) {
      return false;
    }
    final localFile =
        localSessionFile ?? File(p.join(localAppData!, 'Steam', 'local.vdf'));
    if (!await localFile.exists()) return false;

    final Map<String, dynamic> root;
    try {
      root = Kv1.parse(await localFile.readAsString());
    } catch (_) {
      return false;
    }
    final cache = _nestedMap(root, [
      'MachineUserConfigStore',
      'Software',
      'Valve',
      'Steam',
      'ConnectCache',
    ]);
    if (cache == null || cache.isEmpty) return false;

    final accounts = accountName == null
        ? await _localAccountNames()
        : [accountName];
    if (accounts.isEmpty) {
      if (savedAccountName case final name?) accounts.add(name);
    }
    for (final account in accounts.toSet()) {
      _checkOpen();
      task?.checkCancelled();
      final entropy = Uint8List.fromList(utf8.encode(account));
      for (final raw in cache.values) {
        if (raw is! String) continue;
        final encrypted = _decodeHex(raw);
        if (encrypted == null || encrypted.length < 64) continue;
        List<int> clear;
        try {
          clear = _decryptLocalToken(encrypted, entropy);
        } catch (_) {
          continue;
        }
        final token = utf8.decode(clear, allowMalformed: true).trim();
        if (!_looksLikeSteamToken(token)) continue;
        _checkOpen();
        try {
          await _account.logOn(
            accountName: account,
            refreshToken: token,
            userSteamId: jwtSteamId(token),
          );
          task?.checkCancelled();
          _checkOpen();
          _accountName = account;
          await _saveTokens(
            SteamAuthTokens(
              accountName: account,
              accessToken: token,
              refreshToken: token,
              guardData: null,
            ),
          );
          _changed();
          return true;
        } on TaskCancelled {
          rethrow;
        } catch (_) {
          continue;
        }
      }
    }
    return false;
  }

  DateTime? _jwtExpiry(String token) {
    final parts = token.split('.');
    if (parts.length != 3) return null;
    final value = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    final exp = value is Map ? value['exp'] : null;
    return exp is int
        ? DateTime.fromMillisecondsSinceEpoch(exp * 1000, isUtc: true)
        : null;
  }

  Future<List<String>> _localAccountNames() async {
    final steamPath = settings.steamPath;
    if (steamPath.isEmpty) return [];
    final file = File(p.join(steamPath, 'config', 'loginusers.vdf'));
    if (!await file.exists()) return [];
    try {
      final root = Kv1.parse(await file.readAsString());
      final users = _nestedMap(root, ['users']);
      if (users == null) return [];
      final accounts = [
        for (final value in users.values)
          if (value is Map && value['AccountName'] is String)
            (
              name: value['AccountName'] as String,
              current: value['MostRecent'] == '1',
            ),
      ]..sort((a, b) => (b.current ? 1 : 0).compareTo(a.current ? 1 : 0));
      return accounts
          .map((account) => account.name)
          .where((name) => name.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Map<String, dynamic>? _nestedMap(
    Map<String, dynamic> root,
    List<String> keys,
  ) {
    dynamic current = root;
    for (final key in keys) {
      if (current is! Map || !current.containsKey(key)) return null;
      current = current[key];
    }
    return current is Map ? Map<String, dynamic>.from(current) : null;
  }

  static Uint8List? _decodeHex(String value) {
    final text = value.trim();
    if (text.isEmpty || text.length.isOdd) return null;
    if (!RegExp(r'^[0-9a-fA-F]+$').hasMatch(text)) return null;
    return Uint8List.fromList([
      for (var index = 0; index < text.length; index += 2)
        int.parse(text.substring(index, index + 2), radix: 16),
    ]);
  }

  static bool _looksLikeSteamToken(String value) {
    final parts = value.split('.');
    return parts.length == 3 && parts.first.startsWith('ey');
  }

  Future<void> _saveTokens(SteamAuthTokens tokens) =>
      ResourceCoordinator.shared.run(
        [
          ResourceAccess.write(
            ResourceScope.file(p.join(paths.defaultRoot, 'settings.json')),
          ),
        ],
        () async {
          final encrypted = _protect(
            jsonEncode({
              'accountName': tokens.accountName,
              'refreshToken': tokens.refreshToken,
              'guardData': tokens.guardData,
            }),
          );
          final sessions = Map<String, dynamic>.from(
            settings.get<Map<String, dynamic>>('steamAccountSessions', {}),
          );
          sessions.removeWhere(
            (name, _) => name.toLowerCase() == tokens.accountName.toLowerCase(),
          );
          sessions[tokens.accountName] = encrypted;
          await settings.set('steamAccountSessions', sessions);
          if (saveAsDefault || savedAccountName == null) {
            await settings.set('steamSession', encrypted);
            await settings.set('steamAccountName', tokens.accountName);
          }
        },
      );

  Future<void> logOff({bool forget = true}) async {
    await stopCustomStatus();
    await _account.close();
    final accountName = _accountName ?? savedAccountName;
    _accountName = null;
    if (forget) {
      final sessions =
          Map<String, dynamic>.from(
            settings.get<Map<String, dynamic>>('steamAccountSessions', {}),
          )..removeWhere(
            (name, _) => name.toLowerCase() == accountName?.toLowerCase(),
          );
      await settings.set('steamAccountSessions', sessions);
      if (savedAccountName?.toLowerCase() == accountName?.toLowerCase()) {
        await settings.set('steamSession', '');
        await settings.set('steamAccountName', '');
      }
    }
    _changed();
  }

  Future<SteamCmClient> _appInfoClient() async {
    if (_account.isLoggedOn) return _account;
    await _anonymous.logOn();
    return _anonymous;
  }

  Future<SteamAppInfo> getAppInfo(int appId, {BigInt? accessToken}) async {
    if (appId <= 0) throw ArgumentError.value(appId, 'appId');
    final client = await _appInfoClient();
    var resolvedToken = accessToken ?? BigInt.zero;
    if (accessToken == null) {
      final tokens = await client.request(
        8905,
        ProtoWriter()..varint(2, appId),
        expectedType: 8906,
      );
      for (final token in ProtoReader(tokens.single.body).messages(3)) {
        if (token.intValue(1) == appId) resolvedToken = token.bigInt(2);
      }
    }
    final packets = await client.request(
      8903,
      ProtoWriter()
        ..message(
          2,
          ProtoWriter()
            ..varint(1, appId)
            ..varint(2, resolvedToken),
        )
        ..varint(7, 1),
      expectedType: 8904,
      done: (packet) => ProtoReader(packet.body).intValue(6) == 0,
    );
    for (final packet in packets) {
      final response = ProtoReader(packet.body);
      for (final app in response.messages(1)) {
        if (app.intValue(1) != appId) continue;
        var buffer = app.bytesValue(5);
        if (buffer == null || buffer.isEmpty) {
          final host = response.stringValue(8);
          final sha = app.bytesValue(4);
          if (host.isEmpty || sha == null) {
            throw const SteamProtocolException(
              'Steam returned app metadata without content',
            );
          }
          final shaText = sha
              .map((b) => b.toRadixString(16).padLeft(2, '0'))
              .join();
          final uri = Uri.https(host, '/appinfo/$appId/sha/$shaText.txt.gz');
          final data = await _http
              .get(uri)
              .timeout(const Duration(seconds: 30));
          if (data.statusCode != 200) {
            throw HttpException(
              'Steam appinfo HTTP ${data.statusCode}',
              uri: uri,
            );
          }
          buffer = Uint8List.fromList(gzip.decode(data.bodyBytes));
        }
        return SteamAppInfo.fromData(appId, decodeSteamKeyValues(buffer));
      }
    }
    throw SteamProtocolException(
      'Steam app $appId was not returned; it may require account access',
    );
  }

  /// Returns only the game's schema, excluding player statistics and unlocks.
  Future<Uint8List> getGameStatsSchema(int appId) async {
    _validateMetadataAppId(appId);
    final client = await _appInfoClient();
    final packets = await client.request(
      818,
      ProtoWriter()
        ..fixed64(1, BigInt.from(appId))
        ..varint(2, 0)
        ..varint(3, -1)
        ..fixed64(4, client.steamId),
      expectedType: 819,
    );
    final response = ProtoReader(packets.single.body);
    if (_metadataUnsigned(response, 1, 64, wireType: 1) != BigInt.from(appId)) {
      throw const FormatException(
        'Steam statistics schema does not match the requested app',
      );
    }
    final result = response.intValue(2, defaultValue: 2);
    if (response.field(2)?.wireType != 0 || result != 1) {
      throw SteamProtocolException(
        'Cannot access statistics schema for Steam app $appId',
        result: result,
      );
    }
    final schema = response.bytesValue(4);
    if (schema == null || schema.isEmpty) {
      throw const SteamProtocolException(
        'Steam returned a statistics schema without content',
      );
    }
    return schema;
  }

  /// Reads the public definition digest without requesting player inventory.
  Future<String?> getItemDefinitionDigest(int appId) async {
    _validateMetadataAppId(appId);
    final client = await _appInfoClient();
    final packet = await client.unified(
      'Inventory.GetItemDefMeta#1',
      ProtoWriter()..varint(1, appId),
      authenticated: identical(client, _account) && client.isLoggedOn,
    );
    final response = ProtoReader(packet.body);
    // CInventory_GetItemDefMeta_Response: modified=1, digest=2.
    final field = response.field(2);
    if (field == null) return null;
    if (field.wireType != 2) {
      throw const FormatException('Steam returned an invalid item digest');
    }
    final digest = response.stringValue(2);
    return digest.isEmpty ? null : digest;
  }

  /// Reads public file metadata; the downloader validates its URL and path.
  Future<SteamPublishedFile> getPublishedFileDetails(
    int appId,
    BigInt fileId,
  ) async {
    _validateMetadataAppId(appId);
    if (fileId <= BigInt.zero || fileId.bitLength > 64) {
      throw ArgumentError.value(fileId, 'fileId');
    }
    final client = await _appInfoClient();
    final packet = await client.unified(
      'PublishedFile.GetDetails#1',
      ProtoWriter()
        ..fixed64(1, fileId)
        ..varint(14, appId),
      authenticated: identical(client, _account) && client.isLoggedOn,
    );
    final matches = ProtoReader(packet.body)
        .messages(1)
        .where((details) => details.bigInt(2) == fileId)
        .toList();
    if (matches.length != 1) {
      throw SteamProtocolException(
        'Steam did not return unique details for published file $fileId',
      );
    }
    final details = matches.single;
    final returnedId = _metadataUnsigned(details, 2, 64);
    final result = details.intValue(1, defaultValue: 2);
    if (details.field(1)?.wireType != 0 || result != 1) {
      throw SteamProtocolException(
        'Cannot access Steam published file $fileId',
        result: result,
      );
    }
    _metadataUnsigned(details, 4, 32);
    final consumerAppId = _metadataUnsigned(details, 5, 32);
    if (consumerAppId != BigInt.from(appId)) {
      throw const FormatException(
        'Steam published file does not belong to the requested app',
      );
    }
    final filename = details.stringValue(7);
    final url = details.stringValue(10);
    // Dart file/download sizes use signed 64-bit integers.
    final size = _metadataUnsigned(details, 8, 63).toInt();
    if (filename.isEmpty || url.isEmpty) {
      throw const FormatException(
        'Steam returned published-file metadata without download details',
      );
    }
    return SteamPublishedFile(
      fileId: returnedId,
      url: url,
      filename: filename,
      size: size,
    );
  }

  static void _validateMetadataAppId(int appId) {
    if (appId <= 0 || appId > 0xffffffff) {
      throw ArgumentError.value(appId, 'appId');
    }
  }

  static BigInt _metadataUnsigned(
    ProtoReader message,
    int field,
    int bits, {
    int wireType = 0,
  }) {
    final value = message.field(field);
    final number = value?.value;
    if (value?.wireType != wireType ||
        number is! BigInt ||
        number.isNegative ||
        number.bitLength > bits) {
      throw FormatException('Steam returned an invalid metadata field $field');
    }
    return number;
  }

  Future<Uint8List> getDepotKey(int depotId, int appId) async {
    if (!isLoggedOn) {
      throw const SteamProtocolException(
        'Sign in to Steam before requesting depot keys',
      );
    }
    final packets = await _account.request(
      5438,
      ProtoWriter()
        ..varint(1, depotId)
        ..varint(2, appId),
      expectedType: 5439,
    );
    final response = ProtoReader(packets.single.body);
    final result = response.intValue(1, defaultValue: 2);
    if (result != 1) {
      throw SteamProtocolException(
        'Cannot access depot $depotId',
        result: result,
      );
    }
    final key = response.bytesValue(3);
    if (key == null || key.length != 32) {
      throw const FormatException('Steam returned an invalid depot key');
    }
    return key;
  }

  Future<String> downloadManifest(
    int appId,
    int depotId,
    BigInt manifestGid, {
    Uint8List? depotKey,
    required String destination,
    TaskContext? task,
    ValueChanged<SteamExtractionPhase>? onPhase,
  }) async {
    if (!isLoggedOn) {
      throw const SteamProtocolException('Sign in to download Steam manifests');
    }
    final texts = localizationsFor(settings.language);
    onPhase?.call(SteamExtractionPhase.reading);
    task?.report(texts.luaExtractionManifestCode('$depotId'));
    final codeReply = await _account.unified(
      'ContentServerDirectory.GetManifestRequestCode#1',
      ProtoWriter()
        ..varint(1, appId)
        ..varint(2, depotId)
        // Steam's public branch is represented by an absent branch field.
        ..varint(3, manifestGid),
    );
    final code = ProtoReader(codeReply.body).bigInt(1);
    if (code == BigInt.zero) {
      throw const SteamProtocolException(
        'This Steam account cannot access the manifest',
      );
    }
    task?.checkCancelled();
    onPhase?.call(SteamExtractionPhase.reading);
    task?.report(texts.luaExtractionContentServer);
    final serversReply = await _account.unified(
      'ContentServerDirectory.GetServersForSteamPipe#1',
      ProtoWriter()
        ..varint(1, 0)
        ..varint(2, 6),
    );
    final servers = ProtoReader(serversReply.body).messages(1).where((server) {
      final allowed = server.fields.where((field) => field.number == 13);
      return (server.stringValue(1) == 'CDN' ||
              server.stringValue(1) == 'SteamCache') &&
          server.stringValue(8).isNotEmpty &&
          server.intValue(10) == 0 &&
          (allowed.isEmpty ||
              allowed.any((field) => field.value == BigInt.from(appId)));
    }).toList();
    if (servers.isEmpty) {
      throw const SteamProtocolException('Steam returned no content servers');
    }
    final server = servers.first;
    final host = server.stringValue(8);
    final virtualHost = server.stringValue(9);
    final authority = virtualHost.isEmpty ? host : virtualHost;
    final path = '/depot/$depotId/manifest/$manifestGid/5/$code';
    final uri = switch (server.stringValue(12)) {
      'mandatory' || 'optional' => Uri.https(authority, path),
      _ => Uri.http(authority, path),
    };
    if (uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      throw const FormatException('Steam returned an invalid content server');
    }
    var response = await _http.get(uri).timeout(const Duration(seconds: 45));
    if (response.statusCode == 403) {
      task?.checkCancelled();
      onPhase?.call(SteamExtractionPhase.reading);
      task?.report(texts.luaExtractionCdnAuthorization('$depotId'));
      final tokenReply = await _account.unified(
        'ContentServerDirectory.GetCDNAuthToken#1',
        ProtoWriter()
          ..varint(1, depotId)
          ..string(2, host)
          ..varint(3, appId),
      );
      final token = ProtoReader(tokenReply.body).stringValue(1);
      if (token.isEmpty) {
        throw const SteamProtocolException(
          'Steam returned no CDN authorization token',
        );
      }
      final authorized = Uri.parse(
        '${uri.toString()}${token.startsWith('?') ? '' : '?'}$token',
      );
      response = await _http
          .get(authorized)
          .timeout(const Duration(seconds: 45));
    }
    if (response.statusCode != 200) {
      throw HttpException(
        'Steam manifest HTTP ${response.statusCode}',
        uri: uri,
      );
    }
    task?.checkCancelled();
    final manifest = DepotManifest.parse(
      response.bodyBytes,
      depotKey: depotKey,
    );
    if (manifest.depotId != depotId || manifest.manifestGid != manifestGid) {
      throw const FormatException(
        'Downloaded Steam manifest does not match the requested depot/version',
      );
    }
    onPhase?.call(SteamExtractionPhase.writing);
    task?.report(texts.extractionStageWriting);
    await Directory(destination).create(recursive: true);
    final file = File(p.join(destination, '${depotId}_$manifestGid.manifest'));
    await file.writeAsBytes(manifest.toBytes(), flush: true);
    return file.path;
  }

  Future<SteamExtractionResult> extractApp(
    int appId,
    String destination, {
    TaskContext? task,
    ValueChanged<SteamExtractionPhase>? onPhase,
    bool includeDlc = true,
    bool downloadManifests = true,
    bool pinManifests = false,
    bool copyAchievements = true,
  }) async {
    if (!isLoggedOn) await restoreSession();
    final texts = localizationsFor(settings.language);
    task?.checkCancelled();
    onPhase?.call(SteamExtractionPhase.reading);
    task?.report(texts.luaExtractionQueryingApp('$appId'));
    final main = await getAppInfo(appId);
    final warnings = <String>[];
    void warn(String message) {
      warnings.add(message);
      task?.log(message);
    }

    final allApps = <SteamAppInfo>[main];
    if (includeDlc) {
      for (final dlcId in main.dlcAppIds) {
        task?.checkCancelled();
        try {
          allApps.add(await getAppInfo(dlcId));
        } catch (error) {
          warn(texts.luaExtractionDlcWarning('$dlcId', '$error'));
        }
      }
    }
    final depots = <int, SteamDepotInfo>{};
    for (final app in allApps) {
      for (final depot in app.depots) {
        if (!includeDlc && depot.dlcAppId != null) continue;
        depots.putIfAbsent(depot.depotId, () => depot);
      }
    }
    final keys = <int, Uint8List>{};
    var completed = 0;
    for (final depot in depots.values) {
      task?.checkCancelled();
      onPhase?.call(SteamExtractionPhase.extracting);
      task?.report(
        texts.luaExtractionRequestingKey('${depot.depotId}'),
        completed / (depots.length + 1),
      );
      task?.log(texts.luaExtractionRequestingKey('${depot.depotId}'));
      try {
        keys[depot.depotId] = await getDepotKey(depot.depotId, depot.appId);
      } catch (error) {
        warn(texts.luaExtractionDepotWarning('${depot.depotId}', '$error'));
      }
      completed++;
    }
    if (keys.isEmpty) {
      throw SteamProtocolException(texts.luaExtractionNoKeys);
    }
    onPhase?.call(SteamExtractionPhase.writing);
    task?.report(texts.extractionStageWriting);
    await Directory(destination).create(recursive: true);
    final lua = StringBuffer(
      '-- Generated by FlSteamLua from this Steam account\n\naddappid($appId)\n',
    );
    for (final app in allApps.skip(1)) {
      if (app.depots.isEmpty) lua.writeln('addappid(${app.appId})');
    }
    for (final depot in depots.values) {
      final key = keys[depot.depotId];
      if (key == null) continue;
      final hex = key.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      lua.writeln('addappid(${depot.depotId}, 1, "$hex")');
      if (pinManifests && depot.manifestGid != null) {
        lua.writeln('setManifestid(${depot.depotId},"${depot.manifestGid}",0)');
      }
    }
    final luaFile = File(p.join(destination, '$appId.lua'));
    await ResourceCoordinator.shared.run([
      ResourceAccess.write(ResourceScope.file(luaFile.path)),
    ], () => luaFile.writeAsString(lua.toString(), flush: true));
    final manifests = <String>[];
    if (downloadManifests) {
      for (final depot in depots.values) {
        if (depot.manifestGid == null || !keys.containsKey(depot.depotId)) {
          continue;
        }
        task?.checkCancelled();
        onPhase?.call(SteamExtractionPhase.extracting);
        task?.report(
          texts.luaExtractionDownloadingManifest('${depot.depotId}'),
        );
        try {
          manifests.add(
            await downloadManifest(
              depot.appId,
              depot.depotId,
              depot.manifestGid!,
              depotKey: keys[depot.depotId],
              destination: destination,
              task: task,
              onPhase: onPhase,
            ),
          );
        } catch (error) {
          warn(
            texts.luaExtractionManifestWarning('${depot.depotId}', '$error'),
          );
        }
      }
    }
    if (copyAchievements && settings.steamPath.isNotEmpty) {
      onPhase?.call(SteamExtractionPhase.writing);
      task?.report(texts.extractionStageWriting);
      final stats = Directory(p.join(settings.steamPath, 'appcache', 'stats'));
      if (await stats.exists()) {
        final matches = <File>[];
        await for (final item in stats.list()) {
          if (item is File &&
              RegExp('(^|_)$appId(_|\\.)').hasMatch(p.basename(item.path)) &&
              item.path.toLowerCase().endsWith('.bin')) {
            matches.add(item);
          }
        }
        if (matches.isNotEmpty) {
          matches.sort((a, b) => b.lengthSync().compareTo(a.lengthSync()));
          await matches.first.copy(
            p.join(destination, p.basename(matches.first.path)),
          );
        }
      }
    }
    task?.setOutputPath(destination);
    return SteamExtractionResult(
      appName: main.name,
      luaFile: luaFile.path,
      keyCount: keys.length,
      manifests: manifests,
      warnings: warnings,
    );
  }

  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    _customStatus = null;
    if (_ownsHttp) _http.close();
    await Future.wait([_account.close(), _anonymous.close()]);
    await Future.wait(_accountOperations.toList());
    // Authentication can finish opening a socket after the first close.
    await Future.wait([_account.close(), _anonymous.close()]);
  }

  @override
  void dispose() {
    _disposed = true;
    _customStatus = null;
    unawaited(close());
    super.dispose();
  }
}
