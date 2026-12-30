part of 'multiplayer_service.dart';

/// One invocation of the native supervisor. Closing its input requests a session shutdown.
class _EngineCall {
  _EngineCall(this.engine, this.arguments);

  final String engine;
  final List<String> arguments;
  void Function(String)? _onDiagnostic;
  final _secretFields = <String>{};
  final _secrets = <String>{};
  Process? _process;
  bool cancelled = false;

  void captureDiagnostics(
    MultiplayerPlugin method,
    void Function(String) report,
  ) {
    _onDiagnostic = report;
    for (final field in method.fields) {
      if (field.kind == FieldKind.secret) _secretFields.add(field.key);
    }
  }

  void _rememberSecret(String value) {
    if (value.isEmpty) return;
    final encoded = jsonEncode(value);
    _secrets.addAll([
      value,
      Uri.encodeComponent(value),
      encoded.substring(1, encoded.length - 1),
    ]);
  }

  void _diagnostic(String line) {
    final report = _onDiagnostic;
    if (cancelled || report == null) return;
    // Some account providers put authorization tokens in the URL path.
    line = sanitizeLogMessage(line).replaceAll(
      RegExp(r'https?://[^\s<>"\x27]+', caseSensitive: false),
      '[redacted URL]',
    );
    final secrets = _secrets.toList()
      ..sort((left, right) => right.length.compareTo(left.length));
    for (final secret in secrets) {
      line = line.replaceAll(secret, '[redacted]');
    }
    final text = line.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), ' ').trim();
    if (text.isNotEmpty) report(text);
  }

  void send(JsonObject body) {
    if (cancelled) return;
    if (body['config'] case final JsonObject values) {
      for (final key in _secretFields) {
        if (values[key] case final String value) _rememberSecret(value);
      }
    }
    _process?.stdin.add(utf8.encode('${jsonEncode(body)}\n'));
  }

  void cancel({bool graceful = false}) {
    if (cancelled) return;
    cancelled = true;
    final process = _process;
    if (process == null) return;
    if (!graceful) {
      process.kill();
      return;
    }
    unawaited(_close(process));
  }

  Future<void> _close(Process process) async {
    try {
      await process.stdin.close();
      await process.exitCode.timeout(const Duration(seconds: 5));
    } on IOException {
      process.kill();
    } on TimeoutException {
      process.kill();
    }
  }

  // Plugins share the supervisor's stderr. Drain it independently of stdout,
  // including a final line without a newline when a plugin crashes.
  Future<void> _readDiagnostics(Stream<List<int>> stream) async {
    const maxBytes = 4096;
    final line = <int>[];
    void finishLine() {
      if (!cancelled && line.isNotEmpty && line.length <= maxBytes) {
        _diagnostic(utf8.decode(line, allowMalformed: true));
      }
      line.clear();
    }

    try {
      await for (final chunk in stream) {
        for (final byte in chunk) {
          if (byte == 10) {
            finishLine();
          } else if (line.length <= maxBytes) {
            line.add(byte);
          }
        }
      }
      finishLine();
    } on IOException catch (error) {
      _diagnostic('[engine.stderr] ${error.runtimeType}');
    }
  }

  Stream<Object?> _read(JsonObject? body) async* {
    final Process process;
    try {
      process = _process = await Process.start(engine, arguments);
    } on ProcessException catch (error) {
      _diagnostic(
        '[engine.launch] os_error=${error.errorCode} ${error.message}',
      );
      throw const MultiplayerFailure('launch');
    }
    final diagnostics = _readDiagnostics(process.stderr);
    unawaited(process.stdin.done.catchError((Object _) {}));
    var received = false;
    int? status;
    var reportedFailure = false;
    try {
      if (cancelled) return;
      if (body != null) send(body);
      if (arguments.first != 'start') await process.stdin.close();
      await for (final line
          in process.stdout
              .transform(utf8.decoder)
              .transform(const LineSplitter())) {
        if (cancelled) continue;
        final value = jsonDecode(line);
        if (value case {'event': 'ready', 'code': final String invite}) {
          _rememberSecret(invite);
        }
        if (value case {'event': 'error'}) reportedFailure = true;
        received = true;
        yield value;
      }
      status = await process.exitCode;
    } finally {
      _process = null;
      if (status == null) {
        process.kill();
        await process.exitCode;
      }
      await diagnostics;
    }
    if (!cancelled && !reportedFailure && (!received || status != 0)) {
      _diagnostic('[engine.exit] status=$status');
      throw const MultiplayerFailure('exited');
    }
  }

  Stream<JsonObject> events([JsonObject? body]) =>
      _read(body).cast<JsonObject>();

  Future<Object?> query([JsonObject? body]) async {
    final value = await _read(body).single;
    if (value case {'event': 'error', 'code': final String code}) {
      throw MultiplayerFailure(code);
    }
    return value;
  }
}
