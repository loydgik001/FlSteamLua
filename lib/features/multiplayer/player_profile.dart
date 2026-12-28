part of 'multiplayer_page.dart';

Future<bool> _preparePlayer(
  BuildContext context,
  MultiplayerService service,
) async {
  final plugin = service.plugin;
  final hosting = service.host;
  final ready = await service.playerReady();
  if (!context.mounted ||
      !ModalRoute.of(context)!.isCurrent ||
      service.locked ||
      service.plugin != plugin ||
      service.host != hosting) {
    return false;
  }
  if (ready) return true;
  return _showPlayer(context, service, requiredForRoom: true);
}

Future<bool> _showPlayer(
  BuildContext context,
  MultiplayerService service, {
  bool requiredForRoom = false,
}) async {
  final saved = await ui.showModalSideSheet<bool>(
    context: context,
    builder: (_) => _PlayerSheet(service, requiredForRoom: requiredForRoom),
  );
  return saved == true;
}

class _PlayerDisplay {
  _PlayerDisplay(
    BuildContext context,
    MultiplayerService service,
    Map<String, String> values,
  ) {
    final text = context.l10n;
    final provider = service.plugin!.account!;
    final label = _label(context, provider.name);
    anonymous = values[provider.anonymous] == 'true';
    local = provider.mode == AccountMode.profile;
    final showAvatar = service.core?.avatars == true;
    if (anonymous || local) {
      final nickname = values[provider.field]?.trim() ?? '';
      status = anonymous ? text.mpAnonymous : label;
      name = nickname.isEmpty ? status : nickname;
      if (showAvatar && !anonymous) path = values[provider.avatar];
      return;
    }
    final identity = service.identity;
    online = identity?.online == true;
    name = online && identity!.name.isNotEmpty ? identity.name : label;
    status = switch (identity?.online) {
      true => text.mpSignedIn,
      false => text.mpSignedOut,
      null when service.checkingIdentity => text.mpCheckingAccount,
      null => text.mpAccountUnknown,
    };
    if (online && showAvatar) {
      rgba = identity!.rgba;
      url = identity.avatarUrl;
    }
  }

  late final String name, status;
  late final bool local, anonymous;
  bool online = false;
  String? url, path;
  Uint8List? rgba;

  Widget avatar({double size = 36}) {
    if (anonymous || !online && !local) {
      return SizedBox.square(
        dimension: size,
        child: Center(
          child: ui.GlyphIcon(
            anonymous ? flapp.AppGlyphs.eyeOff : flapp.AppGlyphs.account,
            size: size * .72,
          ),
        ),
      );
    }
    return _PlayerAvatar(
      name: name,
      size: size,
      rgba: rgba,
      avatarUrl: url,
      avatarPath: path,
    );
  }
}

class _PlayerButton extends StatefulWidget {
  const _PlayerButton({super.key, required this.service});
  final MultiplayerService service;

  @override
  State<_PlayerButton> createState() => _PlayerButtonState();
}

class _PlayerButtonState extends State<_PlayerButton> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  void _refresh() {
    if (mounted) widget.service.refreshIdentity();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = widget.service;
    final player = _PlayerDisplay(context, service, service.playerDraft);
    final pending =
        !player.anonymous &&
        service.checkingIdentity &&
        service.identity == null;
    return flapp.DashboardIconButton(
      key: const ValueKey('mp-player-profile'),
      glyph: flapp.AppGlyphs.account,
      selected: player.online,
      iconSize: 28,
      icon: pending
          ? const ui.ActivityIndicator(size: 18)
          : player.avatar(size: 28),
      tooltip: {
        context.l10n.mpPlayerProfile,
        _label(context, service.plugin!.account!.name),
        player.name,
        player.status,
      }.join(' · '),
      onPressed: service.locked && !service.accountBusy
          ? null
          : () => _showPlayer(context, service),
    );
  }
}

class _PlayerSheet extends StatefulWidget {
  const _PlayerSheet(this.service, {required this.requiredForRoom});
  final MultiplayerService service;
  final bool requiredForRoom;

  @override
  State<_PlayerSheet> createState() => _PlayerSheetState();
}

class _PlayerSheetState extends State<_PlayerSheet> {
  MultiplayerService get service => widget.service;
  AppLocalizations get text => context.l10n;
  late final plugin = service.plugin!;
  late final provider = plugin.account!;
  late final draft = service.playerDraft;
  bool get anonymous => draft[provider.anonymous] == 'true';
  bool get useAccount => !anonymous && provider.mode != AccountMode.profile;

