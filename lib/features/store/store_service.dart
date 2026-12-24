import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;

import '../../core/download_manager.dart';
import '../../core/settings_store.dart';
import 'store_models.dart';

export 'store_models.dart';

class StoreService {
  static const _globalFallbackCountry = 'US';

  StoreService({
    http.Client? client,
    this.settings,
    String countryCode = 'CN',
    this.language = 'schinese',
    this.timeout = const Duration(seconds: 20),
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       countryCode = countryCode.trim().toUpperCase();

  final http.Client _client;
  final SettingsStore? settings;
  final bool _ownsClient;
  String countryCode;
  String language;
  final Duration timeout;

  Future<Uint8List> illustration(Uri uri) => DownloadManager(_client).bytes(
    uri,
    headers: const {'Referer': 'https://store.steampowered.com/'},
    requestTimeout: timeout,
    maxBytes: 20 * 1024 * 1024,
  );

  Future<StorePageResult> search(
    String query, {
    StoreCategory category = StoreCategory.popular,
    int offset = 0,
    int count = 25,
    Future<void>? cancelled,
  }) async {
    if (offset < 0 || count < 1 || count > 100) {
      throw ArgumentError('offset must be >= 0 and count between 1 and 100');
    }
    final term = query.trim();
    final queryParameters = <String, String>{
      'start': '$offset',
      'count': '$count',
      'infinite': '1',
      'l': language,
      'cc': countryCode,
      'sort_by': '_ASC',
      if (term.isEmpty && category.filter.isNotEmpty)
        'filter': category.filter
      else if (term.isNotEmpty)
        'term': term,
    };
    final root = await _getJson(
      Uri.https('store.steampowered.com', '/search/results/', {
        ...queryParameters,
      }),
      cancelled: cancelled,
    );
    if (root['success'] == false || root['success'] == 0) {
      throw const StoreException('Steam could not complete the search request');
    }
    final resultHtml = root['results_html'];
    if (resultHtml is! String) {
      throw const StoreException('Steam returned an invalid search response');
    }
    final document = html.parseFragment(resultHtml);
    final rows = document.querySelectorAll('a.search_result_row');
    final seen = <int>{};
    final items = <StoreGame>[];
    for (final row in rows) {
      final appId = int.tryParse(
        (row.attributes['data-ds-appid'] ?? '').split(',').first.trim(),
      );
      final name = _clean(row.querySelector('.title')?.text ?? '');
      if (appId == null || appId <= 0 || name.isEmpty || !seen.add(appId)) {
        continue;
      }
      final image = row.querySelector('.search_capsule img');
      final price =
          row.querySelector('.discount_final_price') ??
          row.querySelector('.search_price');
      final platforms = <String>[];
      for (final node in row.querySelectorAll('.platform_img')) {
        if (node.classes.contains('win')) platforms.add('Windows');
        if (node.classes.contains('mac')) platforms.add('macOS');
        if (node.classes.contains('linux')) platforms.add('Linux');
      }
      items.add(
        StoreGame(
          appId: appId,
          name: name,
          headerImage: _image(
            image?.attributes['src'] ?? image?.attributes['data-src'],
            appId,
          ),
          priceText: _clean(price?.text ?? ''),
          releaseDate: _clean(
            row.querySelector('.search_released')?.text ?? '',
          ),
          platforms: List.unmodifiable(platforms.toSet()),
          comingSoon: category == StoreCategory.comingSoon && term.isEmpty,
        ),
      );
    }

    var resultItems = items;
    if (offset == 0 && term.isNotEmpty) {
      try {
        final catalogItems = await _searchCatalog(
          term,
          countryCode,
          cancelled: cancelled,
        );
        if (catalogItems.isNotEmpty) {
          final seen = items.map((item) => item.appId).toSet();
          resultItems = [
            ...catalogItems.where((item) => seen.add(item.appId)),
            ...items,
          ];
        }
        if (_includeAdultContent &&
            catalogItems.isEmpty &&
            countryCode != _globalFallbackCountry) {
          final globalItems = await _searchCatalog(
            term,
            _globalFallbackCountry,
            cancelled: cancelled,
          );
          if (globalItems.isNotEmpty) {
            resultItems = globalItems;
          }
        }
      } on StoreRequestCancelled {
        rethrow;
      } on StoreException {
        // The regional index is still usable when catalog search fails.
      }
    }

    // Steam counts search rows, including packages and bundles, not only apps.
    final nextOffset = offset + rows.length;
    final regionalTotal = _integer(root['total_count']) ?? nextOffset;
    final totalCount = resultItems.length > regionalTotal
        ? resultItems.length
        : regionalTotal;
    return StorePageResult(
      items: List.unmodifiable(resultItems),
      totalCount: totalCount,
      nextOffset: nextOffset,
      hasMore: rows.isNotEmpty && nextOffset < totalCount,
    );
  }

  Future<StoreGameDetails> details(int appId, {Future<void>? cancelled}) async {
    if (appId <= 0) throw ArgumentError.value(appId, 'appId');
    var root = await _getJson(
      Uri.https('store.steampowered.com', '/api/appdetails', {
        'appids': '$appId',
        'l': language,
        'cc': countryCode,
      }),
      cancelled: cancelled,
    );
    var envelope = _map(root['$appId']);
    if (envelope['success'] != true &&
        _includeAdultContent &&
        countryCode.toUpperCase() != _globalFallbackCountry) {
      root = await _getJson(
        Uri.https('store.steampowered.com', '/api/appdetails', {
          'appids': '$appId',
          'l': language,
          'cc': _globalFallbackCountry,
        }),
        cancelled: cancelled,
      );
      envelope = _map(root['$appId']);
    }
    if (envelope['success'] != true) {
      throw StoreException('Steam has no available details for AppID $appId');
    }
    final data = _map(envelope['data']);
    final name = data['name'];
    if (name is! String ||
        name.trim().isEmpty ||
        (data.containsKey('steam_appid') &&
            _integer(data['steam_appid']) != appId)) {
      throw const StoreException('Steam returned invalid game details');
    }
    final release = _map(data['release_date']);
    final platformMap = _map(data['platforms']);
    final priceData = _map(data['price_overview']);
    StorePrice? price;
    if (priceData.isNotEmpty) {
      final initialMinor = _integer(priceData['initial']);
      final finalMinor = _integer(priceData['final']);
      if (initialMinor != null && finalMinor != null) {
        price = StorePrice(
          currency: _string(priceData['currency']),
          initialMinor: initialMinor,
          finalMinor: finalMinor,
          discountPercent: _integer(priceData['discount_percent']) ?? 0,
          initialFormatted: _string(priceData['initial_formatted']),
          finalFormatted: _string(priceData['final_formatted']),
        );
      }
    }
    final isFree = data['is_free'] == true;
    final fullGame = _map(data['fullgame']);
    final parentAppId = _integer(fullGame['appid']);
    final parentName = _string(fullGame['name']);
    final parentGame =
        parentAppId != null && parentAppId > 0 && parentName.trim().isNotEmpty
        ? StoreGame(
            appId: parentAppId,
            name: parentName,
            headerImage: _image(null, parentAppId),
            type: 'game',
          )
        : null;
    final support = _map(data['support_info']);
    final metacritic = _map(data['metacritic']);
    final achievements = _map(data['achievements']);
    final description = _clean(_plainText(data['short_description']));
    final controllerSupport = _string(data['controller_support']).trim();
    return StoreGameDetails(
      appId: appId,
      name: name.trim(),
      headerImage: _image(data['header_image'], appId),
      backgroundImage: _media(data['background_raw'], data['background']),
      capsuleImage: _media(data['capsule_imagev5'], data['capsule_image']),
      price: price,
      priceText: price?.finalFormatted ?? '',
      releaseDate: _string(release['date']),
      comingSoon: release['coming_soon'] == true,
      isFree: isFree,
      platforms: [
        if (platformMap['windows'] == true) 'Windows',
        if (platformMap['mac'] == true) 'macOS',
        if (platformMap['linux'] == true) 'Linux',
      ],
      description: description,
      contentBlocks: _article(data, description),
      supportedLanguages: _languages(data['supported_languages']),
      reviews: _reviews(data['reviews']),
      legalNotice: _plainText(data['legal_notice']),
      drmNotice: _plainText(data['drm_notice']),
      extUserAccountNotice: _plainText(data['ext_user_account_notice']),
      type: _string(data['type']),
      parentGame: parentGame,
      website: _webUri(data['website']),
      supportUrl: _webUri(support['url']),
      supportEmail: _string(support['email']).trim(),
      metacriticUrl: _webUri(metacritic['url']),
      metacriticScore: _integer(metacritic['score']),
      recommendations: _integer(_map(data['recommendations'])['total']),
      dlcIds: _ids(data['dlc']).toList(growable: false),
      demos: [
        for (final demo in _objects(data['demos']))
          if (_integer(demo['appid']) case final id? when id > 0)
            (appId: id, description: _plainText(demo['description'])),
      ],
      packages: _packages(data),
      screenshots: [
        for (final item in _objects(data['screenshots']))
          if (_media(item['path_full'], item['path_thumbnail']) case final url
              when url.isNotEmpty)
            url,
      ],
      movies: _movies(data['movies']),
      developers: _strings(data['developers']),
      publishers: _strings(data['publishers']),
      genres: _descriptions(data['genres']),
      categories: _descriptions(data['categories']),
      requirements: _requirements(data),
      achievementCount: _integer(achievements['total']) ?? 0,
      achievements: [
        for (final item in _objects(achievements['highlighted']))
          if (_string(item['localized_name'], _string(item['name']))
              case final title when title.isNotEmpty)
            (name: title, icon: _media(item['path'], item['icon'])),
      ],
      controllerSupport: controllerSupport.isEmpty ? null : controllerSupport,
      requiredAge: _integer(data['required_age']) ?? 0,
      contentNotes: _plainText(_map(data['content_descriptors'])['notes']),
      ratings: _ratings(data['ratings']),
    );
  }

  Future<List<StoreGame>> dlc(int appId, {Future<void>? cancelled}) async {
    final game = await details(appId, cancelled: cancelled);
    return dlcForDetails(game, cancelled: cancelled);
  }

  Future<List<StoreGame>> dlcForDetails(
    StoreGameDetails game, {
    Future<void>? cancelled,
  }) => detailsForIds(game.dlcIds, cancelled: cancelled);

  Future<List<StoreGame>> detailsForIds(
    Iterable<int> appIds, {
    Future<void>? cancelled,
  }) async {
    final ids = appIds.toSet().toList(growable: false);
    final result = <StoreGame>[];
    // Bound concurrent Store API calls while preserving the requested order.
    for (var offset = 0; offset < ids.length; offset += 4) {
      result.addAll(
        await Future.wait(
          ids
              .skip(offset)
              .take(4)
              .map((id) => details(id, cancelled: cancelled)),
        ),
      );
    }
    return List.unmodifiable(result);
  }

  Future<Map<int, String>> typesForIds(
    Iterable<int> appIds, {
    Future<void>? cancelled,
  }) => _browseApps(
    appIds,
    (item) => switch (_integer(item['type'])) {
      0 => 'game',
      4 => 'dlc',
      _ => '',
    },
    cancelled: cancelled,
  );

  Future<Map<int, String>> namesForIds(
    Iterable<int> appIds, {
    Future<void>? cancelled,
  }) => _browseApps(
    appIds,
    (item) => _string(item['name']).trim(),
    cancelled: cancelled,
  );

  Future<Map<int, String>> _browseApps(
    Iterable<int> appIds,
    String Function(Map<String, dynamic>) select, {
    Future<void>? cancelled,
  }) async {
    final ids = appIds.toSet().toList(growable: false);
    final result = <int, String>{};
    // Large DLC catalogs need bounded input_json URLs.
    const batchSize = 50;
    for (var offset = 0; offset < ids.length; offset += batchSize) {
      final batch = ids.skip(offset).take(batchSize).toSet();
      final input = <String, Object>{
        'ids': [
          for (final id in batch) {'appid': id},
        ],
        'context': {'language': language, 'country_code': countryCode},
        'data_request': {'include_basic_info': true},
      };
      final root = await _getJson(
        Uri.https('api.steampowered.com', '/IStoreBrowseService/GetItems/v1/', {
          'input_json': jsonEncode(input),
        }),
        cancelled: cancelled,
      );
      final items = _map(root['response'])['store_items'];
      if (items is! List) {
        throw const StoreException('Steam returned invalid Store Browse data');
      }
      for (final item in _objects(items)) {
        final id = _integer(item['appid']);
        if (_integer(item['success']) != 1 ||
            id == null ||
            id <= 0 ||
            !batch.contains(id)) {
          continue;
        }
        final value = select(item);
        if (value.isNotEmpty) result[id] = value;
      }
    }
    return Map.unmodifiable(result);
  }

  Future<Map<String, dynamic>> _getJson(
    Uri uri, {
    Future<void>? cancelled,
  }) async {
    try {
      final request = _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'User-Agent': 'FlSteamLua/0.1 (Windows; Flutter)',
              if (_includeAdultContent) 'Cookie': 'birthtime=28800; mature_content=1; wants_mature_content=1; lastagecheckage=1-0-1990',
            },
          )
          .timeout(timeout);
      final response = cancelled == null
          ? await request
          : await Future.any<http.Response>([
              request,
              cancelled.then<http.Response>(
                (_) => throw const StoreRequestCancelled(),
              ),
            ]);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StoreException(
          'Steam request failed (HTTP ${response.statusCode})',
          statusCode: response.statusCode,
        );
      }
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        throw const StoreException('Steam returned invalid JSON data');
      }
      return decoded;
    } on StoreRequestCancelled {
      rethrow;
    } on StoreException {
      rethrow;
    } on TimeoutException catch (error) {
      throw StoreException('Steam request timed out', cause: error);
    } on http.ClientException catch (error) {
      throw StoreException(
        'Could not connect to Steam: ${error.message}',
        cause: error,
      );
    } on FormatException catch (error) {
      throw StoreException('Steam returned invalid JSON data', cause: error);
    }
  }

  Future<List<StoreGame>> _searchCatalog(
    String term,
    String country, {
    Future<void>? cancelled,
  }) async {
    final root = await _getJson(
      Uri.https('store.steampowered.com', '/api/storesearch/', {
        'term': term,
        'l': language,
        'cc': country,
      }),
      cancelled: cancelled,
    );
    final result = <StoreGame>[];
    for (final value in _list(root['items'])) {
      final item = _map(value);
      final appId = _integer(item['id']);
      final name = _clean(_string(item['name']));
      if (appId == null || appId <= 0 || name.isEmpty) continue;
      final platforms = _map(item['platforms']);
      final price = _map(item['price']);
      final isFree = price.isNotEmpty && _integer(price['final']) == 0;
      result.add(
        StoreGame(
          appId: appId,
          name: name,
          headerImage: _image(item['tiny_image'], appId),
          priceText: _formatCatalogPrice(price),
          platforms: [
            if (platforms['windows'] == true) 'Windows',
            if (platforms['mac'] == true) 'macOS',
            if (platforms['linux'] == true) 'Linux',
          ],
          isFree: isFree,
        ),
      );
    }
    return result;
  }

  Future<void> setCountryCode(String value) async {
    final normalized = value.trim().toUpperCase();
    if (!RegExp(r'^[A-Z]{2}$').hasMatch(normalized)) {
      throw const FormatException('Store region must be a two-letter code');
    }
    countryCode = normalized;
    await settings?.set('storeCountryCode', normalized);
  }

  bool get _includeAdultContent =>
      settings?.get<bool>('storeShowAdultContent', false) ?? false;

  void dispose() {
    if (_ownsClient) _client.close();
  }

  static Map<String, dynamic> _map(Object? value) =>
      value is Map<String, dynamic> ? value : const {};
  static List<dynamic> _list(Object? value) => value is List ? value : const [];
  static Iterable<Map<String, dynamic>> _objects(Object? value) =>
      _list(value).whereType<Map<String, dynamic>>();
  static List<String> _strings(Object? value) =>
      _list(value)
          .whereType<String>()
          .where((s) => s.trim().isNotEmpty)
          .toList(growable: false);
  static String _string(Object? value, [String fallback = '']) =>
      value is String ? value : fallback;
  static int? _integer(Object? value) => switch (value) {
    int n => n,
    String s => int.tryParse(s, radix: 10),
    _ => null,
  };
  static Set<int> _ids(Object? value) =>
      _list(value).map(_integer).whereType<int>().where((id) => id > 0).toSet();

  static List<String> _descriptions(Object? value) => [
    for (final item in _objects(value))
      if (item['description'] case final String text when text.isNotEmpty) text,
  ];

  static Uri? _webUri(Object? value) {
    if (value is! String || value.isEmpty) return null;
    final uri = Uri.tryParse(value.trim());
    if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) return null;
    return uri.scheme == 'https' || uri.scheme == 'http' ? uri : null;
  }

  static String _media(Object? primary, Object? secondary) =>
      (_webUri(primary) ?? _webUri(secondary))?.toString() ?? '';

  static String _plainText(Object? value) {
    if (value is! String || value.isEmpty) return '';
    final fragment = html.parseFragment(value);
    for (final tag in fragment.querySelectorAll('script,style,template')) {
      tag.remove();
    }
    for (final tag in fragment.querySelectorAll(
      'br,p,li,div,blockquote,h1,h2,h3,h4,h5,h6,tr',
    )) {
      if (tag.localName != 'br') tag.nodes.insert(0, dom.Text('\n'));
      tag.append(dom.Text('\n'));
    }
    return (fragment.text ?? '')
        .split('\n')
        .map(_clean)
        .where((line) => line.isNotEmpty)
        .join('\n');
  }

  static final _requirementsHeading = RegExp(
    r'^\s*<strong>\s*(?:Minimum|最低配置|Recommended|推荐配置)\s*[:：]\s*</strong>\s*(?=<br\b|<ul\b)',
    caseSensitive: false,
  );

  static List<StoreRequirements> _requirements(Map<String, dynamic> data) {
    String section(Object? value) =>
        _plainText(_string(value).replaceFirst(_requirementsHeading, ''));
    final result = <StoreRequirements>[];
    for (final (key, platform) in const [
      ('pc_requirements', 'Windows'),
      ('mac_requirements', 'macOS'),
      ('linux_requirements', 'Linux'),
    ]) {
      final requirements = _map(data[key]);
      if (requirements.isEmpty) continue;
      final minimum = section(requirements['minimum']);
      final recommended = section(requirements['recommended']);
      if (minimum.isNotEmpty || recommended.isNotEmpty) {
        result.add((
          platform: platform,
          minimum: minimum,
          recommended: recommended,
        ));
      }
    }
    return result;
  }

  static List<StoreMovie> _movies(Object? value) {
    final result = <StoreMovie>[];
    for (final movie in _objects(value)) {
      final mp4 = _map(movie['mp4']);
      final webm = _map(movie['webm']);
      final url =
          _webUri(mp4['max']) ??
          _webUri(mp4['480']) ??
          _webUri(movie['hls_h264']) ??
          _webUri(movie['dash_h264']) ??
          _webUri(webm['max']) ??
          _webUri(webm['480']) ??
          _webUri(movie['dash_av1']);
      final name = _string(movie['name']).trim();
      final thumbnail = _webUri(movie['thumbnail'])?.toString() ?? '';
      if (url != null) {
        result.add((name: name, thumbnail: thumbnail, url: url));
      }
    }
    return result;
  }

  static List<StorePackage> _packages(Map<String, dynamic> data) {
    final packages = {for (final id in _ids(data['packages'])) id: ''};
    for (final group in _objects(data['package_groups'])) {
      for (final sub in _objects(group['subs'])) {
        final id = _integer(sub['packageid']);
        if (id == null || id <= 0) continue;
        final option = _plainText(sub['option_text']);
        packages[id] = [
          option.isEmpty ? _plainText(group['title']) : option,
          _plainText(sub['percent_savings_text']),
          _plainText(sub['option_description']),
        ].where((part) => part.isNotEmpty).join(' ');
      }
    }
    return [
      for (final entry in packages.entries)
        (packageId: entry.key, title: entry.value),
    ];
  }

  static List<StoreLanguage> _languages(Object? value) {
    final lines = _plainText(value).split('\n');
    return [
      for (final name
          in lines
              .expand((line) => line.split(RegExp('[,，、]')))
              .map((part) => part.trim()))
        if (name.isNotEmpty && !name.startsWith('*'))
          (
            name: name.replaceAll('*', '').trim(),
            fullAudio: name.endsWith('*'),
          ),
    ];
  }

  static List<StoreReview> _reviews(Object? value) {
    final parts = _string(value)
        .split(RegExp(r'(?:<br\s*/?>\s*){2,}', caseSensitive: false));
    final reviews = <StoreReview>[];
    for (final part in parts) {
      final text = _plainText(part);
      if (text.isEmpty) continue;
      final lines = text.split('\n');
      reviews.add((quote: lines.first, credit: lines.skip(1).join(' ')));
    }
    return reviews;
  }

  // Steam folds the About section into detailed_description, often below
  // edition-specific banners. Keep the markup order and show each block once.
  static List<StoreContentBlock> _article(
    Map<String, dynamic> data,
    String summary,
  ) {
    final blocks = <StoreContentBlock>[];
    final seen = {summary, _string(data['name'])};
    final buffer = StringBuffer();
    void flush({bool heading = false}) {
      final text = _clean(buffer.toString());
      buffer.clear();
      if (text.isEmpty || !seen.add(text)) return;
      if (heading &&
          {'关于游戏', '关于这款游戏', 'about this game'}.contains(text.toLowerCase())) {
        return;
      }
      blocks.add(StoreParagraph(text, heading: heading));
    }

    void visit(dom.Node node) {
      if (node is dom.Text) {
        buffer.write(node.data);
        return;
      }
      if (node is! dom.Element) return;
      final tag = node.localName;
      if (const {'script', 'style', 'template'}.contains(tag)) return;
      if (tag == 'img' || tag == 'video') {
        flush();
        final attrs = node.attributes;
        final src = tag == 'video'
            ? attrs['poster']
            : attrs['src'] ?? attrs['data-src'];
        final uri = _webUri(src);
        if (uri == null || !seen.add(uri.toString())) return;
        final width = _integer(attrs['width']);
        final height = _integer(attrs['height']);
        blocks.add(
          StoreIllustration(
            uri.toString(),
            aspectRatio:
                width != null && height != null && width > 0 && height > 0
                ? width / height
                : null,
          ),
        );
        return;
      }
      final heading = const {'h1', 'h2', 'h3', 'h4', 'h5', 'h6'}.contains(tag);
      final block =
          heading ||
          const {'br', 'li', 'p', 'div', 'blockquote', 'tr'}.contains(tag);
      if (block) flush();
      node.nodes.forEach(visit);
      if (block) flush(heading: heading);
    }

    for (final source in {
      _string(data['detailed_description']),
      _string(data['about_the_game']),
    }) {
      if (source.isEmpty) continue;
      html.parseFragment(source).nodes.forEach(visit);
      flush();
    }
    return List.unmodifiable(blocks);
  }

  static Map<String, String> _ratings(Object? value) {
    final result = <String, String>{};
    for (final entry in _map(value).entries) {
      final item = _map(entry.value);
      final text = [
        _string(item['rating']),
        _clean(_plainText(item['descriptors'])),
        _clean(_plainText(item['interactive_elements'])),
      ].where((part) => part.isNotEmpty).join(' · ');
      if (text.isNotEmpty) result[entry.key] = text;
    }
    return result;
  }

  static String _clean(String value) =>
      value.replaceAll(RegExp(r'\s+'), ' ').trim();

  static String _formatCatalogPrice(Map<String, dynamic> price) {
    final value = _integer(price['final']);
    if (value == null || value <= 0) return '';
    final currency = _string(price['currency']).toUpperCase();
    final symbol = switch (currency) {
      'USD' => r'$',
      'CNY' => '¥',
      'EUR' => '€',
      'GBP' => '£',
      'JPY' => '¥',
      _ => '',
    };
    final amount = (value / 100).toStringAsFixed(value % 100 == 0 ? 0 : 2);
    return symbol.isEmpty ? '$currency $amount' : '$symbol$amount';
  }

  static String _image(Object? value, int appId) =>
      _webUri(value)?.toString() ??
      'https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/$appId/header.jpg';
}
