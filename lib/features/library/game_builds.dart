import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../app/presentation/game_detail_widgets.dart';
import '../../core/storage_manager.dart';
import '../../l10n/localization.dart';
import 'game_versions.dart';

String _date(DateTime value) => value.toLocal().toString().substring(0, 16);

class BuildComparison extends StatelessWidget {
  const BuildComparison({super.key, required this.versions});
  final GameVersions versions;

  @override
  Widget build(BuildContext context) {
    final local = versions.local;
    final latest = versions.current;
    final labels = context.l10n;
    final colors = ui.Theme.of(context).colorScheme;
    final match = versions.matches;
    final current = match == true;
    final status = current ? colors.success : colors.warning;
    final source = versions.cached ? labels.cached : labels.gameLocalLatest;
    final localBuild = _buildNumber(
      context,
      flapp.AppGlyphs.devices,
      labels.gameLocalInstalled,
      local?.buildId,
      local?.updatedAt,
      colors.onSurface,
    );
    final published = _buildNumber(
      context,
      flapp.AppGlyphs.cloudDownload,
      source,
      latest?.buildId,
      latest?.buildUpdatedAt ?? latest?.updatedAt,
      colors.primary,
    );
    return GameSection(
      labels.gameLocalComparison,
      trailing: match == null
          ? null
          : flapp.DashboardChip(
              label: current
                  ? (versions.cached
                        ? labels.gameLocalVersionMatches
                        : labels.gameLocalBranchMatch)
                  : labels.gameLocalBranchDifferent,
              tone: current
                  ? flapp.DashboardChipTone.ok
                  : flapp.DashboardChipTone.warn,
              dot: true,
            ),
      child: ui.Card(
        inert: true,
        radius: ui.AppCorner.lg,
        padding: const EdgeInsets.all(20),
        child: ui.SelectionArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth <
                      330 * MediaQuery.textScalerOf(context).scale(1)) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 16,
                      children: [localBuild, published],
                    );
                  }
                  return Row(
                    spacing: 12,
                    children: [
                      Expanded(child: localBuild),
                      if (match != null)
                        ui.GlyphIcon(
                          current
                              ? flapp.AppGlyphs.checkCircle
                              : flapp.AppGlyphs.swap,
                          size: 28,
                          color: status,
                        ),
                      Expanded(child: published),
                    ],
                  );
                },
              ),
              const ui.Divider(),
              Wrap(
                spacing: 18,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _inline(
                    context,
                    flapp.AppGlyphs.branch,
                    '${labels.gameLocalBranch} · ${versions.branch}',
                  ),
                  if (local?.targetBuildId case final target?
                      when target != local?.buildId)
                    _inline(
                      context,
                      flapp.AppGlyphs.target,
                      '${labels.gameLocalTargetBuild} · $target',
                    ),
                  if (versions.remote?.changeNumber case final number?)
                    _inline(
                      context,
                      flapp.AppGlyphs.sync,
                      '${labels.gameLocalChangeNumber} · $number',
                    ),
                  if (versions.remote != null && latest?.buildId == null)
                    Text(
                      labels.gameLocalUpdateUnavailable,
                      style: ui.AppTextStyle.footnote.of(context),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNumber(
    BuildContext context,
    ui.Glyph glyph,
    String label,
    int? id,
    DateTime? time,
    Color color,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 5,
    children: [
      _inline(context, glyph, label),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          id?.toString() ?? '—',
          style: ui.AppTextStyle.title1
              .of(context, emphasized: true)
              .copyWith(color: color)
              .toTabular,
        ),
      ),
      if (time != null)
        Text(
          _date(time),
          style: ui.AppTextStyle.footnote.of(context).toTabular,
        ),
    ],
  );
}

Widget _inline(BuildContext context, ui.Glyph glyph, String label) => Row(
  mainAxisSize: MainAxisSize.min,
  spacing: 7,
  children: [
    ui.GlyphIcon(
      glyph,
      size: 17,
      color: ui.Theme.of(context).colorScheme.onSurfaceVariant,
    ),
    Flexible(child: Text(label, style: ui.AppTextStyle.footnote.of(context))),
  ],
);

