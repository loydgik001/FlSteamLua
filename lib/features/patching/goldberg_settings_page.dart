import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/dialogs.dart' as appui;

import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/services.dart';

import '../../core/game_entry.dart';
import '../../core/task_center.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../library/library_service.dart' show SteamLocalAccount;
import '../library/steam_account_picker.dart'
    show
        showSteamAccountPicker,
        steamAccountOptions,
        SteamAccountSelectorButton;
import 'goldberg_account_avatar.dart';
import 'goldberg_capabilities.dart';
import 'goldberg_game_settings.dart';
import 'goldberg_game_info_service.dart';
import 'goldberg_generation_session.dart';
import 'goldberg_generation_sheet.dart';
import 'goldberg_local_context.dart';
import 'goldberg_settings_help.dart';
import 'goldberg_settings_schema.dart';
import 'goldberg_ticket_sheet.dart';
import 'goldberg_text_editor.dart';
import 'patch_ini.dart';
import 'ticket_authorization.dart';

/// Full-page editor for the Goldberg `steam_settings` documents of one game.
/// Visual controls and the raw editor both mutate the same in-memory profile.
class GoldbergGameSettingsPage extends StatefulWidget {
  const GoldbergGameSettingsPage({
    super.key,
    required this.service,
    required this.gameDirectory,
    required this.gameName,
    this.steamAccounts = const [],
    this.knownGames = const [],
    this.gameAppId,
    this.preferredLanguage,
    this.steamLanguage,
    this.capabilities = const GoldbergCapabilities.all(),
    this.toolbarActions = const [],
    this.toolbarActionsBuilder,
    this.backAction,
    this.configurationLocations,
    this.busy = false,
    this.infoGenerator,
    this.tasks,
    this.ticketRegistry,
  });

  final GoldbergGameSettingsService service;
  final String gameDirectory;
  final String gameName;
  final List<SteamLocalAccount> steamAccounts;
  final List<GameEntry> knownGames;
  final int? gameAppId;
  final String? preferredLanguage;
  final String? steamLanguage;
  final GoldbergCapabilities capabilities;
  final List<Widget> toolbarActions;
  final List<Widget> Function(Future<bool> Function() confirmDiscard)?
  toolbarActionsBuilder;
  final VoidCallback? backAction;

  /// Actual DLL/loader settings parents supplied by the installed patch.
  final List<String>? configurationLocations;
  final bool busy;
  final GoldbergGameInfoService? infoGenerator;
  final TaskCenter? tasks;
  final TicketRegistry? ticketRegistry;

  @override
  State<GoldbergGameSettingsPage> createState() =>
      _GoldbergGameSettingsPageState();
}

class _GoldbergGameSettingsPageState extends State<GoldbergGameSettingsPage> {
  static const _edgeFadeExtent = 16.0;
  final _rawEditor = flapp.CodeEditorController();
  late final _search = flapp.AppBarSearchState(onSearch: _handleSearch);
  GoldbergGameSettings? _profile;
  GoldbergSettingsCategory _category = GoldbergSettingsCategory.main;
  String? _selectedPath = 'configs.main.ini';
  String _query = '';
  bool _loading = true;
  bool _saving = false;
  bool _generating = false;
  bool _generationSheetOpen = false;
  bool _loadingAvatar = false;
  String? _avatarAccountId;
  GoldbergGenerationSession? _generation;
  bool _textMode = false;
  Object? _loadError;
  late String _location;
  late final String _initialLocation;
  late List<String> _locations;
  int _loadRequest = 0;

  List<String> _orderedLocations(Iterable<String> configured) {
    final locations = <String>[];
    for (final location in configured) {
      if (!locations.any((known) => p.equals(known, location))) {
        locations.add(location);
      }
    }
    if (locations.isEmpty) locations.add(widget.gameDirectory);
    return locations;
  }

  GoldbergSettingsDocument? get _document {
    final profile = _profile;
    final path = _selectedPath;
    return profile == null || path == null ? null : profile.files[path];
  }

  @override
  void initState() {
    super.initState();
    _locations = _orderedLocations(widget.configurationLocations ?? const []);
    _location = _locations.first;
    _initialLocation = _location;
    _rawEditorListener = _rawChanged;
    _rawEditor.addListener(_rawEditorListener);
    _load();
    _loadLocations();
  }

  late final VoidCallback _rawEditorListener;

