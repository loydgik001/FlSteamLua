import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/dialogs.dart' as appui;

import 'dart:async';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../../core/app_paths.dart';
import '../../core/game_entry.dart';
import '../../core/settings_store.dart';
import '../../core/task_center.dart';
import '../tasks/progress_task_activity.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../library/game_picker_sheet.dart';
import '../library/library_service.dart' show SteamLocalAccount;
import '../tools/online/online_pages.dart';
import '../tools/online/online_fix_666_view.dart';
import '../tools/online/online_services.dart';
import '../tools/tools_service.dart';
import 'game_patch_source.dart';
import 'online_fix_config.dart';
import 'online_fix_config_sheet.dart';
import 'patch_download_store.dart';
import 'patch_library.dart';
import 'patch_files_sheet.dart';
import 'patch_operation_sheet.dart';
import 'patching_service.dart';
import 'v38_config.dart';
import 'v38_config_sheet.dart';

part 'game_patch_download_page.dart';

enum PatchAcquisitionSource { catalog, onlineFix, onlineFix666 }

typedef _GamePatchInstallation = ({
  GameEntry game,
  PatchTarget target,
  ManagedPatchInstallation installation,
});

class PatchManagerPage extends StatelessWidget {
  const PatchManagerPage({
    super.key,
    required this.paths,
    required this.settings,
    required this.tasks,
    required this.tools,
    required this.library,
    required this.patching,
    this.game,
    this.games = const [],
    required this.onVerifyFiles,
    this.currentAccountReader,
  });

  final AppPaths paths;
  final SettingsStore settings;
  final TaskCenter tasks;
  final ToolsService tools;
  final PatchLibrary library;
  final PatchingService patching;
  final GameEntry? game;
  final List<GameEntry> games;
  final ValueChanged<GameEntry> onVerifyFiles;
  final Future<SteamLocalAccount?> Function()? currentAccountReader;

  @override
  Widget build(BuildContext context) => _PatchPage(
    tasks: tasks,
    tools: tools,
    library: library,
    patching: patching,
    game: game,
    games: games,
    manager: true,
    onVerifyFiles: onVerifyFiles,
    currentAccountReader: currentAccountReader,
  );
}

class _PatchPage extends StatefulWidget {
  const _PatchPage({
    required this.tasks,
    required this.tools,
    required this.library,
    this.patching,
    this.game,
    required this.games,
    required this.manager,
    this.initialSource = PatchAcquisitionSource.catalog,
    this.onVerifyFiles,
    this.currentAccountReader,
  });

  final TaskCenter tasks;
  final ToolsService tools;
  final PatchLibrary library;
  final PatchingService? patching;
  final GameEntry? game;
  final List<GameEntry> games;
  final bool manager;
  final PatchAcquisitionSource initialSource;
  final ValueChanged<GameEntry>? onVerifyFiles;
  final Future<SteamLocalAccount?> Function()? currentAccountReader;

  @override
  State<_PatchPage> createState() => _PatchPageState();
}

class _PatchPageState extends State<_PatchPage> {
  GameEntry? _game;
  late PatchAcquisitionSource _source;
  OnlineFixFeed _feed = OnlineFixFeed.recent;
  String _query = '';
  Timer? _searchDebounce;
  final _scroll = ScrollController();
  late var _search = flapp.AppBarSearchState(onSearch: _searchChanged);
  bool _resolvingQuery = false;
  Object? _queryError;
  int _queryGeneration = 0;
  GamePatchCatalog _catalog = const GamePatchCatalog();
  List<GamePatchDownloadRecord> _records = const [];
  List<_GamePatchInstallation> _installations = const [];
  PatchTarget? _target;
  Map<String, bool> _archiveAvailable = const {};
  final _recovered = <String>{};
  Object? _catalogError;
  Object? _loadError;
  Object? _recoveryError;
  bool _loading = false;
  bool _busy = false;
  bool _dragging = false;
  int _generation = 0;
  int _onlineRefresh = 0;

