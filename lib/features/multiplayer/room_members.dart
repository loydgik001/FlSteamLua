part of 'multiplayer_page.dart';

enum _MemberAction { details, kick, ban }

bool _canRemove(MultiplayerService service, JsonObject member) =>
    service.canModerate && member['host'] != true && member['isSelf'] != true;

String _memberRole(AppLocalizations text, JsonObject member) => [
  if (member['host'] == true) text.mpOwner else text.mpGuest,
  if (member['isSelf'] == true) text.mpSelf,
  if (member['anonymous'] == true) text.mpAnonymous,
].join(' · ');

String _linkRoute(AppLocalizations text, LinkRoute? route) => switch (route) {
  LinkRoute.direct => text.mpLinkDirect,
  LinkRoute.relay => text.mpLinkRelay,
  LinkRoute.viaHost => text.mpLinkViaHost,
  null => text.mpLinkUnknown,
};

String? _probeReading(
  AppLocalizations text,
  MemberProbe? probe, {
  bool compact = false,
}) => switch (probe) {
  MemberProbe(pending: true) => text.mpProbing,
  MemberProbe(timedOut: true) => text.mpProbeTimeout,
  MemberProbe(ms: final ms?) =>
    compact ? text.mpProbeMs(ms) : text.mpLinkMs(ms),
  _ => null,
};

_PlayerAvatar _memberAvatar(MultiplayerService service, JsonObject member) =>
    _PlayerAvatar(
      name: member['name'] as String,
      rgba: service.core?.avatars == true
          ? service.avatars[member['id']]
          : null,
    );

class _MemberPlate extends StatelessWidget {
  const _MemberPlate({
    required this.name,
    required this.subtitle,
    required this.avatar,
    this.connection = const [],
    this.appearance,
    this.onPressed,
  });
  final String name;
  final String subtitle;
  final Widget avatar;
  final List<String> connection;
  final _RoomAppearance? appearance;
  final VoidCallback? onPressed;

