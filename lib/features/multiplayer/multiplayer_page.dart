import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as graphics;

import 'package:file_picker/file_picker.dart';
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:url_launcher/url_launcher.dart';

import '../../app/feedback.dart';
import '../../app/presentation/dialogs.dart';
import '../../app/presentation/routes.dart';
import '../../app/theme_settings_page.dart'
    show ThemeColorSwatches, defaultThemeColors;
import '../../app/widgets.dart' show showAction;
import '../../core/game_entry.dart';
import '../../core/settings_store.dart';
import '../../l10n/localization.dart';
import '../library/game_picker_sheet.dart';
import '../library/local_game_picker.dart' show localPickerGames;
import '../network/network_cover_image.dart';
import 'multiplayer_service.dart';
import 'plugin_manager.dart';
import 'port_picker.dart';
import 'plugin_icon.dart';
import 'port_plan.dart';
import 'room_game_launch.dart';

part 'multiplayer_setup.dart';
part 'multiplayer_lobby.dart';
part 'multiplayer_preferences.dart';
part 'player_profile.dart';
part 'room_browser.dart';
part 'room_appearance.dart';
part 'room_artwork.dart';
part 'room_members.dart';

Future<T?> _push<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push(
      buildAppPageRoute<T>(
        context: context,
        builder: (_) => page,
        reduceMotion: MediaQuery.disableAnimationsOf(context),
      ),
    );

String _label(BuildContext context, PluginLabel value) =>
    value.get(Localizations.localeOf(context).languageCode);

EdgeInsetsGeometry _pagePadding(BuildContext context) =>
    ui.Scrollbar.pageContentPadding(
      context,
      top: flapp.pageContentTopInset,
      bottom: 32 + MediaQuery.paddingOf(context).bottom,
    );

class _PanelTitle extends StatelessWidget {
  const _PanelTitle(this.title, {this.action});
  final String title;
  final Widget? action;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 44),
    child: Row(
      spacing: 8,
      children: [
        Expanded(
          child: Text(
            title,
            style: ui.AppTextStyle.title3.of(context, emphasized: true),
          ),
        ),
        ?action,
      ],
    ),
  );
}

class MultiplayerNavigation {
  Route<void>? _route;
  Route<void>? get route => _route;
  GlobalKey<NavigatorState>? _roomNavigator;
  String? _lastError;
  List<String>? _lastInvalid;

  void revealRoom() {
    _roomNavigator?.currentState?.popUntil((route) => route.isFirst);
  }

  Route<void> buildRoute(
    BuildContext context,
    MultiplayerService service, {
    GameEntry? hostGame,
  }) {
    final page = service.phase == RoomPhase.idle
        ? MultiplayerPage(
            service: service,
            hostGame: hostGame,
            navigation: this,
          )
        : MultiplayerRoomPage(service: service, navigation: this);
    final next = buildAppPageRoute<void>(
      context: context,
      builder: (_) => page,
    );
    _route = next;
    next.popped.then((_) {
      if (_route == next) _route = null;
    });
    return next;
  }

  void _feedback(BuildContext context, MultiplayerService service) {
    final error = service.error;
    final invalid = service.invalid;
    final notifyError = error != null && error != _lastError;
    final notifyInvalid = invalid.isNotEmpty && invalid != _lastInvalid;
    _lastError = error;
    _lastInvalid = invalid;
    if (!notifyError && !notifyInvalid) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      final text = context.l10n;
      if (notifyError) showAppError(context, service.errorMessage(error, text));
      if (notifyInvalid) {
        showAppError(context, [text.mpInvalid, ...invalid].join('\n'));
      }
    });
  }
}

abstract class _MultiplayerScreen extends StatefulWidget {
  const _MultiplayerScreen({super.key, required this.service, this.navigation});
  final MultiplayerService service;
  final MultiplayerNavigation? navigation;
}

