part of 'multiplayer_page.dart';

class MultiplayerRoomPage extends _MultiplayerScreen {
  const MultiplayerRoomPage({
    super.key,
    required super.service,
    super.navigation,
  });

  @override
  State<MultiplayerRoomPage> createState() => _MultiplayerRoomPageState();
}

class _MultiplayerRoomPageState
    extends _MultiplayerScreenState<MultiplayerRoomPage> {
  final _sheets = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    _navigation._roomNavigator = _sheets;
  }

  @override
  void dispose() {
    if (_navigation._roomNavigator == _sheets) {
      _navigation._roomNavigator = null;
    }
    super.dispose();
  }

  // Room sheets and dialogs must leave with the room even when another page
  // is covering it on the tab's navigator.
  @override
  Widget build(BuildContext context) => NavigatorPopHandler<void>(
    onPopWithResult: (_) => _sheets.currentState?.maybePop(),
    child: Navigator(
      key: _sheets,
      onGenerateRoute: (_) => ui.HomeRoute<void>(builder: _room),
    ),
  );

  Widget _room(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([service, service.settings]),
    builder: (context, _) => flapp.AppScaffold(
      transparentAppBar: true,
      backAction: _route.impliesAppBarDismissal
          ? () => _route.navigator!.maybePop()
          : null,
      title: service.roomName ?? service.game?.name ?? text.mpTitle,
      isLoading:
          service.loading ||
          service.saving ||
          service.phase == RoomPhase.starting,
      actions: [
        flapp.DashboardIconButton(
          glyph: flapp.AppGlyphs.palette,
          tooltip: text.mpAppearance,
          onPressed: () => _showAppearance(context, service),
        ),
        flapp.DashboardIconButton(
          glyph: flapp.AppGlyphs.puzzle,
          tooltip: text.mpPluginSettings,
          onPressed: () => _showSettings(context, service),
        ),
        flapp.DashboardIconButton(
          glyph: flapp.AppGlyphs.settings,
          tooltip: text.mpCoreSettings,
          onPressed: service.core == null
              ? null
              : () => _coreSettings(context, service),
        ),
      ],
      body: _Lobby(
        service: service,
        appearance: _RoomAppearance.read(service.settings),
      ),
    ),
  );
}

class _Lobby extends StatefulWidget {
  const _Lobby({required this.service, required this.appearance});
  final _RoomAppearance appearance;
  final MultiplayerService service;
  @override
  State<_Lobby> createState() => _LobbyState();
}

enum _RoomAnchor { method, status, exit }

enum _RoomPanel { members, chat, ports }

class _LobbyState extends State<_Lobby> with SingleTickerProviderStateMixin {
  static const _dividerExtent = 18.0;

  MultiplayerService get service => widget.service;
  AppLocalizations get text => context.l10n;
  late bool _entered =
      service.phase == RoomPhase.active || service.started != null;
  bool _animateEntry = false;
  late final _arrival = AnimationController(
    vsync: this,
    duration: ui.commonDuration * 2,
    value: _entered ? 1 : 0,
  );
  late final _details = _arrival.drive(
    CurveTween(curve: const Interval(.5, .86, curve: Curves.easeOutCubic)),
  );
  late final _content = _arrival.drive(
    CurveTween(curve: const Interval(.55, 1, curve: Curves.easeOutCubic)),
  );
  bool _showCode = false;
  _RoomPanel _selectedPanel = _RoomPanel.chat;
  double? _memberWidth;
  double? _portHeight;
  final _message = TextEditingController();
  late final _focus = FocusNode()..addListener(_onComposerFocus);

  void _onComposerFocus() {
    if (_focus.hasFocus) _selectedPanel = _RoomPanel.chat;
  }

