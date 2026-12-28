import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/game_entry.dart';
import '../core/task_center.dart';
import '../features/cloud/cloud_workflows.dart';
import '../features/content_sources/content_models.dart';
import '../features/kernel/kernel_models.dart';
import '../features/network/network_cover_image.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'app_services.dart';
import 'support_sheet.dart';
import 'task_panel.dart';
import 'widgets.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.services,
    required this.onNavigate,
    required this.detailBuilder,
    required this.onSettings,
    this.onOpenFeature,
    this.onLibraryTab,
    this.onShowTasks,
  });

  final AppServices services;
  final void Function(int) onNavigate;
  final Widget Function(GameEntry) detailBuilder;
  final VoidCallback onSettings;
  final void Function(String)? onOpenFeature;
  final void Function(int)? onLibraryTab;
  final VoidCallback? onShowTasks;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  AppServices get services => widget.services;
  bool _cloudBusy = false;
  var _editingPanels = false;
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _library(int tab) {
    if (widget.onLibraryTab case final open?) {
      open(tab);
    } else {
      widget.onNavigate(1);
    }
  }

  void _feature(String name) {
    if (widget.onOpenFeature case final open?) {
      open(name);
    } else {
      widget.onSettings();
    }
  }

  void _tasks() {
    if (widget.onShowTasks case final open?) {
      open();
    } else {
      showTaskPanel(
        context: context,
        sidebar: services.settings.taskPanelStyle == 'sidebar',
        tasks: services.tasks,
        onCancelTask: (task) => showAction(context, () async {
          if (task.actionId case final actionId?) {
            await services.lanTransfer.cancelTask(actionId);
          }
        }),
      );
    }
  }

  void _togglePanelEditing() {
    setState(() => _editingPanels = !_editingPanels);
  }

  Future<void> _refreshLibrary() => showAction(
    context,
    () => services.tasks.run(
      context.l10n.refreshLibrary,
      (task) => services.library.scan(context: task),
    ),
  );

  Future<void> _gameAction(GameEntry game) => showAction(
    context,
    () => services.tasks.run(
      game.isRunning ? context.l10n.stopGame2 : context.l10n.launchGame,
      (task) async {
        task.checkCancelled();
        if (game.isRunning) {
          await services.library.stop(game.appId);
        } else {
          await services.library.launch(game.appId, task: task);
        }
      },
      appId: game.appId,
    ),
  );

  Future<void> _updateSources() => showAction(
    context,
    () =>
        services.tasks.run(context.l10n.updateSubscriptionCaches, (task) async {
          final sources = services.contentSources.sources.where(
            (source) =>
                source.enabled &&
                source.configurationComplete &&
                source.kind == ContentSourceKind.subscription,
          );
          for (final source in sources) {
            task.checkCancelled();
            await services.contentSources.update(source.id, task: task);
          }
        }),
  );

  Future<void> _toggleKernel(bool enabled) => showAction(
    context,
    () => services.tasks.run(
      enabled ? context.l10n.enableKernel : context.l10n.disableKernel,
      (_) => services.kernel.setEnabled(enabled),
    ),
  );

  Future<void> _toggleCloud(bool enabled) async {
    setState(() => _cloudBusy = true);
    try {
      final title = enabled
          ? context.l10n.dashboardEnableCloud
          : context.l10n.dashboardDisableCloud;
      if (!await confirmCloudOperation(
            context,
            title: title,
            details: [(context.l10n.path, services.cloud.kernelRoot)],
            steam: services.library.processActions,
            stopSteam: true,
          ) ||
          !mounted) {
        return;
      }
      await services.tasks.run(
        title,
        (task) => services.cloud.runMutation(
          () => enabled
              ? services.cloud.enableRedirect(context: task)
              : services.cloud.disableRedirect(),
        ),
      );
      if (mounted) {
        appui.showAppSuccess(
          context,
          context.l10n.cloudConfigurationSavedRestart,
        );
      }
    } on TaskCancelled {
      if (mounted) {
        appui.showAppFeedback(context, context.l10n.operationCancelled);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _cloudBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      services.installedComponentStatus,
      services.library,
      services.kernel,
      services.contentSources,
      services.tasks,
      services.cloud,
      services.settings,
    ]),
    builder: (context, _) {
      final games = services.library.games;
      final lua = games.where((game) => game.hasLua).toList();
      final installed = games.where((game) => game.isInstalled).toList();
      final enabledLua = lua.where((game) => game.luaEnabled).length;
      final running = games.where((game) => game.isRunning).toList();
      final recent = installed.where((game) => game.lastPlayed != null).toList()
        ..sort((a, b) => b.lastPlayed!.compareTo(a.lastPlayed!));
      final playable = [...running, ...recent.where((game) => !game.isRunning)];
      final sources = services.contentSources.sources;
      return flapp.AppScaffold(
        title: context.l10n.dashboard,
        actions: [
          const SupportAuthorButton(),
          flapp.DashboardIconButton(
            glyph: flapp.AppGlyphs.refresh,
            tooltip: context.l10n.refreshLibrary,
            onPressed: services.library.isScanning ? null : _refreshLibrary,
          ),
          flapp.DashboardIconButton(
            glyph: _editingPanels
                ? flapp.AppGlyphs.check
                : flapp.AppGlyphs.settings,
            tooltip: _editingPanels
                ? context.l10n.done
                : context.l10n.dashboardEditPanels,
            onPressed: _togglePanelEditing,
            selected: _editingPanels,
          ),
        ],
        body: LayoutBuilder(
          builder: (context, constraints) => flapp.DashboardDensityScope(
            density: flapp.DashboardDensity.of(
              constraints.maxWidth,
              height: constraints.maxHeight,
            ),
            scale: MediaQuery.textScalerOf(context).scale(14) / 14,
            child: Builder(
              builder: (context) => _DashboardContent(
                context: context,
                scrollController: _scrollController,
                services: services,
                connected: services.library.steamPath != null,
                currentGame: running.firstOrNull ?? playable.firstOrNull,
                lua: lua,
                installed: installed,
                enabledLua: enabledLua,
                running: running,
                playable: playable,
                sources: sources,
                enabledSources: sources
                    .where((source) => source.enabled)
                    .length,
                subscriptions: sources.where(
                  (source) =>
                      source.kind == ContentSourceKind.subscription &&
                      source.enabled &&
                      source.configurationComplete,
                ),
                activeTasks: services.tasks.tasks
                    .where((task) => task.status == TaskStatus.running)
                    .toList(),
                kernelLoaded: services.kernelStatusLoaded,
                kernelError: services.kernelStatusError,
                cloudCanToggle:
                    services.cloudStatusLoaded &&
                    !_cloudBusy &&
                    services.cloud.status.pluginInstalled,
                editingPanels: _editingPanels,
                hiddenPanels: services.settings.hiddenDashboardPanels,
                onLibrary: _library,
                onFeature: _feature,
                onSettings: widget.onSettings,
                onTogglePanel: (id) => showAction(
                  context,
                  () => services.settings.toggleDashboardPanel(id),
                ),
                onTasks: _tasks,
                onGameAction: _gameAction,
                onUpdateSources: _updateSources,
                onToggleKernel: _toggleKernel,
                onToggleCloud: _toggleCloud,
              ).build(constraints.maxWidth),
            ),
          ),
        ),
      );
    },
  );
}

