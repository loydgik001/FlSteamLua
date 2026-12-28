import 'dart:async';

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../app/feedback.dart';
import '../../app/live_activities.dart';
import '../../l10n/localization.dart';
import 'multiplayer_page.dart' show MultiplayerRoomArtwork;
import 'multiplayer_service.dart';
import 'plugin_icon.dart';

// Only values visible in the title bar or the deck should rebuild the header.
typedef MultiplayerActivity = ({
  MultiplayerService service,
  RoomPhase phase,
  MultiplayerPlugin plugin,
  String? name,
  PluginLabel? mode,
  bool host,
  DateTime? started,
  int? peers,
  int? members,
  int? limit,
  int? ports,
  bool tracking,
  bool awaitingApproval,
  String? local,
  bool canCopy,
});

MultiplayerActivity? multiplayerActivity(MultiplayerService service) {
  if (service.phase == RoomPhase.idle || !service.showStatus) return null;
  final plugin = service.plugin!;
  final mode = service.visibleMode;
  return (
    service: service,
    phase: service.phase,
    plugin: plugin,
    name: service.roomName ?? service.game?.name,
    mode: mode?.choices[service.config[mode.key]],
    host: service.host,
    started: service.started,
    peers: service.peerCount ?? service.lan?.peers.length,
    members: service.members.isEmpty ? null : service.members.length,
    limit: service.limit,
    ports: service.sharingPorts
        ? service.host
              ? service.primaryPorts.length + service.shared.length
              : service.bindings.length
        : null,
    tracking:
        service.sharingPorts &&
        service.host &&
        service.editableForwarding.portSelection != PortSelection.fixed &&
        (service.waitingForExecutable ||
            (service.plan['track'] as List<dynamic>).isNotEmpty),
    awaitingApproval: service.offers.any(
      (offer) => offer.local == null && !offer.declined,
    ),
    local: service.lan?.local,
    canCopy: service.phase == RoomPhase.active && service.code != null,
  );
}

extension MultiplayerActivityPresentation on MultiplayerActivity {
  ComponentActivity component(BuildContext context, VoidCallback onOpen) {
    final text = context.l10n;
    final colors = context.colorScheme;
    final (status, action) = switch (phase) {
      RoomPhase.starting => (text.mpOpening, text.cancel),
      RoomPhase.active when host => (text.mpHosting, text.mpEnd),
      RoomPhase.active => (text.mpJoined, text.mpLeave),
      RoomPhase.stopping => (text.mpStopping, text.mpStopping),
      RoomPhase.idle => throw StateError('No active multiplayer session'),
    };
    final title = name == null || name!.isEmpty ? text.mpTitle : name!;
    final details = [
      if (members != null)
        '${text.mpMembers} ${[members, ?limit].join('/')}'
      else if (peers case final count?)
        text.mpPeers(count)
      else
        host ? text.mpOwner : text.mpGuest,
      if (ports case final count? when phase == RoomPhase.active)
        switch (count) {
          0 when host => tracking ? text.mpWaiting : text.mpNoSharedPorts,
          0 when awaitingApproval => text.mpWaitingApproval,
          0 => text.mpWaitingForHost,
          _ => host ? text.mpPortChanges(count) : '${text.mpLocal} $count',
        },
      ?local,
    ].join(' · ');
    final method = plugin.name.get(text.localeName);
    return ComponentActivity(
      id: 'multiplayer',
      title: title,
      description: details,
      tooltip: '$title · $method · $status\n$details',
      glyph: flapp.AppGlyphs.connections,
      color: phase == RoomPhase.active ? colors.success : colors.primary,
      cover: _RoomCover(activity: this, status: status, method: method),
      onOpen: onOpen,
      openLabel: text.mpReturnRoom,
      actionLabel: action,
      onAction: phase == RoomPhase.stopping ? null : service.stop,
    );
  }
}

class _RoomCover extends StatelessWidget {
  const _RoomCover({
    required this.activity,
    required this.status,
    required this.method,
  });
  final MultiplayerActivity activity;
  final String status, method;

  Future<void> _copy(BuildContext context) async {
    final code = activity.service.code;
    if (code == null) return;
    await Clipboard.setData(ClipboardData(text: code));
    if (context.mounted) showAppSuccess(context, context.l10n.mpCopied);
  }

  @override
  Widget build(BuildContext context) {
    final mode = activity.mode?.get(context.l10n.localeName);
    return Stack(
      fit: StackFit.expand,
      children: [
        MultiplayerRoomArtwork(service: activity.service),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x3308101d), Color(0x1508101d), Color(0xed08101d)],
              stops: [0, .32, 1],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                spacing: 8,
                children: [
                  Flexible(
                    child: flapp.DashboardChip(
                      label: status,
                      dot: true,
                      tone: activity.phase == RoomPhase.active
                          ? flapp.DashboardChipTone.ok
                          : flapp.DashboardChipTone.idle,
                    ),
                  ),
                  if (activity.started case final started?) _RoomClock(started),
                ],
              ),
              Flexible(
                child: Row(
                  spacing: 10,
                  children: [
                    MultiplayerPluginIcon(plugin: activity.plugin, size: 36),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            method,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.headline
                                .of(context)
                                .copyWith(color: Colors.white),
                          ),
                          if (mode != null)
                            Text(
                              mode,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyle.footnote
                                  .of(context)
                                  .copyWith(color: Colors.white),
                            ),
                        ],
                      ),
                    ),
                    if (activity.canCopy)
                      IconButton.filled(
                        tooltip: context.l10n.mpCopyInvite,
                        icon: const GlyphIcon(flapp.AppGlyphs.copy, size: 18),
                        onPressed: () => _copy(context),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RoomClock extends StatefulWidget {
  const _RoomClock(this.started);
  final DateTime started;

  @override
  State<_RoomClock> createState() => _RoomClockState();
}

class _RoomClockState extends State<_RoomClock> {
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    if (TickerMode.valuesOf(context).enabled) {
      _timer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = DateTime.now().difference(widget.started);
    final duration = elapsed.isNegative ? Duration.zero : elapsed;
    return DecoratedBox(
      decoration: const ShapeDecoration(
        shape: AppShape.full,
        color: Color(0x9908101d),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Row(
          spacing: 5,
          mainAxisSize: MainAxisSize.min,
          children: [
            const GlyphIcon(
              flapp.AppGlyphs.clock,
              size: 14,
              color: Colors.white,
            ),
            Text(
              duration.toString().split('.').first,
              style: AppTextStyle.caption1
                  .of(context, emphasized: true)
                  .copyWith(
                    color: Colors.white,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