  Future<void> _load({String? location}) async {
    final requestedLocation = location ?? _location;
    final request = ++_loadRequest;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final profile = await widget.service.load(requestedLocation);
      if (!mounted || request != _loadRequest) return;
      final first = profile.files.values.firstWhere(
        (document) =>
            document.category == _category &&
            widget.capabilities.supportsCategory(document.category),
        orElse: () => profile.files.values.firstWhere(
          (document) => widget.capabilities.supportsCategory(document.category),
        ),
      );
      setState(() {
        _location = requestedLocation;
        _profile = profile;
        _category = first.category;
        _selectedPath = first.path;
        _textMode = false;
        _query = '';
        _avatarAccountId = null;
      });
    } catch (error) {
      if (!mounted || request != _loadRequest) return;
      if (_profile == null) {
        setState(() {
          _location = requestedLocation;
          _loadError = error;
        });
      } else {
        appui.showAppError(context, error);
      }
    } finally {
      if (mounted && request == _loadRequest) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _loadLocations() async {
    if (widget.configurationLocations != null) return;
    try {
      final locations = await widget.service.configurationLocations(
        widget.gameDirectory,
      );
      if (!mounted) return;
      final ordered = _orderedLocations(locations);
      final usesInitialLocation = p.equals(_location, _initialLocation);
      final switchesToDefault = !p.equals(_location, ordered.first);
      setState(() {
        _locations = ordered;
        if (usesInitialLocation && switchesToDefault) {
          _location = ordered.first;
        }
      });
      if (usesInitialLocation && switchesToDefault) {
        await _load(location: _location);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _selectLocation(String location) async {
    if (location == _location || !await _canClose(context) || !mounted) return;
    await _load(location: location);
  }

  void _handleSearch(String value) {
    setState(() {
      _query = value.trim();
      final matches = _matchingFiles();
      final selectable = matches
          .where(
            (document) =>
                widget.capabilities.supportsCategory(document.category),
          )
          .toList(growable: false);
      if (selectable.isNotEmpty &&
          !matches.any((file) => file.path == _selectedPath)) {
        _category = selectable.first.category;
        _selectedPath = selectable.first.path;
        _textMode = false;
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pageActive = TickerMode.valuesOf(context).enabled;
    if (_generating && !pageActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !TickerMode.valuesOf(context).enabled) {
          _cancelGeneration();
        }
      });
    }
  }

  @override
  void dispose() {
    _cancelGeneration();
    _rawEditor.removeListener(_rawEditorListener);
    _rawEditor.dispose();
    super.dispose();
  }

  List<GoldbergSettingsDocument> _matchingFiles() {
    final profile = _profile;
    if (profile == null) return const [];
    final query = _query.toLowerCase();
    return profile.files.values
        .where((document) {
          if (query.isEmpty) return true;
          return document.path.toLowerCase().contains(query) ||
              goldbergDocumentLabel(
                context.l10n,
                document.path,
              ).toLowerCase().contains(query) ||
              document.rawText.toLowerCase().contains(query) ||
              document.templateText.toLowerCase().contains(query) ||
              GoldbergSettingsSchema.fieldsForDocument(
                document,
                context.l10n,
              ).any(
                (field) =>
                    field.label.toLowerCase().contains(query) ||
                    GoldbergSettingsSchema.sectionLabel(
                      context.l10n,
                      field.section,
                    ).toLowerCase().contains(query),
              );
        })
        .toList(growable: false);
  }

  List<GoldbergSettingsDocument> _categoryFiles() => _matchingFiles()
      .where((document) => document.category == _category)
      .toList(growable: false);

  bool get _dirty =>
      (_profile?.files.values.any((document) => document.isDirty) ?? false) ||
      (_profile?.pendingAssets.isNotEmpty ?? false);

  bool get _pageExitBlocked => widget.busy || _saving || _loadingAvatar;

  bool get _inputBlocked => _pageExitBlocked || _generating || _loading;

  void _cancelGeneration() {
    final session = _generation;
    if (session != null &&
        session.task.status == TaskStatus.running &&
        !session.task.cancellationRequested) {
      session.tasks.cancel(session.task.id);
    }
  }

  Future<void> _generateInfo() async {
    if (_generation case final session?
        when session.task.status == TaskStatus.running) {
      _showGeneration(session);
      return;
    }
    final profile = _profile;
    if (_inputBlocked || profile == null) return;
    final configuredAppId = profile['steam_appid.txt'].rawText.trim();
    final appId = configuredAppId.isEmpty
        ? widget.gameAppId
        : int.tryParse(configuredAppId);
    if (appId == null || appId <= 0) {
      appui.showAppError(
        context,
        context.l10n.offlinePatchInvalidConfiguration,
      );
      return;
    }
    final generator = widget.infoGenerator!;
    final tasks = widget.tasks!;
    final userValues = {
      for (final entry in readPatchIniEntries(
        profile['configs.user.ini'].rawText,
      ))
        if (entry.section == 'user::general') entry.key: entry.value,
    };
    final configuredSteamId = userValues['account_steamid'] ?? '';
    final configuredName = userValues['account_name'] ?? '';
    final account = configuredSteamId.isNotEmpty
        ? widget.steamAccounts
              .where((account) => account.steamId == configuredSteamId)
              .firstOrNull
        : configuredName.isNotEmpty
        ? widget.steamAccounts
              .where(
                (account) =>
                    account.personaName == configuredName ||
                    account.accountName == configuredName,
              )
              .firstOrNull
        : widget.steamAccounts
                  .where((account) => account.mostRecent)
                  .firstOrNull ??
              (widget.steamAccounts.length == 1
                  ? widget.steamAccounts.single
                  : null);
    final language =
        userValues['language'] ??
        widget.steamLanguage ??
        widget.preferredLanguage ??
        'english';
    setState(() => _generating = true);
    final session = GoldbergGenerationSession.start(
      tasks: tasks,
      title: context.l10n.goldbergGenerateTaskTitle(
        widget.gameName.isEmpty
            ? context.l10n.appIdFallback(appId.toString())
            : widget.gameName,
      ),
      appId: appId,
      generate: (task) async {
        final result = await generator.generate(
          appId,
          language: language,
          localContext: GoldbergLocalContext(
            gameDirectory: _location,
            applicationDirectory: widget.gameDirectory,
            games: widget.knownGames,
            accountName: configuredName.isNotEmpty
                ? configuredName
                : account == null
                ? null
                : account.personaName.isEmpty
                ? account.accountName
                : account.personaName,
            steamId: configuredSteamId.isNotEmpty
                ? configuredSteamId
                : account?.steamId,
            language: language,
          ),
          task: task,
        );
        task.checkCancelled();
        if (!mounted || !TickerMode.valuesOf(context).enabled) {
          throw const TaskCancelled();
        }
        final staged = widget.service.stageGeneratedInfo(
          profile,
          files: result.files,
          assets: result.assets,
          capabilities: widget.capabilities,
        );
        if (mounted) {
          setState(() {
            _profile = staged.settings;
          });
          if (_textMode) _rawEditor.text = _document!.rawText;
        }
        return GoldbergGenerationReport(result, staged.changedPaths.length);
      },
    );
    _generation = session;
    _showGeneration(session);
    try {
      await session.result;
    } on TaskCancelled {
      // The generation sheet and task center retain the cancelled result.
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _showGeneration(GoldbergGenerationSession session) async {
    if (_generationSheetOpen) return;
    _generationSheetOpen = true;
    try {
      await ui.showModalSideSheet<void>(
        context: context,
        builder: (_) => GoldbergGenerationSheet(
          result: session.result,
          tasks: session.tasks,
          task: session.task,
        ),
      );
    } finally {
      _generationSheetOpen = false;
    }
  }

  Future<void> _selectCategory(GoldbergSettingsCategory category) async {
    if (_inputBlocked) return;
    if (!widget.capabilities.supportsCategory(category)) return;
    final profile = _profile;
    if (profile == null) return;
    final files = _matchingFiles()
        .where((document) => document.category == category)
        .toList(growable: false);
    if (files.isEmpty) return;
    setState(() {
      _category = category;
      _selectedPath = files.first.path;
      _textMode = false;
    });
  }

  void _selectFile(GoldbergSettingsDocument document) {
    if (_inputBlocked) return;
    if (!widget.capabilities.supportsCategory(document.category)) return;
    setState(() {
      _category = document.category;
      _selectedPath = document.path;
      _textMode = false;
    });
  }

  void _updateDocument(String rawText) {
    final profile = _profile;
    final document = _document;
    if (_inputBlocked ||
        profile == null ||
        document == null ||
        document.rawText == rawText) {
      return;
    }
    setState(() {
      _profile = profile.withDocument(document.withRawText(rawText));
    });
  }

  void _rawChanged() {
    if (_textMode) _updateDocument(_rawEditor.text);
  }

  void _editRawText() {
    if (_inputBlocked) return;
    final document = _document;
    if (document == null) return;
    _rawEditor.text = document.rawText;
    setState(() {
      _textMode = true;
    });
  }

  void _editVisually() {
    if (_inputBlocked) return;
    final document = _document;
    if (document == null) return;
    try {
      _validateDocument(document);
      setState(() {
        _textMode = false;
      });
    } on FormatException catch (error) {
      appui.showAppError(context, error);
    } on GoldbergUnsupportedFeatureException {
      appui.showAppError(context, context.l10n.offlinePatchUnsupportedFeature);
    }
  }

  void _validateDocument(GoldbergSettingsDocument document) {
    widget.capabilities.validateDocument(document);
    switch (document.format) {
      case GoldbergSettingsFormat.ini:
        GoldbergSettingsSchema.validateRaw(
          document.path,
          document.rawText,
          context.l10n,
        );
      case GoldbergSettingsFormat.json:
        GoldbergSettingsSchema.decodeJsonForPath(
          document.path,
          document.rawText,
        );
      case GoldbergSettingsFormat.text:
        if (document.rawText.contains('\x00')) {
          throw const FormatException('Text contains a null character');
        }
        if (document.path == 'steam_appid.txt' &&
            document.rawText.trim().isNotEmpty &&
            !RegExp(r'^\d+$').hasMatch(document.rawText.trim())) {
          throw const FormatException('AppID must contain digits only');
        }
        if (document.path == 'leaderboards.txt') {
          GoldbergSettingsSchema.leaderboardEntries(document.rawText);
        } else if (document.path == 'subscribed_groups_clans.txt') {
          GoldbergSettingsSchema.clanEntries(document.rawText);
        }
    }
  }

  Future<void> _save() async {
    final profile = _profile;
    if (profile == null || _inputBlocked) return;
    try {
      for (final document in profile.files.values.where(
        (item) => item.isDirty,
      )) {
        _validateDocument(document);
      }
      setState(() => _saving = true);
      final saved = await widget.service.save(
        profile,
        capabilities: widget.capabilities,
      );
      if (!mounted) return;
      setState(() {
        _profile = saved;
      });
      appui.showAppSuccess(context, context.l10n.goldbergManagerSaved);
    } catch (error) {
      if (mounted) {
        appui.showAppError(
          context,
          error is GoldbergUnsupportedFeatureException
              ? context.l10n.offlinePatchUnsupportedFeature
              : error,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _canClose(
    BuildContext context, {
    bool allowGeneration = false,
  }) async {
    if (_pageExitBlocked || (_generating && !allowGeneration)) return false;
    if (_dirty) {
      final discard = await appui.AppDialogs.confirm(
        context,
        title: context.l10n.discardUnsavedChanges,
        message: context.l10n.goldbergManagerDiscardMessage,
        confirmText: context.l10n.discardAndContinue,
        destructive: true,
      );
      if (discard != true || !mounted) return false;
    }
    return true;
  }

  Future<void> _close() async {
    if (_pageExitBlocked) return;
    if (widget.backAction case final back?) {
      if (await _canClose(context, allowGeneration: true) && mounted) {
        _cancelGeneration();
        back();
      }
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Future<bool> _handlePop(BuildContext context) async {
    if (widget.backAction == null) {
      if (!await _canClose(context, allowGeneration: true)) return false;
      _cancelGeneration();
      return true;
    }
    await _close();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.l10n;
    final definitions = GoldbergSettingsSchema.categories(texts);
    return ui.PopGuard(
      onPop: _handlePop,
      child: ExcludeFocus(
        excluding: widget.busy || _saving,
        child: AbsorbPointer(
          absorbing: widget.busy || _saving,
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.keyS, control: true):
                  _save,
            },
            child: flapp.AppScaffold(
              title: widget.gameName.isEmpty
                  ? texts.goldbergSettings
                  : widget.gameName,
              backAction: _close,
              searchState: _search,
              searchHint: texts.goldbergManagerSearchFiles,
              actionGroups: [
                const [],
                [
                  if (widget.infoGenerator != null && widget.tasks != null)
                    IconButton(
                      key: const ValueKey('goldberg-generate-info'),
                      tooltip: texts.goldbergGenerateInfo,
                      onPressed: _loading || widget.busy || _saving
                          ? null
                          : _generateInfo,
                      icon: const ui.GlyphIcon(flapp.AppGlyphs.sparkle),
                    ),
                  ...(widget.toolbarActionsBuilder?.call(
                        () => _canClose(context),
                      ) ??
                      widget.toolbarActions),
                  if (_locations.length > 1)
                    ui.PopupAnchor(
                      key: const ValueKey('goldberg-location-selector'),
                      targetBuilder: (open) => IconButton(
                        tooltip:
                            '${texts.goldbergConfigurationLocation} · $_location',
                        onPressed: _loading || _inputBlocked ? null : open,
                        icon: const ui.GlyphIcon(flapp.AppGlyphs.resources),
                      ),
                      popupBuilder: (_) => ui.PopupMenu(
                        items: [
                          for (final location in _locations)
                            ui.PopupMenuItem(
                              label: p.equals(location, widget.gameDirectory)
                                  ? location
                                  : p.relative(
                                      location,
                                      from: widget.gameDirectory,
                                    ),
                              checked: p.equals(location, _location),
                              onPressed: () => _selectLocation(location),
                            ),
                        ],
                      ),
                    ),
                  IconButton(
                    key: const ValueKey('goldberg-manager-close'),
                    tooltip: texts.cancel,
                    onPressed: _pageExitBlocked ? null : _close,
                    icon: const ui.GlyphIcon(flapp.AppGlyphs.close),
                  ),
                  IconButton(
                    key: const ValueKey('goldberg-manager-save'),
                    tooltip: texts.goldbergManagerSave,
                    onPressed: _inputBlocked || !_dirty ? null : _save,
                    icon: _saving
                        ? const ui.ActivityIndicator(size: 20)
                        : const ui.GlyphIcon(flapp.AppGlyphs.check),
                  ),
                ],
              ],
              body: Stack(
                fit: StackFit.expand,
                children: [
                  ExcludeFocus(
                    excluding: _inputBlocked,
                    child: AbsorbPointer(
                      absorbing: _inputBlocked,
                      child: LayoutBuilder(
                        builder: (context, constraints) =>
                            PrimaryScrollController.none(
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  16,
                                  constraints.maxWidth >= 860
                                      ? ui.pageToolbarHeight
                                      : flapp.pageContentTopInset,
                                  16,
                                  24,
                                ),
                                child: _loading && _profile == null
                                    ? ui.NullStatus(
                                        label: texts.goldbergManagerLoading,
                                        illustration:
                                            flapp.AppIllustration.data,
                                        scrollable: false,
                                      )
                                    : _loadError != null && _profile == null
                                    ? ui.NullStatus(
                                        label: texts.operationFailed,
                                        description: appui.appErrorText(
                                          context,
                                          _loadError!,
                                        ),
                                        illustration:
                                            flapp.AppIllustration.error,
                                        scrollable: false,
                                        action: Wrap(
                                          spacing: 12,
                                          children: [
                                            ui.TonalButton(
                                              label: texts.retry,
                                              onPressed: _load,
                                            ),
                                            ui.TonalButton(
                                              label: texts.details,
                                              onPressed: () =>
                                                  appui.AppDialogs.alert(
                                                    context,
                                                    title:
                                                        texts.operationFailed,
                                                    message: '$_loadError',
                                                  ),
                                            ),
                                          ],
                                        ),
                                      )
                                    : constraints.maxWidth >= 860
                                    ? Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          SizedBox(
                                            width: 236,
                                            child: _navigation(
                                              definitions,
                                              horizontal: false,
                                            ),
                                          ),
                                          const SizedBox(width: 24),
                                          Expanded(child: _editorPane()),
                                        ],
                                      )
                                    : Column(
                                        children: [
                                          _navigation(
                                            definitions,
                                            horizontal: true,
                                          ),
                                          const SizedBox(height: 12),
                                          Expanded(
                                            child: _editorPane(topInset: 0),
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                      ),
                    ),
                  ),
                  if (_generating)
                    Positioned.fill(
                      child: flapp.FileDropOverlay(
                        key: const ValueKey('goldberg-generating-overlay'),
                        message: texts.goldbergGeneratingInfo,
                        description: texts.goldbergGenerationLeavePageWarning,
                        loading: true,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _navigation(
    List<GoldbergSettingsCategoryDefinition> definitions, {
    required bool horizontal,
  }) {
    final matches = _matchingFiles();
    final categories = definitions.where(
      (definition) =>
          matches.any((file) => file.category == definition.category),
    );
    if (horizontal) {
      return SizedBox(
        height: ui.TonalButtonSize.section.button,
        child: flapp.FadeEdge(
          side: flapp.FadeEdgeSide.right,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final definition in categories)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: _categoryChip(definition),
                ),
            ],
          ),
        ),
      );
    }
    return ui.Scrollbar(
      controller: null,
      child: flapp.FadeEdge(
        key: const ValueKey('goldberg-navigation-fade'),
        side: flapp.FadeEdgeSide.both,
        extent: _edgeFadeExtent,
        child: SingleChildScrollView(
          key: const ValueKey('goldberg-navigation-scroll'),
          padding: const EdgeInsets.symmetric(vertical: _edgeFadeExtent),
          child: matches.isEmpty
              ? ui.NullStatus(
                  label: context.l10n.goldbergManagerNoSearchResults,
                  illustration: flapp.AppIllustration.search,
                  scrollable: false,
                )
              : flapp.SidebarNavigationList<GoldbergSettingsCategory>(
                  key: const ValueKey('goldberg-category-navigation'),
                  items: [
                    for (final definition in categories)
                      flapp.SidebarNavigationItem(
                        key: ValueKey(
                          'goldberg-category-${definition.category.name}',
                        ),
                        value: definition.category,
                        label: definition.label,
                        glyph: _categoryGlyph(definition.category),
                        enabled: widget.capabilities.supportsCategory(
                          definition.category,
                        ),
                        disabledTooltip:
                            context.l10n.offlinePatchUnsupportedFeature,
                      ),
                  ],
                  value: _category,
                  onChanged: _selectCategory,
                ),
        ),
      ),
    );
  }

  Widget _categoryChip(GoldbergSettingsCategoryDefinition definition) {
    final enabled = widget.capabilities.supportsCategory(definition.category);
    final chip = ui.Card(
      key: ValueKey('goldberg-category-${definition.category.name}'),
      isSelected: definition.category == _category,
      fillsSelection: true,
      shape: ui.AppShape.full,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      onPressed: enabled ? () => _selectCategory(definition.category) : null,
      child: Text(definition.label),
    );
    return enabled
        ? chip
        : ui.Tooltip(
            message: context.l10n.offlinePatchUnsupportedFeature,
            triggerMode: TooltipTriggerMode.tap,
            child: chip,
          );
  }

  ui.Glyph _categoryGlyph(GoldbergSettingsCategory category) =>
      switch (category) {
        GoldbergSettingsCategory.main => flapp.AppGlyphs.sliders,
        GoldbergSettingsCategory.user => flapp.AppGlyphs.account,
        GoldbergSettingsCategory.app => flapp.AppGlyphs.appsList,
        GoldbergSettingsCategory.overlay => flapp.AppGlyphs.layers,
        GoldbergSettingsCategory.achievements => flapp.AppGlyphs.star,
        GoldbergSettingsCategory.stats => flapp.AppGlyphs.dataUsage,
        GoldbergSettingsCategory.items => flapp.AppGlyphs.resources,
        GoldbergSettingsCategory.mods => flapp.AppGlyphs.puzzle,
        GoldbergSettingsCategory.leaderboards => flapp.AppGlyphs.sort,
        GoldbergSettingsCategory.controller => flapp.AppGlyphs.keyboard,
        GoldbergSettingsCategory.network => flapp.AppGlyphs.wifi,
        GoldbergSettingsCategory.metadata => flapp.AppGlyphs.profiles,
      };

  // Align the toolbar with the sidebar button's surface inside its 2px gap.
  Widget _editorPane({double topInset = ui.appBarContentGap + 2}) {
    final document = _document;
    if (document == null) {
      return ui.NullStatus(
        label: context.l10n.goldbergManagerNoFiles,
        illustration: flapp.AppIllustration.data,
        scrollable: false,
      );
    }
    final files = _categoryFiles();
    final selectedIsVisible = files.any((file) => file.path == document.path);
    if (_query.isNotEmpty && !selectedIsVisible) {
      return ui.NullStatus(
        label: context.l10n.goldbergManagerNoSearchResults,
        illustration: flapp.AppIllustration.search,
        scrollable: false,
      );
    }
    final visualLabel = context.l10n.goldbergManagerVisualMode;
    final textLabel = context.l10n.goldbergManagerTextMode;
    final help = goldbergDocumentHelp(context.l10n, document);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(
            top: topInset,
            end: ui.Scrollbar.gutterOf(context),
          ),
          child: Row(
            children: [
              Expanded(
                child: ui.TonalButtonGroup(
                  key: const ValueKey('goldberg-file-selector'),
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(start: 16),
                        child: Text(
                          help.title,
                          key: const ValueKey('goldberg-current-file'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ui.AppTextStyle.subheadline.of(context),
                        ),
                      ),
                    ),
                    ui.Tooltip(
                      key: const ValueKey('goldberg-document-info'),
                      message:
                          '${help.summary}\n\n${document.path}\n${help.format}',
                      triggerMode: TooltipTriggerMode.tap,
                      preferBelow: false,
                      child: const Padding(
                        padding: EdgeInsets.all(10),
                        child: ui.GlyphIcon(flapp.AppGlyphs.info, size: 18),
                      ),
                    ),
                    ui.PopupAnchor(
                      targetBuilder: (open) => IconButton(
                        key: const ValueKey('goldberg-file-choose'),
                        tooltip: context.l10n.select,
                        onPressed: _inputBlocked ? null : open,
                        icon: const ui.GlyphIcon(
                          flapp.AppGlyphs.picker,
                          size: 20,
                        ),
                      ),
                      popupBuilder: (_) => ui.PopupMenu(
                        items: [
                          for (final file in files)
                            ui.PopupMenuItem(
                              label: goldbergDocumentLabel(
                                context.l10n,
                                file.path,
                              ),
                              subtitle: file.path,
                              checked: file.path == document.path,
                              onPressed: () => _selectFile(file),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                key: const ValueKey('goldberg-format-help'),
                tooltip: context.l10n.goldbergFormatHelpAction,
                onPressed: _inputBlocked
                    ? null
                    : () => _showDocumentHelp(document),
                icon: const ui.GlyphIcon(flapp.AppGlyphs.code, size: 20),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 190,
                child: ui.SegmentedControl<bool>(
                  segments: [(false, visualLabel), (true, textLabel)],
                  value: _textMode,
                  onChanged: (value) {
                    if (value) {
                      _editRawText();
                    } else {
                      _editVisually();
                    }
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: AbsorbPointer(
            absorbing: _inputBlocked,
            child: ui.FadeThroughBox(
              alignment: Alignment.topLeft,
              child: KeyedSubtree(
                key: ValueKey((
                  'goldberg-document',
                  _location,
                  document.path,
                  _textMode,
                )),
                child: _textMode
                    ? Padding(
                        padding: EdgeInsetsDirectional.only(
                          end: ui.Scrollbar.gutterOf(context),
                        ),
                        child: ClipRSuperellipse(
                          key: const ValueKey('goldberg-raw-surface'),
                          borderRadius: ui.AppRadius.xl,
                          child: flapp.FadeEdge(
                            key: const ValueKey('goldberg-editor-fade'),
                            side: flapp.FadeEdgeSide.both,
                            extent: _edgeFadeExtent,
                            child: flapp.CommonCodeEditor(
                              key: ValueKey(('goldberg-raw', document.path)),
                              controller: _rawEditor,
                              readOnly: _inputBlocked,
                              language: switch (document.format) {
                                GoldbergSettingsFormat.ini =>
                                  flapp.CodeEditorLanguage.ini,
                                GoldbergSettingsFormat.json =>
                                  flapp.CodeEditorLanguage.json,
                                GoldbergSettingsFormat.text =>
                                  flapp.CodeEditorLanguage.plainText,
                              },
                              topInset: _edgeFadeExtent,
                            ),
                          ),
                        ),
                      )
                    : KeyedSubtree(
                        key: ValueKey(('goldberg-visual', document.path)),
                        child: _visualEditor(document),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String? _fieldHelp(
    GoldbergSettingsDocument document,
    GoldbergIniField field,
  ) {
    final description = goldbergFieldHelp(context.l10n, document, field);
    final supported = widget.capabilities.supportsField(
      document.path,
      field.section,
      field.key,
    );
    final help = supported
        ? description
        : [
            context.l10n.offlinePatchUnsupportedFeature,
            ?description,
          ].join('\n\n');
    if (help == null) return null;
    return '$help\n\n${context.l10n.goldbergFieldKeyLabel}: '
        '[${field.section}] ${field.key}';
  }

  void _showDocumentHelp(GoldbergSettingsDocument document) {
    final texts = context.l10n;
    final help = goldbergDocumentHelp(texts, document);
    ui.showModalSideSheet<void>(
      context: context,
      builder: (_) => flapp.SideSheetScaffold(
        key: const ValueKey('goldberg-format-help-sheet'),
        title: texts.goldbergFormatHelpTitle,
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
              ui.generateSection(
                title: help.title,
                items: [
                  ui.DecorationListItem(
                    title: Text(help.summary),
                    subtitle: SelectableText(document.path),
                    leading: const ui.GlyphIcon(flapp.AppGlyphs.info, size: 20),
                  ),
                  ui.DecorationListItem(title: SelectableText(help.format)),
                ],
              ),
              if (help.example.isNotEmpty)
                ui.generateSection(
                  title: texts.goldbergExampleTitle,
                  footer: texts.goldbergFormatHelpExampleNote,
                  items: [
                    ui.DecorationListItem(
                      title: SelectableText(
                        help.example,
                        style: ui.AppTextStyle.subheadline
                            .of(context)
                            .copyWith(fontFamily: 'JetBrainsMono'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _visualEditor(GoldbergSettingsDocument document) => ui.Scrollbar(
    controller: null,
    child: flapp.FadeEdge(
      key: const ValueKey('goldberg-editor-fade'),
      side: flapp.FadeEdgeSide.both,
      extent: _edgeFadeExtent,
      child: switch (document.format) {
        GoldbergSettingsFormat.ini => _iniEditor(document),
        GoldbergSettingsFormat.json => _jsonEditor(document),
        GoldbergSettingsFormat.text => _textEditor(document),
      },
    ),
  );

  Widget _iniEditor(GoldbergSettingsDocument document) {
    final texts = context.l10n;
    final fields = GoldbergSettingsSchema.fieldsForDocument(document, texts);
    final values = GoldbergSettingsSchema.valuesForDocument(document, texts);
    final grouped = <String, List<GoldbergIniField>>{};
    for (final field in fields) {
      grouped.putIfAbsent(field.section, () => []).add(field);
    }
    final query = _query.toLowerCase();
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: _edgeFadeExtent),
      children: [
        ui.generateGroup([
          ui.DecorationListItem(
            key: const ValueKey('goldberg-add-ini-entry'),
            title: Text(texts.goldbergManagerAddEntry),
            leading: const ui.GlyphIcon(flapp.AppGlyphs.add),
            onPressed: () => _addIniEntry(document),
          ),
        ]),
        for (final entry in grouped.entries)
          ui.generateSection(
            title: GoldbergSettingsSchema.sectionLabel(texts, entry.key),
            items: [
              for (final field in entry.value)
                if (query.isEmpty ||
                    document.path.toLowerCase().contains(query) ||
                    GoldbergSettingsSchema.sectionLabel(
                      texts,
                      entry.key,
                    ).toLowerCase().contains(query) ||
                    field.label.toLowerCase().contains(query) ||
                    field.key.toLowerCase().contains(query) ||
                    (values[(field.section, field.key)] ?? '')
                        .toLowerCase()
                        .contains(query)) ...[
                  _iniField(
                    document,
                    field,
                    values[(field.section, field.key)] ?? field.defaultValue,
                  ),
                ],
            ],
          ),
      ],
    );
  }

  Widget _iniField(
    GoldbergSettingsDocument document,
    GoldbergIniField field,
    String value,
  ) {
    final supported = widget.capabilities.supportsField(
      document.path,
      field.section,
      field.key,
    );
    final disabledStyle = TextStyle(
      color: context.colorScheme.onSurface.withValues(alpha: .38),
    );
    switch (field.kind) {
      case GoldbergIniFieldKind.boolean:
        final enabled = value == '1';
        return flapp.FormRow(
          key: ValueKey('goldberg-field-${field.identity}'),
          title: field.label,
          titleStyle: supported ? null : disabledStyle,
          help: _fieldHelp(document, field),
          onPressed: supported
              ? () => _setIni(document, field, enabled ? '0' : '1')
              : null,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (document.path == 'configs.main.ini' &&
                  field.section == 'main::general' &&
                  field.key == 'enable_account_avatar')
                SteamAccountSelectorButton(
                  key: const ValueKey('goldberg-select-account-avatar'),
                  accounts: steamAccountOptions(accounts: widget.steamAccounts),
                  selectedId: _selectedAvatarAccountId,
                  title: context.l10n.goldbergChooseAccountAvatar,
                  enabled:
                      supported &&
                      !_inputBlocked &&
                      widget.steamAccounts.isNotEmpty,
                  onSelected: _importAccountAvatar,
                ),
              ui.Switch(
                value: enabled,
                onChanged: supported
                    ? (next) => _setIni(document, field, next ? '1' : '0')
                    : null,
              ),
            ],
          ),
        );
      case GoldbergIniFieldKind.selection:
        final options = field.options;
        return flapp.FormRowSelect<String>(
          key: ValueKey('goldberg-field-${field.identity}'),
          title: field.label,
          help: _fieldHelp(document, field),
          enabled: supported,
          value: options.contains(value) ? value : null,
          options: [(null, ''), for (final option in options) (option, option)],
          menuItems:
              document.path == 'configs.user.ini' &&
                  field.section == 'user::general' &&
                  field.key == 'language'
              ? [
                  if (options.contains(widget.preferredLanguage))
                    ui.PopupMenuItem(
                      glyph: flapp.AppGlyphs.language,
                      label:
                          context.l10n.goldbergManagerUseConfiguredToolLanguage,
                      subtitle: widget.preferredLanguage,
                      onPressed: () =>
                          _setIni(document, field, widget.preferredLanguage!),
                    ),
                  if (options.contains(widget.steamLanguage))
                    ui.PopupMenuItem(
                      glyph: flapp.AppGlyphs.language,
                      label: context.l10n.goldbergManagerUseGameLanguage,
                      subtitle: widget.steamLanguage,
                      onPressed: () =>
                          _setIni(document, field, widget.steamLanguage!),
                    ),
                ]
              : const [],
          onChanged: (next) {
            if (next != null) _setIni(document, field, next);
          },
        );
      case GoldbergIniFieldKind.number:
      case GoldbergIniFieldKind.text:
      case GoldbergIniFieldKind.path:
      case GoldbergIniFieldKind.list:
        final accountPicker =
            document.path == 'configs.user.ini' &&
            field.section == 'user::general' &&
            (field.key == 'account_name' || field.key == 'account_steamid') &&
            widget.steamAccounts.isNotEmpty;
        final ticketPicker =
            document.path == 'configs.user.ini' &&
            field.section == 'user::general' &&
            field.key == 'ticket';
        return flapp.FormRow(
          key: ValueKey('goldberg-field-${field.identity}'),
          title: field.label,
          titleStyle: supported ? null : disabledStyle,
          help: _fieldHelp(document, field),
          trailing: SizedBox(
            width: 300,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Expanded(
                  child: _GoldbergValueField(
                    key: ValueKey('goldberg-value-${field.identity}'),
                    value: value,
                    enabled: supported,
                    keyboardType: field.kind == GoldbergIniFieldKind.number
                        ? const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          )
                        : TextInputType.text,
                    onChanged: (next) => _setIni(document, field, next),
                  ),
                ),
                if (accountPicker)
                  IconButton(
                    key: ValueKey('goldberg-select-local-account-${field.key}'),
                    tooltip: context.l10n.goldbergManagerSelectLocalAccount,
                    onPressed: supported
                        ? () => _selectLocalAccount(document)
                        : null,
                    icon: const ui.GlyphIcon(flapp.AppGlyphs.account, size: 20),
                  ),
                if (ticketPicker)
                  IconButton(
                    key: const ValueKey('goldberg-get-ticket'),
                    tooltip: context.l10n.goldbergGetTicket,
                    onPressed: supported
                        ? () => _selectTicket(document, field)
                        : null,
                    icon: const ui.GlyphIcon(flapp.AppGlyphs.key, size: 20),
                  ),
                if (field.dynamic)
                  IconButton(
                    tooltip: context.l10n.delete,
                    onPressed: supported
                        ? () => _deleteIniEntry(document, field)
                        : null,
                    icon: const ui.GlyphIcon(flapp.AppGlyphs.delete, size: 18),
                  ),
              ],
            ),
          ),
        );
    }
  }

  void _setIni(
    GoldbergSettingsDocument document,
    GoldbergIniField field,
    String value,
  ) {
    try {
      final raw = updatePatchIniEntries(document.rawText, [
        PatchIniEntry(section: field.section, key: field.key, value: value),
      ]);
      _updateDocument(raw);
    } on FormatException catch (error) {
      appui.showAppError(context, error);
    }
  }

  Future<void> _addIniEntry(GoldbergSettingsDocument document) async {
    final entry = await ui.showFormSheet<PatchIniEntry>(
      context: context,
      builder: (_) => _GoldbergIniEntryForm(
        document: document,
        capabilities: widget.capabilities,
      ),
    );
    if (entry == null || !mounted) return;
    _updateDocument(updatePatchIniEntries(document.rawText, [entry]));
  }

  void _deleteIniEntry(
    GoldbergSettingsDocument document,
    GoldbergIniField field,
  ) {
    var section = '';
    final lines = document.rawText.split(RegExp(r'(?<=\n)'));
    _updateDocument(
      lines.where((line) {
        final clean = line.trim();
        if (clean.startsWith('[') && clean.endsWith(']')) {
          section = clean.substring(1, clean.length - 1);
        }
        if (section != field.section ||
            clean.startsWith('#') ||
            clean.startsWith(';')) {
          return true;
        }
        final equals = clean.indexOf('=');
        return equals < 0 || clean.substring(0, equals).trim() != field.key;
      }).join(),
    );
  }

  Future<void> _selectLocalAccount(GoldbergSettingsDocument document) async {
    final options = steamAccountOptions(accounts: widget.steamAccounts);
    final currentSteamId = GoldbergSettingsSchema.valuesForDocument(
      document,
      context.l10n,
    )[('user::general', 'account_steamid')];
    final selected = widget.steamAccounts
        .where((account) => account.steamId == currentSteamId)
        .firstOrNull;
    final selectedId = await showSteamAccountPicker(
      context,
      accounts: options,
      selectedId: selected?.accountId,
      title: context.l10n.goldbergManagerSelectLocalAccount,
    );
    if (selectedId == null || !mounted) return;
    final account = widget.steamAccounts
        .where((item) => item.accountId == selectedId)
        .first;
    final raw = GoldbergSettingsSchema.setValue(
      document.rawText,
      document.path,
      'user::general',
      'account_name',
      account.personaName.isEmpty ? account.accountName : account.personaName,
      context.l10n,
    );
    final updated = GoldbergSettingsSchema.setValue(
      raw,
      document.path,
      'user::general',
      'account_steamid',
      account.steamId,
      context.l10n,
    );
    _updateDocument(updated);
  }

  Future<void> _selectTicket(
    GoldbergSettingsDocument document,
    GoldbergIniField field,
  ) async {
    final configuredAppId = _profile!['steam_appid.txt'].rawText.trim();
    final appId = configuredAppId.isEmpty
        ? widget.gameAppId
        : int.tryParse(configuredAppId);
    if (appId == null || appId <= 0 || appId > 0xffffffff) {
      appui.showAppError(
        context,
        context.l10n.offlinePatchInvalidConfiguration,
      );
      return;
    }
    final location = _location;
    final bytes = await ui.showModalSideSheet<Uint8List>(
      context: context,
      builder: (_) =>
          GoldbergTicketSheet(appId: appId, registry: widget.ticketRegistry),
    );
    if (bytes == null || !mounted || _location != location) return;
    final current = _profile!.files[document.path]!;
    _setIni(current, field, base64Encode(bytes));
  }

  String? get _selectedAvatarAccountId {
    if (_avatarAccountId != null) return _avatarAccountId;
    final user = _profile!['configs.user.ini'];
    final steamId = user.iniEntries
        .where(
          (entry) =>
              entry.section == 'user::general' &&
              entry.key == 'account_steamid',
        )
        .firstOrNull
        ?.value;
    if (steamId != null && steamId.isNotEmpty) {
      return widget.steamAccounts
          .where((account) => account.steamId == steamId)
          .firstOrNull
          ?.accountId;
    }
    return widget.steamAccounts
            .where((account) => account.mostRecent)
            .firstOrNull
            ?.accountId ??
        (widget.steamAccounts.length == 1
            ? widget.steamAccounts.single.accountId
            : null);
  }

  Future<void> _importAccountAvatar(String accountId) async {
    if (_inputBlocked) return;
    final account = widget.steamAccounts.firstWhere(
      (account) => account.accountId == accountId,
    );
    final path = account.avatarPath;
    if (path == null) {
      appui.showAppError(context, context.l10n.goldbergAvatarUnavailable);
      return;
    }
    setState(() => _loadingAvatar = true);
    try {
      final avatar = await GoldbergAccountAvatar.fromFile(path);
      if (!mounted) return;
      final staged = widget.service.stageAccountAvatar(_profile!, avatar);
      setState(() {
        _profile = staged;
        _avatarAccountId = accountId;
      });
    } on GoldbergAccountAvatarException {
      if (mounted) {
        appui.showAppError(context, context.l10n.goldbergAvatarInvalidImage);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _loadingAvatar = false);
    }
  }

  Widget _jsonEditor(GoldbergSettingsDocument document) {
    try {
      final value = GoldbergSettingsSchema.decodeJsonForPath(
        document.path,
        document.rawText,
      );
      return ListView(
        padding: const EdgeInsets.symmetric(vertical: _edgeFadeExtent),
        children: [
          flapp.CommonJsonEditor(
            value: value,
            title: context.l10n.goldbergManagerEntries,
            fieldLabelBuilder: context.l10n.goldbergConfigField,
            onChanged: (value) =>
                _updateDocument(GoldbergSettingsSchema.encodeJson(value)),
          ),
        ],
      );
    } on FormatException catch (error) {
      return _invalidVisual(error.message);
    }
  }

  Widget _textEditor(GoldbergSettingsDocument document) {
    if (document.path == 'steam_appid.txt') {
      return _steamAppIdEditor(document);
    }
    return GoldbergTextEditor(document: document, onChanged: _updateDocument);
  }

  Widget _steamAppIdEditor(GoldbergSettingsDocument document) => ListView(
    padding: const EdgeInsets.symmetric(vertical: _edgeFadeExtent),
    children: [
      ui.generateSection(
        title: context.l10n.offlinePatchAppId,
        items: [
          flapp.FormRow(
            title: context.l10n.offlinePatchAppId,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 220,
                  child: _GoldbergAppIdField(
                    value: document.rawText.trim(),
                    onChanged: (value) => _updateDocument(value),
                    onFill: widget.gameAppId == null
                        ? null
                        : () => _updateDocument('${widget.gameAppId}\n'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ],
  );

  Widget _invalidVisual(String message) => ui.NullStatus(
    label: context.l10n.goldbergManagerInvalidText,
    description: message,
    illustration: flapp.AppIllustration.error,
    scrollable: false,
  );
}

class _GoldbergValueField extends StatefulWidget {
  const _GoldbergValueField({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.keyboardType,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final bool enabled;
  final TextInputType? keyboardType;

  @override
  State<_GoldbergValueField> createState() => _GoldbergValueFieldState();
}

class _GoldbergValueFieldState extends State<_GoldbergValueField> {
  late final _controller = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(covariant _GoldbergValueField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller.text != widget.value) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => flapp.FormRowTextField(
    controller: _controller,
    enabled: widget.enabled,
    keyboardType: widget.keyboardType,
    onChanged: widget.onChanged,
  );
}

class _GoldbergIniEntryForm extends StatefulWidget {
  const _GoldbergIniEntryForm({
    required this.document,
    required this.capabilities,
  });

  final GoldbergSettingsDocument document;
  final GoldbergCapabilities capabilities;

  @override
  State<_GoldbergIniEntryForm> createState() => _GoldbergIniEntryFormState();
}

class _GoldbergIniEntryFormState extends State<_GoldbergIniEntryForm> {
  final _section = TextEditingController();
  final _key = TextEditingController();
  final _value = TextEditingController();

  @override
  void dispose() {
    _section.dispose();
    _key.dispose();
    _value.dispose();
    super.dispose();
  }

  void _save() {
    final entry = PatchIniEntry(
      section: _section.text.trim(),
      key: _key.text.trim(),
      value: _value.text,
    );
    if (entry.key.isEmpty) {
      appui.showAppError(context, context.l10n.goldbergManagerKeyRequired);
      return;
    }
    if (!widget.capabilities.supportsField(
      widget.document.path,
      entry.section,
      entry.key,
    )) {
      appui.showAppError(context, context.l10n.offlinePatchUnsupportedFeature);
      return;
    }
    if (widget.document.iniEntries.any(
      (existing) =>
          existing.section == entry.section && existing.key == entry.key,
    )) {
      appui.showAppError(context, context.l10n.jsonEditorDuplicateKey);
      return;
    }
    try {
      final text = updatePatchIniEntries(widget.document.rawText, [entry]);
      GoldbergSettingsSchema.validateRaw(
        widget.document.path,
        text,
        context.l10n,
      );
      Navigator.pop(context, entry);
    } on FormatException catch (error) {
      appui.showAppError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.l10n;
    final sections = GoldbergSettingsSchema.sectionNamesForPath(
      widget.document.path,
      texts,
    );
    return flapp.FormPage(
      title: texts.goldbergManagerAddEntry,
      onSave: _save,
      children: [
        ui.generateSection(
          items: [
            flapp.FormRow(
              title: texts.goldbergManagerSection,
              trailing: SizedBox(
                width: 300,
                child: Row(
                  children: [
                    Expanded(
                      child: flapp.FormRowTextField(controller: _section),
                    ),
                    if (sections.isNotEmpty)
                      ui.PopupAnchor(
                        targetBuilder: (open) => IconButton(
                          tooltip: texts.select,
                          onPressed: open,
                          icon: const ui.GlyphIcon(
                            flapp.AppGlyphs.picker,
                            size: 20,
                          ),
                        ),
                        popupBuilder: (_) => ui.PopupMenu(
                          items: [
                            for (final section in sections)
                              ui.PopupMenuItem(
                                label: GoldbergSettingsSchema.sectionLabel(
                                  texts,
                                  section,
                                ),
                                onPressed: () =>
                                    setState(() => _section.text = section),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            flapp.FormRow(
              title: texts.goldbergManagerKey,
              trailing: SizedBox(
                width: 300,
                child: flapp.FormRowTextField(controller: _key),
              ),
            ),
            flapp.FormRow(
              title: texts.goldbergManagerValue,
              trailing: SizedBox(
                width: 300,
                child: flapp.FormRowTextField(controller: _value),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _GoldbergAppIdField extends StatefulWidget {
  const _GoldbergAppIdField({
    required this.value,
    required this.onChanged,
    required this.onFill,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final VoidCallback? onFill;

  @override
  State<_GoldbergAppIdField> createState() => _GoldbergAppIdFieldState();
}

class _GoldbergAppIdFieldState extends State<_GoldbergAppIdField> {
  late final _controller = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(covariant _GoldbergAppIdField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Expanded(
        child: flapp.FormRowTextField(
          key: const ValueKey('goldberg-app-id-value'),
          controller: _controller,
          keyboardType: TextInputType.number,
          onChanged: widget.onChanged,
        ),
      ),
      IconButton(
        key: const ValueKey('goldberg-fill-current-app-id'),
        tooltip: context.l10n.goldbergManagerFillCurrentAppId,
        onPressed: widget.onFill,
        icon: const ui.GlyphIcon(flapp.AppGlyphs.addCircle, size: 20),
      ),
    ],
  );
}
