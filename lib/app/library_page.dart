import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/routes.dart' as appui;

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/services.dart';

import '../core/async_setting.dart';
import '../core/game_entry.dart';
import '../core/settings_store.dart';
import '../features/library/library_service.dart';
import '../features/library/library_preferences.dart';
import '../features/library/game_file_validation.dart';
import '../features/content_sources/content_import_dialog.dart';
import '../features/library/lua_editor_page.dart';
import '../features/steam_protocol/steam_dlc_catalog.dart';
import '../features/lan_transfer/lan_transfer_page.dart';
import '../features/library/game_card.dart';
import '../features/patching/cw_authorization.dart';
import '../features/patching/clear_game_tickets.dart';
import '../features/patching/ticket_authorization.dart';
import '../features/patching/ticket_page.dart';
import '../features/preferences/settings_controller.dart';
import '../features/tools/online/online_pages.dart';
import '../features/store/store_service.dart';
import 'app_services.dart';
import 'presentation/collection_groups.dart';
import 'support_sheet.dart';
import 'widgets.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

Future<void> importLibraryFiles(
  BuildContext context,
  AppServices services, {
  List<String>? sourcePaths,
  bool overwrite = false,
}) async {
  final sources =
      sourcePaths ??
      (await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: [
          'lua',
          'bin',
          'manifest',
          'zip',
          '7z',
          'rar',
          'tar',
          'tgz',
          'gz',
          ...authorizationTicketExtensions,
        ],
      ))?.paths.whereType<String>().toList();
  if (sources == null || sources.isEmpty || !context.mounted) return;
  final ticketSources = sources.where(isAuthorizationTicketFile).toList();
  if (ticketSources.isNotEmpty) {
    if (sources.length != 1) {
      appui.showAppError(
        context,
        FormatException(context.l10n.importOneTicketFileAtATime),
      );
      return;
    }
    try {
      final ticketFile = File(ticketSources.single);
      if (ticketFile.lengthSync() > 2 * 1024 * 1024) {
        throw const FormatException('Ticket file exceeds 2 MiB');
      }
      final ticket = parseAuthorizationTicketFile(
        ticketFile.path,
        ticketFile.readAsBytesSync(),
      );
      if (!context.mounted) return;
      final game =
          services.library.games
              .where((game) => game.appId == ticket.appId)
              .firstOrNull ??
          GameEntry(appId: ticket.appId, name: 'AppID ${ticket.appId}');
      await Navigator.of(context).push(
        appui.buildAppPageRoute<void>(
          context: context,
          builder: (_) => TicketPage(
            library: services.library,
            settings: services.settings,
            paths: services.paths,
            tasks: services.tasks,
            game: game,
            games: services.library.games,
            initialTicket: ticket,
          ),
          reduceMotion: MediaQuery.disableAnimationsOf(context),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      if (error is CwAuthorizationException) {
        final texts = context.l10n;
        final message = switch (error.failure) {
          CwAuthorizationFailure.decrypt => texts.ticketCwDecryptFailed,
          CwAuthorizationFailure.unsupportedVersion =>
            texts.ticketCwUnsupportedVersion,
          CwAuthorizationFailure.invalidFile => texts.ticketCwInvalidFile,
        };
        appui.showAppError(context, FormatException(message));
      } else {
        appui.showAppError(context, error);
      }
    }
    return;
  }
  await showLocalContentImportDialog(
    context,
    resolver: services.contentResolver,
    importer: services.contentImporter,
    tasks: services.tasks,
    paths: sources,
  );
}

Future<bool?> _showLibraryResult(
  BuildContext context,
  ImportResult result, {
  required String title,
  bool allowOverwrite = false,
}) => ui.showFloatingDialog<bool>(
  context: context,
  child: Builder(
    builder: (context) => ui.AlertDialog(
      title: title,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.l10n.close),
        ),
        if (allowOverwrite && result.skipped.isNotEmpty)
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.backUpAndReimportWithOverwrite),
          ),
      ],
      child: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.completedSkippedFailed(
                  (result.written.length).toString(),
                  (result.skipped.length).toString(),
                  (result.errors.length).toString(),
                ),
              ),
              for (final group in [
                (context.l10n.completed, result.written),
                (context.l10n.existingFilesLeftUnchanged, result.skipped),
                (
                  context.l10n.errors,
                  result.errors.entries
                      .map((entry) => '${entry.key}\n${entry.value}')
                      .toList(),
                ),
              ])
                if (group.$2.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Text(group.$1, style: AppTextStyle.subheadline.of(context)),
                  const SizedBox(height: 8),
                  SelectableText(group.$2.join('\n')),
                ],
            ],
          ),
        ),
      ),
    ),
  ),
);

typedef _LibraryView = ({
  int scope,
  LibraryStyle style,
  LibraryLayout layout,
  LibrarySize size,
});

extension on _LibraryView {
  bool get compact => layout == LibraryLayout.compact;
  bool get showActions => !compact || scope == 1;
  bool get showStatus => size != LibrarySize.small;
  int get titleLines => size == LibrarySize.large ? 2 : 1;
  double get spacing => switch (layout) {
    LibraryLayout.compact => 8,
    LibraryLayout.standard => 16,
    LibraryLayout.comfortable => 24,
  };

  Size get thumbnail => switch (size) {
    LibrarySize.small => const Size(72, 40),
    LibrarySize.medium => const Size(100, 54),
    LibrarySize.large => const Size(136, 74),
  };
}

