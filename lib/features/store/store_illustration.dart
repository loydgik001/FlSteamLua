import 'dart:ui' as graphics;

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:platform_image_converter/platform_image_converter.dart';
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../l10n/localization.dart';
import 'store_service.dart';

// Windows Impeller recognizes these AVIF headers but can fail to decompress
// their pixels. WIC decodes them off the UI thread, preserving transparency.
class _AvifImage extends ImageProvider<Uri> {
  const _AvifImage(this.uri, this.store);

  final Uri uri;
  final StoreService store;

  @override
  Future<Uri> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(uri);

  @override
  ImageStreamCompleter loadImage(Uri key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: _decode(decode), scale: 1);

  Future<graphics.Codec> _decode(ImageDecoderCallback decode) async {
    try {
      final bytes = await store.illustration(uri);
      final png = await ImageConverter.convert(
        inputData: bytes,
        format: OutputFormat.png,
      );
      return await decode(await graphics.ImmutableBuffer.fromUint8List(png));
    } catch (_) {
      PaintingBinding.instance.imageCache.evict(uri);
      rethrow;
    }
  }
}

class StoreFigure extends StatefulWidget {
  const StoreFigure({super.key, required this.store, required this.figure});

  final StoreService store;
  final StoreIllustration figure;

  @override
  State<StoreFigure> createState() => _StoreFigureState();
}

class _StoreFigureState extends State<StoreFigure> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final figure = widget.figure;
    final uri = Uri.parse(figure.url);
    final aspect = figure.aspectRatio;
    final tall = aspect != null && aspect < 1;
    final avif = uri.path.toLowerCase().endsWith('.avif');
    return flapp.AppImage(
      url: uri.toString(),
      provider: avif ? _AvifImage(uri, widget.store) : null,
      resizeToLayout: !avif,
      fit: tall ? BoxFit.cover : BoxFit.fitWidth,
      alignment: Alignment.topCenter,
      previewable: true,
      placeholder: const SizedBox.shrink(),
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
      frameBuilder: (context, child, frame, _) {
        if (frame == null) return const SizedBox.shrink();
        final image = ClipRSuperellipse(
          borderRadius: ui.AppRadius.md,
          child: child,
        );
        if (aspect == null) return image;
        if (!tall) return AspectRatio(aspectRatio: aspect, child: image);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(aspectRatio: _expanded ? aspect : 1.65, child: image),
            Align(
              alignment: Alignment.centerRight,
              child: ui.TextButton.icon(
                label: Text(
                  _expanded ? context.l10n.showLess : context.l10n.showMore,
                ),
                icon: ui.GlyphIcon(
                  _expanded
                      ? flapp.AppGlyphs.chevronUp
                      : flapp.AppGlyphs.chevronDown,
                  size: 16,
                ),
                onPressed: () => setState(() => _expanded = !_expanded),
              ),
            ),
          ],
        );
      },
    );
  }
}
