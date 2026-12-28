part of 'multiplayer_page.dart';

const _sheetPadding = EdgeInsets.fromLTRB(
  16,
  flapp.SideSheetScaffold.headerHeight + 12,
  16,
  flapp.FadeEdge.defaultExtent,
);

enum _SettingsTarget { plugin, adapter }

Future<String?> _pickPluginFile(BuildContext context, PluginField field) async {
  final image = field.kind == FieldKind.image;
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: [image ? 'png' : 'exe'],
  );
  final path = result?.files.single.path;
  if (!context.mounted || path == null) return null;
  if (image &&
      (p.windows.extension(path).toLowerCase() != '.png' ||
          utf8.encode(path).length > 4096)) {
    showAppError(context, context.l10n.mpImagePathInvalid);
    return null;
  }
  return path;
}

Future<void> _showSettings(
  BuildContext context,
  MultiplayerService service, {
  _SettingsTarget target = _SettingsTarget.plugin,
  JsonObject? listing,
}) => ui.showModalSideSheet<void>(
  context: context,
  builder: (_) => _Setup(service: service, settings: target, listing: listing),
);

Future<void> _editPorts(
  BuildContext context,
  MultiplayerService service, {
  bool extra = false,
}) async {
  final forwarding = service.editableForwarding;
  final selection = await showPortPicker(
    context,
    title: extra ? context.l10n.mpEditExtraPorts : null,
    initial: service.plan,
    primary: service.primaryPorts,
    protocols: forwarding.protocols,
    maxPorts: forwarding.maxPorts,
    allowEmpty: forwarding.portSelection == PortSelection.deferred,
    hideTemporary: service.core!.hideTemporary,
    scan: service.scan,
  );
  if (context.mounted && selection != null) {
    await service.changePlan(selection);
  }
}

