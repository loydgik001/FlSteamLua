part of 'multiplayer_page.dart';

enum _Frame { plain, halo, starlight }

class _RoomAppearance {
  _RoomAppearance();

  static const _key = 'multiplayerAppearance';
  _Scene background = _Scene.game;
  _Scene banner = _Scene.plain;
  _Frame frame = _Frame.halo;
  int? tint;

  factory _RoomAppearance.read(SettingsStore settings) {
    final data = settings.get<Map<String, dynamic>>(_key, const {});
    final style = _RoomAppearance();
    for (final scene in _Scene.values) {
      if (data['background'] == scene.name) style.background = scene;
      if (scene != _Scene.game && data['banner'] == scene.name) {
        style.banner = scene;
      }
    }
    for (final frame in _Frame.values) {
      if (data['frame'] == frame.name) style.frame = frame;
    }
    if (data['tint'] case final int color
        when color >= 0xff000000 && color <= 0xffffffff) {
      style.tint = color;
    }
    return style;
  }

  Future<void> save(SettingsStore settings) => settings.set(_key, {
    'background': background.name,
    'banner': banner.name,
    'frame': frame.name,
    'tint': tint,
  });

  Color accent(ui.ColorScheme colors) =>
      tint == null ? colors.primary : Color(tint!);
}

Future<void> _showAppearance(
  BuildContext context,
  MultiplayerService service,
) => ui.showModalSideSheet<void>(
  context: context,
  builder: (_) => _AppearanceSheet(service),
);

class _AppearanceSheet extends StatefulWidget {
  const _AppearanceSheet(this.service);
  final MultiplayerService service;
  @override
  State<_AppearanceSheet> createState() => _AppearanceSheetState();
}

class _AppearanceSheetState extends State<_AppearanceSheet> {
  MultiplayerService get service => widget.service;
  late _RoomAppearance draft = _RoomAppearance.read(service.settings);
  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await draft.save(service.settings);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) showAppError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _scenes(_Scene selected, ValueChanged<_Scene> select) {
    final colors = ui.Theme.of(context).colorScheme;
    return Row(
      spacing: 8,
      children: [
        for (final scene in [
          _Scene.orbit,
          _Scene.sunset,
          _Scene.peaks,
          _Scene.plain,
        ])
          Expanded(
            child: ui.PressSurface(
              fill: ui.SurfaceLevel.card.colorOf(colors),
              shape: ui.AppShape.md,
              clipsChild: true,
              selected: selected == scene,
              onPressed: () => select(scene),
              child: Column(
                children: [
                  SizedBox(
                    height: 48,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (scene == _Scene.plain)
                          const Center(
                            child: ui.GlyphIcon(
                              flapp.AppGlyphs.block,
                              size: 20,
                            ),
                          )
                        else
                          _Scenery(scene),
                        if (scene == selected)
                          const Positioned(
                            top: 5,
                            left: 5,
                            child: ui.SelectionBadge(size: 19),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 7,
                      horizontal: 3,
                    ),
                    child: ui.TooltipLabel(
                      scene.label(context.l10n),
                      maxLines: 1,
                      style: ui.AppTextStyle.footnote
                          .of(context, emphasized: selected == scene)
                          .copyWith(
                            color: selected == scene
                                ? colors.primary
                                : colors.onSurface,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _gameArt() {
    final text = context.l10n;
    final game = service.phase == RoomPhase.idle ? null : service.game;
    return ui.generateGroup([
      ui.DecorationListItem(
        leading: game == null
            ? const ui.GlyphIcon(flapp.AppGlyphs.photos)
            : ClipRSuperellipse(
                borderRadius: ui.AppRadius.sm,
                child: SizedBox(
                  width: 64,
                  height: 42,
                  child: _GamePoster(service: service, game: game),
                ),
              ),
        title: Text(text.mpGameArt),
        subtitle: Text(game?.name ?? text.mpGameArtHint),
        trailing: draft.background == _Scene.game
            ? const ui.SelectionCheck()
            : null,
        onPressed: () => setState(() => draft.background = _Scene.game),
      ),
    ]);
  }

  Widget _preview() {
    final member = service.members
        .where((m) => m['isSelf'] == true)
        .firstOrNull;
    final text = context.l10n;
    if (member == null && service.plugin?.account != null) {
      final player = _PlayerDisplay(context, service, service.playerDraft);
      return _MemberPlate(
        name: player.name,
        subtitle: player.status,
        avatar: player.avatar(),
        appearance: draft,
      );
    }
    final name = member?['name'] as String? ?? text.mpSelf;
    return _MemberPlate(
      name: name,
      subtitle: member == null ? text.mpNameplate : _memberRole(text, member),
      avatar: member == null
          ? _PlayerAvatar(name: name)
          : _memberAvatar(service, member),
      appearance: draft,
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = context.l10n;
    final colors = ui.Theme.of(context).colorScheme;
    final custom = service.settings.themeColors;
    return flapp.SideSheetScaffold(
      title: text.mpAppearance,
      isLoading: _saving,
      fadeBottom: false,
      actions: [
        flapp.SideSheetHeaderButton(
          tooltip: text.reset,
          icon: const ui.GlyphIcon(flapp.AppGlyphs.reset),
          onPressed: _saving
              ? null
              : () => setState(() => draft = _RoomAppearance()),
        ),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: AbsorbPointer(
              absorbing: _saving,
              child: flapp.FadeEdge(
                side: flapp.FadeEdgeSide.bottom,
                child: ListView(
                  padding: _sheetPadding,
                  children: [
                    ui.ListHeader(title: text.mpRoomBackground, atTop: true),
                    _gameArt(),
                    const SizedBox(height: 10),
                    _scenes(
                      draft.background,
                      (scene) => setState(() => draft.background = scene),
                    ),
                    ui.ListHeader(title: text.mpNameplate),
                    _scenes(
                      draft.banner,
                      (scene) => setState(() => draft.banner = scene),
                    ),
                    ui.ListHeader(title: text.mpFrame),
                    ui.SegmentedControl<_Frame>(
                      value: draft.frame,
                      segments: [
                        (_Frame.plain, text.none),
                        (_Frame.halo, text.mpRing),
                        (_Frame.starlight, text.mpStarlight),
                      ],
                      onChanged: (value) => setState(() => draft.frame = value),
                    ),
                    ui.ListHeader(title: text.mpNameColor),
                    ThemeColorSwatches(
                      colors: {
                        ...(custom.isEmpty ? defaultThemeColors : custom),
                        ?draft.tint,
                      }.toList(),
                      selected: draft.tint,
                      systemColor: colors.primary,
                      onSelect: (value) => setState(() => draft.tint = value),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ListenableBuilder(
              listenable: service,
              builder: (_, _) => _preview(),
            ),
          ),
          ui.ListFooter(text: text.mpLocalAppearance, last: true),
          _SaveBar(onSave: _saving ? null : _save),
        ],
      ),
    );
  }
}
