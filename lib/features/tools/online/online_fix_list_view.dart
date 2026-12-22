import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/dialogs.dart' as appui;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'online_services.dart';
import 'online_widgets.dart';

/// Shared source list for the patch browser; the parent owns page chrome.
class OnlineFixListView extends StatefulWidget {
  const OnlineFixListView({
    super.key,
    required this.loadPage,
    required this.onOpenDetails,
    required this.title,
    this.query = '',
    this.refreshToken = 0,
  });

  final Future<OnlineFixFeedPage> Function(String query, int page) loadPage;
  final Future<void> Function(OnlineFixEntry entry) onOpenDetails;
  final String title;
  final String query;
  final int refreshToken;

  @override
  State<OnlineFixListView> createState() => _OnlineFixListViewState();
}

class _OnlineFixListViewState extends State<OnlineFixListView> {
  final _scroll = ScrollController();
  List<OnlineFixEntry> _entries = [];
  bool _busy = false;
  int _feedPage = 0;
  int _feedPages = 1;
  int _generation = 0;
  Object? _error;
  bool _errorWasAppend = false;

  bool get _searched => widget.query.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_handleScroll);
    unawaited(_load());
  }

  @override
  void didUpdateWidget(OnlineFixListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query ||
        oldWidget.refreshToken != widget.refreshToken) {
      if (oldWidget.query != widget.query) {
        _entries = [];
        _feedPage = 0;
        _feedPages = 1;
      }
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool append = false, int? page}) async {
    final generation = append ? _generation : ++_generation;
    final query = widget.query.trim();
    setState(() {
      _busy = true;
      _error = null;
      _errorWasAppend = false;
    });
    try {
      final result = await widget.loadPage(
        query,
        page ?? (append ? _feedPage + 2 : 1),
      );
      if (!mounted || generation != _generation) return;
      final seen = _entries.map((entry) => entry.url).toSet();
      setState(() {
        _entries = append
            ? [
                ..._entries,
                ...result.entries.where((entry) => seen.add(entry.url)),
              ]
            : result.entries;
        _feedPage = result.page - 1;
        _feedPages = result.pages;
      });
      if (!append && _scroll.hasClients) _scroll.jumpTo(0);
    } catch (error) {
      if (mounted && generation == _generation) {
        setState(() {
          _error = error;
          _errorWasAppend = append;
        });
        if (_entries.isNotEmpty) {
          appui.showAppFeedback(
            context,
            context.l10n.operationFailed,
            level: flapp.MessageLevel.error,
            actionState: flapp.MessageActionState(
              actionText: context.l10n.retry,
              action: () {
                if (mounted) unawaited(_retry());
              },
            ),
          );
        }
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _busy = false);
        _scheduleAutoLoad();
      }
    }
  }

  void _handleScroll() {
    if (_scroll.hasClients && _scroll.position.extentAfter <= 360) {
      unawaited(_loadMore());
    }
  }

  Future<void> _loadMore() async {
    if (_busy || _error != null || _feedPage + 1 >= _feedPages) {
      return;
    }
    await _load(append: true);
  }

  Future<void> _retry() => _load(append: _errorWasAppend);

  Future<void> _showErrorDetails(Object error) => appui.AppDialogs.alert(
    context,
    title: context.l10n.operationFailed,
    message: '$error',
  );

  Widget _errorActions(Object error) => ui.TonalButtonGroup(
    size: ui.TonalButtonSize.compact,
    children: [
      ui.TonalButton(
        glyph: flapp.AppGlyphs.refresh,
        label: context.l10n.retry,
        onPressed: _busy ? null : _retry,
      ),
      ui.TonalButton(
        glyph: flapp.AppGlyphs.info,
        label: context.l10n.details,
        onPressed: () => _showErrorDetails(error),
      ),
    ],
  );

  void _scheduleAutoLoad() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _handleScroll();
    });
  }

  Future<void> _jump() async {
    final page = await flapp.showPageJumpSheet(
      context,
      currentPage: _feedPage + 1,
      totalPages: _feedPages,
    );
    if (page != null && mounted) await _load(page: page);
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: _results()),
      if (_feedPages > 1)
        Positioned(
          left: 0,
          right: 0,
          bottom: 14,
          child: Center(
            child: flapp.PageProgressCapsule(
              page: _feedPage + 1,
              totalPages: _feedPages,
              loading: _busy,
              onPressed: _jump,
            ),
          ),
        ),
    ],
  );

  Widget _results() {
    if (_busy && _entries.isEmpty) {
      return const Center(child: ui.ActivityIndicator.page());
    }
    if (_entries.isEmpty) {
      if (_error case final error?) {
        return ui.NullStatus(
          label: context.l10n.operationFailed,
          illustration: flapp.AppIllustration.error,
          action: _errorActions(error),
        );
      }
      return ui.NullStatus(
        label: _searched
            ? context.l10n.noMatchingOnlineFixes
            : context.l10n.noOnlineFixesAvailable,
        illustration: flapp.AppIllustration.search,
      );
    }
    return ui.Scrollbar(
      controller: _scroll,
      child: ListView(
        controller: _scroll,
        padding: ui.Scrollbar.pageContentPadding(
          context,
          top: 12,
          bottom: _feedPages > 1 ? 80 : 24,
        ),
        children: [
          ui.generateSection(
            title: widget.title,
            items: [
              for (final entry in _entries)
                ui.DecorationListItem(
                  key: ValueKey('online-fix-${entry.url}'),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(ui.AppCorner.sm),
                    child: SizedBox(
                      width: 96,
                      height: 54,
                      child: OnlineCover(url: entry.coverUrl, height: 54),
                    ),
                  ),
                  title: Text(
                    entry.title,
                    key: ValueKey('online-fix-title-${entry.url}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    [
                      entry.tablet,
                      entry.version,
                      entry.updated,
                    ].where((value) => value.isNotEmpty).join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: () => widget.onOpenDetails(entry),
                  trailing: ui.PopupAnchor(
                    targetBuilder: (open) => IconButton(
                      tooltip: context.l10n.fixActions,
                      onPressed: open,
                      icon: const ui.GlyphIcon(flapp.AppGlyphs.more, size: 20),
                    ),
                    popupBuilder: (_) => ui.PopupMenu(
                      items: [
                        ui.PopupMenuItem(
                          label: context.l10n.details,
                          onPressed: () =>
                              unawaited(widget.onOpenDetails(entry)),
                        ),
                        ui.PopupMenuItem(
                          label: context.l10n.sourcePage,
                          onPressed: () => launchUrl(
                            Uri.parse(entry.url),
                            mode: LaunchMode.externalApplication,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
