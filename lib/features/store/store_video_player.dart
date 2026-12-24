import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:video_view/video_view.dart';

import '../../l10n/localization.dart';
import 'store_models.dart';

Future<void> playStoreTrailer(
  BuildContext context,
  List<StoreMovie> movies,
  int index,
) => ui.showFloatingDialog<void>(
  context: context,
  child: _TrailerPlayer(movies: movies, initialIndex: index),
);

class _TrailerPlayer extends StatefulWidget {
  const _TrailerPlayer({required this.movies, required this.initialIndex});

  final List<StoreMovie> movies;
  final int initialIndex;

  @override
  State<_TrailerPlayer> createState() => _TrailerPlayerState();
}

class _TrailerPlayerState extends State<_TrailerPlayer> {
  late int _index = widget.initialIndex;
  StoreMovie get _movie => widget.movies[_index];
  late final VideoController _player = VideoController(
    source: _movie.url.toString(),
    autoPlay: true,
  );
  late final AppLifecycleListener _lifecycle;
  double? _seeking;
  double _previousVolume = 1;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: _player.pause);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!TickerMode.valuesOf(context).enabled) _player.pause();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _player.dispose();
    super.dispose();
  }

  void _open(int index) {
    setState(() {
      _index = index;
      _seeking = null;
      _player.setAutoPlay(true);
      _player.open(_movie.url.toString());
    });
  }

  bool get _playing =>
      _player.playbackState.value == VideoControllerPlaybackState.playing;

  void _toggle() {
    if (_playing) {
      _player.pause();
    } else {
      _player.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): _toggle,
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.pop(context),
      },
      child: Focus(
        autofocus: true,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1400),
              child: ui.Surface(
                color: ui.SurfaceLevel.card.colorOf(
                  ui.Theme.of(context).colorScheme,
                ),
                shape: ui.AppShape.lg,
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 10, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _movie.name.isEmpty
                                  ? l10n.storeTrailer
                                  : _movie.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ui.AppTextStyle.headline.of(context),
                            ),
                          ),
                          if (widget.movies.length > 1) ...[
                            ui.IconButton(
                              tooltip: l10n.storeMediaPrevious,
                              icon: const ui.GlyphIcon(
                                flapp.AppGlyphs.chevronBack,
                              ),
                              onPressed: _index == 0
                                  ? null
                                  : () => _open(_index - 1),
                            ),
                            ui.IconButton(
                              tooltip: l10n.storeMediaNext,
                              icon: const ui.GlyphIcon(
                                flapp.AppGlyphs.chevronForward,
                              ),
                              onPressed: _index == widget.movies.length - 1
                                  ? null
                                  : () => _open(_index + 1),
                            ),
                          ],
                          ui.IconButton(
                            tooltip: l10n.close,
                            onPressed: () => Navigator.pop(context),
                            icon: const ui.GlyphIcon(flapp.AppGlyphs.close),
                          ),
                        ],
                      ),
                    ),
                    Flexible(
                      child: ColoredBox(
                        color: ui.Colors.black,
                        child: SizedBox(
                          width: double.infinity,
                          child: AspectRatio(
                            aspectRatio: 16 / 9,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                VideoView(controller: _player),
                                _videoOverlay(context),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    _controls(context),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _videoOverlay(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      _player.loading,
      _player.error,
      _player.playbackState,
    ]),
    builder: (context, _) {
      if (_player.error.value != null) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              Text(
                context.l10n.storeVideoFailed,
                style: ui.AppTextStyle.body
                    .of(context)
                    .copyWith(color: ui.Colors.white),
              ),
              ui.FilledButton.icon(
                onPressed: () => _open(_index),
                icon: const ui.GlyphIcon(flapp.AppGlyphs.refresh),
                label: Text(context.l10n.retry),
              ),
            ],
          ),
        );
      }
      if (_player.loading.value) {
        return const Center(
          child: ui.ActivityIndicator(color: ui.Colors.white),
        );
      }
      return Semantics(
        button: true,
        label: _playing
            ? context.l10n.storePauseTrailer
            : context.l10n.storePlayTrailer,
        child: ui.PressRegion(
          onTap: _toggle,
          child: Center(
            child: _playing
                ? null
                : ui.GlyphIcon(
                    flapp.AppGlyphs.playPause(0),
                    size: 52,
                    fill: 1,
                    color: ui.Colors.white,
                  ),
          ),
        ),
      );
    },
  );

  Widget _controls(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 6, 20, 6),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final l10n = context.l10n;
        return Row(
          spacing: 10,
          children: [
            ValueListenableBuilder(
              valueListenable: _player.playbackState,
              builder: (context, state, _) => ui.IconButton(
                onPressed: state == VideoControllerPlaybackState.closed
                    ? null
                    : _toggle,
                tooltip: _playing
                    ? l10n.storePauseTrailer
                    : l10n.storePlayTrailer,
                icon: ui.GlyphIcon(
                  flapp.AppGlyphs.playPause(_playing ? 1 : 0),
                  fill: 1,
                ),
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: Listenable.merge([
                  _player.position,
                  _player.mediaInfo,
                ]),
                builder: (context, _) {
                  final duration = _player.mediaInfo.value?.duration ?? 0;
                  final position = _seeking?.round() ?? _player.position.value;
                  return Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: Semantics(
                          label: l10n.storeVideoProgress,
                          child: ui.Slider(
                            value: position.toDouble(),
                            max: duration.toDouble(),
                            label: _time(position),
                            onChanged: duration == 0
                                ? null
                                : (value) => setState(() => _seeking = value),
                            onChangeEnd: (value) {
                              _player.seekTo(value.round());
                              setState(() => _seeking = null);
                            },
                          ),
                        ),
                      ),
                      Text(
                        '${_time(position)} / ${_time(duration)}',
                        style: ui.AppTextStyle.footnote.of(context).toTabular,
                      ),
                    ],
                  );
                },
              ),
            ),
            ValueListenableBuilder(
              valueListenable: _player.volume,
              builder: (_, volume, _) => ui.IconButton(
                tooltip: volume == 0
                    ? l10n.storeUnmuteVideo
                    : l10n.storeMuteVideo,
                icon: ui.GlyphIcon(
                  volume == 0 ? flapp.AppGlyphs.muted : flapp.AppGlyphs.volume,
                  size: 20,
                ),
                onPressed: () {
                  if (volume > 0) _previousVolume = volume;
                  _player.setVolume(volume == 0 ? _previousVolume : 0);
                },
              ),
            ),
            if (constraints.maxWidth > 480)
              SizedBox(
                width: 90,
                child: ValueListenableBuilder(
                  valueListenable: _player.volume,
                  builder: (_, volume, _) => Semantics(
                    label: l10n.storeVideoVolume,
                    child: ui.Slider(
                      value: volume,
                      onChanged: _player.setVolume,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );

  static String _time(int milliseconds) {
    final seconds = milliseconds ~/ 1000;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }
}
