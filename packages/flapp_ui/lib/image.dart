import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:prism_ui/icons/icons.dart';

import 'icons.dart';
import 'l10n.dart';
import 'side_sheet.dart';

const _defaultHeaders = <String, String>{};

/// Shared image surface with one placeholder, cache identity and
/// optional full-size preview.
class AppImage extends StatelessWidget {
  const AppImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.borderRadius,
    this.headers,
    this.placeholder,
    this.placeholderGlyph = AppGlyphs.photos,
    this.file,
    this.provider,
    this.errorBuilder,
    this.loadingBuilder,
    this.frameBuilder,
    this.color,
    this.colorBlendMode,
    this.cacheWidth,
    this.cacheHeight,
    this.resizeToLayout = true,
    this.excludeFromSemantics = true,
    this.previewable = false,
    this.previewUrls,
    this.previewIndex = 0,
    this.onTap,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final AlignmentGeometry alignment;
  final BorderRadiusGeometry? borderRadius;
  final Map<String, String>? headers;
  final Widget? placeholder;
  final Glyph placeholderGlyph;
  final File? file;
  final ImageProvider<Object>? provider;
  final ImageErrorWidgetBuilder? errorBuilder;
  final ImageLoadingBuilder? loadingBuilder;
  final ImageFrameBuilder? frameBuilder;
  final Color? color;
  final BlendMode? colorBlendMode;
  final int? cacheWidth;
  final int? cacheHeight;
  final bool resizeToLayout;
  final bool excludeFromSemantics;
  final bool previewable;
  final List<String>? previewUrls;
  final int previewIndex;
  final VoidCallback? onTap;

  bool get _hasImage => url.isNotEmpty || file != null || provider != null;

  Widget _placeholder(BuildContext context, {bool error = false}) =>
      placeholder ??
      AppImagePlaceholder(
        glyph: placeholderGlyph,
        width: width,
        height: height,
        error: error,
      );

  ImageProvider<Object> _provider(
    BuildContext context,
    BoxConstraints constraints,
  ) {
    final ImageProvider<Object> provider =
        this.provider ??
        (file == null
            ? NetworkImage(url, headers: headers ?? _defaultHeaders)
            : FileImage(file!));
    if (cacheWidth != null || cacheHeight != null) {
      return ResizeImage.resizeIfNeeded(cacheWidth, cacheHeight, provider);
    }
    if (!resizeToLayout || fit == BoxFit.none) return provider;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    int? extent(double value) =>
        value.isFinite && value > 0 ? (value * ratio / 32).ceil() * 32 : null;
    final decodeWidth = extent(constraints.maxWidth);
    final decodeHeight = extent(constraints.maxHeight);
    if (decodeWidth == null && decodeHeight == null) return provider;
    if (fit == BoxFit.cover) {
      return _CoverResizeImage(
        provider,
        width: decodeWidth,
        height: decodeHeight,
      );
    }
    final targetWidth = fit == BoxFit.fitHeight ? null : decodeWidth;
    final targetHeight = fit == BoxFit.fitWidth ? null : decodeHeight;
    if (targetWidth == null && targetHeight == null) return provider;
    return ResizeImage(
      provider,
      width: targetWidth,
      height: targetHeight,
      policy: ResizeImagePolicy.fit,
    );
  }

  Widget _buildImage(BuildContext context, BoxConstraints constraints) {
    if (!_hasImage) return _placeholder(context);
    return Image(
      image: _provider(context, constraints),
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      color: color,
      colorBlendMode: colorBlendMode,
      excludeFromSemantics: excludeFromSemantics,
      frameBuilder: (context, child, frame, synchronous) {
        final content =
            frameBuilder?.call(context, child, frame, synchronous) ?? child;
        // Transparent artwork must composite against its parent once decoded.
        if (frame != null) return content;
        return Stack(
          fit: constraints.hasBoundedWidth && constraints.hasBoundedHeight
              ? StackFit.expand
              : StackFit.loose,
          children: [_placeholder(context), content],
        );
      },
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return loadingBuilder?.call(context, child, progress) ??
            _placeholder(context);
      },
      errorBuilder: (context, error, stack) =>
          errorBuilder?.call(context, error, stack) ??
          _placeholder(context, error: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = !_hasImage
        ? _placeholder(context)
        : SizedBox(
            width: width,
            height: height,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final image = _buildImage(context, constraints);
                return constraints.hasBoundedWidth &&
                        constraints.hasBoundedHeight
                    ? SizedBox.expand(child: image)
                    : image;
              },
            ),
          );
    final image = borderRadius == null
        ? content
        : ClipRRect(borderRadius: borderRadius!, child: content);
    final preview =
        onTap ??
        (previewable && _hasImage
            ? () => showImagePreview(
                context,
                urls: previewUrls ?? [url],
                initialIndex: previewIndex,
                headers: headers,
                initialFile: file,
                initialProvider: provider,
              )
            : null);
    if (preview == null) return image;
    return Semantics(
      button: true,
      label: FlappLocalizations.of(context).previewImage,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(onTap: preview, child: image),
      ),
    );
  }
}

// ResizeImage supplies stable keys and decoding/error handling. Its fit policy
// contains an image; cover needs the larger scale without changing its ratio.
class _CoverResizeImage extends ImageProvider<(ResizeImageKey,)> {
  _CoverResizeImage(
    ImageProvider<Object> provider, {
    required this.width,
    required this.height,
  }) : _resize = ResizeImage(
         provider,
         width: width,
         height: height,
         policy: ResizeImagePolicy.fit,
       );