class InstalledContent extends StatelessWidget {
  const InstalledContent({
    super.key,
    required this.versions,
    required this.open,
  });

  final GameVersions versions;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) {
    final labels = context.l10n;
    final colors = ui.Theme.of(context).colorScheme;
    final depots = versions.local!.depots;
    final groups = <String, int>{};
    final results = <bool>[];
    for (final entry in depots.entries) {
      final remote = versions.remote?.depots[entry.key];
      final group = remote == null
          ? labels.gameLocalOther
          : remote.dlcAppId != null
          ? labels.storeDlcLabel
          : remote.sharedAppId != null
          ? labels.gameLocalShared
          : labels.gameLocalMain;
      final size = entry.value.size;
      if (size != null && size > 0) groups[group] = (groups[group] ?? 0) + size;
      final match = versions.manifestMatches(entry.key);
      if (match != null) results.add(match);
    }
    final parts = [
      for (final (label, color) in [
        (labels.gameLocalMain, colors.primary),
        (labels.storeDlcLabel, colors.tertiary),
        (labels.gameLocalShared, colors.success),
        (labels.gameLocalOther, colors.outline),
      ])
        if (groups[label] case final size?)
          (label: label, color: color, size: size),
    ];
    return GameSection(
      labels.gameLocalSizeBreakdown,
      child: ui.Card(
        onPressed: open,
        radius: ui.AppCorner.lg,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Text(
                    labels.gameLocalInstalledCount(depots.length),
                    style: ui.AppTextStyle.headline
                        .of(context)
                        .copyWith(color: colors.onSurface),
                  ),
                ),
                Text(
                  labels.gameLocalCheckBranch,
                  style: ui.AppTextStyle.footnote
                      .of(context, emphasized: true)
                      .copyWith(color: colors.primary),
                ),
                const ui.GlyphIcon(flapp.AppGlyphs.chevronForward, size: 16),
              ],
            ),
            if (parts.isNotEmpty) ...[
              ui.ProportionBar(
                segments: [
                  for (final part in parts)
                    (value: part.size, color: part.color),
                ],
              ),
              Wrap(
                spacing: 24,
                runSpacing: 8,
                children: [
                  for (final part in parts)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 7,
                      children: [
                        DecoratedBox(
                          decoration: ShapeDecoration(
                            shape: ui.AppShape.circle,
                            color: part.color,
                          ),
                          child: const SizedBox.square(dimension: 9),
                        ),
                        Flexible(
                          child: Text(
                            '${part.label}  ${formatStorageBytes(part.size)}',
                            style: ui.AppTextStyle.footnote
                                .of(context)
                                .toTabular,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
            if (results.isNotEmpty)
              _inline(
                context,
                flapp.AppGlyphs.layers,
                labels.gameLocalManifestMatch(
                  results.where((matched) => matched).length,
                  results.length,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class GameBranches extends StatelessWidget {
  const GameBranches({super.key, required this.versions, required this.onOpen});

  final GameVersions versions;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final labels = context.l10n;
    final branches = versions.remote!.branches;
    final names = branches.keys.toList()
      ..sort((a, b) {
        if (a == b) return 0;
        if (a == versions.branch) return -1;
        if (b == versions.branch) return 1;
        return (branches[b]!.updatedAt?.millisecondsSinceEpoch ?? 0).compareTo(
          branches[a]!.updatedAt?.millisecondsSinceEpoch ?? 0,
        );
      });
    if (names.isEmpty) {
      return SliverToBoxAdapter(
        child: ui.NullStatus(
          label: labels.gameLocalNoBranches,
          illustration: flapp.AppIllustration.data,
          scrollable: false,
        ),
      );
    }
    final colors = ui.Theme.of(context).colorScheme;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(
              labels.gameLocalBranchList,
              style: ui.AppTextStyle.title3.of(context, emphasized: true),
            ),
          ),
        ),
        SliverList.separated(
          itemCount: names.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final name = names[index];
            final branch = branches[name]!;
            final active = versions.local?.branch == name;
            return ui.Card(
              onPressed: () => onOpen(name),
              padding: const EdgeInsets.all(18),
              child: Row(
                spacing: 14,
                children: [
                  ui.GlyphIcon(
                    branch.passwordRequired
                        ? flapp.AppGlyphs.lock
                        : flapp.AppGlyphs.branch,
                    color: active ? colors.primary : colors.onSurfaceVariant,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        Wrap(
                          spacing: 12,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              name,
                              style: ui.AppTextStyle.headline
                                  .of(context)
                                  .copyWith(color: colors.onSurface),
                            ),
                            if (branch.buildId case final id?)
                              Text(
                                '$id',
                                style: ui.AppTextStyle.headline
                                    .of(context)
                                    .copyWith(color: colors.primary)
                                    .toTabular,
                              ),
                            if (active)
                              flapp.DashboardChip(
                                label: labels.goldbergFieldBranchName,
                                tone: flapp.DashboardChipTone.ok,
                              ),
                            if (branch.passwordRequired)
                              flapp.DashboardChip(
                                label: labels.gameLocalBranchPassword,
                              ),
                          ],
                        ),
                        if (branch.description.isNotEmpty)
                          Text(
                            branch.description,
                            style: ui.AppTextStyle.subheadline.of(context),
                          ),
                        Wrap(
                          spacing: 18,
                          runSpacing: 5,
                          children: [
                            if (branch.buildUpdatedAt case final time?)
                              _inline(
                                context,
                                flapp.AppGlyphs.clock,
                                '${labels.gameLocalBuild}  ${_date(time)}',
                              ),
                            if (branch.updatedAt case final time?
                                when time != branch.buildUpdatedAt)
                              _inline(
                                context,
                                flapp.AppGlyphs.sync,
                                '${labels.gameLocalUpdated}  ${_date(time)}',
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const ui.GlyphIcon(flapp.AppGlyphs.chevronForward, size: 18),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class GameDepots extends StatelessWidget {
  const GameDepots({
    super.key,
    required this.versions,
    required this.branch,
    required this.onChanged,
  });

  final GameVersions versions;
  final String branch;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final labels = context.l10n;
    final ids = versions.depotIds;
    final branches = versions.branchNames;
    final colors = ui.Theme.of(context).colorScheme;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              spacing: 12,
              children: [
                Flexible(
                  child: Text(
                    labels.lanDepotManifests,
                    style: ui.AppTextStyle.title3.of(context, emphasized: true),
                  ),
                ),
                if (branches.isNotEmpty)
                  Flexible(
                    child: ui.PopupAnchor(
                      targetBuilder: (open) => ui.Chip(
                        label: branch,
                        opensMenu: branches.length > 1,
                        onPressed: branches.length > 1 ? open : null,
                      ),
                      popupBuilder: (_) => ui.PopupMenu(
                        items: [
                          for (final name in branches)
                            ui.PopupMenuItem(
                              label: name,
                              checked: name == branch,
                              onPressed: () => onChanged(name),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (ids.isEmpty)
          SliverToBoxAdapter(
            child: ui.NullStatus(
              label: labels.gameLocalNoDepots,
              illustration: flapp.AppIllustration.data,
              scrollable: false,
            ),
          ),
        SliverList.separated(
          itemCount: ids.length,
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (context, index) {
            final id = ids[index];
            final depot = versions.remote?.depots[id];
            final local = versions.local?.depots[id];
            final pin = versions.pins[id];
            final remote = depot?.manifests[branch];
            final hasManifest = local != null || remote != null || pin != null;
            final match = branch == versions.branch
                ? versions.manifestMatches(id)
                : null;
            final tags = [
              if (depot != null) ...[
                if (depot.osList.isNotEmpty) depot.osList,
                if (depot.osArch.isNotEmpty) depot.osArch,
                if (depot.language.isNotEmpty)
                  labels.librarySteamLanguage(depot.language),
                if (depot.dlcAppId case final app?)
                  labels.gameLocalDlcDepot(app),
                if (depot.sharedAppId case final app?)
                  labels.gameLocalSharedDepot(app),
                if (!hasManifest && depot.sharedAppId == null)
                  labels.gameLocalUnavailable,
              ] else if (versions.remote != null)
                labels.gameLocalOnly,
            ];
            return ui.Card(
              inert: true,
              padding: const EdgeInsets.all(20),
              radius: ui.AppCorner.lg,
              child: ui.SelectionArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 14,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ui.GlyphIcon(
                          flapp.AppGlyphs.layers,
                          color: colors.primary,
                          size: 21,
                        ),
                        Text(
                          labels.gameDepotId(id),
                          style: ui.AppTextStyle.headline
                              .of(context)
                              .copyWith(color: colors.onSurface),
                        ),
                        if (depot != null && depot.name.isNotEmpty)
                          Text(
                            depot.name,
                            style: ui.AppTextStyle.subheadline.of(context),
                          ),
                        if (match != null)
                          flapp.DashboardChip(
                            label: match
                                ? labels.gameLocalVersionMatches
                                : labels.gameLocalVersionDiffers,
                            tone: match
                                ? flapp.DashboardChipTone.ok
                                : flapp.DashboardChipTone.warn,
                          ),
                        if (tags.isNotEmpty)
                          Text(
                            tags.join(' · '),
                            style: ui.AppTextStyle.footnote.of(context),
                          ),
                      ],
                    ),
                    if (hasManifest)
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final cells = [
                            (
                              labels.gameLocalInstalledManifest,
                              local?.gid?.toString(),
                              local?.size,
                            ),
                            (
                              '${labels.gameLocalLatestManifest} · $branch',
                              remote?.gid?.toString(),
                              remote?.size,
                            ),
                            if (pin != null)
                              (labels.gameLocalPinnedManifest, pin, null),
                          ];
                          final stacked =
                              constraints.maxWidth <
                              230 *
                                  cells.length *
                                  MediaQuery.textScalerOf(context).scale(1);
                          final width = stacked
                              ? constraints.maxWidth
                              : (constraints.maxWidth -
                                        12 * (cells.length - 1)) /
                                    cells.length;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            children: [
                              for (final (label, gid, bytes) in cells)
                                Container(
                                  width: width,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                    horizontal: 14,
                                  ),
                                  decoration: ShapeDecoration(
                                    color: ui.SurfaceLevel.block.colorOf(
                                      colors,
                                    ),
                                    shape: ui.AppShape.sm,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    spacing: 5,
                                    children: [
                                      Text(
                                        label,
                                        style: ui.AppTextStyle.caption1.of(
                                          context,
                                        ),
                                      ),
                                      Text(
                                        gid ?? '—',
                                        style: ui.AppTextStyle.subheadline
                                            .of(context, emphasized: true)
                                            .copyWith(color: colors.onSurface)
                                            .toTabular,
                                      ),
                                      if (bytes != null)
                                        Text(
                                          formatStorageBytes(bytes),
                                          style: ui.AppTextStyle.footnote.of(
                                            context,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    if (remote?.downloadSize case final download?)
                      Wrap(
                        spacing: 16,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _inline(
                            context,
                            flapp.AppGlyphs.cloudDownload,
                            '${labels.gameLocalDownload}  ${formatStorageBytes(download)}',
                          ),
                          if (remote?.size case final size? when size > 0) ...[
                            if (download <= size)
                              SizedBox(
                                width: 110,
                                child: ui.LinearProgressIndicator(
                                  value: download / size,
                                ),
                              ),
                            _inline(
                              context,
                              flapp.AppGlyphs.drive,
                              '${labels.gameLocalDepotSize}  ${formatStorageBytes(size)}',
                            ),
                          ],
                        ],
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
