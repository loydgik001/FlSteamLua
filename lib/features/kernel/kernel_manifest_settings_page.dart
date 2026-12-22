import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/dialogs.dart' as appui;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'kernel_service.dart';

class KernelManifestSettingsPage extends StatefulWidget {
  const KernelManifestSettingsPage({super.key, required this.service});

  final KernelService service;

  @override
  State<KernelManifestSettingsPage> createState() =>
      _KernelManifestSettingsPageState();
}

class _KernelManifestSettingsPageState
    extends State<KernelManifestSettingsPage> {
  final _customUrl = TextEditingController();
  final _customHeader = TextEditingController();
  KernelManifestMode _mode = KernelManifestMode.builtIn;
  KernelManifestFormat _format = KernelManifestFormat.plain;
  String _provider = '20770407';
  Set<String> _sourceIds = {};
  bool _failover = true;
  bool _loading = true;
  bool _saving = false;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _customUrl.dispose();
    _customHeader.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final value = await widget.service.readManifestSettings();
      if (!mounted) return;
      setState(() {
        _mode = value.mode;
        _provider = value.provider;
        _format = value.format;
        _failover = value.failover;
        _customUrl.text = value.customUrl;
        _customHeader.text = value.customHeader;
        final available = widget.service.manifestCodeSources
            .map((source) => source.id)
            .toSet();
        _sourceIds = value.sourceIds.where(available.contains).toSet();
      });
    } catch (error) {
      if (mounted) setState(() => _loadError = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    final url = _customUrl.text.trim();
    if (_mode == KernelManifestMode.custom &&
        !RegExp(r'\{(?:gid|manifestId)\}').hasMatch(url)) {
      appui.showAppError(context, context.l10n.manifestCustomHint);
      return;
    }
    if (_mode == KernelManifestMode.localProxy && _sourceIds.isEmpty) {
      appui.showAppError(
        context,
        context.l10n.selectAtLeastOneManifestCodeSource,
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.service.saveManifestSettings(
        KernelManifestSettings(
          mode: _mode,
          provider: _provider,
          customUrl: url,
          customHeader: _customHeader.text.trim(),
          format: _format,
          failover: _failover,
          sourceIds: _sourceIds.toList(),
        ),
      );
      if (mounted) {
        appui.showAppSuccess(context, context.l10n.manifestConfigurationSaved);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => flapp.AppScaffold(
    title: context.l10n.manifestSettings,
    isLoading: _loading || _saving,
    actions: [
      IconButton(
        tooltip: context.l10n.save,
        onPressed: _loading || _saving || _loadError != null ? null : _save,
        icon: const ui.GlyphIcon(flapp.AppGlyphs.checkCircle),
      ),
    ],
    body: _loading
        ? const Center(child: ui.ActivityIndicator.page())
        : _loadError != null
        ? ui.NullStatus(
            label: context.l10n.operationFailed,
            description: appui.appErrorText(context, _loadError!),
            illustration: flapp.AppIllustration.error,
            action: Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                ui.TonalButton(
                  glyph: flapp.AppGlyphs.refresh,
                  label: context.l10n.retry,
                  onPressed: _load,
                ),
                ui.TonalButton(
                  label: context.l10n.details,
                  onPressed: () => appui.AppDialogs.alert(
                    context,
                    title: context.l10n.operationFailed,
                    message: '$_loadError',
                  ),
                ),
              ],
            ),
          )
        : ListView(
            padding: ui.Scrollbar.pageContentPadding(
              context,
              top: flapp.pageContentTopInset,
              bottom: 20 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.only(
                  top: ui.segmentedControlOverhangY,
                  bottom: 12,
                ),
                child: ui.SegmentedControl<KernelManifestMode>(
                  segments: [
                    (
                      KernelManifestMode.builtIn,
                      context.l10n.manifestModeBuiltIn,
                    ),
                    (
                      KernelManifestMode.custom,
                      context.l10n.manifestModeCustom,
                    ),
                    (
                      KernelManifestMode.localProxy,
                      context.l10n.manifestModeLocalProxy,
                    ),
                  ],
                  value: _mode,
                  onChanged: _saving
                      ? (_) {}
                      : (value) => setState(() => _mode = value),
                ),
              ),
              ui.generateSection(
                title: _mode == KernelManifestMode.builtIn
                    ? context.l10n.manifestProvider
                    : context.l10n.manifestSettings,
                items: [
                  if (_mode == KernelManifestMode.builtIn)
                    flapp.FormRowSelect<String>(
                      title: context.l10n.manifestProvider,
                      value: _provider,
                      options: [
                        for (final entry in kernelManifestProviders.entries)
                          (entry.key, entry.value),
                      ],
                      onChanged: _saving
                          ? (_) {}
                          : (value) {
                              if (value != null) {
                                setState(() => _provider = value);
                              }
                            },
                    ),
                  if (_mode == KernelManifestMode.custom)
                    flapp.FormRow(
                      title: context.l10n.manifestUrlTemplate,
                      trailing: flapp.FormRowTextField(
                        controller: _customUrl,
                        keyboardType: TextInputType.url,
                        hintText:
                            'https://server/manifest/{appId}/{depotId}/{gid}',
                      ),
                    ),
                  if (_mode == KernelManifestMode.custom)
                    flapp.FormRow(
                      title: context.l10n.manifestHeader,
                      trailing: flapp.FormRowTextField(
                        controller: _customHeader,
                        hintText: 'User-Agent: example',
                      ),
                    ),
                  if (_mode == KernelManifestMode.custom)
                    flapp.FormRowSelect<KernelManifestFormat>(
                      title: context.l10n.manifestFormat,
                      value: _format,
                      options: const [
                        (KernelManifestFormat.plain, 'plain'),
                        (KernelManifestFormat.steamrun, 'steamrun'),
                        (KernelManifestFormat.jsonContent, 'json content'),
                      ],
                      onChanged: _saving
                          ? (_) {}
                          : (value) {
                              if (value != null) {
                                setState(() => _format = value);
                              }
                            },
                    ),
                  if (_mode == KernelManifestMode.localProxy) ...[
                    if (widget.service.manifestCodeSources.isEmpty)
                      ui.DecorationListItem(
                        leading: const ui.GlyphIcon(flapp.AppGlyphs.info),
                        title: Text(context.l10n.noManifestCodeSources),
                        subtitle: Text(
                          context.l10n.manifestLocalProxyDescription,
                        ),
                      )
                    else
                      for (final source in widget.service.manifestCodeSources)
                        flapp.ListItem<bool>.checkbox(
                          key: ValueKey('manifest-code-source-${source.id}'),
                          leading: const ui.GlyphIcon(flapp.AppGlyphs.code),
                          title: Text(source.name),
                          subtitle: Text(
                            source.description.isEmpty
                                ? source.id
                                : source.description,
                          ),
                          value: _sourceIds.contains(source.id),
                          onChanged: _saving
                              ? null
                              : (selected) => setState(() {
                                  if (selected == true) {
                                    _sourceIds.add(source.id);
                                  } else {
                                    _sourceIds.remove(source.id);
                                  }
                                }),
                        ),
                  ],
                  flapp.FormRowSwitch(
                    title: context.l10n.manifestFailover,
                    value: _failover,
                    onChanged: _saving
                        ? (_) {}
                        : (value) => setState(() => _failover = value),
                  ),
                ],
                footer: _mode == KernelManifestMode.localProxy
                    ? context.l10n.manifestLocalProxyDescription
                    : _mode == KernelManifestMode.custom
                    ? context.l10n.manifestCustomHint
                    : null,
              ),
            ],
          ),
  );
}
