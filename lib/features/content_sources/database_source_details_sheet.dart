import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:intl/intl.dart';

import '../../app/feedback.dart' as appui;
import '../../core/storage_manager.dart';
import '../../l10n/localization.dart';
import '../key_cache/key_cache_service.dart';

Future<void> showDatabaseSourceDetailsSheet(
  BuildContext context, {
  required KeyCacheService service,
  required String sourceId,
}) => ui.showModalSideSheet<void>(
  context: context,
  builder: (_) =>
      DatabaseSourceDetailsSheet(service: service, sourceId: sourceId),
);

class DatabaseSourceDetailsSheet extends StatefulWidget {
  const DatabaseSourceDetailsSheet({
    super.key,
    required this.service,
    required this.sourceId,
  });

  final KeyCacheService service;
  final String sourceId;

  @override
  State<DatabaseSourceDetailsSheet> createState() =>
      _DatabaseSourceDetailsSheetState();
}

class _DatabaseSourceDetailsSheetState
    extends State<DatabaseSourceDetailsSheet> {
  final _scroll = ScrollController();
  KeyCacheDatabaseDetails? _details;
  Object? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final details = await widget.service.databaseDetails(widget.sourceId);
      if (mounted) setState(() => _details = details);
    } catch (error) {
      if (mounted) {
        if (_details == null) {
          setState(() => _error = error);
        } else {
          appui.showAppError(context, error);
        }
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  String _number(int value) =>
      NumberFormat.decimalPattern(context.l10n.localeName).format(value);

  String _collectionName(String name) => switch (name) {
    'depotKeys' => context.l10n.databaseDepotKeys,
    'appTokens' => context.l10n.databaseAppTokens,
    _ => name,
  };

  Widget _row(String name, String value, {Key? key}) => flapp.FormRow(
    key: key,
    title: name,
    trailing: ui.TooltipLabel(value, maxLines: 1),
  );

  Widget _overview(KeyCacheDatabaseDetails details) {
    final labels = context.l10n;
    final size = formatStorageBytes(details.totalValueBytes);
    final split = size.indexOf(' ');
    return flapp.DashboardCard(
      key: const ValueKey('database-details-overview'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          flapp.DashboardCardHeader(
            glyph: flapp.AppGlyphs.drive,
            title: details.source.name,
            trailing: [
              flapp.DashboardChip(
                label: details.hasDatabase
                    ? labels.sourceUpdateComplete
                    : labels.sourceNeverUpdated,
                tone: details.hasDatabase
                    ? flapp.DashboardChipTone.ok
                    : flapp.DashboardChipTone.idle,
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                labels.databaseRecordCount,
                style: flapp.DashboardText.label(context),
              ),
              _DatabaseFigure(
                key: const ValueKey('database-details-record-count'),
                value: _number(details.totalRecords),
                unit: labels.databaseRecordUnit(details.totalRecords),
                style: ui.AppTextStyle.largeTitle,
              ),
            ],
          ),
          _DatabaseStatisticsGrid(
            statistics: [
              _DatabaseStatistic(
                id: 'collection-count',
                label: labels.databaseCollectionCount,
                glyph: flapp.AppGlyphs.layers,
                value: _number(details.collections.length),
              ),
              _DatabaseStatistic(
                id: 'value-size',
                label: labels.databaseValueDataSize,
                glyph: flapp.AppGlyphs.dataUsage,
                value: size.substring(0, split),
                unit: size.substring(split + 1),
              ),
            ],
          ),
          if (!details.hasDatabase)
            Text(
              labels.databaseNotUpdatedDescription,
              style: flapp.DashboardText.label(context),
            ),
        ],
      ),
    );
  }

  Widget _recentUpdate(KeyCacheUpdateResult? update) {
    final labels = context.l10n;
    return flapp.DashboardCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          flapp.DashboardCardHeader(
            glyph: flapp.AppGlyphs.clock,
            title: labels.databaseRecentUpdate,
          ),
          if (update == null)
            Text(
              labels.databaseNoUpdateStatistics,
              style: flapp.DashboardText.label(context),
            )
          else ...[
            _DatabaseStatisticsGrid(
              statistics: [
                _DatabaseStatistic(
                  id: 'added',
                  label: labels.databaseAddedRecords,
                  glyph: flapp.AppGlyphs.add,
                  value: _number(
                    update.depotKeys.added + update.appTokens.added,
                  ),
                ),
                _DatabaseStatistic(
                  id: 'removed',
                  label: labels.databaseRemovedRecords,
                  glyph: flapp.AppGlyphs.delete,
                  value: _number(
                    update.depotKeys.removed + update.appTokens.removed,
                  ),
                ),
                _DatabaseStatistic(
                  id: 'changed',
                  label: labels.databaseChangedRecords,
                  glyph: flapp.AppGlyphs.edit,
                  value: _number(
                    update.depotKeys.changed + update.appTokens.changed,
                  ),
                ),
                _DatabaseStatistic(
                  id: 'skipped',
                  label: labels.databaseSkippedRecords,
                  glyph: flapp.AppGlyphs.skipForward,
                  value: _number(
                    update.depotKeys.skipped + update.appTokens.skipped,
                  ),
                ),
              ],
            ),
            Text(
              labels.databaseUpdateStatisticsScope,
              style: flapp.DashboardText.label(context),
            ),
          ],
        ],
      ),
    );
  }

  Widget _content(BuildContext context, KeyCacheDatabaseDetails details) {
    final labels = context.l10n;
    final updatedAt = details.updatedAt;
    return ui.Scrollbar(
      controller: _scroll,
      child: ListView(
        key: const ValueKey('database-details-scroll'),
        controller: _scroll,
        padding: ui.Scrollbar.pageContentPadding(
          context,
          horizontal: context.listInsets.margin,
          top: context.contentTopPadding,
          bottom: 24,
        ),
        children: [
          _overview(details),
          const SizedBox(height: 16),
          _recentUpdate(details.lastUpdate),
          ui.generateSection(
            title: labels.databaseCollections,
            items: [
              if (details.collections.isEmpty)
                ui.DecorationListItem(title: Text(labels.databaseNoCollections))
              else
                for (final collection in details.collections)
                  ui.DecorationListItem(
                    key: ValueKey(
                      'database-details-collection-${collection.name}',
                    ),
                    title: Text(_collectionName(collection.name)),
                    subtitle: Text(
                      labels.databaseCollectionSummary(
                        collection.recordCount,
                        formatStorageBytes(collection.valueBytes),
                      ),
                    ),
                  ),
            ],
          ),
          ui.generateSection(
            title: labels.basicInfo,
            items: [
              _row(labels.sourceName, details.source.name),
              _row(
                labels.status,
                details.source.enabled ? labels.enabled : labels.disabled,
              ),
              _row(labels.sourceType, labels.databaseSource),
              _row(
                labels.sourceOrigin,
                details.source.builtIn ? labels.builtInSource : labels.custom,
              ),
              _row(
                labels.databaseStatus,
                details.hasDatabase
                    ? labels.sourceUpdateComplete
                    : labels.sourceNeverUpdated,
              ),
              _row(
                labels.databaseLastUpdated,
                updatedAt == null
                    ? labels.sourceNeverUpdated
                    : DateFormat.yMd(labels.localeName)
                          .add_Hms()
                          .format(updatedAt.toLocal()),
              ),
              _row(
                labels.sourceUpdateInterval,
                details.source.intervalHours == 0
                    ? labels.databaseManualUpdates
                    : _number(details.source.intervalHours),
              ),
              if (details.revision case final revision?)
                _row(labels.databaseRevision, _number(revision)),
            ],
          ),
          ui.generateSection(
            title: labels.databaseSharedFile,
            items: [
              ui.DecorationListItem(
                key: const ValueKey('database-details-file-path'),
                title: Text(labels.path),
                subtitle: ui.SelectableText(details.path),
              ),
              _row(
                labels.databaseSharedFileSize,
                formatStorageBytes(details.fileBytes),
                key: const ValueKey('database-details-file-size'),
              ),
              _row(labels.databaseEncryption, labels.databaseSqlCipher),
            ],
            footer: labels.databaseSharedFileDescription,
            last: true,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => flapp.SideSheetScaffold(
    title: context.l10n.databaseDetails,
    isLoading: _loading,
    actions: [
      flapp.SideSheetHeaderButton(
        key: const ValueKey('database-details-refresh'),
        tooltip: context.l10n.refresh,
        icon: const ui.GlyphIcon(flapp.AppGlyphs.refresh),
        onPressed: _loading ? null : _load,
      ),
    ],
    body: Builder(
      builder: (context) => ui.NullStatusSwitcher(
        isLoading: _loading && _details == null,
        isEmpty: _details == null,
        nullStatus: ui.NullStatus(
          label: context.l10n.operationFailed,
          description: _error?.toString(),
          illustration: flapp.AppIllustration.error,
          action: ui.TonalButton(
            label: context.l10n.retry,
            onPressed: _loading ? null : _load,
          ),
        ),
        child: _details == null
            ? const SizedBox.shrink()
            : _content(context, _details!),
      ),
    ),
  );
}

class _DatabaseStatistic {
  const _DatabaseStatistic({
    required this.id,
    required this.label,
    required this.glyph,
    required this.value,
    this.unit,
  });

  final String id;
  final String label;
  final ui.Glyph glyph;
  final String value;
  final String? unit;
}

class _DatabaseFigure extends StatelessWidget {
  const _DatabaseFigure({
    super.key,
    required this.value,
    this.unit,
    this.style = ui.AppTextStyle.title1,
  });

  final String value;
  final String? unit;
  final ui.AppTextStyle style;

  TextSpan span(BuildContext context) => TextSpan(
    children: [
      TextSpan(text: value, style: flapp.DashboardText.figure(context, style)),
      if (unit case final unit?)
        TextSpan(
          text: ' $unit',
          style: ui.AppTextStyle.footnote
              .of(context)
              .copyWith(
                color: ui.Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => ui.Tooltip(
    message: unit == null ? value : '$value $unit',
    child: Text.rich(
      span(context),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
  );
}

class _DatabaseStatisticsGrid extends StatelessWidget {
  const _DatabaseStatisticsGrid({required this.statistics});

  final List<_DatabaseStatistic> statistics;
  static const _gap = 10.0;
  static const _glyphSize = 16.0;
  static const _labelGap = 4.0;

  @override
  Widget build(BuildContext context) => ui.WidthBuilder(
    builder: (context, width) {
      final measure = ui.MeasureScope.of(context);
      final labelStyle = flapp.DashboardText.label(context);
      var minimumWidth = 0.0;
      for (final statistic in statistics) {
        final figure = _DatabaseFigure(
          value: statistic.value,
          unit: statistic.unit,
        );
        // Prism's Measure reads plain Text, so measure each styled span.
        final figureWidth = figure
            .span(context)
            .children!
            .cast<TextSpan>()
            .fold<double>(
              0,
              (width, span) =>
                  width +
                  measure
                      .computeTextSize(Text(span.text!, style: span.style))
                      .width,
            );
        final labelWidth =
            measure
                .computeTextSize(Text(statistic.label, style: labelStyle))
                .width +
            _glyphSize +
            _labelGap;
        minimumWidth = math.max(
          minimumWidth,
          math.max(figureWidth, labelWidth) + ui.figureCardPadding.horizontal,
        );
      }
      final columns = width >= 2 * minimumWidth + _gap ? 2 : 1;
      final cellWidth = (width - (columns - 1) * _gap) / columns;
      return Wrap(
        spacing: _gap,
        runSpacing: _gap,
        children: [
          for (final statistic in statistics)
            SizedBox(
              width: cellWidth,
              child: flapp.DashboardBlock(
                key: ValueKey('database-details-${statistic.id}'),
                radius: ui.AppCorner.lg,
                padding: ui.figureCardPadding,
                semanticLabel: statistic.label,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Row(
                      spacing: _labelGap,
                      children: [
                        ui.GlyphIcon(
                          statistic.glyph,
                          size: _glyphSize,
                          color: ui.Theme.of(context)
                              .colorScheme
                              .onSurfaceVariant,
                        ),
                        Flexible(
                          child: Text(
                            statistic.label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: labelStyle,
                          ),
                        ),
                      ],
                    ),
                    _DatabaseFigure(
                      value: statistic.value,
                      unit: statistic.unit,
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}
