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
import 'package:path/path.dart' as p;

import '../../app/task_panel.dart';
import '../../core/game_entry.dart';
import '../../core/task_center.dart';
import '../../platform/desktop/folder_launcher.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../library/game_picker_sheet.dart';
import '../library/library_service.dart' show SteamLocalAccount;
import '../library/local_game_picker.dart';
import '../library/steam_account_picker.dart';
import 'goldberg_capabilities.dart';
import 'goldberg_game_settings.dart';
import 'goldberg_game_info_service.dart';
import 'goldberg_settings_page.dart';
import 'offline_patch_config.dart';
import 'offline_patch_releases_sheet.dart';
import 'offline_patch_service.dart';
import 'steamless_config_sheet.dart';

class OfflinePatchPage extends StatefulWidget {
  const OfflinePatchPage({
    super.key,
    required this.service,
    required this.tasks,
    this.game,
    this.games = const [],
    this.loadSteamAccounts,
    this.loadGameSteamLanguage,
    this.infoGenerator,
  });
  final OfflinePatchService service;
  final TaskCenter tasks;
  final GameEntry? game;
  final List<GameEntry> games;
  final Future<List<SteamLocalAccount>> Function()? loadSteamAccounts;
  final Future<String?> Function(GameEntry game)? loadGameSteamLanguage;
  final GoldbergGameInfoService? infoGenerator;
  @override
  State<OfflinePatchPage> createState() => _OfflinePatchPageState();
}

class _OfflinePatchPageState extends State<OfflinePatchPage> {
  final _directory = TextEditingController();
  final _appId = TextEditingController();
  final _executable = TextEditingController();
  final _accountName = TextEditingController();
  final _steamId = TextEditingController();
  final _steamSavePath = TextEditingController();
  OfflinePatchConfig _config = OfflinePatchConfig();
  OfflinePatchInstallation? _goldberg;
  OfflinePatchInstallation? _steamless;
  OfflineGameInstallation? _gameInstallation;
  List<String> _executables = const [];
  List<SteamLocalAccount> _accounts = const [];
  String? _steamLanguage;
  String _gameName = '';
  bool _loading = true;
  bool _loadFailed = false;
  bool _busy = false;
  bool _hasBackup = false;
  bool _redeploying = false;
  bool _savePathEdited = false;
  bool _showingSteamlessOptions = false;
  Timer? _directoryTimer;
  int _targetGeneration = 0;

  List<GameEntry> get _games => {
    for (final game in widget.games) game.appId: game,
    if (widget.game case final game?) game.appId: _completeGame(game),
  }.values.toList();

  GameEntry _completeGame(GameEntry game) {
    final known = widget.games
        .where((candidate) => candidate.appId == game.appId)
        .firstOrNull;
    return known == null
        ? game
        : game.copyWith(
            installPath: game.installPath ?? known.installPath,
            executablePath: game.executablePath ?? known.executablePath,
            libraryPath: game.libraryPath ?? known.libraryPath,
            isInstalled: game.isInstalled || known.isInstalled,
          );
  }

  String get _targetDirectory => _directory.text.trim();

  @override
  void initState() {
    super.initState();
    final game = widget.game == null
        ? (widget.games.length == 1 ? widget.games.single : null)
        : _completeGame(widget.game!);
    if (game != null) _fillGame(game);
    _load();
  }

