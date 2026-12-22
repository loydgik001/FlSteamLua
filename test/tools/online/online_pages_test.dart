import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:async';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/tools/online/online_pages.dart';
import 'package:fl_steam_lua/features/tools/online/online_fix_666_service.dart';
import 'package:fl_steam_lua/features/tools/online/online_fix_666_view.dart';
import 'package:fl_steam_lua/features/tools/online/online_services.dart';
import 'package:prism_ui/card.dart';
import 'package:flapp_ui/form_page.dart';
import 'package:flapp_ui/page_progress.dart';
import 'package:flapp_ui/scaffold.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flapp_ui/flapp_ui.dart' as flapp;

import '../../helpers/prism_test_app.dart';

class _PageTrainerService extends TrainerService {
  _PageTrainerService({
    required super.paths,
    required super.settings,
    required super.client,
  });

  List<DownloadedTrainer> localDownloads = [];
  final catalogueLoaded = Completer<void>();

  @override
  Future<void> loadBindings() async {}

  @override
  Future<List<DownloadedTrainer>> downloaded() async => localDownloads;

  Future<void> readLocalDownloads() async {
    localDownloads = await super.downloaded();
  }

  @override
  Future<List<TrainerEntry>> recent({int count = 20}) async {
    final entries = await super.recent(count: count);
    catalogueLoaded.complete();
    return entries;
  }
}

class _FixtureOnlineFixService extends OnlineFixService {
  _FixtureOnlineFixService({required super.paths})
    : super(requestGap: Duration.zero);

  bool fail = false;
  bool appendFail = false;
  int calls = 0;

  @override
  Future<OnlineFixFeedPage> feed(OnlineFixFeed feed, {int page = 1}) async {
    calls++;
    if (fail || (appendFail && page > 1)) {
      throw const FormatException('fixture feed failure');
    }
    return OnlineFixFeedPage(
      entries: [
        OnlineFixEntry(
          title: 'Fixture $page',
          url: 'https://online-fix.me/fixture-$page.html',
        ),
      ],
      page: page,
      pages: 2,
    );
  }

  @override
  Future<List<OnlineFixEntry>> search(String query) async => const [];
}

class _FixtureOnlineFix666Service extends OnlineFix666Service {
  final requests = <(String, int)>[];
  bool failDetails = false;

  @override
  Future<OnlineFixFeedPage> list({String query = '', int page = 1}) async {
    requests.add((query, page));
    return OnlineFixFeedPage(
      entries: List.generate(
        20,
        (index) => OnlineFixEntry(
          title: '$query $page / $index',
          url: 'https://www.onlinefix666.com/$query-$page-$index.html',
        ),
      ),
      page: page,
      pages: 2,
    );
  }

  @override
  Future<OnlineFix666Detail> details(String url) async {
    if (failDetails) throw const FormatException('cloud detail fixture');
    return OnlineFix666Detail(
      entry: OnlineFixEntry(title: 'Cloud fix', url: url),
      instructions: 'Fixture setup instructions',
      links: const [
        OnlineFix666Link(
          label: '百度网盘',
          url: 'https://www.onlinefix666.com/dl/baidu/1822/',
          accessCode: 'abcd',
        ),
      ],
    );
  }
}

