import 'dart:async';
import 'dart:math' as math;

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../app/feedback.dart' as appui;
import '../../app/presentation/dialogs.dart' as appui;
import '../../l10n/localization.dart';
import '../library/library_service.dart';
import 'steam_avatar.dart';

class SteamAccountManagerPage extends StatefulWidget {
  const SteamAccountManagerPage({super.key, required this.library});

  final LibraryService library;

  @override
  State<SteamAccountManagerPage> createState() =>
      _SteamAccountManagerPageState();
}

class _SteamAccountManagerPageState extends State<SteamAccountManagerPage> {
  static const _cardInset = 10.0;
  static const _cardGap = 12.0;
  static const _maximumCardWidth = 164.0;

  final _scrollController = ScrollController();
  late final _search = flapp.AppBarSearchState(
    onSearch: (value) => setState(() => _query = value),
  );
  var _query = '';
  var _grid = true;
  var _busy = false;
  var _started = false;
  late bool _initialLoading;

  @override
  void initState() {
    super.initState();
    _initialLoading = widget.library.accounts.isEmpty;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(_refresh(showSuccess: false));
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _run(
    String title,
    Future<void> Function() action, {
    bool showSuccess = true,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted && showSuccess) appui.showAppSuccess(context, title);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _initialLoading = false;
        });
      }
    }
  }

  Future<void> _switch(
    SteamLocalAccount account, {
    bool offline = false,
  }) async {
    if (_busy) return;
    final texts = context.l10n;
    final title = offline ? texts.launchSteamOffline : texts.launchSteamOnline;
    final confirmed = await appui.AppDialogs.confirm(
      context,
      title: title,
      message: texts.steamWillRestartToSwitchAccount,
    );
    if (!mounted || confirmed != true) return;
    await _run(
      title,
      () => widget.library.switchAccount(account.accountName, offline: offline),
    );
  }

  Future<void> _add() async {
    final texts = context.l10n;
    final confirmed = await appui.AppDialogs.confirm(
      context,
      title: texts.addSteamAccount,
      message: texts.steamWillOpenItsOwnLogin,
    );
    if (!mounted || confirmed != true) return;
    await _run(texts.addSteamAccount, widget.library.openSteamLogin);
  }

  Future<void> _refresh({bool showSuccess = true}) => _run(
    context.l10n.refresh,
    widget.library.refreshAccounts,
    showSuccess: showSuccess,
  );

  Future<void> _remove(SteamLocalAccount account) async {
    final texts = context.l10n;
    final confirmed = await appui.AppDialogs.confirm(
      context,
      title: texts.removeSteamAccount,
      message: texts.removeSteamAccountConfirm(_displayName(account)),
      confirmText: texts.remove,
      destructive: true,
    );
    if (!mounted || confirmed != true) return;
    await _run(
      texts.steamAccountRemoved,
      () => widget.library.removeAccount(account),
    );
  }

  Future<void> _copyId(String value) => _run(
    context.l10n.steamAccountIdCopied,
    () => Clipboard.setData(ClipboardData(text: value)),
  );

  String _displayName(SteamLocalAccount account) =>
      account.personaName.isEmpty ? account.accountName : account.personaName;

  bool _matches(SteamLocalAccount account) {
    final query = _query.trim().toLowerCase();
    return query.isEmpty ||
        [
          account.personaName,
          account.accountName,
          account.steamId,
          account.accountId,
        ].any((value) => value.toLowerCase().contains(query));
  }

  List<ui.PopupMenuItem> _accountMenu(SteamLocalAccount account) {
    final texts = context.l10n;
    return [
      ui.PopupMenuItem(
        label: texts.launchSteamOnline,
        glyph: flapp.AppGlyphs.wifi,
        onPressed: () => unawaited(_switch(account)),
      ),
      ui.PopupMenuItem(
        label: texts.launchSteamOffline,
        glyph: flapp.AppGlyphs.wifiOff,
        onPressed: () => unawaited(_switch(account, offline: true)),
      ),
      ui.PopupMenuItem(
        label: texts.openSteamAccountUserdata,
        glyph: flapp.AppGlyphs.resources,
        section: const ui.PopupMenuSection(),
        onPressed: () => unawaited(
          _run(
            texts.openSteamAccountUserdata,
            () => widget.library.openAccountUserdata(account),
            showSuccess: false,
          ),
        ),
      ),
      ui.PopupMenuItem(
        label: texts.copySteamId64,
        glyph: flapp.AppGlyphs.copy,
        onPressed: () => unawaited(_copyId(account.steamId)),
      ),
      ui.PopupMenuItem(
        label: texts.copySteamId3,
        glyph: flapp.AppGlyphs.copy,
        onPressed: () => unawaited(_copyId(account.accountId)),
      ),
      ui.PopupMenuItem(
        label: texts.removeSteamAccount,
        glyph: flapp.AppGlyphs.delete,
        section: const ui.PopupMenuSection(),
        danger: true,
        onPressed: () => unawaited(_remove(account)),
      ),
    ];
  }

  Widget _accountRegion(SteamLocalAccount account, Widget child) =>
      ui.ContextMenuRegion(
        key: ValueKey('steam-account-${account.steamId}'),
        menuBuilder: _busy ? null : (_) => _accountMenu(account),
        child: child,
      );

  Widget _accountCard(SteamLocalAccount account, double avatarSize) {
    final texts = context.l10n;
    final colors = ui.Theme.of(context).colorScheme;
    return _accountRegion(
      account,
      ui.Card(
        shape: ui.AppShape.md,
        padding: EdgeInsets.zero,
        isSelected: account.mostRecent,
        inert: _busy,
        onPressed: _busy ? null : () => unawaited(_switch(account)),
        child: Padding(
          padding: const EdgeInsets.all(_cardInset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SteamAvatar(
                path: widget.library.avatarPath(account),
                size: avatarSize,
                shape: ui.AppShape.all(ui.AppCorner.md - _cardInset),
              ),
              const SizedBox(height: 8),
              Text(
                _displayName(account),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ui.AppTextStyle.subheadline
                    .of(context, emphasized: true)
                    .copyWith(color: colors.onSurface),
              ),
              const SizedBox(height: 2),
              Text(
                account.accountName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ui.AppTextStyle.footnote.of(context),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      account.accountId,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ui.AppTextStyle.footnote.of(context),
                    ),
                  ),
                  if (account.mostRecent)
                    ui.Tooltip(
                      message: texts.currentSteamAccount,
                      child: const ui.SelectionBadge(size: 18, tonal: true),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _accountRow(SteamLocalAccount account) => _accountRegion(
    account,
    ui.DecorationListItem(
      leading: SteamAvatar(path: widget.library.avatarPath(account), size: 42),
      title: Text(
        _displayName(account),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${account.accountName}\n${account.accountId}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      isSelected: account.mostRecent,
      onPressed: _busy ? null : () => unawaited(_switch(account)),
      trailing: account.mostRecent
          ? ui.Tooltip(
              message: context.l10n.currentSteamAccount,
              child: const ui.SelectionCheck(),
            )
          : null,
    ),
  );

  Widget _accountList(List<SteamLocalAccount> accounts) => ui.Scrollbar(
    controller: _scrollController,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final padding = ui.Scrollbar.pageContentPadding(
          context,
          top: flapp.pageContentTopInset,
          bottom: 28 + MediaQuery.paddingOf(context).bottom,
        );
        final width = constraints.maxWidth - padding.horizontal;
        final columns = math.max(
          1,
          ((width + _cardGap) / (_maximumCardWidth + _cardGap)).ceil(),
        );
        final cardWidth = (width - (columns - 1) * _cardGap) / columns;
        const cardPadding = EdgeInsets.all(_cardInset);
        final avatarSize = cardWidth - cardPadding.horizontal;
        final textScaler = MediaQuery.textScalerOf(context);
        double lineHeight(ui.AppTextStyle style) =>
            style.leading * textScaler.scale(style.size) / style.size;
        final detailHeight = lineHeight(ui.AppTextStyle.footnote);
        final cardHeight =
            avatarSize +
            cardPadding.vertical +
            12 +
            lineHeight(ui.AppTextStyle.subheadline) +
            detailHeight +
            math.max(detailHeight, 18);
        return CustomScrollView(
          key: ValueKey(_grid),
          controller: _scrollController,
          slivers: [
            SliverPadding(
              padding: padding,
              sliver: _grid
                  ? SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: _cardGap,
                        mainAxisSpacing: _cardGap,
                        mainAxisExtent: cardHeight,
                      ),
                      itemCount: accounts.length,
                      itemBuilder: (_, index) =>
                          _accountCard(accounts[index], avatarSize),
                    )
                  : ui.generateSliverSection(
                      title: context.l10n.steamAccounts,
                      items: accounts,
                      itemBuilder: _accountRow,
                      atTop: true,
                      last: true,
                    ),
            ),
          ],
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final texts = context.l10n;
    return ListenableBuilder(
      listenable: widget.library,
      builder: (context, _) {
        final accounts = widget.library.accounts.where(_matches).toList();
        return flapp.AppScaffold(
          title: texts.accountManagement,
          isLoading: _busy,
          searchState: _search,
          searchHint: texts.searchSteamAccounts,
          actionGroupBuilder: (actions) =>
              flapp.ActionButtonGroup(children: actions),
          actions: [
            ui.IconButton(
              key: const ValueKey('steam-account-view-toggle'),
              tooltip: _grid ? texts.listView : texts.gridView,
              onPressed: () => setState(() => _grid = !_grid),
              icon: ui.GlyphIcon(
                _grid ? flapp.AppGlyphs.appsList : flapp.AppGlyphs.dashboard,
              ),
            ),
            ui.IconButton(
              tooltip: texts.refresh,
              onPressed: _busy ? null : _refresh,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.refresh),
            ),
            ui.IconButton(
              tooltip: texts.addSteamAccount,
              onPressed: _busy ? null : _add,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.add),
            ),
          ],
          body: ui.NullStatusSwitcher(
            isLoading: _initialLoading,
            isEmpty: accounts.isEmpty,
            isSearching: _query.trim().isNotEmpty,
            nullStatus: ui.NullStatus(
              label: texts.noSteamAccounts,
              description: texts.noSteamAccountsDescription,
              illustration: flapp.AppIllustration.steam,
              action: ui.TonalButton(
                glyph: flapp.AppGlyphs.add,
                label: texts.addSteamAccount,
                onPressed: _busy ? null : _add,
              ),
            ),
            searchStatus: ui.NullStatus(
              label: texts.noSearchResults,
              illustration: flapp.AppIllustration.search,
            ),
            child: _accountList(accounts),
          ),
        );
      },
    );
  }
}
