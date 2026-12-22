import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:async';
import 'dart:ui' as painting;

import 'package:fl_steam_lua/features/store/store_page.dart';
import 'package:fl_steam_lua/features/store/store_service.dart';
import 'package:flapp_ui/feedback.dart' as flapp;
import 'package:flapp_ui/form_page.dart';
import 'package:flapp_ui/page_progress.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/prism_test_app.dart';

class _PagedStoreService extends StoreService {
  final offsets = <int>[];
  final requests = <({String query, int offset})>[];
  final typeRequests = <List<int>>[];
  final knownTypes = <int, String>{};
  Completer<Map<int, String>>? pendingTypeRequest;
  Completer<StorePageResult>? pendingFirstPage;
  bool failNextMore = false;

  @override
  Future<StorePageResult> search(
    String query, {
    StoreCategory category = StoreCategory.popular,
    int offset = 0,
    int count = 25,
    Future<void>? cancelled,
  }) async {
    offsets.add(offset);
    requests.add((query: query, offset: offset));
    if (offset == 0) {
      final pending = pendingFirstPage;
      if (pending != null) {
        pendingFirstPage = null;
        return pending.future;
      }
      return const StorePageResult(
        items: [StoreGame(appId: 1, name: 'First game', headerImage: '')],
        totalCount: 60,
        nextOffset: 25,
        hasMore: true,
      );
    }
    if (failNextMore) {
      failNextMore = false;
      throw const StoreException('Steam request timed out');
    }
    return StorePageResult(
      items: [
        for (var index = 0; index < 25; index++)
          StoreGame(
            appId: 100 + index,
            name: 'Second page $index',
            headerImage: '',
          ),
      ],
      totalCount: 60,
      nextOffset: 50,
      hasMore: true,
    );
  }

  @override
  Future<Map<int, String>> typesForIds(
    Iterable<int> appIds, {
    Future<void>? cancelled,
  }) async {
    final ids = appIds.toList(growable: false);
    typeRequests.add(ids);
    final pending = pendingTypeRequest;
    if (pending != null && typeRequests.length == 1) return pending.future;
    return {for (final id in ids) id: ?knownTypes[id]};
  }
}

