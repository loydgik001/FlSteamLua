import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../core/settings_store.dart';
import '../../core/task_center.dart';
import 'network_preferences.dart';
import 'network_proxy.dart';
import 'network_probe_sheet.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

class NetworkSettingsPage extends StatefulWidget {
  const NetworkSettingsPage({
    super.key,
    required this.settings,
    required this.tasks,
  });

  final SettingsStore settings;
  final TaskCenter tasks;

  @override
  State<NetworkSettingsPage> createState() => _NetworkSettingsPageState();
}

class _NetworkSettingsPageState extends State<NetworkSettingsPage> {
  late final NetworkPreferences _preferences;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _preferences = NetworkPreferences(widget.settings);
    widget.settings.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.settings.removeListener(_changed);
    _preferences.dispose();
    super.dispose();
  }

  Future<void> _save(Future<void> Function() action) async {
    setState(() => _saving = true);
    try {
      await action();
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editCustomMirror() async {
    final value = await ui.showFloatingDialog<String>(
      context: context,
      child: Builder(
        builder: (context) => ui.InputDialog(
          title: context.l10n.customGithubMirror,
          value: _preferences.customMirror,
          hintText: context.l10n.githubMirrorHint,
        ),
      ),
    );
    if (value == null || !mounted) return;
    if (NetworkPreferences.normalizeMirror(value) == null) {
      appui.showAppError(context, context.l10n.githubMirrorHint);
      return;
    }
    await _save(
      () => _preferences.setMirror(
        NetworkPreferences.customMirrorId,
        custom: value,
      ),
    );
  }

  Future<void> _selectMirror(String? value) async {
    if (value == null) return;
    if (value == NetworkPreferences.customMirrorId) {
      await _editCustomMirror();
      return;
    }
    await _save(() => _preferences.setMirror(value));
  }

  String _proxyModeLabel(BuildContext context, DartProxyMode mode) =>
      switch (mode) {
        DartProxyMode.system => context.l10n.followWindowsProxy,
        DartProxyMode.manual => context.l10n.manualProxy,
        DartProxyMode.direct => context.l10n.directConnection,
      };

  Future<void> _selectProxyMode(String? value) async {
    if (value == null) return;
    final mode = DartProxyMode.values.firstWhere((mode) => mode.name == value);
    if (mode == DartProxyMode.manual &&
        DartProxySettings.normalizeManualProxy(_preferences.manualProxy) ==
            null) {
      await _editManualProxy(activate: true);
      return;
    }
    await _save(() => _preferences.setProxyMode(mode));
  }

  Future<void> _editManualProxy({bool activate = false}) async {
    final value = await ui.showFloatingDialog<String>(
      context: context,
      child: Builder(
        builder: (context) => ui.InputDialog(
          title: context.l10n.proxyUrl,
          value: _preferences.manualProxy,
          hintText: context.l10n.proxyUrlHint,
        ),
      ),
    );
    if (value == null || !mounted) return;
    if (DartProxySettings.normalizeManualProxy(value) == null) {
      appui.showAppError(context, context.l10n.proxyUrlHint);
      return;
    }
    await _save(() async {
      await _preferences.setManualProxy(value);
      if (activate) {
        await _preferences.setProxyMode(DartProxyMode.manual);
      }
    });
  }

  Widget _info(String id, String message) => ui.Tooltip(
    key: ValueKey(id),
    message: message,
    triggerMode: TooltipTriggerMode.tap,
    preferBelow: false,
    child: const Padding(
      padding: EdgeInsets.all(10),
      child: ui.GlyphIcon(flapp.AppGlyphs.info, size: 18),
    ),
  );

  Widget _section({
    required String title,
    required String infoId,
    required String info,
    required Iterable<Widget> items,
  }) => Column(
    children: [
      ui.ListHeader(title: title, trailing: _info(infoId, info)),
      ui.generateGroup(items),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final busy = _saving;
    final coverSource = NetworkPreferences.coverSources.firstWhere(
      (source) => source.id == _preferences.coverSourceId,
    );
    return flapp.AppScaffold(
      title: context.l10n.networkAndDownloadSources,
      body: ListView(
        padding: ui.Scrollbar.pageContentPadding(
          context,
          top: flapp.pageContentTopInset,
          bottom: 20 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _section(
            title: context.l10n.proxySettings,
            infoId: 'proxy-settings-info',
            info: context.l10n.proxySettingsDescription,
            items: [
              flapp.ListItem<String>.options(
                key: const ValueKey('proxy-mode-selector'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.link, size: 20),
                title: Text(context.l10n.dartHttpProxy),
                options: [for (final mode in DartProxyMode.values) mode.name],
                value: _preferences.proxyMode.name,
                textBuilder: (value) => _proxyModeLabel(
                  context,
                  DartProxyMode.values.firstWhere((mode) => mode.name == value),
                ),
                onChanged: busy ? null : _selectProxyMode,
              ),
              if (_preferences.proxyMode == DartProxyMode.manual)
                ui.DecorationListItem(
                  key: const ValueKey('manual-proxy-url'),
                  leading: const ui.GlyphIcon(
                    flapp.AppGlyphs.settings,
                    size: 20,
                  ),
                  title: Text(context.l10n.proxyUrl),
                  subtitle: Text(
                    _preferences.manualProxy.isEmpty
                        ? context.l10n.notConfigured
                        : _preferences.manualProxy,
                  ),
                  onPressed: busy ? null : _editManualProxy,
                  trailing: IconButton(
                    tooltip: context.l10n.edit,
                    onPressed: busy ? null : _editManualProxy,
                    icon: const ui.GlyphIcon(flapp.AppGlyphs.edit, size: 18),
                  ),
                ),
            ],
          ),
          _section(
            title: context.l10n.scrapeSource,
            infoId: 'scrape-source-info',
            info: context.l10n.scrapeSourceDescription,
            items: [
              flapp.ListItem<String>.options(
                key: const ValueKey('cover-source-selector'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.photos, size: 20),
                title: Text(context.l10n.preferredSource),
                options: [
                  for (final source in NetworkPreferences.coverSources)
                    source.id,
                ],
                value: coverSource.id,
                textBuilder: (id) => NetworkPreferences.coverSources
                    .firstWhere((source) => source.id == id)
                    .selectionLabel(context.l10n),
                onChanged: busy
                    ? null
                    : (value) =>
                          _save(() => _preferences.setCoverSource(value)),
              ),
              ui.DecorationListItem(
                key: const ValueKey('test-cover-sources'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.speed, size: 20),
                title: Text(context.l10n.testCoverSources),
                onPressed: () => showCoverProbeSheet(
                  context: context,
                  preferences: _preferences,
                  tasks: widget.tasks,
                ),
              ),
            ],
          ),
          _section(
            title: context.l10n.githubDownloads,
            infoId: 'github-downloads-info',
            info: [
              if (_preferences.mirrorSelection ==
                  NetworkPreferences.smartMirrorId)
                context.l10n.githubMirrorSmartDescription,
              context
                  .l10n
                  .mirrorsApplyOnlyToAnonymousPublicGithubFileDownloadsSignInApiTokenAndCredentialBearin,
            ].join('\n\n'),
            items: [
              flapp.ListItem<String>.options(
                key: const ValueKey('github-mirror-selector'),
                leading: const ui.GlyphIcon(
                  flapp.AppGlyphs.cloudDownload,
                  size: 20,
                ),
                title: Text(context.l10n.preferredPublicDownloadSource),
                options: NetworkPreferences.mirrorOptions,
                value: _preferences.mirrorSelection,
                textBuilder: (host) => switch (host) {
                  NetworkPreferences.smartMirrorId =>
                    context.l10n.githubMirrorSmart,
                  'direct' => context.l10n.directGithub,
                  NetworkPreferences.customMirrorId =>
                    _preferences.customMirror.isEmpty
                        ? context.l10n.customGithubMirror
                        : _preferences.customMirror,
                  _ => host,
                },
                onChanged: busy ? null : (value) => _selectMirror(value),
              ),
              if (_preferences.mirrorSelection ==
                  NetworkPreferences.customMirrorId)
                ui.DecorationListItem(
                  key: const ValueKey('custom-github-mirror'),
                  leading: const ui.GlyphIcon(flapp.AppGlyphs.link, size: 20),
                  title: Text(context.l10n.customGithubMirror),
                  subtitle: Text(
                    _preferences.customMirror.isEmpty
                        ? context.l10n.notConfigured
                        : _preferences.customMirror,
                  ),
                  onPressed: busy ? null : _editCustomMirror,
                  trailing: IconButton(
                    tooltip: context.l10n.edit,
                    onPressed: busy ? null : _editCustomMirror,
                    icon: const ui.GlyphIcon(flapp.AppGlyphs.edit, size: 18),
                  ),
                ),
              ui.DecorationListItem(
                key: const ValueKey('test-github-mirrors'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.speed, size: 20),
                title: Text(context.l10n.testPublicDownloadSources),
                onPressed: () => showMirrorProbeSheet(
                  context: context,
                  preferences: _preferences,
                  tasks: widget.tasks,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
