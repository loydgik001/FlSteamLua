import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import 'task_center.dart';

typedef DownloadVerifier = FutureOr<bool> Function(File file);
typedef DownloadRedirectValidator = FutureOr<void> Function(
  Uri current,
  Uri target,
);

class DownloadHttpException extends HttpException {
  DownloadHttpException(Uri uri, http.BaseResponse response)
    : statusCode = response.statusCode,
      headers = response.headers,
      super('Download failed: HTTP ${response.statusCode}', uri: uri);

  final int statusCode;
  final Map<String, String> headers;
}

class DownloadManager {
  DownloadManager(this.client);

  final http.Client client;

  Future<Uint8List> bytes(
    Uri uri, {
    TaskContext? task,
    Map<String, String> headers = const {},
    Duration requestTimeout = const Duration(seconds: 30),
    Duration receiveTimeout = const Duration(minutes: 1),
    int? expectedBytes,
    int? maxBytes,
    String? label,
    DownloadRedirectValidator? validateRedirect,
    double progressStart = 0,
    double progressEnd = 1,
  }) async {
    task?.checkCancelled();
    final output = BytesBuilder(copy: false);
    await _transfer(
      uri,
      task: task,
      headers: headers,
      requestTimeout: requestTimeout,
      receiveTimeout: receiveTimeout,
      expectedBytes: expectedBytes,
      maxBytes: maxBytes,
      label: label,
      validateRedirect: validateRedirect,
      progressStart: progressStart,
      progressEnd: progressEnd,
      onChunk: output.add,
    );
    return output.takeBytes();
  }

  Future<File> file(
    Uri uri,
    File destination, {
    TaskContext? task,
    Map<String, String> headers = const {},
    Duration requestTimeout = const Duration(seconds: 30),
    Duration receiveTimeout = const Duration(minutes: 1),
    int? expectedBytes,
    int? maxBytes,
    String? label,
    bool resume = false,
    DownloadVerifier? verify,
    DownloadRedirectValidator? validateRedirect,
    double progressStart = 0,
    double progressEnd = 1,
  }) async {
    task?.checkCancelled();
    final name = p.basename(destination.path);
    if (name.isEmpty || destination.path == destination.parent.path) {
      throw const FormatException('Invalid download destination');
    }
    await destination.parent.create(recursive: true);
    final partial = File('${destination.path}.part');
    var offset = resume && await partial.exists() ? await partial.length() : 0;
    if (expectedBytes != null && offset > expectedBytes) {
      await partial.delete();
      offset = 0;
    }
    RandomAccessFile? output;
    try {
      output = await partial.open(
        mode: offset == 0 ? FileMode.write : FileMode.append,
      );
      final completed = await _transfer(
        uri,
        task: task,
        headers: headers,
        requestTimeout: requestTimeout,
        receiveTimeout: receiveTimeout,
        expectedBytes: expectedBytes,
        maxBytes: maxBytes,
        label: label ?? name,
        validateRedirect: validateRedirect,
        offset: offset,
        progressStart: progressStart,
        progressEnd: progressEnd,
        onChunk: (chunk) async {
          await output?.writeFrom(chunk);
        },
        onReset: () async {
          await output?.close();
          output = await partial.open(mode: FileMode.write);
          offset = 0;
        },
      );
      await output!.flush();
      await output!.close();
      output = null;
      if (expectedBytes != null && completed != expectedBytes) {
        throw FormatException(
          'Incomplete download: $completed/$expectedBytes bytes',
        );
      }
      if (verify != null && !await verify(partial)) {
        await partial.delete();
        throw FormatException('Downloaded file verification failed', uri);
      }
      if (await destination.exists()) await destination.delete();
      final saved = await partial.rename(destination.path);
      task?.setOutputPath(saved.path);
      return saved;
    } catch (_) {
      await output?.close();
      if (!resume && await partial.exists()) await partial.delete();
      rethrow;
    }
  }

  Future<int> _transfer(
    Uri uri, {
    required TaskContext? task,
    required Map<String, String> headers,
    required Duration requestTimeout,
    required Duration receiveTimeout,
    required int? expectedBytes,
    required int? maxBytes,
    required String? label,
    required DownloadRedirectValidator? validateRedirect,
    required FutureOr<void> Function(List<int> chunk) onChunk,
    required double progressStart,
    required double progressEnd,
    int offset = 0,
    FutureOr<void> Function()? onReset,
  }) async {
    task?.checkCancelled();
    final abort = Completer<void>();
    final timer = Timer.periodic(const Duration(milliseconds: 120), (_) {
      if (task?.isCancelled == true && !abort.isCompleted) abort.complete();
    });
    try {
      var currentUri = uri;
      late http.StreamedResponse response;
      for (var redirects = 0; ; redirects++) {
        final request = http.AbortableRequest(
          'GET',
          currentUri,
          abortTrigger: abort.future,
        )..headers.addAll(headers);
        request.followRedirects = validateRedirect == null;
        if (offset > 0) request.headers['Range'] = 'bytes=$offset-';
        response = await client.send(request).timeout(requestTimeout);
        if (validateRedirect == null ||
            !{
              HttpStatus.movedPermanently,
              HttpStatus.found,
              HttpStatus.seeOther,
              HttpStatus.temporaryRedirect,
              HttpStatus.permanentRedirect,
            }.contains(response.statusCode)) {
          break;
        }
        await response.stream.drain<void>();
        final location = response.headers['location'];
        if (redirects >= 5 || location == null) {
          throw const FormatException(
            'Invalid or excessive download redirects',
          );
        }
        final target = currentUri.resolve(location);
        await validateRedirect(currentUri, target);
        currentUri = target;
      }
      if (response.statusCode != HttpStatus.ok &&
          response.statusCode != HttpStatus.partialContent) {
        await response.stream.drain<void>();
        throw DownloadHttpException(uri, response);
      }
      var initial = offset;
      int? total = expectedBytes;
      if (response.statusCode == HttpStatus.partialContent) {
        final range = RegExp(r'^bytes (\d+)-(\d+)/(\d+)$')
            .firstMatch(response.headers['content-range'] ?? '');
        if (range == null || int.parse(range[1]!) != offset) {
          throw FormatException('Invalid partial download range', uri);
        }
        total ??= int.parse(range[3]!);
      } else {
        if (initial > 0) {
          await onReset?.call();
          initial = 0;
        }
        total ??= response.contentLength;
      }
      if (total != null && maxBytes != null && total > maxBytes) {
        await response.stream.drain<void>();
        throw const FormatException('Download exceeds the configured limit');
      }
      final start = progressStart.clamp(0.0, 1.0);
      final end = progressEnd.clamp(start, 1.0);
      var received = initial;
      await for (final chunk in response.stream.timeout(receiveTimeout)) {
        task?.checkCancelled();
        received += chunk.length;
        if (maxBytes != null && received > maxBytes) {
          throw const FormatException('Download exceeds the configured limit');
        }
        await onChunk(chunk);
        final ratio = total == null || total <= 0
            ? null
            : (received / total).clamp(0.0, 1.0);
        if (task != null) {
          task.reportProgress(
            label ?? task.task.message,
            ratio == null ? null : start + (end - start) * ratio,
          );
        }
      }
      return received;
    } on http.RequestAbortedException {
      task?.checkCancelled();
      rethrow;
    } finally {
      timer.cancel();
      if (!abort.isCompleted) abort.complete();
    }
  }
}
