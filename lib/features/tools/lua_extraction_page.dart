import 'dart:async';

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;

import '../../app/feedback.dart' as appui;
import '../../app/task_panel.dart';
import '../../core/game_entry.dart';
import '../../l10n/localization.dart';
import '../library/local_game_picker.dart';
import 'lua_extraction_history_sheet.dart';
import 'lua_extraction_service.dart';
import 'steam_login_sheet.dart';

class LuaExtractionPage extends StatefulWidget {
  const LuaExtractionPage({super.key, required this.service, this.game});
  final LuaExtractionService service;
  final GameEntry? game;
  @override
  State<LuaExtractionPage> createState() => _LuaExtractionPageState();
}

class _LuaExtractionPageState extends State<LuaExtractionPage> {
  late final _appIds = TextEditingController(
    text: widget.game?.appId.toString() ?? '',
  );
  String? _accountName;
  bool _loadingAccounts = true;
  bool _loginOpen = false;
  bool _includeDlc = true;
  bool _downloadManifests = true;
  bool _pinManifests = false;
  bool _copyAchievements = true;

  @override
  void initState() {
    super.initState();
    unawaited(_refreshAccounts());
  }

  @override
  void dispose() {
    _appIds.dispose();
    super.dispose();
  }

  Future<void> _refreshAccounts() async {
    try {
      await widget.service.refreshAccounts();
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _loadingAccounts = false);
    }
  }

  Future<void> _login() async {
    if (_loginOpen) return;
    setState(() => _loginOpen = true);
    try {
      final name = await showExtractionSteamLogin(
        context,
        widget.service,
        accountName: _accountName,
      );
      if (!mounted || name == null) return;
      setState(() => _accountName = name);
      await _refreshAccounts();
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _loginOpen = false);
    }
  }

  void _extract() {
    final texts = context.l10n;
    final List<int> appIds;
    try {
      appIds = parseLuaExtractionAppIds(_appIds.text);
    } on FormatException {
      appui.showAppError(context, FormatException(texts.enterAValidAppid));
      return;
    }
    try {
      final count = widget.service.submit(
        appIds,
        accountName: _accountName,
        options: LuaExtractionOptions(
          includeDlc: _includeDlc,
          downloadManifests: _downloadManifests,
          pinManifests: _pinManifests,
          copyAchievements: _copyAchievements,
        ),
      );
      _appIds.clear();
      appui.showAppFeedback(
        context,
        texts.luaExtractionQueued(count),
        level: flapp.MessageLevel.success,
        actionState: flapp.MessageActionState(
          actionText: texts.tasks,
          action: () => showTaskPanel(
            context: context,
            tasks: widget.service.tasks,
            sidebar: widget.service.settings.taskPanelStyle == 'sidebar',
          ),
        ),
      );
    } catch (error) {
      appui.showAppError(context, error);
    }
  }

  void _pickGame(GameEntry game) {
    final input = _appIds.text.trim();
    final ids = {
      if (input.isNotEmpty) ...input.split(RegExp(r'[\s,，;；]+')),
      '${game.appId}',
    };
    final text = ids.join(', ');
    _appIds.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  Widget _accountPicker(
    AppLocalizations texts,
    String? current,
    Map<String, String> accounts,
  ) => ui.PopupAnchor(
    targetBuilder: (open) => ui.Tooltip(
      message: texts.luaExtractionAccountHint,
      child: ui.TonalButton(
        key: const ValueKey('lua-extraction-account'),
        size: ui.TonalButtonSize.compact,
        glyph: flapp.AppGlyphs.account,
        label: _accountName == null
            ? current == null
                  ? texts.currentSteamAccount
                  : texts.luaExtractionDefaultAccount(current)
            : accounts[_accountName] ?? _accountName!,
        onPressed: open,
      ),
    ),
    popupBuilder: (_) => ui.PopupMenu(
      items: [
        ui.PopupMenuItem(
          label: current == null
              ? texts.currentSteamAccount
              : texts.luaExtractionDefaultAccount(current),
          checked: _accountName == null,
          onPressed: () => setState(() => _accountName = null),
        ),
        for (final entry in accounts.entries)
          ui.PopupMenuItem(
            label: entry.value,
            checked: entry.key == _accountName,
            onPressed: () => setState(() => _accountName = entry.key),
          ),
        ui.PopupMenuItem(
          label: texts.signInToSteam,
          glyph: flapp.AppGlyphs.account,
          onPressed: _loginOpen ? null : _login,
        ),
      ],
    ),
  );

  Widget _targets() => ValueListenableBuilder<TextEditingValue>(
    valueListenable: _appIds,
    builder: (context, value, _) {
      final ids = value.text
          .split(RegExp(r'[\s,，;；]+'))
          .map(int.tryParse)
          .whereType<int>()
          .where((id) => id > 0 && id <= 0xffffffff)
          .toSet();
      final games =
          LocalGameCatalog.maybeOf(context)?.games ?? const <GameEntry>[];
      return ids.isEmpty
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final id in ids)
                    ui.Chip(
                      key: ValueKey('lua-extraction-target-$id'),
                      label:
                          games
                              .where((game) => game.appId == id)
                              .firstOrNull
                              ?.name ??
                          'AppID $id',
                      onDeleted: () {
                        final text = value.text
                            .split(RegExp(r'[\s,，;；]+'))
                            .where(
                              (part) =>
                                  part.isNotEmpty && int.tryParse(part) != id,
                            )
                            .join(', ');
                        _appIds.value = TextEditingValue(
                          text: text,
                          selection: TextSelection.collapsed(
                            offset: text.length,
                          ),
                        );
                      },
                    ),
                ],
              ),
            );
    },
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.service,
    builder: (context, _) {
      final texts = context.l10n;
      final current = widget.service.currentAccountName;
      final accounts = {
        for (final account in widget.service.accounts)
          account.accountName: account.personaName.isEmpty
              ? account.accountName
              : '${account.personaName} · ${account.accountName}',
      };
      for (final name in widget.service.savedAccountNames) {
        accounts.putIfAbsent(name, () => name);
      }
      return flapp.AppScaffold(
        title: texts.luaExtraction,
        isLoading: _loadingAccounts,
        actions: [
          ui.IconButton(
            key: const ValueKey('lua-extraction-history'),
            tooltip: texts.luaExtractionHistory,
            icon: const ui.GlyphIcon(flapp.AppGlyphs.clock),
            onPressed: () => showLuaExtractionHistory(context, widget.service),
          ),
        ],
        body: ui.Scrollbar(
          controller: null,
          child: ListView(
            padding: ui.Scrollbar.pageContentPadding(
              context,
              top: flapp.pageContentTopInset,
              bottom: 28 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              flapp.CommonNotice(
                message: texts.realOwnershipRequiredNotice,
                level: flapp.MessageLevel.warning,
              ),
              const SizedBox(height: 16),
              ui.Card(
                inert: true,
                shape: ui.AppShape.xl,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _accountPicker(texts, current, accounts),
                        LocalGamePickerButton(onSelected: _pickGame),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ui.TextField(
                      key: const ValueKey('lua-extraction-app-ids'),
                      controller: _appIds,
                      minLines: 2,
                      maxLines: 4,
                      keyboardType: TextInputType.multiline,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: ui.InputDecoration(
                        hintText: texts.luaExtractionAppIdsHint,
                        filled: true,
                        border: ui.AppShape.input,
                      ),
                    ),
                    _targets(),
                    const SizedBox(height: 12),
                    Text(
                      texts.luaExtractionBatchHint,
                      style: ui.AppTextStyle.caption1
                          .of(context)
                          .copyWith(
                            color: context.colorScheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      texts.extractionOptions,
                      style: ui.AppTextStyle.subheadline.of(
                        context,
                        emphasized: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ui.Chip(
                          label: texts.includeAccessibleDlc,
                          selected: _includeDlc,
                          onPressed: () =>
                              setState(() => _includeDlc = !_includeDlc),
                        ),
                        ui.Chip(
                          label: texts.downloadManifestFiles,
                          selected: _downloadManifests,
                          onPressed: () => setState(
                            () => _downloadManifests = !_downloadManifests,
                          ),
                        ),
                        ui.Chip(
                          label: texts.pinCurrentPublicManifestVersions,
                          selected: _pinManifests,
                          onPressed: () =>
                              setState(() => _pinManifests = !_pinManifests),
                        ),
                        ui.Tooltip(
                          message: texts.copyAchievementsHint,
                          child: ui.Chip(
                            label: texts.copyAchievements,
                            selected: _copyAchievements,
                            onPressed: () => setState(
                              () => _copyAchievements = !_copyAchievements,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ui.TonalButton(
                        key: const ValueKey('lua-extraction-submit'),
                        glyph: flapp.AppGlyphs.export,
                        label: texts.extractLua,
                        onPressed: _loadingAccounts ? null : _extract,
                      ),
                    ),
                  ],
                ),
              ),
              ui.ListFooter(text: texts.luaExtractionManagedOutput, last: true),
            ],
          ),
        ),
      );
    },
  );
}
