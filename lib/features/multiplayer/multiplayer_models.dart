part of 'multiplayer_service.dart';

typedef JsonObject = Map<String, dynamic>;

enum RoomPhase { idle, starting, active, stopping }

enum LinkRoute { direct, relay, viaHost }

typedef MemberLink = ({
  LinkRoute? route,
  int? ping,
  int? localQuality,
  int? remoteQuality,
});

class MemberProbe {
  const MemberProbe({this.pending = false}) : ms = null, timedOut = false;
  const MemberProbe.result(this.ms) : pending = false, timedOut = ms == null;

  final bool pending, timedOut;
  final int? ms;
}

enum FieldKind {
  text,
  secret,
  file,
  image,
  port,
  choice,
  toggle,
  integer,
  relay,
}

enum AccountMode { profile, client, managed }

Uint8List _decodeAvatar(String hex) => Uint8List.fromList([
  for (int i = 0; i < hex.length; i += 2)
    int.parse(hex.substring(i, i + 2), radix: 16),
]);

class MultiplayerIdentity {
  MultiplayerIdentity.fromJson(JsonObject event)
    : online = event['online'] as bool,
      name = event['name'] as String,
      rgba = switch (event['avatar']) {
        {'rgba': final String hex} => _decodeAvatar(hex),
        _ => null,
      },
      avatarUrl = event['avatar']?['url'] as String?;

  final bool online;
  final String name;
  final Uint8List? rgba;
  final String? avatarUrl;
}

class PluginLabel {
  PluginLabel(JsonObject value) : _translations = value.cast<String, String>();
  final Map<String, String> _translations;
  String get(String language) =>
      _translations[language] ?? _translations['en']!;
}

class PluginField {
  PluginField(JsonObject data)
    : key = data['key'] as String,
      purpose = data['purpose'] as String?,
      kind = FieldKind.values.byName(data['kind'] as String),
      title = PluginLabel(data['label'] as JsonObject),
      group = data['group'] == null
          ? null
          : PluginLabel(data['group'] as JsonObject),
      live = data['live'] == true,
      optional = data['optional'] == true,
      min = data['min'] as int?,
      max = data['max'] as int?,
      hint = data['hint'] == null
          ? null
          : PluginLabel(data['hint'] as JsonObject),
      initial = data['default'] as String,
      room = data['scope'] == 'room',
      role = data['role'] as String?,
      choices = (data['choices'] as JsonObject).map(
        (key, value) => MapEntry(key, PluginLabel(value as JsonObject)),
      ),
      when = (data['when'] as JsonObject).cast<String, String>();
  final String key, initial;
  final bool room, live, optional;
  final int? min, max;
  final FieldKind kind;
  final PluginLabel title;
  final PluginLabel? hint, group;
  final String? role, purpose;
  final Map<String, PluginLabel> choices;
  final Map<String, String> when;
}

class AccountProvider {
  AccountProvider(JsonObject data)
    : id = data['provider'] as String,
      mode = AccountMode.values.byName(data['mode'] as String),
      name = PluginLabel(data['name'] as JsonObject),
      field = data['field'] as String?,
      avatar = data['avatar'] as String?,
      anonymous = data['anonymous'] as String?;
  final String id;
  final AccountMode mode;
  final PluginLabel name;
  final String? field, avatar, anonymous;

  bool owns(String key) => key == field || key == avatar || key == anonymous;
}

enum PortSelection { deferred, required, fixed }

class Forwarding {
  const Forwarding({
    this.protocols = const {},
    this.approvals = false,
    this.remapping = false,
    this.extraPorts = false,
    this.portSelection = PortSelection.deferred,
    this.maxPorts = PortPlan.maxPorts,
  });

  Forwarding.fromJson(JsonObject data)
    : this(
        protocols: {
          if (data['tcp'] == true) 'tcp',
          if (data['udp'] == true) 'udp',
        },
        approvals: data['approval'] == true,
        remapping: data['remapping'] == true,
        extraPorts: data['extra_ports'] == true,
        portSelection: PortSelection.values.byName(
          data['port_selection'] as String? ?? 'deferred',
        ),
        maxPorts: data['max_ports'] as int? ?? PortPlan.maxPorts,
      );
  final Set<String> protocols;
  final bool approvals, remapping, extraPorts;
  final PortSelection portSelection;
  final int maxPorts;
}

class RoomCapabilities {
  const RoomCapabilities({
    this.chat = false,
    this.members = false,
    this.latency = false,
    this.moderation = false,
    this.password = false,
  });
  RoomCapabilities.fromJson(JsonObject data)
    : this(
        chat: data['chat'] == true,
        members: data['members'] == true,
        latency: data['latency'] == true,
        moderation: data['moderation'] == true,
        password: data['password'] == true,
      );
  final bool chat, members, latency, moderation, password;
}

// The engine validates overrides and applies the same first-match order on start.
class _Capabilities<T> {
  _Capabilities(JsonObject data, T Function(JsonObject) parse)
    : base = parse(data),
      variants = [
        for (final rule
            in (data['overrides'] as List<dynamic>? ?? const [])
                .cast<JsonObject>())
          (
            when: (rule['when'] as JsonObject).cast<String, String>(),
            value: parse({...data, ...rule}),
          ),
      ];
  final T base;
  final List<({Map<String, String> when, T value})> variants;
  T resolve(Map<String, String> options) {
    for (final variant in variants) {
      if (variant.when.entries.every((e) => options[e.key] == e.value)) {
        return variant.value;
      }
    }
    return base;
  }
}

