import 'dart:convert';
import 'dart:io';

typedef AtomicTargetValidator = Future<void> Function(File target);

var _tempSequence = 0;

Future<void> writeBytesAtomic(
  File file,
  List<int> bytes, {
  AtomicTargetValidator? validateTarget,
}) async {
  await file.parent.create(recursive: true);
  final temporary = File(_temporaryPath(file));
  Object? failure;
  StackTrace? failureStack;
  try {
    await validateTarget?.call(file);
    await temporary.writeAsBytes(bytes, flush: true);
    await validateTarget?.call(file);
    await _renameWithRetry(temporary, file.path);
  } catch (error, stack) {
    failure = error;
    failureStack = stack;
  }
  try {
    if (await temporary.exists()) await temporary.delete();
  } catch (error, stack) {
    failure ??= error;
    failureStack ??= stack;
  }
  if (failure != null) Error.throwWithStackTrace(failure, failureStack!);
}

Future<void> writeStringAtomic(
  File file,
  String content, {
  Encoding encoding = utf8,
  AtomicTargetValidator? validateTarget,
}) => writeBytesAtomic(
  file,
  encoding.encode(content),
  validateTarget: validateTarget,
);

Future<void> writeJsonAtomic(
  File file,
  Object? value, {
  JsonEncoder encoder = const JsonEncoder(),
  Encoding encoding = utf8,
  AtomicTargetValidator? validateTarget,
}) => writeStringAtomic(
  file,
  encoder.convert(value),
  encoding: encoding,
  validateTarget: validateTarget,
);

String _temporaryPath(File file) {
  final sequence = _tempSequence++;
  return '${file.path}.$pid.${DateTime.now().microsecondsSinceEpoch}.'
      '$sequence.tmp';
}

Future<File> _renameWithRetry(File source, String destination) async {
  const delays = [40, 80, 160, 240, 320];
  for (var attempt = 0; ; attempt++) {
    try {
      return await source.rename(destination);
    } on FileSystemException catch (error) {
      if (!Platform.isWindows ||
          !const {5, 32, 33}.contains(error.osError?.errorCode) ||
          attempt == delays.length) {
        rethrow;
      }
      await Future<void>.delayed(Duration(milliseconds: delays[attempt]));
    }
  }
}
