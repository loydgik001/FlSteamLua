import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../core/game_entry.dart';
import '../steam_protocol/app_info.dart';
import 'local_steam_data.dart';
import 'kv1.dart';

typedef DepotManifestVersion = ({BigInt? gid, int? size, int? downloadSize});

class LocalGameVersion {
  const LocalGameVersion._({
    required this.branch,
    required this.language,
    required this.buildId,
    required this.targetBuildId,
    required this.updatedAt,
    required this.depots,
  });

  final String branch;
  final String language;
  final int? buildId;
  final int? targetBuildId;
  final DateTime? updatedAt;
  final Map<int, DepotManifestVersion> depots;

  static Future<LocalGameVersion?> read(GameEntry game) async {
    final library = game.libraryPath;
    if (library == null || library.isEmpty) return null;
    final file = File(
      p.join(library, 'steamapps', 'appmanifest_${game.appId}.acf'),
    );
    final String text;
    try {
      text = await file.readAsString(encoding: utf8);
    } on PathNotFoundException {
      return null;
    }
    final root = _acfSection(Kv1.parse(text));
    final state = _acfSection(root['appstate']);
    if (_id(state['appid']) != game.appId) {
      throw const FormatException('Steam manifest AppID does not match');
    }
    final user = _acfSection(state['userconfig']);
    final mounted = _acfSection(state['mountedconfig']);
    // A BetaKey in UserConfig can describe a pending branch switch.
    final branch = _text(mounted['betakey']);
    final language = _text(user['language']);
    final depots = <int, DepotManifestVersion>{};
    for (final entry in _acfSection(state['installeddepots']).entries) {
      final id = _id(entry.key);
      if (id == null) continue;
      final depot = _acfSection(entry.value);
      depots[id] = (
        gid: _gid(depot['manifest']),
        size: _nonNegativeInt(depot['size']),
        downloadSize: null,
      );
    }
    for (final entry in _acfSection(state['mounteddepots']).entries) {
      final id = _id(entry.key);
      final gid = _gid(entry.value);
      if (id == null || gid == null) continue;
      final installed = depots[id];
      if (installed?.gid == null) {
        depots[id] = (gid: gid, size: installed?.size, downloadSize: null);
      }
    }
    return LocalGameVersion._(
      branch: branch.isEmpty ? 'public' : branch,
      language: language.isEmpty ? _text(mounted['language']) : language,
      buildId: _id(state['buildid']),
      targetBuildId: _id(state['targetbuildid']),
      updatedAt: _date(state['lastupdated']),
      depots: Map.unmodifiable(depots),
    );
  }

  static Map<String, Object?> _acfSection(Object? value) {
    if (value == null) return const {};
    if (value is! Map<String, Object?>) {
      throw const FormatException('Invalid Steam manifest section');
    }
    return value.map((key, value) => MapEntry(key.toLowerCase(), value));
  }
}

typedef GameBranch = ({
  int? buildId,
  DateTime? updatedAt,
  DateTime? buildUpdatedAt,
  String description,
  bool passwordRequired,
});

typedef GameDepot = ({
  String name,
  String osList,
  String osArch,
  String language,
  int? dlcAppId,
  int? sharedAppId,
  Map<String, DepotManifestVersion> manifests,
});

class GameLaunch {
  const GameLaunch({
    required this.executable,
    this.arguments = '',
    this.description = '',
    this.osList = '',
    this.osArch = '',
    this.type = '',
    this.workingDirectory = '',
    this.betaKey = '',
  });

  final String executable;
  final String arguments;
  final String description;
  final String osList;
  final String osArch;
  final String type;
  final String workingDirectory;
  final String betaKey;

  int? get steamOption {
    final normalized = type.trim().toLowerCase();
    if (normalized == 'default') return 0;
    final match = _optionType.firstMatch(normalized);
    return int.tryParse(match?.group(1) ?? '');
  }

  static final _optionType = RegExp(r'^option([0-9]+)$');
}

typedef GameCloudPath = ({
  String root,
  String path,
  String pattern,
  String platforms,
  bool recursive,
});

/// A local manifest is comparable only to a manifest of its mounted branch.
class GameVersions {
  const GameVersions({
    this.local,
    this.remote,
    this.pins = const {},
    this.cached = false,
  });

  final LocalGameVersion? local;
  final SteamGameVersion? remote;
  final Map<int, String> pins;
  final bool cached;

  String get branch => local?.branch ?? 'public';
  GameBranch? get current => remote?.branches[branch];

  bool? get matches {
    final installed = local?.buildId;
    final published = current?.buildId;
    if (installed == null || published == null) return null;
    return installed == published;
  }

  bool? manifestMatches(int id) {
    final installed = local?.depots[id]?.gid;
    final published = remote?.depots[id]?.manifests[branch]?.gid;
    if (installed == null || published == null) return null;
    return installed == published;
  }

  List<int> get depotIds =>
      {...?local?.depots.keys, ...pins.keys, ...?remote?.depots.keys}.toList();

