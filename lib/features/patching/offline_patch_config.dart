enum OfflinePatchBuild {
  regular,
  experimental,
  steamClient,
  onlineFix;

  String get binaryDirectory =>
      this == OfflinePatchBuild.onlineFix ? 'experimental' : name;
}

class OfflinePatchConfigException implements Exception {
  const OfflinePatchConfigException(this.field, this.reason);

  final String field;
  final String reason;

  @override
  String toString() => 'OfflinePatchConfigException($field, $reason)';
}

/// Basic values used when deploying the downloaded Goldberg build.
class OfflinePatchConfig {
  OfflinePatchConfig({
    this.build = OfflinePatchBuild.regular,
    this.language = 'english',
    this.steamId = defaultSteamId,
    this.accountName = 'Goldberg',
    this.useSteamSavePath = false,
    this.steamSavePath = '',
  });

  static const defaultSteamId = '76561197960287930';
  static const languages = [
    'arabic',
    'bulgarian',
    'schinese',
    'tchinese',
    'czech',
    'danish',
    'dutch',
    'english',
    'finnish',
    'french',
    'german',
    'greek',
    'hungarian',
    'italian',
    'japanese',
    'koreana',
    'norwegian',
    'polish',
    'portuguese',
    'brazilian',
    'romanian',
    'russian',
    'spanish',
    'latam',
    'swedish',
    'thai',
    'turkish',
    'ukrainian',
    'vietnamese',
    'indonesian',
  ];

  OfflinePatchBuild build;
  String language;
  String steamId;
  String accountName;
  bool useSteamSavePath;
  String steamSavePath;

  OfflinePatchConfig copy() => OfflinePatchConfig(
    build: build,
    language: language,
    steamId: steamId,
    accountName: accountName,
    useSteamSavePath: useSteamSavePath,
    steamSavePath: steamSavePath,
  );

  Map<String, Object?> toJson() => {
    'build': build.name,
    'language': language,
    'steamId': steamId,
    'accountName': accountName,
    'useSteamSavePath': useSteamSavePath,
    'steamSavePath': steamSavePath,
  };

  factory OfflinePatchConfig.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const OfflinePatchConfigException('config', 'invalidType');
    }
    T read<T>(String key, T defaultValue) {
      if (!value.containsKey(key)) return defaultValue;
      final field = value[key];
      if (field is! T) {
        throw OfflinePatchConfigException(key, 'invalidType');
      }
      return field;
    }

    final buildName = read('build', OfflinePatchBuild.regular.name);
    final build = OfflinePatchBuild.values
        .where((candidate) => candidate.name == buildName)
        .firstOrNull;
    if (build == null) {
      throw const OfflinePatchConfigException('build', 'invalidEnum');
    }
    final config = OfflinePatchConfig(
      build: build,
      language: read('language', 'english'),
      steamId: read('steamId', defaultSteamId),
      accountName: read('accountName', 'Goldberg'),
      useSteamSavePath: read('useSteamSavePath', false),
      steamSavePath: read('steamSavePath', ''),
    );
    config.validate();
    return config;
  }

  void validate({String? appId}) {
    for (final entry in {
      'language': language,
      'steamId': steamId,
      'accountName': accountName,
      'steamSavePath': steamSavePath,
    }.entries) {
      if (RegExp(r'[\x00-\x1f]').hasMatch(entry.value)) {
        throw OfflinePatchConfigException(entry.key, 'invalidText');
      }
    }
    if (!languages.contains(language)) {
      throw const OfflinePatchConfigException('language', 'invalidEnum');
    }
    if (accountName.trim().isEmpty) {
      throw const OfflinePatchConfigException('accountName', 'missingValue');
    }
    final id = BigInt.tryParse(steamId);
    if (steamId.isEmpty ||
        RegExp(r'[^0-9]').hasMatch(steamId) ||
        id == null ||
        id <= BigInt.zero ||
        id > _uint64Max) {
      throw const OfflinePatchConfigException('steamId', 'invalidNumber');
    }
    if (useSteamSavePath && steamSavePath.trim().isEmpty) {
      throw const OfflinePatchConfigException('steamSavePath', 'missingValue');
    }
    if (appId != null) {
      final id = int.tryParse(appId);
      if (appId.isEmpty ||
          RegExp(r'[^0-9]').hasMatch(appId) ||
          id == null ||
          id <= 0 ||
          id > 0xffffffff) {
        throw const OfflinePatchConfigException('appId', 'invalidNumber');
      }
    }
  }

  static final _uint64Max = (BigInt.one << 64) - BigInt.one;
}