  Future<void> _save() async {
    if (service.locked) return;
    final values = {...draft};
    if (useAccount) {
      values.remove(provider.field);
    } else if (provider.field case final key?) {
      final field = plugin.playerFields.firstWhere((field) => field.key == key);
      final name = values[key]!.trim();
      if ((!field.optional && name.isEmpty) || utf8.encode(name).length > 256) {
        showAppError(context, text.mpPlayerNameInvalid);
        return;
      }
      values[key] = name;
    }
    if (values.isNotEmpty && !await service.savePlayer(values)) return;
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _pickAvatar(PluginField field) async {
    final path = await _pickPluginFile(context, field);
    if (!mounted || path == null) return;
    setState(() => draft[field.key] = path);
  }

  Widget _edit(PluginField field) {
    final label = _label(context, field.title);
    final hint = field.hint == null ? null : _label(context, field.hint!);
    final value = draft[field.key]!;
    void update(String next) => setState(() => draft[field.key] = next);
    final enabled = !service.locked;
    if (field.key == provider.anonymous) {
      return flapp.FormRow(
        title: label,
        help: hint,
        trailing: ui.Switch(
          value: anonymous,
          semanticLabel: label,
          onChanged: !enabled
              ? null
              : (value) {
                  update(value.toString());
                  if (!value) service.refreshIdentity(previewAccount: true);
                },
        ),
      );
    }
    if (field.key == provider.avatar) {
      return ui.DecorationListItem(
        title: Text(label),
        subtitle: hint == null ? null : Text(hint),
        onPressed: enabled ? () => _pickAvatar(field) : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (field.optional && value.isNotEmpty)
              ui.IconButton(
                tooltip: text.clear,
                onPressed: enabled ? () => update('') : null,
                icon: const ui.GlyphIcon(flapp.AppGlyphs.removeCircle),
              ),
            ui.IconButton(
              tooltip: text.mpPickPng,
              onPressed: enabled ? () => _pickAvatar(field) : null,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.photos),
            ),
          ],
        ),
      );
    }
    return flapp.FormRow(
      title: label,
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

  Widget _account(bool online) => ui.generateSection(
    title: text.mpAccount,
    items: [
      ui.DecorationListItem(
        leading: MultiplayerPluginIcon(plugin: plugin),
        title: Text(_label(context, provider.name)),
        subtitle: service.authorization == null ? null : Text(text.mpLoginWait),
        trailing: service.accountBusy
            ? ui.TextButton(
                onPressed: service.cancelAccount,
                child: Text(text.cancel),
              )
            : online && provider.mode == AccountMode.client
            ? null
            : ui.TextButton(
                onPressed: service.locked || service.checkingIdentity
                    ? null
                    : () => service.accountAction(online ? 'logout' : 'login'),
                child: Text(online ? text.signOut : text.signIn),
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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) {
      final player = _PlayerDisplay(context, service, draft);
      final fields = plugin.playerFields.where(
        (field) => field.when.entries.every(
          (entry) => draft[entry.key] == entry.value,
        ),
      );
      final needsAccount =
          widget.requiredForRoom && useAccount && !player.online;
      return flapp.SideSheetScaffold(
        title: text.mpPlayerProfile,
        isLoading:
            service.saving ||
            service.accountBusy ||
            (useAccount && service.checkingIdentity),
        fadeBottom: false,
        actions: [
          if (useAccount)
            flapp.SideSheetHeaderButton(
              tooltip: text.mpCheck,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.refresh),
              onPressed: service.locked || service.checkingIdentity
                  ? null
                  : () => service.accountAction('account'),
            ),
        ],
        body: Column(
          children: [
            Expanded(
              child: flapp.FadeEdge(
                side: flapp.FadeEdgeSide.bottom,
                child: ListView(
                  padding: _sheetPadding,
                  children: [
                    _MemberPlate(
                      name: player.name,
                      subtitle: player.status,
                      avatar: player.avatar(),
                      appearance: _RoomAppearance.read(service.settings),
                    ),
                    if (fields.isNotEmpty) ...[
                      const ui.ListSectionGap(),
                      ui.generateGroup([
                        for (final field in fields) _edit(field),
                      ]),
                    ],
                    if (useAccount) _account(player.online),
                  ],
                ),
              ),
            ),
            if (draft.isNotEmpty || widget.requiredForRoom)
              _SaveBar(
                label: widget.requiredForRoom ? text.continueLabel : text.save,
                onSave: service.locked || needsAccount ? null : _save,
              ),
          ],
        ),
      );
    },
  );
}
