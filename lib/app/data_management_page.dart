import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/dialogs.dart' as appui;

import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/app_paths.dart';
import '../core/storage_manager.dart';
import '../core/task_center.dart';
import '../features/tasks/progress_task_activity.dart';
import '../platform/desktop/folder_launcher.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'app_services.dart';
import 'data_management_service.dart';
import 'backup_recovery_sheet.dart';
import 'widgets.dart';

class DataManagementPage extends StatefulWidget {
  const DataManagementPage({
    super.key,
    required this.services,
    this.folderOpener,
    this.pickBasePath,
  });

  final AppServices services;
  final Future<bool> Function(String path)? folderOpener;
  final Future<String?> Function(String currentPath)? pickBasePath;

  @override
  State<DataManagementPage> createState() => _DataManagementPageState();
}

class _DataManagementPageState extends State<DataManagementPage> {
  final Map<String, StorageUsage> _usage = {};
  ({int bytes, int files})? _lanCache;
  bool _loading = true;
  String? _busy;

  AppServices get services => widget.services;
  AppPaths get paths => services.paths;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    if (mounted) setState(() => _loading = true);
    try {
      final inventory = await services.dataManagement.inspect();
      if (!mounted) return;
      setState(() {
        _usage
          ..clear()
          ..addAll(inventory.usage);
        _lanCache = inventory.lanCache;
      });
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int get _totalBytes =>
      _usage.values.fold(0, (sum, value) => sum + value.bytes);

  int get _totalFiles =>
      _usage.values.fold(0, (sum, value) => sum + value.files);

  List<String> get _categories {
    final values = [...storageCategories];
    if (_usage.isEmpty) return values;
    values.sort((a, b) {
      final bySize = (_usage[b]?.bytes ?? 0).compareTo(_usage[a]?.bytes ?? 0);
      return bySize != 0
          ? bySize
          : storageCategories
                .indexOf(a)
                .compareTo(storageCategories.indexOf(b));
    });
    return values;
  }

  Color _categoryColor(BuildContext context, String name) {
    final base = switch (name) {
      'cache' => const Color(0xff4c8df6),
      'backups' || 'kernel-backups' => const Color(0xfff2a03f),
      'downloads' => const Color(0xff41ba6d),
      'logs' => const Color(0xff45b7d2),
      _ => const Color(0xff8b98a5),
    };
    return Color.lerp(base, Theme.of(context).colorScheme.primary, .16)!;
  }

  String _percent(int bytes) {
    if (_totalBytes <= 0 || bytes <= 0) return '0%';
    final value = bytes * 100 / _totalBytes;
    return value < 1 ? '<1%' : '${value.round()}%';
  }

  String _label(BuildContext context, String name) => switch (name) {
    'cache' => context.l10n.appCache,
    'backups' => context.l10n.backups,
    'kernel-backups' => context.l10n.kernelOperationBackups,
    'downloads' => context.l10n.downloads,
    'logs' => context.l10n.logs,
    _ => context.l10n.appData,
  };

  String _storageLocation(String name) =>
      services.dataManagement.storageLocation(name);

  Future<void> _openDirectory(String path) async {
    final directory = Directory(path);
    await directory.create(recursive: true);
    if (!await (widget.folderOpener ?? openFolder)(directory.path)) {
      throw StateError('Could not open folder');
    }
  }

  Future<void> _changeBasePath() async {
    if (!_canRunStorageOperation()) return;
    final current = paths.root;
    final selected = widget.pickBasePath == null
        ? await FilePicker.platform.getDirectoryPath(
            dialogTitle: context.l10n.chooseStorageFolder,
            initialDirectory: Directory(current).existsSync() ? current : null,
          )
        : await widget.pickBasePath!(current);
    if (selected == null || !mounted) return;
    await _moveBasePath(selected);
  }

  bool _canRunStorageOperation() {
    if (services.tasks.runningCount == 0) return true;
    appui.showAppFeedback(
      context,
      context.l10n.storageChangeBlockedByTasks,
      level: flapp.MessageLevel.warning,
    );
    return false;
  }

  Future<void> _moveBasePath(String destination) async {
    final localeText = context.l10n;
    final StorageMovePlan? plan;
    try {
      plan = await services.dataManagement.prepareMove(destination);
    } on StorageMoveException catch (error) {
      if (mounted) {
        appui.showAppError(context, switch (error.failure) {
          StorageMoveFailure.overlappingFolder =>
            localeText.chooseSeparateStorageFolder,
          StorageMoveFailure.nonemptyFolder =>
            localeText.chooseEmptyStorageFolder,
        });
      }
      return;
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
      return;
    }
    if (plan == null || !mounted) return;
    final StorageMovePlan movePlan = plan;
    final confirmed =
        await appui.AppDialogs.confirm(
          context,
          title: localeText.moveStorageData(localeText.appData),
          message: localeText.moveStorageDataDescription,
        ) ??
        false;
    if (!confirmed || !mounted || !_canRunStorageOperation()) return;
    setState(() => _busy = 'move');
    try {
      final storage = services.dataManagement;
      await services.tasks.run(
        localeText.moveStorageData(localeText.appData),
        (task) async {
          task.report(localeText.preparingStorageFolder);
          await storage.move(
            movePlan,
            task: task,
            onProgress: (progress) => task.reportProgress(
              progress.relativePath.isEmpty
                  ? localeText.preparingStorageFolder
                  : localeText.storageMigrationProgress(
                      progress.relativePath,
                      formatStorageBytes(progress.bytes),
                      formatStorageBytes(progress.totalBytes),
                    ),
              progress.fraction,
            ),
          );
        },
        exclusive: true,
        activity: ProgressTaskActivity.transfer,
      );
      if (mounted) {
        appui.showAppSuccess(context, context.l10n.storageFolderUpdated);
        await _refresh();
      }
    } on StorageMoveCommittedException {
      if (mounted) {
        appui.showAppError(context, localeText.storageMigrationCleanupFailed);
        await _refresh();
      }
    } on TaskCancelled {
      if (mounted) {
        appui.showAppFeedback(context, localeText.operationCancelled);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _clearCache() async {
    if (!_canRunStorageOperation()) return;
    final localeText = context.l10n;
    final confirmed =
        await appui.AppDialogs.confirm(
          context,
          title: localeText.clearCache,
          message:
              '${localeText.clearCacheConfirmation}\n\n${localeText.lanClearChunkCacheConfirmation}',
          destructive: true,
        ) ??
        false;
    if (!confirmed || !mounted) return;
    setState(() => _busy = 'clear');
    try {
      await services.tasks.run(localeText.clearCache, (task) async {
        task.report(localeText.clearingCache);
        await services.dataManagement.clearCache();
      });
      if (mounted) {
        appui.showAppSuccess(context, context.l10n.cacheCleared);
        await _refresh();
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) => flapp.AppScaffold(
    title: context.l10n.dataManagement,
    isLoading: _loading,
    actions: [
      flapp.DashboardIconButton(
        key: const ValueKey('operation-backup-recovery'),
        glyph: flapp.AppGlyphs.undo,
        tooltip: context.l10n.operationBackupRecovery,
        onPressed: _busy != null
            ? null
            : () async {
                await showBackupRecoverySheet(context, services);
                if (mounted) await _refresh();
              },
      ),
      flapp.DashboardIconButton(
        glyph: flapp.AppGlyphs.refresh,
        tooltip: context.l10n.refresh,
        onPressed: _loading || _busy != null ? null : _refresh,
      ),
      flapp.DashboardIconButton(
        key: const ValueKey('storage-clear-cache'),
        glyph: flapp.AppGlyphs.broom,
        tooltip:
            '${context.l10n.clearCache} · ${formatStorageBytes((_usage['cache']?.bytes ?? 0) + (_lanCache?.bytes ?? 0))}',
        onPressed: _busy == null && _usage.isNotEmpty ? _clearCache : null,
      ),
    ],
    body: ListView(
      padding: ui.Scrollbar.pageContentPadding(
        context,
        top: flapp.pageContentTopInset,
        bottom: 24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _storageOverview(context),
        const SizedBox(height: 16),
        ui.generateSection(
          items: [
            ui.DecorationListItem(
              key: const ValueKey('storage-base-path'),
              leading: const ui.GlyphIcon(flapp.AppGlyphs.resources),
              title: Text(context.l10n.storageBasePath),
              subtitle: Text(paths.root),
              trailing: const ui.GlyphIcon(flapp.AppGlyphs.chevronForward),
              onPressed: _busy == null ? _changeBasePath : null,
            ),
            ui.DecorationListItem(
              key: const ValueKey('storage-open-root'),
              leading: const ui.GlyphIcon(flapp.AppGlyphs.resources),
              title: Text(context.l10n.applicationFolders),
              subtitle: Text(context.l10n.openFolder),
              trailing: const ui.GlyphIcon(flapp.AppGlyphs.openExternal),
              onPressed: _busy == null
                  ? () => showAction(context, () => _openDirectory(paths.root))
                  : null,
            ),
          ],
          footer: context.l10n.storageBasePathDescription,
        ),
        ui.generateSection(
          title: context.l10n.storageLocations,
          items: [for (final name in _categories) _storageRow(context, name)],
          footer: context.l10n.storageLocationsDescription,
        ),
        const SizedBox(height: 16),
        ui.generateSection(
          title: context.l10n.cleanup,
          items: [
            ui.DecorationListItem(
              leading: const ui.GlyphIcon(flapp.AppGlyphs.broom, size: 20),
              title: Text(context.l10n.appCache),
              subtitle: Text(
                _usage['cache'] == null
                    ? context.l10n.scanningStorage
                    : formatStorageBytes(_usage['cache']!.bytes),
              ),
            ),
            if (_lanCache case final stats?)
              ui.DecorationListItem(
                leading: const ui.GlyphIcon(flapp.AppGlyphs.devices, size: 20),
                title: Text(context.l10n.lanTransferCache),
                subtitle: Text(
                  '${formatStorageBytes(stats.bytes)} · ${stats.files} ${context.l10n.files}\n${context.l10n.lanChunkCacheDescription}',
                ),
              ),
          ],
          footer: context.l10n.clearCacheDescription,
        ),
      ],
    ),
  );

  Widget _storageOverview(BuildContext context) {
    final categories = _categories;
    final total = _totalBytes;
    final colorScheme = Theme.of(context).colorScheme;
    return ui.Card(
      inert: true,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.storageUsage,
                      style: ui.AppTextStyle.subheadline.of(
                        context,
                        emphasized: true,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _loading
                          ? context.l10n.scanningStorage
                          : '$_totalFiles ${context.l10n.files}',
                      style: ui.AppTextStyle.caption1
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (_loading)
                const ui.SkeletonPill(width: 112, height: 32)
              else
                Text(
                  formatStorageBytes(total),
                  style: ui.AppTextStyle.title1.of(context, emphasized: true),
                ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: _loading
                ? const ui.SkeletonPill(width: double.infinity, height: 8)
                : ui.ProportionBar(
                    key: const ValueKey('storage-usage-bar'),
                    segments: [
                      for (final name in categories)
                        (
                          color: _categoryColor(context, name),
                          value: _usage[name]?.bytes ?? 0,
                        ),
                    ],
                  ),
          ),
          if (!_loading && total > 0) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [
                for (final name in categories)
                  if ((_usage[name]?.bytes ?? 0) > 0)
                    _StorageLegend(
                      color: _categoryColor(context, name),
                      label: _label(context, name),
                      value: _percent(_usage[name]!.bytes),
                    ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _storageRow(BuildContext context, String name) {
    final usage = _usage[name];
    final path = _storageLocation(name);
    return ui.DecorationListItem(
      key: ValueKey('storage-location-$name'),
      leading: SizedBox.square(
        dimension: 20,
        child: Center(
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: _categoryColor(context, name),
              shape: ui.AppShape.circle,
            ),
            child: const SizedBox.square(dimension: 10),
          ),
        ),
      ),
      title: Text(_label(context, name)),
      subtitle: Text(
        usage == null
            ? context.l10n.scanningStorage
            : '${usage.files} ${context.l10n.files}\n$path',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      onPressed: _busy == null
          ? () => showAction(context, () => _openDirectory(path))
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                usage == null ? '—' : formatStorageBytes(usage.bytes),
                style: ui.AppTextStyle.subheadline.of(
                  context,
                  emphasized: true,
                ),
              ),
              if (usage != null)
                Text(
                  _percent(usage.bytes),
                  style: ui.AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: context.colorScheme.onSurfaceVariant),
                ),
            ],
          ),
          const SizedBox(width: 6),
          ui.IconButton(
            tooltip: context.l10n.openFolder,
            onPressed: _busy == null
                ? () => showAction(context, () => _openDirectory(path))
                : null,
            icon: const ui.GlyphIcon(flapp.AppGlyphs.openExternal, size: 20),
          ),
        ],
      ),
    );
  }
}

class _StorageLegend extends StatelessWidget {
  const _StorageLegend({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: const SizedBox.square(dimension: 8),
      ),
      const SizedBox(width: 6),
      Text(label, style: ui.AppTextStyle.caption1.of(context)),
      const SizedBox(width: 5),
      Text(
        value,
        style: ui.AppTextStyle.caption1
            .of(context)
            .copyWith(
              color: context.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
      ),
    ],
  );
}
