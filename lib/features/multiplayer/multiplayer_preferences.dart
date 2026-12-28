part of 'multiplayer_page.dart';

Future<void> _coreSettings(BuildContext context, MultiplayerService service) =>
    ui.showModalSideSheet<void>(
      context: context,
      builder: (_) => _CoreSettings(service),
    );

Widget _adapterSection(
  BuildContext context,
  MultiplayerService service, {
  MultiplayerPlugin? plugin,
}) {
  final text = context.l10n;
  return ui.generateSection(
    title: plugin == null ? text.mpVirtualLan : null,
    items: [
      ui.DecorationListItem(
        leading: const ui.GlyphIcon(flapp.AppGlyphs.connections),
        title: Text(text.mpAdapter),
        subtitle: Text(text.mpAdapterHint),
        trailing: const ui.GlyphIcon(flapp.AppGlyphs.chevronForward),
        onPressed: service.saving
            ? null
            : () => _showSettings(
                context,
                service,
                target: _SettingsTarget.adapter,
              ),
      ),
    ],
    footer: [
      text.mpAdapterShared,
      if (plugin?.defaultMtu case final mtu?) text.mpAdapterMtu(mtu),
    ].join(' '),
  );
}

class _CoreSettings extends StatefulWidget {
  const _CoreSettings(this.service);
  final MultiplayerService service;
  @override
  State<_CoreSettings> createState() => _CoreSettingsState();
}

class _CoreSettingsState extends State<_CoreSettings> {
  late final draft = MultiplayerPreferences.fromJson(
    widget.service.core!.toJson(),
  );

  Future<void> _save() async {
    if (!validPortExclusions(draft.excludeTcp) ||
        !validPortExclusions(draft.excludeUdp)) {
      showAppError(context, context.l10n.mpPickerExcludeInvalid);
      return;
    }
    if (await widget.service.savePreferences(draft) && mounted) {
      showAppSuccess(context, context.l10n.mpSaved);
      Navigator.pop(context);
    }
  }

  Widget _switch(String title, bool value, ValueChanged<bool> edit) =>
      ui.DecorationListItem(
        title: Text(title),
        onPressed: () => setState(() => edit(!value)),
        trailing: ui.Switch(
          semanticLabel: title,
          value: value,
          onChanged: (v) => setState(() => edit(v)),
        ),
      );

  Widget _exclude(String title, String value, ValueChanged<String> edit) =>
      flapp.FormRow(
        title: title,
        help: context.l10n.mpPickerExcludeInvalid,
        trailing: flapp.FormRowTextField(
          initialValue: value,
          hintText: '80, 9000-9010',
          onChanged: edit,
          autocorrect: false,
          enableSuggestions: false,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final text = context.l10n;
    final service = widget.service;
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) => flapp.SideSheetScaffold(
        title: text.mpCoreSettings,
        isLoading: service.saving,
        fadeBottom: false,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: AbsorbPointer(
                absorbing: service.saving,
                child: flapp.FadeEdge(
                  side: flapp.FadeEdgeSide.bottom,
                  child: ListView(
                    padding: _sheetPadding,
                    children: [
                      ui.generateSection(
                        atTop: true,
                        title: text.mpInterface,
                        items: [
                          ui.DecorationListItem(
                            leading: const ui.GlyphIcon(
                              flapp.AppGlyphs.palette,
                            ),
                            title: Text(text.mpAppearance),
                            trailing: const ui.GlyphIcon(
                              flapp.AppGlyphs.chevronForward,
                            ),
                            onPressed: () => _showAppearance(context, service),
                          ),
                          _switch(
                            text.mpStatusBar,
                            draft.showStatus,
                            (v) => draft.showStatus = v,
                          ),
                          _switch(
                            text.mpAvatars,
                            draft.avatars,
                            (v) => draft.avatars = v,
                          ),
                          _switch(
                            text.mpRemember,
                            draft.history,
                            (v) => draft.history = v,
                          ),
                        ],
                      ),
                      ui.generateSection(
                        title: text.mpHost,
                        items: [
                          _switch(
                            text.mpRememberRoom,
                            draft.rememberRoom,
                            (v) => draft.rememberRoom = v,
                          ),
                          flapp.FormRowSelect<String>(
                            title: text.mpRememberPorts,
                            enabled: draft.rememberRoom,
                            value: draft.rememberRoom
                                ? draft.rememberPorts
                                : 'none',
                            options: [
                              ('all', text.mpRememberAll),
                              ('manual', text.mpRememberManual),
                              ('tracked', text.mpRememberTracked),
                              ('none', text.mpRememberNone),
                            ],
                            onChanged: (v) =>
                                setState(() => draft.rememberPorts = v!),
                          ),
                          _switch(
                            text.mpLibraryTrack,
                            draft.trackGame,
                            (v) => draft.trackGame = v,
                          ),
                        ],
                      ),
                      ui.generateSection(
                        title: text.mpTrackSettings,
                        items: [
                          _switch(
                            text.mpPickerHideTemporary,
                            draft.hideTemporary,
                            (v) => draft.hideTemporary = v,
                          ),
                          flapp.FormRowSelect<int>(
                            title: text.mpTrackSeconds,
                            value: draft.trackSeconds,
                            options: [
                              for (final n in const [1, 2, 3, 5, 10, 15, 30])
                                (n, n.toString()),
                            ],
                            onChanged: (v) =>
                                setState(() => draft.trackSeconds = v!),
                          ),
                          _exclude(
                            text.mpExcludeTCP,
                            draft.excludeTcp,
                            (v) => draft.excludeTcp = v,
                          ),
                          _exclude(
                            text.mpExcludeUDP,
                            draft.excludeUdp,
                            (v) => draft.excludeUdp = v,
                          ),
                        ],
                        footer: [
                          text.mpTrackNote,
                          if (service.phase != RoomPhase.idle) text.mpNextRoom,
                        ].join(' '),
                      ),
                      _adapterSection(context, service),
                    ],
                  ),
                ),
              ),
            ),
            _SaveBar(onSave: service.saving ? null : _save),
          ],
        ),
      ),
    );
  }
}