class _PanelVisibilityButton extends StatelessWidget {
  const _PanelVisibilityButton({
    super.key,
    required this.hidden,
    required this.tooltip,
    required this.onPressed,
  });

  final bool hidden;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final duration = context.motionDuration(const Duration(milliseconds: 220));
    return ui.IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: ui.ButtonStyle.from(
        minimumSize: const Size.square(40),
        fixedSize: const Size.square(40),
        padding: EdgeInsets.zero,
        shape: ui.AppShape.circle,
        backgroundColor: hidden
            ? colorScheme.primary
            : colorScheme.surfaceContainerHighest,
        foregroundColor: hidden
            ? colorScheme.onPrimary
            : colorScheme.onSurfaceVariant,
      ),
      icon: AnimatedSwitcher(
        duration: duration,
        switchInCurve: Curves.easeOutBack,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(scale: animation, child: child),
        ),
        child: ui.GlyphIcon(
          hidden ? flapp.AppGlyphs.eye : flapp.AppGlyphs.eyeOff,
          key: ValueKey(hidden),
          size: 18,
          color: hidden ? colorScheme.onPrimary : colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _DashboardPanel {
  const _DashboardPanel({
    required this.id,
    required this.span,
    required this.group,
    required this.child,
  });

  final String id;
  final int span;
  final int group;
  final Widget child;
}

class _SteamClientCard extends StatefulWidget {
  const _SteamClientCard({
    required this.services,
    required this.connected,
    required this.onSettings,
  });

  final AppServices services;
  final bool connected;
  final VoidCallback onSettings;

  @override
  State<_SteamClientCard> createState() => _SteamClientCardState();
}

class _SteamClientCardState extends State<_SteamClientCard> {
  @override
  void initState() {
    super.initState();
    unawaited(_refreshStatus());
  }

  @override
  void didUpdateWidget(covariant _SteamClientCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.connected != widget.connected) {
      unawaited(_refreshStatus());
    }
  }

  Future<void> _refreshStatus() async {
    if (widget.connected) await widget.services.steamStatus.refresh();
  }

  Future<void> _toggleSteam() async {
    if (!widget.connected) {
      widget.onSettings();
      return;
    }
    final running = widget.services.steamStatus.running == true;
    await showAction(
      context,
      () => widget.services.tasks.run(
        running ? context.l10n.stopSteam : context.l10n.startSteam,
        (_) => running
            ? widget.services.library.processActions.stop()
            : widget.services.library.processActions.start(),
      ),
    );
    if (mounted) await _refreshStatus();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.services.steamStatus,
    builder: (context, _) => _buildCard(context),
  );

  Widget _buildCard(BuildContext context) {
    final steam = widget.services.steamStatus;
    final running = widget.connected && steam.running == true;
    final checking =
        widget.connected && steam.running == null && steam.error == null;
    final status = !widget.connected
        ? context.l10n.steamIsNotConnected
        : checking
        ? context.l10n.steamClientChecking
        : running
        ? context.l10n.steamClientRunning
        : context.l10n.steamClientNotRunning;
    final actionLabel = !widget.connected
        ? context.l10n.chooseSteamFolder
        : checking
        ? context.l10n.steamClientChecking
        : running
        ? context.l10n.stopSteam
        : context.l10n.startSteam;
    final actionGlyph = !widget.connected
        ? flapp.AppGlyphs.settings
        : flapp.AppGlyphs.playPause(running ? 1 : 0);
    return flapp.DashboardCard(
      key: const ValueKey('dashboard-steam-launcher'),
      semanticLabel: context.l10n.steamClient,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.steamClient,
                  style: flapp.DashboardText.rowTitle(context),
                ),
                Text(
                  status,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: flapp.DashboardText.label(context),
                ),
                if (widget.connected) ...[
                  const SizedBox(height: 8),
                  Tooltip(
                    message: widget.services.library.steamPath ?? '',
                    child: Text(
                      widget.services.library.steamPath ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: flapp.DashboardText.label(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
          ui.TonalButton(
            glyph: actionGlyph,
            label: actionLabel,
            onPressed: widget.connected && checking ? null : _toggleSteam,
          ),
          flapp.DashboardIconButton(
            key: const ValueKey('dashboard-settings'),
            glyph: flapp.AppGlyphs.settings,
            tooltip: context.l10n.steamInstallationFolder,
            onPressed: widget.onSettings,
          ),
        ],
      ),
    );
  }
}

class _PanelPlacement {
  const _PanelPlacement({required this.panel, required this.span});

  final _DashboardPanel panel;
  final int span;

  _PanelPlacement widen() => _PanelPlacement(panel: panel, span: span + 1);
}

class _DashboardContent {
  const _DashboardContent({
    required this.context,
    required this.scrollController,
    required this.services,
    required this.connected,
    required this.currentGame,
    required this.lua,
    required this.installed,
    required this.enabledLua,
    required this.running,
    required this.playable,
    required this.sources,
    required this.enabledSources,
    required this.subscriptions,
    required this.activeTasks,
    required this.kernelLoaded,
    required this.kernelError,
    required this.cloudCanToggle,
    required this.editingPanels,
    required this.hiddenPanels,
    required this.onLibrary,
    required this.onFeature,
    required this.onSettings,
    required this.onTogglePanel,
    required this.onTasks,
    required this.onGameAction,
    required this.onUpdateSources,
    required this.onToggleKernel,
    required this.onToggleCloud,
  });

  final BuildContext context;
  final ScrollController scrollController;
  final AppServices services;
  final bool connected;
  final GameEntry? currentGame;
  final List<GameEntry> lua;
  final List<GameEntry> installed;
  final int enabledLua;
  final List<GameEntry> running;
  final List<GameEntry> playable;
  final List<ContentSourceDefinition> sources;
  final int enabledSources;
  final Iterable<ContentSourceDefinition> subscriptions;
  final List<TaskProgress> activeTasks;
  final bool kernelLoaded;
  final String? kernelError;
  final bool cloudCanToggle;
  final bool editingPanels;
  final Set<String> hiddenPanels;
  final void Function(int) onLibrary;
  final void Function(String) onFeature;
  final VoidCallback onSettings;
  final ValueChanged<String> onTogglePanel;
  final VoidCallback onTasks;
  final Future<void> Function(GameEntry) onGameAction;
  final Future<void> Function() onUpdateSources;
  final Future<void> Function(bool) onToggleKernel;
  final Future<void> Function(bool) onToggleCloud;

  Widget build(double width) {
    final compact = width >= 600;
    final horizontal = compact ? 16.0 : 12.0;
    final edge = math.max(horizontal, ui.Scrollbar.gutterOf(context));
    final available = math.max(0.0, width - edge * 2);
    final columns = available >= 960
        ? 4
        : available >= 620
        ? 2
        : 1;
    final panels = _panels().where((panel) => visible(panel.id)).toList();
    final ids = panels.map((panel) => panel.id).join('-');
    final duration = context.motionDuration(const Duration(milliseconds: 320));
    return ui.Scrollbar(
      controller: scrollController,
      child: SingleChildScrollView(
        controller: scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: ui.Scrollbar.pageContentPadding(
          context,
          horizontal: horizontal,
          top: flapp.pageContentTopInset,
          bottom: 24,
        ),
        child: AnimatedSize(
          duration: duration,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: duration,
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topCenter,
              children: [...previous, ?current],
            ),
            transitionBuilder: (child, animation) {
              final curved = CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
              );
              return FadeTransition(
                opacity: curved,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, -.012),
                    end: Offset.zero,
                  ).animate(curved),
                  child: ScaleTransition(
                    scale: Tween(begin: .988, end: 1.0).animate(curved),
                    alignment: Alignment.topCenter,
                    child: child,
                  ),
                ),
              );
            },
            child: _grid(
              key: ValueKey('dashboard-grid-$columns-$ids'),
              columns: columns,
              panels: panels,
            ),
          ),
        ),
      ),
    );
  }

  bool visible(String id) => !hiddenPanels.contains(id) || editingPanels;

  List<_DashboardPanel> _panels() => [
    _DashboardPanel(id: 'status', group: 0, span: 2, child: _statusCard()),
    _DashboardPanel(
      id: 'library',
      group: 0,
      span: 1,
      child: _libraryOverviewCard(),
    ),
    _DashboardPanel(id: 'sources', group: 0, span: 1, child: _sourceCard()),
    _DashboardPanel(
      id: 'steam_client',
      group: 1,
      span: 2,
      child: _SteamClientCard(
        services: services,
        connected: connected,
        onSettings: onSettings,
      ),
    ),
    _DashboardPanel(id: 'kernel', group: 1, span: 1, child: _kernelTile()),
    _DashboardPanel(id: 'cloud', group: 1, span: 1, child: _cloudTile()),
    _DashboardPanel(id: 'recent', group: 2, span: 2, child: _recentCard()),
    _DashboardPanel(id: 'tasks', group: 2, span: 1, child: _tasksCard()),
    _DashboardPanel(id: 'tools', group: 2, span: 1, child: _toolsCard()),
  ];

  Widget _grid({
    required Key key,
    required int columns,
    required List<_DashboardPanel> panels,
  }) {
    final gap = columns == 1 ? 12.0 : 16.0;
    final groups = <int, List<_DashboardPanel>>{};
    for (final item in panels) {
      groups.putIfAbsent(item.group, () => []).add(item);
    }
    return Column(
      key: key,
      spacing: gap,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final group in groups.values)
          if (columns == 4 && group.first.group == 2 && group.length > 1)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: gap,
              children: [
                Expanded(child: panel(group.first.id, group.first.child)),
                Expanded(
                  child: Column(
                    spacing: gap,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final item in group.skip(1))
                        panel(item.id, item.child),
                    ],
                  ),
                ),
              ],
            )
          else
            for (final row in _pack(group, columns))
              if (row.length == 1)
                panel(row.single.panel.id, row.single.panel.child)
              else if (group.first.group == 2)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: gap,
                  children: [
                    for (final placement in row)
                      Expanded(
                        flex: placement.span,
                        child: panel(placement.panel.id, placement.panel.child),
                      ),
                  ],
                )
              else
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: gap,
                    children: [
                      for (final placement in row)
                        Expanded(
                          flex: placement.span,
                          child: panel(
                            placement.panel.id,
                            placement.panel.child,
                          ),
                        ),
                    ],
                  ),
                ),
      ],
    );
  }

  List<List<_PanelPlacement>> _pack(List<_DashboardPanel> panels, int columns) {
    final rows = <List<_PanelPlacement>>[];
    var index = 0;
    while (index < panels.length) {
      final row = <_PanelPlacement>[];
      var used = 0;
      while (index < panels.length) {
        final panel = panels[index];
        final span = math.min(panel.span, columns);
        if (row.isNotEmpty && used + span > columns) break;
        row.add(_PanelPlacement(panel: panel, span: span));
        used += span;
        index++;
      }
      var extra = columns - used;
      var cursor = row.length - 1;
      while (extra > 0) {
        if (cursor < 0) cursor = row.length - 1;
        row[cursor] = row[cursor].widen();
        cursor--;
        extra--;
      }
      rows.add(row);
    }
    return rows;
  }

  Widget panel(String id, Widget child) {
    final hidden = hiddenPanels.contains(id);
    final duration = context.motionDuration(const Duration(milliseconds: 220));
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        IgnorePointer(
          ignoring: editingPanels,
          child: AnimatedOpacity(
            duration: duration,
            curve: Curves.easeOutCubic,
            opacity: editingPanels && hidden ? .48 : 1,
            child: AnimatedScale(
              duration: duration,
              curve: Curves.easeOutCubic,
              scale: editingPanels && hidden ? .985 : 1,
              child: child,
            ),
          ),
        ),
        Positioned(
          top: 10,
          right: 10,
          child: IgnorePointer(
            ignoring: !editingPanels,
            child: ExcludeSemantics(
              excluding: !editingPanels,
              child: AnimatedOpacity(
                duration: duration,
                curve: Curves.easeOutCubic,
                opacity: editingPanels ? 1 : 0,
                child: AnimatedScale(
                  duration: duration,
                  curve: Curves.easeOutBack,
                  alignment: Alignment.topRight,
                  scale: editingPanels ? 1 : .72,
                  child: AnimatedSlide(
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    offset: editingPanels ? Offset.zero : const Offset(0, -.08),
                    child: _PanelVisibilityButton(
                      key: ValueKey('dashboard-panel-toggle-$id'),
                      hidden: hidden,
                      tooltip: hidden
                          ? context.l10n.showPanel
                          : context.l10n.hidePanel,
                      onPressed: () => onTogglePanel(id),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _statusCard() {
    final game = currentGame;
    final colorScheme = Theme.of(context).colorScheme;
    final action = !connected
        ? onSettings
        : game == null
        ? () => onLibrary(1)
        : () => onGameAction(game);
    final actionLabel = !connected
        ? context.l10n.chooseSteamFolder
        : game == null
        ? context.l10n.openLibrary
        : game.isRunning
        ? context.l10n.stopGame2
        : context.l10n.launchGame;
    final compact = flapp.DashboardDensityScope.of(context).isCompact;
    return flapp.DashboardCard(
      key: const ValueKey('dashboard-status'),
      semanticLabel: context.l10n.status,
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          PositionedDirectional(
            end: -60,
            top: -95,
            child: flapp.ShapeBadge(
              shape: flapp.ShapeBadgeKind.cookie12Sided,
              color: colorScheme.primary.withValues(alpha: .07),
              size: 280,
            ),
          ),
          Padding(
            padding: flapp.dashboardCardPadding(
              flapp.DashboardDensityScope.of(context),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 14,
              children: [
                flapp.DashboardCardHeader(
                  glyph: flapp.AppGlyphs.status,
                  title: context.l10n.steamGames,
                  trailing: [
                    flapp.DashboardChip(
                      label: connected
                          ? context.l10n.connectedToSteam
                          : context.l10n.steamIsNotConnected,
                      tone: connected
                          ? flapp.DashboardChipTone.ok
                          : flapp.DashboardChipTone.warn,
                      dot: connected,
                    ),
                  ],
                ),
                Row(
                  spacing: 16,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 6,
                        children: [
                          Text(
                            game?.name ??
                                (connected
                                    ? context.l10n.steamLibrary
                                    : context.l10n.connectYourSteamLibrary),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style:
                                (compact
                                        ? ui.AppTextStyle.title2
                                        : ui.AppTextStyle.title1)
                                    .of(context, emphasized: true),
                          ),
                          Text(
                            game == null
                                ? (connected
                                      ? context.l10n.dashboardChooseGame
                                      : context.l10n.chooseASteamFolderFirst)
                                : game.isRunning
                                ? context.l10n.running
                                : context.l10n.recentlyPlayed,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: flapp.DashboardText.label(context),
                          ),
                        ],
                      ),
                    ),
                    Tooltip(
                      message: actionLabel,
                      child: Semantics(
                        button: true,
                        label: actionLabel,
                        child: ui.PressSurface(
                          key: game == null
                              ? null
                              : ValueKey('dashboard-game-${game.appId}'),
                          fill: colorScheme.primary,
                          shape: ui.AppShape.circle,
                          minimum: BoxConstraints.tightFor(
                            width: compact ? 64 : 76,
                            height: compact ? 64 : 76,
                          ),
                          onPressed: action,
                          child: Center(
                            child: ui.GlyphIcon(
                              !connected
                                  ? flapp.AppGlyphs.settings
                                  : game == null
                                  ? flapp.AppGlyphs.profiles
                                  : flapp.AppGlyphs.playPause(
                                      game.isRunning ? 1 : 0,
                                    ),
                              size: 30,
                              color: colorScheme.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (game != null)
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ui.MetaChip(
                        label: context.l10n.dashboardAppId('${game.appId}'),
                      ),
                      flapp.DashboardChip(
                        label: game.isInstalled
                            ? context.l10n.installed
                            : context.l10n.notInstalled,
                        tone: game.isInstalled
                            ? flapp.DashboardChipTone.ok
                            : flapp.DashboardChipTone.idle,
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _libraryOverviewCard() => flapp.DashboardCard(
    key: const ValueKey('dashboard-library-overview'),
    semanticLabel: context.l10n.gameLibraries,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        flapp.DashboardCardHeader(
          glyph: flapp.AppGlyphs.profiles,
          title: context.l10n.gameLibraries,
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Expanded(
              child: _libraryMetric(
                key: const ValueKey('dashboard-lua-library'),
                title: context.l10n.lua,
                count: lua.length,
                detail: context.l10n.enabled3('$enabledLua'),
                onTap: () => onLibrary(0),
              ),
            ),
            Expanded(
              child: _libraryMetric(
                key: const ValueKey('dashboard-steam-library'),
                title: context.l10n.steamGames,
                count: installed.length,
                detail: context.l10n.running2('${running.length}'),
                onTap: () => onLibrary(1),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _libraryMetric({
    required Key key,
    required String title,
    required int count,
    required String detail,
    required VoidCallback onTap,
  }) => flapp.DashboardBlock(
    key: key,
    radius: 16,
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
    onTap: onTap,
    semanticLabel: title,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: flapp.DashboardText.label(context),
        ),
        Text(
          flapp.dashboardCount(count),
          style: flapp.DashboardText.figure(context, ui.AppTextStyle.title1),
        ),
        Text(
          detail,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: flapp.DashboardText.label(context),
        ),
      ],
    ),
  );

  Widget _kernelTile() {
    final kernel = services.kernel.installed;
    final value = kernel.installed && kernel.enabled;
    final status = kernelError != null
        ? context.l10n.couldNotReadKernel
        : !kernelLoaded
        ? context.l10n.detectingKernel
        : !kernel.installed
        ? context.l10n.notInstalled
        : services.kernel.updateInfo?.hasUpdate == true
        ? context.l10n.kernelUpdateAvailable(
            services.kernel.updateInfo!.package.version,
          )
        : kernel.disabled
        ? context.l10n.disabled
        : kernel.entryState == InjectionEntryState.none
        ? context.l10n.kernelStateMissingEntry
        : kernel.entryState == InjectionEntryState.conflict
        ? context.l10n.kernelStateConflict
        : value
        ? context.l10n.configurationEnabled
        : context.l10n.disabled;
    return flapp.DashboardCard(
      key: const ValueKey('dashboard-kernel'),
      padding: EdgeInsets.zero,
      child: Center(
        child: flapp.DashboardSwitchRow(
          glyph: flapp.AppGlyphs.wrench,
          title: context.l10n.kernel,
          subtitle: kernel.installed
              ? '${kernel.version ?? context.l10n.unknownVersion} · $status'
              : status,
          value: value,
          color: Colors.transparent,
          showIcon: false,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          radius: 32,
          onTap: () => onFeature('kernel'),
          onChanged: kernel.installed
              ? onToggleKernel
              : (_) => onFeature('kernel'),
        ),
      ),
    );
  }

  Widget _cloudTile() {
    final status = services.cloud.status;
    final enabled = status.pluginInstalled && status.enabled;
    return flapp.DashboardCard(
      key: const ValueKey('dashboard-cloud'),
      padding: EdgeInsets.zero,
      child: Center(
        child: flapp.DashboardSwitchRow(
          glyph: flapp.AppGlyphs.cloudSync,
          title: context.l10n.cloudSaves,
          subtitle: !status.pluginInstalled
              ? context.l10n.notInstalled
              : status.pendingRestart
              ? context.l10n.cloudPendingRestart
              : enabled
              ? context.l10n.configurationEnabled
              : context.l10n.disabled,
          value: enabled,
          color: Colors.transparent,
          showIcon: false,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          radius: 32,
          onTap: () => onFeature('cloud'),
          onChanged: cloudCanToggle ? onToggleCloud : null,
        ),
      ),
    );
  }

  Widget _sourceCard() {
    final errors = sources
        .where(
          (source) =>
              source.enabled &&
              source.configurationComplete &&
              source.lastTestSucceeded == false,
        )
        .length;
    final pending = sources
        .where((source) => source.enabled && !source.configurationComplete)
        .length;
    return flapp.DashboardCard(
      key: const ValueKey('dashboard-content-sources'),
      onTap: () => onFeature('content_sources'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          flapp.DashboardCardHeader(
            glyph: flapp.AppGlyphs.link,
            title: context.l10n.contentSources,
            chevron: true,
            trailing: [
              if (subscriptions.isNotEmpty)
                flapp.DashboardIconButton(
                  glyph: flapp.AppGlyphs.refresh,
                  tooltip: context.l10n.updateCaches,
                  onPressed: onUpdateSources,
                ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 12,
            children: [
              Text(
                flapp.dashboardCount(sources.length),
                style: flapp.DashboardText.figure(
                  context,
                  ui.AppTextStyle.title1,
                ),
              ),
              Expanded(
                child: Text(
                  context.l10n.enabled4('$enabledSources'),
                  style: flapp.DashboardText.label(context),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (errors > 0)
                flapp.DashboardChip(
                  label: context.l10n.dashboardSourceErrors(errors),
                  tone: flapp.DashboardChipTone.warn,
                ),
              if (pending > 0)
                flapp.DashboardChip(
                  label: context.l10n.dashboardSourcesPending(pending),
                  tone: flapp.DashboardChipTone.warn,
                ),
              if (errors == 0 && pending == 0)
                flapp.DashboardChip(
                  label: enabledSources > 0
                      ? context.l10n.enabled
                      : context.l10n.disabled,
                  tone: enabledSources > 0
                      ? flapp.DashboardChipTone.ok
                      : flapp.DashboardChipTone.idle,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _toolsCard() => flapp.DashboardCard(
    key: const ValueKey('dashboard-tools'),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        flapp.DashboardCardHeader(
          glyph: flapp.AppGlyphs.tools,
          title: context.l10n.gameTools,
          trailing: [
            flapp.DashboardIconButton(
              glyph: flapp.AppGlyphs.chevronForward,
              tooltip: context.l10n.tools2,
              onPressed: () => onFeature('tools'),
            ),
          ],
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 700 ? 4 : 2;
            final items = [
              _toolTile(
                flapp.AppGlyphs.wrench,
                context.l10n.trainers,
                () => onFeature('trainers'),
                key: const ValueKey('dashboard-trainers'),
              ),
              _toolTile(
                flapp.AppGlyphs.link,
                context.l10n.onlineFixes,
                () => onFeature('onlinefix'),
                key: const ValueKey('dashboard-onlinefix'),
              ),
              _toolTile(
                flapp.AppGlyphs.star,
                context.l10n.achievements,
                () => onFeature('achievements'),
                key: const ValueKey('dashboard-achievements'),
              ),
              _toolTile(
                flapp.AppGlyphs.settings,
                context.l10n.settings,
                () => onFeature('settings'),
                key: const ValueKey('dashboard-tool-settings'),
              ),
            ];
            return Column(
              spacing: 8,
              children: [
                for (var start = 0; start < items.length; start += columns)
                  Row(
                    spacing: 8,
                    children: [
                      for (final item in items.skip(start).take(columns))
                        Expanded(child: item),
                    ],
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );

  Widget _toolTile(
    ui.Glyph glyph,
    String title,
    VoidCallback onTap, {
    Key? key,
  }) => ui.TonalButton(key: key, glyph: glyph, label: title, onPressed: onTap);

  Widget _tasksCard() {
    final task = activeTasks.firstOrNull;
    return flapp.DashboardCard(
      key: const ValueKey('dashboard-tasks'),
      onTap: onTasks,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          flapp.DashboardCardHeader(
            glyph: flapp.AppGlyphs.cloudDownload,
            title: context.l10n.tasks,
            chevron: true,
            leading: [
              if (activeTasks.isNotEmpty)
                flapp.DashboardChip(
                  label: flapp.dashboardCount(activeTasks.length),
                ),
            ],
          ),
          Text(
            task?.title ?? context.l10n.dashboardNoActiveTasks,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: flapp.DashboardText.rowTitle(context),
          ),
          if (task != null) ...[
            if (task.progress case final progress?)
              flapp.WavyProgressIndicator(
                key: const ValueKey('dashboard-task-progress'),
                value: progress,
              )
            else
              const ui.LinearProgressIndicator(
                key: ValueKey('dashboard-task-progress'),
              ),
            Text(
              task.cancellationRequested
                  ? context.l10n.cancelling2
                  : task.message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: flapp.DashboardText.label(context),
            ),
            if (!task.cancellationRequested)
              ui.TonalButton(
                glyph: flapp.AppGlyphs.close,
                label: context.l10n.cancelTask,
                onPressed: () => showAction(context, () async {
                  services.tasks.cancel(task.id);
                  if (task.actionId case final actionId?) {
                    await services.lanTransfer.cancelTask(actionId);
                  }
                }),
              ),
          ] else
            Text(
              context.l10n.viewTasks,
              style: flapp.DashboardText.label(context),
            ),
        ],
      ),
    );
  }

  Widget _recentCard() {
    final recent = playable
        .where(
          (game) =>
              hiddenPanels.contains('status') ||
              game.appId != currentGame?.appId,
        )
        .take(3);
    return flapp.DashboardCard(
      key: const ValueKey('dashboard-recent'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          flapp.DashboardCardHeader(
            glyph: flapp.AppGlyphs.clock,
            title: context.l10n.recentlyPlayed,
            trailing: [
              flapp.DashboardIconButton(
                glyph: flapp.AppGlyphs.chevronForward,
                tooltip: context.l10n.allGames,
                onPressed: () => onLibrary(1),
              ),
            ],
          ),
          if (recent.isEmpty)
            ui.TonalButton(
              glyph: flapp.AppGlyphs.profiles,
              label: context.l10n.openLibrary,
              onPressed: () => onLibrary(1),
            ),
          for (final game in recent) _recentGame(game),
        ],
      ),
    );
  }

  Widget _recentGame(GameEntry game) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: flapp.DashboardBlock(
      key: ValueKey('dashboard-recent-game-${game.appId}'),
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      onTap: () => onGameAction(game),
      semanticLabel: game.name,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 66,
              height: 28,
              child: NetworkCoverImage(
                settings: services.settings,
                appId: game.appId,
                url: game.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const ui.GlyphIcon(flapp.AppGlyphs.profiles, size: 18),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              game.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ui.AppTextStyle.subheadline.of(context, emphasized: true),
            ),
          ),
          ui.GlyphIcon(
            flapp.AppGlyphs.playPause(game.isRunning ? 1 : 0),
            size: 20,
          ),
        ],
      ),
    ),
  );
}
