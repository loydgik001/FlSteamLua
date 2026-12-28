part of 'multiplayer_page.dart';

class _RoomBrowser extends StatefulWidget {
  const _RoomBrowser({required this.service, this.previous});
  final MultiplayerService service;
  final JsonObject? previous;
  @override
  State<_RoomBrowser> createState() => _RoomBrowserState();
}

class _RoomBrowserState extends State<_RoomBrowser> {
  MultiplayerService get service => widget.service;
  AppLocalizations get text => context.l10n;
  late String _query = widget.previous?['owner'] as String? ?? '';
  late final _search = flapp.AppBarSearchState(
    query: _query.isEmpty ? null : _query,
    onSearch: (value) => setState(() => _query = value),
  );
  bool _friendsOnly = false;
  bool _hideLocked = false;
  bool _hideFull = false;
  bool _entering = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) service.browse();
    });
  }

  @override
  void dispose() {
    service.cancelBrowse();
    super.dispose();
  }

  Future<void> _join([JsonObject? room]) async {
    final service = widget.service;
    if (_entering || service.phase != RoomPhase.idle) return;
    final route = ModalRoute.of(context)!;
    _entering = true;
    try {
      service.cancelBrowse();
      final mode = service.plugin!.networkMode;
      if (mode != null && room?['mode'] is String) {
        service.update(mode.key, room!['mode'] as String);
      }
      service.update(
        service.plugin!.inviteKey!,
        room?['code'] as String? ?? '',
      );
      final additionalFields = service.visibleFields.any(
        (field) =>
            field.room &&
            field.purpose != 'invite_code' &&
            field.purpose != 'room_password',
      );
      final bool submitted;
      if (room != null && room['locked'] != true && !additionalFields) {
        final ready = await _preparePlayer(context, service);
        if (!mounted || !ready) return;
        service.start();
        submitted = true;
      } else {
        final confirmed = await ui.showModalSideSheet<bool>(
          context: context,
          builder: (_) => _Setup(service: service, listing: room),
        );
        submitted = confirmed == true;
      }
      if (!mounted || !route.isActive) return;
      if (submitted || !service.canBrowse) {
        Navigator.of(context).removeRoute(route);
      } else {
        for (final field in service.visibleFields.where(
          (f) => f.room && f.kind == FieldKind.secret,
        )) {
          service.update(field.key, '');
        }
        if (service.rooms.isEmpty) service.browse();
      }
    } finally {
      _entering = false;
    }
  }

  Future<void> _settings() async {
    service.cancelBrowse();
    await _showSettings(context, service);
    if (!mounted) return;
    if (!service.canBrowse) {
      await _join();
    } else if (service.rooms.isEmpty) {
      service.browse();
    }
  }

  Widget _filter() => ui.PopupAnchor(
    targetBuilder: (open) => ui.IconButton(
      tooltip: text.filter,
      icon: const ui.GlyphIcon(flapp.AppGlyphs.filter),
      onPressed: open,
    ),
    popupBuilder: (_) => ui.PopupMenu(
      items: [
        ui.PopupMenuItem(
          label: text.mpHideLocked,
          checked: _hideLocked,
          onPressed: () => setState(() => _hideLocked = !_hideLocked),
        ),
        ui.PopupMenuItem(
          label: text.mpHideFull,
          checked: _hideFull,
          onPressed: () => setState(() => _hideFull = !_hideFull),
        ),
      ],
    ),
  );

  Widget _room(JsonObject room) {
    final mode = service.plugin!.networkMode?.choices[room['mode']];
    final full = room['count'] == room['limit'];
    final locked = room['locked'] == true;
    final enter = full || service.locked ? null : () => _join(room);
    return ui.DecorationListItem(
      leading: ui.GlyphIcon(
        locked ? flapp.AppGlyphs.lock : flapp.AppGlyphs.profiles,
      ),
      title: Text(
        room['name'] as String,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        [
          room['host'],
          if (mode != null) _label(context, mode),
          if (locked) text.mpLocked,
        ].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      onPressed: enter,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          Text(
            [room['count'], room['limit']].join('/'),
            style: ui.AppTextStyle.subheadline.of(context),
          ),
          ui.TextButton(
            onPressed: enter,
            child: Text(full ? text.mpFull : text.mpJoin),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) {
      final search = _query.trim().toLowerCase();
      final rooms = service.rooms
          .where(
            (room) =>
                (!_friendsOnly || room['friend'] == true) &&
                (!_hideFull || room['count'] != room['limit']) &&
                (!_hideLocked || room['locked'] != true) &&
                [
                  room['name'],
                  room['host'],
                ].join(' ').toLowerCase().contains(search),
          )
          .toList();
      return flapp.AppScaffold(
        title: text.mpBrowse,
        isLoading: service.browsing,
        searchState: _search,
        searchHint: text.mpRoomSearch,
        actions: [
          flapp.DashboardIconButton(
            glyph: flapp.AppGlyphs.refresh,
            tooltip: text.refresh,
            onPressed: service.locked ? null : service.browse,
          ),
          flapp.DashboardIconButton(
            glyph: flapp.AppGlyphs.settings,
            tooltip: text.mpPluginSettings,
            onPressed: _settings,
          ),
        ],
        trailingAction: ui.FilledButton.icon(
          key: const ValueKey('mp-direct'),
          icon: const ui.GlyphIcon(flapp.AppGlyphs.link),
          label: Text(text.mpJoinCode),
          onPressed: () => _join(),
        ),
        body: ListView(
          padding: _pagePadding(context),
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1040),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 10,
                          children: [
                            MultiplayerPluginIcon(
                              plugin: service.plugin!,
                              size: 30,
                            ),
                            Flexible(
                              child: Text(
                                _label(context, service.plugin!.name),
                                style: ui.AppTextStyle.headline.of(context),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 10,
                          children: [
                            Flexible(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 320,
                                ),
                                child: ui.SegmentedControl<bool>(
                                  segments: [
                                    (false, text.mpPublicRooms),
                                    (true, text.mpFriendsRooms),
                                  ],
                                  value: _friendsOnly,
                                  onChanged: (v) =>
                                      setState(() => _friendsOnly = v),
                                ),
                              ),
                            ),
                            _filter(),
                          ],
                        ),
                      ],
                    ),
                    if (rooms.isNotEmpty)
                      ui.generateGroup([for (final room in rooms) _room(room)])
                    else if (!service.browsing)
                      ui.NullStatus(
                        scrollable: false,
                        label: service.rooms.isEmpty
                            ? text.mpEmptyLobby
                            : text.mpNoMatches,
                        illustration: flapp.AppIllustration.data,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
