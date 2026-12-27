part of 'multiplayer_service.dart';

typedef JsonObject = Map<String, dynamic>;

enum RoomPhase { idle, starting, active, stopping }

enum FieldKind { text, secret, file, port, choice, toggle, integer, relay }

enum AccountMode { profile, client, managed }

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
      anonymous = data['anonymous'] as String?;
  final String id;
  final AccountMode mode;
  final PluginLabel name;
  final String? field, anonymous;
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
      chat = data['room']['chat'] == true,
      members = data['room']['members'] == true,
      moderation = data['room']['moderation'] == true,
      browse = data['capabilities']['lobby_browser'] == true,
      coreAdapter = data['lan']?['implementation'] == 'core',
      defaultMtu = data['lan']?['default_mtu'] as int?,
      lanWhen = (data['lan']?['when'] as JsonObject?)?.cast<String, String>(),
      protocols = {
        if (data['forwarding']['tcp'] == true) 'tcp',
        if (data['forwarding']['udp'] == true) 'udp',
      },
      approvals = data['forwarding']['approval'] == true,
      remapping = data['forwarding']['remapping'] == true;
  final String path, id, entryType, entryPath;
  final String? version;
  final Uint8List? icon;
  final PluginLabel name, description;
  final List<PluginField> fields;
  final Map<String, PluginLabel> errors;
  final AccountProvider? account;
  final bool chat, members, moderation, browse, approvals, remapping;
  final Set<String> protocols;
  final bool coreAdapter;
  final int? defaultMtu;
  final Map<String, String>? lanWhen;
  late final PluginField? networkMode = fields
      .where((field) => lanWhen?.containsKey(field.key) == true)
      .firstOrNull;
  bool get supportsPorts => protocols.isNotEmpty;
  bool usesLan(Map<String, String> values) =>
      lanWhen?.entries.every(
        (condition) => values[condition.key] == condition.value,
      ) ==
      true;
  bool sharesPorts(Map<String, String> values) =>
      supportsPorts && !usesLan(values);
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