void main() {
  testWidgets('store marks DLC after its batch metadata resolves', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _PagedStoreService()
      ..knownTypes[1] = 'dlc'
      ..pendingTypeRequest = Completer<Map<int, String>>();
    addTearDown(service.dispose);

    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        home: StorePage(service: service, onOpenGame: (_) {}),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('store-card-dlc-1')), findsNothing);
    expect(service.typeRequests.first, [1]);
    service.pendingTypeRequest!.complete({1: 'dlc'});
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('store-card-dlc-1')), findsOneWidget);
    expect(find.text('DLC'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('store keeps existing results visible while refreshing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _PagedStoreService();
    addTearDown(service.dispose);

    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        home: StorePage(service: service, onOpenGame: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('First game'), findsOneWidget);
    expect(find.text('Second page 0'), findsOneWidget);

    final refresh = Completer<StorePageResult>();
    service.pendingFirstPage = refresh;
    await tester.tap(find.byKey(const ValueKey('store-refresh')));
    await tester.pump();

    expect(find.text('First game'), findsOneWidget);
    expect(find.text('Second page 0'), findsOneWidget);

    refresh.complete(
      const StorePageResult(
        items: [StoreGame(appId: 2, name: 'Refreshed game', headerImage: '')],
        totalCount: 1,
        nextOffset: 1,
        hasMore: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Refreshed game'), findsOneWidget);
    expect(find.text('First game'), findsNothing);
    expect(find.text('Second page 0'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('store appends pages automatically and exposes page jump', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _PagedStoreService();
    var directEntries = 0;
    addTearDown(service.dispose);

    await tester.pumpWidget(
      TestApp(
        theme: appui.buildAppTheme().copyWith(platform: TargetPlatform.windows),
        scrollBehavior: const ui.BaseScrollBehavior(),
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        home: StorePage(
          service: service,
          onOpenGame: (_) {},
          onDirectEntry: () => directEntries++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(service.offsets, [0, 25]);
    expect(find.text('First game'), findsOneWidget);
    expect(find.text('Second page 0'), findsOneWidget);
    expect(find.text('Details'), findsNothing);
    expect(find.textContaining('of 60 games'), findsNothing);
    final imageSize = tester.getSize(
      find.byKey(const ValueKey('store-card-image-1')),
    );
    final cardSize = tester.getSize(find.byKey(const ValueKey('store-card-1')));
    final scrollbar = find.byWidgetPredicate(
      (widget) => widget is RawScrollbar,
    );
    expect(scrollbar, findsOneWidget);
    expect(imageSize.width, greaterThan(230));
    expect(imageSize.height, closeTo(cardSize.height, .01));
    expect(imageSize.width / cardSize.width, closeTo(.48, .01));
    expect(find.byKey(const ValueKey('store-region-menu')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('store-direct-entry')));
    expect(directEntries, 1);
    expect(find.byKey(const ValueKey('store-adult-content')), findsOneWidget);
    expect(find.byType(PageProgressCapsule), findsOneWidget);
    expect(find.text('2 / 3'), findsOneWidget);

    await tester.tap(find.byType(PageProgressCapsule));
    await tester.pumpAndSettle();
    expect(find.byType(FormPage), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('store cover fades into the card at fractional display scale', (
    tester,
  ) async {
    const scale = 1.25;
    tester.view.devicePixelRatio = scale;
    tester.view.physicalSize = const Size(1201, 801);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _PagedStoreService();
    addTearDown(service.dispose);
    final capture = GlobalKey();
    await tester.pumpWidget(
      TestApp(
        theme: ThemeData(
          colorScheme: const ColorScheme.light(
            surfaceContainerHighest: Colors.black,
            surfaceBright: Colors.white,
          ),
        ),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        home: RepaintBoundary(
          key: capture,
          child: StorePage(service: service, onOpenGame: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final cover = tester.getRect(
      find.byKey(const ValueKey('store-card-image-1')),
    );
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(capture),
    );
    final edge = boundary.globalToLocal(cover.centerRight).dx * scale;
    expect((edge - edge.round()).abs(), greaterThan(.05));

    // One scanline crosses only the solid placeholder, its fade, and the card.
    final y = (boundary.globalToLocal(cover.topCenter).dy * scale + 22).round();
    final samples = (await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: scale);
      try {
        final rgba = (await image.toByteData(
          format: painting.ImageByteFormat.rawRgba,
        ))!;
        return [
          for (var x = edge.floor() - 80; x <= edge.ceil() + 3; x++)
            rgba.getUint8((y * image.width + x) * 4),
        ];
      } finally {
        image.dispose();
      }
    }))!;
    expect(samples.first, lessThan(8));
    expect(samples.last, greaterThan(247));
    expect(samples[samples.length ~/ 2], inInclusiveRange(55, 190));
    for (var i = 1; i < samples.length; i++) {
      expect(
        samples[i] - samples[i - 1],
        inInclusiveRange(-2, 10),
        reason: 'Adjacent physical pixels at the cover edge: $samples',
      );
    }
  });

  testWidgets('failed store page can be retried from the notification', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _PagedStoreService()..failNextMore = true;
    addTearDown(service.dispose);

    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        home: flapp.StatusManager(
          child: StorePage(service: service, onOpenGame: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(service.offsets, [0, 25]);
    expect(find.text('First game'), findsOneWidget);
    expect(
      find.text(lookupAppLocalizations(const Locale('en')).storeUnavailable),
      findsOneWidget,
    );
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(service.offsets, [0, 25, 25]);
    expect(find.text('Second page 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('store search waits for the final debounced query', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _PagedStoreService();
    addTearDown(service.dispose);

    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        home: StorePage(service: service, onOpenGame: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    final initialRequests = service.requests.length;

    await tester.tap(find.byKey(const ValueKey('toolbar-search-button')));
    await tester.pumpAndSettle();
    final field = find.byType(TextField).first;
    await tester.enterText(field, 'a');
    await tester.pump(const Duration(milliseconds: 700));
    expect(service.requests.length, initialRequests);

    await tester.enterText(field, 'ab');
    await tester.pump(const Duration(milliseconds: 799));
    expect(service.requests.length, initialRequests);

    await tester.pump(const Duration(milliseconds: 2));
    await tester.pumpAndSettle();
    expect(service.requests, contains((query: 'ab', offset: 0)));
    expect(
      service.requests.where(
        (request) => request.query == 'a' && request.offset == 0,
      ),
      isEmpty,
    );
    expect(tester.takeException(), isNull);
  });
}
