import 'dart:async';
import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../app/feedback.dart';
import '../../app/presentation/dialogs.dart';
import '../../app/widgets.dart' show showAction;
import '../../l10n/localization.dart';
import 'multiplayer_service.dart';
import 'plugin_icon.dart';
import 'plugin_installer.dart';

typedef _PluginRow = ({int index, MultiplayerPlugin plugin});

bool _isVersionTag(String? version, String tag) {
  String normalized(String value) => value.replaceFirst(RegExp('^[vV]'), '');
  return version != null && normalized(version) == normalized(tag);
}

class PluginManagerPage extends StatefulWidget {
  const PluginManagerPage({
    super.key,
    required this.service,
    required this.onSettings,
  });

  final MultiplayerService service;
  final Future<void> Function(MultiplayerPlugin) onSettings;

  @override
  State<PluginManagerPage> createState() => _PluginManagerPageState();
}

class _PluginManagerPageState extends State<PluginManagerPage> {
  MultiplayerService get service => widget.service;
  AppLocalizations get text => context.l10n;
  late final _installer = PluginInstaller(service);
  late bool _installing = _installer.busy;
  Map<MultiplayerPlugin, PluginOrigin> _origins = {};
  List<MultiplayerPlugin>? _catalog;
  late List<_PluginRow> _builtin, _external;
  final _dragging = ValueNotifier(false);
  bool _showExternal = false;
  bool _busy = false;
  bool get _locked => _busy || _installing || service.locked;
  bool get _active =>
      TickerMode.valuesOf(context).enabled &&
      (ModalRoute.isCurrentOf(context) ?? true);

  @override
  void initState() {
    super.initState();
    service.addListener(_syncCatalog);
    service.tasks.addListener(_syncTask);
    _syncCatalog();
  }

  @override
  void dispose() {
    service.removeListener(_syncCatalog);
    service.tasks.removeListener(_syncTask);
    _dragging.dispose();
    super.dispose();
  }

  void _syncTask() {
    final busy = _installer.busy;
    if (busy != _installing) setState(() => _installing = busy);
  }

  Future<void> _syncCatalog() async {
    final plugins = service.plugins;
    if (identical(_catalog, plugins)) return;
    _catalog = plugins;
    _builtin = [];
    _external = [];
    for (final plugin in plugins) {
      final group = _installer.isExternal(plugin) ? _external : _builtin;
      group.add((index: group.length, plugin: plugin));
    }
    final origins = <MultiplayerPlugin, PluginOrigin>{};
    for (final row in _external) {
      final plugin = row.plugin;
      try {
        final origin = await _installer.origin(plugin);
        if (origin != null) origins[plugin] = origin;
      } on FileSystemException catch (error) {
        if (mounted) showAppError(context, error);
      }
    }
    if (mounted && identical(_catalog, plugins)) {
      setState(() => _origins = origins);
    }
  }

