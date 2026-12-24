import 'dart:async';

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../l10n/localization.dart';
import '../steam_protocol/steam_dlc_catalog.dart';
import 'game_versions.dart';

class GameDlcGallery extends StatefulWidget {
  const GameDlcGallery({
    super.key,
    required this.service,
    required this.version,
    required this.installed,
  });
  final SteamDlcCatalogService service;
  final SteamGameVersion version;
  final Set<int> installed;

  @override
  State<GameDlcGallery> createState() => _GameDlcGalleryState();
}

class _GameDlcGalleryState extends State<GameDlcGallery> {
  late SteamDlcCatalog _catalog = widget.service.fromMetadata(
    widget.version.info,
  );
  int _visible = 0;
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (_catalog.dlcIds.isNotEmpty) unawaited(_load());
  }

  Future<void> _load() async {
    final batch = _catalog.dlcIds.skip(_visible).take(12).toList();
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final resolved = await widget.service.resolve(_catalog, ids: batch);
      if (mounted) {
        _catalog = resolved;
        _visible += batch.length;
      }
    } on Exception {
      _failed = true;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final labels = context.l10n;
    final count = _catalog.dlcIds.length;
    if (count == 0) {
      return ui.NullStatus(
        label: labels.gameLocalNoDlc,
        scrollable: false,
        illustration: flapp.AppIllustration.data,
      );
    }
    final shown = _loading ? _visible + 12 : _visible;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Row(
          spacing: 12,
          children: [
            Text(
              labels.gameLocalDlcCount(count),
              style: ui.AppTextStyle.title3.of(context, emphasized: true),
            ),
            if (_loading) const ui.ActivityIndicator(size: 18),
          ],
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 16.0;
            final columns = ((constraints.maxWidth + gap) / 260).floor().clamp(
              1,
              5,
            );
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final id in _catalog.dlcIds.take(shown))
                  SizedBox(
                    width: width,
                    child: _tile(context, _catalog.dlcs[id]!),
                  ),
              ],
            );
          },
        ),
        if (!_loading && _visible < count)
          Center(
            child: ui.OutlinedButton(
              onPressed: _load,
              child: Text(_failed ? labels.retry : labels.loadMore),
            ),
          ),
      ],
    );
  }

  Widget _tile(BuildContext context, SteamDlcInfo item) {
    final labels = context.l10n;
    final title = item.localizedName(
      Localizations.localeOf(context).languageCode,
    );
    final id = labels.contentImportAppIdLabel(item.appId);
    final depots = item.depotIds;
    final installed =
        depots.isNotEmpty && depots.every(widget.installed.contains);
    return ui.Card(
      inert: true,
      radius: ui.AppCorner.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 460 / 215,
            child: flapp.AppImage(
              url: item.imageUrl,
              previewable: true,
              borderRadius: ui.AppRadius.top(ui.AppCorner.md),
              placeholderGlyph: flapp.AppGlyphs.puzzle,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 9,
              children: [
                Text(
                  title.isEmpty ? id : title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ui.AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .copyWith(
                        color: ui.Theme.of(context).colorScheme.onSurface,
                      ),
                ),
                if (title.isNotEmpty)
                  Text(id, style: ui.AppTextStyle.footnote.of(context)),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (item.depotKind == DlcDepotKind.shared)
                      flapp.DashboardChip(label: labels.luaDlcSharedDepot)
                    else if (item.depotKind == DlcDepotKind.unknown)
                      flapp.DashboardChip(label: labels.luaDlcDepotUnknown)
                    else ...[
                      if (installed)
                        flapp.DashboardChip(
                          label: labels.installed,
                          tone: flapp.DashboardChipTone.ok,
                          dot: true,
                        ),
                      for (final depot in depots)
                        flapp.DashboardChip(label: labels.gameDepotId(depot)),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