abstract class _MultiplayerScreenState<T extends _MultiplayerScreen>
    extends State<T> {
  MultiplayerService get service => widget.service;
  AppLocalizations get text => context.l10n;
  late final _navigation = widget.navigation ?? MultiplayerNavigation();
  late ModalRoute<Object?> _route;
  bool _replacing = false;

  bool get _matchesPhase =>
      (widget is MultiplayerRoomPage) == (service.phase != RoomPhase.idle);

  @override
  void initState() {
    super.initState();
    service.addListener(_changed);
    _syncRoute();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ui.routeOf(context)!;
  }

  @override
  void dispose() {
    service.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    _navigation._feedback(_route.navigator!.context, service);
    _syncRoute();
  }

  void _syncRoute() {
    if (_replacing || _matchesPhase) return;
    _replacing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_matchesPhase) {
        _replacing = false;
        return;
      }
      if (!_route.isActive) return;
      final next = _navigation.buildRoute(context, service);
      final navigator = _route.navigator!;
      if (_route.isCurrent && TickerMode.valuesOf(context).enabled) {
        navigator.pushReplacement<void, void>(next);
      } else {
        navigator.replace(oldRoute: _route, newRoute: next);
      }
    });
  }
}

class MultiplayerPage extends _MultiplayerScreen {
  const MultiplayerPage({
    super.key,
    required super.service,
    super.navigation,
    this.hostGame,
  });
  final GameEntry? hostGame;
  @override
  State<MultiplayerPage> createState() => _MultiplayerPageState();
}

