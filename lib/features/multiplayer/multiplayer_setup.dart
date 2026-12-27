part of 'multiplayer_page.dart';

const _sheetPadding = EdgeInsets.fromLTRB(
  16,
  flapp.SideSheetScaffold.headerHeight + 12,
  16,
  flapp.FadeEdge.defaultExtent,
);

enum _SettingsTarget { plugin, adapter }

Future<void> _showSettings(
  BuildContext context,
  MultiplayerService service, {
  _SettingsTarget target = _SettingsTarget.plugin,
  JsonObject? listing,
}) => ui.showModalSideSheet<void>(
  context: context,
  builder: (_) => _Setup(service: service, settings: target, listing: listing),
);

class _Setup extends StatefulWidget {
  const _Setup({
    required this.service,
    this.settings,
    this.live = false,
    this.listing,
  });
  final MultiplayerService service;
  final _SettingsTarget? settings;
  final bool live;
  final JsonObject? listing;
  @override
  State<_Setup> createState() => _SetupState();
}

class _SetupState extends State<_Setup> {
  MultiplayerService get service => widget.service;
  AppLocalizations get text => context.l10n;
  String label(PluginLabel value) => _label(context, value);
  int _portChange = 0;
  int _revision = 0;
  bool get _adapter => widget.settings == _SettingsTarget.adapter;
  bool get _lockedRoom => widget.listing?['locked'] == true;
  bool get _editing => widget.settings != null || widget.live;
  late final _draft = switch (widget.settings) {
    _SettingsTarget.adapter => {
      for (final field in service.adapterFields)
        field.key: service.adapter[field.key] ?? field.initial,
    },
    _SettingsTarget.plugin => service.settingsDraft,
    null => Map.of(service.config),
  };
  final _secrets = <String, TextEditingController>{};
  late final _invite = TextEditingController(
    text: service.config[service.plugin?.inviteKey] ?? '',
  );
  Map<String, String> get values => _editing ? _draft : service.config;
  List<PluginField> get _fields => service.fieldsFor(
    values,
    settings: widget.settings != null,
    fields: _adapter ? service.adapterFields : null,
  );
  bool get _anonymous => values[service.plugin!.account?.anonymous] == 'true';
  bool get _editable => _editing
      ? !service.saving && !service.accountBusy && !service.measuring
      : !service.locked;

  void _update(PluginField field, String value) {
    if (_editing) {
      setState(() => _draft[field.key] = value);
    } else {
      service.update(field.key, value);
    }
  }

  @override
  void dispose() {
    for (final controller in _secrets.values) {
      controller.dispose();
    }
    _invite.dispose();
    super.dispose();
  }

  Future<void> _ports() async {
    final selection = await showPortPicker(
      context,
      initial: service.plan,
      protocols: service.plugin!.protocols,
      hideTemporary: service.core!.hideTemporary,
      scan: service.scan,
    );
    if (mounted && selection != null) await service.changePlan(selection);
  }

