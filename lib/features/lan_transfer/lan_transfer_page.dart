import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/dialogs.dart' as appui;
import 'package:fl_steam_lua/app/presentation/routes.dart' as appui;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../core/game_entry.dart';
import '../../core/settings_store.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'lan_transfer_models.dart';
import 'lan_transfer_service.dart';
import 'lan_transfer_settings_sheet.dart';
import 'lan_transfer_widgets.dart';

Future<TransferSession?> showLanTransferSendSheet(
  BuildContext context, {
  required LanTransferService service,
  required SettingsStore settings,
  required GameEntry game,
  String? initialPeerId,
}) => ui.showModalSideSheet<TransferSession>(
  context: context,
  builder: (_) => _SendGameSheet(
    service: service,
    settings: settings,
    game: game,
    initialPeerId: initialPeerId,
  ),
);

Future<TransferSession?> showLanTransferReceiveSheet(
  BuildContext context, {
  required LanTransferService service,
  required LanTransferOffer offer,
}) => ui.showModalSideSheet<TransferSession>(
  context: context,
  builder: (_) => _ReceiveOfferSheet(service: service, offer: offer),
);

Future<void> openLanTransferSessionPage(
  BuildContext context, {
  required LanTransferService service,
  required SettingsStore settings,
  required TransferSession session,
  bool singleDevice = false,
}) => Navigator.of(context).push(
  appui.buildAppPageRoute<void>(
    context: context,
    builder: (_) => LanTransferSessionPage(
      service: service,
      settings: settings,
      session: session,
      singleDevice: singleDevice,
    ),
    reduceMotion: MediaQuery.disableAnimationsOf(context),
  ),
);

class LanTransferSessionPage extends StatelessWidget {
  const LanTransferSessionPage({
    super.key,
    required this.service,
    required this.settings,
    required this.session,
    this.singleDevice = false,
  });

  final LanTransferService service;
  final SettingsStore settings;
  final TransferSession session;
  final bool singleDevice;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) {
      final live =
          service.sessions
              .where((value) => value.id == session.id)
              .firstOrNull ??
          session;
      final batch = live.belongsToSendBatch
          ? service.batch(live.batchId!)
          : null;
      if (!singleDevice && batch != null && batch.deviceCount > 1) {
        return LanTransferBatchPage(
          service: service,
          settings: settings,
          batchId: batch.id,
        );
      }
      final running =
          live.status == TransferSessionStatus.queued ||
          live.status == TransferSessionStatus.preparing ||
          live.status == TransferSessionStatus.transferring ||
          live.status == TransferSessionStatus.paused ||
          live.status == TransferSessionStatus.waitingForApproval ||
          live.status == TransferSessionStatus.verifying ||
          live.status == TransferSessionStatus.waitingForSteamExit;
      return flapp.AppScaffold(
        title: live.gameName,
        actions: [
          if (singleDevice && batch != null && batch.deviceCount > 1)
            flapp.DashboardIconButton(
              glyph: flapp.AppGlyphs.devices,
              tooltip: context.l10n.lanBatchDetails,
              onPressed: () => openLanTransferSessionPage(
                context,
                service: service,
                settings: settings,
                session: live,
              ),
            ),
          if (live.direction == TransferDirection.send &&
              (live.status == TransferSessionStatus.queued ||
                  live.status == TransferSessionStatus.preparing ||
                  live.status == TransferSessionStatus.transferring ||
                  live.status == TransferSessionStatus.paused ||
                  live.canRetry))
            TransferPauseButton(
              session: live,
              onPause: () => service.pause(live.id),
              onResume: () => service.resume(live.id),
            ),
          if (running)
            flapp.DashboardIconButton(
              glyph: flapp.AppGlyphs.close,
              tooltip: context.l10n.lanCancelTransfer,
              onPressed: () => service.cancel(live.id),
            ),
        ],
        body: ListView(
          padding: ui.Scrollbar.pageContentPadding(
            context,
            top: flapp.pageContentTopInset,
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            TransferHero(
              session: live,
              settings: settings,
              onPause: live.direction == TransferDirection.send
                  ? () => service.pause(live.id)
                  : null,
              onResume: live.direction == TransferDirection.send
                  ? () => service.resume(live.id)
                  : null,
              onCancel: () => service.cancel(live.id),
            ),
            const SizedBox(height: 18),
            ui.generateSection(
              title: context.l10n.lanTransfer,
              items: [
                ui.DecorationListItem(
                  leading: const ui.GlyphIcon(
                    flapp.AppGlyphs.devices,
                    size: 20,
                  ),
                  title: Text(
                    live.direction == TransferDirection.send
                        ? context.l10n.lanSendToLan
                        : context.l10n.lanReceiveTransfer,
                  ),
                  subtitle: Text(
                    context.l10n.lanTransferFromDevice(live.peer.alias),
                  ),
                ),
                if (live.targetLibraryRoot case final target?)
                  ui.DecorationListItem(
                    leading: const ui.GlyphIcon(
                      flapp.AppGlyphs.resources,
                      size: 20,
                    ),
                    title: Text(context.l10n.lanDestinationLibrary),
                    subtitle: SelectableText(target),
                  ),
                ui.DecorationListItem(
                  leading: const ui.GlyphIcon(flapp.AppGlyphs.speed, size: 20),
                  title: Text(context.l10n.lanNetworkSpeed),
                  subtitle: Text(
                    '${formatTransferSpeed(live.speed)} · ${context.l10n.lanPeakSpeed} ${formatTransferSpeed(live.peakSpeed)}',
                  ),
                ),
                if (live.totalChunks > 0)
                  ui.DecorationListItem(
                    leading: const ui.GlyphIcon(
                      flapp.AppGlyphs.layers,
                      size: 20,
                    ),
                    title: Text(context.l10n.lanChunkProgress),
                    subtitle: Text(
                      '${live.completedChunks}/${live.totalChunks} · ${context.l10n.lanCachedChunks} ${live.cachedChunks}',
                    ),
                  ),
              ],
              footer:
                  live.direction == TransferDirection.receive &&
                      live.status == TransferSessionStatus.completed
                  ? context.l10n.lanSteamRestartNotice
                  : null,
            ),
            if (live.patchFiles.isNotEmpty) ...[
              const SizedBox(height: 18),
              ui.generateSection(
                title: context.l10n.lanPatchedFiles,
                items: [
                  for (final file in live.patchFiles)
                    ui.DecorationListItem(
                      leading: const ui.GlyphIcon(
                        flapp.AppGlyphs.warning,
                        size: 20,
                      ),
                      title: Text(file.relativePath),
                      subtitle: Text(
                        '${formatTransferBytes(file.actualSize)} · ${file.reason == 'size' ? context.l10n.lanFileSizeDiffers : context.l10n.lanContentDiffers}',
                      ),
                      trailing: Text(formatTransferBytes(file.expectedSize)),
                    ),
                ],
              ),
            ],
          ],
        ),
      );
    },
  );
}