  Widget _face(Color accent, Color surface) {
    final frame = appearance?.frame ?? _Frame.plain;
    return SizedBox.square(
      dimension: 46,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (frame != _Frame.plain)
            DecoratedBox(
              decoration: ShapeDecoration(
                shape: ui.AppShape.circle,
                gradient: SweepGradient(
                  colors: [accent, Color.lerp(accent, surface, .56)!, accent],
                ),
              ),
              child: const SizedBox.square(dimension: 44),
            ),
          DecoratedBox(
            decoration: ShapeDecoration(
              color: surface,
              shape: ui.AppShape.circle,
            ),
            child: Padding(padding: const EdgeInsets.all(2), child: avatar),
          ),
          if (frame == _Frame.starlight)
            Positioned(
              bottom: 0,
              right: 0,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: surface,
                  shape: ui.AppShape.circle,
                ),
                child: ui.GlyphIcon(
                  flapp.AppGlyphs.sparkle,
                  fill: 1,
                  size: 18,
                  color: accent,
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = ui.Theme.of(context).colorScheme;
    final fill = ui.SurfaceScope.of(context).next.colorOf(colors);
    final accent = appearance?.accent(colors) ?? colors.onSurface;
    final nameColor = appearance == null
        ? colors.onSurface
        : ui.ColorExtension(accent).shiftTone(
            (colors.brightness == Brightness.dark ? 82 : 36) -
                ui.ColorExtension(accent).tone,
          );
    final scene = appearance?.banner ?? _Scene.plain;
    return ui.PressSurface(
      shape: ui.AppShape.md,
      fill: fill,
      clipsChild: true,
      inert: onPressed == null,
      onPressed: onPressed,
      child: Stack(
        children: [
          if (scene != _Scene.plain) Positioned.fill(child: _Scenery(scene)),
          if (scene != _Scene.plain)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    stops: const [0, .42, .75, 1],
                    colors: [
                      fill,
                      fill.withValues(alpha: .95),
                      fill.withValues(alpha: .18),
                      fill.withValues(alpha: .04),
                    ],
                  ),
                ),
              ),
            ),
          ui.ListRow(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            minHeight: 68,
            horizontalTitleGap: 12,
            leading: _face(accent, fill),
            title: ui.TooltipLabel(
              name,
              maxLines: 1,
              style: ui.AppTextStyle.headline
                  .of(context)
                  .copyWith(color: nameColor),
            ),
            subtitle: Wrap(
              spacing: 8,
              children: [
                ui.TooltipLabel(subtitle),
                for (final label in connection) ui.TooltipLabel(label),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoomMember extends StatelessWidget {
  const _RoomMember({
    required this.service,
    required this.member,
    required this.appearance,
  });
  final _RoomAppearance appearance;
  final MultiplayerService service;
  final JsonObject member;

  @override
  Widget build(BuildContext context) {
    final text = context.l10n;
    final id = member['id'] as String;
    final self = member['isSelf'] == true;
    final link = service.links[id];
    final probe = service.probeFor(id);
    void open(_MemberAction action) {
      AppDialogs.show<void>(
        context,
        _MemberDialog(
          service: service,
          id: id,
          room: service.started,
          action: action,
        ),
      );
    }

    return ui.ContextMenuRegion(
      menuItems: [
        ui.PopupMenuItem(
          glyph: flapp.AppGlyphs.account,
          label: text.mpMemberDetails,
          onPressed: () => open(_MemberAction.details),
        ),
        if (probe != null)
          ui.PopupMenuItem(
            glyph: flapp.AppGlyphs.speed,
            label: probe.pending ? text.mpProbing : text.mpProbe,
            onPressed: service.canProbe(id) ? () => service.probe(id) : null,
          ),
        if (_canRemove(service, member)) ...[
          ui.PopupMenuItem(
            glyph: flapp.AppGlyphs.removeCircle,
            label: text.mpKick,
            onPressed: () => open(_MemberAction.kick),
          ),
          ui.PopupMenuItem(
            glyph: flapp.AppGlyphs.block,
            label: text.mpBan,
            danger: true,
            onPressed: () => open(_MemberAction.ban),
          ),
        ],
      ],
      child: _MemberPlate(
        name: member['name'] as String,
        avatar: _memberAvatar(service, member),
        appearance: self ? appearance : null,
        subtitle: _memberRole(text, member),
        connection: [
          if (!self) ...[
            _linkRoute(text, link?.route),
            if (link?.ping case final ms?) text.mpPingMs(ms),
            ?_probeReading(text, probe, compact: true),
          ],
        ],
        onPressed: () => open(_MemberAction.details),
      ),
    );
  }
}

class _MemberDialog extends StatefulWidget {
  const _MemberDialog({
    required this.service,
    required this.id,
    required this.room,
    required this.action,
  });
  final MultiplayerService service;
  final String id;
  final DateTime? room;
  final _MemberAction action;

  @override
  State<_MemberDialog> createState() => _MemberDialogState();
}

class _MemberDialogState extends State<_MemberDialog> {
  MultiplayerService get service => widget.service;
  late _MemberAction _action = widget.action;

  Future<void> _openProfile(String url) async {
    try {
      if (await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } on Exception {
      // Both launch failure paths use the application's browser error.
    }
    if (mounted) showAppError(context, context.l10n.sourceBrowserOpenFailed);
  }

  Future<void> _copyId() async {
    await Clipboard.setData(ClipboardData(text: widget.id));
    if (mounted) showAppSuccess(context, context.l10n.mpCopied);
  }

  Widget _details(JsonObject member) {
    final text = context.l10n;
    final self = member['isSelf'] == true;
    final link = self ? null : service.links[widget.id];
    final probe = service.probeFor(widget.id);
    final fields = [
      if (member['version'] case final String version)
        (text.mpPluginVersion, version),
      if (!self) (text.mpLinkRoute, _linkRoute(text, link?.route)),
      if (probe != null)
        (text.mpEndToEnd, _probeReading(text, probe) ?? text.mpNoPing),
      if (link?.ping case final ms?) (text.mpLinkPing, text.mpLinkMs(ms)),
      if (link?.localQuality case final quality?)
        (text.mpLinkLocal, text.mpLinkQuality(quality)),
      if (link?.remoteQuality case final quality?)
        (text.mpLinkRemote, text.mpLinkQuality(quality)),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        ListenableBuilder(
          listenable: service.settings,
          builder: (_, _) => _MemberPlate(
            name: member['name'] as String,
            subtitle: _memberRole(text, member),
            avatar: _memberAvatar(service, member),
            connection: [
              if (member['canChat'] case final bool canChat)
                canChat && service.room.chat
                    ? text.mpMemberCanChat
                    : text.mpMemberNoChat,
            ],
            appearance: self ? _RoomAppearance.read(service.settings) : null,
          ),
        ),
        if (self)
          Align(
            alignment: Alignment.centerLeft,
            child: ui.TextButton.icon(
              icon: const ui.GlyphIcon(flapp.AppGlyphs.palette, size: 18),
              label: Text(text.mpAppearance),
              onPressed: () => _showAppearance(context, service),
            ),
          ),
        if (member['anonymous'] != true)
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      text.mpMemberId,
                      style: ui.AppTextStyle.footnote.of(context),
                    ),
                    ui.SelectableText(widget.id),
                  ],
                ),
              ),
              ui.IconButton(
                tooltip: text.mpCopy,
                icon: const ui.GlyphIcon(flapp.AppGlyphs.copy, size: 18),
                onPressed: _copyId,
              ),
            ],
          ),
        for (final (label, value) in fields)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 10,
            children: [
              Text(label),
              Text(value, style: ui.AppTextStyle.emphasis),
            ],
          ),
        if (member['profileUrl'] case final String url)
          Align(
            alignment: Alignment.centerLeft,
            child: ui.TextButton.icon(
              icon: const ui.GlyphIcon(flapp.AppGlyphs.link, size: 18),
              label: Text(text.mpOpenProfile),
              onPressed: () => _openProfile(url),
            ),
          ),
        if (_canRemove(service, member))
          Wrap(
            spacing: 8,
            children: [
              ui.TextButton(
                onPressed: () => setState(() => _action = _MemberAction.kick),
                child: Text(text.mpKick),
              ),
              ui.TextButton(
                onPressed: () => setState(() => _action = _MemberAction.ban),
                child: Text(
                  text.mpBan,
                  style: TextStyle(
                    color: ui.Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) {
      final text = context.l10n;
      final member = service.members
          .where((m) => m['id'] == widget.id)
          .firstOrNull;
      final present =
          member != null &&
          service.started == widget.room &&
          service.phase == RoomPhase.active;
      final confirm =
          present &&
          _action != _MemberAction.details &&
          _canRemove(service, member);
      final ban = _action == _MemberAction.ban;
      final action = ban ? text.mpBan : text.mpKick;
      return ui.AlertDialog(
        title: confirm ? action : text.mpMemberDetails,
        destructive: confirm,
        actions: [
          if (present && !confirm && service.probeFor(widget.id) != null)
            ui.TextButton(
              onPressed: service.canProbe(widget.id)
                  ? () => service.probe(widget.id)
                  : null,
              child: Text(text.mpProbe),
            ),
          ui.TextButton(
            onPressed: () {
              if (confirm && widget.action == _MemberAction.details) {
                setState(() => _action = _MemberAction.details);
              } else {
                Navigator.pop(context);
              }
            },
            child: Text(confirm ? text.cancel : text.done),
          ),
          if (confirm)
            ui.TextButton(
              onPressed: () {
                service.removeMember(widget.id, ban: ban);
                Navigator.pop(context);
              },
              child: Text(action),
            ),
        ],
        child: !present
            ? Text(text.mpMemberGone)
            : !confirm
            ? _details(member)
            : Text(
                ban
                    ? text.mpConfirmBan(member['name'] as String)
                    : text.mpConfirmKick(member['name'] as String),
              ),
      );
    },
  );
}

class _BanList extends StatelessWidget {
  const _BanList(this.service);
  final MultiplayerService service;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) {
      final text = context.l10n;
      final items = service.banned;
      return flapp.SideSheetScaffold(
        title: text.mpBanList,
        body: ui.NullStatusSwitcher(
          isLoading: false,
          isEmpty: !service.canModerate || items.isEmpty,
          nullStatus: ui.NullStatus(
            label: service.canModerate
                ? text.mpBanListEmpty
                : text.mpDisconnected,
            illustration: flapp.AppIllustration.data,
          ),
          child: ListView.builder(
            padding: _sheetPadding,
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final id = item['id'] as String;
              return ui.ItemPositionProvider(
                key: ValueKey(id),
                position: ui.ItemPosition.get(index, items.length),
                child: ui.DecorationListItem(
                  title: Text(item['name'] as String),
                  trailing: ui.TextButton(
                    onPressed: () => service.unban(id),
                    child: Text(text.mpUnban),
                  ),
                ),
              );
            },
          ),
        ),
      );
    },
  );
}
