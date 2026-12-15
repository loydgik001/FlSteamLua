part of 'manifest_source_service.dart';

class _ScriptSourceAuthorization extends ContentSourceAuthorization {
  _ScriptSourceAuthorization(this.service, this.sourceId);

  final ManifestSourceService service;
  final String sourceId;
  bool _authorized = false;
  DateTime? _expiresAt;
  Timer? _expiry;
  bool _disposed = false;
  Completer<void>? _browserCancellation;

  @override
  bool get authorized =>
      _authorized &&
      (_expiresAt == null || _expiresAt!.isAfter(DateTime.now()));

  @override
  DateTime? get expiresAt => _expiresAt;

  Future<Map<String, dynamic>> _call(
    String function,
    Map<String, Object?> input, {
    TaskContext? task,
  }) async {
    final source = service._source(sourceId);
    final values = service.configFor(sourceId).values;
    final output = await service._invoke(
      source,
      function,
      service._parameters(source, values),
      values,
      [],
      task,
      input: input,
    );
    if (output is! Map<String, dynamic>) {
      throw const ManifestSourceException(
        'invalid_response',
        'Invalid source authorization response',
      );
    }
    if (output['error'] != null) {
      if (!_disposed && output['authorized'] == false) _update(output);
      final message = service._redactSession(
        '${output['error']}',
        service._sessions[sourceId],
      );
      throw ManifestSourceException(
        output['errorKind'] as String? ?? 'invalid_response',
        message,
        statusCode: (output['statusCode'] as num?)?.toInt(),
      );
    }
    return output;
  }

  void _update(Map<String, dynamic> output) {
    final expiry = output['expiresAt'];
    if (output['authorized'] is! bool ||
        (expiry != null &&
            (expiry is! String || DateTime.tryParse(expiry) == null))) {
      throw const ManifestSourceException(
        'invalid_response',
        'Invalid source authorization status',
      );
    }
    _authorized = output['authorized'] as bool;
    _expiresAt = expiry == null ? null : DateTime.parse(expiry as String);
    _expiry?.cancel();
    final remaining = _expiresAt?.difference(DateTime.now());
    if (_authorized && remaining != null && remaining > Duration.zero) {
      _expiry = Timer(remaining, () {
        _authorized = false;
        notifyListeners();
        service.notifyListeners();
      });
    }
    if (!_disposed) {
      notifyListeners();
      service.notifyListeners();
    }
  }

  Future<void> refresh() async {
    final output = await _call('authorization', {'refresh': false});
    if (!_disposed) _update(output);
  }

  @override
  Future<ContentSourceVerification> fetchVerification() async {
    final output = await _call('authorization', {'refresh': true});
    final value = output['link'];
    final uri = value is String ? Uri.tryParse(value) : null;
    if (uri == null ||
        !uri.hasAuthority ||
        uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty) {
      throw const ManifestSourceException(
        'invalid_response',
        'Invalid source verification link',
      );
    }
    final inputType = output['inputType'] ?? 'code';
    if (inputType != 'code' && inputType != 'apiKey' && inputType != 'cookie') {
      throw const ManifestSourceException(
        'invalid_response',
        'Invalid source authorization input type',
      );
    }
    if (!_disposed) _update(output);
    return ContentSourceVerification(
      link: uri,
      publishedAt: output['publishedAt'] is String
          ? DateTime.tryParse(output['publishedAt'] as String)
          : null,
      description: output['description'] as String? ?? '',
      inputType: inputType as String,
      browser: output['browser'] == null
          ? null
          : ContentSourceBrowserVerification.fromJson(output['browser']),
    );
  }

  @override
  Future<void> authorize(String code) async {
    final output = await _call('authorize', {'code': code.trim()});
    if (!_disposed) _update(output);
    if (!authorized) {
      throw const ManifestSourceException(
        'invalid_key',
        'Source authorization was not accepted',
      );
    }
  }

  @override
  Future<void> authorizeInBrowser(
    ContentSourceVerification verification, {
    required Future<bool> Function(Uri) openBrowser,
    required Future<void> cancelled,
  }) async {
    final configuration = verification.browser;
    if (configuration == null) {
      throw const FormatException(
        'Source does not declare browser authorization',
      );
    }
    if (_browserCancellation != null) {
      throw StateError('Another source authorization is in progress');
    }
    final cancellation = Completer<void>();
    _browserCancellation = cancellation;
    final progress = TaskProgress(
      'source-authorization-$sourceId',
      'Source authorization',
    );
    final task = TaskContext(progress, () {});
    void cancel() {
      progress.cancellationRequested = true;
      if (!cancellation.isCompleted) cancellation.complete();
    }

    cancelled.then((_) => cancel());
    cancellation.future.then((_) => progress.cancellationRequested = true);
    try {
      final callback = await const ContentSourceBrowserAuth().authorize(
        link: verification.link,
        configuration: configuration,
        openBrowser: openBrowser,
        cancelled: cancellation.future,
      );
      task.checkCancelled();
      final output = await Future.any<Map<String, dynamic>>([
        _call('authorize', {'callback': callback}, task: task),
        cancellation.future.then<Map<String, dynamic>>(
          (_) => throw const TaskCancelled(),
        ),
      ]);
      task.checkCancelled();
      if (!_disposed) _update(output);
      if (!authorized) {
        throw const ManifestSourceException(
          'invalid_key',
          'Source authorization was not accepted',
        );
      }
    } finally {
      cancel();
      if (identical(_browserCancellation, cancellation)) {
        _browserCancellation = null;
      }
    }
  }

  @override
  Future<void> signOut() async {
    if (_browserCancellation case final cancellation?
        when !cancellation.isCompleted) {
      cancellation.complete();
    }
    await service._saveSession(sourceId, null);
    _update({'authorized': false});
  }

  @override
  void dispose() {
    if (_browserCancellation case final cancellation?
        when !cancellation.isCompleted) {
      cancellation.complete();
    }
    _disposed = true;
    _expiry?.cancel();
    super.dispose();
  }
}
