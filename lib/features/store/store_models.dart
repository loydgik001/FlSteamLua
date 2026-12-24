import '../../core/game_entry.dart';

enum StoreCategory {
  all(''),
  popular('topsellers'),
  newReleases('newreleases'),
  specials('specials'),
  comingSoon('comingsoon');

  const StoreCategory(this.filter);
  final String filter;
}

class StorePrice {
  const StorePrice({
    required this.currency,
    required this.initialMinor,
    required this.finalMinor,
    required this.discountPercent,
    required this.initialFormatted,
    required this.finalFormatted,
  });

  final String currency;
  final int initialMinor;
  final int finalMinor;
  final int discountPercent;
  final String initialFormatted;
  final String finalFormatted;
}

class StoreGame {
  const StoreGame({
    required this.appId,
    required this.name,
    required this.headerImage,
    this.priceText = '',
    this.releaseDate = '',
    this.platforms = const [],
    this.isFree = false,
    this.comingSoon = false,
    this.type = '',
  });

  final int appId;
  final String name;
  final String headerImage;
  final String priceText;
  final String releaseDate;
  final List<String> platforms;
  final bool isFree;
  final bool comingSoon;
  final String type;

  bool get isDlc => type.toLowerCase() == 'dlc';

  Uri get storeUri => Uri.https('store.steampowered.com', '/app/$appId/');

  GameEntry toGameEntry() =>
      GameEntry(appId: appId, name: name, coverUrl: headerImage);
}

typedef StoreRequirements = ({
  String platform,
  String minimum,
  String recommended,
});
typedef StoreMovie = ({String name, String thumbnail, Uri url});
typedef StoreAchievement = ({String name, String icon});
typedef StoreDemo = ({int appId, String description});
typedef StorePackage = ({int packageId, String title});
typedef StoreReview = ({String quote, String credit});
typedef StoreLanguage = ({String name, bool fullAudio});

sealed class StoreContentBlock {
  const StoreContentBlock();
}

class StoreParagraph extends StoreContentBlock {
  const StoreParagraph(this.text, {this.heading = false});

  final String text;
  final bool heading;
}

class StoreIllustration extends StoreContentBlock {
  const StoreIllustration(this.url, {this.aspectRatio});

  final String url;
  final double? aspectRatio;
}

class StoreGameDetails extends StoreGame {
  const StoreGameDetails({
    required super.appId,
    required super.name,
    required super.headerImage,
    super.priceText,
    super.releaseDate,
    super.platforms,
    super.isFree,
    super.comingSoon,
    this.description = '',
    this.supportedLanguages = const [],
    this.reviews = const [],
    this.legalNotice = '',
    this.drmNotice = '',
    this.extUserAccountNotice = '',
    super.type = '',
    this.website,
    this.supportUrl,
    this.supportEmail = '',
    this.metacriticUrl,
    this.metacriticScore,
    this.recommendations,
    this.price,
    this.dlcIds = const [],
    this.demos = const [],
    this.packages = const [],
    this.backgroundImage = '',
    this.capsuleImage = '',
    this.screenshots = const [],
    this.movies = const [],
    this.developers = const [],
    this.publishers = const [],
    this.genres = const [],
    this.categories = const [],
    this.requirements = const [],
    this.achievementCount = 0,
    this.achievements = const [],
    this.controllerSupport,
    this.requiredAge = 0,
    this.contentNotes = '',
    this.ratings = const {},
    this.parentGame,
    this.contentBlocks = const [],
  });

  final String description;
  final List<StoreLanguage> supportedLanguages;
  final List<StoreReview> reviews;
  final String legalNotice;
  final String drmNotice;
  final String extUserAccountNotice;
  final Uri? website;
  final Uri? supportUrl;
  final String supportEmail;
  final Uri? metacriticUrl;
  final int? metacriticScore;
  final int? recommendations;
  final StorePrice? price;
  final List<int> dlcIds;
  final List<StoreDemo> demos;
  final List<StorePackage> packages;
  final String backgroundImage;
  final String capsuleImage;
  final List<String> screenshots;
  final List<StoreMovie> movies;
  final List<String> developers;
  final List<String> publishers;
  final List<String> genres;
  final List<String> categories;
  final List<StoreRequirements> requirements;
  final int achievementCount;
  final List<StoreAchievement> achievements;
  final String? controllerSupport;
  final int requiredAge;
  final String contentNotes;
  final Map<String, String> ratings;
  final StoreGame? parentGame;
  final List<StoreContentBlock> contentBlocks;
}

class StorePageResult {
  const StorePageResult({
    required this.items,
    required this.totalCount,
    required this.nextOffset,
    required this.hasMore,
  });

  final List<StoreGame> items;
  final int totalCount;
  final int nextOffset;
  final bool hasMore;
}

class StoreException implements Exception {
  const StoreException(this.message, {this.statusCode, this.cause});
  final String message;
  final int? statusCode;
  final Object? cause;

  @override
  String toString() => message;
}

class StoreRequestCancelled implements Exception {
  const StoreRequestCancelled();

  @override
  String toString() => 'Store request cancelled';
}