  final ResizeImage _resize;
  final int? width;
  final int? height;

  @override
  Future<(ResizeImageKey,)> obtainKey(ImageConfiguration configuration) =>
      _resize.obtainKey(configuration).then((key) => (key,));

  @override
  ImageStreamCompleter loadImage(
    (ResizeImageKey,) key,
    ImageDecoderCallback decode,
  ) {
    final completer = _resize.loadImage(
      key.$1,
      (buffer, {getTargetSize}) => decode(
        buffer,
        getTargetSize: (intrinsicWidth, intrinsicHeight) {
          final scale = math.min(
            1.0,
            math.max(
              width == null ? 0.0 : width! / intrinsicWidth,
              height == null ? 0.0 : height! / intrinsicHeight,
            ),
          );
          return ui.TargetImageSize(
            width: (intrinsicWidth * scale).ceil(),
            height: (intrinsicHeight * scale).ceil(),
          );
        },
      ),
    );
    completer.addEphemeralErrorListener((error, stack) {
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(key));
    });
    return completer;
  }

  @override
  bool operator ==(Object other) =>
      other is _CoverResizeImage && other._resize == _resize;

  @override
  int get hashCode => Object.hash(_CoverResizeImage, _resize);
}

class AppImagePlaceholder extends StatelessWidget {
  const AppImagePlaceholder({
    super.key,
    required this.glyph,
    this.width,
    this.height,
    this.error = false,
  });

  final Glyph glyph;
  final double? width;
  final double? height;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: width,
      height: height,
      child: ColoredBox(
        color: colors.surfaceContainerHighest,
        child: Center(
          child: GlyphIcon(
            glyph,
            size: 32,
            color: error
                ? colors.onSurfaceVariant
                : colors.onSurfaceVariant.withValues(alpha: .55),
          ),
        ),
      ),
    );
  }
}

class AppImagePreview extends StatefulWidget {
  const AppImagePreview({
    super.key,
    required this.urls,
    this.initialIndex = 0,
    this.headers,
    this.providers,
    this.initialFile,
    this.initialProvider,
    this.sheetKey,
  }) : assert(providers == null || providers.length == urls.length);

  final List<String> urls;
  final int initialIndex;
  final Map<String, String>? headers;
  final List<ImageProvider<Object>>? providers;
  final File? initialFile;
  final ImageProvider<Object>? initialProvider;
  final Key? sheetKey;

  @override
  State<AppImagePreview> createState() => _AppImagePreviewState();
}

class _AppImagePreviewState extends State<AppImagePreview> {
  late var _index = widget.initialIndex.clamp(0, widget.urls.length - 1);

  @override
  Widget build(BuildContext context) {
    final urls = widget.urls;
    final hasMany = urls.length > 1;
    return SideSheetScaffold(
      key: widget.sheetKey,
      fadeBottom: false,
      title: FlappLocalizations.of(context).previewImage,
      actions: [
        if (hasMany)
          SideSheetHeaderButton(
            tooltip: FlappLocalizations.of(context).previousImage,
            onPressed: _index == 0 ? null : () => setState(() => _index--),
            icon: const GlyphIcon(Glyphs.chevronBack, size: 24),
          ),
        if (hasMany)
          SideSheetHeaderButton(
            tooltip: FlappLocalizations.of(context).nextImage,
            onPressed: _index == urls.length - 1
                ? null
                : () => setState(() => _index++),
            icon: const GlyphIcon(Glyphs.chevronForward, size: 24),
          ),
      ],
      body: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          SideSheetScaffold.headerHeight + 16,
          16,
          16 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          children: [
            Expanded(
              child: ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: LayoutBuilder(
                  builder: (context, constraints) => InteractiveViewer(
                    minScale: .8,
                    maxScale: 4,
                    boundaryMargin: const EdgeInsets.all(80),
                    child: SizedBox(
                      width: constraints.maxWidth,
                      height: constraints.maxHeight,
                      child: AppImage(
                        url: urls[_index],
                        provider:
                            widget.providers?[_index] ??
                            (_index == widget.initialIndex
                                ? widget.initialProvider
                                : null),
                        file: _index == widget.initialIndex
                            ? widget.initialFile
                            : null,
                        headers: widget.headers,
                        fit: BoxFit.contain,
                        resizeToLayout: false,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (hasMany) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 72,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: urls.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) => SizedBox(
                    width: 112,
                    height: 72,
                    child: AppImage(
                      url: urls[index],
                      provider:
                          widget.providers?[index] ??
                          (index == widget.initialIndex
                              ? widget.initialProvider
                              : null),
                      file: index == widget.initialIndex
                          ? widget.initialFile
                          : null,
                      headers: widget.headers,
                      borderRadius: AppRadius.md,
                      onTap: () => setState(() => _index = index),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> showImagePreview(
  BuildContext context, {
  required List<String> urls,
  int initialIndex = 0,
  Map<String, String>? headers,
  List<ImageProvider<Object>>? providers,
  File? initialFile,
  ImageProvider<Object>? initialProvider,
}) {
  if (providers != null && providers.length != urls.length) {
    throw ArgumentError.value(providers, 'providers', 'Must match URLs length');
  }
  if (urls.isEmpty) return Future.value();
  return showModalSideSheet<void>(
    context: context,
    builder: (_) => AppImagePreview(
      urls: urls,
      initialIndex: initialIndex,
      headers: headers,
      providers: providers,
      initialFile: initialFile,
      initialProvider: initialProvider,
    ),
  );
}