  Future<void> _chooseValue(PluginField field) async {
    if (field.kind == FieldKind.port) {
      final port = await showSinglePortPicker(context, scan: service.scan);
      if (mounted && port != null) {
        _portChange++;
        _update(field, port.toString());
      }
    } else {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['exe'],
      );
      if (mounted && result?.files.single.path != null) {
        _update(field, result!.files.single.path!);
      }
    }
  }

  Widget _field(PluginField field) {
    final value = values[field.key]!;
    final title = label(field.title);
    final hint = field.hint == null ? null : label(field.hint!);
    final enabled = _editable;
    void update(String v) => _update(field, v);
    final key = ValueKey((service.plugin, field.key, _revision));
    switch (field.kind) {
      case FieldKind.toggle:
        return flapp.FormRow(
          key: key,
          title: title,
          help: hint,
          trailing: ui.Switch(
            value: value == 'true',
            semanticLabel: title,
            onChanged: enabled ? (v) => update(v.toString()) : null,
          ),
        );
      case FieldKind.choice:
        return flapp.FormRowSelect<String>(
          key: key,
          title: title,
          help: hint,
          value: value,
          enabled: enabled,
          options: [
            for (final e in field.choices.entries) (e.key, label(e.value)),
          ],
          onChanged: (v) => update(v!),
        );
      case FieldKind.file:
        return ui.DecorationListItem(
          key: key,
          title: Text(title),
          subtitle: Text(value.isEmpty ? hint ?? text.chooseFiles : value),
          onPressed: enabled ? () => _chooseValue(field) : null,
          trailing: const ui.GlyphIcon(flapp.AppGlyphs.folder),
        );
      case FieldKind.port:
        return flapp.FormRow(
          key: key,
          title: title,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: flapp.FormRowTextField(
                  key: ValueKey(_portChange),
                  initialValue: value,
                  hintText: hint,
                  enabled: enabled,
                  keyboardType: TextInputType.number,
                  onChanged: update,
                ),
              ),
              ui.TextButton(
                onPressed: enabled ? () => _chooseValue(field) : null,
                child: Text(text.mpPickSinglePort),
              ),
            ],
          ),
        );
      case FieldKind.relay:
        final selected = service.relays
            .where((relay) => relay.id == value)
            .firstOrNull;
        return flapp.FormRow(
          key: key,
          title: title,
          help: hint,
          onPressed: !enabled
              ? null
              : () async {
                  final picked = await ui.showModalSideSheet<String>(
                    context: context,
                    builder: (_) => _RelayPicker(
                      service: service,
                      field: field,
                      selected: value,
                      anonymous: _anonymous,
                    ),
                  );
                  if (mounted && picked != null) update(picked);
                },
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Flexible(
                child: Text(
                  value == field.initial
                      ? text.auto
                      : selected?.name ?? value.toUpperCase(),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const ui.GlyphIcon(flapp.AppGlyphs.chevronForward, size: 16),
            ],
          ),
        );
      case FieldKind.secret:
        final optional =
            field.optional &&
            !(field.purpose == 'room_password' && _lockedRoom);
        final controller = _secrets.putIfAbsent(
          field.key,
          () => TextEditingController(text: value),
        );
        return flapp.FormRow(
          key: key,
          title: title,
          trailing: flapp.FormRowSecretTextField(
            controller: controller,
            hintText: hint ?? (optional ? text.optional : null),
            enabled: enabled,
            onChanged: update,
          ),
        );
      case FieldKind.integer:
        return ui.DecorationListItem(
          key: key,
          title: Text(title),
          subtitle: hint == null ? null : Text(hint),
          trailing: SizedBox(
            width: 78,
            child: flapp.FormRowTextField(
              initialValue: value,
              enabled: enabled,
              keyboardType: TextInputType.number,
              onChanged: update,
            ),
          ),
        );
      case FieldKind.text:
        return flapp.FormRow(
          key: key,
          title: title,
          help: hint,
          trailing: flapp.FormRowTextField(
            initialValue: value,
            hintText: hint,
            enabled: enabled,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: update,
          ),
        );
    }
  }

  Widget _account(MultiplayerPlugin plugin, AccountProvider provider) {
    final identity = service.identity;
    final profile = provider.mode == AccountMode.profile;
    final online = identity?.online == true;
    final choices = service.fieldsFor(values, settings: true);
    final mode = choices.where((f) => f.key == provider.anonymous).firstOrNull;
    return ui.generateSection(
      title: text.mpAccount,
      items: [
        if (mode != null) _field(mode),
        if (_anonymous) ...[
          for (final field in choices.where(
            (f) => f.when[provider.anonymous] == 'true' && !f.room,
          ))
            _field(field),
        ] else if (profile)
          _field(plugin.fields.firstWhere((f) => f.key == provider.field))
        else
          ui.DecorationListItem(
            leading: const ui.GlyphIcon(flapp.AppGlyphs.account),
            title: Text(label(provider.name)),
            subtitle: Text(
              service.authorization != null
                  ? text.mpLoginWait
                  : identity == null
                  ? text.mpCheck
                  : online
                  ? identity.name
                  : text.mpSignedOut,
            ),
            onPressed: service.locked
                ? null
                : () => service.accountAction('account'),
            trailing: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (service.accountBusy)
                  ui.TextButton(
                    onPressed: service.cancelAccount,
                    child: Text(text.cancel),
                  )
                else ...[
                  if (!online || provider.mode == AccountMode.managed)
                    ui.TextButton(
                      onPressed: service.locked
                          ? null
                          : () => service.accountAction(
                              online ? 'logout' : 'login',
                            ),
                      child: Text(online ? text.signOut : text.signIn),
                    ),
                  ui.IconButton(
                    tooltip: text.mpRefreshAccount,
                    icon: const ui.GlyphIcon(flapp.AppGlyphs.refresh),
                    onPressed: service.locked
                        ? null
                        : () => service.accountAction('account'),
                  ),
                ],
              ],
            ),
          ),
        if (service.authorization != null)
          ui.DecorationListItem(
            title: Text(text.mpLoginOpen),
            onPressed: service.openAuthorization,
            trailing: const ui.GlyphIcon(flapp.AppGlyphs.openExternal),
          ),
      ],
    );
  }

  Widget _portRow() {
    final ports = service.plan['manual'] as List<dynamic>;
    final track = service.plan['track'] as List<dynamic>;
    return ui.DecorationListItem(
      title: Text(text.mpPorts),
      subtitle: track.length == 1 && ports.isEmpty
          ? Text(
              text.mpPickerTracking(p.windows.basename(track.single as String)),
            )
          : ports.isEmpty && track.isEmpty
          ? null
          : Text(text.mpPortCount(ports.length, track.length)),
      leading: const ui.GlyphIcon(flapp.AppGlyphs.connections),
      onPressed: service.saving ? null : _ports,
      trailing: ui.TextButton(
        onPressed: service.saving ? null : _ports,
        child: Text(text.mpPickPorts),
      ),
    );
  }

  Future<void> _settings() async {
    await _showSettings(context, service, listing: widget.listing);
    if (mounted) setState(() => _revision++);
  }

  void _reloadForm() {
    for (final entry in _secrets.entries) {
      entry.value.text = values[entry.key] ?? '';
    }
    setState(() => _revision++);
  }

  bool _validate(Iterable<PluginField> fields) {
    for (final field in fields) {
      final value = values[field.key]!;
      if (field.kind != FieldKind.integer || value.isEmpty && field.optional) {
        continue;
      }
      final number = int.tryParse(value, radix: 10);
      if (number == null ||
          field.min != null && number < field.min! ||
          field.max != null && number > field.max!) {
        showAppError(
          context,
          [
            label(field.title),
            text.mpRangeError,
            if (field.min != null && field.max != null)
              [field.min, field.max].join('–'),
          ].join(' · '),
        );
        return false;
      }
    }
    return true;
  }

  Future<void> _save() async {
    final fields = _fields.where((f) => widget.live ? f.live : !f.room);
    if (!_validate(fields)) return;
    final saved = switch (widget.settings) {
      _SettingsTarget.adapter => await service.saveAdapter({
        ...service.adapter,
        for (final f in fields) f.key: values[f.key]!.trim(),
      }),
      _SettingsTarget.plugin => await service.savePlugin(values),
      null => await service.configureRoom({
        for (final f in fields)
          if (values[f.key] != service.config[f.key]) f.key: values[f.key]!,
      }),
    };
    if (saved && mounted) {
      if (service.error == null) showAppSuccess(context, text.mpSaved);
      Navigator.pop(context);
    }
  }

  Future<void> _preset() async {
    final name = await AppDialogs.input(
      context,
      title: text.mpPreset,
      hintText: text.mpPresetName,
      maxLength: 32,
    );
    if (!mounted || name == null || name.trim().isEmpty) return;
    await service.savePreset(name.trim());
    if (mounted && service.error == null) showAppSuccess(context, text.mpSaved);
  }

  Widget _networkMode(PluginField field) {
    final hint = field.hint;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        ui.ListHeader(
          title: label(field.title),
          atTop: widget.settings == null,
        ),
        AbsorbPointer(
          absorbing: !_editable,
          child: ui.SegmentedControl<String>(
            key: ValueKey((service.plugin, field.key)),
            segments: [
              (field.initial, label(field.choices[field.initial]!)),
              for (final entry in field.choices.entries)
                if (entry.key != field.initial) (entry.key, label(entry.value)),
            ],
            value: values[field.key]!,
            onChanged: (value) => _update(field, value),
          ),
        ),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Text(
              label(hint),
              style: ui.AppTextStyle.footnote
                  .of(context)
                  .copyWith(
                    color: ui.Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
      ],
    );
  }

  Widget _preferences() {
    final plugin = _adapter ? null : service.plugin;
    final account = plugin?.account;
    final sections = <String, List<Widget>>{};
    for (final field in _fields) {
      if (field.room ||
          field == plugin?.networkMode ||
          field.key == account?.field ||
          field.key == account?.anonymous ||
          field.when[account?.anonymous] == 'true') {
        continue;
      }
      final group = field.group == null
          ? text.mpConnection
          : label(field.group!);
      (sections[group] ??= []).add(_field(field));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (plugin != null) ...[
          ui.generateSection(
            atTop: true,
            items: [
              ui.DecorationListItem(
                leading: MultiplayerPluginIcon(plugin: plugin),
                title: Text(label(plugin.name)),
                subtitle: Text(label(plugin.description)),
              ),
            ],
            footer: service.phase == RoomPhase.idle
                ? null
                : text.mpRoomPluginInfo,
          ),
          if (plugin.networkMode case final mode?
              when widget.listing?['mode'] == null)
            _networkMode(mode),
          if (plugin.coreAdapter && plugin.usesLan(values))
            _adapterSection(context, service, plugin: plugin),
          if (account != null) _account(plugin, account),
        ],
        for (final (index, section) in sections.entries.indexed)
          ui.generateSection(
            atTop: _adapter && index == 0,
            title: section.key,
            items: section.value,
          ),
      ],
    );
  }

  Future<void> _pasteInvite(PluginField field) async {
    try {
      final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
      if (!mounted || service.locked) return;
      final code = clipboard?.text?.trim() ?? '';
      if (code.isEmpty) {
        showAppError(context, text.mpInviteNeeded);
        return;
      }
      _invite.value = TextEditingValue(
        text: code,
        selection: TextSelection.collapsed(offset: code.length),
      );
      service.update(field.key, code);
    } on PlatformException {
      if (mounted) showAppError(context, text.mpInviteError);
    }
  }

  void _enter() {
    if (!_validate(service.visibleFields)) return;
    if (_lockedRoom &&
        service.visibleFields.any(
          (field) =>
              field.purpose == 'room_password' &&
              values[field.key]!.trim().isEmpty,
        )) {
      showAppError(context, text.mpRoomPassword);
      return;
    }
    if (!service.host &&
        service.visibleFields.any(
          (field) =>
              field.purpose == 'invite_code' &&
              !field.optional &&
              service.config[field.key]!.trim().isEmpty,
        )) {
      showAppError(context, text.mpInviteNeeded);
      return;
    }
    if (service.locked) return;
    service.start();
    Navigator.pop(context, true);
  }

  Widget _roomForm(MultiplayerPlugin plugin) {
    final fields = _fields.where(
      (f) => widget.live ? f.live : f.room && f.key != plugin.account?.field,
    );
    final host = service.host;
    final account = plugin.account;
    final modeVisible =
        !widget.live &&
        widget.listing?['mode'] == null &&
        plugin.networkMode != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (modeVisible) _networkMode(plugin.networkMode!),
        if (!widget.live && host && service.sharingPorts)
          ui.generateSection(
            atTop: !modeVisible,
            items: [_portRow()],
            footer: service.waitingForExecutable
                ? text.mpTrackMissing
                : (service.plan['manual'] as List).isEmpty &&
                      (service.plan['track'] as List).isEmpty
                ? text.mpEmptyRoom
                : null,
          ),
        if (fields.isNotEmpty)
          ui.generateSection(
            atTop:
                widget.live || !modeVisible && (!host || !service.sharingPorts),
            title: widget.live
                ? null
                : host
                ? text.mpLobbySettings
                : widget.listing?['name'] as String? ?? text.mpCode,
            items: [
              for (final field in fields)
                if (field.purpose != 'invite_code')
                  _field(field)
                else if (widget.listing == null)
                  ui.DecorationListItem(
                    leading: const ui.GlyphIcon(flapp.AppGlyphs.link),
                    title: ui.TextField(
                      controller: _invite,
                      autofocus: true,
                      decoration: ui.InputDecoration.collapsed(
                        hintText: text.mpJoinHint,
                      ),
                      autocorrect: false,
                      enableSuggestions: false,
                      onChanged: (v) => service.update(field.key, v.trim()),
                      onSubmitted: service.locked ? null : (_) => _enter(),
                    ),
                    trailing: ui.TextButton(
                      onPressed: service.locked
                          ? null
                          : () => _pasteInvite(field),
                      child: Text(text.uiPaste),
                    ),
                  ),
            ],
          ),
        if (!widget.live && account != null) _account(plugin, account),
      ],
    );
  }

  void _selectGame(GameEntry? game) {
    service.selectGame(game);
    setState(() => _revision++);
  }

  Future<void> _pickGame() async {
    final selected = await showGamePickerSheet(
      context,
      localPickerGames(service.library!.games),
      title: text.mpPickGame,
      emptyLabel: text.noLocalGamesForPicker,
      selectedAppId: service.game?.appId,
    );
    if (mounted && selected != null && !service.locked) _selectGame(selected);
  }

  Widget _hostOptions(MultiplayerPlugin plugin) {
    final canPick = service.library != null && !service.locked;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        ui.generateGroup([
          flapp.FormRowSelect<MultiplayerPlugin>(
            title: text.mpMethod,
            value: plugin,
            options: [
              for (final item in service.enabledPlugins)
                (item, label(item.name)),
            ],
            enabled: !service.locked,
            onChanged: (item) {
              if (item == null || item == plugin) return;
              final game = service.game;
              service.choose(item);
              service.setHost(true);
              service.selectGame(game, fromLibrary: game != null);
              _reloadForm();
            },
          ),
          if (service.game == null && service.library != null)
            ui.DecorationListItem(
              leading: const ui.GlyphIcon(flapp.AppGlyphs.appsList),
              title: Text(text.mpPickGame),
              trailing: const ui.GlyphIcon(flapp.AppGlyphs.chevronForward),
              onPressed: canPick ? _pickGame : null,
            ),
        ]),
        if (service.game case final game?)
          _GameBanner(
            game: game,
            service: service,
            pick: canPick ? _pickGame : null,
            clear: service.locked ? null : () => _selectGame(null),
          ),
        if (service.presets.isNotEmpty) ...[
          _PanelTitle(text.mpPreset),
          ui.generateGroup([
            for (final name in service.presets.keys)
              ui.DecorationListItem(
                title: Text(name),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.layers),
                onPressed: () {
                  service.applyPreset(name);
                  _reloadForm();
                },
                trailing: ui.IconButton(
                  tooltip: text.remove,
                  onPressed: () => service.removePreset(name),
                  icon: const ui.GlyphIcon(flapp.AppGlyphs.removeCircle),
                ),
              ),
          ]),
        ],
      ],
    );
  }

  Widget _bottomBar() {
    final host = service.host;
    if (_editing) {
      return _SaveBar(
        onSave: _editable && (!widget.live || service.phase == RoomPhase.active)
            ? _save
            : null,
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 8,
        children: [
          if (!host)
            ui.TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(text.cancel),
            )
          else
            Flexible(
              child: ui.TextButton.icon(
                onPressed: service.locked ? null : _preset,
                icon: const ui.GlyphIcon(flapp.AppGlyphs.add, size: 17),
                label: Text(
                  text.mpPreset,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ui.FilledButton(
            onPressed: service.locked ? null : _enter,
            child: Text(host ? text.mpHost : text.mpJoin),
          ),
        ],
      ),
    );
  }

  List<Widget> _content() {
    if (widget.settings != null) return [_preferences()];
    final plugin = service.plugin!;
    if (widget.live) return [_roomForm(plugin)];
    return [
      if (service.host)
        _hostOptions(plugin)
      else
        Row(
          spacing: 12,
          children: [
            MultiplayerPluginIcon(plugin: plugin, size: 30),
            Expanded(
              child: Text(
                label(plugin.name),
                style: ui.AppTextStyle.headline.of(context),
              ),
            ),
          ],
        ),
      const ui.ListSectionGap(),
      _roomForm(plugin),
    ];
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) => flapp.SideSheetScaffold(
      title: switch (widget.settings) {
        _SettingsTarget.adapter => text.mpAdapter,
        _SettingsTarget.plugin => text.mpPluginSettings,
        null when widget.live => text.mpRoomSettings,
        null when service.host => text.mpHost,
        null when _lockedRoom => text.mpRoomPassword,
        null => text.mpJoin,
      },
      isLoading: service.saving || service.accountBusy || service.measuring,
      fadeBottom: false,
      actions: [
        if (widget.settings == null)
          flapp.SideSheetHeaderButton(
            tooltip: text.mpPluginSettings,
            icon: const ui.GlyphIcon(flapp.AppGlyphs.settings),
            onPressed: _editable ? _settings : null,
          ),
      ],
      body: Column(
        children: [
          Expanded(
            child: flapp.FadeEdge(
              side: flapp.FadeEdgeSide.bottom,
              child: ListView(padding: _sheetPadding, children: _content()),
            ),
          ),
          _bottomBar(),
        ],
      ),
    ),
  );
}

