import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../core/settings_store.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../library/local_game_picker.dart';
import '../steam_protocol/steam_protocol_service.dart';

Future<void> showCustomStatusSheet(
  BuildContext context, {
  required SteamProtocolService service,
  required SettingsStore settings,
}) => ui.showFormSheet<void>(
  context: context,
  builder: (_) => CustomStatusSheet(service: service, settings: settings),
);

class CustomStatusSheet extends StatefulWidget {
  const CustomStatusSheet({
    super.key,
    required this.service,
    required this.settings,
  });
  final SteamProtocolService service;
  final SettingsStore settings;

  @override
  State<CustomStatusSheet> createState() => _CustomStatusSheetState();
}

class _CustomStatusSheetState extends State<CustomStatusSheet> {
  late final TextEditingController _text;
  late final TextEditingController _appId;
  late bool _ownedApp;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final active = widget.service.customStatus;
    final appId =
        active?.appId ?? widget.settings.get<int>('customStatusAppId', 0);
    _ownedApp = appId > 0;
    _appId = TextEditingController(text: appId > 0 ? '$appId' : '');
    _text = TextEditingController(
      text: active?.text ?? widget.settings.get<String>('customStatusText', ''),
    );
  }

  @override
  void dispose() {
    _text.dispose();
    _appId.dispose();
    super.dispose();
  }

  int? _validate() {
    final appId = _ownedApp ? int.tryParse(_appId.text.trim()) : 0;
    if (appId == null ||
        appId < 0 ||
        appId > 0xffffff ||
        (_ownedApp && appId == 0)) {
      setState(() => _error = context.l10n.customStatusInvalidApp);
      return null;
    }
    if (_text.text.trim().isEmpty) {
      setState(() => _error = context.l10n.customStatusTextRequired);
      return null;
    }
    return appId;
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on SteamCustomStatusException catch (error) {
      if (!mounted) return;
      setState(
        () => _error = switch (error.code) {
          'notConnected' => context.l10n.customStatusConnectFirst,
          'playingElsewhere' => context.l10n.customStatusPlayingElsewhere,
          'invalidAppId' => context.l10n.customStatusInvalidApp,
          'emptyText' => context.l10n.customStatusTextRequired,
          _ => appui.appErrorText(context, error),
        },
      );
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _connect() => _run(() async {
    if (!await widget.service.prepareCustomStatus() && mounted) {
      setState(() => _error = context.l10n.customStatusLoginRequired);
    }
  });

  Future<void> _draft() async {
    final appId = _validate();
    if (appId == null) return;
    await _run(() async {
      await widget.settings.set('customStatusAppId', appId);
      await widget.settings.set('customStatusText', _text.text.trim());
      if (mounted) {
        appui.showAppSuccess(context, context.l10n.customStatusDraftSaved);
      }
    });
  }

  Future<void> _start() async {
    final appId = _validate();
    if (appId == null) return;
    await _run(() async {
      await widget.service.setCustomStatus(
        appId: appId,
        text: _text.text.trim(),
      );
      if (mounted) {
        appui.showAppSuccess(context, context.l10n.customStatusStarted);
      }
    });
  }

  Future<void> _stop() => _run(() async {
    await widget.service.stopCustomStatus();
    if (mounted) {
      appui.showAppSuccess(context, context.l10n.customStatusStopped);
    }
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.service,
    builder: (context, _) {
      final texts = context.l10n;
      final service = widget.service;
      final active = service.customStatus;
      final connected =
          service.isLoggedOn && service.currentAccountName != null;
      return flapp.FormPage(
        title: texts.customStatusTitle,
        sectioned: !service.isPlayingBlocked,
        error: _error,
        saving: _busy,
        canSave: !_busy && connected && !service.isPlayingBlocked,
        saveLabel: active == null
            ? texts.customStatusStart
            : texts.customStatusUpdate,
        onSave: _start,
        actions: [
          flapp.FormPageAction(
            glyph: flapp.AppGlyphs.export,
            tooltip: texts.customStatusSaveDraft,
            onPressed: _busy ? null : _draft,
          ),
          if (active != null)
            flapp.FormPageAction(
              glyph: flapp.AppGlyphs.block,
              tooltip: texts.customStatusStop,
              onPressed: _busy ? null : _stop,
            ),
        ],
        children: [
          if (service.isPlayingBlocked)
            ui.ListFooter(text: texts.customStatusPlayingElsewhere),
          ui.generateSection(
            items: [
              ui.DecorationListItem(
                key: const ValueKey('custom-status-account'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.profiles),
                title: Text(texts.steamAccount),
                subtitle: Text(
                  service.currentAccountName ?? texts.customStatusConnectFirst,
                ),
                onPressed: connected || _busy ? null : _connect,
                trailing: connected
                    ? null
                    : IconButton(
                        key: const ValueKey('custom-status-connect'),
                        tooltip: texts.customStatusConnect,
                        icon: const ui.GlyphIcon(flapp.AppGlyphs.connections),
                        onPressed: _busy ? null : _connect,
                      ),
              ),
              ui.DecorationListItem(
                title: Text(texts.status),
                subtitle: active == null
                    ? null
                    : Text(
                        '${active.text}${active.appId == 0 ? '' : ' · AppID ${active.appId}'}',
                      ),
                trailing: ui.MetaChip(
                  label: active == null
                      ? texts.customStatusInactive
                      : texts.customStatusActive,
                ),
              ),
            ],
          ),
          ui.generateSection(
            items: [
              flapp.FormRowSelect<bool>(
                key: const ValueKey('custom-status-mode'),
                title: texts.customStatusMode,
                value: _ownedApp,
                options: [
                  (false, texts.customStatusNonSteam),
                  (true, texts.customStatusOwnedApp),
                ],
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _ownedApp = value!),
              ),
              if (_ownedApp)
                flapp.FormRow(
                  title: 'AppID',
                  trailing: AppIdPickerField(
                    key: const ValueKey('custom-status-app-id'),
                    controller: _appId,
                    enabled: !_busy,
                    keyboardType: TextInputType.number,
                  ),
                ),
              flapp.FormRow(
                title: texts.customStatusDisplayText,
                trailing: flapp.FormRowTextField(
                  key: const ValueKey('custom-status-text'),
                  controller: _text,
                  enabled: !_busy,
                ),
              ),
            ],
            footer: texts.customStatusHint,
          ),
        ],
      );
    },
  );
}