  Future<T?> _run<T>(Future<T> Function() action) async {
    if (!mounted || _locked) return null;
    setState(() => _busy = true);
    try {
      return await action();
    } catch (error) {
      if (!mounted) return null;
      showAppError(context, switch (error) {
        MultiplayerFailure(code: 'manifest') => text.mpPackageInvalid,
        MultiplayerFailure(code: 'runtime') => text.mpRuntimeError,
        _ => error,
      });
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _label(PluginLabel label) =>
      label.get(Localizations.localeOf(context).languageCode);

  ConfirmPlugin get _confirm {
    // The download can outlive this route. Trust is still confirmed before commit.
    final root = Navigator.of(context, rootNavigator: true).overlay!;
    return (preview) async {
      if (!root.mounted) return false;
      final accepted = await AppDialogs.show<bool>(
        root.context,
        _PluginInstallDialog(preview),
      );
      return accepted == true;
    };
  }

  void _result(PluginInstallResult result) {
    if (!mounted || result == PluginInstallResult.cancelled) return;
    if (result == PluginInstallResult.current) {
      showAppFeedback(context, text.mpPluginCurrent);
      return;
    }
    if (service.error == null) {
      if (result == PluginInstallResult.installed) {
        setState(() => _showExternal = true);
      }
      showAppSuccess(
        context,
        result == PluginInstallResult.installed
            ? text.mpInstalled
            : text.mpUpdated,
      );
    }
  }

  Future<void> _github([MultiplayerPlugin? plugin]) => _run(() async {
    final input =
        _origins[plugin]?.repository.slug ??
        await AppDialogs.input(
          context,
          title: text.mpInstallGithub,
          hintText: 'https://github.com/owner/repo',
          keyboardType: TextInputType.url,
        );
    if (input == null || !mounted) return;
    final result = await _installer.installGithub(
      input,
      target: plugin,
      confirm: _confirm,
    );
    _result(result);
  });

  Future<void> _local({required bool directory, MultiplayerPlugin? target}) =>
      _run(() async {
        final path = directory
            ? await FilePicker.platform.getDirectoryPath(
                dialogTitle: text.mpInstallDirectory,
              )
            : (await FilePicker.platform.pickFiles(
                dialogTitle: text.mpInstallZip,
                type: FileType.custom,
                allowedExtensions: ['zip'],
              ))?.files.single.path;
        if (!mounted || path == null) return;
        await _installLocal(path, target: target);
      });

  Future<PluginInstallResult> _installLocal(
    String path, {
    MultiplayerPlugin? target,
  }) async {
    final result = await _installer.installLocal(
      path,
      target: target,
      confirm: _confirm,
    );
    _result(result);
    return result;
  }

  Future<void> _drop(DropDoneDetails details) async {
    _dragging.value = false;
    final paths = details.files.map((file) => file.path).toSet();
    for (final path in paths) {
      if (!mounted || _locked || !_active) return;
      final result = await _run(() => _installLocal(path));
      if (!mounted ||
          result == PluginInstallResult.cancelled ||
          service.error != null) {
        return;
      }
    }
  }

  Future<void> _uninstall(MultiplayerPlugin plugin) => _run(() async {
    final confirmed = await AppDialogs.confirm(
      context,
      title: text.mpUninstallPlugin,
      message: [
        text.mpUninstallWarning,
        _label(plugin.name),
        p.dirname(plugin.path),
      ].join('\n\n'),
      confirmText: text.uninstall,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    await _installer.uninstall(plugin);
    if (mounted && service.error == null) {
      showAppSuccess(context, text.mpUninstalled);
    }
  });

  Future<void> _openFolder(String path) => showAction(context, () async {
    final folder = await Directory(path).create(recursive: true);
    await Process.start('explorer.exe', [
      folder.path,
    ], mode: ProcessStartMode.detached);
  });

  List<ui.PopupMenuItem> _sources([MultiplayerPlugin? target]) => [
    ui.PopupMenuItem(
      glyph: flapp.AppGlyphs.branch,
      label: text.mpInstallGithub,
      subtitle: target == null ? text.mpInstallGithubHint : null,
      onPressed: () => _github(target),
    ),
    ui.PopupMenuItem(
      glyph: flapp.AppGlyphs.importFile,
      label: text.mpInstallZip,
      onPressed: () => _local(directory: false, target: target),
    ),
    ui.PopupMenuItem(
      glyph: flapp.AppGlyphs.folder,
      label: text.mpInstallDirectory,
      subtitle: target == null ? text.mpInstallDirectoryHint : null,
      onPressed: () => _local(directory: true, target: target),
    ),
  ];

  Widget _more(MultiplayerPlugin plugin) {
    final origin = _origins[plugin];
    return ui.PopupAnchor(
      targetBuilder: (open) => ui.IconButton(
        tooltip: text.more,
        icon: const ui.GlyphIcon(flapp.AppGlyphs.more),
        onPressed: _locked ? null : open,
      ),
      popupBuilder: (_) => ui.PopupMenu(
        items: [
          if (origin != null)
            ui.PopupMenuItem(
              glyph: flapp.AppGlyphs.cloudSync,
              label: text.mpUpdatePlugin,
              subtitle: origin.repository.slug,
              onPressed: () => _github(plugin),
            )
          else
            ui.PopupMenuItem(
              glyph: flapp.AppGlyphs.cloudSync,
              label: text.mpUpdatePlugin,
              subItems: _sources(plugin),
            ),
          ui.PopupMenuItem(
            glyph: flapp.AppGlyphs.folder,
            label: text.openFolder2,
            onPressed: () => _openFolder(p.dirname(plugin.path)),
          ),
          ui.PopupMenuItem(
            glyph: flapp.AppGlyphs.delete,
            label: text.uninstall,
            danger: true,
            section: const ui.PopupMenuSection(),
            onPressed: () => _uninstall(plugin),
          ),
        ],
      ),
    );
  }

  Widget _plugin(MultiplayerPlugin plugin, {required bool enabled}) {
    final origin = _origins[plugin];
    final name = _label(plugin.name);
    final metadata = [
      if (origin == null || !_isVersionTag(plugin.version, origin.tag))
        ?plugin.version,
      if (origin != null) ...[origin.repository.slug, origin.tag],
    ].join(' · ');
    final openSettings = _locked || !enabled
        ? null
        : () => widget.onSettings(plugin);
    return ui.DecorationListItem(
      leading: MultiplayerPluginIcon(plugin: plugin),
      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _label(plugin.description),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (metadata.isNotEmpty)
            Text(metadata, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
      onPressed: openSettings,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ui.IconButton(
            tooltip: text.settings,
            icon: const ui.GlyphIcon(flapp.AppGlyphs.settings),
            onPressed: openSettings,
          ),
          if (_installer.isExternal(plugin)) _more(plugin),
          ui.Switch(
            semanticLabel: name,
            value: enabled,
            onChanged: _locked
                ? null
                : (value) => _run(() => service.setEnabled(plugin, value)),
          ),
        ],
      ),
    );
  }

  Widget _list(BuildContext context) {
    final rows = _showExternal ? _external : _builtin;
    final disabled = service.disabledIds;
    return ui.NullStatusSwitcher(
      isLoading: service.loading && service.plugins.isEmpty,
      isEmpty: rows.isEmpty,
      nullStatus: ui.NullStatus(
        label: _showExternal ? text.mpNoExternalPlugins : text.mpMissing,
        description: _showExternal && !_locked ? text.mpDropPlugin : null,
        illustration: flapp.AppIllustration.data,
      ),
      child: ui.Scrollbar(
        key: PageStorageKey(_showExternal),
        controller: null,
        child: ui.KeyedAnimatedList<_PluginRow>(
          padding: ui.Scrollbar.pageContentPadding(
            context,
            top: ui.BuildContextExtension(context).contentTopPadding,
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
          ),
          items: rows,
          keyOf: (row) => row.plugin.path,
          itemBuilder: (_, row) => ui.ItemPositionProvider(
            position: ui.ItemPosition.get(row.index, rows.length),
            child: _plugin(
              row.plugin,
              enabled: !disabled.contains(row.plugin.id),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) => flapp.AppScaffold(
      title: text.mpPluginManager,
      isLoading: _busy || _installing || service.loading || service.saving,
      actions: [
        flapp.DashboardIconButton(
          glyph: flapp.AppGlyphs.folder,
          tooltip: text.mpPluginFolder,
          onPressed: () => _openFolder(service.pluginFolder),
        ),
        flapp.DashboardIconButton(
          glyph: flapp.AppGlyphs.refresh,
          tooltip: text.mpRefresh,
          onPressed: _locked ? null : () => _run(service.refresh),
        ),
      ],
      trailingAction: ui.PopupAnchor(
        targetBuilder: (open) => ui.Tooltip(
          message: service.locked ? text.mpPluginLocked : text.mpInstallPlugin,
          child: ui.FilledButton.icon(
            icon: const ui.GlyphIcon(flapp.AppGlyphs.add),
            label: Text(text.install),
            onPressed: _locked ? null : open,
          ),
        ),
        popupBuilder: (_) => ui.PopupMenu(items: _sources()),
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(
          ui.viewSwitcherHeight + 2 * ui.segmentedControlOverhangY,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: ui.Scrollbar.pageContentPadding(context).start,
            vertical: ui.segmentedControlOverhangY,
          ),
          child: ui.SegmentedControl<bool>(
            segments: [
              (false, text.mpBuiltinPlugins),
              (true, text.mpExternalPlugins),
            ],
            value: _showExternal,
            onChanged: (value) => setState(() => _showExternal = value),
          ),
        ),
      ),
      body: DropTarget(
        enable: !_locked && _active,
        onDragEntered: (_) => _dragging.value = true,
        onDragExited: (_) => _dragging.value = false,
        onDragDone: _drop,
        child: ValueListenableBuilder(
          valueListenable: _dragging,
          child: Builder(builder: _list),
          builder: (context, dragging, child) => Stack(
            fit: StackFit.expand,
            children: [
              child!,
              if (dragging) flapp.FileDropOverlay(message: text.mpDropPlugin),
            ],
          ),
        ),
      ),
    ),
  );
}

class _PluginInstallDialog extends StatefulWidget {
  const _PluginInstallDialog(this.preview);

  final PluginPreview preview;

  @override
  State<_PluginInstallDialog> createState() => _PluginInstallDialogState();
}

class _PluginInstallDialogState extends State<_PluginInstallDialog> {
  @override
  void initState() {
    super.initState();
    unawaited(
      widget.preview.cancelled.then((_) {
        if (!mounted) return;
        final route = ModalRoute.of(context)!;
        if (route.isActive) route.navigator!.removeRoute(route);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final preview = widget.preview;
    final text = context.l10n;
    final language = Localizations.localeOf(context).languageCode;
    final plugin = preview.plugin;
    final tag = preview.releaseTag;
    final version = [
      if (preview.previous case final previous?)
        previous.version ?? text.unknownVersion,
      plugin.version ?? text.unknownVersion,
    ].join(' → ');
    final details = [
      (text.versionLabel, version),
      if (tag != null && !_isVersionTag(plugin.version, tag))
        (text.mpReleaseTag, tag),
      (text.mpPluginId, plugin.id),
      (
        text.mpPluginEntry,
        '${plugin.entryType.toUpperCase()} · ${plugin.entryPath}',
      ),
      (text.sourceLabel, preview.source),
      (text.installationLocation, preview.destination),
    ];
    return ui.AlertDialog(
      title: preview.replacing ? text.mpUpdatePlugin : text.mpInstallPlugin,
      actions: [
        ui.TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(text.cancel),
        ),
        ui.TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(preview.replacing ? text.updateSource : text.install),
        ),
      ],
      child: ui.SelectionArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Text(text.mpInstallTrust),
            if (preview.replacing)
              Text(text.mpUpdateWarning, style: ui.AppTextStyle.emphasis),
            ui.ListRow(
              padding: EdgeInsets.zero,
              minVerticalPadding: 0,
              alignment: ui.ListRowAlignment.top,
              leading: MultiplayerPluginIcon(plugin: plugin),
              title: Text(plugin.name.get(language)),
              subtitle: Text(plugin.description.get(language)),
            ),
            for (final (label, value) in details)
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                children: [
                  Text(label, style: ui.AppTextStyle.emphasis),
                  Text(value),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