  @override
  void didUpdateWidget(_Lobby oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_entered && service.phase == RoomPhase.active) {
      _animateEntry =
          !MediaQuery.disableAnimationsOf(context) &&
          TickerMode.valuesOf(context).enabled;
      if (_animateEntry) {
        _arrival.forward(from: 0);
      } else {
        _arrival.value = 1;
      }
      _entered = true;
    }
  }

  @override
  void dispose() {
    _arrival.dispose();
    _message.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _copy(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) showAppSuccess(context, text.mpCopied);
  }

  Widget _copyRow(String title, String value, {bool secret = false}) {
    final colors = ui.Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Text(
          title,
          style: ui.AppTextStyle.subheadline
              .of(context)
              .copyWith(color: colors.onSurfaceVariant),
        ),
        Flexible(
          child: Text(
            secret && !_showCode ? '••••••••••' : value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ui.AppTextStyle.callout
                .of(context, emphasized: true)
                .copyWith(
                  color: colors.onSurface,
                  letterSpacing: secret ? 1 : null,
                ),
          ),
        ),
        if (secret)
          ui.IconButton(
            tooltip: _showCode ? text.mpHideCode : text.mpShowCode,
            icon: ui.GlyphIcon(
              _showCode ? flapp.AppGlyphs.eyeOff : flapp.AppGlyphs.eye,
              size: 18,
            ),
            onPressed: () => setState(() => _showCode = !_showCode),
          ),
        ui.IconButton(
          tooltip: text.mpCopy,
          icon: const ui.GlyphIcon(flapp.AppGlyphs.copy, size: 18),
          onPressed: () => _copy(value),
        ),
      ],
    );
  }

  void _friends() {
    service.listFriends();
    ui.showModalSideSheet<void>(
      context: context,
      builder: (_) => _FriendsSheet(service),
    );
  }

  void _send() {
    final message = _message.text.trim();
    if (message.isEmpty) return;
    if (utf8.encode(message).length > 1024 ||
        RegExp(r'[\x00-\x1f\x7f-\x9f]').hasMatch(message)) {
      showAppError(context, text.mpLongMessage);
      return;
    }
    service.sendMessage(message);
    _message.clear();
    _focus.requestFocus();
  }

  Widget _composer(double scale) {
    final height = (ui.AppTextStyle.body.leading * scale + 16).clamp(
      ui.TonalButtonSize.bar.button,
      double.infinity,
    );
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Expanded(
            child: ui.FilledInputTheme(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              child: ui.TextField(
                controller: _message,
                focusNode: _focus,
                textInputAction: TextInputAction.send,
                textAlignVertical: TextAlignVertical.center,
                decoration: ui.InputDecoration(
                  hintText: text.mpMessage,
                  hintMaxLines: 1,
                ),
                onEditingComplete: _message.clearComposing,
                onSubmitted: (_) => _send(),
              ),
            ),
          ),
          TextFieldTapRegion(
            child: ui.FilledButton.icon(
              onPressed: _send,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.send, size: 18),
              label: Text(text.mpSend),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chat(double scale, {bool compact = false}) {
    final messages = service.messages;
    final colors = ui.Theme.of(context).colorScheme;
    return ui.Card(
      inert: true,
      padding: const EdgeInsets.all(18),
      shape: ui.AppShape.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (!compact)
            Text(text.mpChat, style: ui.AppTextStyle.headline.of(context)),
          Expanded(
            child: messages.isEmpty
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: ui.NullStatus(
                            scrollable: false,
                            illustration: flapp.AppIllustration.data,
                          ),
                        ),
                      ),
                      Text(
                        text.mpChatStart,
                        textAlign: TextAlign.center,
                        style: ui.AppTextStyle.subheadline
                            .of(context)
                            .copyWith(color: colors.onSurfaceVariant),
                      ),
                    ],
                  )
                : ListView.builder(
                    key: const PageStorageKey(_RoomPanel.chat),
                    padding: EdgeInsets.zero,
                    reverse: true,
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final message = messages[messages.length - 1 - index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 13),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [
                            Row(
                              spacing: 10,
                              children: [
                                Flexible(
                                  child: Text(
                                    message.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: ui.AppTextStyle.footnote
                                        .of(context, emphasized: true)
                                        .copyWith(color: colors.primary),
                                  ),
                                ),
                                Text(
                                  DateFormat('HH:mm').format(message.time),
                                  style: ui.AppTextStyle.caption1
                                      .of(context)
                                      .copyWith(color: colors.onSurfaceVariant),
                                ),
                              ],
                            ),
                            ui.SelectableText(message.text),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          _composer(scale),
        ],
      ),
    );
  }

  Widget _members() {
    final colors = ui.Theme.of(context).colorScheme;
    final people = service.members;
    return ui.Card(
      inert: true,
      padding: const EdgeInsets.all(18),
      shape: ui.AppShape.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            spacing: 4,
            children: [
              Expanded(
                child: ui.TooltipLabel(
                  text.mpMembers,
                  maxLines: 1,
                  style: ui.AppTextStyle.headline.of(context),
                ),
              ),
              if (people.isNotEmpty)
                Text(
                  [people.length, ?service.limit].join('/'),
                  style: ui.AppTextStyle.subheadline
                      .of(context)
                      .copyWith(color: colors.onSurfaceVariant),
                ),
              if (service.room.latency)
                ui.IconButton(
                  tooltip: text.mpProbeAll,
                  icon: const ui.GlyphIcon(flapp.AppGlyphs.speed, size: 18),
                  onPressed: service.canProbe() ? service.probe : null,
                ),
              if (service.canModerate)
                ui.IconButton(
                  tooltip: text.mpBanList,
                  icon: const ui.GlyphIcon(flapp.AppGlyphs.block, size: 18),
                  onPressed: () => ui.showModalSideSheet<void>(
                    context: context,
                    builder: (_) => _BanList(service),
                  ),
                ),
            ],
          ),
          Expanded(
            child: ListView(
              key: const PageStorageKey(_RoomPanel.members),
              padding: EdgeInsets.zero,
              children: [
                if (people.isEmpty)
                  Text(
                    text.mpPeers(service.peerCount ?? 0),
                    style: ui.AppTextStyle.body.of(context),
                  ),
                for (final member in people)
                  Padding(
                    key: ValueKey(member['id']),
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _RoomMember(
                      service: service,
                      member: member,
                      appearance: widget.appearance,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _remap(OfferedPort offer) async {
    final value = await AppDialogs.input(
      context,
      title: text.mpRemap,
      labelText: text.mpLocalPort,
      value: (offer.local ?? offer.port).toString(),
      keyboardType: TextInputType.number,
      maxLength: 5,
    );
    if (!mounted || value == null) return;
    final port = parsePortNumber(value);
    if (port == null) {
      showAppError(context, text.mpPortError);
      return;
    }
    service.bind(offer, port);
  }

  Widget _offer(OfferedPort offer) {
    final local = offer.local;
    final target = [service.bindingAddress, local].join(':');
    return ui.Card(
      inert: true,
      shape: ui.AppShape.md,
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  [offer.protocol.toUpperCase(), offer.port].join('  '),
                  style: ui.AppTextStyle.headline.of(context),
                ),
                Text(
                  local != null
                      ? target
                      : offer.declined
                      ? text.lanRejected
                      : text.mpWaitingApproval,
                  style: ui.AppTextStyle.footnote.of(context),
                ),
              ],
            ),
          ),
          if (local == null)
            ui.TextButton(
              onPressed: () => service.bind(offer, offer.port),
              child: Text(offer.failed ? text.retry : text.mpApprove),
            )
          else
            ui.IconButton(
              tooltip: text.mpCopy,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.copy, size: 18),
              onPressed: () => _copy(target),
            ),
          if (service.editableForwarding.remapping)
            ui.IconButton(
              tooltip: text.mpRemap,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.edit, size: 18),
              onPressed: () => _remap(offer),
            ),
          if (!offer.declined)
            ui.IconButton(
              tooltip: local == null ? text.lanReject : text.mpRevoke,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.removeCircle, size: 18),
              onPressed: () => service.bind(offer, null),
            ),
        ],
      ),
    );
  }

  Widget _portsPanel() {
    final ports = service.host ? service.shared : service.bindings;
    final extra = service.forwarding.extraPorts;
    final primary = service.host && extra
        ? service.primaryPorts
        : const <JsonObject>[];
    final forwarding = service.editableForwarding;
    final fixed = forwarding.portSelection == PortSelection.fixed;
    final editable = service.host && !fixed;
    final tracking = editable
        ? (service.plan['track'] as List<dynamic>).cast<String>()
        : const <String>[];
    final waiting =
        editable && (tracking.isNotEmpty || service.waitingForExecutable);
    final title = switch ((service.host, fixed)) {
      (true, true) => text.mpSharedFixed,
      (true, false) => text.mpShared,
      (false, _) => extra ? text.mpExtraPorts : text.mpLocal,
    };
    final empty = primary.isEmpty && ports.isEmpty && service.offers.isEmpty;
    return ui.Card(
      inert: true,
      shape: ui.AppShape.lg,
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(title, style: ui.AppTextStyle.headline.of(context)),
              if (editable)
                flapp.ActionButton(
                  label: extra ? text.mpEditExtraPorts : text.mpEditPorts,
                  glyph: flapp.AppGlyphs.edit,
                  size: ui.TonalButtonSize.compact,
                  onPressed: service.saving
                      ? null
                      : () => _editPorts(context, service, extra: extra),
                ),
            ],
          ),
          Expanded(
            child: empty && !waiting
                ? Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 12,
                      children: [
                        const ui.EmptyIllustration(
                          type: flapp.AppIllustration.data,
                          dimension: 48,
                        ),
                        Flexible(
                          child: Text(
                            service.host
                                ? text.mpNoSharedPorts
                                : text.mpWaitingForHost,
                            style: ui.AppTextStyle.subheadline.of(context),
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView(
                    key: const PageStorageKey(_RoomPanel.ports),
                    padding: EdgeInsets.zero,
                    children: [
                      if (empty)
                        Text(
                          text.mpWaiting,
                          style: ui.AppTextStyle.subheadline.of(context),
                        )
                      else
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final port in primary)
                              _port(port, locked: true),
                            if (!service.host && forwarding.approvals)
                              for (final offer in service.offers) _offer(offer)
                            else
                              for (final port in ports) _port(port),
                          ],
                        ),
                      if (tracking.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              for (final file in tracking)
                                flapp.DashboardChip(
                                  label: text.mpPickerTracking(
                                    p.windows.basename(file),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _port(JsonObject port, {bool locked = false}) {
    final addr = [
      port['address'] ?? service.bindingAddress ?? '127.0.0.1',
      port['port'],
    ].join(':');
    final mapped = port['exposed'] ?? port['port'];
    return ui.Card(
      inert: true,
      shape: ui.AppShape.md,
      padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          if (locked)
            ui.Tooltip(
              message: text.mpSharedFixed,
              child: const ui.GlyphIcon(flapp.AppGlyphs.lock, size: 17),
            ),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    (port['protocol'] as String).toUpperCase(),
                    mapped,
                  ].join('  '),
                  style: ui.AppTextStyle.headline.of(context),
                ),
                Text(addr, style: ui.AppTextStyle.footnote.of(context)),
              ],
            ),
          ),
          ui.IconButton(
            tooltip: text.mpCopy,
            icon: const ui.GlyphIcon(flapp.AppGlyphs.copy, size: 17),
            onPressed: () => _copy(addr),
          ),
        ],
      ),
    );
  }

  bool get _lanDevices =>
      service.lan != null && !service.room.members && !service.room.chat;

  Widget _devices() {
    final lan = service.lan!;
    Widget device(String address, String? title) => ui.DecorationListItem(
      leading: const ui.GlyphIcon(flapp.AppGlyphs.devices),
      title: Text(address),
      subtitle: title == null ? null : Text(title),
      trailing: ui.IconButton(
        tooltip: text.mpCopy,
        icon: const ui.GlyphIcon(flapp.AppGlyphs.copy, size: 18),
        onPressed: () => _copy(address),
      ),
    );
    return ui.generateSection(
      title: text.mpLanDevices,
      items: [
        device(
          lan.local,
          service.host
              ? [text.mpLanLocal, text.mpOwner].join(' · ')
              : text.mpLanLocal,
        ),
        for (final address in lan.peers)
          device(address, address == service.address ? text.mpOwner : null),
      ],
      footer: text.mpPeers(lan.peers.length),
    );
  }

  Widget _anchor(BuildContext context, int index) {
    final active = service.phase == RoomPhase.active;
    final stopping = service.phase == RoomPhase.stopping;
    final colors = ui.Theme.of(context).colorScheme;
    final plugin = service.plugin!;
    switch (_RoomAnchor.values[index]) {
      case _RoomAnchor.method:
        return AnimatedBuilder(
          animation: _arrival,
          // Lift the name clear of the status chip as they move into one row.
          builder: (context, child) {
            final t = const Interval(
              0,
              .5,
              curve: Curves.easeInOutCubic,
            ).transform(_arrival.value);
            return FractionalTranslation(
              translation: const Offset(-.30, -.86) * (4 * t * (1 - t)),
              child: child,
            );
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 10,
            children: [
              MultiplayerPluginIcon(plugin: plugin, size: 32),
              Flexible(
                child: Text(
                  _label(context, plugin.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ui.AppTextStyle.headline.of(context),
                ),
              ),
            ],
          ),
        );
      case _RoomAnchor.status:
        return flapp.DashboardChip(
          label: stopping
              ? text.mpStopping
              : !active
              ? text.mpOpening
              : service.host
              ? text.mpHosting
              : text.mpJoined,
          dot: true,
          tone: active
              ? flapp.DashboardChipTone.ok
              : flapp.DashboardChipTone.idle,
        );
      case _RoomAnchor.exit:
        return ui.FilledButton(
          onPressed: stopping ? null : service.stop,
          style: ui.ButtonStyle.from(
            backgroundColor: colors.errorContainer,
            foregroundColor: colors.onErrorContainer,
          ),
          child: Text(
            !_entered
                ? text.cancel
                : service.host
                ? text.mpEnd
                : text.mpLeave,
          ),
        );
    }
  }

  Widget _detail(Widget child) =>
      FadeTransition(opacity: _details, child: child);

  Widget _header(IndexedWidgetBuilder item, {required bool compact}) {
    final fields = service.visibleFields;
    final active = service.phase == RoomPhase.active;
    final info = [
      if (service.roomGame case final game?
          when game != service.game?.name && game != service.roomName)
        game,
      ?service.roomDescription,
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            item(context, _RoomAnchor.method.index),
            item(context, _RoomAnchor.status.index),
            if (service.visibleMode case final mode?)
              _detail(
                flapp.DashboardChip(
                  label: _label(
                    context,
                    mode.choices[service.config[mode.key]]!,
                  ),
                ),
              ),
            if (service.anonymous)
              _detail(flapp.DashboardChip(label: text.mpAnonymous)),
            if (info.isNotEmpty)
              _detail(
                ui.TooltipLabel(
                  info,
                  maxLines: 1,
                  style: ui.AppTextStyle.subheadline.of(context),
                ),
              ),
          ],
        ),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            _detail(
              Wrap(
                spacing: 24,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (service.code case final code?)
                    _copyRow(text.mpCode, code, secret: true),
                  if (service.address case final address?
                      when !_lanDevices &&
                          (!service.host ||
                              !service.sharingPorts ||
                              address != '127.0.0.1'))
                    _copyRow(text.mpAddress, address),
                  if (service.lan case final lan?
                      when !_lanDevices && !service.host)
                    _copyRow(text.mpLanLocal, lan.local),
                ],
              ),
            ),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (service.launchableGame case final game?)
                  _detail(
                    RoomGameLaunch(
                      service: service,
                      game: game,
                      compact: compact,
                    ),
                  ),
                if (service.host &&
                    fields.any(
                      (field) => field.live && _showRoomField(service, field),
                    ))
                  _detail(
                    flapp.ActionButton(
                      key: const ValueKey('mp-room-settings'),
                      glyph: flapp.AppGlyphs.settings,
                      label: text.mpRoomSettings,
                      onPressed: active
                          ? () => ui.showModalSideSheet<void>(
                              context: context,
                              builder: (_) =>
                                  _Setup(service: service, live: true),
                            )
                          : null,
                    ),
                  ),
                if (service.canInvite)
                  _detail(
                    ui.FilledButton.icon(
                      onPressed: _friends,
                      icon: const ui.GlyphIcon(
                        flapp.AppGlyphs.account,
                        size: 18,
                      ),
                      label: Text(text.mpFriends),
                    ),
                  ),
                item(context, _RoomAnchor.exit.index),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _handle({required bool vertical, required ValueChanged<double> drag}) {
    final label = vertical ? text.mpMemberDivider : text.mpPortsDivider;
    return Semantics(
      label: label,
      onIncrease: () => drag(12),
      onDecrease: () => drag(-12),
      child: MouseRegion(
        cursor: vertical
            ? SystemMouseCursors.resizeColumn
            : SystemMouseCursors.resizeRow,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: vertical
              ? (event) => drag(event.delta.dx)
              : null,
          onVerticalDragUpdate: vertical
              ? null
              : (event) => drag(-event.delta.dy),
          child: SizedBox(
            width: vertical ? _dividerExtent : double.infinity,
            height: vertical ? double.infinity : _dividerExtent,
            child: Center(
              child: Container(
                width: vertical ? 3 : 38,
                height: vertical ? 38 : 3,
                decoration: ShapeDecoration(
                  shape: ui.AppShape.full,
                  color: ui.Theme.of(context).colorScheme.onSurfaceVariant
                      .withValues(alpha: .3),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _compactPanels(
    double scale, {
    required bool chat,
    required bool ports,
  }) {
    final segments = [
      (_RoomPanel.members, text.mpMembers),
      if (chat) (_RoomPanel.chat, text.mpChat),
      if (ports) (_RoomPanel.ports, text.mpPorts),
    ];
    final selected = segments.any((entry) => entry.$1 == _selectedPanel)
        ? _selectedPanel
        : _RoomPanel.members;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        ui.SegmentedControl<_RoomPanel>(
          segments: segments,
          value: selected,
          onChanged: (panel) => setState(() => _selectedPanel = panel),
        ),
        Expanded(
          child: switch (selected) {
            _RoomPanel.members => _members(),
            _RoomPanel.chat => _chat(scale, compact: true),
            _RoomPanel.ports => _portsPanel(),
          },
        ),
      ],
    );
  }

  Widget _panels(double scale, double width, double height) {
    final room = service.room;
    final ports = service.sharingPorts;
    final minMemberWidth = (room.latency ? 280 : 226) * scale;
    final maxMemberWidth = width - _dividerExtent - 340 * scale;
    // Scale the text rows, leaving the controls and card insets at their own sizes.
    final lineHeight = ui.AppTextStyle.body.leading * scale;
    final minHeight = 110.0 + 3 * lineHeight;
    if (maxMemberWidth < minMemberWidth && (room.chat || ports)) {
      return SizedBox(
        height: math.max(minHeight, height),
        child: _compactPanels(scale, chat: room.chat, ports: ports),
      );
    }

    Widget main = _members();
    if (room.chat) {
      final memberWidth = (_memberWidth ?? width * .38).clamp(
        minMemberWidth,
        maxMemberWidth,
      );
      main = Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: memberWidth, child: main),
          _handle(
            vertical: true,
            drag: (dx) => setState(() => _memberWidth = memberWidth + dx),
          ),
          Expanded(child: _chat(scale)),
        ],
      );
    }
    if (!ports) {
      return SizedBox(height: math.max(minHeight, height), child: main);
    }

    final minPortHeight = 84.0 + 2 * lineHeight;
    final available = height - _dividerExtent;
    final portHeight = graphics.clampDouble(
      _portHeight ?? height * .29,
      minPortHeight,
      math.max(minPortHeight, available - minHeight),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: math.max(minHeight, available - portHeight),
          child: main,
        ),
        _handle(
          vertical: false,
          drag: (dy) => setState(() => _portHeight = portHeight + dy),
        ),
        SizedBox(height: portHeight, child: _portsPanel()),
      ],
    );
  }

  Widget _roomBody(IndexedWidgetBuilder item) {
    if (!_entered) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 14,
            children: [
              for (final anchor in _RoomAnchor.values)
                item(context, anchor.index),
            ],
          ),
        ),
      );
    }
    final scale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
      1.0,
      double.infinity,
    );
    final layout = CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: LayoutBuilder(
            builder: (context, box) =>
                _header(item, compact: box.maxWidth < 660 * scale),
          ),
        ),
        SliverLayoutBuilder(
          builder: (context, constraints) {
            const gap = 14.0;
            // The header can wrap. Only scroll when the panels no longer fit below it.
            final height =
                constraints.viewportMainAxisExtent -
                constraints.precedingScrollExtent -
                gap;
            return SliverToBoxAdapter(
              child: FadeTransition(
                opacity: _content,
                child: ClipRect(
                  clipper: _ExpandRoom(_content),
                  child: Padding(
                    padding: const EdgeInsets.only(top: gap),
                    child: _lanDevices
                        ? _devices()
                        : _panels(scale, constraints.crossAxisExtent, height),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
    return AnimatedBuilder(
      animation: _arrival,
      child: layout,
      builder: (context, child) => ExcludeFocus(
        excluding: _details.value < .5,
        child: IgnorePointer(ignoring: _details.value < .5, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (widget.appearance.background != _Scene.plain)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _RoomBackdrop(
              service: service,
              scene: widget.appearance.background,
            ),
          ),
        Padding(
          padding: ui.Scrollbar.pageContentPadding(
            context,
            horizontal: 24,
            top: flapp.pageContentTopInset,
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
          ),
          child: MediaQuery.disableAnimationsOf(context)
              ? _roomBody(_anchor)
              : flapp.ItemReflow<_RoomAnchor>(
                  group: _animateEntry,
                  items: _RoomAnchor.values,
                  idOf: (anchor) => anchor,
                  itemBuilder: _anchor,
                  builder: (item, _) => _roomBody(item),
                ),
        ),
      ],
    );
  }
}

// Keep the panels at their final size while revealing the space below the header.
class _ExpandRoom extends CustomClipper<Rect> {
  const _ExpandRoom(this.progress) : super(reclip: progress);
  final Animation<double> progress;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width, size.height * progress.value);

  @override
  bool shouldReclip(_ExpandRoom oldClipper) => oldClipper.progress != progress;
}

class _PlayerAvatar extends StatefulWidget {
  const _PlayerAvatar({
    required this.name,
    this.rgba,
    this.avatarUrl,
    this.avatarPath,
    this.size = 36,
  });
  final String name;
  final Uint8List? rgba;
  final String? avatarUrl, avatarPath;
  final double size;
  @override
  State<_PlayerAvatar> createState() => _PlayerAvatarState();
}

class _PlayerAvatarState extends State<_PlayerAvatar> {
  graphics.Image? _image;
  @override
  void initState() {
    super.initState();
    _decode();
  }

  @override
  void didUpdateWidget(_PlayerAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rgba != widget.rgba) _decode();
  }

  void _decode() {
    _image?.dispose();
    _image = null;
    final bytes = widget.rgba;
    if (bytes == null) return;
    graphics.decodeImageFromPixels(
      bytes,
      32,
      32,
      graphics.PixelFormat.rgba8888,
      (value) {
        if (!mounted || bytes != widget.rgba) {
          value.dispose();
          return;
        }
        setState(() => _image = value);
      },
    );
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ui.Theme.of(context).colorScheme;
    final initial = widget.name.trim().characters.firstOrNull ?? '?';
    final fallback = ColoredBox(
      color: colors.primaryContainer,
      child: Center(
        child: Text(
          initial.toUpperCase(),
          style: ui.AppTextStyle.headline
              .of(context)
              .copyWith(color: colors.onPrimaryContainer),
        ),
      ),
    );
    final path = widget.avatarPath;
    final source = path ?? widget.avatarUrl;
    return SizedBox.square(
      dimension: widget.size,
      child: ClipOval(
        child: source != null && source.isNotEmpty
            ? flapp.AppImage(
                url: source,
                file: path == null ? null : File(path),
                placeholder: fallback,
              )
            : _image == null
            ? fallback
            : RawImage(image: _image, fit: BoxFit.cover),
      ),
    );
  }
}

class _FriendsSheet extends StatefulWidget {
  const _FriendsSheet(this.service);
  final MultiplayerService service;

  @override
  State<_FriendsSheet> createState() => _FriendsSheetState();
}

class _FriendsSheetState extends State<_FriendsSheet> {
  bool _hideOffline = false;
  MultiplayerService get service => widget.service;

  Widget _friend(MultiplayerFriend friend) {
    final text = context.l10n;
    final sent = service.invitations[friend.id];
    final status = switch (friend.online) {
      true => text.mpFriendOnline,
      false => text.mpFriendOffline,
      null => friend.id,
    };
    return ui.DecorationListItem(
      leading: _PlayerAvatar(
        name: friend.name,
        rgba: service.core?.avatars == true ? service.avatars[friend.id] : null,
      ),
      title: ui.TooltipLabel(friend.name, maxLines: 1),
      subtitle: Text(
        sent == false ? text.mpSendFailed : status,
        style: sent != false && friend.online == true
            ? TextStyle(color: ui.Theme.of(context).colorScheme.success)
            : null,
      ),
      trailing: ui.TextButton(
        onPressed: sent == true ? null : () => service.invite(friend.id),
        child: Text(sent == true ? text.mpSent : text.mpSendInvite),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) {
      final text = context.l10n;
      final canInvite = service.canInvite;
      final friends = service.friends ?? const <MultiplayerFriend>[];
      final visible = _hideOffline
          ? friends.where((friend) => friend.online != false).toList()
          : friends;
      final empty = !canInvite || visible.isEmpty;
      return flapp.SideSheetScaffold(
        title: text.mpFriends,
        isLoading: service.loadingFriends,
        actions: [
          flapp.SideSheetHeaderButton(
            tooltip: _hideOffline ? text.mpShowOffline : text.mpHideOffline,
            selected: _hideOffline,
            icon: ui.GlyphIcon(
              _hideOffline ? flapp.AppGlyphs.eyeOff : flapp.AppGlyphs.eye,
            ),
            onPressed: canInvite
                ? () => setState(() => _hideOffline = !_hideOffline)
                : null,
          ),
          flapp.SideSheetHeaderButton(
            icon: const ui.GlyphIcon(flapp.AppGlyphs.refresh),
            tooltip: text.refresh,
            onPressed: canInvite && !service.loadingFriends
                ? service.listFriends
                : null,
          ),
        ],
        body: ui.NullStatusSwitcher(
          isLoading: canInvite && service.friends == null,
          isEmpty: empty,
          nullStatus: ui.NullStatus(
            label: !canInvite
                ? text.mpDisconnected
                : friends.isEmpty
                ? text.mpNoFriends
                : text.mpNoOnlineFriends,
            illustration: canInvite
                ? flapp.AppIllustration.data
                : flapp.AppIllustration.error,
          ),
          child: ListView.builder(
            padding: _sheetPadding,
            itemCount: visible.length,
            itemBuilder: (context, index) {
              final friend = visible[index];
              return ui.ItemPositionProvider(
                key: ValueKey(friend.id),
                position: ui.ItemPosition.get(index, visible.length),
                child: _friend(friend),
              );
            },
          ),
        ),
      );
    },
  );
}
