import 'dart:convert';

/// Extracts interface names embedded in an original Steam API binary.
abstract final class SteamApiInterfaceCodec {
  static List<String> extract(List<int> bytes) {
    final content = latin1.decode(bytes);
    final interfaces = <String>{};
    for (final name in _names) {
      final pattern = RegExp('${RegExp.escape(name)}[0-9]{3}(?![0-9])');
      interfaces.addAll(
        pattern.allMatches(content).map((match) => match.group(0)!),
      );
    }
    if (!interfaces.any(
          (value) => value.startsWith('STEAMCONTROLLER_INTERFACE_VERSION'),
        ) &&
        content.contains('STEAMCONTROLLER_INTERFACE_VERSION')) {
      interfaces.add('STEAMCONTROLLER_INTERFACE_VERSION');
    }
    if (interfaces.contains('SteamClient017')) {
      interfaces.removeWhere(
        (value) => value.startsWith('SteamClient') && value != 'SteamClient017',
      );
    }
    return interfaces.toList()..sort();
  }

  static const _names = [
    'STEAMAPPS_INTERFACE_VERSION',
    'SteamApps',
    'STEAMAPPLIST_INTERFACE_VERSION',
    'STEAMAPPTICKET_INTERFACE_VERSION',
    'SteamClient',
    'SteamGameServer',
    'SteamGameServerStats',
    'SteamGameCoordinator',
    'SteamUser',
    'SteamFriends',
    'SteamUtils',
    'SteamMatchMaking',
    'SteamMatchMakingServers',
    'SteamMatchGameSearch',
    'SteamParties',
    'SteamInput',
    'STEAMUSERSTATS_INTERFACE_VERSION',
    'SteamNetworking',
    'STEAMREMOTESTORAGE_INTERFACE_VERSION',
    'STEAMSCREENSHOTS_INTERFACE_VERSION',
    'STEAMHTTP_INTERFACE_VERSION',
    'STEAMUNIFIEDMESSAGES_INTERFACE_VERSION',
    'STEAMUGC_INTERFACE_VERSION',
    'STEAMMUSIC_INTERFACE_VERSION',
    'STEAMMUSICREMOTE_INTERFACE_VERSION',
    'STEAMHTMLSURFACE_INTERFACE_VERSION_',
    'STEAMINVENTORY_INTERFACE_V',
    'SteamController',
    'SteamMasterServerUpdater',
    'STEAMVIDEO_INTERFACE_V',
    'STEAMCONTROLLER_INTERFACE_VERSION',
    'SteamNetworkingSockets',
    'SteamNetworkingMessages',
    'SteamNetworkingUtils',
    'STEAMPARENTALSETTINGS_INTERFACE_VERSION',
    'STEAMREMOTEPLAY_INTERFACE_VERSION',
    'STEAMTIMELINE_INTERFACE_V',
  ];
}