class _SaveBar extends StatelessWidget {
  const _SaveBar({required this.onSave, this.label});
  final VoidCallback? onSave;
  final String? label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        ui.TextButton(
          onPressed: onSave == null ? null : () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        ui.FilledButton(
          onPressed: onSave,
          child: Text(label ?? context.l10n.save),
        ),
      ],
    ),
  );
}

class _RelayPicker extends StatefulWidget {
  const _RelayPicker({
    required this.service,
    required this.field,
    required this.selected,
    required this.anonymous,
  });
  final bool anonymous;
  final MultiplayerService service;
  final PluginField field;
  final String selected;
  @override
  State<_RelayPicker> createState() => _RelayPickerState();
}

class _RelayPickerState extends State<_RelayPicker> {
  @override
  void dispose() {
    widget.service.cancelMeasurement();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.service.relays.isEmpty) {
        widget.service.measureRelays(asGuest: widget.anonymous);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = context.l10n;
    final service = widget.service;
    final colors = ui.Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) => flapp.SideSheetScaffold(
        title: _label(context, widget.field.title),
        isLoading: service.measuring,
        actions: [
          flapp.SideSheetHeaderButton(
            tooltip: text.mpMeasure,
            icon: const ui.GlyphIcon(flapp.AppGlyphs.refresh),
            onPressed: service.measuring
                ? null
                : () => service.measureRelays(asGuest: widget.anonymous),
          ),
        ],
        body: ListView(
          padding: _sheetPadding,
          children: [
            ui.generateSection(
              atTop: true,
              footer: widget.field.hint == null
                  ? null
                  : _label(context, widget.field.hint!),
              items: [
                ui.DecorationListItem(
                  leading: const ui.GlyphIcon(flapp.AppGlyphs.wifi),
                  title: Text(text.auto),
                  trailing: widget.selected == widget.field.initial
                      ? ui.GlyphIcon(
                          flapp.AppGlyphs.check,
                          color: colors.primary,
                        )
                      : null,
                  onPressed: () => Navigator.pop(context, widget.field.initial),
                ),
              ],
            ),
            if (service.relays.isNotEmpty)
              ui.generateSection(
                items: [
                  for (final relay in service.relays)
                    ui.DecorationListItem(
                      leading: ui.GlyphIcon(
                        flapp.AppGlyphs.speed,
                        color: switch (relay.ping) {
                          null => colors.onSurfaceVariant,
                          < 80 => colors.success,
                          < 160 => colors.warning,
                          _ => colors.error,
                        },
                      ),
                      title: Text(relay.name),
                      subtitle: relay.name == relay.id
                          ? null
                          : Text(relay.id.toUpperCase()),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 12,
                        children: [
                          Text(
                            relay.ping == null
                                ? text.mpNoPing
                                : '${relay.ping} ms',
                          ),
                          if (widget.selected == relay.id)
                            ui.GlyphIcon(
                              flapp.AppGlyphs.check,
                              color: colors.primary,
                            ),
                        ],
                      ),
                      onPressed: () => Navigator.pop(context, relay.id),
                    ),
                ],
              )
            else if (service.measuring)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: ui.ActivityIndicator()),
              )
            else
              ui.NullStatus(
                scrollable: false,
                illustration: flapp.AppIllustration.data,
                label: text.mpNoRelays,
              ),
          ],
        ),
      ),
    );
  }
}
