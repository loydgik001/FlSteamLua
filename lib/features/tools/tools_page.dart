import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/routes.dart' as appui;
import 'package:flutter/widgets.dart';

import '../../app/widgets.dart' show showAction;
import '../../core/app_paths.dart';
import '../../core/game_entry.dart';
import '../../core/settings_store.dart';
import '../../core/task_center.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../lan_transfer/lan_transfer_page.dart';
import '../lan_transfer/lan_transfer_service.dart';
import '../multiplayer/multiplayer_page.dart';
import '../multiplayer/multiplayer_service.dart';
import '../patching/ticket_page.dart';
import '../steam_protocol/steam_protocol_service.dart';
import 'manifest_monitor.dart';
import 'manifest_monitor_downloads.dart';
import '../content_sources/content_source_registry.dart';
import '../kernel/kernel_service.dart';
import '../network/network_preferences.dart';
import 'online/online_pages.dart';
import 'online/online_services.dart';
import 'steam_extraction_pages.dart';
import 'denuvo_extraction_service.dart';
import 'lua_extraction_page.dart';
import 'lua_extraction_service.dart';
import 'tool_pages.dart';
import 'tools_service.dart';
import 'shortcut_icon_service.dart';
import 'shortcut_icon_page.dart';
import 'custom_status_sheet.dart';
import '../library/game_versions.dart';
import '../library/library_service.dart';
import '../preferences/settings_controller.dart';
import '../steam_versions/steam_version_service.dart';
import '../steam_versions/steam_versions_page.dart';

class ToolsController {
  ToolsController({
    required AppPaths appPaths,
    required SettingsStore settings,
    required TaskCenter tasks,
    required KernelService kernel,
    required LibraryService library,
    required ContentSourceRegistry contentSources,
    SteamProtocolService? steam,
  }) : service = ToolsService(
         paths: appPaths,
         settings: settings,
         library: library,
       ),
       _manifestClient = NetworkHttpClient(settings: settings),
       trainers = TrainerService(paths: appPaths, settings: settings),
       multiplayer = MultiplayerService(
         appPaths,
         tasks: tasks,
         settings: settings,
         library: library,
         loadPoster: (appId) async {
           final info = await contentSources.keyCache.loadPublicAppMetadata(
             appId,
           );
           final art = SteamGameVersion.fromInfo(
             info,
             language: steamLanguageFor(settings.language),
           );
           return art.heroUrl.isNotEmpty ? art.heroUrl : art.headerUrl;
         },
       ),
       onlineFix = OnlineFixService(paths: appPaths),
       extractions = LuaExtractionService(
         paths: appPaths,
         settings: settings,
         tasks: tasks,
         library: library,
       ) {
    iconRepair = steam == null
        ? null
        : ShortcutIconService(
            settings: settings,
            appInfoReader: (appId) => steam.getAppInfo(appId),
          );
    versions = SteamVersionService(
      paths: appPaths,
      settings: settings,
      library: library,
    );
    downloader = ManifestCdnDownloader(
      resolveCode: kernel.fetchManifestCode,
      localizations: () => localizationsFor(settings.language),
      client: _manifestClient,
    );
    manifestDownloads = ManifestMonitorDownloads(
      registry: contentSources,
      settings: settings,
      cdn: downloader,
    );
    monitor = ManifestMonitor(
      tasks: tasks,
      localizations: () => localizationsFor(settings.language),
      download: (request, task) async {
        await manifestDownloads.download(settings.steamPath, request, task);
      },
    );
  }

  final ToolsService service;
  late final ShortcutIconService? iconRepair;
  late final SteamVersionService versions;
  final NetworkHttpClient _manifestClient;
  late final ManifestCdnDownloader downloader;
  late final ManifestMonitorDownloads manifestDownloads;
  final TrainerService trainers;
  final MultiplayerService multiplayer;
  final OnlineFixService onlineFix;
  final LuaExtractionService extractions;
  late final ManifestMonitor monitor;

  Future<void> initialize() => trainers.loadBindings();

  Future<void> shutdown() async {
    monitor.stop();
    await multiplayer.shutdown();
    await trainers.shutdown();
  }

  void dispose() {
    extractions.dispose();
    iconRepair?.dispose();
    versions.dispose();
    monitor.dispose();
    manifestDownloads.dispose();
    downloader.dispose();
    _manifestClient.close();
    service.dispose();
    trainers.dispose();
    multiplayer.dispose();
    onlineFix.dispose();
  }
}

class ToolDestination {
  const ToolDestination({
    required this.glyph,
    required this.label,
    required this.description,
    required this.onPressed,
  });

  final ui.Glyph glyph;
  final String label;
  final String description;
  final VoidCallback onPressed;
}

typedef _ToolGroup = ({
  String title,
  Color iconBackground,
  Color iconForeground,
  List<ToolDestination> items,
});

