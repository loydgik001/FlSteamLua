import 'dart:io';
import 'dart:ui' as ui;

import 'package:flapp_ui/image.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

void main() {
  late Directory temporary;
  late File wideImage;

  Future<File> fixture(String name, int width, int height) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..color = const Color(0xff0000ff),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return File('${temporary.path}/$name.png').writeAsBytes(
      png!.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
    );
  }

  setUp(() async {
    final fixtures = await Directory('../../.temp/flapp-ui-test/image')
        .create(recursive: true);
    temporary = await fixtures.createTemp('image-');
  });

  tearDown(() async {
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
    await temporary.delete(recursive: true);
  });

  Widget frame(Widget child, {double ratio = 1}) => TestApp(
    home: MediaQuery(
      data: MediaQueryData(devicePixelRatio: ratio),
      child: Center(child: child),
    ),
  );

  Future<ImageProvider<Object>> show(
    WidgetTester tester, {
    required File file,
    double width = 176,
    double height = 96,
    double ratio = 1,
    BoxFit fit = BoxFit.cover,
    bool resizeToLayout = true,
  }) async {
    await tester.pumpWidget(
      frame(
        AppImage(
          url: 'https://fixture.invalid/cover.png',
          file: file,
          width: width,
          height: height,
          fit: fit,
          resizeToLayout: resizeToLayout,
        ),
        ratio: ratio,
      ),
    );
    for (var attempt = 0; attempt < 100; attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      final raw = tester.widget<RawImage>(find.byType(RawImage));
      if (raw.image != null) {
        return tester.widget<Image>(find.byType(Image)).image;
      }
    }
    fail('Local image did not finish decoding');
  }

  Size decodedSize(WidgetTester tester) {
    final image = tester.widget<RawImage>(find.byType(RawImage)).image!;
    return Size(image.width.toDouble(), image.height.toDouble());
  }

  testWidgets('cover and contain decode at DPR while preserving source ratio', (
    tester,
  ) async {
    wideImage = (await tester.runAsync(() => fixture('wide', 1200, 400)))!;
    final cover = await show(tester, file: wideImage, ratio: 2.5);
    expect(decodedSize(tester), const Size(768, 256));
    final coverKey = await cover.obtainKey(ImageConfiguration.empty);

    final contain = await show(
      tester,
      file: wideImage,
      ratio: 2.5,
      fit: BoxFit.contain,
    );
    expect(decodedSize(tester), const Size(448, 149));
    expect(find.byType(AppImagePlaceholder), findsNothing);
    expect(await contain.obtainKey(ImageConfiguration.empty), isNot(coverKey));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'remounts and nearby layout sizes reuse a stable file cache key',
    (tester) async {
      wideImage = (await tester.runAsync(() => fixture('wide', 1200, 400)))!;
      final first = await show(tester, file: wideImage, width: 171, ratio: 2);
      final key = await first.obtainKey(ImageConfiguration.empty);
      final completer = first.resolve(ImageConfiguration.empty).completer;
      await tester.pumpWidget(const SizedBox.shrink());

      final second = await show(tester, file: File(wideImage.path), ratio: 2);
      expect(await second.obtainKey(ImageConfiguration.empty), key);
      expect(
        second.resolve(ImageConfiguration.empty).completer,
        same(completer),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      expect(await second.evict(), isTrue);
      expect(PaintingBinding.instance.imageCache.containsKey(key), isFalse);
    },
  );

  testWidgets(
    'small files are not enlarged and cleared file paths decode anew',
    (tester) async {
      final small = (await tester.runAsync(() => fixture('small', 64, 32)))!;
      await show(tester, file: small, ratio: 3);
      expect(decodedSize(tester), const Size(64, 32));
      await tester.pumpWidget(const SizedBox.shrink());
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
      await tester.runAsync(() => fixture('small', 128, 64));
      await show(tester, file: File(small.path), ratio: 3);
      expect(decodedSize(tester), const Size(128, 64));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'preview uses the cached file and decodes full size only on open',
    (tester) async {
      wideImage = (await tester.runAsync(() => fixture('wide', 1200, 400)))!;
      await show(tester, file: wideImage, fit: BoxFit.contain);
      expect(decodedSize(tester).width, lessThan(1200));

      await tester.pumpWidget(
        frame(AppImagePreview(urls: const [''], initialFile: wideImage)),
      );
      for (var attempt = 0; attempt < 100; attempt++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
        final raw = tester.widget<RawImage>(find.byType(RawImage));
        if (raw.image?.width == 1200) break;
      }
      expect(decodedSize(tester), const Size(1200, 400));
      expect(tester.widget<Image>(find.byType(Image)).image, isA<FileImage>());
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('preview keeps each file provider while switching images', (
    tester,
  ) async {
    final first = (await tester.runAsync(() => fixture('first', 64, 32)))!;
    final second = (await tester.runAsync(() => fixture('second', 32, 64)))!;
    final providers = <ImageProvider<Object>>[
      FileImage(first),
      FileImage(second),
      const NetworkImage('https://fixture.invalid/remote.png'),
    ];
    await tester.pumpWidget(
      frame(
        AppImagePreview(
          urls: const ['', '', 'https://fixture.invalid/remote.png'],
          providers: providers,
        ),
      ),
    );
    final image = find.descendant(
      of: find.byType(InteractiveViewer),
      matching: find.byType(Image),
    );
    expect(tester.widget<Image>(image).image, providers.first);
    for (final provider in providers.skip(1)) {
      final thumbnail = find.byWidgetPredicate(
        (widget) =>
            widget is AppImage &&
            widget.onTap != null &&
            identical(widget.provider, provider),
      );
      await tester.tap(thumbnail);
      await tester.pump();
      expect(tester.widget<Image>(image).image, provider);
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
