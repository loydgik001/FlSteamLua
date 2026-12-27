import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../app/live_activities.dart';
import '../../l10n/localization.dart';
import 'multiplayer_service.dart';

typedef MultiplayerActivity = ({
  RoomPhase phase,
  PluginLabel method,
  bool host,
  int? peers,
  VoidCallback stop,
});

MultiplayerActivity? multiplayerActivity(MultiplayerService service) {
  if (service.phase == RoomPhase.idle || !service.showStatus) return null;
  return (
    phase: service.phase,
    method: service.plugin!.name,
    host: service.host,
    peers: service.peerCount,
    stop: service.stop,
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
    final description = [
      status,
      method.get(Localizations.localeOf(context).languageCode),
      if (peers case final count?) text.mpPeers(count),
    ].join(' · ');
    return ComponentActivity(
      id: 'multiplayer',
      title: text.mpTitle,
      description: description,
      tooltip: '${text.mpTitle} · $description',
      glyph: flapp.AppGlyphs.connections,
      color: phase == RoomPhase.active ? colors.success : colors.primary,
      onOpen: onOpen,
      actionLabel: action,
      onAction: phase == RoomPhase.stopping ? null : stop,
    );
  }
}