class ToolsPage extends StatelessWidget {
  const ToolsPage({
    super.key,
    required this.appPaths,
    required this.settings,
    required this.tasks,
    this.games = const [],
    required this.controller,
    this.lanTransfer,
    this.steam,
    this.denuvoExtractions,
    this.destinations = const [],
    this.onOpenPatches,
    this.onOpenMultiplayer,
  });

  final AppPaths appPaths;
  final SettingsStore settings;
  final TaskCenter tasks;
  final List<GameEntry> games;
  final ToolsController controller;
  final LanTransferService? lanTransfer;
  final SteamProtocolService? steam;
  final DenuvoExtractionService? denuvoExtractions;
  final List<ToolDestination> destinations;
  final VoidCallback? onOpenPatches;
  final VoidCallback? onOpenMultiplayer;

  List<_ToolGroup> _groups(BuildContext context) {
    final texts = context.l10n;
    final colors = ui.Theme.of(context).colorScheme;
    void push(Widget page) => Navigator.of(context).push(
      appui.buildAppPageRoute<void>(
        context: context,
        builder: (_) => page,
        reduceMotion: MediaQuery.disableAnimationsOf(context),
      ),
    );

    return [
      (
        title: texts.lanLuaAndManifests,
        iconBackground: colors.primary,
        iconForeground: colors.onPrimary,
        items: [
          ToolDestination(
            glyph: flapp.AppGlyphs.fileConversion,
            label: texts.luaVdfConversion,
            description: texts.convertLuaVdfAndAcfFilesToASeparateOutputFolder,
            onPressed: () => push(
              ToolConverterPage(service: controller.service, tasks: tasks),
            ),
          ),
          ToolDestination(
            glyph: flapp.AppGlyphs.ksConversion,
            label: texts.ksLuaConversion,
            description: texts.ksLuaConversionDescription,
            onPressed: () => push(
              KsLuaConverterPage(service: controller.service, tasks: tasks),
            ),
          ),
          ToolDestination(
            glyph: flapp.AppGlyphs.scriptExtraction,
            label: texts.luaExtraction,
            description: texts.luaExtractionDescription,
            onPressed: () =>
                push(LuaExtractionPage(service: controller.extractions)),
          ),
          ToolDestination(
            glyph: flapp.AppGlyphs.manifestMonitor,
            label: texts.manifestMonitoring,
            description: texts.fetchMissingManifestsRequestedBySteam,
            onPressed: () => push(
              ManifestMonitorPage(
                monitor: controller.monitor,
                steamPath: settings.steamPath,
                downloads: controller.manifestDownloads,
                tasks: tasks,
              ),
            ),
          ),
        ],
      ),
      (
        title: texts.ticketTools,
        iconBackground: colors.tertiary,
        iconForeground: colors.onTertiary,
        items: [
          ToolDestination(
            glyph: flapp.AppGlyphs.ticketAuthorization,
            label: texts.denuvoAuthorization,
            description: texts.authorizationTicketDescription,
            onPressed: () => push(
              TicketPage(
                library: controller.service.library,
                settings: settings,
                paths: appPaths,
                tasks: tasks,
                games: games,
              ),
            ),
          ),
          if (denuvoExtractions case final extractions?)
            ToolDestination(
              glyph: flapp.AppGlyphs.ticketExtraction,
              label: texts.denuvoTicketExtraction,
              description: texts.denuvoTicketExtractionSummary,
              onPressed: () => push(
                DenuvoExtractionPage(service: extractions, games: games),
              ),
            ),
        ],
      ),
      (
        title: texts.gameTools,
        iconBackground: colors.secondary,
        iconForeground: colors.onSecondary,
        items: [
          if (onOpenPatches case final openPatches?)
            ToolDestination(
              glyph: flapp.AppGlyphs.gamePatch,
              label: texts.gamePatches,
              description: texts.gamePatchesToolDescription,
              onPressed: openPatches,
            ),
          ToolDestination(
            glyph: flapp.AppGlyphs.gameTrainer,
            label: texts.trainers,
            description: texts.searchDownloadAndBindTrainers,
            onPressed: () => push(
              TrainerToolsPage(
                appPaths: appPaths,
                settings: settings,
                tasks: tasks,
                service: controller.trainers,
              ),
            ),
          ),
          ToolDestination(
            glyph: flapp.AppGlyphs.connections,
            label: texts.mpTitle,
            description: texts.mpSummary,
            onPressed:
                onOpenMultiplayer ??
                () => push(MultiplayerPage(service: controller.multiplayer)),
          ),
          if (lanTransfer case final transfer?)
            ToolDestination(
              glyph: flapp.AppGlyphs.lanTransfer,
              label: texts.lanTransfer,
              description: texts.lanTransferDescription,
              onPressed: () => push(
                LanTransferPage(
                  service: transfer,
                  settings: settings,
                  games: games,
                ),
              ),
            ),
          ...destinations,
        ],
      ),
      (
        title: texts.steamClient,
        iconBackground: colors.primaryContainer,
        iconForeground: colors.onPrimaryContainer,
        items: [
          if (steam case final service?)
            ToolDestination(
              glyph: flapp.AppGlyphs.gameStatus,
              label: texts.customStatusTitle,
              description: texts.customStatusDescription,
              onPressed: () => showCustomStatusSheet(
                context,
                service: service,
                settings: settings,
              ),
            ),
          if (controller.iconRepair case final icons?)
            ToolDestination(
              glyph: flapp.AppGlyphs.shortcutRepair,
              label: texts.shortcutIconTitle,
              description: texts.shortcutIconDescription,
              onPressed: () =>
                  push(ShortcutIconPage(service: icons, tasks: tasks)),
            ),
          ToolDestination(
            glyph: flapp.AppGlyphs.clientVersions,
            label: texts.steamVersionTitle,
            description: texts.steamVersionDescription,
            onPressed: () => push(
              SteamVersionsPage(service: controller.versions, tasks: tasks),
            ),
          ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups(context);
    final grid = SettingsController.forStore(settings)
        .setting('toolsGrid', false);
    return ListenableBuilder(
      listenable: grid,
      builder: (context, _) => flapp.AppScaffold(
        title: context.l10n.tools,
        actions: [
          ui.IconButton(
            key: const ValueKey('tools-view-toggle'),
            tooltip: grid.value ? context.l10n.listView : context.l10n.grid,
            onPressed: () => showAction(context, () => grid.set(!grid.value)),
            icon: ui.GlyphIcon(
              grid.value ? flapp.AppGlyphs.appsList : flapp.AppGlyphs.appGrid,
            ),
          ),
        ],
        body: ListView(
          key: PageStorageKey(grid.value ? 'tools-grid' : 'tools-list'),
          padding: ui.Scrollbar.pageContentPadding(
            context,
            top: flapp.pageContentTopInset,
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            if (grid.value)
              _ToolGrid(groups: groups)
            else
              for (final group in groups)
                ui.generateSection(
                  title: group.title,
                  items: [
                    for (final item in group.items) _ToolRow(entry: item),
                  ],
                ),
          ],
        ),
      ),
    );
  }
}

class _ToolRow extends StatelessWidget {
  const _ToolRow({required this.entry});

  final ToolDestination entry;

  @override
  Widget build(BuildContext context) => ui.DecorationListItem(
    leading: ui.GlyphIcon(entry.glyph, size: 20),
    title: Text(entry.label),
    subtitle: Text(
      entry.description,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    ),
    trailing: const ui.GlyphIcon(flapp.AppGlyphs.chevronForward, size: 18),
    onPressed: entry.onPressed,
  );
}

class _ToolGrid extends StatelessWidget {
  const _ToolGrid({required this.groups});

  final List<_ToolGroup> groups;

  static const _gap = 16.0;
  static const _inset = 12.0;
  static const _maxColumns = 4;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final minWidth = MediaQuery.textScalerOf(context).scale(128);
      final width = constraints.maxWidth;
      final half = (width - _gap) / 2;
      final groupWidth = half >= _maxColumns * minWidth + 2 * _inset
          ? half
          : width;
      final innerWidth = groupWidth - 2 * _inset;
      final columns = (innerWidth / minWidth).floor().clamp(1, _maxColumns);
      return Wrap(
        spacing: _gap,
        runSpacing: _gap,
        children: [
          for (final group in groups)
            SizedBox(
              width: groupWidth,
              child: _panel(group, innerWidth / columns),
            ),
        ],
      );
    },
  );

  Widget _panel(_ToolGroup group, double itemWidth) => ui.Card(
    radius: ui.AppCorner.xxl,
    inert: true,
    child: Padding(
      padding: const EdgeInsets.all(_inset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ui.ListHeader(
            title: group.title,
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
          ),
          Wrap(
            children: [
              for (final item in group.items)
                SizedBox(
                  width: itemWidth,
                  child: _ToolIcon(group: group, entry: item),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _ToolIcon extends StatelessWidget {
  const _ToolIcon({required this.group, required this.entry});

  final _ToolGroup group;
  final ToolDestination entry;

  @override
  Widget build(BuildContext context) {
    return ui.Tooltip(
      message: entry.description,
      child: ui.PressSurface(
        fill: const Color(0x00000000),
        shape: ui.AppShape.md,
        onPressed: entry.onPressed,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: ShapeDecoration(
                shape: ui.AppShape.lg,
                color: group.iconBackground,
              ),
              child: SizedBox.square(
                dimension: 64,
                child: Center(
                  child: ui.GlyphIcon(
                    entry.glyph,
                    size: 32,
                    color: group.iconForeground,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              entry.label,
              textAlign: TextAlign.center,
              style: ui.AppTextStyle.subheadline.of(context, emphasized: true),
            ),
          ],
        ),
      ),
    );
  }
}