class MultiplayerPlugin {
  MultiplayerPlugin(this.path, JsonObject data, {this.icon})
    : id = data['id'] as String,
      version = data['version'] as String?,
      entryType = data['entry']['type'] as String,
      entryPath = data['entry']['path'] as String,
      name = PluginLabel(data['name'] as JsonObject),
      description = PluginLabel(data['description'] as JsonObject),
      fields = (data['fields'] as List<dynamic>)
          .cast<JsonObject>()
          .map(PluginField.new)
          .toList(),
      account = data['account'] == null
          ? null
          : AccountProvider(data['account'] as JsonObject),
      errors = (data['errors'] as JsonObject).map(
        (k, v) => MapEntry(k, PluginLabel(v as JsonObject)),
      ),
      _room = _Capabilities(
        data['room'] as JsonObject,
        RoomCapabilities.fromJson,
      ),
      _forwarding = _Capabilities(
        data['forwarding'] as JsonObject,
        Forwarding.fromJson,
      ),
      _invitePrefixes = (data['invite_prefixes'] as JsonObject? ?? {}).map(
        (prefix, patch) =>
            MapEntry(prefix, (patch as JsonObject).cast<String, String>()),
      ),
      browse = data['capabilities']['lobby_browser'] == true,
      coreAdapter = data['lan']?['implementation'] == 'core',
      defaultMtu = data['lan']?['default_mtu'] as int?,
      lanWhen = (data['lan']?['when'] as JsonObject?)?.cast<String, String>();
  final String path, id, entryType, entryPath;
  final String? version;
  final Uint8List? icon;
  final PluginLabel name, description;
  final List<PluginField> fields;
  final Map<String, PluginLabel> errors;
  final AccountProvider? account;
  late final List<PluginField> playerFields = fields
      .where((field) => account?.owns(field.key) == true)
      .toList();
  final bool browse;
  final _Capabilities<RoomCapabilities> _room;
  final _Capabilities<Forwarding> _forwarding;
  final Map<String, Map<String, String>> _invitePrefixes;
  late final PluginField? roomProtocol = fields
      .where((field) => field.purpose == 'room_protocol')
      .firstOrNull;

  Map<String, String>? inviteOptions(String code) {
    String? longest;
    for (final prefix in _invitePrefixes.keys) {
      if (code.trim().startsWith(prefix) &&
          (longest == null || prefix.length > longest.length)) {
        longest = prefix;
      }
    }
    return _invitePrefixes[longest];
  }

  final bool coreAdapter;
  final int? defaultMtu;
  final Map<String, String>? lanWhen;
  late final PluginField? networkMode = fields
      .where((field) => lanWhen?.containsKey(field.key) == true)
      .firstOrNull;
  bool get supportsPorts =>
      _forwarding.base.protocols.isNotEmpty ||
      _forwarding.variants.any((rule) => rule.value.protocols.isNotEmpty);
  bool usesLan(Map<String, String> options) =>
      lanWhen?.entries.every((e) => options[e.key] == e.value) == true;
  String? get inviteKey =>
      fields.where((f) => f.purpose == 'invite_code').firstOrNull?.key;
  String? get roomNameKey =>
      fields.where((f) => f.purpose == 'room_name').firstOrNull?.key;
}

typedef RelaySite = ({String id, String name, int? ping});
typedef MultiplayerFriend = ({String id, String name, bool? online});
typedef OfferedPort = ({
  String protocol,
  int port,
  int? local,
  bool failed,
  bool declined,
});

class MultiplayerPreferences {
  MultiplayerPreferences.fromJson(JsonObject data)
    : history = data['history'] as bool,
      showStatus = data['showStatus'] as bool,
      avatars = data['avatars'] as bool,
      rememberRoom = data['rememberRoom'] as bool,
      rememberPorts = data['rememberPorts'] as String,
      trackGame = data['trackGame'] as bool,
      hideTemporary = data['hideTemporary'] as bool,
      trackSeconds = data['trackSeconds'] as int,
      excludeTcp = data['excludeTcp'] as String,
      excludeUdp = data['excludeUdp'] as String;

  bool history, showStatus, avatars, rememberRoom, trackGame, hideTemporary;
  String rememberPorts, excludeTcp, excludeUdp;
  int trackSeconds;

  JsonObject toJson() => {
    'history': history,
    'showStatus': showStatus,
    'avatars': avatars,
    'rememberRoom': rememberRoom,
    'rememberPorts': rememberPorts,
    'trackGame': trackGame,
    'hideTemporary': hideTemporary,
    'trackSeconds': trackSeconds,
    'excludeTcp': excludeTcp,
    'excludeUdp': excludeUdp,
  };
}

class MultiplayerFailure implements Exception {
  const MultiplayerFailure(this.code, [this.message]);
  final String code;
  final String? message;

  @override
  String toString() => message ?? code;
}