void main() {
  late Directory temp;
  late AppPaths paths;
  late SettingsStore settings;
  late TaskCenter tasks;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('flsl-online-page-');
    paths = AppPaths(temp.path);
    await paths.initialize();
    settings = SettingsStore(paths);
    tasks = TaskCenter();
  });
  tearDown(() async {
    tasks.dispose();
    settings.dispose();
    await temp.delete(recursive: true);
  });
  Widget app(Widget page) => TestApp(
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: appLocalizationsDelegates,
    home: page,
  );
  void largeView(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets(
    'trainer starts with a real catalogue and keeps downloaded management reachable',
    (tester) async {
      largeView(tester);
      final requests = <Uri>[];
      final service = _PageTrainerService(
        paths: paths,
        settings: settings,
        client: MockClient((request) async {
          requests.add(request.url);
          if (request.url.path == '/trainer/fixture/') {
            return http.Response(
              '<h1>Fixture Trainer</h1><div class="entry-content">'
              'A long trainer description with supported game versions and notes.'
              '</div><a class="attachment-link" href="/files/fixture.zip">'
              'Download</a><time datetime="2026-11-03"></time>',
              200,
            );
          }
          return http.Response(
            '<article class="post-standard"><h2 class="post-title">'
            '<a href="/trainer/fixture/">Fixture Trainer</a></h2></article>',
            200,
          );
        }),
      );
      addTearDown(service.dispose);
      final file = File(paths.file('downloads/trainers/Local Trainer.exe'));
      await tester.runAsync(() async {
        await file.parent.create(recursive: true);
        await file.writeAsBytes([1]);
        await service.readLocalDownloads();
      });
      await tester.pumpWidget(
        app(
          TrainerToolsPage(
            appPaths: paths,
            settings: settings,
            tasks: tasks,
            service: service,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        service.catalogueLoaded.isCompleted,
        isTrue,
        reason: 'The real catalogue request and parser must finish before checking the browse UI.',
      );
      expect(requests.any((uri) => uri.host == 'flingtrainer.com'), isTrue);
      expect(find.text('Fixture'), findsOneWidget);
      expect(find.byType(Card), findsWidgets);
      final grid = tester.widget<GridView>(find.byType(GridView));
      final gridDelegate =
          grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
      expect(gridDelegate.crossAxisCount, 3);
      expect(gridDelegate.mainAxisExtent, 220);
      expect(find.byKey(const ValueKey('trainer-source-menu')), findsOneWidget);
      expect(find.byKey(const ValueKey('trainer-count')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(
        find.byKey(
          const ValueKey('trainer-https://flingtrainer.com/trainer/fixture/'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(flapp.ExpandableTextCard), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('side-sheet-close')));
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(700, 900);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('My trainers'));
      await tester.pumpAndSettle();
      expect(find.text('Local'), findsOneWidget);
      expect(find.byTooltip('Manage trainer'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Game bindings'));
      await tester.pumpAndSettle();
      expect(find.text('Add binding'), findsOneWidget);
      await tester.tap(find.text('Add binding'));
      await tester.pumpAndSettle();
      expect(find.byType(FormPage), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'online fix detail uses a side sheet with navigable directories',
    (tester) async {
      largeView(tester);
      final service = OnlineFixService(
        paths: paths,
        requestGap: Duration.zero,
        client: MockClient((request) async {
          if (request.url.path == '/index.php') {
            return http.Response(
              '<div class="news-search"><div><a class="big-link" href="/fixture.html"></a>'
              '<h2 class="title">Fixture</h2></div></div>',
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }
          if (request.url.path == '/fixture.html') {
            return http.Response(
              '<h1 id="news-title">Fixture</h1><div class="lightedited">'
              'Updated: 15 August 2026, 12:35. The patch follows version 1.29.163709 '
              'and includes a long explanation that must wrap without moving the row label.'
              '</div><div class="quote"><a href="https://online-fix.me:2053/uploads/Fixture/">Files</a></div>'
              '<div itemprop="articleBody">Fixture instructions</div>',
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }
          return http.Response(
            '<pre><a href="nested/">nested/</a></pre>',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }),
      );
      addTearDown(service.dispose);
      await tester.pumpWidget(
        app(
          flapp.AppScaffold(
            title: 'Game patches',
            body: OnlineFixView(
              service: service,
              query: 'Fixture',
              onDownload: (_, _, _) async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AppScaffold), findsOneWidget);
      final resultTitle = find.byKey(
        const ValueKey('online-fix-title-https://online-fix.me/fixture.html'),
      );
      expect(resultTitle, findsOneWidget);
      await tester.tap(resultTitle);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('side-sheet-close')), findsOneWidget);
      expect(find.byType(flapp.ExpandableTextCard), findsOneWidget);
      expect(find.text('nested'), findsOneWidget);
      await tester.tap(find.text('nested'));
      await tester.pumpAndSettle();
      expect(find.text('Parent folder'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('side-sheet-close')));
      await tester.pumpAndSettle();
      expect(resultTitle, findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('online fix detail failure offers retry and technical details', (
    tester,
  ) async {
    largeView(tester);
    var failDetails = true;
    final service = OnlineFixService(
      paths: paths,
      requestGap: Duration.zero,
      client: MockClient((request) async {
        if (request.url.path == '/fixture.html') {
          if (failDetails) {
            throw const FormatException('fixture detail failure');
          }
          return http.Response(
            '<h1 id="news-title">Fixture</h1><div itemprop="articleBody">Ready</div>',
            200,
          );
        }
        return http.Response(
          '<div class="news-search"><div><a class="big-link" href="/fixture.html"></a>'
          '<h2 class="title">Fixture</h2></div></div>',
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      }),
    );
    addTearDown(service.dispose);
    await tester.pumpWidget(
      app(
        OnlineFixView(
          service: service,
          query: 'Fixture',
          onDownload: (_, _, _) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fixture'));
    await tester.pumpAndSettle();
    expect(find.text('Operation failed'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Details'), findsOneWidget);
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(find.textContaining('fixture detail failure'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    failDetails = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Ready'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('online fix feed appends the next page on scroll fill', (
    tester,
  ) async {
    largeView(tester);
    String articles(int count, String prefix) => List.generate(
      count,
      (index) =>
          '<article class="news"><div class="article">'
          '<a class="big-link" href="/games/$prefix-$index.html"></a>'
          '<h2 class="title">$prefix $index</h2>'
          '<time datetime="2026-11-03"></time></div></article>',
    ).join();
    final service = OnlineFixService(
      paths: paths,
      requestGap: Duration.zero,
      client: MockClient((request) async {
        if (request.url.path == '/page/2/') {
          return http.Response(
            '${articles(20, 'Second page')}'
            '<nav class="pagination"><a href="/page/9/">9</a></nav>',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        return http.Response(
          '${articles(1, 'First page')}'
          '<nav class="pagination"><a href="/page/2/">2</a></nav>',
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      }),
    );
    addTearDown(service.dispose);
    await tester.pumpWidget(
      app(
        flapp.AppScaffold(
          title: 'Game patches',
          body: OnlineFixView(service: service, onDownload: (_, _, _) async {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('First page 0'), findsOneWidget);
    expect(find.text('Second page 0'), findsOneWidget);
    expect(find.byType(PageProgressCapsule), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('empty online fix state does not show a retry action', (
    tester,
  ) async {
    largeView(tester);
    final service = _FixtureOnlineFixService(paths: paths);
    addTearDown(service.dispose);
    service.fail = false;
    await tester.pumpWidget(
      app(OnlineFixView(service: service, onDownload: (_, _, _) async {})),
    );
    await tester.pumpAndSettle();
    // The fixture has content, so search for a term that has no match.
    await tester.pumpWidget(
      app(
        OnlineFixView(
          service: service,
          query: 'no-match',
          onDownload: (_, _, _) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No matching online fixes'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('online fix feed failure exposes retry and details', (
    tester,
  ) async {
    largeView(tester);
    final service = _FixtureOnlineFixService(paths: paths)..fail = true;
    addTearDown(service.dispose);
    await tester.pumpWidget(
      app(OnlineFixView(service: service, onDownload: (_, _, _) async {})),
    );
    await tester.pumpAndSettle();
    expect(find.text('Operation failed'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Details'), findsOneWidget);
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(find.textContaining('fixture feed failure'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    service.fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Fixture 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('append failure keeps existing online fixes visible', (
    tester,
  ) async {
    largeView(tester);
    final service = _FixtureOnlineFixService(paths: paths)..appendFail = true;
    addTearDown(service.dispose);
    await tester.pumpWidget(
      app(
        flapp.StatusManager(
          child: OnlineFixView(
            service: service,
            onDownload: (_, _, _) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Fixture 1'), findsOneWidget);
    final scroll = tester
        .widget<ScrollView>(find.byType(ListView).first)
        .controller!;
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('Fixture 1'), findsOneWidget);
    expect(
      find.text(lookupAppLocalizations(const Locale('en')).operationFailed),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);
    service.appendFail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Fixture 1'), findsOneWidget);
    expect(find.text('Fixture 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'OnlineFix666 search paginates and a changed query resets results',
    (tester) async {
      largeView(tester);
      final service = _FixtureOnlineFix666Service();
      addTearDown(service.close);
      Widget page(String query) => app(
        flapp.AppScaffold(
          title: 'Game patches',
          body: OnlineFix666View(service: service, query: query),
        ),
      );
      await tester.pumpWidget(page('first'));
      await tester.pumpAndSettle();
      expect(service.requests, [('first', 1)]);
      expect(find.byType(PageProgressCapsule), findsOneWidget);
      final scroll = tester
          .widget<ScrollView>(find.byType(ListView).first)
          .controller!;
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(service.requests, [('first', 1), ('first', 2)]);
      await tester.pumpWidget(page('second'));
      await tester.pumpAndSettle();
      expect(service.requests.last, ('second', 1));
      expect(find.text('second 1 / 0'), findsOneWidget);
      expect(find.text('first 1 / 0'), findsNothing);
      expect(scroll.offset, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('OnlineFix666 detail retries and copies its cloud access code', (
    tester,
  ) async {
    largeView(tester);
    final service = _FixtureOnlineFix666Service()..failDetails = true;
    addTearDown(service.close);
    await tester.pumpWidget(
      app(OnlineFix666View(service: service, query: 'fix')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('fix 1 / 0'));
    await tester.pumpAndSettle();
    expect(find.text('Operation failed'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    service.failDetails = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    const url = 'https://www.onlinefix666.com/dl/baidu/1822/';
    final copy = find.byKey(const ValueKey('online-fix-666-code-$url'));
    await tester.ensureVisible(copy);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(copied, 'abcd');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