class _GameBanner extends StatelessWidget {
  const _GameBanner({
    required this.game,
    required this.service,
    required this.pick,
    required this.clear,
  });
  final GameEntry game;
  final MultiplayerService service;
  final VoidCallback? pick;
  final VoidCallback? clear;

  @override
  Widget build(BuildContext context) {
    final text = context.l10n;
    return Stack(
      children: [
        ui.PressSurface(
          shape: ui.AppShape.lg,
          fill: ui.SurfaceLevel.card.colorOf(ui.Theme.of(context).colorScheme),
          clipsChild: true,
          onPressed: pick,
          inert: pick == null,
          child: Stack(
            alignment: Alignment.bottomLeft,
            children: [
              Positioned.fill(
                child: _GamePoster(service: service, game: game),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x1808101d), Color(0xde08101d)],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 68, 16, 14),
                child: Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Text(
                        game.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ui.AppTextStyle.title3
                            .of(context, emphasized: true)
                            .copyWith(color: ui.Colors.white),
                      ),
                    ),
                    if (pick != null)
                      ui.Tooltip(
                        message: text.mpPickGame,
                        child: const ui.GlyphIcon(
                          flapp.AppGlyphs.swap,
                          size: 20,
                          color: ui.Colors.white,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: 8,
          right: 8,
          child: ui.IconButton(
            tooltip: text.mpNoGame,
            style: ui.ButtonStyle.from(
              foregroundColor: ui.Colors.white,
              backgroundColor: ui.Colors.black54,
            ),
            onPressed: clear,
            icon: const ui.GlyphIcon(flapp.AppGlyphs.close, size: 18),
          ),
        ),
      ],
    );
  }
}
