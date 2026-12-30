import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/release_notes.dart' as appui;
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../core/task_center.dart';
import '../tasks/progress_task_activity.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'offline_patch_service.dart';

Future<void> showOfflinePatchReleases(
  BuildContext context, {
  required OfflinePatchService service,
  required TaskCenter tasks,
  OfflinePatchTool tool = OfflinePatchTool.goldberg,
  Future<void> Function()? onInstalled,
}) => ui.showModalSideSheet<void>(
  context: context,
  builder: (_) => OfflinePatchReleasesSheet(
    service: service,
    tasks: tasks,
    tool: tool,
    onInstalled: onInstalled,
  ),
);

class OfflinePatchReleasesSheet extends StatefulWidget {
  const OfflinePatchReleasesSheet({
    super.key,
    required this.service,
    required this.tasks,
    this.tool = OfflinePatchTool.goldberg,
    this.onInstalled,
  });

  final OfflinePatchService service;
  final TaskCenter tasks;
  final OfflinePatchTool tool;
  final Future<void> Function()? onInstalled;

  @override
  State<OfflinePatchReleasesSheet> createState() =>
      _OfflinePatchReleasesSheetState();
}

class _OfflinePatchReleasesSheetState extends State<OfflinePatchReleasesSheet> {
  final _scroll = ScrollController();
  final _releases = <OfflinePatchRelease>[];
  OfflinePatchInstallation? _installed;
  OfflinePatchAsset? _installing;
  bool _loading = true;
  bool _failed = false;
  bool _hasMore = true;
  int _page = 1;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_loadNearEnd);
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _loadNearEnd() {
    if (_scroll.position.extentAfter < 240 &&
        !_loading &&
        !_failed &&
        _hasMore &&
        _installing == null) {
      _load();
    }
  }

  Future<void> _load({bool refresh = false}) async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = refresh ? 1 : _page;
      final result = await widget.service.releases(
        page: page,
        tool: widget.tool,
      );
      final installed = await widget.service.inspect(tool: widget.tool);
      if (!mounted) return;
      setState(() {
        if (refresh) _releases.clear();
        _releases.addAll(result.releases);
        _page = page + 1;
        _hasMore = result.hasMore;
        _installed = installed;
      });
    } catch (error) {
      if (mounted) {
        _failed = true;
        appui.showAppError(context, error);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _install(
    OfflinePatchRelease release,
    OfflinePatchAsset asset,
  ) async {
    setState(() => _installing = asset);
    try {
      await widget.tasks.run(
        widget.tool == OfflinePatchTool.goldberg
            ? context.l10n.offlinePatchGoldbergPackages
            : context.l10n.offlinePatchSteamlessPackages,
        (task) => widget.service.install(
          release,
          asset,
          tool: widget.tool,
          task: task,
        ),
        activity: ProgressTaskActivity.update,
      );
      await widget.onInstalled?.call();
      final installed = await widget.service.inspect(tool: widget.tool);
      if (!mounted) return;
      setState(() => _installed = installed);
      appui.showAppSuccess(context, context.l10n.offlinePatchInstalled);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _installing = null);
    }
  }

  void _notes(OfflinePatchRelease release) => ui.showModalSideSheet<void>(
    context: context,
    builder: (context) => flapp.SideSheetScaffold(
      title: release.name,
      body: ui.Scrollbar(
        controller: null,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            16,
            flapp.SideSheetScaffold.headerHeight + 16,
            16,
            24,
          ),
          children: [
            appui.ReleaseNotes(
              data: release.notes.isEmpty
                  ? context.l10n.noReleaseNotesWereProvided
                  : release.notes,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _release(OfflinePatchRelease release) {
    final texts = context.l10n;
    return ui.generateSection(
      title: release.name,
      items: [
        ui.DecorationListItem(
          title: Text(release.version),
          subtitle: release.publishedAt == null
              ? null
              : Text(
                  DateFormat.yMMMd(texts.localeName)
                      .format(release.publishedAt!.toLocal()),
                ),
          trailing: Wrap(
            spacing: 6,
            children: [
              if (_installed?.version == release.version)
                ui.MetaChip(label: texts.offlinePatchInstalled),
              if (release.prerelease)
                ui.MetaChip(label: texts.offlinePatchPrerelease),
              IconButton(
                tooltip: texts.offlinePatchReleaseNotes,
                onPressed: () => _notes(release),
                icon: const ui.GlyphIcon(flapp.AppGlyphs.info, size: 20),
              ),
            ],
          ),
        ),
        for (final asset in release.supportedAssets)
          ui.DecorationListItem(
            key: ValueKey('offline-release-${release.version}-${asset.name}'),
            leading: const ui.GlyphIcon(
              flapp.AppGlyphs.cloudDownload,
              size: 20,
            ),
            title: Text(asset.name),
            subtitle: asset.size == null
                ? null
                : Text(
                    texts.offlinePatchPackageSize(
                      (asset.size! / 1048576).toStringAsFixed(1),
                    ),
                  ),
            onPressed: _installing != null || _loading
                ? null
                : () => _install(release, asset),
            trailing: _installing == asset
                ? const ui.ActivityIndicator()
                : ui.TonalButton(
                    size: ui.TonalButtonSize.compact,
                    label: texts.install,
                    onPressed: _installing != null || _loading
                        ? null
                        : () => _install(release, asset),
                  ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => flapp.SideSheetScaffold(
    title: widget.tool == OfflinePatchTool.goldberg
        ? context.l10n.offlinePatchGoldbergPackages
        : context.l10n.offlinePatchSteamlessPackages,
    actions: [
      flapp.SideSheetHeaderButton(
        tooltip: context.l10n.refresh,
        onPressed: _loading || _installing != null
            ? null
            : () => _load(refresh: true),
        icon: const ui.GlyphIcon(flapp.AppGlyphs.refresh, size: 20),
      ),
    ],
    body: ui.NullStatusSwitcher(
      isLoading: _loading && _releases.isEmpty,
      isEmpty: _releases.isEmpty,
      nullStatus: ui.NullStatus(
        label: _failed
            ? context.l10n.operationFailed
            : context.l10n.offlinePatchNoReleases,
        action: ui.TonalButton(
          label: context.l10n.refresh,
          glyph: flapp.AppGlyphs.refresh,
          onPressed: () => _load(refresh: true),
        ),
        illustration: flapp.AppIllustration.data,
      ),
      child: ui.Scrollbar(
        controller: _scroll,
        child: ListView(
          key: const ValueKey('offline-release-list'),
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(
            16,
            flapp.SideSheetScaffold.headerHeight + 16,
            16,
            24,
          ),
          children: [
            for (final release in _releases) _release(release),
            if (_loading) const Center(child: ui.ActivityIndicator()),
            if (_hasMore && !_loading)
              Center(
                child: ui.TonalButton(
                  label: _failed ? context.l10n.refresh : context.l10n.loadMore,
                  onPressed: _installing == null ? _load : null,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