class LanTransferBatchPage extends StatefulWidget {
  const LanTransferBatchPage({
    super.key,
    required this.service,
    required this.settings,
    required this.batchId,
  });

  final LanTransferService service;
  final SettingsStore settings;
  final String batchId;

  @override
  State<LanTransferBatchPage> createState() => _LanTransferBatchPageState();
}

class _LanTransferBatchPageState extends State<LanTransferBatchPage> {
  static final _pauseGlyph = flapp.AppGlyphs.playPause(1);
  static final _resumeGlyph = flapp.AppGlyphs.playPause(0);
  bool _busy = false;

  Future<void> _control(Future<BatchActionResult> Function() action) async {
    setState(() => _busy = true);
    try {
      final result = await action();
      if (!mounted || result.errors.isEmpty) return;
      final names = {
        for (final session in widget.service.batchSessions(widget.batchId))
          session.id: session.peer.alias,
      };
      appui.showAppError(
        context,
        result.errors
            .map(
              (error) => context.l10n.lanBatchActionError(
                names[error.sessionId] ?? error.sessionId,
                error.error,
              ),
            )
            .join('\n'),
      );
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.service,
    builder: (context, _) {
      final batch = widget.service.batch(widget.batchId);
      if (batch == null) {
        return flapp.AppScaffold(
          title: context.l10n.lanTransfer,
          body: ui.NullStatus(
            label: context.l10n.lanHistoryEmpty,
            illustration: flapp.AppIllustration.data,
          ),
        );
      }
      return flapp.AppScaffold(
        title: context.l10n.lanBatchTitle(batch.gameName, batch.deviceCount),
        actions: [
          if (!batch.isFinished) ...[
            flapp.DashboardIconButton(
              glyph: _pauseGlyph,
              tooltip: context.l10n.lanPauseBatch,
              onPressed: !_busy && batch.canPause
                  ? () => _control(() => widget.service.pauseBatch(batch.id))
                  : null,
            ),
            flapp.DashboardIconButton(
              glyph: _resumeGlyph,
              tooltip: context.l10n.lanResumeBatch,
              onPressed: !_busy && batch.canResume
                  ? () => _control(() => widget.service.resumeBatch(batch.id))
                  : null,
            ),
          ],
          if (batch.failedCount > 0 || batch.rejectedCount > 0)
            flapp.DashboardIconButton(
              glyph: flapp.AppGlyphs.refresh,
              tooltip: context.l10n.lanRetryFailedDevices,
              onPressed: _busy
                  ? null
                  : () => _control(
                      () => widget.service.retryFailedBatch(batch.id),
                    ),
            ),
          if (!batch.isFinished)
            flapp.DashboardIconButton(
              glyph: flapp.AppGlyphs.close,
              tooltip: context.l10n.lanCancelBatch,
              onPressed: _busy
                  ? null
                  : () => _control(() => widget.service.cancelBatch(batch.id)),
            ),
        ],
        body: ListView(
          padding: ui.Scrollbar.pageContentPadding(
            context,
            top: flapp.pageContentTopInset,
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            ui.generateSection(
              items: [
                ui.DecorationListItem(
                  leading: const ui.GlyphIcon(flapp.AppGlyphs.wifi, size: 20),
                  title: Text(context.l10n.lanBatchTotalSpeed),
                  trailing: Text(formatTransferSpeed(batch.speed)),
                ),
                ui.DecorationListItem(
                  leading: const ui.GlyphIcon(
                    flapp.AppGlyphs.devices,
                    size: 20,
                  ),
                  title: Text(
                    context.l10n.lanBatchSummary(
                      batch.completedCount,
                      batch.activeCount,
                      batch.failedCount,
                      batch.rejectedCount,
                      batch.cancelledCount,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ui.LinearProgressIndicator(
                      value: batch.progress,
                      minHeight: 5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            ui.generateSection(
              title: context.l10n.lanBatchDevices,
              items: [
                for (final session in batch.sessions)
                  _BatchDeviceRow(
                    session: session,
                    service: widget.service,
                    settings: widget.settings,
                    enabled: !_busy,
                  ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

class _BatchDeviceRow extends StatelessWidget {
  const _BatchDeviceRow({
    required this.session,
    required this.service,
    required this.settings,
    required this.enabled,
  });

  final TransferSession session;
  final LanTransferService service;
  final SettingsStore settings;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final showToggle =
        session.status == TransferSessionStatus.queued ||
        session.status == TransferSessionStatus.preparing ||
        session.status == TransferSessionStatus.transferring ||
        session.status == TransferSessionStatus.paused ||
        session.canRetry;
    void open() => unawaited(
      openLanTransferSessionPage(
        context,
        service: service,
        settings: settings,
        session: session,
        singleDevice: true,
      ),
    );
    return ui.DecorationListItem(
      key: ValueKey('lan-batch-device-${session.id}'),
      leading: const ui.GlyphIcon(flapp.AppGlyphs.devices, size: 20),
      title: Text(session.peer.alias),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(TransferHero.statusLabel(context, session)),
          if (session.error case final error?)
            Text('$error', maxLines: 2, overflow: TextOverflow.ellipsis),
          Text(
            '${formatTransferBytes(session.transferredBytes)} / ${formatTransferBytes(session.totalBytes)} · ${formatTransferSpeed(session.speed)}',
          ),
        ],
      ),
      onPressed: open,
      trailing: ui.TonalButtonGroup(
        children: [
          if (showToggle)
            TransferPauseButton(
              session: session,
              onPause: enabled ? () => service.pause(session.id) : null,
              onResume: enabled ? () => service.resume(session.id) : null,
            ),
          if (!session.isTerminal)
            flapp.DashboardIconButton(
              glyph: flapp.AppGlyphs.close,
              tooltip: context.l10n.lanCancelTransfer,
              onPressed: enabled
                  ? () async {
                      try {
                        await service.cancel(session.id);
                      } catch (error) {
                        if (context.mounted) appui.showAppError(context, error);
                      }
                    }
                  : null,
            ),
          flapp.DashboardIconButton(
            glyph: flapp.AppGlyphs.chevronForward,
            tooltip: context.l10n.lanDeviceDetails,
            onPressed: open,
          ),
        ],
      ),
    );
  }
}

class LanTransferPage extends StatefulWidget {
  const LanTransferPage({
    super.key,
    required this.service,
    required this.settings,
    required this.games,
  });

  final LanTransferService service;
  final SettingsStore settings;
  final List<GameEntry> games;

  @override
  State<LanTransferPage> createState() => _LanTransferPageState();
}

class _LanTransferPageState extends State<LanTransferPage> {
  bool _changingReceive = false;
  bool _clearingHistory = false;
  late final PageController _sectionController = PageController();
  int _section = 0;

  LanTransferService get service => widget.service;

  @override
  void initState() {
    super.initState();
    service.addListener(_changed);
    unawaited(
      service.ensureStarted().catchError((Object error) {
        if (mounted) appui.showAppError(context, error);
      }),
    );
  }

  @override
  void didUpdateWidget(LanTransferPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.service != service) {
      oldWidget.service.removeListener(_changed);
      service.addListener(_changed);
    }
  }

  @override
  void dispose() {
    _sectionController.dispose();
    service.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _setReceive(bool enabled) async {
    setState(() => _changingReceive = true);
    try {
      await service.setReceiveEnabled(enabled);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _changingReceive = false);
    }
  }

  Future<void> _clearHistory({Iterable<String>? sessionIds}) async {
    setState(() => _clearingHistory = true);
    try {
      await service.clearHistory(sessionIds: sessionIds);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _clearingHistory = false);
    }
  }

  Future<void> _addDevice() async {
    final peer = await ui.showFormSheet<LanPeer>(
      context: context,
      builder: (_) => _AddDeviceSheet(service: service),
    );
    if (peer != null && mounted) {
      appui.showAppSuccess(
        context,
        '${context.l10n.lanConnectDevice} · ${peer.alias}',
      );
    }
  }

  Future<void> _chooseGame(LanPeer peer) async {
    final game = await ui.showModalSideSheet<GameEntry>(
      context: context,
      builder: (_) => _GamePickerSheet(games: widget.games),
    );
    if (game == null || !mounted) return;
    final session = await showLanTransferSendSheet(
      context,
      service: service,
      settings: widget.settings,
      game: game,
      initialPeerId: peer.fingerprint,
    );
    if (session != null && mounted) {
      await openLanTransferSessionPage(
        context,
        service: service,
        settings: widget.settings,
        session: session,
      );
    }
  }

  Future<void> _openOffer(LanTransferOffer offer) async {
    final session = await showLanTransferReceiveSheet(
      context,
      service: service,
      offer: offer,
    );
    if (session != null && mounted) {
      await openLanTransferSessionPage(
        context,
        service: service,
        settings: widget.settings,
        session: session,
      );
    }
  }

  Future<void> _forgetPeer(LanPeer peer) async {
    await service.forgetPeer(peer.fingerprint);
    if (mounted) {
      appui.showAppSuccess(
        context,
        '${context.l10n.lanForgetDevice} · ${peer.alias}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final batches = service.sendBatches
        .where((batch) => batch.deviceCount > 1)
        .toList();
    final batchIds = batches.map((batch) => batch.id).toSet();
    final activeBatches = batches.where((batch) => !batch.isFinished).toList();
    final active = service.activeSessions
        .where(
          (session) =>
              !session.belongsToSendBatch ||
              !batchIds.contains(session.batchId),
        )
        .toList();
    final pending = service.offers;
    final recent = service.sessions
        .where(
          (session) =>
              (!session.belongsToSendBatch ||
                  !batchIds.contains(session.batchId)) &&
              session.isTerminal,
        )
        .take(8)
        .toList();
    return flapp.AppScaffold(
      title: context.l10n.lanTransfer,
      actions: [
        flapp.DashboardIconButton(
          key: const ValueKey('lan-clear-history'),
          glyph: flapp.AppGlyphs.broom,
          tooltip: context.l10n.lanClearHistory,
          onPressed: service.hasClearableHistory && !_clearingHistory
              ? _clearHistory
              : null,
        ),
        flapp.DashboardIconButton(
          glyph: flapp.AppGlyphs.refresh,
          tooltip: context.l10n.lanRefreshDevices,
          onPressed: () {
            unawaited(service.ensureStarted());
          },
        ),
        flapp.DashboardIconButton(
          glyph: flapp.AppGlyphs.add,
          tooltip: context.l10n.lanAddDevice,
          onPressed: _addDevice,
        ),
      ],
      body: ListView(
        padding: ui.Scrollbar.pageContentPadding(
          context,
          top: flapp.pageContentTopInset,
          bottom: 24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          ui.generateSection(
            title: context.l10n.lanTransferSettings,
            items: [
              ui.DecorationListItem(
                key: const ValueKey('lan-transfer-settings'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.settings, size: 20),
                title: Text(context.l10n.lanConnectionSettings),
                subtitle: Text(service.transferSettings.displayName),
                onPressed: () =>
                    showLanTransferSettingsSheet(context, service: service),
              ),
              ui.DecorationListItem(
                key: const ValueKey('lan-receive-switch'),
                leading: ui.GlyphIcon(
                  service.receiveEnabled
                      ? flapp.AppGlyphs.wifi
                      : flapp.AppGlyphs.wifiOff,
                  size: 20,
                ),
                title: Text(context.l10n.allowLanTransfers),
                subtitle: Text(
                  service.receiveEnabled
                      ? context.l10n.lanReceiveEnabled
                      : context.l10n.allowLanTransfersDescription,
                ),
                onPressed: _changingReceive
                    ? null
                    : () => _setReceive(!service.receiveEnabled),
                trailing: ui.Switch(
                  value: service.receiveEnabled,
                  semanticLabel: context.l10n.allowLanTransfers,
                  onChanged: _changingReceive ? null : _setReceive,
                ),
              ),
              if (service.networkError case final error?)
                ui.DecorationListItem(
                  leading: const ui.GlyphIcon(
                    flapp.AppGlyphs.warning,
                    size: 20,
                  ),
                  title: Text(context.l10n.lanNearbyDevices),
                  subtitle: SelectableText(error),
                ),
              _ChunkCacheRow(service: service),
            ],
          ),
          if (active.isNotEmpty || activeBatches.isNotEmpty) ...[
            const SizedBox(height: 18),
            ui.generateSection(
              title: context.l10n.lanActiveTransfer,
              items: [
                for (final batch in activeBatches)
                  _BatchSummaryRow(
                    batch: batch,
                    service: service,
                    settings: widget.settings,
                  ),
                for (final session in active)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GestureDetector(
                      onTap: () => openLanTransferSessionPage(
                        context,
                        service: service,
                        settings: widget.settings,
                        session: session,
                      ),
                      child: TransferHero(
                        session: session,
                        settings: widget.settings,
                        onPause: session.direction == TransferDirection.send
                            ? () => service.pause(session.id)
                            : null,
                        onResume: session.direction == TransferDirection.send
                            ? () => service.resume(session.id)
                            : null,
                        onCancel: () => service.cancel(session.id),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (pending.isNotEmpty) ...[
            const SizedBox(height: 18),
            ui.generateSection(
              title: context.l10n.lanReceiveTransfer,
              items: [
                for (final offer in pending)
                  ui.DecorationListItem(
                    leading: const ui.GlyphIcon(
                      flapp.AppGlyphs.cloudDownload,
                      size: 20,
                    ),
                    title: Text(offer.gameName),
                    subtitle: Text(
                      '${context.l10n.lanTransferFromDevice(offer.peer.alias)} · ${formatTransferBytes(offer.selectedBytes)}',
                    ),
                    onPressed: () => _openOffer(offer),
                    trailing: ui.TonalButton(
                      size: ui.TonalButtonSize.compact,
                      label: context.l10n.lanAccept,
                      glyph: flapp.AppGlyphs.check,
                      onPressed: () => _openOffer(offer),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          ui.SegmentedControl<int>(
            segments: [
              (0, context.l10n.lanNearbyDevices),
              (1, context.l10n.lanRecentTransfers),
            ],
            value: _section,
            onChanged: (value) {
              setState(() => _section = value);
              _sectionController.animateToPage(
                value,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
              );
            },
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 420,
            child: PageView(
              controller: _sectionController,
              onPageChanged: (value) => setState(() => _section = value),
              children: [
                _buildNearbyPage(),
                _buildHistoryPage(
                  recent,
                  batches.where((batch) => batch.isFinished).take(8).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNearbyPage() => service.peers.isEmpty
      ? ui.NullStatus(
          label: context.l10n.lanNoDevices,
          description: context.l10n.lanNoDevicesDescription,
          illustration: flapp.AppIllustration.data,
          action: ui.TonalButton(
            label: context.l10n.lanAddDevice,
            glyph: flapp.AppGlyphs.add,
            onPressed: _addDevice,
          ),
        )
      : ListView(
          padding: EdgeInsets.zero,
          children: [
            ui.generateSection(
              items: [
                for (final peer in service.peers)
                  ui.DecorationListItem(
                    leading: ui.GlyphIcon(
                      peer.trusted
                          ? flapp.AppGlyphs.verified
                          : flapp.AppGlyphs.devices,
                      size: 20,
                    ),
                    title: Text(peer.alias),
                    subtitle: Text(
                      '${peer.address}:${peer.port} · ${peer.trusted ? context.l10n.lanTrusted : context.l10n.lanUntrusted}',
                    ),
                    onPressed: () => _chooseGame(peer),
                    trailing: ui.PopupAnchor(
                      targetBuilder: (open) => IconButton(
                        tooltip: context.l10n.manage2(peer.alias),
                        onPressed: open,
                        icon: const ui.GlyphIcon(
                          flapp.AppGlyphs.more,
                          size: 20,
                        ),
                      ),
                      popupBuilder: (_) => ui.PopupMenu(
                        items: [
                          ui.PopupMenuItem(
                            label: context.l10n.lanSendGame,
                            glyph: flapp.AppGlyphs.send,
                            onPressed: () => _chooseGame(peer),
                          ),
                          if (peer.trusted)
                            ui.PopupMenuItem(
                              label: context.l10n.lanForgetDevice,
                              glyph: flapp.AppGlyphs.delete,
                              danger: true,
                              onPressed: () => _forgetPeer(peer),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
              footer: context.l10n.lanNearbyDevicesDescription,
            ),
          ],
        );

  Widget _buildHistoryPage(
    List<TransferSession> recent,
    List<SessionBatch> batches,
  ) => ListView(
    padding: EdgeInsets.zero,
    children: [
      ui.generateAnimatedSection(
        items: [
          if (recent.isEmpty && batches.isEmpty)
            ui.DecorationListItem(
              key: const ValueKey('lan-history-empty'),
              leading: const ui.GlyphIcon(flapp.AppGlyphs.clock, size: 20),
              title: Text(context.l10n.lanHistoryEmpty),
            ),
          for (final batch in batches)
            _BatchSummaryRow(
              key: ValueKey('lan-history-batch-${batch.id}'),
              batch: batch,
              service: service,
              settings: widget.settings,
              onClearHistory: _clearingHistory
                  ? null
                  : () => _clearHistory(
                      sessionIds: batch.sessions.map((session) => session.id),
                    ),
            ),
          for (final session in recent)
            ui.DecorationListItem(
              key: ValueKey('lan-history-row-${session.id}'),
              leading: ui.GlyphIcon(
                session.direction == TransferDirection.send
                    ? flapp.AppGlyphs.upload
                    : flapp.AppGlyphs.cloudDownload,
                size: 20,
              ),
              title: Text(session.gameName),
              subtitle: Text(
                '${session.peer.alias} · ${formatTransferBytes(session.transferredBytes)}',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  flapp.DashboardIconButton(
                    key: ValueKey('lan-clear-history-${session.id}'),
                    glyph: flapp.AppGlyphs.delete,
                    tooltip: context.l10n.lanRemoveHistoryRecord,
                    onPressed:
                        service.canClearHistory(session) && !_clearingHistory
                        ? () => _clearHistory(sessionIds: [session.id])
                        : null,
                  ),
                  const SizedBox(width: 8),
                  ui.MetaChip(
                    label: switch (session.status) {
                      TransferSessionStatus.completed =>
                        context.l10n.lanCompleted,
                      TransferSessionStatus.rejected =>
                        context.l10n.lanRejected,
                      TransferSessionStatus.cancelled =>
                        context.l10n.lanCancelled,
                      _ => context.l10n.lanFailed,
                    },
                  ),
                ],
              ),
              onPressed: () => openLanTransferSessionPage(
                context,
                service: service,
                settings: widget.settings,
                session: session,
              ),
            ),
        ],
        footer: context.l10n.lanSteamRestartNotice,
      ),
    ],
  );
}

class _BatchSummaryRow extends StatelessWidget {
  const _BatchSummaryRow({
    super.key,
    required this.batch,
    required this.service,
    required this.settings,
    this.onClearHistory,
  });

  final SessionBatch batch;
  final LanTransferService service;
  final SettingsStore settings;
  final VoidCallback? onClearHistory;

  @override
  Widget build(BuildContext context) => ui.DecorationListItem(
    leading: const ui.GlyphIcon(flapp.AppGlyphs.devices, size: 20),
    title: Text(context.l10n.lanBatchTitle(batch.gameName, batch.deviceCount)),
    subtitle: Text(
      context.l10n.lanBatchSummary(
        batch.completedCount,
        batch.activeCount,
        batch.failedCount,
        batch.rejectedCount,
        batch.cancelledCount,
      ),
    ),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (batch.isFinished) ...[
          flapp.DashboardIconButton(
            key: ValueKey('lan-clear-history-batch-${batch.id}'),
            glyph: flapp.AppGlyphs.delete,
            tooltip: context.l10n.lanRemoveHistoryRecord,
            onPressed: onClearHistory,
          ),
          const SizedBox(width: 8),
        ],
        Text(formatTransferSpeed(batch.speed)),
      ],
    ),
    onPressed: () => openLanTransferSessionPage(
      context,
      service: service,
      settings: settings,
      session: batch.sessions.first,
    ),
  );
}

class _GamePickerSheet extends StatefulWidget {
  const _GamePickerSheet({required this.games});

  final List<GameEntry> games;

  @override
  State<_GamePickerSheet> createState() => _GamePickerSheetState();
}

class _GamePickerSheetState extends State<_GamePickerSheet> {
  late final flapp.AppBarSearchState _search = flapp.AppBarSearchState(
    onSearch: (value) => setState(() => _query = value),
  );
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final games = widget.games
        .where(
          (game) =>
              game.isInstalled &&
              game.installPath != null &&
              game.name.toLowerCase().contains(_query.toLowerCase()),
        )
        .toList();
    return flapp.SideSheetScaffold(
      title: context.l10n.lanSendGame,
      searchState: _search,
      body: ui.NullStatusSwitcher(
        isEmpty: games.isEmpty,
        nullStatus: ui.NullStatus(
          label: _query.isEmpty
              ? context.l10n.noInstalledGamesToTransfer
              : context.l10n.noSearchResults,
          description: _query.isEmpty
              ? context.l10n.installGameBeforeTransfer
              : null,
          illustration: flapp.AppIllustration.steam,
        ),
        child: ListView.separated(
          padding: EdgeInsets.fromLTRB(
            16,
            flapp.SideSheetScaffold.headerHeight + 16,
            16,
            24 + MediaQuery.paddingOf(context).bottom,
          ),
          itemCount: games.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final game = games[index];
            return ui.Card(
              padding: const EdgeInsets.all(14),
              onPressed: () => Navigator.pop(context, game),
              child: Row(
                children: [
                  const ui.GlyphIcon(flapp.AppGlyphs.profiles, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          game.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.listTitleStyle,
                        ),
                        Text(
                          'AppID ${game.appId} · ${formatTransferBytes(game.sizeOnDisk)}',
                          style: ui.AppTextStyle.caption1.of(context),
                        ),
                      ],
                    ),
                  ),
                  const ui.GlyphIcon(flapp.AppGlyphs.chevronForward, size: 18),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SendGameSheet extends StatefulWidget {
  const _SendGameSheet({
    required this.service,
    required this.settings,
    required this.game,
    this.initialPeerId,
  });

  final LanTransferService service;
  final SettingsStore settings;
  final GameEntry game;
  final String? initialPeerId;

  @override
  State<_SendGameSheet> createState() => _SendGameSheetState();
}

class _SendGameSheetState extends State<_SendGameSheet> {
  LanTransferPlanSummary? _plan;
  Object? _error;
  final Set<String> _peerIds = {};
  final Set<String> _extraIds = {};
  bool _sending = false;
  bool _sent = false;
  bool _compressionEnabled = false;

  LanTransferService get service => widget.service;

  @override
  void initState() {
    super.initState();
    if (widget.initialPeerId case final peerId?) _peerIds.add(peerId);
    service.tasks.addListener(_taskChanged);
    service.addListener(_taskChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_prepare());
    });
  }

  void _taskChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    service.tasks.removeListener(_taskChanged);
    service.removeListener(_taskChanged);
    final plan = _plan;
    if (plan != null && !_sent && !_sending) {
      unawaited(service.discardPlan(plan.planId));
    }
    super.dispose();
  }

  Future<void> _prepare() async {
    try {
      final plan = await service.tasks.run(
        context.l10n.lanPreparing,
        (task) => service.prepare(widget.game, task: task),
        appId: widget.game.appId,
      );
      if (!mounted) {
        await service.discardPlan(plan.planId);
        return;
      }
      setState(() {
        _plan = plan;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _send() async {
    final plan = _plan;
    final peers = service.peers
        .where((value) => _peerIds.contains(value.fingerprint))
        .toList();
    if (plan == null || peers.isEmpty || _sending) return;
    final noSelectedFiles = context.l10n.lanNoSelectedFiles;
    setState(() => _sending = true);
    try {
      if (plan.officialFiles == 0 &&
          plan.patchedFiles.isEmpty &&
          plan.manifestFiles == 0 &&
          _extraIds.isEmpty) {
        throw StateError(noSelectedFiles);
      }
      final session = peers.length == 1
          ? await service.send(
              peers.single,
              plan,
              _extraIds,
              compressionEnabled: _compressionEnabled,
            )
          : (await service.sendBatch(
              peers,
              plan,
              _extraIds,
              compressionEnabled: _compressionEnabled,
            )).sessions.first;
      _sent = true;
      if (mounted) Navigator.pop(context, session);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      } else if (!_sent) {
        await service.discardPlan(plan.planId);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    final peers = service.peers;
    final task = service.tasks.tasks.firstOrNull;
    final selectedPeers = peers
        .where((peer) => _peerIds.contains(peer.fingerprint))
        .toList();
    final extraEntries =
        plan?.optionalFiles ?? const <LanTransferOptionalFile>[];
    return flapp.SideSheetScaffold(
      title: context.l10n.lanSendGame,
      body: _error != null
          ? ui.NullStatus(
              label: context.l10n.lanFailed,
              description: '$_error',
              illustration: flapp.AppIllustration.error,
            )
          : plan == null
          ? Center(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const ui.ActivityIndicator.page(),
                    const SizedBox(height: 18),
                    Text(
                      task?.message.isNotEmpty == true
                          ? task!.message
                          : context.l10n.lanPreparing,
                      textAlign: TextAlign.center,
                      style: ui.AppTextStyle.subheadline.of(context),
                    ),
                    const SizedBox(height: 12),
                    ui.LinearProgressIndicator(
                      value: task?.progress,
                      minHeight: 5,
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                flapp.SideSheetScaffold.headerHeight + 16,
                16,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                ui.generateSection(
                  title: context.l10n.lanChooseDevices,
                  items: [
                    for (final peer in peers)
                      ui.DecorationListItem(
                        key: ValueKey('lan-peer-${peer.fingerprint}'),
                        leading: const ui.GlyphIcon(
                          flapp.AppGlyphs.devices,
                          size: 20,
                        ),
                        title: Text(peer.alias),
                        subtitle: Text(peer.address),
                        isSelected: _peerIds.contains(peer.fingerprint),
                        trailing: SizedBox.square(
                          dimension: ui.SelectionCheck.size,
                          child: _peerIds.contains(peer.fingerprint)
                              ? const ui.SelectionCheck()
                              : null,
                        ),
                        onPressed: _sending
                            ? null
                            : () => setState(() {
                                if (!_peerIds.add(peer.fingerprint)) {
                                  _peerIds.remove(peer.fingerprint);
                                }
                              }),
                      ),
                    if (peers.isEmpty)
                      ui.DecorationListItem(
                        leading: const ui.GlyphIcon(
                          flapp.AppGlyphs.wifiOff,
                          size: 20,
                        ),
                        title: Text(context.l10n.lanNoDevices),
                        subtitle: Text(context.l10n.lanNoDevicesDescription),
                      ),
                  ],
                  footer: peers.isEmpty
                      ? null
                      : context.l10n.lanSelectedDevices(selectedPeers.length),
                ),
                const SizedBox(height: 18),
                ui.generateSection(
                  title: context.l10n.lanContentToTransfer,
                  items: [
                    ui.DecorationListItem(
                      leading: const ui.GlyphIcon(
                        flapp.AppGlyphs.layers,
                        size: 20,
                      ),
                      title: Text(context.l10n.lanCompressionEnabled),
                      subtitle: Text(context.l10n.lanCompressionDescription),
                      trailing: ui.Switch(
                        value: _compressionEnabled,
                        semanticLabel: context.l10n.lanCompressionEnabled,
                        onChanged: _sending
                            ? null
                            : (value) =>
                                  setState(() => _compressionEnabled = value),
                      ),
                    ),
                    if (plan.patchedFiles.isNotEmpty)
                      ui.DecorationListItem(
                        leading: const ui.GlyphIcon(
                          flapp.AppGlyphs.warning,
                          size: 20,
                        ),
                        title: Text(context.l10n.lanPatchedFiles),
                        subtitle: Text(context.l10n.lanPatchedCandidateHint),
                        trailing: Text(
                          '${plan.patchedFiles.length} · ${formatTransferBytes(plan.patchedBytes)}',
                        ),
                        onPressed: () => _showPatchedFiles(plan.patchedFiles),
                      ),
                    _ComponentRow(
                      glyph: flapp.AppGlyphs.verified,
                      title: context.l10n.lanOfficialFiles,
                      count: plan.officialFiles,
                      bytes: plan.officialBytes,
                      required: true,
                    ),
                    _ComponentRow(
                      glyph: flapp.AppGlyphs.code,
                      title: context.l10n.lanLuaAndManifests,
                      count: plan.manifestFiles + (plan.luaAvailable ? 1 : 0),
                      bytes: plan.manifestBytes,
                      required: true,
                      extraText: plan.luaAvailable
                          ? '${widget.game.appId}.lua${plan.luaEnabled ? '' : ' · ${context.l10n.luaDisabled}'}'
                          : null,
                    ),
                  ],
                  footer: extraEntries.isEmpty
                      ? context.l10n.lanSteamRestartNotice
                      : null,
                ),
                if (extraEntries.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  ui.generateSection(
                    title: context.l10n.lanExtraFiles,
                    items: [
                      ui.DecorationListItem(
                        leading: const ui.GlyphIcon(
                          flapp.AppGlyphs.importFile,
                          size: 20,
                        ),
                        title: Text(context.l10n.lanExtraFiles),
                        subtitle: Text(
                          context.l10n.fileCount('${_extraIds.length}'),
                        ),
                        trailing: const ui.GlyphIcon(
                          flapp.AppGlyphs.chevronForward,
                          size: 18,
                        ),
                        onPressed: () => _chooseExtras(extraEntries),
                      ),
                    ],
                    footer: context.l10n.lanExtrasWarning,
                  ),
                ],
                if (!plan.manifestAvailable || plan.warnings.isNotEmpty)
                  const SizedBox(height: 18),
                if (!plan.manifestAvailable || plan.warnings.isNotEmpty)
                  ui.Card(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const ui.GlyphIcon(flapp.AppGlyphs.warning, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            plan.warnings.isEmpty
                                ? context.l10n.lanNoManifestWarning
                                : plan.warnings.join('\n'),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 18),
                ui.TonalButton(
                  size: ui.TonalButtonSize.section,
                  glyph: flapp.AppGlyphs.send,
                  label: _sending
                      ? context.l10n.lanPreparing
                      : context.l10n.lanSendGame,
                  onPressed: selectedPeers.isEmpty || _sending ? null : _send,
                ),
              ],
            ),
    );
  }

  Future<void> _chooseExtras(List<LanTransferOptionalFile> entries) async {
    final selected = await ui.showModalSideSheet<Set<String>>(
      context: context,
      builder: (_) =>
          _OptionalFilesSheet(entries: entries, selectedIds: _extraIds),
    );
    if (selected == null || !mounted) return;
    setState(
      () => _extraIds
        ..clear()
        ..addAll(selected),
    );
  }

  Future<void> _showPatchedFiles(List<LanTransferPatchedFile> files) async {
    await ui.showModalSideSheet<void>(
      context: context,
      builder: (_) => _PatchedFilesSheet(files: files),
    );
  }
}

class _PatchedFilesSheet extends StatelessWidget {
  const _PatchedFilesSheet({required this.files});

  final List<LanTransferPatchedFile> files;

  @override
  Widget build(BuildContext context) => flapp.SideSheetScaffold(
    title: context.l10n.lanPatchedFiles,
    body: ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        flapp.SideSheetScaffold.headerHeight + 16,
        16,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        ui.generateSection(
          title: context.l10n.lanPatchedFiles,
          items: [
            for (final file in files)
              ui.DecorationListItem(
                leading: const ui.GlyphIcon(flapp.AppGlyphs.warning, size: 20),
                title: Text(file.relativePath),
                subtitle: Text(
                  '${formatTransferBytes(file.actualSize)} · ${file.reason == 'size' ? context.l10n.lanFileSizeDiffers : context.l10n.lanContentDiffers}',
                ),
                trailing: Text(formatTransferBytes(file.expectedSize)),
              ),
          ],
          footer: context.l10n.lanPatchedCandidateHint,
        ),
      ],
    ),
  );
}

class _OptionalFilesSheet extends StatefulWidget {
  const _OptionalFilesSheet({required this.entries, required this.selectedIds});

  final List<LanTransferOptionalFile> entries;
  final Set<String> selectedIds;

  @override
  State<_OptionalFilesSheet> createState() => _OptionalFilesSheetState();
}

class _OptionalFilesSheetState extends State<_OptionalFilesSheet> {
  late final Set<String> _selected = Set.of(widget.selectedIds);
  late final flapp.AppBarSearchState _search = flapp.AppBarSearchState(
    onSearch: (value) => setState(() => _query = value.toLowerCase()),
  );
  final _scroll = ScrollController();
  String _query = '';

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entries = _query.isEmpty
        ? widget.entries
        : widget.entries
              .where(
                (entry) => entry.relativePath.toLowerCase().contains(_query),
              )
              .toList();
    return flapp.SideSheetScaffold(
      title: context.l10n.lanExtraFiles,
      searchState: _search,
      actions: [
        flapp.DashboardIconButton(
          glyph: flapp.AppGlyphs.check,
          tooltip: context.l10n.confirm,
          onPressed: () => Navigator.pop(context, _selected),
        ),
      ],
      body: ui.NullStatusSwitcher(
        isEmpty: entries.isEmpty,
        nullStatus: ui.NullStatus(
          label: _query.isEmpty
              ? context.l10n.noAdditionalFiles
              : context.l10n.noSearchResults,
          illustration: flapp.AppIllustration.data,
        ),
        child: ui.Scrollbar(
          controller: _scroll,
          child: ListView.builder(
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(
              16,
              flapp.SideSheetScaffold.headerHeight + 16,
              16,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final entry = entries[index];
              return ui.ItemPositionProvider(
                position: ui.ItemPosition.get(index, entries.length),
                child: _OptionalFileRow(
                  entry: entry,
                  selected: _selected.contains(entry.id),
                  onChanged: (enabled) => setState(() {
                    if (enabled) {
                      _selected.add(entry.id);
                    } else {
                      _selected.remove(entry.id);
                    }
                  }),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ReceiveOfferSheet extends StatefulWidget {
  const _ReceiveOfferSheet({required this.service, required this.offer});

  final LanTransferService service;
  final LanTransferOffer offer;

  @override
  State<_ReceiveOfferSheet> createState() => _ReceiveOfferSheetState();
}

class _ReceiveOfferSheetState extends State<_ReceiveOfferSheet> {
  late final Future<List<String>> _targets = widget.service.libraryTargets();
  String? _target;
  bool _remember = true;
  bool _accepting = false;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<String>>(
    future: _targets,
    builder: (context, snapshot) {
      final targets = snapshot.data ?? const <String>[];
      _target ??= targets.firstOrNull;
      return flapp.SideSheetScaffold(
        title: context.l10n.lanIncomingTransferTitle(widget.offer.gameName),
        body: snapshot.connectionState != ConnectionState.done
            ? const Center(child: ui.ActivityIndicator.page())
            : ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  flapp.SideSheetScaffold.headerHeight + 16,
                  16,
                  24 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  ui.generateSection(
                    title: context.l10n.lanTransfer,
                    items: [
                      ui.DecorationListItem(
                        leading: const ui.GlyphIcon(
                          flapp.AppGlyphs.devices,
                          size: 20,
                        ),
                        title: Text(widget.offer.peer.alias),
                        subtitle: Text(
                          context.l10n.lanTransferFromDevice(
                            widget.offer.peer.address,
                          ),
                        ),
                      ),
                      ui.DecorationListItem(
                        leading: const ui.GlyphIcon(
                          flapp.AppGlyphs.importFile,
                          size: 20,
                        ),
                        title: Text(context.l10n.lanGameFiles),
                        subtitle: Text(
                          '${formatTransferBytes(widget.offer.selectedBytes)} · ${widget.offer.fileCount}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  ui.generateSection(
                    title: context.l10n.lanDestinationLibrary,
                    items: [
                      for (final target in targets)
                        ui.DecorationListItem(
                          key: ValueKey('lan-target-$target'),
                          leading: const ui.GlyphIcon(
                            flapp.AppGlyphs.resources,
                            size: 20,
                          ),
                          title: Text(target),
                          isSelected: _target == target,
                          trailing: _target == target
                              ? const ui.SelectionCheck()
                              : null,
                          onPressed: _accepting
                              ? null
                              : () => setState(() => _target = target),
                        ),
                      ui.DecorationListItem(
                        leading: const ui.GlyphIcon(
                          flapp.AppGlyphs.lock,
                          size: 20,
                        ),
                        title: Text(context.l10n.lanRememberDevice),
                        subtitle: Text(context.l10n.lanRememberDeviceHint),
                        onPressed: () => setState(() => _remember = !_remember),
                        trailing: ui.Switch(
                          value: _remember,
                          onChanged: (value) =>
                              setState(() => _remember = value),
                        ),
                      ),
                      if (targets.isEmpty)
                        ui.DecorationListItem(
                          leading: const ui.GlyphIcon(
                            flapp.AppGlyphs.warning,
                            size: 20,
                          ),
                          title: Text(context.l10n.lanNoLibrary),
                        ),
                    ],
                    footer: context.l10n.lanSelectDestinationDescription,
                  ),
                  if (widget.offer.warnings.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    ui.Card(
                      padding: const EdgeInsets.all(16),
                      child: Text(widget.offer.warnings.join('\n')),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: _accepting
                              ? null
                              : () async {
                                  await widget.service.rejectOffer(
                                    widget.offer,
                                  );
                                  if (context.mounted) Navigator.pop(context);
                                },
                          child: Text(context.l10n.lanReject),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ui.TonalButton(
                        glyph: flapp.AppGlyphs.check,
                        label: _remember
                            ? context.l10n.lanAcceptAndRemember
                            : context.l10n.lanAccept,
                        onPressed: _accepting || _target == null
                            ? null
                            : _accept,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.l10n.lanSteamRestartNotice,
                    style: ui.AppTextStyle.caption1.of(context),
                  ),
                ],
              ),
      );
    },
  );

  Future<void> _accept() async {
    final target = _target;
    if (target == null) return;
    setState(() => _accepting = true);
    try {
      await widget.service.acceptOffer(
        widget.offer,
        targetLibraryRoot: target,
        remember: _remember,
      );
      final live = widget.service.sessions
          .where((session) => session.id == widget.offer.sessionId)
          .firstOrNull;
      final session =
          live ??
          TransferSession(
            id: widget.offer.sessionId,
            bundleId: widget.offer.bundleId,
            appId: widget.offer.appId,
            gameName: widget.offer.gameName,
            coverUrl: widget.offer.coverUrl,
            direction: TransferDirection.receive,
            peer: widget.offer.peer,
            status: TransferSessionStatus.preparing,
            totalBytes: widget.offer.selectedBytes,
            createdAt: DateTime.now(),
            targetLibraryRoot: target,
            totalChunks: widget.offer.chunkCount,
          );
      if (mounted) Navigator.pop(context, session);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _accepting = false);
    }
  }
}

class _ComponentRow extends StatelessWidget {
  const _ComponentRow({
    required this.glyph,
    required this.title,
    required this.count,
    required this.bytes,
    required this.required,
    this.extraText,
  });

  final ui.Glyph glyph;
  final String title;
  final int count;
  final int bytes;
  final bool required;
  final String? extraText;

  @override
  Widget build(BuildContext context) {
    return flapp.FormRow(
      title: title,
      leading: ui.GlyphIcon(glyph, size: 20),
      trailing: Text(
        '$count · ${formatTransferBytes(bytes)}'
        '${extraText == null ? '' : ' · $extraText'}',
      ),
    );
  }
}

class _OptionalFileRow extends StatelessWidget {
  const _OptionalFileRow({
    required this.entry,
    required this.selected,
    required this.onChanged,
  });

  final LanTransferOptionalFile entry;
  final bool selected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => flapp.ListItem<bool>.toggle(
    title: Text(entry.relativePath),
    subtitle: Text(formatTransferBytes(entry.size)),
    leading: const ui.GlyphIcon(flapp.AppGlyphs.importFile, size: 20),
    value: selected,
    onChanged: onChanged,
  );
}

class _AddDeviceSheet extends StatefulWidget {
  const _AddDeviceSheet({required this.service});

  final LanTransferService service;

  @override
  State<_AddDeviceSheet> createState() => _AddDeviceSheetState();
}

class _AddDeviceSheetState extends State<_AddDeviceSheet> {
  final _controller = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = _controller.text.trim();
    if (!RegExp(r'^[A-Za-z0-9.-]+(?::\d{1,5})?$').hasMatch(value)) {
      appui.showAppError(context, context.l10n.lanManualAddressInvalid);
      return;
    }
    final uri = Uri.tryParse('https://$value');
    if (uri == null || uri.host.isEmpty) {
      appui.showAppError(context, context.l10n.lanManualAddressInvalid);
      return;
    }
    setState(() => _saving = true);
    try {
      final peer = await widget.service.addManualPeer(
        uri.host,
        port: uri.hasPort ? uri.port : null,
      );
      if (mounted) Navigator.pop(context, peer);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => flapp.FormPage(
    title: context.l10n.lanAddDevice,
    sectioned: false,
    onSave: _save,
    saving: _saving,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.lanDeviceAddress,
              style: ui.AppTextStyle.subheadline.of(context, emphasized: true),
            ),
            const SizedBox(height: 10),
            ui.SearchField(
              controller: _controller,
              autofocus: true,
              height: 48,
              glyph: flapp.AppGlyphs.devices,
              hintText: context.l10n.lanDeviceAddressHint,
              onSubmitted: _save,
              trailing: IconButton(
                tooltip: context.l10n.lanConnectDevice,
                onPressed: _saving ? null : _save,
                icon: const ui.GlyphIcon(
                  flapp.AppGlyphs.chevronForward,
                  size: 20,
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _ChunkCacheRow extends StatefulWidget {
  const _ChunkCacheRow({required this.service});

  final LanTransferService service;

  @override
  State<_ChunkCacheRow> createState() => _ChunkCacheRowState();
}

class _ChunkCacheRowState extends State<_ChunkCacheRow> {
  late Future<({int bytes, int files})> _stats = widget.service
      .chunkCacheStats();

  @override
  Widget build(BuildContext context) => FutureBuilder<({int bytes, int files})>(
    future: _stats,
    builder: (context, snapshot) {
      final stats = snapshot.data;
      return ui.DecorationListItem(
        leading: const ui.GlyphIcon(flapp.AppGlyphs.layers, size: 20),
        title: Text(context.l10n.lanChunkCache),
        subtitle: Text(
          stats == null
              ? '--'
              : '${formatTransferBytes(stats.bytes)} · ${stats.files}\n${context.l10n.lanChunkCacheDescription}',
        ),
        onPressed: stats == null
            ? null
            : () async {
                final confirmed =
                    await appui.AppDialogs.confirm(
                      context,
                      title: context.l10n.lanClearChunkCache,
                      message: context.l10n.lanClearChunkCacheConfirmation,
                      destructive: true,
                    ) ??
                    false;
                if (!confirmed || !context.mounted) return;
                try {
                  await widget.service.clearChunkCache();
                  if (context.mounted) {
                    appui.showAppSuccess(
                      context,
                      context.l10n.lanChunkCacheCleared,
                    );
                    setState(() {
                      _stats = widget.service.chunkCacheStats();
                    });
                  }
                } catch (error) {
                  if (context.mounted) appui.showAppError(context, error);
                }
              },
        trailing: const ui.GlyphIcon(flapp.AppGlyphs.clearAll, size: 18),
      );
    },
  );
}