class _MultiplayerPageState extends _MultiplayerScreenState<MultiplayerPage> {
  String label(PluginLabel value) => _label(context, value);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || service.phase != RoomPhase.idle) return;
      if (service.plugin == null) {
        await service.refresh();
        if (!mounted || service.error != null) return;
      }
      if (widget.hostGame != null && _route.isCurrent) {
        await _prepare(true, game: widget.hostGame);
      }
    });
  }

  Future<void> _settings(MultiplayerPlugin plugin) async {
    service.choose(plugin);
    await _showSettings(context, service);
  }

  void _plugins() {
    _push<void>(
      context,
      PluginManagerPage(service: service, onSettings: _settings),
    );
  }

  Future<void> _prepare(
    bool host, {
    GameEntry? game,
    JsonObject? previous,
  }) async {
    final service = widget.service;
    if (service.locked) return;
    if (previous != null) {
      final plugin = service.enabledPlugins
          .where((p) => p.id == previous['plugin'])
          .firstOrNull;
      if (plugin == null) {
        showAppError(context, text.mpRoomUnavailable);
        return;
      }
      service.choose(plugin);
      final protocol = plugin.roomProtocol;
      final previousProtocol = previous['protocol'];
      if (protocol != null &&
          previousProtocol is String &&
          protocol.choices.containsKey(previousProtocol)) {
        service.update(protocol.key, previousProtocol);
      }
      final mode = plugin.networkMode;
      final previousMode = previous['mode'];
      if (mode != null &&
          previousMode is String &&
          mode.choices.containsKey(previousMode)) {
        service.update(mode.key, previousMode);
      }
      if (host && previous['game'] != null) {
        game = service.library?.games
            .where((g) => g.appId == previous['game'])
            .firstOrNull;
      }
    }
    if (service.plugin == null) {
      _plugins();
      return;
    }
    service.setHost(host);
    service.selectGame(game, fromLibrary: previous == null && game != null);
    final roomKey = service.plugin!.roomNameKey;
    if (previous != null && host && roomKey != null) {
      service.update(roomKey, previous['room'] as String);
    }
    if (!host && service.canBrowse) {
      final ready = await _preparePlayer(context, service);
      if (!mounted || !ready) return;
    }
    if (!host && service.canBrowse) {
      await _push<void>(
        context,
        _RoomBrowser(service: service, previous: previous),
      );
    } else {
      final entered = await ui.showModalSideSheet<bool>(
        context: context,
        builder: (_) => _Setup(service: service),
      );
      if (entered != true) service.discardSetup();
    }
  }

  Future<void> _history() async {
    final entry = await ui.showModalSideSheet<JsonObject>(
      context: context,
      builder: (_) => _HistorySheet(service),
    );
    if (entry != null && mounted) {
      await _prepare(entry['host'] as bool, previous: entry);
    }
  }

  Widget _roomAction(bool host) {
    final colors = ui.Theme.of(context).colorScheme;
    final foreground = host ? colors.onPrimary : colors.primary;
    return ui.Card(
      key: ValueKey(host ? 'mp-create' : 'mp-join'),
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      shape: ui.AppShape.lg,
      fill: host ? colors.primary : null,
      onPressed: service.locked ? null : () => _prepare(host),
      child: Row(
        spacing: 14,
        children: [
          ui.GlyphIcon(
            host ? flapp.AppGlyphs.add : flapp.AppGlyphs.link,
            size: 28,
            color: foreground,
          ),
          Expanded(
            child: Text(
              host ? text.mpHost : text.mpJoin,
              style: ui.AppTextStyle.title3
                  .of(context, emphasized: true)
                  .copyWith(color: foreground),
            ),
          ),
          ui.GlyphIcon(
            flapp.AppGlyphs.chevronForward,
            size: 18,
            color: foreground,
          ),
        ],
      ),
    );
  }

  Widget _methods() {
    final colors = ui.Theme.of(context).colorScheme;
    final plugins = service.enabledPlugins;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        _PanelTitle(
          text.mpMethod,
          action: ui.TextButton.icon(
            onPressed: service.locked ? null : () => _settings(service.plugin!),
            icon: const ui.GlyphIcon(flapp.AppGlyphs.settings, size: 17),
            label: Text(text.mpPluginSettings),
          ),
        ),
        LayoutBuilder(
          builder: (context, box) {
            final minWidth =
                220 * MediaQuery.textScalerOf(context).scale(14) / 14;
            final capacity = (box.maxWidth / minWidth).floor().clamp(
              1,
              plugins.length.clamp(1, 4),
            );
            final rows = (plugins.length / capacity).ceil();
            final columns = (plugins.length / rows).ceil();
            final width = (box.maxWidth - 12 * (columns - 1)) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final item in plugins)
                  SizedBox(
                    width: width,
                    child: ui.Tooltip(
                      message: label(item.description),
                      child: ui.Card(
                        onPressed: service.locked
                            ? null
                            : () => service.choose(item),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 15,
                        ),
                        shape: ui.AppShape.lg,
                        isSelected: item == service.plugin,
                        child: Row(
                          spacing: 12,
                          children: [
                            MultiplayerPluginIcon(plugin: item),
                            Expanded(
                              child: Text(
                                label(item.name),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: ui.AppTextStyle.callout
                                    .of(context, emphasized: true)
                                    .copyWith(
                                      color: item == service.plugin
                                          ? colors.primary
                                          : colors.onSurface,
                                    ),
                              ),
                            ),
                            if (item == service.plugin)
                              ui.GlyphIcon(
                                flapp.AppGlyphs.checkCircle,
                                size: 20,
                                color: colors.primary,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _recents() {
    final entries = service.history;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        _PanelTitle(
          text.mpRecent,
          action: ui.IconButton(
            tooltip: text.mpAllHistory,
            onPressed: _history,
            icon: const ui.GlyphIcon(flapp.AppGlyphs.chevronForward, size: 19),
          ),
        ),
        if (entries.isEmpty)
          ui.NullStatus(
            scrollable: false,
            illustration: flapp.AppIllustration.data,
            label: service.remember ? text.mpNoHistory : text.mpHistoryDisabled,
            description: service.remember ? text.mpNoHistoryHint : null,
          )
        else
          ui.generateGroup([
            for (final entry in entries.take(3))
              _HistoryRow(
                service,
                entry,
                () => _prepare(entry['host'] as bool, previous: entry),
              ),
          ]),
      ],
    );
  }

  Widget _home() => ListView(
    key: const PageStorageKey('multiplayer-home'),
    padding: _pagePadding(context),
    children: [
      Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 20,
            children: [
              LayoutBuilder(
                builder: (context, box) {
                  if (box.maxWidth <
                      460 * MediaQuery.textScalerOf(context).scale(14) / 14) {
                    return Column(
                      spacing: 12,
                      children: [_roomAction(true), _roomAction(false)],
                    );
                  }
                  return Row(
                    spacing: 14,
                    children: [
                      Expanded(child: _roomAction(true)),
                      Expanded(child: _roomAction(false)),
                    ],
                  );
                },
              ),
              _methods(),
              _recents(),
            ],
          ),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) {
      final plugin = service.plugin;
      return flapp.AppScaffold(
        title: text.mpTitle,
        isLoading: service.loading || service.saving,
        actionGroups: [
          if (plugin?.account != null)
            [
              _PlayerButton(
                key: ValueKey((plugin, service.anonymous)),
                service: service,
              ),
            ],
          [
            flapp.DashboardIconButton(
              glyph: flapp.AppGlyphs.puzzle,
              tooltip: text.mpPluginManager,
              onPressed: _plugins,
            ),
            flapp.DashboardIconButton(
              glyph: flapp.AppGlyphs.settings,
              tooltip: text.mpCoreSettings,
              onPressed: service.core == null
                  ? null
                  : () => _coreSettings(context, service),
            ),
          ],
        ],
        body: ui.NullStatusSwitcher(
          isLoading: service.loading && plugin == null,
          isEmpty: plugin == null,
          nullStatus: ui.NullStatus(
            label: service.plugins.isEmpty
                ? text.mpMissing
                : text.mpNoneEnabled,
            description: text.mpPluginHint,
            illustration: flapp.AppIllustration.data,
            action: ui.TonalButton(
              label: text.mpPluginManager,
              onPressed: _plugins,
            ),
          ),
          child: plugin == null ? const SizedBox.shrink() : _home(),
        ),
      );
    },
  );
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow(this.service, this.entry, this.open, {this.remove});
  final MultiplayerService service;
  final JsonObject entry;
  final VoidCallback open;
  final VoidCallback? remove;
  @override
  Widget build(BuildContext context) {
    final text = context.l10n;
    final host = entry['host'] == true;
    final plugin = service.plugins
        .where((p) => p.id == entry['plugin'])
        .firstOrNull;
    final name = plugin == null
        ? entry['plugin'] as String
        : _label(context, plugin.name);
    final mode =
        plugin?.networkMode?.choices[entry['mode']] ??
        plugin?.roomProtocol?.choices[entry['protocol']];
    final date = DateFormat('MM/dd HH:mm')
        .format(DateTime.fromMillisecondsSinceEpoch(entry['time'] as int));
    final title = [
      entry['room'],
      entry['owner'],
    ].whereType<String>().where((s) => s.isNotEmpty).toSet().join(' · ');
    return ui.DecorationListItem(
      leading: plugin == null
          ? const ui.GlyphIcon(flapp.AppGlyphs.puzzle)
          : MultiplayerPluginIcon(plugin: plugin, size: 32),
      title: Text(
        title.isEmpty ? name : title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        [
          date,
          host ? text.mpRehost : text.mpRejoin,
          if (title.isNotEmpty) name,
          if (mode != null) _label(context, mode),
        ].join(' · '),
        maxLines: remove == null ? 1 : 2,
        overflow: TextOverflow.ellipsis,
      ),
      onPressed: open,
      trailing: remove == null
          ? ui.GlyphIcon(flapp.AppGlyphs.chevronForward, size: 17)
          : ui.IconButton(
              tooltip: text.remove,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.removeCircle),
              onPressed: remove,
            ),
    );
  }
}

class _HistorySheet extends StatelessWidget {
  const _HistorySheet(this.service);
  final MultiplayerService service;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) {
      final text = context.l10n;
      final history = service.history;
      return flapp.SideSheetScaffold(
        title: text.mpAllHistory,
        actions: [
          flapp.SideSheetHeaderButton(
            icon: const ui.GlyphIcon(flapp.AppGlyphs.delete),
            tooltip: text.mpClearHistory,
            onPressed: history.isEmpty
                ? null
                : () async {
                    if (await AppDialogs.confirm(
                              context,
                              title: text.mpClearHistory,
                              message: text.mpClearHistoryMessage,
                              confirmText: text.clear,
                            ) ==
                            true &&
                        context.mounted) {
                      await showAction(context, service.forgetHistory);
                    }
                  },
          ),
        ],
        body: ui.NullStatusSwitcher(
          isEmpty: history.isEmpty,
          nullStatus: ui.NullStatus(
            label: service.remember ? text.mpNoHistory : text.mpHistoryDisabled,
            description: service.remember ? text.mpNoHistoryHint : null,
            illustration: flapp.AppIllustration.data,
          ),
          child: ListView(
            padding: _sheetPadding,
            children: [
              if (history.isNotEmpty)
                ui.generateGroup([
                  for (final e in history)
                    _HistoryRow(
                      service,
                      e,
                      () => Navigator.pop(context, e),
                      remove: () => showAction(
                        context,
                        () => service.forgetHistory(e['time'] as int),
                      ),
                    ),
                ]),
            ],
          ),
        ),
      );
    },
  );
}