  List<String> get branchNames => {
    if (local != null) branch,
    ...?remote?.branches.keys,
    if (remote != null)
      for (final depot in remote!.depots.values) ...depot.manifests.keys,
  }.toList();
}

class SteamGameVersion {
  factory SteamGameVersion.fromInfo(
    SteamAppInfo info, {
    required String language,
    LocalSteamLibraryAssets localAssets = const LocalSteamLibraryAssets(),
  }) {
    final common = _map(info.data['common']);
    final assets = _map(common['library_assets_full']);
    final position = _map(
      _map(assets['library_logo'])['logo_position'] ??
          _map(common['library_assets'])['logo_position'],
    );
    return SteamGameVersion._(
      info,
      language,
      localAssets: localAssets,
      common: common,
      config: _map(info.data['config']),
      extended: _map(info.data['extended']),
      depotData: _map(info.data['depots']),
      ufs: _map(info.data['ufs']),
      assets: assets,
      position: position,
    );
  }

  SteamGameVersion._(
    this.info,
    String language, {
    required LocalSteamLibraryAssets localAssets,
    required Map<String, Object?> common,
    required Map<String, Object?> config,
    required Map<String, Object?> extended,
    required Map<String, Object?> depotData,
    required Map<String, Object?> ufs,
    required Map<String, Object?> assets,
    required Map<String, Object?> position,
  }) : heroFile = localAssets.heroFile,
       logoFile = localAssets.logoFile,
       portraitFile = localAssets.portraitFile,
       headerFile = localAssets.headerFile,
       heroUrl = _asset(info.appId, assets['library_hero'], language),
       logoUrl = _asset(info.appId, assets['library_logo'], language),
       portraitUrl = _asset(info.appId, assets['library_capsule'], language),
       headerUrl = _asset(info.appId, assets['library_header'], language),
       logoPosition = _text(position['pinned_position'], 'BottomLeft'),
       logoWidth = _fraction(position['width_pct'], .4),
       logoHeight = _fraction(position['height_pct'], 1),
       type = _text(common['type']),
       developers = _studios(common, extended, 'developer'),
       publishers = _studios(common, extended, 'publisher'),
       controller = _text(common['controller_support']),
       reviewPercentage = _percent(common['review_percentage']),
       metacritic = _percent(common['metacritic_score']),
       deckRating = switch (_nonNegativeInt(
         _map(common['steam_deck_compatibility'])['category'],
       )) {
         1 => 'unsupported',
         2 => 'playable',
         3 => 'verified',
         _ => null,
       },
       releaseState = _text(common['releasestate']),
       osList = _text(common['oslist']),
       installDir = _text(config['installdir']),
       changeNumber = _id(info.data['_change_number']),
       releasedAt = _date(common['steam_release_date']),
       localizedNames = Map.unmodifiable({
         for (final entry in _map(common['name_localized']).entries)
           if (entry.value case final String name when name.trim().isNotEmpty)
             entry.key: name.trim(),
       }),
       languages = _languages(common, 'supported'),
       audioLanguages = _languages(common, 'full_audio'),
       subtitleLanguages = _languages(common, 'subtitles'),
       cloudQuota = _nonNegativeInt(ufs['quota']),
       cloudMaxFiles = _nonNegativeInt(ufs['maxnumfiles']),
       cloudPaths = List.unmodifiable([
         for (final file in _map(ufs['savefiles']).values)
           if (file is Map<String, Object?>) _cloudPath(file),
       ]),
       branches = Map.unmodifiable({
         for (final entry in _map(depotData['branches']).entries)
           if (entry.key.isNotEmpty && entry.value is Map)
             entry.key: _branch(_map(entry.value)),
       }),
       depots = Map.unmodifiable({
         for (final entry in depotData.entries)
           ?_id(entry.key): _depot(_map(entry.value)),
       }),
       launches = List.unmodifiable([
         for (final launch in _map(
           config['launch'],
         ).values.whereType<Map<String, Object?>>())
           _launch(launch, language),
       ]);

  final SteamAppInfo info;
  final String heroUrl;
  final String logoUrl;
  final String portraitUrl;
  final String headerUrl;
  final String? heroFile;
  final String? logoFile;
  final String? portraitFile;
  final String? headerFile;
  final String logoPosition;
  final double logoWidth;
  final double logoHeight;
  final String type;
  final List<String> developers;
  final List<String> publishers;
  final String controller;
  final int? reviewPercentage;
  final int? metacritic;
  final String? deckRating;
  final String releaseState;
  final String osList;
  final String installDir;
  final int? changeNumber;
  final DateTime? releasedAt;
  final Map<String, String> localizedNames;
  final List<String> languages;
  final List<String> audioLanguages;
  final List<String> subtitleLanguages;
  final int? cloudQuota;
  final int? cloudMaxFiles;
  final List<GameCloudPath> cloudPaths;
  final Map<String, GameBranch> branches;
  final Map<int, GameDepot> depots;
  final List<GameLaunch> launches;