bool _showRoomField(MultiplayerService service, PluginField field) =>
    field.purpose != 'room_protocol' &&
    (field.purpose != 'room_password' || service.room.password);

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
  bool get _lockedRoom =>
      widget.listing?['locked'] == true && service.room.password;
  bool get _editing => widget.settings != null || widget.live;
  bool get _canEnter =>
      !service.locked && (!service.host || service.canStartRoom);
  late final bool _watchingPorts;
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
  Iterable<PluginField> get _roomFields => _fields.where((field) {
    if (!_showRoomField(service, field)) return false;
    if (widget.live) return field.live;
    return field.room &&
        field != service.plugin!.networkMode &&
        (widget.listing == null || field.purpose != 'invite_code');
  });

  PluginField? get _networkMode {
    final mode = service.plugin!.networkMode;
    if (widget.live || widget.listing?['mode'] != null || mode == null) {
      return null;
    }
    if (!service.host &&
        !_editing &&
        service.plugin!
                .inviteOptions(values[service.plugin!.inviteKey] ?? '')
                ?.containsKey(mode.key) ==
            true) {
      return null;
    }
    return service.fieldsFor(values).contains(mode) ? mode : null;
  }

  bool get _editable => _editing
      ? !service.saving && !service.accountBusy && !service.measuring
      : !service.locked;

  @override
  void initState() {
    super.initState();
    _watchingPorts = !_editing && service.host;
    if (_watchingPorts) service.watchPortPlan();
  }

  void _update(PluginField field, String value) {
    if (_editing) {
      setState(() => _draft[field.key] = value);
    } else {
      service.update(field.key, value);
    }
  }

  @override
  void dispose() {
    if (_watchingPorts) service.unwatchPortPlan();
    for (final controller in _secrets.values) {
      controller.dispose();
    }
    _invite.dispose();
    super.dispose();
  }

  Future<void> _chooseValue(PluginField field) async {
    if (field.kind == FieldKind.port) {
      final port = await showSinglePortPicker(context, scan: service.scan);
      if (mounted && port != null) {
        _portChange++;
        _update(field, port.toString());
      }
    } else {
      final path = await _pickPluginFile(context, field);
      if (mounted && path != null) _update(field, path);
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
      case FieldKind.image:
        final image = field.kind == FieldKind.image;
        return ui.DecorationListItem(
          key: key,
          title: Text(title),
          subtitle: ui.TooltipLabel(
            value.isEmpty
                ? hint ?? (image ? text.mpPickPng : text.chooseFiles)
                : value,
          ),
          onPressed: enabled ? () => _chooseValue(field) : null,
          trailing: image && field.optional && value.isNotEmpty
              ? ui.IconButton(
                  tooltip: text.clear,
                  icon: const ui.GlyphIcon(flapp.AppGlyphs.removeCircle),
                  onPressed: enabled ? () => update('') : null,
                )
              : const ui.GlyphIcon(flapp.AppGlyphs.folder),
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
                      anonymous: service.anonymous,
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

  Widget _portSection({required bool atTop}) {
    final ports = (service.plan['manual'] as List<dynamic>).cast<JsonObject>();
    final track = (service.plan['track'] as List<dynamic>).cast<String>();
    final forwarding = service.forwarding;
    final edit = service.saving ? null : () => _editPorts(context, service);
    final single = ports.length == 1 && track.isEmpty ? ports.single : null;
    final summary = [
      if (single != null)
        [
          (single['protocol'] as String).toUpperCase(),
          [single['address'], single['port']].join(':'),
          if (single['port'] != single['exposed'])
            text.mpPickerMappedTo(single['exposed'] as int),
        ].join(' ')
      else if (track.length == 1 && ports.isEmpty)
        text.mpPickerTracking(p.windows.basename(track.single))
      else if (ports.isNotEmpty || track.isNotEmpty)
        text.mpPortCount(ports.length, track.length),
      if (service.resolvedPortCount case final count?
          when track.isNotEmpty && count > 0 && service.portIssue == null)
        text.mpResolvedPorts(count),
    ];
    final hint = switch (service.portIssue) {
      'portsRequired' || null when !service.canStartRoom =>
        track.isNotEmpty || service.waitingForExecutable
            ? text.mpWaitingForPort
            : text.mpPortsRequired,
      final issue? => service.errorMessage(issue, text),
      null when forwarding.portSelection == PortSelection.fixed =>
        forwarding.extraPorts ? text.mpPrimaryFixed : text.mpPortsFixed,
      null when service.waitingForExecutable => text.mpTrackMissing,
      null when ports.isEmpty && track.isEmpty => text.mpEmptyRoom,
      null => null,
    };
    return ui.generateSection(
      atTop: atTop,
      items: [
        ui.DecorationListItem(
          title: Text(text.mpPorts),
          subtitle: summary.isEmpty ? null : Text(summary.join(' · ')),
          leading: const ui.GlyphIcon(flapp.AppGlyphs.connections),
          onPressed: edit,
          trailing: ui.TextButton(
            onPressed: edit,
            child: Text(
              forwarding.maxPorts == 1
                  ? text.mpPickSinglePort
                  : text.mpPickPorts,
            ),
          ),
        ),
      ],
      footer: hint,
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
    final fields = widget.live ? _roomFields : _fields.where((f) => !f.room);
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

  Widget _connectionChoice(PluginField field, {bool atTop = false}) {
    final hint = field.hint;
    return Column(
      key: ValueKey(field),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        ui.ListHeader(title: label(field.title), atTop: atTop),
        AbsorbPointer(
          absorbing: !_editable,
          child: ui.SegmentedControl<String>(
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
    final sections = <String, List<Widget>>{};
    for (final field in _fields) {
      if (field.room ||
          field.purpose == 'room_protocol' ||
          field == plugin?.networkMode ||
          plugin?.account?.owns(field.key) == true) {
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
          if (_networkMode case final mode?) _connectionChoice(mode),
          if (plugin.coreAdapter &&
              plugin.usesLan({for (final f in _fields) f.key: values[f.key]!}))
            _adapterSection(context, service, plugin: plugin),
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

  Future<void> _enter() async {
    final fields = _roomFields;
    if (!_canEnter || !_validate(fields)) return;
    if (_lockedRoom &&
        fields.any(
          (field) =>
              field.purpose == 'room_password' &&
              values[field.key]!.trim().isEmpty,
        )) {
      showAppError(context, text.mpRoomPassword);
      return;
    }
    if (!service.host &&
        fields.any(
          (field) =>
              field.purpose == 'invite_code' &&
              !field.optional &&
              service.config[field.key]!.trim().isEmpty,
        )) {
      showAppError(context, text.mpInviteNeeded);
      return;
    }
    final ready = await _preparePlayer(context, service);
    if (!mounted || !ready || !_canEnter) return;
    service.start();
    Navigator.pop(context, true);
  }

  Widget _roomForm() {
    final fields = _roomFields;
    final host = service.host;
    final protocol = host && !widget.live ? service.roomProtocol : null;
    final mode = _networkMode;
    final showPorts = !widget.live && host && service.sharingPorts;
    final atTop = protocol == null && mode == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (protocol != null) _connectionChoice(protocol, atTop: true),
        if (mode != null) _connectionChoice(mode, atTop: protocol == null),
        if (showPorts) _portSection(atTop: atTop),
        if (fields.isNotEmpty)
          ui.generateSection(
            atTop: atTop && !showPorts,
            title: widget.live
                ? null
                : host
                ? text.mpLobbySettings
                : widget.listing?['name'] as String? ?? text.mpCode,
            items: [
              for (final field in fields)
                if (field.purpose != 'invite_code')
                  _field(field)
                else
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
            onPressed: _canEnter ? _enter : null,
            child: Text(host ? text.mpHost : text.mpJoin),
          ),
        ],
      ),
    );
  }

  List<Widget> _content() {
    if (widget.settings != null) return [_preferences()];
    final plugin = service.plugin!;
    if (widget.live) return [_roomForm()];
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
      _roomForm(),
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
