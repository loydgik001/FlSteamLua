part of 'multiplayer_service.dart';

/// One invocation of the native supervisor. Closing its input requests a session shutdown.
class _EngineCall {
  _EngineCall(this.engine, this.arguments);

  final String engine;
  final List<String> arguments;
  Process? _process;
  bool cancelled = false;

  void send(JsonObject body) {
    if (!cancelled) _process?.stdin.add(utf8.encode('${jsonEncode(body)}\n'));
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

  Stream<Object?> _read(JsonObject? body) async* {
    final process = _process = await Process.start(engine, arguments);
    unawaited(process.stderr.drain<void>());
    unawaited(process.stdin.done.catchError((Object _) {}));
    try {
      if (cancelled) return;
      if (body != null) send(body);
      if (arguments.first != 'start') await process.stdin.close();
      await for (final line
          in process.stdout
              .transform(utf8.decoder)
              .transform(const LineSplitter())) {
        if (!cancelled) yield jsonDecode(line);
      }
    } finally {
      _process = null;
      process.kill();
      await process.exitCode;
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
