import 'dart:io';

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flapp_ui/image.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import '../../core/settings_store.dart';
import 'cover_cache.dart';
import 'network_preferences.dart';

/// Resolves the selected cover source and retains the original image fallback.
class NetworkCoverImage extends StatefulWidget {
  const NetworkCoverImage({
    super.key,
    required this.settings,
    required this.appId,
    required this.url,
    this.width,
    this.height,
    this.fit,
    this.color,
    this.colorBlendMode,
    this.placeholder,
    this.errorBuilder,
    this.loadingBuilder,
    this.frameBuilder,
    this.alignment = Alignment.center,
    this.excludeFromSemantics = false,
    this.previewable = false,
    this.client,
  });
  final SettingsStore settings;
  final int appId;
  final String url;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final Color? color;
  final BlendMode? colorBlendMode;
  final Widget? placeholder;
  final ImageErrorWidgetBuilder? errorBuilder;
  final ImageLoadingBuilder? loadingBuilder;
  final ImageFrameBuilder? frameBuilder;
  final AlignmentGeometry alignment;
  final bool excludeFromSemantics;
  final bool previewable;
  final http.Client? client;

  @override
  State<NetworkCoverImage> createState() => _NetworkCoverImageState();
}

class _NetworkCoverImageState extends State<NetworkCoverImage> {
  late NetworkPreferences _preferences;
  late CoverCache _cache;
  late Future<List<String>> _urls;
  late Future<CachedCover?> _cover;
  List<String> _candidates = const [];
  String _source = '';

  @override
  void initState() {
    super.initState();
    _preferences = NetworkPreferences(widget.settings, client: widget.client);
    _cache = CoverCache(widget.settings, client: widget.client);
    widget.settings.addListener(_changed);
    _resolve(preferStored: true);
  }

  void _resolve({bool preferStored = false}) {
    _source = '${_preferences.coverSourceId}:${widget.settings.language}';
    final persisted =
        widget.url.isNotEmpty &&
        widget.url != NetworkPreferences.defaultCover(widget.appId);
    _urls = preferStored && persisted
        ? Future.value([widget.url])
        : _preferences.coverUrls(widget.appId, fallback: widget.url);
    _cover = _urls.then((urls) async {
      _candidates = urls;
      return _cache.first(urls);
    });
  }

  void _changed() {
    final source = '${_preferences.coverSourceId}:${widget.settings.language}';
    if (_source != source) setState(_resolve);
  }

  @override
  void didUpdateWidget(NetworkCoverImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings != widget.settings ||
        oldWidget.client != widget.client) {
      oldWidget.settings.removeListener(_changed);
      _preferences.dispose();
      _cache.dispose();
      _preferences = NetworkPreferences(widget.settings, client: widget.client);
      _cache = CoverCache(widget.settings, client: widget.client);
      widget.settings.addListener(_changed);
      _resolve(preferStored: true);
    } else if (oldWidget.appId != widget.appId || oldWidget.url != widget.url) {
      _resolve(preferStored: true);
    }
  }

  @override
  void dispose() {
    widget.settings.removeListener(_changed);
    _preferences.dispose();
    _cache.dispose();
    super.dispose();
  }

  Widget _image(List<String> urls, int index, {File? file}) => AppImage(
    url: urls[index],
    file: file,
    width: widget.width,
    height: widget.height,
    fit: widget.fit,
    color: widget.color,
    colorBlendMode: widget.colorBlendMode,
    alignment: widget.alignment,
    excludeFromSemantics: widget.excludeFromSemantics,
    previewable: widget.previewable,
    previewUrls: urls,
    previewIndex: index,
    placeholderGlyph: flapp.AppGlyphs.photos,
    placeholder: widget.placeholder,
    frameBuilder: widget.frameBuilder,
    loadingBuilder: widget.loadingBuilder,
    errorBuilder: (context, error, stack) => index + 1 < urls.length
        ? _image(urls, index + 1)
        : widget.errorBuilder?.call(context, error, stack) ??
              AppImagePlaceholder(
                glyph: flapp.AppGlyphs.photos,
                width: widget.width,
                height: widget.height,
                error: true,
              ),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<CachedCover?>(
    future: _cover,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return widget.placeholder ??
            AppImagePlaceholder(
              glyph: flapp.AppGlyphs.photos,
              width: widget.width,
              height: widget.height,
            );
      }
      final cached = snapshot.data;
      if (cached == null) {
        final urls = _candidates.isEmpty ? [widget.url] : _candidates;
        return _image(urls, 0);
      }
      final urls = _candidates.isEmpty ? [cached.url] : _candidates;
      final index = urls.indexOf(cached.url);
      return _image(urls, index < 0 ? 0 : index, file: cached.file);
    },
  );
}
