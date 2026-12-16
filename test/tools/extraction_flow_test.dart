import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as canvas;

import 'package:fl_steam_lua/features/tools/extraction/extraction_activity.dart';
import 'package:fl_steam_lua/features/tools/extraction/extraction_flow.dart';
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/icons/icons.dart' as ui;

import '../helpers/prism_test_app.dart';

typedef _Input = ({
  ExtractionStage stage,
  bool paused,
  bool enabled,
  bool reduced,
});

const _captureKey = ValueKey('extraction-flow-capture');

Future<void> _mount(
  WidgetTester tester,
  ValueNotifier<_Input> input, {
  double textScale = 1,
}) => tester.pumpWidget(
  TestApp(
    textScale: textScale,
    home: Center(
      child: ValueListenableBuilder<_Input>(
        valueListenable: input,
        builder: (context, value, _) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: value.reduced),
          child: TickerMode(
            enabled: value.enabled,
            child: RepaintBoundary(
              key: _captureKey,
              child: ExtractionFlowHero(
                stage: value.stage,
                paused: value.paused,
                source: const ui.GlyphIcon(flapp.AppGlyphs.devices, size: 36),
                sourceLabel: 'Steam',
                destinationLabel: 'Output folder',
                stageLabel: value.stage.name,
                fileGlyph: flapp.AppGlyphs.code,
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

Future<Uint8List> _pixels(WidgetTester tester, {String? capture}) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_captureKey),
  );
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    try {
      final rgba = await image.toByteData(
        format: canvas.ImageByteFormat.rawRgba,
      );
      if (capture != null) {
        final output = Directory('.temp/extraction-animation');
        await output.create(recursive: true);
        final png = await image.toByteData(format: canvas.ImageByteFormat.png);
        await File('${output.path}/$capture.png')
            .writeAsBytes(png!.buffer.asUint8List());
      }
      return rgba!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  });
  return bytes!;
}

void main() {
  testWidgets(
    'extraction motion stops for cancellation, hidden cards and reduced motion',
    (tester) async {
      final input = ValueNotifier<_Input>((
        stage: ExtractionStage.extracting,
        paused: false,
        enabled: true,
        reduced: false,
      ));
      addTearDown(input.dispose);
      await _mount(tester, input);
      await tester.pump(const Duration(milliseconds: 300));
      final moving = await _pixels(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(await _pixels(tester), isNot(orderedEquals(moving)));

      for (final state in <_Input>[
        (
          stage: ExtractionStage.writing,
          paused: true,
          enabled: true,
          reduced: false,
        ),
        (
          stage: ExtractionStage.extracting,
          paused: false,
          enabled: false,
          reduced: false,
        ),
        (
          stage: ExtractionStage.reading,
          paused: false,
          enabled: true,
          reduced: true,
        ),
      ]) {
        input.value = state;
        await tester.pump();
        final stopped = await _pixels(tester);
        await tester.pump(const Duration(milliseconds: 700));
        expect(await _pixels(tester), orderedEquals(stopped));
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'reading, assembly and folder deposit remain visible with large text',
    (tester) async {
      final input = ValueNotifier<_Input>((
        stage: ExtractionStage.reading,
        paused: false,
        enabled: true,
        reduced: false,
      ));
      addTearDown(input.dispose);
      await _mount(tester, input, textScale: 2);
      for (final stage in [
        ExtractionStage.reading,
        ExtractionStage.extracting,
        ExtractionStage.writing,
      ]) {
        input.value = (
          stage: stage,
          paused: false,
          enabled: true,
          reduced: false,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 550));
        expect(find.text(stage.name), findsOneWidget);
        expect(
          tester.getSize(find.byKey(_captureKey)).height,
          greaterThanOrEqualTo(193),
        );
        await _pixels(tester, capture: 'flow-${stage.name}');
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