class LibraryPage extends StatefulWidget {
  const LibraryPage({
    super.key,
    required this.services,
    required this.detailBuilder,
    required this.onSettings,
    this.onDestination,
    this.initialTab,
    this.tabRequest = 0,
  });
  final AppServices services;
  final Widget Function(GameEntry) detailBuilder;
  final VoidCallback onSettings;
  final void Function(String destination, GameEntry game)? onDestination;
  final int? initialTab;
  final int tabRequest;
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage>
    with GroupedPage<LibraryPage> {
  @override
  GroupScope get groupScope => GroupScope.library;
  @override
  SettingsStore get groupSettings => widget.services.settings;

  final _search = TextEditingController();
  final _contentKey = GlobalKey();
  final _selected = <int>{};
  final _metadataAttempted = <int>{};
  final _metadataErrors = <int, String>{};
  final _metadataCancellation = Completer<void>();
  late final flapp.AppBarSearchState _searchState;
  SettingsController get _preferences => widget.services.settingsController;
  late int? _requestedTab = widget.initialTab;
  int get _scope => _requestedTab ?? _preferences.libraryTab.value;
  bool _selectionMode = false;
  bool _dragging = false;
  bool _importing = false;
  bool _metadataBusy = false;
  bool _metadataScheduled = false;
  bool _clearingTickets = false;
  late final _ticketStore = TicketAuthorizationStore(
    paths: widget.services.paths,
    library: widget.services.library,
  );

  LibraryService get _library => widget.services.library;

  @override
  void initState() {
    super.initState();
    _searchState = flapp.AppBarSearchState(
      onSearch: (query) {
        _search.text = query;
        setState(() {});
      },
    );
    _library.addListener(_libraryChanged);
    _scheduleMetadata();
  }

  @override
  void didUpdateWidget(LibraryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final requested = oldWidget.tabRequest != widget.tabRequest;
    if (requested || oldWidget.initialTab != widget.initialTab) {
      if (requested || _scope != widget.initialTab) _resetSelection();
      _requestedTab = widget.initialTab;
    }
    if (oldWidget.services.library != _library) {
      oldWidget.services.library.removeListener(_libraryChanged);
      _library.addListener(_libraryChanged);
      resetGroup();
      _metadataAttempted.clear();
      _metadataErrors.clear();
      _scheduleMetadata();
    }
  }

  void _libraryChanged() => _scheduleMetadata();

  void _scheduleMetadata() {
    if (_metadataScheduled || _metadataBusy) return;
    _metadataScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _metadataScheduled = false;
      if (mounted) _fetchMetadata();
    });
  }

  Future<void> _fetchMetadata({
    bool refresh = false,
    bool failedOnly = false,
  }) async {
    final localeText = context.l10n;
    if (_metadataBusy) return;
    final candidates = _library.games
        .where(
          (game) => failedOnly
              ? _metadataErrors.containsKey(game.appId)
              : refresh
              ? (_scope == 0 ? game.hasLua : game.isInstalled)
              : game.hasLua &&
                    game.name == 'App ${game.appId}' &&
                    !_metadataAttempted.contains(game.appId),
        )
        .toList();
    if (candidates.isEmpty) return;
    setState(() => _metadataBusy = true);
    _metadataAttempted.addAll(candidates.map((game) => game.appId));
    final errors = <int, String>{};
    try {
      await widget.services.tasks.run(localeText.fetchGameNamesAndCovers, (
        task,
      ) async {
        for (var i = 0; i < candidates.length; i++) {
          task.checkCancelled();
          if (!mounted) throw const StoreRequestCancelled();
          final game = candidates[i];
          var name = game.name;
          try {
            final detail = await widget.services.network.scrapeGame(
              game.appId,
              store: widget.services.store,
              cancelled: _metadataCancellation.future,
            );
            name = detail.name;
            if (!mounted) return;
            if (_library.games.any((entry) => entry.appId == game.appId)) {
              await _library.updateGameMetadata(
                game.appId,
                name: detail.name,
                coverUrl: detail.coverUrl,
              );
            }
            _metadataErrors.remove(game.appId);
          } on StoreRequestCancelled {
            rethrow;
          } catch (error) {
            errors[game.appId] = '$error';
            _metadataErrors[game.appId] = '$error';
          }
          task.report(
            '${game.appId}: ${errors[game.appId] ?? name}',
            (i + 1) / candidates.length,
          );
        }
        if (errors.isNotEmpty) {
          throw StateError(
            errors.entries
                .map((entry) => '${entry.key}: ${entry.value}')
                .join('\n'),
          );
        }
      });
    } catch (error) {
      if (mounted && errors.isEmpty) {
        _metadataErrors[candidates.first.appId] = '$error';
      }
    } finally {
      if (mounted) {
        setState(() => _metadataBusy = false);
        _scheduleMetadata();
      }
    }
  }

  @override
  void dispose() {
    _library.removeListener(_libraryChanged);
    _metadataCancellation.complete();
    _search.dispose();
    super.dispose();
  }

  void _save<T>(AsyncSetting<T> setting, T value) {
    if (setting.value == value) return;
    unawaited(showAction(context, () => setting.set(value)));
  }

  void _resetSelection() {
    resetGroup();
    _selected.clear();
    _selectionMode = false;
  }

  void _selectScope(int scope) {
    if (_scope == scope) return;
    setState(() {
      _requestedTab = null;
      _resetSelection();
    });
    _save(_preferences.libraryTab, scope);
  }

  List<GameEntry> _scopeGames(LibraryService library) {
    final lua = _scope == 0;
    return library.games
        .where((game) => lua ? game.hasLua : game.isInstalled)
        .toList();
  }

  List<GameEntry> _filtered(List<GameEntry> scopeGames, LibraryFilter filter) {
    final term = _search.text.trim().toLowerCase();
    final sort = _preferences.librarySort.value;
    final games = scopeGames
        .where(
          (game) =>
              (term.isEmpty ||
                  game.name.toLowerCase().contains(term) ||
                  '${game.appId}'.contains(term)) &&
              filter.matches(game),
        )
        .toList();
    games.sort(
      (a, b) => switch (sort) {
        LibrarySort.nameDescending => b.name.toLowerCase().compareTo(
          a.name.toLowerCase(),
        ),
        LibrarySort.appId => a.appId.compareTo(b.appId),
        LibrarySort.appIdDescending => b.appId.compareTo(a.appId),
        LibrarySort.recent => (b.lastPlayed ?? DateTime(1970)).compareTo(
          a.lastPlayed ?? DateTime(1970),
        ),
        LibrarySort.playtime => (b.playtimeMinutes ?? -1).compareTo(
          a.playtimeMinutes ?? -1,
        ),
        LibrarySort.name => a.name.toLowerCase().compareTo(
          b.name.toLowerCase(),
        ),
      },
    );
    return games;
  }

  void _toggleSelection(GameEntry game) => setState(() {
    if (!_selected.add(game.appId)) _selected.remove(game.appId);
  });

  Future<void> _import(List<String>? sources) async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      await importLibraryFiles(context, widget.services, sourcePaths: sources);
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _importFolder() async {
    final localeText = context.l10n;
    final path = await FilePicker.platform.getDirectoryPath(
      dialogTitle: localeText.chooseALuaAndManifestFolder,
    );
    if (path != null && mounted) await _import([path]);
  }

  void _openDetails(GameEntry game) => Navigator.of(context).push(
    appui.buildAppPageRoute<void>(
      context: context,
      builder: (_) => widget.detailBuilder(game),
      reduceMotion: MediaQuery.disableAnimationsOf(context),
    ),
  );

  Future<void> _export(Iterable<GameEntry> games) async {
    final localeText = context.l10n;
    final entries = games.toList();
    if (entries.isEmpty) return;
    final directory = await FilePicker.platform.getDirectoryPath(
      dialogTitle: localeText.exportLuaToFolder,
    );
    if (directory == null || !mounted) return;
    await showAction(context, () async {
      final result = await widget.services.tasks.run(
        localeText.exportLua,
        (task) => _library.exportLua(
          entries.map((game) => game.appId),
          directory,
          context: task,
        ),
      );
      if (mounted) {
        await _showLibraryResult(
          context,
          result,
          title: localeText.exportResults,
        );
      }
    });
  }

  Future<void> _batch(String operation, List<GameEntry> games) async {
    final localeText = context.l10n;
    final targets = games
        .where(
          (game) =>
              game.hasLua &&
              (operation == 'delete' ||
                  _library.luaEnabledState(game.appId).value !=
                      (operation == 'enable')),
        )
        .toList();
    if (targets.isEmpty) return;
    final title = switch (operation) {
      'enable' => localeText.enableSelectedLua,
      'disable' => localeText.disableSelectedLua,
      _ => localeText.deleteLua,
    };
    if (operation == 'delete') {
      final accepted = await ui.showFloatingDialog<bool>(
        context: context,
        child: Builder(
          builder: (context) => ui.AlertDialog(
            title: localeText.deleteLuaFiles((targets.length).toString()),
            destructive: true,
            actions: [
              ui.TextButton(
                child: Text(localeText.cancel),
                onPressed: () => Navigator.pop(context, false),
              ),
              ui.TextButton(
                child: Text(localeText.delete),
                onPressed: () => Navigator.pop(context, true),
              ),
            ],
            child: Text(
              localeText
                  .onlySelectedLuaFilesWillBeDeletedSteamGamesAndSavesAreKept(
                    (targets.map((game) => game.name).join('\n')).toString(),
                  ),
            ),
          ),
        ),
      );
      if (accepted != true || !mounted) return;
    }
    await showAction(context, () async {
      final ids = targets.map((game) => game.appId).toList();
      final result = await widget.services.tasks.run(
        title,
        (task) => operation == 'delete'
            ? _library.deleteLuaFiles(ids, context: task)
            : _library.setLuaEnabled(ids, operation == 'enable', context: task),
      );
      if (!mounted) return;
      setState(() {
        for (final game in targets) {
          if (!result.errors.containsKey('${game.appId}')) {
            _selected.remove(game.appId);
          }
        }
      });
      if (result.errors.isNotEmpty) {
        await _showLibraryResult(context, result, title: title);
      } else {
        appui.showAppSuccess(context, '$title · ${result.written.length}');
      }
    });
  }

  ui.PopupMenuItem _menuItem(
    String action,
    GameEntry game,
    String label,
    ui.Glyph glyph, {
    bool danger = false,
    ui.PopupMenuSection? section,
  }) => ui.PopupMenuItem(
    label: label,
    glyph: glyph,
    section: section,
    danger: danger,
    onPressed: () => _action(action, game),
  );

  List<ui.PopupMenuItem> _menuItems(GameEntry game) {
    final luaEnabled = game.hasLua
        ? _library.luaEnabledState(game.appId).value
        : game.luaEnabled;
    final luaActions = [
      if (game.hasLua)
        _menuItem('edit', game, context.l10n.editLua, flapp.AppGlyphs.edit),
      if (game.hasLua)
        _menuItem(
          'toggle',
          game,
          luaEnabled ? context.l10n.disableLua : context.l10n.enableLua,
          luaEnabled ? flapp.AppGlyphs.block : flapp.AppGlyphs.checkCircle,
        ),
      if (game.hasLua && widget.onDestination != null)
        _menuItem(
          'lua_dlc_management',
          game,
          context.l10n.dlcAnalysis,
          flapp.AppGlyphs.addCircle,
        ),
      if (game.hasLua)
        _menuItem(
          'export',
          game,
          context.l10n.exportLua,
          flapp.AppGlyphs.export,
          section: const ui.PopupMenuSection(),
        ),
      if (widget.onDestination != null)
        _menuItem(
          'lua_extraction',
          game,
          context.l10n.luaExtraction,
          flapp.AppGlyphs.export,
        ),
      if (game.hasLua)
        _menuItem(
          'lua-folder',
          game,
          context.l10n.openLuaFolder,
          flapp.AppGlyphs.resources,
        ),
    ];
    final manifestActions = [
      if (game.hasLua && game.isInstalled)
        _menuItem(
          'validate-files',
          game,
          context.l10n.validateGameFiles,
          flapp.AppGlyphs.checkCircle,
        ),
      if (game.hasLua)
        _menuItem(
          'pin-latest',
          game,
          context.l10n.pinLatestPublicVersion,
          flapp.AppGlyphs.pin,
        ),
      if (game.hasLua && game.isInstalled)
        _menuItem(
          'pin-installed',
          game,
          context.l10n.pinInstalledVersion,
          flapp.AppGlyphs.pin,
        ),
      if (game.hasLua && game.versionPinned)
        _menuItem(
          'unpin',
          game,
          context.l10n.unpinVersion,
          flapp.AppGlyphs.lockOpen,
        ),
      if (game.hasLua)
        _menuItem(
          'copy-download-commands',
          game,
          context.l10n.copyLuaDownloadCommands,
          flapp.AppGlyphs.copy,
        ),
      if (widget.services.tools.service.hasAppManifest(game))
        _menuItem(
          'clear-manifests',
          game,
          context.l10n.clearDownloadedManifests,
          flapp.AppGlyphs.delete,
          section: const ui.PopupMenuSection(),
        ),
    ];
    final gameToolActions = [
      if (widget.onDestination != null) ...[
        _menuItem(
          'cloud',
          game,
          context.l10n.manageGameSaves,
          flapp.AppGlyphs.cloudSync,
        ),
        _menuItem(
          'achievements',
          game,
          context.l10n.editAchievements,
          flapp.AppGlyphs.star,
        ),
        _menuItem(
          'patch_settings',
          game,
          context.l10n.gamePatches,
          flapp.AppGlyphs.tools,
        ),
        _menuItem(
          'trainers',
          game,
          context.l10n.trainers,
          flapp.AppGlyphs.tools,
        ),
      ],
      if (game.isInstalled)
        _menuItem(
          'game-folder',
          game,
          context.l10n.openGameFolder,
          flapp.AppGlyphs.resources,
          section: widget.onDestination == null
              ? null
              : const ui.PopupMenuSection(),
        ),
      if (game.isInstalled)
        _menuItem(
          'lan-send',
          game,
          context.l10n.lanSendToLan,
          flapp.AppGlyphs.send,
        ),
    ];
    final ticketActions = [
      if (widget.onDestination != null)
        _menuItem(
          'denuvo_extraction',
          game,
          context.l10n.denuvoTicketExtraction,
          flapp.AppGlyphs.key,
        ),
      _menuItem(
        'ticket-registry',
        game,
        context.l10n.openTicketRegistry,
        flapp.AppGlyphs.key,
      ),
      ui.PopupMenuItem(
        label: context.l10n.clearTicketAuthorization,
        glyph: flapp.AppGlyphs.delete,
        section: const ui.PopupMenuSection(),
        danger: true,
        onPressed: _clearingTickets
            ? null
            : () => _action('clear-ticket', game),
      ),
    ];
    final linkActions = [
      _menuItem('steamdb', game, context.l10n.openSteamDb, flapp.AppGlyphs.dns),
      _menuItem(
        'steam-store',
        game,
        context.l10n.openSteamStore,
        flapp.AppGlyphs.openExternal,
      ),
    ];
    return [
      _menuItem('copy-id', game, context.l10n.copyAppid, flapp.AppGlyphs.copy),
      _menuItem(
        'favorite',
        game,
        game.isFavorite ? context.l10n.unfavorite : context.l10n.favorite,
        flapp.AppGlyphs.star,
      ),
      ?membershipItem(
        game.appId.toString(),
        favorite: _library.games.any((entry) => entry.isFavorite)
            ? ui.PopupMenuItem(
                label: context.l10n.likedGroup,
                checked: game.isFavorite,
                onPressed: () => _action('favorite', game),
              )
            : null,
      ),
      if (luaActions.isNotEmpty)
        ui.PopupMenuItem(
          label: context.l10n.lua,
          glyph: flapp.AppGlyphs.code,
          subItems: luaActions,
        ),
      if (manifestActions.isNotEmpty)
        ui.PopupMenuItem(
          label: context.l10n.manifests,
          glyph: flapp.AppGlyphs.layers,
          subItems: manifestActions,
        ),
      if (gameToolActions.isNotEmpty)
        ui.PopupMenuItem(
          label: context.l10n.gameTools,
          glyph: flapp.AppGlyphs.tools,
          subItems: gameToolActions,
        ),
      ui.PopupMenuItem(
        label: context.l10n.ticketTools,
        glyph: flapp.AppGlyphs.key,
        subItems: ticketActions,
      ),
      ui.PopupMenuItem(
        label: context.l10n.libraryExternalLinks,
        glyph: flapp.AppGlyphs.openExternal,
        subItems: linkActions,
      ),
      if (game.hasLua)
        _menuItem(
          'delete',
          game,
          context.l10n.deleteLua,
          flapp.AppGlyphs.delete,
          section: const ui.PopupMenuSection(),
          danger: true,
        ),
    ];
  }

  Future<void> _action(String action, GameEntry game) async {
    final localeText = context.l10n;
    if (action == 'edit') {
      await Navigator.of(context).push(
        appui.buildAppPageRoute<void>(
          context: context,
          builder: (_) => LuaEditorPage(
            library: _library,
            game: game,
            tasks: widget.services.tasks,
            catalogService: SteamDlcCatalogService(
              keyCache: widget.services.keyCache,
            ),
          ),
        ),
      );
    } else if (action == 'toggle') {
      await _toggleLua(game.appId, !_library.luaEnabledState(game.appId).value);
    } else if (action == 'export') {
      await _export([game]);
    } else if (action == 'delete') {
      await _batch('delete', [game]);
    } else if (action == 'lua-folder') {
      await showAction(
        context,
        () => _library.openLuaDirectory(appId: game.appId),
      );
    } else if (action == 'game-folder') {
      await showAction(context, () => _library.openDirectory(game.appId));
    } else if (action == 'steamdb') {
      await showAction(context, () => _library.openSteamDb(game.appId));
    } else if (action == 'ticket-registry') {
      await showAction(context, () => _library.openTicketRegistry(game.appId));
    } else if (action == 'steam-store') {
      await showAction(context, () => _library.openStore(game.appId));
    } else if (action == 'clear-ticket') {
      if (_clearingTickets) return;
      setState(() => _clearingTickets = true);
      try {
        await showAction(
          context,
          () => clearGameTickets(
            context,
            game: game,
            library: _library,
            store: _ticketStore,
            tasks: widget.services.tasks,
          ),
        );
      } finally {
        if (mounted) setState(() => _clearingTickets = false);
      }
    } else if (action == 'validate-files') {
      await requestGameFileValidation(
        context,
        game: game,
        library: _library,
        tasks: widget.services.tasks,
      );
    } else if (action == 'lan-send') {
      final session = await showLanTransferSendSheet(
        context,
        service: widget.services.lanTransfer,
        settings: widget.services.settings,
        game: game,
      );
      if (session != null && mounted) {
        await openLanTransferSessionPage(
          context,
          service: widget.services.lanTransfer,
          settings: widget.services.settings,
          session: session,
        );
      }
    } else if (action == 'favorite') {
      await showAction(
        context,
        () => _library.setFavorite(game.appId, !game.isFavorite),
      );
    } else if (action == 'copy-id') {
      await Clipboard.setData(ClipboardData(text: '${game.appId}'));
    } else if (action == 'copy-download-commands') {
      await showAction(context, () async {
        final commands = await _library.readLuaDownloadCommands(game.appId);
        if (!mounted) return;
        if (commands.isEmpty) {
          appui.showAppFeedback(
            context,
            localeText.luaDownloadCommandsUnavailable,
            level: flapp.MessageLevel.warning,
          );
          return;
        }
        await Clipboard.setData(ClipboardData(text: commands));
        if (mounted) {
          appui.showAppSuccess(context, localeText.luaDownloadCommandsCopied);
        }
      });
    } else if (action == 'clear-manifests') {
      final accepted = await ui.showFloatingDialog<bool>(
        context: context,
        child: Builder(
          builder: (context) => ui.AlertDialog(
            title: localeText.clearDownloadedManifests,
            destructive: true,
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(localeText.cancel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(localeText.clear),
              ),
            ],
            child: Text(
              localeText.clearDownloadedManifestsDescription(game.name),
            ),
          ),
        ),
      );
      if (accepted != true || !mounted) return;
      await showAction(context, () async {
        final count = await widget.services.tools.service
            .clearDepotcacheManifests(game);
        if (!mounted) return;
        if (count == 0) {
          appui.showAppFeedback(context, localeText.noDownloadedManifests);
        } else {
          appui.showAppSuccess(
            context,
            localeText.downloadedManifestsCleared('$count'),
          );
        }
      });
    } else if (action.startsWith('pin-') || action == 'unpin') {
      await showAction(
        context,
        () => widget.services.tasks.run(localeText.updateManifestPins, (
          task,
        ) async {
          final tools = widget.services.tools.service;
          if (action == 'unpin') {
            await tools.unpinManifests(game);
          } else {
            final ids = action == 'pin-installed'
                ? await tools.installedManifests(game)
                : await tools.latestManifests(
                    game.appId,
                    (await tools.depots(game)).map((depot) => depot.id),
                  );
            if (ids.isEmpty) {
              throw const FormatException(
                'No matching depot manifests were found',
              );
            }
            task.checkCancelled();
            await tools.pinManifests(game, ids);
          }
        }, appId: game.appId),
      );
    } else {
      widget.onDestination?.call(action, game);
    }
  }

  Future<void> _toggleLua(int appId, bool enabled) =>
      showAction(context, () => _library.toggleLua(appId, enabled));

  Widget _actions(GameEntry game, _LibraryView view) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (view.scope == 1) ...[
          ui.PopupAnchor(
            targetBuilder: (open) => IconButton(
              key: ValueKey('online-launch-${game.appId}'),
              tooltip: context.l10n.onlineLaunch,
              onPressed: game.isRunning ? null : open,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.connections, size: 19),
            ),
            popupBuilder: (_) => ui.PopupMenu(
              items: [
                ui.PopupMenuItem(
                  label: context.l10n.onlineFixOnly,
                  glyph: flapp.AppGlyphs.connections,
                  onPressed: () => showAction(
                    context,
                    () => _library.launch(
                      game.appId,
                      launchArguments: const ['-onlinefix'],
                    ),
                  ),
                ),
                ui.PopupMenuItem(
                  label: context.l10n.onlineFixWithRealAppId,
                  glyph: flapp.AppGlyphs.link,
                  onPressed: () => showAction(
                    context,
                    () => _library.launch(
                      game.appId,
                      launchArguments: const ['-onlinefix', '-realappid'],
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: (game.isRunning
                ? context.l10n.stopGame
                : context.l10n.launchGame),
            icon: ui.GlyphIcon(
              flapp.AppGlyphs.playPause(game.isRunning ? 1 : 0),
              size: 20,
            ),
            onPressed: () => showAction(
              context,
              () => game.isRunning
                  ? _library.stop(game.appId)
                  : _library.launch(game.appId),
            ),
          ),
        ] else ...[
          IconButton(
            tooltip: context.l10n.editLua,
            icon: const ui.GlyphIcon(flapp.AppGlyphs.edit, size: 19),
            onPressed: () => _action('edit', game),
          ),
          ui.Switch(
            value: _library.luaEnabledState(game.appId).value,
            onChanged: (enabled) => _toggleLua(game.appId, enabled),
          ),
        ],
        if (!view.compact)
          ui.PopupAnchor(
            targetBuilder: (open) => IconButton(
              tooltip: context.l10n.manage2(game.name),
              onPressed: open,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.more, size: 20),
            ),
            popupBuilder: (_) =>
                ui.PopupMenu(items: _menuItems(game), maxVisibleItems: 9),
          ),
      ],
    );
  }

  Widget _selectBox(GameEntry game) => ui.Checkbox(
    value: _selected.contains(game.appId),
    onChanged: (_) => _toggleSelection(game),
  );

  Widget _cardCaption(GameEntry game, _LibraryView view) {
    final caption = Text(
      view.scope == 0
          ? context.l10n.appIdFallback(game.appId.toString())
          : formatGamePlaytime(context.l10n, game.playtimeMinutes),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: ui.AppTextStyle.caption1
          .of(context)
          .copyWith(color: context.colorScheme.onSurfaceVariant),
    );
    if (view.showStatus || view.showActions) return caption;
    return Row(
      spacing: 6,
      children: [
        Flexible(child: caption),
        ui.Tooltip(
          message: game.luaEnabled
              ? context.l10n.luaEnabled
              : context.l10n.luaDisabled2,
          child: ui.GlyphIcon(
            game.luaEnabled
                ? flapp.AppGlyphs.checkCircle
                : flapp.AppGlyphs.block,
            size: 14,
            color: game.luaEnabled
                ? context.colorScheme.primary
                : context.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _card(GameEntry game, _LibraryView view, double? coverHeight) =>
      ui.ContextMenuRegion(
        key: ValueKey(game.appId),
        menuBuilder: _selectionMode ? null : (_) => _menuItems(game),
        maxVisibleItems: 9,
        child: Stack(
          children: [
            Positioned.fill(
              child: GameCard(
                game: game,
                settings: widget.services.settings,
                detailBuilder: widget.detailBuilder,
                coverHeight: coverHeight,
                showStatus: view.showStatus,
                titleLines: view.titleLines,
                onFavorite: _selectionMode
                    ? null
                    : () => _action('favorite', game),
                onTap: _selectionMode ? () => _toggleSelection(game) : null,
                footer: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _cardCaption(game, view),
                    if (!_selectionMode && view.showActions)
                      Align(
                        alignment: Alignment.centerRight,
                        child: _actions(game, view),
                      ),
                  ],
                ),
              ),
            ),
            if (_selectionMode)
              Positioned(
                top: 6,
                left: 6,
                child: ui.Surface(
                  color: Theme.of(context).colorScheme.surface,
                  shape: ui.AppShape.circle,
                  child: _selectBox(game),
                ),
              ),
          ],
        ),
      );

  Widget _listTile(GameEntry game, _LibraryView view, {String? tableDetail}) =>
      ui.ContextMenuRegion(
        key: ValueKey(game.appId),
        menuBuilder: _selectionMode ? null : (_) => _menuItems(game),
        maxVisibleItems: 9,
        child: ui.Card(
          padding: EdgeInsets.zero,
          onPressed: () =>
              _selectionMode ? _toggleSelection(game) : _openDetails(game),
          child: ui.ListRow(
            minHeight: view.thumbnail.height + view.spacing,
            minVerticalPadding: view.spacing / 2,
            horizontalTitleGap: view.spacing,
            leading: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_selectionMode) _selectBox(game),
                ClipPath(
                  clipper: ShapeBorderClipper(shape: ui.AppShape.sm),
                  child: SizedBox.fromSize(
                    size: view.thumbnail,
                    child: GameCoverImage(
                      game: game,
                      settings: widget.services.settings,
                    ),
                  ),
                ),
              ],
            ),
            title: Text(
              game.name,
              maxLines: view.titleLines,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              [
                [
                  context.l10n.appIdFallback(game.appId.toString()),
                  if (game.isInstalled) context.l10n.installed,
                  if ((tableDetail != null || !view.showActions) && game.hasLua)
                    game.luaEnabled
                        ? context.l10n.luaEnabled
                        : context.l10n.luaDisabled2,
                  if (game.versionPinned) context.l10n.versionPinned,
                  if (game.isRunning) context.l10n.running,
                ].join(' · '),
                ?tableDetail,
              ].join('\n'),
              maxLines: tableDetail == null ? null : 3,
              overflow: tableDetail == null ? null : TextOverflow.ellipsis,
            ),
            trailing: !_selectionMode && view.showActions
                ? _actions(game, view)
                : null,
          ),
        ),
      );

  String _tableDetail(GameEntry game, int scope) => scope == 0
      ? game.luaPath!
      : formatGamePlaytime(context.l10n, game.playtimeMinutes);

  List<flapp.RecordColumn<GameEntry>> _tableColumns(_LibraryView view) => [
    if (_selectionMode)
      flapp.RecordColumn(
        ui.TableColumn(
          'selection',
          context.l10n.select,
          width: 48,
          resizable: false,
        ),
        cell: (_, game) => _selectBox(game),
      ),
    flapp.RecordColumn(
      ui.TableColumn('game', context.l10n.game, flex: 2),
      cell: (_, game) => flapp.RecordCellText(game.name),
    ),
    flapp.RecordColumn(
      const ui.TableColumn('app-id', 'AppID', width: 96, end: true),
      cell: (_, game) => flapp.RecordCellText('${game.appId}'),
    ),
    flapp.RecordColumn(
      ui.TableColumn('status', context.l10n.status, width: 144),
      cell: (_, game) => flapp.RecordCellText(
        game.hasLua
            ? (game.luaEnabled
                  ? context.l10n.luaEnabled
                  : context.l10n.luaDisabled2)
            : context.l10n.installed,
      ),
    ),
    flapp.RecordColumn(
      ui.TableColumn(
        'detail',
        view.scope == 0 ? context.l10n.luaFile : context.l10n.playtime,
        flex: 2,
      ),
      cell: (_, game) => flapp.RecordCellText(_tableDetail(game, view.scope)),
    ),
    if (!_selectionMode && view.showActions)
      flapp.RecordColumn(
        ui.TableColumn(
          'actions',
          context.l10n.manage,
          width: view.compact ? 112 : 176,
          end: true,
          resizable: false,
        ),
        cell: (_, game) => ui.TonalButtonTheme(
          size: ui.TonalButtonSize.section,
          child: _actions(game, view),
        ),
      ),
  ];

  bool get _motionEnabled =>
      !context.disableAnimations &&
      appui.AppPageMotionScope.of(context) != appui.AppPageMotion.none;

  Widget _groupItems(
    List<GameEntry> games, {
    required IndexedWidgetBuilder itemBuilder,
    required Widget Function(IndexedWidgetBuilder, ChildIndexGetter?) builder,
  }) {
    if (!_motionEnabled) return builder(itemBuilder, null);
    return flapp.ItemReflow<GameEntry>(
      group: selectedGroup,
      items: games,
      idOf: (game) => game.appId,
      itemBuilder: itemBuilder,
      builder: builder,
    );
  }

  Widget _list(
    List<GameEntry> games,
    _LibraryView view, {
    double topPadding = 0,
  }) {
    final table = view.style == LibraryStyle.table;
    final key = table ? 'table-compact' : 'list';
    return ui.ListTextScope(
      scale: view.size == LibrarySize.small
          ? ui.ListTextScale.compact
          : ui.ListTextScale.regular,
      child: _groupItems(
        games,
        itemBuilder: (_, index) => _listTile(
          games[index],
          view,
          tableDetail: table ? _tableDetail(games[index], view.scope) : null,
        ),
        builder: (buildItem, indexOf) => ListView.separated(
          key: PageStorageKey('library-${view.scope}-$key'),
          padding: ui.Scrollbar.pageContentPadding(
            context,
            top: topPadding,
            bottom: 24,
          ),
          itemCount: games.length,
          findItemIndexCallback: indexOf,
          addRepaintBoundaries: indexOf == null,
          addSemanticIndexes: indexOf == null,
          separatorBuilder: (_, _) => SizedBox(height: view.spacing * .75),
          itemBuilder: buildItem,
        ),
      ),
    );
  }

  Widget _table(List<GameEntry> games, _LibraryView view, double topPadding) {
    final gap = switch (view.layout) {
      LibraryLayout.compact => 0.0,
      LibraryLayout.standard => 4.0,
      LibraryLayout.comfortable => 8.0,
    };
    final sizeAdjustment = switch (view.size) {
      LibrarySize.small => -8.0,
      LibrarySize.medium => 0.0,
      LibrarySize.large => 12.0,
    };
    final rowAdjustment = sizeAdjustment + (view.showActions ? 8 : 0);
    return Padding(
      padding: EdgeInsets.only(top: topPadding),
      child: flapp.RecordTableFrame<GameEntry>(
        tableId: 'library-${view.scope}-${view.compact}-$_selectionMode',
        items: games,
        contentEndInset: ui.Scrollbar.gutterOf(context),
        columnsOf: (_) => _tableColumns(view),
        builder: (context, table, items) => ui.Scrollbar(
          controller: null,
          child: table == null
              ? _list(items, view)
              : _groupItems(
                  items,
                  builder: (buildItem, indexOf) => ListView.builder(
                    key: PageStorageKey('library-${view.scope}-table'),
                    padding: const EdgeInsets.only(top: 4, bottom: 24),
                    itemCount: items.length,
                    itemExtent: table.rowHeight + rowAdjustment + gap,
                    findChildIndexCallback: indexOf,
                    addRepaintBoundaries: indexOf == null,
                    addSemanticIndexes: indexOf == null,
                    itemBuilder: buildItem,
                  ),
                  itemBuilder: (context, index) {
                    final game = items[index];
                    return Padding(
                      padding: EdgeInsets.only(bottom: gap),
                      child: ui.ContextMenuRegion(
                        key: ValueKey('library-table-row-${game.appId}'),
                        menuBuilder: _selectionMode
                            ? null
                            : (_) => _menuItems(game),
                        maxVisibleItems: 9,
                        child: Semantics(
                          selected: _selected.contains(game.appId),
                          child: flapp.RecordTableRow(
                            table: table,
                            cells: table.cellsOf(context, game),
                            striped: index.isEven,
                            onTap: () => _selectionMode
                                ? _toggleSelection(game)
                                : _openDetails(game),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }

  List<List<Widget>> _batchActionGroups(
    List<GameEntry> games,
    List<GameEntry> grouped,
  ) {
    final selected = games
        .where((game) => _selected.contains(game.appId))
        .toList();
    return [
      [
        ui.PopupAnchor(
          key: const ValueKey('library-batch-filter'),
          targetBuilder: (open) => flapp.DashboardIconButton(
            glyph: flapp.AppGlyphs.filter,
            tooltip: context.l10n.filter,
            onPressed: open,
          ),
          popupBuilder: (_) => ui.PopupMenu(items: _filterItems(grouped)),
        ),
        flapp.DashboardIconButton(
          key: const ValueKey('library-batch-select-all'),
          glyph: flapp.AppGlyphs.selectAll,
          tooltip: context.l10n.selectAllFiltered,
          onPressed: selected.length == games.length
              ? null
              : () => setState(
                  () => _selected.addAll(games.map((game) => game.appId)),
                ),
        ),
        flapp.DashboardIconButton(
          key: const ValueKey('library-batch-clear'),
          glyph: flapp.AppGlyphs.clearAll,
          tooltip: context.l10n.clearSelection2,
          onPressed: selected.isEmpty ? null : () => setState(_selected.clear),
        ),
        ui.PopupAnchor(
          key: const ValueKey('library-batch-groups'),
          targetBuilder: (open) => flapp.DashboardIconButton(
            glyph: flapp.AppGlyphs.layers,
            tooltip: context.l10n.customGroups,
            onPressed: open,
          ),
          popupBuilder: (_) => ui.PopupMenu(
            items: batchGroupItems(
              selected.map((game) => game.appId.toString()),
            ),
          ),
        ),
      ],
      if (_scope == 0)
        [
          flapp.DashboardIconButton(
            key: const ValueKey('library-batch-enable'),
            glyph: flapp.AppGlyphs.checkCircle,
            tooltip: context.l10n.enableSelected,
            onPressed: selected.any((game) => !game.luaEnabled)
                ? () => _batch('enable', selected)
                : null,
          ),
          flapp.DashboardIconButton(
            key: const ValueKey('library-batch-disable'),
            glyph: flapp.AppGlyphs.block,
            tooltip: context.l10n.disableSelected,
            onPressed: selected.any((game) => game.luaEnabled)
                ? () => _batch('disable', selected)
                : null,
          ),
          flapp.DashboardIconButton(
            key: const ValueKey('library-batch-export'),
            glyph: flapp.AppGlyphs.export,
            tooltip: context.l10n.export,
            onPressed: selected.isEmpty ? null : () => _export(selected),
          ),
          flapp.DashboardIconButton(
            key: const ValueKey('library-batch-delete'),
            glyph: flapp.AppGlyphs.delete,
            tooltip: context.l10n.deleteLua,
            onPressed: selected.isEmpty
                ? null
                : () => _batch('delete', selected),
          ),
        ],
    ];
  }

  void _exitSelection() => setState(() {
    _selectionMode = false;
    _selected.clear();
  });

  Widget _selectionDone() => flapp.DashboardIconButton(
    key: const ValueKey('library-batch-done'),
    glyph: flapp.AppGlyphs.check,
    tooltip: context.l10n.done,
    selected: true,
    selectedBackgroundColor: Theme.of(context).colorScheme.primaryContainer,
    selectedForegroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
    onPressed: _exitSelection,
  );

  Widget _trailingAction(List<GameEntry> scopeGames) {
    final duration = context.motionDuration(const Duration(milliseconds: 220));
    return AnimatedSwitcher(
      key: const ValueKey('library-trailing-switcher'),
      duration: duration,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(.08, 0),
          end: Offset.zero,
        ).animate(animation),
        child: FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            alignment: Alignment.center,
            scale: Tween<double>(begin: .86, end: 1).animate(animation),
            child: child,
          ),
        ),
      ),
      child: KeyedSubtree(
        key: ValueKey(_selectionMode ? 'selection' : 'normal'),
        child: _selectionMode ? _selectionDone() : _moreMenu(scopeGames),
      ),
    );
  }

  List<List<Widget>> _normalActionGroups(List<GameEntry> scopeGames) => [
    [_filterMenu(scopeGames), _viewMenu()],
    [
      const SupportAuthorButton(),
      if (_scope == 1)
        flapp.DashboardIconButton(
          key: const ValueKey('library-spacewar-480'),
          glyph: flapp.AppGlyphs.connections,
          tooltip: context.l10n.spacewar480,
          onPressed: () => showSpacewarSetupSheet(context, library: _library),
        ),
      ui.PopupAnchor(
        key: const ValueKey('library-import-menu'),
        targetBuilder: (open) => flapp.DashboardIconButton(
          glyph: flapp.AppGlyphs.add,
          tooltip: context.l10n.import,
          onPressed: _importing ? null : open,
        ),
        popupBuilder: (_) => ui.PopupMenu(
          items: [
            ui.PopupMenuItem(
              label: context.l10n.importFilesOrArchives,
              onPressed: () => _import(null),
            ),
            ui.PopupMenuItem(
              label: context.l10n.importFolder,
              onPressed: _importFolder,
            ),
            createGroupItem,
          ],
        ),
      ),
    ],
  ];

  List<ui.PopupMenuItem> _filterItems(List<GameEntry> games) {
    final filter = _preferences.libraryFilter(_scope);
    final options = _scope == 0 ? LibraryFilter.lua : LibraryFilter.steam;
    return [
      for (final option in options)
        ui.PopupMenuItem(
          label: switch (option) {
            LibraryFilter.all => context.l10n.all,
            LibraryFilter.enabled => context.l10n.enabled,
            LibraryFilter.disabled => context.l10n.disabled,
            LibraryFilter.running => context.l10n.running,
            LibraryFilter.favorites => context.l10n.favorites,
          },
          detail: games.where(option.matches).length.toString(),
          checked: filter.value == option,
          onPressed: () => _save(filter, option),
        ),
    ];
  }

  Widget _filterMenu(List<GameEntry> scopeGames) => ui.PopupAnchor(
    key: const ValueKey('library-filter-menu'),
    targetBuilder: (open) => flapp.DashboardIconButton(
      glyph: flapp.AppGlyphs.filter,
      tooltip: context.l10n.filter,
      selected: _preferences.libraryFilter(_scope).value != LibraryFilter.all,
      onPressed: open,
    ),
    popupBuilder: (_) => ui.PopupMenu(items: _filterItems(scopeGames)),
  );

  ui.PopupMenuItem _options<T>({
    required ui.Glyph glyph,
    required String label,
    required AsyncSetting<T> setting,
    required List<T> options,
    required String Function(T) textOf,
  }) => ui.PopupMenuItem(
    glyph: glyph,
    label: label,
    subItems: [
      for (final option in options)
        ui.PopupMenuItem(
          label: textOf(option),
          checked: setting.value == option,
          onPressed: () => _save(setting, option),
        ),
    ],
  );

  Widget _viewMenu() => ui.PopupAnchor(
    key: const ValueKey('library-view-menu'),
    targetBuilder: (open) => flapp.DashboardIconButton(
      glyph: switch (_preferences.libraryStyle.value) {
        LibraryStyle.grid => flapp.AppGlyphs.dashboard,
        LibraryStyle.covers => flapp.AppGlyphs.photos,
        LibraryStyle.list => flapp.AppGlyphs.appsList,
        LibraryStyle.table => flapp.AppGlyphs.dragHandle,
      },
      tooltip: context.l10n.view,
      onPressed: open,
    ),
    popupBuilder: (_) => ui.PopupMenu(
      items: [
        _options(
          glyph: flapp.AppGlyphs.appsList,
          label: context.l10n.style,
          setting: _preferences.libraryStyle,
          options: LibraryStyle.values,
          textOf: (style) => switch (style) {
            LibraryStyle.grid => context.l10n.gridView,
            LibraryStyle.covers => context.l10n.coverView,
            LibraryStyle.list => context.l10n.listView,
            LibraryStyle.table => context.l10n.tableView,
          },
        ),
        _options(
          glyph: flapp.AppGlyphs.sort,
          label: context.l10n.sort,
          setting: _preferences.librarySort,
          options: LibrarySort.values,
          textOf: (sort) => switch (sort) {
            LibrarySort.name => context.l10n.nameAscending,
            LibrarySort.nameDescending => context.l10n.nameDescending,
            LibrarySort.appId => context.l10n.appidAscending,
            LibrarySort.appIdDescending => context.l10n.appidDescending,
            LibrarySort.recent => context.l10n.recentlyPlayed,
            LibrarySort.playtime => context.l10n.playtime,
          },
        ),
        _options(
          glyph: flapp.AppGlyphs.dashboard,
          label: context.l10n.layout,
          setting: _preferences.libraryLayout,
          options: LibraryLayout.values,
          textOf: (layout) => switch (layout) {
            LibraryLayout.compact => context.l10n.compact,
            LibraryLayout.standard => context.l10n.standard,
            LibraryLayout.comfortable => context.l10n.comfortable,
          },
        ),
        _options(
          glyph: flapp.AppGlyphs.textSize,
          label: context.l10n.libraryItemSize,
          setting: _preferences.librarySize,
          options: LibrarySize.values,
          textOf: (size) => switch (size) {
            LibrarySize.small => context.l10n.small,
            LibrarySize.medium => context.l10n.medium,
            LibrarySize.large => context.l10n.large,
          },
        ),
      ],
    ),
  );

  Widget _moreMenu(List<GameEntry> scopeGames) => ui.PopupAnchor(
    key: const ValueKey('library-more-menu'),
    targetBuilder: (open) => flapp.DashboardIconButton(
      glyph: flapp.AppGlyphs.more,
      tooltip: context.l10n.libraryActions,
      onPressed: open,
    ),
    popupBuilder: (_) => ui.PopupMenu(
      items: [
        ui.PopupMenuItem(
          label: context.l10n.select,
          glyph: flapp.AppGlyphs.checkCircle,
          onPressed: () => setState(() {
            _selectionMode = true;
            _selected.clear();
          }),
        ),
        ui.PopupMenuItem(
          label: context.l10n.rescan,
          glyph: flapp.AppGlyphs.refresh,
          onPressed: _library.isScanning
              ? null
              : () => showAction(context, () => _library.scan()),
        ),
        if (_scope == 0)
          ui.PopupMenuItem(
            label: context.l10n.openLuaFolder,
            glyph: flapp.AppGlyphs.resources,
            onPressed: () =>
                showAction(context, () => _library.openLuaDirectory()),
          ),
        ui.PopupMenuItem(
          label: context.l10n.refreshGameInformation,
          glyph: flapp.AppGlyphs.refresh,
          onPressed: _metadataBusy ? null : () => _fetchMetadata(refresh: true),
        ),
        if (_scope == 1)
          ui.PopupMenuItem(
            label:
                (_library.offlineSetting.value ??
                    widget.services.settings.get<bool>('offlineMode', false))
                ? context.l10n.disableSteamOfflineMode
                : context.l10n.enableSteamOfflineMode,
            onPressed: () => showAction(
              context,
              () => _library.setOfflineMode(
                !(_library.offlineSetting.value ??
                    widget.services.settings.get<bool>('offlineMode', false)),
              ),
            ),
          ),
      ],
    ),
  );

  ui.NullStatus _emptyStatus(LibraryService library) {
    final connected = library.steamPath != null;
    return ui.NullStatus(
      label: connected
          ? (_scope == 0
                ? context.l10n.noMatchingLuaConfigurations
                : context.l10n.noMatchingInstalledGames)
          : context.l10n.connectYourSteamLibrary,
      description: connected
          ? (_scope == 0
                ? context
                      .l10n
                      .dropLuaFilesManifestsOrArchivesHereOrChangeTheFilter
                : context
                      .l10n
                      .installedGamesAreReadFromSteamAppmanifestFilesLuaConfigurationsAreInTheFirstTab)
          : context
                .l10n
                .chooseYourSteamInstallationToReadLuaConfigurationsAndInstalledGames,
      illustration: _scope == 0
          ? flapp.AppIllustration.lua
          : flapp.AppIllustration.steam,
      action: connected
          ? FilledButton.icon(
              onPressed: _scope == 0
                  ? (_importing ? null : () => _import(null))
                  : (library.isScanning
                        ? null
                        : () => showAction(context, () => library.scan())),
              icon: ui.GlyphIcon(
                _scope == 0 ? flapp.AppGlyphs.add : flapp.AppGlyphs.refresh,
                size: 18,
              ),
              label: Text(
                _scope == 0 ? context.l10n.importLua : context.l10n.rescan,
              ),
            )
          : FilledButton(
              onPressed: widget.onSettings,
              child: Text(context.l10n.chooseSteamFolder),
            ),
    );
  }

  Widget _grid(List<GameEntry> games, _LibraryView view, double topPadding) =>
      ui.WidthBuilder(
        builder: (context, width) {
          final padding = ui.Scrollbar.pageContentPadding(
            context,
            top: topPadding,
            bottom: 24,
          );
          final measure = ui.MeasureScope.of(context);
          final covers = view.style == LibraryStyle.covers;
          final minWidth = switch (view.layout) {
            LibraryLayout.compact => covers ? 208.0 : 264.0,
            LibraryLayout.standard => covers ? 260.0 : 360.0,
            LibraryLayout.comfortable => covers ? 320.0 : 440.0,
          };
          final scale = math.max(
            1.0,
            measure.textHeight(ui.AppTextStyle.caption1) /
                ui.AppTextStyle.caption1.leading,
          );
          final available =
              width - padding.horizontal - ui.Scrollbar.gutterOf(context);
          final stride = minWidth * scale + view.spacing;
          final columns = math.max(
            1,
            ((available + view.spacing) / stride).floor(),
          );
          final tileWidth = (available + view.spacing) / columns - view.spacing;
          final coverHeight = covers
              ? tileWidth *
                    switch (view.size) {
                      LibrarySize.small => .4,
                      LibrarySize.medium => .46,
                      LibrarySize.large => .56,
                    }
              : null;
          final height = GameCard.libraryHeight(
            measure,
            showActions: view.showActions,
            showStatus: view.showStatus,
            titleLines: view.titleLines,
            coverHeight: coverHeight,
          );
          return _groupItems(
            games,
            itemBuilder: (_, index) => _card(games[index], view, coverHeight),
            builder: (buildItem, indexOf) => GridView.builder(
              key: PageStorageKey('library-${view.scope}-${view.style.name}'),
              padding: padding,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisExtent: height,
                crossAxisSpacing: view.spacing,
                mainAxisSpacing: view.spacing,
              ),
              itemCount: games.length,
              findChildIndexCallback: indexOf,
              addRepaintBoundaries: indexOf == null,
              addSemanticIndexes: indexOf == null,
              itemBuilder: buildItem,
            ),
          );
        },
      );

  Widget _content(List<GameEntry> games, {required double topPadding}) {
    final view = (
      scope: _scope,
      style: _preferences.libraryStyle.value,
      layout: _preferences.libraryLayout.value,
      size: _preferences.librarySize.value,
    );
    final content = switch (view.style) {
      LibraryStyle.table => _table(games, view, topPadding),
      LibraryStyle.list => _list(games, view, topPadding: topPadding),
      LibraryStyle.grid ||
      LibraryStyle.covers => _grid(games, view, topPadding),
    };
    if (!_motionEnabled) return content;
    final motion = appui.AppPageMotionScope.of(context);
    return ui.PageTransitionSwitcher(
      duration: ui.fadeTabDuration,
      layoutBuilder: _transitionLayout,
      transitionBuilder: (child, animation, secondary) =>
          motion == appui.AppPageMotion.slide
          ? flapp.SharedXContentTransition(
              animation: animation,
              secondaryAnimation: secondary,
              child: child,
            )
          : ui.FadeThroughTransition(
              animation: animation,
              secondaryAnimation: secondary,
              child: child,
            ),
      child: KeyedSubtree(key: ValueKey(view), child: content),
    );
  }

  static Widget _transitionLayout(List<Widget> entries) => Stack(
    fit: StackFit.expand,
    children: [
      for (final entry in entries)
        IgnorePointer(
          key: entry.key,
          ignoring: entry != entries.last,
          child: ExcludeFocus(
            excluding: entry != entries.last,
            child: ExcludeSemantics(
              excluding: entry != entries.last,
              child: entry,
            ),
          ),
        ),
    ],
  );

  Rect? _warningBounds() {
    final box = _contentKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final navigator =
        Navigator.of(context).context.findRenderObject() as RenderBox?;
    final origin = box.localToGlobal(Offset.zero, ancestor: navigator);
    return Rect.fromLTWH(
      origin.dx + 16,
      origin.dy + flapp.pageContentTopInset,
      box.size.width - 32,
      box.size.height - flapp.pageContentTopInset - 16,
    );
  }

  Future<void> _afterWarningClosed(
    flapp.NoticeClose close,
    VoidCallback action,
  ) async {
    await close();
    if (mounted) action();
  }

  Widget _warningButton(LibraryService library) => flapp.ToolbarNotice(
    key: const ValueKey('library-warning-popup'),
    boundsOf: _warningBounds,
    color: Theme.of(context).colorScheme.errorContainer,
    targetBuilder: (toggle, expanded) => flapp.DashboardIconButton(
      key: const ValueKey('library-warning-button'),
      glyph: flapp.AppGlyphs.warning,
      tooltip: context.l10n.libraryDetails,
      selected: true,
      selectedBackgroundColor: Theme.of(context).colorScheme.errorContainer,
      selectedForegroundColor: Theme.of(context).colorScheme.onErrorContainer,
      onPressed: toggle,
    ),
    noticeBuilder: (noticeContext, close) => _warnings(library, close),
  );

  Widget _warnings(LibraryService library, flapp.NoticeClose close) => Padding(
    key: const ValueKey('library-warning-banner'),
    padding: const EdgeInsets.all(14),
    child: Row(
      children: [
        Expanded(
          child: Text(
            library.warnings.isNotEmpty
                ? library.warnings.first
                : context.l10n
                      .informationCouldNotBeLoadedForGamesLocalRecordsAreKept(
                        (_metadataErrors.length).toString(),
                      ),
          ),
        ),
        TextButton(
          onPressed: () => _afterWarningClosed(
            close,
            () => ui.showFloatingDialog<void>(
              context: context,
              child: Builder(
                builder: (context) => ui.AlertDialog(
                  title: context.l10n.libraryDetails,
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(context.l10n.close),
                    ),
                  ],
                  child: SingleChildScrollView(
                    child: SelectableText(
                      [
                        ...library.warnings,
                        ..._metadataErrors.entries.map(
                          (entry) => '${entry.key}: ${entry.value}',
                        ),
                      ].join('\n'),
                    ),
                  ),
                ),
              ),
            ),
          ),
          child: Text(context.l10n.details),
        ),
        if (_metadataErrors.isNotEmpty)
          TextButton(
            onPressed: _metadataBusy
                ? null
                : () => _afterWarningClosed(
                    close,
                    () => _fetchMetadata(failedOnly: true),
                  ),
            child: Text(context.l10n.retry),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      _library,
      _library.luaChanges,
      groupSettings,
      _preferences.libraryTab,
      _preferences.libraryFilter(0),
      _preferences.libraryFilter(1),
      _preferences.libraryStyle,
      _preferences.librarySort,
      _preferences.libraryLayout,
      _preferences.librarySize,
    ]),
    builder: (context, _) {
      final library = _library;
      final scopeGames = _scopeGames(library);
      final header = groupHeader(
        hasFavorites: library.games.any((game) => game.isFavorite),
      );
      final grouped = groupSelected
          ? scopeGames
                .where(
                  (game) => matchesGroup(
                    game.appId.toString(),
                    isFavorite: game.isFavorite,
                  ),
                )
                .toList()
          : scopeGames;
      final filter = _preferences.libraryFilter(_scope).value;
      final games = _filtered(grouped, filter);
      final filtering =
          _search.text.trim().isNotEmpty || filter != LibraryFilter.all;
      final searchStatus = ui.NullStatus(
        label: context.l10n.noSearchResults,
        illustration: flapp.AppIllustration.search,
      );
      final emptyGroup = games.isEmpty && groupSelected;
      final groupStatus = filtering
          ? searchStatus
          : ui.NullStatus(
              label: context.l10n.emptyGroup,
              illustration: flapp.AppIllustration.data,
            );
      final selectedCount = games
          .where((game) => _selected.contains(game.appId))
          .length;
      return flapp.AppScaffold(
        title: _selectionMode
            ? context.l10n.selected('$selectedCount', '${games.length}')
            : _scope == 0
            ? context.l10n.luaLibrary
            : context.l10n.steamGames,
        titleMenuItems: _selectionMode
            ? const []
            : [
                ui.PopupMenuItem(
                  label: context.l10n.luaLibrary,
                  glyph: flapp.AppGlyphs.code,
                  checked: _scope == 0,
                  onPressed: () => _selectScope(0),
                ),
                ui.PopupMenuItem(
                  label: context.l10n.steamGames,
                  glyph: flapp.AppGlyphs.profiles,
                  checked: _scope == 1,
                  onPressed: () => _selectScope(1),
                ),
              ],
        isLoading: library.isScanning || _importing || _metadataBusy,
        bottom: header,
        actionsKey: _selectionMode ? 'library-batch' : 'library-normal',
        searchState: _searchState,
        searchHint: context.l10n.searchGameNamesOrAppid,
        trailingAction: _trailingAction(scopeGames),
        actionGroups: [
          ...(_selectionMode
              ? _batchActionGroups(games, grouped)
              : _normalActionGroups(grouped)),
          if (library.warnings.isNotEmpty || _metadataErrors.isNotEmpty)
            [_warningButton(library)],
        ],
        body: DropTarget(
          key: _contentKey,
          enable:
              TickerMode.valuesOf(context).enabled &&
              (ModalRoute.isCurrentOf(context) ?? true),
          onDragEntered: (_) => setState(() => _dragging = true),
          onDragExited: (_) => setState(() => _dragging = false),
          onDragDone: (details) {
            setState(() => _dragging = false);
            if (library.steamPath != null) {
              _import(details.files.map((file) => file.path).toList());
            }
          },
          child: Stack(
            children: [
              Positioned.fill(
                child: ui.NullStatusSwitcher(
                  isLoading:
                      library.isScanning && scopeGames.isEmpty && !filtering,
                  isEmpty: games.isEmpty && !groupSelected,
                  isSearching: filtering,
                  nullStatus: _emptyStatus(library),
                  searchStatus: searchStatus,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Keep the viewport mounted while its last items exit.
                      if (games.isNotEmpty || (emptyGroup && _motionEnabled))
                        Builder(
                          builder: (context) => _content(
                            games,
                            topPadding: header == null
                                ? flapp.pageContentTopInset
                                : context.contentTopPadding,
                          ),
                        ),
                      if (emptyGroup)
                        _motionEnabled
                            ? ui.FadeScaleEnterBox(child: groupStatus)
                            : groupStatus,
                    ],
                  ),
                ),
              ),
              if (_dragging)
                Positioned.fill(
                  child: flapp.FileDropOverlay(
                    message: library.steamPath == null
                        ? context.l10n.chooseASteamFolderFirst
                        : context.l10n.dropToImportLuaManifestsOrArchives,
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