  @override
  void initState() {
    super.initState();
    _game = widget.game;
    _source = widget.initialSource;
    widget.library.addListener(_libraryChanged);
    widget.patching?.addListener(_installationsChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_refresh());
        if (!widget.manager && _source != PatchAcquisitionSource.catalog) {
          unawaited(_searchSelectedGame());
        }
      }
    });
  }

  @override
  void didUpdateWidget(_PatchPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.game?.appId != widget.game?.appId ||
        oldWidget.game?.installPath != widget.game?.installPath) {
      _setGame(widget.game);
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    widget.library.removeListener(_libraryChanged);
    widget.patching?.removeListener(_installationsChanged);
    _scroll.dispose();
    super.dispose();
  }

  void _libraryChanged() {
    unawaited(_refresh(loadCatalog: false));
  }

  void _installationsChanged() {
    if (widget.manager) unawaited(_refresh(loadCatalog: false));
  }

  void _searchChanged(String value) {
    ++_queryGeneration;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 360), () {
      if (mounted) {
        setState(() {
          _query = value.trim();
          if (_query.isNotEmpty) _search = _search.copyWith(query: _query);
          _resolvingQuery = false;
          _queryError = null;
        });
      }
    });
  }

  Future<void> _searchSelectedGame() async {
    final game = _game;
    if (game == null) return;
    final generation = ++_queryGeneration;
    _searchDebounce?.cancel();
    if (_source == PatchAcquisitionSource.onlineFix666) {
      setState(() {
        _query = game.name;
        _search = _search.copyWith(query: _query);
      });
      return;
    }
    setState(() {
      _resolvingQuery = true;
      _queryError = null;
    });
    try {
      final query = await widget.library.onlineFix.searchQueryForGame(
        game.appId,
      );
      if (!mounted || generation != _queryGeneration) return;
      setState(() {
        _query = query;
        _search = _search.copyWith(query: query);
      });
    } catch (error) {
      if (mounted && generation == _queryGeneration) {
        setState(() => _queryError = error);
      }
    } finally {
      if (mounted && generation == _queryGeneration) {
        setState(() => _resolvingQuery = false);
      }
    }
  }

  bool _matches(String value) =>
      value.toLowerCase().contains(_query.toLowerCase());

  Future<void> _refresh({bool loadCatalog = true}) async {
    final generation = ++_generation;
    final game = _game;
    final loadingCatalog =
        loadCatalog &&
        !widget.manager &&
        _source == PatchAcquisitionSource.catalog &&
        game != null;
    Object? loadError;
    setState(() {
      _loading = true;
      _loadError = null;
      if (loadingCatalog) _catalogError = null;
      _target = null;
    });

    try {
      final records = await widget.library.downloads.load();
      final available = await Future.wait(
        records.map((record) => widget.library.archiveFile(record).exists()),
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _records = records;
        _archiveAvailable = {
          for (var i = 0; i < records.length; i++) records[i].id: available[i],
        };
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      loadError = error;
    }

    PatchTarget? target;
    final installed = <_GamePatchInstallation>[];
    Object? recoveryError;
    if (widget.manager && widget.patching != null) {
      final games = game == null ? widget.games : [game];
      for (final installedGame in games.where(
        (game) => game.installPath != null,
      )) {
        var recovering = false;
        try {
          final gameTarget = await widget.patching!.resolveTarget(
            installedGame,
          );
          if (game != null) target = gameTarget;
          if (!widget.patching!.isOperating(gameTarget) &&
              _recovered.add(gameTarget.directory)) {
            recovering = true;
            try {
              await widget.patching!.recover(gameTarget);
            } catch (_) {
              _recovered.remove(gameTarget.directory);
              rethrow;
            }
            recovering = false;
          }
          final patches = await widget.patching!.installedPatches(
            gameTarget.directory,
            appId: gameTarget.appId,
          );
          installed.addAll(
            patches.map(
              (installation) => (
                game: installedGame,
                target: gameTarget,
                installation: installation,
              ),
            ),
          );
        } catch (error) {
          if (recovering || error is PatchRecoveryRequiredException) {
            recoveryError ??= error;
          } else {
            loadError ??= error;
            if (game != null) target = null;
          }
          installed.addAll(
            _installations.where(
              (entry) =>
                  entry.game.appId == installedGame.appId &&
                  entry.game.installPath == installedGame.installPath,
            ),
          );
        }
      }
    }
    if (!mounted || generation != _generation) return;
    setState(() {
      _target = target;
      _installations = installed;
      _recoveryError = recoveryError;
      if (widget.manager &&
          loadError != null &&
          _records.isEmpty &&
          installed.isEmpty &&
          recoveryError == null) {
        _loadError = loadError;
      }
    });
    if (loadError != null && _loadError == null) {
      appui.showAppError(context, loadError);
    }

    if (loadingCatalog) {
      try {
        final catalog = await widget.library.catalog.loadCatalog(game.appId);
        if (!mounted || generation != _generation) return;
        setState(() {
          _catalog = catalog;
          _catalogError = null;
        });
      } catch (error) {
        if (mounted && generation == _generation) {
          if (_catalog.isEmpty) {
            setState(() => _catalogError = error);
          } else {
            appui.showAppError(context, error);
          }
        }
      }
    }

    if (mounted && generation == _generation) {
      setState(() => _loading = false);
    }
  }

  void _setGame(GameEntry? game) {
    ++_generation;
    setState(() {
      _game = game;
      _target = null;
      _catalog = const GamePatchCatalog();
      _installations = const [];
      _catalogError = null;
      _loadError = null;
      _recoveryError = null;
    });
    unawaited(_refresh());
    if (!widget.manager && _source != PatchAcquisitionSource.catalog) {
      unawaited(_searchSelectedGame());
    }
  }

  Future<void> _chooseGame() async {
    final selected = await showGamePickerSheet(
      context,
      widget.games.isEmpty ? [?_game] : widget.games,
    );
    if (selected != null && mounted) _setGame(selected);
  }

  void _setSource(PatchAcquisitionSource source) {
    ++_queryGeneration;
    _searchDebounce?.cancel();
    setState(() {
      _source = source;
      _query = '';
      _search = _search.copyWith(clearQuery: true);
      _queryError = null;
      _resolvingQuery = false;
    });
    if (source == PatchAcquisitionSource.catalog && !widget.manager) {
      unawaited(_refresh());
    } else if (!widget.manager) {
      unawaited(_searchSelectedGame());
    }
  }

  void _setOnlineFeed(OnlineFixFeed feed) {
    ++_queryGeneration;
    _searchDebounce?.cancel();
    setState(() {
      _feed = feed;
      _query = '';
      _search = _search.copyWith(clearQuery: true);
      _queryError = null;
      _resolvingQuery = false;
      _onlineRefresh++;
    });
  }

  Future<void> _run(
    String label,
    Future<void> Function(TaskContext task) action, {
    int? appId,
    TaskActivity? activity,
  }) async {
    setState(() => _busy = true);
    try {
      await widget.tasks.run(label, action, appId: appId, activity: activity);
    } catch (error) {
      if (mounted) {
        if (error is PatchRecoveryRequiredException && _target != null) {
          _recovered.remove(_target!.directory);
        }
        if (error is PatchInventoryException) {
          appui.showAppFeedback(
            context,
            error.toString(),
            level: flapp.MessageLevel.error,
            actionState: flapp.MessageActionState(
              actionText: context.l10n.retry,
              action: () => _run(label, (task) async {
                await widget.library.retryRegistration(error, context: task);
              }),
            ),
          );
        } else {
          appui.showAppError(context, error);
        }
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _refresh(loadCatalog: false);
      }
    }
  }

  Future<void> _downloadPatch(GamePatchOption option) async {
    final game = _game!;
    await _run(
      context.l10n.downloadPatch,
      (task) async {
        await widget.library.downloadPatch(game.appId, option, context: task);
      },
      appId: game.appId,
      activity: ProgressTaskActivity.download,
    );
  }

  Future<void> _downloadScript(GamePatchConfigurationScript script) async {
    final game = _game!;
    await _run(
      context.l10n.downloadPatch,
      (task) async {
        await widget.library.downloadScript(game.appId, script, context: task);
      },
      appId: game.appId,
      activity: ProgressTaskActivity.download,
    );
  }

  Future<void> _downloadOnlineFix(
    OnlineFixDetail detail,
    OnlineFixFile file,
    String referer,
  ) async {
    final appId = _game?.appId;
    await _run(
      context.l10n.downloadOnlineFix,
      (task) async {
        await widget.library.downloadOnlineFix(
          detail,
          file,
          referer,
          appId: appId,
          context: task,
        );
      },
      appId: appId,
      activity: ProgressTaskActivity.download,
    );
  }

  Future<void> _installOnlineFix(
    OnlineFixDetail detail,
    OnlineFixFile file,
    String referer,
  ) async {
    if (_busy) return;
    final game = _game?.installPath != null
        ? _game
        : await showGamePickerSheet(
            context,
            widget.games.where((game) => game.installPath != null).toList(),
            title: context.l10n.chooseAGame,
          );
    if (game == null || !mounted) return;
    GamePatchDownloadRecord? received;
    await _run(
      context.l10n.downloadOnlineFix,
      (task) async {
        received = await widget.library.downloadOnlineFix(
          detail,
          file,
          referer,
          appId: game.appId,
          context: task,
        );
      },
      appId: game.appId,
      activity: ProgressTaskActivity.download,
    );
    if (received != null && mounted) {
      await _install(received!, quick: true, installGame: game);
    }
  }

  Future<void> _import() async {
    final selected = await FilePicker.platform.pickFiles(allowMultiple: true);
    final paths =
        selected?.files.map((file) => file.path).whereType<String>().toList() ??
        [];
    if (paths.isEmpty || !mounted) return;
    await _importPaths(paths);
  }

  Future<void> _importPaths(List<String> paths) async {
    if (_busy || paths.isEmpty) return;
    final game = _game;
    await _run(context.l10n.patchImport, (task) async {
      for (final path in paths) {
        await widget.library.importArchive(
          path,
          appId: game?.appId,
          context: task,
        );
      }
    }, appId: game?.appId);
  }

  Future<void> _lockVersion(GamePatchOption option) async {
    final game = _game!;
    late final Map<int, LuaDepot> currentDepots;
    try {
      currentDepots = {
        for (final depot in await widget.tools.depots(game)) depot.id: depot,
      };
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
      return;
    }
    if (!mounted) return;
    final changes = option.manifestIds.entries
        .map((entry) {
          final current = currentDepots[entry.key];
          final currentVersion = current?.pinned == true
              ? current?.manifestId ?? context.l10n.unknownVersion
              : context.l10n.manifestVersionNotLocked;
          return context.l10n.patchManifestLockChange(
            '${entry.key}',
            currentVersion,
            entry.value,
          );
        })
        .join('\n');
    final confirmed = await appui.AppDialogs.confirm(
      context,
      title: context.l10n.lockPatchVersion,
      message: context.l10n.patchManifestLockConfirmation(game.name, changes),
      confirmText: context.l10n.lockVersion,
    );
    if (confirmed != true || !mounted) return;
    await _run(
      context.l10n.lockPatchVersion,
      (_) => widget.tools.pinManifests(game, option.manifestIds),
      appId: game.appId,
    );
  }

  Future<void> _bind(GamePatchDownloadRecord record) async {
    final selected = await showGamePickerSheet(
      context,
      widget.games.isEmpty ? [?_game] : widget.games,
    );
    if (selected == null || !mounted) return;
    final confirmed = await appui.AppDialogs.confirm(
      context,
      title: context.l10n.bindGame,
      message: context.l10n.patchBindConfirmation(
        record.name,
        selected.name,
        '${selected.appId}',
      ),
      confirmText: context.l10n.bindGame,
    );
    if (confirmed == true && mounted) {
      await _run(context.l10n.bindGame, (_) async {
        await widget.library.bind(record, selected.appId);
      });
    }
  }

  Future<void> _remove(GamePatchDownloadRecord record) async {
    final confirmed = await appui.AppDialogs.confirm(
      context,
      title: context.l10n.patchRemoveDownload,
      message: context.l10n.patchRemoveDownloadConfirmation,
      confirmText: context.l10n.delete,
      destructive: true,
    );
    if (confirmed == true && mounted) {
      await _run(
        context.l10n.patchRemoveDownload,
        (_) => widget.library.remove(record),
      );
    }
  }

  Future<void> _openArchive(GamePatchDownloadRecord record) async {
    try {
      await widget.tools.openPath(
        p.dirname(widget.library.archiveFile(record).path),
      );
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _showErrorDetails(Object error) => appui.AppDialogs.alert(
    context,
    title: context.l10n.operationFailed,
    message: '$error',
  );

  Widget _loadErrorStatus({
    required String label,
    required Object error,
    required VoidCallback onRetry,
  }) => ui.NullStatus(
    label: label,
    description: appui.appErrorText(context, error),
    illustration: flapp.AppIllustration.error,
    action: ui.TonalButtonGroup(
      children: [
        ui.TonalButton(
          label: context.l10n.retry,
          glyph: flapp.AppGlyphs.refresh,
          onPressed: _busy || _loading ? null : onRetry,
        ),
        ui.TonalButton(
          label: context.l10n.details,
          onPressed: () => unawaited(_showErrorDetails(error)),
        ),
      ],
    ),
  );

  Widget _recoveryStatus(Object error) => ui.DecorationListItem(
    leading: const ui.GlyphIcon(flapp.AppGlyphs.warning, size: 20),
    title: Text(context.l10n.patchRecoveryRequired),
    trailing: ui.TonalButtonGroup(
      size: ui.TonalButtonSize.compact,
      children: [
        ui.TonalButton(
          size: ui.TonalButtonSize.compact,
          label: context.l10n.details,
          onPressed: () => unawaited(_showErrorDetails(error)),
        ),
        ui.TonalButton(
          size: ui.TonalButtonSize.compact,
          label: context.l10n.patchRecoveryRetry,
          glyph: flapp.AppGlyphs.refresh,
          onPressed: _busy || _loading ? null : () => unawaited(_refresh()),
        ),
      ],
    ),
  );

  Future<({String password, String root})?> _installOptions(
    GamePatchDownloadRecord record,
  ) async {
    final password = TextEditingController(text: record.password);
    final root = TextEditingController(
      text: _installedFor(record)?.archiveRoot ?? '',
    );
    final result = await ui.showFormSheet<({String password, String root})>(
      context: context,
      builder: (context) => flapp.FormPage(
        title: context.l10n.patchInstallOptions,
        saveLabel: context.l10n.patchPreview,
        onSave: () => Navigator.pop(context, (
          password: password.text,
          root: root.text.trim(),
        )),
        children: [
          ui.generateSection(
            items: [
              flapp.FormRow(
                title: context.l10n.password,
                trailing: flapp.FormRowSecretTextField(controller: password),
              ),
              flapp.FormRow(
                title: context.l10n.patchArchiveRoot,
                trailing: flapp.FormRowTextField(
                  controller: root,
                  hintText: context.l10n.patchPackageRoot,
                ),
              ),
            ],
            footer: context.l10n.patchArchiveRootHint,
          ),
        ],
      ),
    );
    password.dispose();
    root.dispose();
    return result;
  }

  Future<void> _install(
    GamePatchDownloadRecord record, {
    bool quick = false,
    GameEntry? installGame,
  }) async {
    final game = installGame ?? _game;
    if (game == null ||
        record.appId != game.appId ||
        (!quick && _target == null)) {
      return;
    }
    final options = quick
        ? (password: record.password, root: '')
        : await _installOptions(record);
    if (options == null || !mounted) return;
    setState(() => _busy = true);
    PatchInstallPlan plan;
    late final PatchTarget target;
    SteamLocalAccount? account;
    try {
      target = quick ? await widget.patching!.resolveTarget(game) : _target!;
      if (quick) await widget.patching!.recover(target);
      plan = await widget.patching!.prepareArchive(
        target,
        widget.library.archiveFile(record).path,
        downloadId: record.resourceId,
        archiveSha256: record.archiveSha256,
        kind: record.kind?.name ?? record.source.name,
        buildId: record.buildId,
        password: options.password.isEmpty ? null : options.password,
        archiveRoot: options.root.isEmpty ? null : options.root,
        label: record.name,
        matchGameFiles: quick || record.source == PatchSource.onlineFix,
      );
      if (plan.canWriteV38Identity) {
        account = await widget.currentAccountReader?.call();
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          if (error is PatchRecoveryRequiredException) {
            _recovered.remove(game.installPath);
            _recoveryError = error;
          }
        });
        appui.showAppError(
          context,
          error is PatchPlacementException
              ? context.l10n.patchAutomaticPlacementFailed
              : error,
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (!quick &&
        (_game?.appId != game.appId ||
            _game?.installPath != game.installPath)) {
      return;
    }
    final confirmed = await showPatchInstallSheet(
      context,
      plan,
      gameName: game.name,
      onSelectExecutables: (preserved) =>
          widget.patching!.selectExecutables(plan, preserved),
      steamIdentity: account == null
          ? null
          : V38SteamIdentity(
              name: account.personaName,
              steamId: account.steamId,
            ),
    );
    if (confirmed == null || !mounted) return;
    await _run(context.l10n.installPatch, (task) async {
      final result = await widget.patching!.executeInstall(
        confirmed.plan ?? plan,
        context: task,
        v38Identity: confirmed.v38Identity,
      );
      if (result.cleanupPending) {
        _recovered.remove(target.directory);
      }
      if (!mounted) return;
      appui.showAppSuccess(
        context,
        result.isNoOp
            ? context.l10n.patchAlreadyInstalled
            : context.l10n.patchInstallSummary(
                '${result.writtenFiles}',
                '${result.preservedFiles}',
              ),
      );
    }, appId: target.appId);
  }

  Future<void> _manageFiles(_GamePatchInstallation entry) async {
    final target = entry.target;
    setState(() => _busy = true);
    try {
      await showPatchFilesSheet(
        context,
        service: widget.patching!,
        tasks: widget.tasks,
        target: target,
        installation: entry.installation,
      );
    } finally {
      if (mounted) {
        _recovered.remove(target.directory);
        setState(() => _busy = false);
        await _refresh(loadCatalog: false);
      }
    }
  }

  Future<void> _configurePatch(_GamePatchInstallation entry) async {
    final target = entry.target;
    final patching = widget.patching!;
    setState(() => _busy = true);
    try {
      final isV38 = entry.installation.kind == 'v38';
      final configuration = await (isV38
          ? patching.loadV38Configuration(target, entry.installation.id)
          : patching.loadOnlineFixConfiguration(target, entry.installation.id));
      if (!mounted) return;
      setState(() => _busy = false);
      await ui.showModalSideSheet<bool>(
        context: context,
        builder: (_) => isV38
            ? V38ConfigSheet(
                patching: patching,
                configuration: configuration,
                currentAccountReader: widget.currentAccountReader,
              )
            : OnlineFixConfigSheet(
                patching: patching,
                configuration: configuration,
              ),
      );
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _refresh(loadCatalog: false);
      }
    }
  }

  Future<void> _uninstall(_GamePatchInstallation entry) async {
    final target = entry.target;
    final game = entry.game;
    final selectedGame = _game;
    setState(() => _busy = true);
    PatchUninstallPlan plan;
    try {
      plan = await widget.patching!.prepareUninstall(
        target,
        entry.installation.id,
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          if (error is PatchRecoveryRequiredException) {
            _recovered.remove(target.directory);
            _recoveryError = error;
          }
        });
        appui.showAppError(context, error);
      }
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (_game?.appId != selectedGame?.appId ||
        _game?.installPath != selectedGame?.installPath) {
      return;
    }
    final confirmed = await showPatchUninstallSheet(
      context,
      plan,
      gameName: game.name,
    );
    if (confirmed != true || !mounted) return;
    await _run(context.l10n.uninstallPatch, (task) async {
      final result = await widget.patching!.executeUninstall(
        plan,
        context: task,
      );
      if (result.cleanupPending) {
        _recovered.remove(target.directory);
      }
      if (!mounted) return;
      if (result.versionChanged || result.preservedFiles > 0) {
        appui.showAppFeedback(
          context,
          context.l10n.patchRestoreIncomplete,
          level: flapp.MessageLevel.warning,
          actionState: flapp.MessageActionState(
            actionText: context.l10n.validateGameFiles,
            action: () => widget.onVerifyFiles!(game),
          ),
        );
      } else {
        appui.showAppSuccess(context, context.l10n.patchUninstallComplete);
      }
    }, appId: target.appId);
  }

  String _label(GamePatchKind kind, [String? build]) => switch (kind) {
    GamePatchKind.vm => context.l10n.virtualMachinePatch(build ?? ''),
    GamePatchKind.v38 => context.l10n.v38Patch,
    GamePatchKind.fix => context.l10n.onlinePatch,
    GamePatchKind.crack => context.l10n.offlinePatch,
    GamePatchKind.vbs => context.l10n.vbsConfigurationScript,
    GamePatchKind.vns => context.l10n.vnsConfigurationScript,
  };

  ManagedPatchInstallation? _installedFor(GamePatchDownloadRecord record) =>
      _installations
          .where(
            (entry) =>
                entry.target.appId == record.appId &&
                entry.installation.downloadId == record.resourceId &&
                entry.installation.archiveSha256 == record.archiveSha256,
          )
          .map((entry) => entry.installation)
          .lastOrNull;

  List<String> _catalogState(GamePatchKind kind, String suffix) {
    final record = _records
        .where(
          (record) =>
              record.source == PatchSource.catalog &&
              record.appId == _game?.appId &&
              record.kind == kind &&
              record.suffix == suffix,
        )
        .firstOrNull;
    if (record == null) {
      return const [];
    }
    return [
      _installedFor(record) == null
          ? context.l10n.downloaded
          : context.l10n.installedPatchState,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.l10n;
    final manager = widget.manager;
    final title = manager ? texts.localPatches : texts.gamePatchDownload;
    final titleWithGame = _game == null ? title : '${_game!.name} · $title';
    return flapp.AppScaffold(
      title: titleWithGame,
      isLoading: _loading || _busy || _resolvingQuery,
      searchState: _search,
      searchHint: !manager && _source != PatchAcquisitionSource.catalog
          ? texts.searchOnlineFixes
          : texts.search,
      actionGroups: [
        [
          if (!manager && _source == PatchAcquisitionSource.onlineFix) ...[
            flapp.DashboardIconButton(
              key: const ValueKey('patch-onlinefix-recent'),
              glyph: flapp.AppGlyphs.clock,
              tooltip: texts.recentUpdates,
              selected: _feed == OnlineFixFeed.recent,
              onPressed: _busy
                  ? null
                  : () => _setOnlineFeed(OnlineFixFeed.recent),
            ),
            flapp.DashboardIconButton(
              key: const ValueKey('patch-onlinefix-popular'),
              glyph: flapp.AppGlyphs.star,
              tooltip: texts.popular,
              selected: _feed == OnlineFixFeed.popular,
              onPressed: _busy
                  ? null
                  : () => _setOnlineFeed(OnlineFixFeed.popular),
            ),
          ],
          flapp.DashboardIconButton(
            glyph: flapp.AppGlyphs.refresh,
            tooltip: texts.refresh,
            onPressed: _busy
                ? null
                : () {
                    setState(() => _onlineRefresh++);
                    unawaited(_refresh());
                  },
          ),
        ],
        [
          flapp.DashboardIconButton(
            key: const ValueKey('patch-game-binding'),
            glyph: flapp.AppGlyphs.profiles,
            selected: _game != null,
            tooltip: _game == null
                ? texts.chooseAGame
                : texts.boundGame(_game!.name, '${_game!.appId}'),
            onPressed: _busy ? null : _chooseGame,
          ),
        ],
      ],
      trailingAction: manager
          ? flapp.DashboardIconButton(
              glyph: flapp.AppGlyphs.importFile,
              tooltip: texts.patchImport,
              onPressed: _busy ? null : _import,
            )
          : null,
      body: Padding(
        padding: const EdgeInsets.only(top: flapp.pageContentTopInset),
        child: manager
            ? _localDropView()
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: ui.segmentedControlOverhangY,
                    ),
                    child: ui.SegmentedControl<PatchAcquisitionSource>(
                      segments: [
                        (PatchAcquisitionSource.catalog, texts.launchPatches),
                        (
                          PatchAcquisitionSource.onlineFix,
                          texts.onlineFixPatchSource,
                        ),
                        (
                          PatchAcquisitionSource.onlineFix666,
                          texts.onlineFix666PatchSource,
                        ),
                      ],
                      value: _source,
                      onChanged: _setSource,
                    ),
                  ),
                  Expanded(
                    child: _source == PatchAcquisitionSource.onlineFix666
                        ? OnlineFix666View(
                            key: ValueKey('online-fix-666-${_game?.appId}'),
                            service: widget.library.onlineFix666,
                            query: _query,
                            refreshToken: _onlineRefresh,
                          )
                        : _source == PatchAcquisitionSource.onlineFix
                        ? _resolvingQuery
                              ? const Center(child: ui.ActivityIndicator.page())
                              : _queryError != null
                              ? ui.NullStatus(
                                  label: texts.operationFailed,
                                  illustration: flapp.AppIllustration.error,
                                  action: ui.TonalButton(
                                    label: texts.retry,
                                    onPressed: _searchSelectedGame,
                                  ),
                                )
                              : OnlineFixView(
                                  key: ValueKey('online-fix-${_game?.appId}'),
                                  service: widget.library.onlineFix,
                                  onDownload: _downloadOnlineFix,
                                  onInstall: _busy ? null : _installOnlineFix,
                                  query: _query,
                                  feed: _feed,
                                  refreshToken: _onlineRefresh,
                                )
                        : _catalogView(),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _localDropView() => DropTarget(
    key: const ValueKey('patch-archive-drop'),
    enable:
        !_busy &&
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true),
    onDragEntered: (_) => setState(() => _dragging = true),
    onDragExited: (_) => setState(() => _dragging = false),
    onDragDone: (details) {
      setState(() => _dragging = false);
      unawaited(_importPaths(details.files.map((file) => file.path).toList()));
    },
    child: Stack(
      fit: StackFit.expand,
      children: [
        _localView(),
        if (_dragging)
          Positioned.fill(
            child: flapp.FileDropOverlay(
              message: context.l10n.patchDropArchives,
            ),
          ),
      ],
    ),
  );

  Widget _catalogView() {
    final game = _game;
    if (game == null) {
      return ui.NullStatus(
        label: context.l10n.chooseAGame,
        description: context.l10n.patchNoGameDownloads,
        illustration: flapp.AppIllustration.steam,
        action: ui.TonalButton(
          glyph: flapp.AppGlyphs.profiles,
          label: context.l10n.chooseAGame,
          onPressed: widget.games.isEmpty ? null : _chooseGame,
        ),
      );
    }
    if (_loading && _catalog.isEmpty) {
      return const Center(child: ui.ActivityIndicator.page());
    }
    if (_catalogError != null) {
      return _loadErrorStatus(
        label: context.l10n.patchCatalogFailed,
        error: _catalogError!,
        onRetry: () => unawaited(_refresh()),
      );
    }
    final options = _catalog.patches
        .where((item) => _matches(_label(item.kind, item.buildId)))
        .toList();
    final scripts = _catalog.configurationScripts
        .where((item) => _matches(_label(item.kind)))
        .toList();
    if (options.isEmpty && scripts.isEmpty) {
      return ui.NullStatus(
        label: _query.isEmpty
            ? context.l10n.noPatchesAvailable
            : context.l10n.noSearchResults,
        description: _query.isEmpty
            ? context.l10n.noPatchesAvailableDescription
            : null,
        illustration: flapp.AppIllustration.search,
      );
    }
    return ui.Scrollbar(
      controller: _scroll,
      child: ListView(
        controller: _scroll,
        padding: ui.Scrollbar.pageContentPadding(context, top: 12, bottom: 28),
        children: [
          if (options.isNotEmpty)
            ui.generateSection(
              title: context.l10n.patchCatalogSource,
              items: [
                for (final option in options)
                  ui.DecorationListItem(
                    leading: const ui.GlyphIcon(
                      flapp.AppGlyphs.puzzle,
                      size: 20,
                    ),
                    title: Text(_label(option.kind, option.buildId)),
                    subtitle: Text(
                      [
                        game.name,
                        if (option.buildId != null)
                          context.l10n.gameBuildVersion(option.buildId!),
                        if (option.manifestIds.isNotEmpty)
                          context.l10n.patchManifestVersion(
                            '${option.manifestIds.length}',
                          ),
                        ..._catalogState(option.kind, option.suffix),
                      ].join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: ui.TonalButtonGroup(
                      size: ui.TonalButtonSize.compact,
                      children: [
                        if (option.manifestIds.isNotEmpty)
                          ui.TonalButton(
                            size: ui.TonalButtonSize.compact,
                            glyph: flapp.AppGlyphs.lock,
                            label: context.l10n.lockVersion,
                            onPressed: _busy || !game.hasLua
                                ? null
                                : () => _lockVersion(option),
                          ),
                        ui.TonalButton(
                          size: ui.TonalButtonSize.compact,
                          glyph: flapp.AppGlyphs.cloudDownload,
                          label: context.l10n.download,
                          onPressed: _busy
                              ? null
                              : () => _downloadPatch(option),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          if (scripts.isNotEmpty)
            ui.generateSection(
              title: context.l10n.configurationScripts,
              items: [
                for (final script in scripts)
                  ui.DecorationListItem(
                    leading: const ui.GlyphIcon(flapp.AppGlyphs.code, size: 20),
                    title: Text(_label(script.kind)),
                    subtitle: Text(
                      [
                        context.l10n.configurationScriptDescription,
                        ..._catalogState(script.kind, script.suffix),
                      ].join(' · '),
                    ),
                    trailing: ui.TonalButton(
                      size: ui.TonalButtonSize.compact,
                      glyph: flapp.AppGlyphs.cloudDownload,
                      label: context.l10n.download,
                      onPressed: _busy ? null : () => _downloadScript(script),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _localView() {
    final records = _records
        .where(
          (record) =>
              (_game == null ||
                  record.appId == null ||
                  record.appId == _game!.appId) &&
              _matches('${record.name} ${record.appId ?? ''}'),
        )
        .toList();
    final installations = _installations
        .where(
          (entry) => _matches(
            '${_installationLabel(entry.installation)} ${entry.game.name} ${entry.game.appId}',
          ),
        )
        .toList();
    final archives = records
        .where((record) => !record.isConfigurationScript)
        .toList();
    final scripts = records
        .where((record) => record.isConfigurationScript)
        .toList();
    final rows = <({String key, Widget child})>[];
    void section(
      String key,
      String title,
      List<({String key, Widget child})> children,
    ) {
      if (children.isEmpty) return;
      rows.add((key: 'header-$key', child: ui.ListHeader(title: title)));
      for (var index = 0; index < children.length; index++) {
        final row = children[index];
        rows.add((
          key: row.key,
          child: ui.ItemPositionProvider(
            position: ui.ItemPosition.get(index, children.length),
            child: row.child,
          ),
        ));
      }
    }

    if (_recoveryError != null) {
      rows.add((key: 'recovery', child: _recoveryStatus(_recoveryError!)));
    }
    section('installed', context.l10n.installedPatches, [
      for (final installation in installations)
        (
          key:
              'installed-${installation.target.directory}-${installation.installation.id}',
          child: _installationRow(installation),
        ),
    ]);
    section('archives', context.l10n.patchArchives, [
      for (final record in archives)
        (key: record.id, child: _archiveRow(record)),
    ]);
    section('scripts', context.l10n.configurationScripts, [
      for (final record in scripts)
        (key: record.id, child: _archiveRow(record)),
    ]);
    if (rows.isEmpty) {
      if (_loadError != null && !_loading) {
        return _loadErrorStatus(
          label: context.l10n.operationFailed,
          error: _loadError!,
          onRetry: () => unawaited(_refresh()),
        );
      }
      return _loading
          ? const Center(child: ui.ActivityIndicator.page())
          : ui.NullStatus(
              label: _query.isEmpty
                  ? context.l10n.noDownloadedPatches
                  : context.l10n.noSearchResults,
              description: _query.isEmpty
                  ? context.l10n.noDownloadedPatchesDescription
                  : null,
              illustration: _query.isEmpty
                  ? flapp.AppIllustration.data
                  : flapp.AppIllustration.search,
              action: _query.isEmpty
                  ? ui.TonalButton(
                      glyph: flapp.AppGlyphs.importFile,
                      label: context.l10n.patchImport,
                      onPressed: _busy ? null : _import,
                    )
                  : null,
            );
    }
    return ui.Scrollbar(
      controller: _scroll,
      child: ui.KeyedAnimatedList<({String key, Widget child})>(
        controller: _scroll,
        padding: ui.Scrollbar.pageContentPadding(context, top: 0, bottom: 28),
        items: rows,
        keyOf: (row) => row.key,
        itemBuilder: (_, row) => row.child,
      ),
    );
  }

  Widget _installationRow(_GamePatchInstallation entry) {
    final installation = entry.installation;
    final canOperate = !widget.patching!.isOperating(entry.target);
    return ui.DecorationListItem(
      leading: const ui.GlyphIcon(flapp.AppGlyphs.puzzle, size: 20),
      title: Text(_installationLabel(installation)),
      onPressed: _busy || !canOperate ? null : () => _manageFiles(entry),
      subtitle: Text(
        [
          if (_game == null)
            context.l10n.boundGame(entry.game.name, '${entry.game.appId}'),
          context.l10n.gameBuildVersion(installation.gameVersion),
          context.l10n.patchFileCount('${installation.files.length}'),
          if (installation.gameVersion != entry.target.gameVersion)
            context.l10n.gameVersionMismatchShort,
        ].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          ui.TonalButton(
            key: ValueKey('patch-manage-files-${installation.id}'),
            size: ui.TonalButtonSize.compact,
            glyph: flapp.AppGlyphs.resources,
            label: context.l10n.patchManageFiles,
            onPressed: _busy || !canOperate ? null : () => _manageFiles(entry),
          ),
          if (installation.kind == 'v38' ||
              installation.files.any(isOnlineFixConfigurationPath))
            ui.TonalButton(
              key: ValueKey(
                '${installation.kind == 'v38' ? 'v38' : 'online-fix'}-configure-${installation.id}',
              ),
              size: ui.TonalButtonSize.compact,
              glyph: flapp.AppGlyphs.sliders,
              label: context.l10n.configure,
              onPressed:
                  _busy ||
                      !canOperate ||
                      installation.gameVersion != entry.target.gameVersion
                  ? null
                  : () => _configurePatch(entry),
            ),
          ui.TonalButton(
            size: ui.TonalButtonSize.compact,
            glyph: flapp.AppGlyphs.undo,
            label: context.l10n.uninstall,
            onPressed: _busy || !canOperate ? null : () => _uninstall(entry),
          ),
        ],
      ),
    );
  }

  String _installationLabel(ManagedPatchInstallation item) {
    final kind = GamePatchKind.values
        .where((kind) => kind.name == item.kind)
        .firstOrNull;
    return item.label ??
        (kind == null ? item.kind : _label(kind, item.buildId));
  }

  bool _canInstall(GamePatchDownloadRecord record) =>
      !record.isConfigurationScript &&
      supportsPatchArchive(
        record.archiveRelativePath,
        password: record.password,
      );

  String? _installBlockReason(GamePatchDownloadRecord record) {
    if (_game == null) return context.l10n.chooseAGame;
    if (record.appId != _game!.appId) return context.l10n.bindGame;
    if (_game!.installPath == null) {
      return context.l10n.gameDirectoryRequiredForPatchManagerDescription;
    }
    if (_recoveryError != null) {
      return context.l10n.patchRecoveryRequired;
    }
    if (_target == null) return context.l10n.patchRecoveryRequired;
    return null;
  }

  Widget _archiveRow(GamePatchDownloadRecord record) {
    final installed = _installedFor(record);
    final installable = _canInstall(record);
    final available = _archiveAvailable[record.id] ?? false;
    return ui.DecorationListItem(
      leading: ui.GlyphIcon(
        record.isConfigurationScript
            ? flapp.AppGlyphs.code
            : flapp.AppGlyphs.puzzle,
        size: 20,
      ),
      title: Text(record.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          if (record.appId == null)
            context.l10n.patchUnbound
          else
            'AppID ${record.appId}',
          _sourceLabel(record.source),
          _formatBytes(record.bytes),
          record.archiveSha256.substring(0, 12),
          if (record.buildId != null)
            context.l10n.gameBuildVersion(record.buildId!),
          if (installed != null) context.l10n.installedPatchState,
          if (!available) context.l10n.patchArchiveUnavailable,
          if (!installable) context.l10n.patchNotDirectlyInstallable,
          if (installable) ?_installBlockReason(record),
        ].join(' · '),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
      onPressed: () => _details(record),
      trailing: ui.PopupAnchor(
        targetBuilder: (open) => IconButton(
          tooltip: context.l10n.details,
          onPressed: open,
          icon: const ui.GlyphIcon(flapp.AppGlyphs.more, size: 20),
        ),
        popupBuilder: (_) => ui.PopupMenu(
          items: [
            ui.PopupMenuItem(
              label: context.l10n.details,
              onPressed: () => unawaited(_details(record)),
            ),
            ui.PopupMenuItem(
              label: installed == null
                  ? context.l10n.install
                  : context.l10n.patchRepairInstall,
              onPressed:
                  _busy ||
                      !available ||
                      !installable ||
                      _installBlockReason(record) != null
                  ? null
                  : () => unawaited(_install(record)),
            ),
            ui.PopupMenuItem(
              label: context.l10n.bindGame,
              onPressed: _busy ? null : () => unawaited(_bind(record)),
            ),
            ui.PopupMenuItem(
              label: context.l10n.openFolder,
              onPressed: () => unawaited(_openArchive(record)),
            ),
            ui.PopupMenuItem(
              label: context.l10n.patchRemoveDownload,
              danger: true,
              onPressed: _busy ? null : () => unawaited(_remove(record)),
            ),
          ],
        ),
      ),
    );
  }

  String _sourceLabel(PatchSource source) => switch (source) {
    PatchSource.catalog => context.l10n.patchCatalogSource,
    PatchSource.onlineFix => context.l10n.onlineFixPatchSource,
    PatchSource.local => context.l10n.localPatches,
  };

  Future<void> _details(
    GamePatchDownloadRecord record,
  ) => ui.showModalSideSheet<void>(
    context: context,
    builder: (context) => flapp.SideSheetScaffold(
      title: record.name,
      actions: [
        flapp.SideSheetHeaderButton(
          tooltip: context.l10n.openFolder,
          onPressed: () => _openArchive(record),
          icon: const ui.GlyphIcon(flapp.AppGlyphs.openExternal, size: 22),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          16,
          flapp.SideSheetScaffold.headerHeight + 16,
          16,
          24,
        ),
        children: [
          ui.generateSection(
            title: context.l10n.patchPackage,
            items: [
              ui.DecorationListItem(
                title: Text(record.name),
                subtitle: SelectableText(
                  widget.library.archiveFile(record).path,
                ),
              ),
              ui.DecorationListItem(
                title: Text(context.l10n.game),
                subtitle: Text(
                  record.appId == null
                      ? context.l10n.patchUnbound
                      : 'AppID ${record.appId}',
                ),
                trailing: ui.TonalButton(
                  size: ui.TonalButtonSize.compact,
                  glyph: flapp.AppGlyphs.profiles,
                  label: context.l10n.bindGame,
                  onPressed: () {
                    Navigator.pop(context);
                    unawaited(_bind(record));
                  },
                ),
              ),
              ui.DecorationListItem(
                title: Text(context.l10n.patchSource),
                subtitle: SelectableText(
                  [
                    _sourceLabel(record.source),
                    if (record.sourceUrl.isNotEmpty) record.sourceUrl,
                  ].join('\n'),
                ),
              ),
              if (record.buildId != null)
                ui.DecorationListItem(
                  title: Text(context.l10n.patchTargetBuild),
                  subtitle: Text(record.buildId!),
                ),
              if (record.password.isNotEmpty)
                ui.DecorationListItem(
                  title: Text(context.l10n.password),
                  subtitle: SelectableText(record.password),
                  trailing: IconButton(
                    tooltip: context.l10n.copyPassword,
                    onPressed: () =>
                        Clipboard.setData(ClipboardData(text: record.password)),
                    icon: const ui.GlyphIcon(flapp.AppGlyphs.copy, size: 20),
                  ),
                ),
              if (record.source == PatchSource.onlineFix)
                ui.DecorationListItem(
                  title: Text(context.l10n.patchOnlineFixBindingNotice),
                ),
              if (!_canInstall(record))
                ui.DecorationListItem(
                  title: Text(context.l10n.patchNotDirectlyInstallable),
                ),
              if (_canInstall(record) &&
                  _installedFor(record) == null &&
                  (_installBlockReason(record) != null ||
                      _archiveAvailable[record.id] != true))
                ui.DecorationListItem(
                  title: Text(
                    _installBlockReason(record) ??
                        context.l10n.patchArchiveUnavailable,
                  ),
                ),
            ],
          ),
          if (record.instructions.isNotEmpty) ...[
            const ui.ListSectionGap(),
            flapp.ExpandableTextCard(
              title: context.l10n.instructionsOriginalText,
              text: record.instructions,
              expandLabel: context.l10n.showMore,
              collapseLabel: context.l10n.showLess,
            ),
          ],
          const SizedBox(height: 12),
          ui.TonalButton(
            key: ValueKey('patch-install-${record.id}'),
            glyph: flapp.AppGlyphs.importFile,
            label: _installedFor(record) == null
                ? context.l10n.install
                : context.l10n.patchRepairInstall,
            onPressed:
                _busy ||
                    _archiveAvailable[record.id] != true ||
                    !_canInstall(record) ||
                    _installBlockReason(record) != null
                ? null
                : () {
                    Navigator.pop(context);
                    unawaited(_install(record));
                  },
          ),
        ],
      ),
    ),
  );

  static String _formatBytes(int value) {
    if (value >= 1024 * 1024 * 1024) {
      return '${(value / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
    }
    if (value >= 1024 * 1024) {
      return '${(value / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (value >= 1024) return '${(value / 1024).toStringAsFixed(1)} KB';
    return '$value B';
  }
}