  @override
  void dispose() {
    _directoryTimer?.cancel();
    for (final controller in [
      _directory,
      _appId,
      _executable,
      _accountName,
      _steamId,
      _steamSavePath,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final config = await widget.service.loadConfig();
      if (!mounted) return;
      _config = config;
      _accountName.text = config.accountName;
      _steamId.text = config.steamId;
      _steamSavePath.text = config.steamSavePath;
      await _refreshPackages();
      try {
        final accounts = await widget.loadSteamAccounts?.call() ?? const [];
        if (!mounted) return;
        _accounts = accounts;
        final recent =
            accounts.where((account) => account.mostRecent).firstOrNull ??
            accounts.firstOrNull;
        if (recent != null) _fillAccount(recent);
      } catch (error) {
        if (mounted) appui.showAppError(context, error);
      }
      await _loadGameLanguage();
      if (!mounted) return;
      _deriveSavePath();
      await _refreshTarget();
    } catch (error) {
      if (mounted) {
        _loadFailed = true;
        appui.showAppError(context, error);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshPackages() async {
    final goldberg = await widget.service.inspect();
    final steamless = await widget.service.inspect(
      tool: OfflinePatchTool.steamless,
    );
    if (!mounted) return;
    setState(() {
      _goldberg = goldberg;
      _steamless = steamless;
    });
  }

  Future<void> _loadGameLanguage() async {
    final game = _games
        .where((game) => '${game.appId}' == _appId.text.trim())
        .firstOrNull;
    _steamLanguage = null;
    if (game == null) return;
    try {
      final language = await widget.loadGameSteamLanguage?.call(game);
      if (!mounted) return;
      _steamLanguage = language;
      if (OfflinePatchConfig.languages.contains(language)) {
        _config.language = language!;
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _refreshTarget() async {
    final generation = ++_targetGeneration;
    final directory = _targetDirectory;
    if (directory.isEmpty ||
        !p.isAbsolute(directory) ||
        !await Directory(directory).exists()) {
      if (mounted && generation == _targetGeneration) {
        setState(() {
          _gameInstallation = null;
          _hasBackup = false;
          _executables = const [];
        });
      }
      return;
    }
    try {
      final installation = await widget.service.inspectGame(directory);
      final hasBackup = await widget.service.hasBackup(directory);
      final executables = await widget.service.gameExecutables(directory);
      final executable = _executable.text.isEmpty
          ? installation?.executable ??
                (executables.length == 1 ? executables.single : null)
          : null;
      if (!mounted || generation != _targetGeneration) return;
      setState(() {
        _gameInstallation = installation;
        _hasBackup = hasBackup;
        _executables = executables;
        if (executable != null) _executable.text = executable;
      });
    } catch (error) {
      if (mounted && generation == _targetGeneration) {
        appui.showAppError(context, error);
      }
    }
  }

  void _fillGame(GameEntry game) {
    _directory.text = game.installPath ?? '';
    _appId.text = '${game.appId}';
    _executable.text = game.executablePath ?? '';
    _gameName = game.name;
    _savePathEdited = false;
  }

  Future<void> _selectGame(GameEntry game) async {
    _directoryTimer?.cancel();
    setState(() {
      _fillGame(_completeGame(game));
      _gameInstallation = null;
      _hasBackup = false;
      _executables = const [];
      _redeploying = false;
    });
    await _loadGameLanguage();
    if (!mounted) return;
    setState(_deriveSavePath);
    await _refreshTarget();
  }

  Future<void> _chooseGame() async {
    final game = await showGamePickerSheet(
      context,
      _games.where((game) => game.installPath != null).toList(),
      selectedAppId: int.tryParse(_appId.text),
    );
    if (game != null && mounted) await _selectGame(game);
  }

  void _directoryChanged(String value) {
    _directoryTimer?.cancel();
    ++_targetGeneration;
    setState(() {
      _gameName = '';
      _gameInstallation = null;
      _hasBackup = false;
      _executables = const [];
      _executable.clear();
    });
    _directoryTimer = Timer(const Duration(milliseconds: 350), _refreshTarget);
  }

  Future<void> _browseDirectory() async {
    final selected = await FilePicker.platform.getDirectoryPath();
    if (selected == null || !mounted) return;
    _directory.text = selected;
    _directoryChanged(selected);
  }

  Future<bool> _chooseExecutable() async {
    final selected = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['exe'],
      initialDirectory: _targetDirectory.isEmpty ? null : _targetDirectory,
    );
    final path = selected?.files.single.path;
    if (path == null || !mounted) return false;
    setState(() => _executable.text = path);
    return true;
  }

  void _fillAccount(SteamLocalAccount account) {
    _accountName.text = account.personaName.isEmpty
        ? account.accountName
        : account.personaName;
    _steamId.text = account.steamId;
    _savePathEdited = false;
    _deriveSavePath();
  }

  Future<void> _chooseAccount() async {
    final selected = _accounts
        .where((account) => account.steamId == _steamId.text)
        .firstOrNull;
    final id = await showSteamAccountPicker(
      context,
      accounts: steamAccountOptions(accounts: _accounts),
      selectedId: selected?.accountId,
      title: context.l10n.goldbergManagerSelectLocalAccount,
    );
    if (id == null || !mounted) return;
    setState(
      () => _fillAccount(
        _accounts.firstWhere((account) => account.accountId == id),
      ),
    );
  }

  void _deriveSavePath() {
    if (_savePathEdited) return;
    final steamPath = widget.service.settings.steamPath;
    final steamId = BigInt.tryParse(_steamId.text.trim());
    final accountId = steamId == null
        ? null
        : steamId - BigInt.from(76561197960265728);
    final appId = int.tryParse(_appId.text.trim());
    if (steamPath.isEmpty ||
        !p.isAbsolute(steamPath) ||
        accountId == null ||
        accountId <= BigInt.zero ||
        accountId > BigInt.from(0xffffffff) ||
        appId == null ||
        appId <= 0 ||
        appId > 0xffffffff) {
      _steamSavePath.clear();
      _config.useSteamSavePath = false;
      return;
    }
    _steamSavePath.text = p.join(
      steamPath,
      'userdata',
      '$accountId',
      '$appId',
      'remote',
    );
  }

  Future<void> _releases(OfflinePatchTool tool) async {
    await showOfflinePatchReleases(
      context,
      service: widget.service,
      tasks: widget.tasks,
      tool: tool,
      onInstalled: _refreshPackages,
    );
    if (!mounted) return;
    try {
      await _refreshPackages();
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  void _logs() => showTaskPanel(
    context: context,
    tasks: widget.tasks,
    sidebar: widget.service.settings.taskPanelStyle == 'sidebar',
  );
  Future<void> _run(
    String title,
    Future<void> Function(TaskContext task) action,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final future = widget.tasks.run(
        title,
        action,
        appId: int.tryParse(_appId.text),
      );
      _logs();
      await future;
      if (!mounted) return;
      _redeploying = false;
      await _refreshTarget();
      if (mounted) {
        appui.showAppSuccess(context, context.l10n.offlinePatchComplete);
      }
    } on TaskCancelled {
      // The shared task panel retains the cancelled result.
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deploy() async {
    _config
      ..accountName = _accountName.text
      ..steamId = _steamId.text
      ..steamSavePath = _steamSavePath.text;
    try {
      _config.validate(appId: _appId.text.trim());
      final directory = _targetDirectory;
      final executable = _executable.text.trim();
      final appId = _appId.text.trim();
      final config = _config.copy();
      await _run(context.l10n.offlinePatchDeploy, (task) async {
        await widget.service.saveConfig(config);
        await widget.service.deploy(
          directory,
          config,
          appId: appId,
          executable: executable.isEmpty ? null : executable,
          task: task,
        );
      });
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _restore({Future<bool> Function()? confirmDiscard}) async {
    if (confirmDiscard != null && !await confirmDiscard()) return;
    if (!mounted) return;
    final confirmed = await appui.AppDialogs.confirm(
      context,
      title: context.l10n.offlinePatchRestore,
      message: context.l10n.offlinePatchRestoreConfirm,
    );
    if (confirmed != true || !mounted) return;
    await _run(
      context.l10n.offlinePatchRestore,
      (task) => widget.service.restore(_targetDirectory, task: task),
    );
  }

  Future<void> _unpack() async {
    if (_busy || _showingSteamlessOptions) return;
    _showingSteamlessOptions = true;
    try {
      if (_steamless == null) {
        await _releases(OfflinePatchTool.steamless);
        if (!mounted || _steamless == null) return;
      }
      if (_executable.text.trim().isEmpty && !await _chooseExecutable()) return;
      final directory = _targetDirectory;
      final executable = _executable.text.trim();
      final previousOptions = await widget.service.loadSteamlessOptions();
      if (!mounted) return;
      final options = await showSteamlessConfiguration(
        context,
        executable: executable,
        options: previousOptions,
      );
      if (options == null || !mounted) return;
      await _run(context.l10n.offlinePatchUnpackAction, (task) async {
        await widget.service.saveSteamlessOptions(options);
        await widget.service.unpack(
          directory,
          executable,
          options: options,
          task: task,
        );
      });
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      _showingSteamlessOptions = false;
    }
  }

  Future<void> _redeploy(Future<bool> Function() confirmDiscard) async {
    if (!await confirmDiscard() || !mounted) return;
    setState(() {
      _config.build = _gameInstallation!.build;
      _redeploying = true;
    });
  }

  Future<void> _openDirectory(String directory) async {
    try {
      if (!await Directory(directory).exists()) {
        throw const OfflinePatchException('invalidDirectory');
      }
      if (!await openFolder(directory)) {
        throw const OfflinePatchException('openFailed');
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  List<Widget> _tools({Future<bool> Function()? confirmDiscard}) {
    final texts = context.l10n;
    return [
      IconButton(
        key: const ValueKey('offline-restore-toolbar'),
        tooltip: texts.offlinePatchRestore,
        onPressed: _busy || !_hasBackup
            ? null
            : () => _restore(confirmDiscard: confirmDiscard),
        icon: const ui.GlyphIcon(flapp.AppGlyphs.undo),
      ),
      ui.PopupAnchor(
        key: const ValueKey('offline-utilities'),
        targetBuilder: (open) => IconButton(
          key: const ValueKey('offline-utilities-button'),
          tooltip: texts.offlinePatchUtilities,
          onPressed: _busy ? null : open,
          icon: const ui.GlyphIcon(flapp.AppGlyphs.tools),
        ),
        popupBuilder: (_) => ui.PopupMenu(
          items: [
            ui.PopupMenuItem(
              glyph: flapp.AppGlyphs.compose,
              label: texts.offlinePatchUnpackAction,
              onPressed: _targetDirectory.isEmpty ? null : _unpack,
            ),
            ui.PopupMenuItem(
              glyph: flapp.AppGlyphs.cloudDownload,
              label: texts.offlinePatchGoldbergPackages,
              subtitle: _goldberg?.version,
              section: const ui.PopupMenuSection(),
              onPressed: () => _releases(OfflinePatchTool.goldberg),
            ),
            ui.PopupMenuItem(
              glyph: flapp.AppGlyphs.cloudDownload,
              label: texts.offlinePatchSteamlessPackages,
              subtitle: _steamless?.version,
              onPressed: () => _releases(OfflinePatchTool.steamless),
            ),
            if (confirmDiscard != null)
              ui.PopupMenuItem(
                glyph: flapp.AppGlyphs.refresh,
                label: texts.offlinePatchRedeploy,
                onPressed: () => _redeploy(confirmDiscard),
              ),
            ui.PopupMenuItem(
              glyph: flapp.AppGlyphs.resources,
              label: texts.gameDirectory,
              section: const ui.PopupMenuSection(),
              onPressed: _targetDirectory.isEmpty
                  ? null
                  : () => _openDirectory(_targetDirectory),
            ),
            ui.PopupMenuItem(
              glyph: flapp.AppGlyphs.logs,
              label: texts.logs,
              onPressed: _logs,
            ),
          ],
        ),
      ),
    ];
  }

  Widget _textRow(
    String title,
    String key,
    TextEditingController controller, {
    ValueChanged<String>? onChanged,
    Widget? action,
    TextInputType? keyboardType,
  }) => flapp.FormRow(
    title: title,
    trailing: SizedBox(
      width: 340,
      child: Row(
        children: [
          Expanded(
            child: flapp.FormRowTextField(
              key: ValueKey(key),
              controller: controller,
              enabled: !_busy,
              keyboardType: keyboardType,
              onChanged: onChanged,
            ),
          ),
          ?action,
        ],
      ),
    ),
  );
  Widget? _accountAction(String field) => _accounts.isEmpty
      ? null
      : IconButton(
          key: ValueKey('offline-account-shortcut-$field'),
          tooltip: context.l10n.goldbergManagerSelectLocalAccount,
          onPressed: _busy ? null : _chooseAccount,
          icon: const ui.GlyphIcon(flapp.AppGlyphs.account, size: 20),
        );

  Widget _executableAction() => ui.PopupAnchor(
    key: const ValueKey('offline-executable-choices'),
    targetBuilder: (open) => IconButton(
      key: const ValueKey('offline-executable-browse'),
      tooltip: context.l10n.browse,
      onPressed: _busy
          ? null
          : (_executables.isEmpty ? _chooseExecutable : open),
      icon: const ui.GlyphIcon(flapp.AppGlyphs.resources, size: 20),
    ),
    popupBuilder: (_) => ui.PopupMenu(
      items: [
        for (final executable in _executables)
          ui.PopupMenuItem(
            label: p.basename(executable),
            subtitle: p.relative(executable, from: _targetDirectory),
            checked: p.equals(executable, _executable.text.trim()),
            onPressed: () => setState(() => _executable.text = executable),
          ),
        ui.PopupMenuItem(
          label: context.l10n.browse,
          section: const ui.PopupMenuSection(),
          onPressed: _chooseExecutable,
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final texts = context.l10n;
    final installed = _gameInstallation;
    if (installed != null && !_redeploying && !_loading) {
      return AbsorbPointer(
        absorbing: _busy,
        child: GoldbergGameSettingsPage(
          key: ValueKey((_targetDirectory, installed.version, installed.build)),
          busy: _busy,
          service: GoldbergGameSettingsService(
            packageTemplateDirectory: widget.service.goldbergTemplateDirectory,
            backupDirectory: _targetDirectory,
          ),
          infoGenerator: widget.infoGenerator,
          tasks: widget.tasks,
          gameDirectory: _targetDirectory,
          gameName: _gameName,
          gameAppId: int.tryParse(_appId.text),
          configurationLocations: [
            for (final location in installed.settingsLocations)
              p.dirname(location),
          ],
          capabilities: GoldbergCapabilities.fromBuild(installed.build),
          steamAccounts: _accounts,
          knownGames: _games,
          preferredLanguage: _config.language,
          steamLanguage: _steamLanguage,
          toolbarActionsBuilder: (confirmDiscard) =>
              _tools(confirmDiscard: confirmDiscard),
        ),
      );
    }
    final canDeploy =
        !_busy &&
        !_loading &&
        !_loadFailed &&
        _goldberg != null &&
        _targetDirectory.isNotEmpty &&
        _appId.text.trim().isNotEmpty &&
        (_config.build != OfflinePatchBuild.steamClient ||
            _executable.text.trim().isNotEmpty);
    return LocalGameCatalog(
      games: _games,
      child: flapp.AppScaffold(
        title: texts.offlinePatchInstallTitle,
        isLoading: _busy,
        backAction: _redeploying
            ? () => setState(() => _redeploying = false)
            : null,
        actions: [
          if (_goldberg == null)
            IconButton(
              key: const ValueKey('offline-install-toolbar'),
              tooltip: texts.offlinePatchGoldbergPackages,
              onPressed: _busy
                  ? null
                  : () => _releases(OfflinePatchTool.goldberg),
              icon: const ui.GlyphIcon(flapp.AppGlyphs.cloudDownload),
            ),
          ..._tools(),
        ],
        trailingAction: ui.TonalButton(
          key: const ValueKey('offline-deploy'),
          glyph: flapp.AppGlyphs.puzzle,
          label: texts.offlinePatchDeploy,
          onPressed: canDeploy ? _deploy : null,
        ),
        body: ui.NullStatusSwitcher(
          isLoading: _loading,
          isEmpty: _loadFailed,
          nullStatus: ui.NullStatus(
            label: texts.operationFailed,
            illustration: flapp.AppIllustration.error,
            action: ui.TonalButton(
              key: const ValueKey('offline-load-retry'),
              label: texts.retry,
              glyph: flapp.AppGlyphs.refresh,
              onPressed: _load,
            ),
          ),
          child: ui.Scrollbar(
            controller: null,
            child: ListView(
              key: const ValueKey('offline-deployment-content'),
              padding: ui.Scrollbar.pageContentPadding(
                context,
                top: flapp.pageContentTopInset,
                bottom: 28,
              ),
              children: [
                ui.generateSection(
                  items: [
                    ui.DecorationListItem(
                      key: const ValueKey('offline-tool-status'),
                      title: Text(
                        _goldberg?.version ?? texts.offlinePatchToolMissing,
                      ),
                      subtitle: Text(
                        _goldberg == null
                            ? texts.offlinePatchToolMissingDescription
                            : texts.offlinePatchGoldbergPackages,
                      ),
                      leading: const ui.GlyphIcon(
                        flapp.AppGlyphs.cloudDownload,
                        size: 20,
                      ),
                      trailing: ui.TonalButton(
                        key: const ValueKey('offline-install-empty'),
                        label: texts.offlinePatchGoldbergPackages,
                        glyph: flapp.AppGlyphs.cloudDownload,
                        onPressed: _busy
                            ? null
                            : () => _releases(OfflinePatchTool.goldberg),
                      ),
                    ),
                  ],
                ),
                ui.generateSection(
                  title: texts.offlinePatchTarget,
                  items: [
                    ui.DecorationListItem(
                      key: const ValueKey('offline-select-game'),
                      title: Text(texts.chooseLocalGame),
                      subtitle: _gameName.isEmpty ? null : Text(_gameName),
                      leading: const ui.GlyphIcon(
                        flapp.AppGlyphs.appsList,
                        size: 20,
                      ),
                      onPressed: _busy ? null : _chooseGame,
                    ),
                    _textRow(
                      texts.gameDirectory,
                      'offline-target-directory',
                      _directory,
                      onChanged: _directoryChanged,
                      action: IconButton(
                        tooltip: texts.browse,
                        onPressed: _busy ? null : _browseDirectory,
                        icon: const ui.GlyphIcon(
                          flapp.AppGlyphs.resources,
                          size: 20,
                        ),
                      ),
                    ),
                    flapp.FormRow(
                      title: texts.offlinePatchAppId,
                      trailing: SizedBox(
                        width: 340,
                        child: AppIdPickerField(
                          key: const ValueKey('offline-target-app-id'),
                          controller: _appId,
                          enabled: !_busy,
                          onChanged: (_) => setState(_deriveSavePath),
                          onGamePicked: _selectGame,
                        ),
                      ),
                    ),
                    _textRow(
                      texts.offlinePatchGameExecutable,
                      'offline-executable',
                      _executable,
                      onChanged: (_) => setState(() {}),
                      action: _executableAction(),
                    ),
                  ],
                ),
                ui.generateSection(
                  title: texts.offlinePatchBasicSettings,
                  items: [
                    flapp.FormRowSelect<OfflinePatchBuild>(
                      key: const ValueKey('offline-build'),
                      title: texts.offlinePatchBuildMode,
                      value: _config.build,
                      enabled: !_busy,
                      options: [
                        (
                          OfflinePatchBuild.regular,
                          texts.offlinePatchBuildSingle,
                        ),
                        (
                          OfflinePatchBuild.experimental,
                          texts.offlinePatchBuildLan,
                        ),
                        (
                          OfflinePatchBuild.onlineFix,
                          texts.offlinePatchBuildOnlineFix,
                        ),
                        (
                          OfflinePatchBuild.steamClient,
                          texts.offlinePatchBuildClient,
                        ),
                      ],
                      help: _config.build == OfflinePatchBuild.onlineFix
                          ? texts.offlinePatchBuildOnlineFixHelp
                          : null,
                      onChanged: (build) =>
                          setState(() => _config.build = build!),
                    ),
                    flapp.FormRowSelect<String>(
                      key: const ValueKey('offline-language'),
                      title: texts.offlinePatchGameLanguage,
                      value: _config.language,
                      enabled: !_busy,
                      options: [
                        for (final language in OfflinePatchConfig.languages)
                          (language, language),
                      ],
                      menuItems: [
                        if (OfflinePatchConfig.languages.contains(
                          _steamLanguage,
                        ))
                          ui.PopupMenuItem(
                            label: texts.goldbergManagerUseGameLanguage,
                            subtitle: _steamLanguage,
                            onPressed: () => setState(
                              () => _config.language = _steamLanguage!,
                            ),
                          ),
                      ],
                      onChanged: (language) =>
                          setState(() => _config.language = language!),
                    ),
                    _textRow(
                      texts.accountName,
                      'offline-account-name',
                      _accountName,
                      action: _accountAction('accountName'),
                    ),
                    _textRow(
                      texts.steamId,
                      'offline-steam-id',
                      _steamId,
                      onChanged: (_) => setState(_deriveSavePath),
                      keyboardType: TextInputType.number,
                      action: _accountAction('steamId'),
                    ),
                    flapp.FormRow(
                      key: const ValueKey('offline-use-steam-save-path'),
                      title: texts.offlinePatchSteamSavePath,
                      help: _steamSavePath.text.isEmpty
                          ? texts.offlinePatchSteamSaveUnavailable
                          : null,
                      trailing: ui.Switch(
                        value: _config.useSteamSavePath,
                        onChanged: _busy || _steamSavePath.text.isEmpty
                            ? null
                            : (value) => setState(
                                () => _config.useSteamSavePath = value,
                              ),
                      ),
                    ),
                    _textRow(
                      texts.localSavePath,
                      'offline-steam-save-path',
                      _steamSavePath,
                      onChanged: (value) => setState(() {
                        _savePathEdited = true;
                        if (value.trim().isEmpty) {
                          _config.useSteamSavePath = false;
                        }
                      }),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