  bool get hasArtwork =>
      heroFile != null ||
      portraitFile != null ||
      headerFile != null ||
      logoFile != null ||
      heroUrl.isNotEmpty ||
      portraitUrl.isNotEmpty ||
      headerUrl.isNotEmpty ||
      logoUrl.isNotEmpty;

  static List<String> _studios(
    Map<String, Object?> common,
    Map<String, Object?> extended,
    String role,
  ) {
    final names = <String>{
      for (final entry in _map(common['associations']).values)
        if (entry is Map && entry['type'] == role) _text(entry['name']),
    }..remove('');
    final name = _text(extended[role]);
    if (names.isEmpty && name.isNotEmpty) names.add(name);
    return List.unmodifiable(names);
  }

  static int? _percent(Object? value) {
    final score = _nonNegativeInt(value);
    return score != null && score <= 100 ? score : null;
  }

  static GameBranch _branch(Map<String, Object?> branch) => (
    buildId: _id(branch['buildid']),
    updatedAt: _date(branch['timeupdated']),
    buildUpdatedAt: _date(branch['timebuildupdated']),
    description: _text(branch['description']),
    passwordRequired: _enabled(branch['pwdrequired']),
  );

  static bool _enabled(Object? value) => switch (value) {
    '1' || 1 || true || 'true' => true,
    _ => false,
  };

  static List<String> _languages(Map<String, Object?> common, String field) =>
      List.unmodifiable([
        for (final entry in _map(common['supported_languages']).entries)
          if (_enabled(_map(entry.value)[field])) entry.key,
      ]);

  static GameCloudPath _cloudPath(Map<String, Object?> file) => (
    root: _text(file['root']),
    path: _text(file['path']),
    pattern: _text(file['pattern']),
    platforms: _map(file['platforms']).values.whereType<String>().join(', '),
    recursive: _enabled(file['recursive']),
  );

  static GameDepot _depot(Map<String, Object?> depot) {
    final config = _map(depot['config']);
    return (
      name: _text(depot['name']),
      osList: _text(config['oslist']),
      osArch: _text(config['osarch']),
      language: _text(config['language']),
      dlcAppId: _id(depot['dlcappid']),
      sharedAppId: _id(depot['depotfromapp']),
      manifests: Map<String, DepotManifestVersion>.unmodifiable({
        for (final entry in _map(depot['manifests']).entries)
          if (entry.key.isNotEmpty) entry.key: _manifest(entry.value),
      }),
    );
  }

  static DepotManifestVersion _manifest(Object? value) {
    final manifest = _map(value);
    return (
      gid: _gid(value is Map ? manifest['gid'] : value),
      size: _nonNegativeInt(manifest['size']),
      downloadSize: _nonNegativeInt(manifest['download']),
    );
  }

  static GameLaunch _launch(Map<String, Object?> launch, String language) {
    final config = _map(launch['config']);
    final localized = _map(launch['description_loc']);
    return GameLaunch(
      executable: _text(launch['executable']),
      arguments: _text(launch['arguments']),
      description: _text(
        localized[language] ?? localized['english'] ?? launch['description'],
      ),
      osList: _text(config['oslist']),
      osArch: _text(config['osarch']),
      type: _text(launch['type']),
      workingDirectory: _text(launch['workingdir']),
      betaKey: _text(config['betakey']),
    );
  }

  static final _assetPath = RegExp(
    r'^(?:[a-fA-F0-9]{40}/)?[a-zA-Z0-9_-]+\.(?:jpg|png|webp)$',
  );

  static String _asset(int appId, Object? data, String language) {
    final asset = _map(data);
    final large = _map(asset['image2x']);
    final regular = _map(asset['image']);
    for (final locale in {
      language,
      'english',
      ...large.keys,
      ...regular.keys,
    }) {
      for (final path in [large[locale], regular[locale]]) {
        if (path is String && _assetPath.hasMatch(path)) {
          return 'https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/$appId/$path';
        }
      }
    }
    return '';
  }

  static double _fraction(Object? value, double fallback) {
    final percent = double.tryParse('$value');
    return percent != null && percent > 0 && percent <= 100
        ? percent / 100
        : fallback;
  }
}

Map<String, Object?> _map(Object? value) =>
    value is Map<String, Object?> ? value : const {};

String _text(Object? value, [String fallback = '']) =>
    value is String && value.trim().isNotEmpty ? value.trim() : fallback;

int? _nonNegativeInt(Object? value) {
  final number = value is int ? value : int.tryParse(_text(value), radix: 10);
  return number != null && number >= 0 ? number : null;
}

int? _id(Object? value) {
  final number = _nonNegativeInt(value);
  return number != null && number > 0 && number <= 0xffffffff ? number : null;
}

DateTime? _date(Object? value) {
  final seconds = _id(value);
  return seconds == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
}

BigInt? _gid(Object? value) {
  final digits = value is int ? value.toString() : _text(value);
  if (digits.isEmpty || digits.length > 20) return null;
  final gid = BigInt.tryParse(digits, radix: 10);
  return gid != null && gid > BigInt.zero && gid.bitLength <= 64 ? gid : null;
}
