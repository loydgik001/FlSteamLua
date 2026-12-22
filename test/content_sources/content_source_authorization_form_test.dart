import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:async';

import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/content_sources/content_source_authorization.dart';
import 'package:fl_steam_lua/features/content_sources/content_source_authorization_form.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/prism_test_app.dart';

class _Authorization extends ContentSourceAuthorization {
  bool isAuthorized = false;
  DateTime? expiry;
  int verificationRequests = 0;
  int signOutRequests = 0;
  final submittedCodes = <String>[];
  Completer<ContentSourceVerification>? pendingVerification;
  Completer<void>? pendingAuthorization;
  Object? authorizationError;
  int browserRequests = 0;
  int browserCancellations = 0;
  ContentSourceVerification? submittedBrowserVerification;
  Completer<void>? pendingBrowserAuthorization;
  ContentSourceVerification verification = ContentSourceVerification(
    link: Uri.parse('https://verification.example.test/current'),
    description: 'Get the current verification code.',
  );

  @override
  bool get authorized => isAuthorized;

  @override
  DateTime? get expiresAt => expiry;

  @override
  Future<ContentSourceVerification> fetchVerification() async {
    verificationRequests++;
    final pending = pendingVerification;
    if (pending != null) return pending.future;
    return verification;
  }

  @override
  Future<void> authorize(String code) async {
    submittedCodes.add(code);
    await pendingAuthorization?.future;
    final error = authorizationError;
    if (error != null) throw error;
    isAuthorized = true;
    notifyListeners();
  }

  @override
  Future<void> authorizeInBrowser(
    ContentSourceVerification verification, {
    required Future<bool> Function(Uri) openBrowser,
    required Future<void> cancelled,
  }) async {
    browserRequests++;
    submittedBrowserVerification = verification;
    final error = authorizationError;
    if (error != null) throw error;
    if (!await openBrowser(verification.link)) {
      throw const ContentSourceBrowserAuthException(
        ContentSourceBrowserAuthFailure.openFailed,
      );
    }
    await Future.any<void>([
      pendingBrowserAuthorization?.future ?? Future<void>.value(),
      cancelled.then((_) {
        browserCancellations++;
        throw const TaskCancelled();
      }),
    ]);
    isAuthorized = true;
    notifyListeners();
  }

  @override
  Future<void> signOut() async {
    signOutRequests++;
    isAuthorized = false;
    expiry = null;
    notifyListeners();
  }
}

void main() {
  final texts = localizationsFor('en');
  late _Authorization authorization;

  setUp(() => authorization = _Authorization());
  tearDown(() => authorization.dispose());

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> mount(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: appui.buildAppTheme(),
        builder: (_, child) => flapp.StatusManager(child: child!),
        home: TestPage(
          child: Builder(
            builder: (context) => TextButton(
              onPressed: () => ui.showFormSheet<void>(
                context: context,
                builder: (_) => ContentSourceAuthorizationForm(
                  name: 'Example content source',
                  authorization: authorization,
                ),
              ),
              child: const Text('Configure source'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Configure source'));
    await settle(tester);
  }

  Finder codeField() => find.descendant(
    of: find.byKey(const ValueKey('source-verification-code')),
    matching: find.byType(TextFormField),
  );

  TextButton authorizeButton(WidgetTester tester) => tester.widget<TextButton>(
    find.widgetWithText(TextButton, texts.authorize),
  );

  TextButton browserAuthorizeButton(WidgetTester tester) =>
      tester.widget<TextButton>(
        find.widgetWithText(TextButton, texts.sourceBrowserAuthorize),
      );

  List<MethodCall> useBrowserVerification(
    WidgetTester tester, {
    bool launchSucceeds = true,
  }) {
    authorization.verification = ContentSourceVerification(
      link: Uri.parse('https://fixture.test/authorize'),
      description: 'The source uses your browser session.',
      browser: const ContentSourceBrowserVerification(
        port: 8801,
        origin: 'https://fixture.test',
        callbackPath: '/bind',
        probes: {
          '/ping': {'ok': true},
        },
      ),
    );
    final calls = <MethodCall>[];
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return launchSucceeds;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    return calls;
  }

  void expectSharedError(WidgetTester tester) {
    expect(find.text(texts.operationFailedDetails), findsOneWidget);
    expect(find.text(texts.details), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(flapp.FormPage),
        matching: find.text(texts.operationFailedDetails),
      ),
      findsNothing,
    );
    for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(field.decoration?.errorText, isNull);
    }
  }

  testWidgets('loads the QR link and refreshes it through the form action', (
    tester,
  ) async {
    final first = Completer<ContentSourceVerification>();
    authorization.pendingVerification = first;
    await mount(tester);
    expect(authorization.verificationRequests, 1);
    expect(find.byType(ui.ActivityIndicator), findsOneWidget);
    expect(find.byType(flapp.QrCodeView), findsNothing);
    expect(authorizeButton(tester).onPressed, isNull);

    first.complete(authorization.verification);
    await settle(tester);
    final qr = tester.widget<flapp.QrCodeView>(
      find.byKey(const ValueKey('source-verification-qr')),
    );
    expect(qr.data, authorization.verification.link.toString());
    expect(find.text(authorization.verification.description), findsOneWidget);
    expect(find.text(texts.sourceOpenVerification), findsOneWidget);
    expect(find.byType(flapp.FormRowTextField), findsOneWidget);
    expect(authorizeButton(tester).onPressed, isNull);

    final refreshed = Completer<ContentSourceVerification>();
    authorization.pendingVerification = refreshed;
    await tester.tap(find.byTooltip(texts.sourceRefreshVerification));
    await settle(tester);
    expect(authorization.verificationRequests, 2);
    expect(find.byType(flapp.QrCodeView), findsNothing);
    refreshed.complete(
      ContentSourceVerification(
        link: Uri.parse('https://verification.example.test/refreshed'),
      ),
    );
    await settle(tester);
    expect(
      tester.widget<flapp.QrCodeView>(find.byType(flapp.QrCodeView)).data,
      'https://verification.example.test/refreshed',
    );
    expect(find.text(texts.sourceVerificationHint), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('submits the entered code once and closes with shared success', (
    tester,
  ) async {
    authorization.pendingAuthorization = Completer<void>();
    await mount(tester);
    await tester.enterText(codeField(), '   ');
    await tester.pump();
    expect(authorizeButton(tester).onPressed, isNull);

    await tester.enterText(codeField(), '246810');
    await tester.pump();
    expect(authorizeButton(tester).onPressed, isNotNull);
    await tester.tap(find.text(texts.authorize));
    await settle(tester);
    expect(authorization.submittedCodes, ['246810']);
    expect(
      tester.widget<flapp.FormPage>(find.byType(flapp.FormPage)).saving,
      isTrue,
    );
    expect(
      tester
          .widget<flapp.FormRowTextField>(find.byType(flapp.FormRowTextField))
          .enabled,
      isFalse,
    );

    authorization.pendingAuthorization!.complete();
    await settle(tester);
    expect(authorization.authorized, isTrue);
    expect(find.byType(ContentSourceAuthorizationForm), findsNothing);
    expect(find.text(texts.sourceAuthorizationSucceeded), findsOneWidget);
    expect(find.text('Configure source'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'authorization errors use shared feedback and preserve the code',
    (tester) async {
      authorization.authorizationError = StateError(
        'fixture authorization denied',
      );
      await mount(tester);
      await tester.enterText(codeField(), '246810');
      await tester.pump();
      await tester.tap(find.text(texts.authorize));
      await settle(tester);

      expect(authorization.submittedCodes, ['246810']);
      expect(authorization.authorized, isFalse);
      expect(find.byType(ContentSourceAuthorizationForm), findsOneWidget);
      expectSharedError(tester);
      expect(find.textContaining('fixture authorization denied'), findsNothing);
      expect(
        tester.widget<TextFormField>(codeField()).controller!.text,
        '246810',
      );
      expect(authorizeButton(tester).onPressed, isNotNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('verification failures expose retry and recover the QR link', (
    tester,
  ) async {
    final pending = Completer<ContentSourceVerification>();
    authorization.pendingVerification = pending;
    await mount(tester);
    pending.completeError(StateError('fixture verification unavailable'));
    await settle(tester);
    expectSharedError(tester);
    expect(
      find.textContaining('fixture verification unavailable'),
      findsNothing,
    );
    expect(find.text(texts.sourceVerificationUnavailable), findsOneWidget);
    expect(find.byType(ui.NullStatus), findsOneWidget);
    expect(find.byType(flapp.QrCodeView), findsNothing);
    expect(authorizeButton(tester).onPressed, isNull);

    authorization.pendingVerification = null;
    await tester.tap(find.text(texts.retry));
    await settle(tester);
    expect(authorization.verificationRequests, 2);
    expect(find.byType(flapp.QrCodeView), findsOneWidget);
    expect(find.text(texts.sourceVerificationUnavailable), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'shows authorization expiry and updates the same form on sign out',
    (tester) async {
      authorization
        ..isAuthorized = true
        ..expiry = DateTime(2030, 2, 3, 4, 5);
      await mount(tester);
      final original = tester.element(
        find.byType(ContentSourceAuthorizationForm),
      );
      expect(find.text(texts.sourceAuthorized), findsOneWidget);
      expect(
        find.text(texts.sourceAuthorizationExpiresAt('2030-02-03 04:05')),
        findsOneWidget,
      );
      await tester.tap(find.text(texts.signOut));
      await settle(tester);

      expect(authorization.signOutRequests, 1);
      expect(authorization.authorized, isFalse);
      expect(find.text(texts.sourceAuthorizationRequired), findsOneWidget);
      expect(find.text(texts.signOut), findsNothing);
      expect(
        find.text(texts.sourceAuthorizationExpiresAt('2030-02-03 04:05')),
        findsNothing,
      );
      expect(
        identical(
          tester.element(find.byType(ContentSourceAuthorizationForm)),
          original,
        ),
        isTrue,
      );
      expect(find.byType(flapp.QrCodeView), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('API key mode masks input and opens the authorization website', (
    tester,
  ) async {
    final launches = useBrowserVerification(tester);
    authorization.verification = ContentSourceVerification(
      link: Uri.parse('https://fixture.test/account/api-key'),
      description: 'Create a key on your account page.',
      inputType: 'apiKey',
    );
    await mount(tester);
    expect(find.byType(flapp.QrCodeView), findsNothing);
    expect(
      find.byKey(const ValueKey('source-verification-code')),
      findsNothing,
    );
    expect(find.text(texts.sourceApiKey), findsOneWidget);
    final field = find.descendant(
      of: find.byType(flapp.FormRowSecretTextField),
      matching: find.byType(TextFormField),
    );
    expect(
      tester
          .widget<TextField>(
            find.descendant(of: field, matching: find.byType(TextField)),
          )
          .obscureText,
      isTrue,
    );
    expect(authorizeButton(tester).onPressed, isNull);
    expect(launches, isEmpty);

    await tester.tap(find.text(texts.sourceOpenAuthorizationWebsite));
    await settle(tester);
    expect(
      launches.single.arguments['url'],
      'https://fixture.test/account/api-key',
    );
    await tester.enterText(field, 'fixture-api-key');
    await tester.pump();
    await tester.tap(find.text(texts.authorize));
    await settle(tester);
    expect(authorization.submittedCodes, ['fixture-api-key']);
    expect(authorization.browserRequests, 0);
    expect(find.byType(ContentSourceAuthorizationForm), findsNothing);
    expect(find.text(texts.sourceAuthorizationSucceeded), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('browser authorization opens once and receives completion', (
    tester,
  ) async {
    final launches = useBrowserVerification(tester);
    authorization.pendingBrowserAuthorization = Completer<void>();
    await mount(tester);
    expect(find.byType(flapp.QrCodeView), findsNothing);
    expect(find.byType(flapp.FormRowTextField), findsNothing);
    expect(find.text(texts.sourceBrowserAuthorizationHint), findsNothing);
    expect(find.text(authorization.verification.description), findsOneWidget);
    expect(find.text(texts.sourceAuthorizationRequired), findsOneWidget);
    expect(browserAuthorizeButton(tester).onPressed, isNotNull);
    expect(launches, isEmpty);

    await tester.tap(find.text(texts.sourceBrowserAuthorize));
    await settle(tester);
    expect(authorization.browserRequests, 1);
    expect(
      authorization.submittedBrowserVerification,
      authorization.verification,
    );
    expect(authorization.submittedCodes, isEmpty);
    expect(launches.single.arguments['url'], 'https://fixture.test/authorize');
    expect(find.text(texts.sourceBrowserAuthorizationWaiting), findsOneWidget);
    expect(find.byType(ui.ActivityIndicator), findsOneWidget);
    final form = tester.widget<flapp.FormPage>(find.byType(flapp.FormPage));
    expect(form.saving, isTrue);
    expect(form.canSave, isFalse);
    expect(form.actions.single.onPressed, isNull);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, texts.cancel))
          .onPressed,
      isNotNull,
    );

    authorization.pendingBrowserAuthorization!.complete();
    await settle(tester);
    expect(authorization.authorized, isTrue);
    expect(find.byType(ContentSourceAuthorizationForm), findsNothing);
    expect(find.text(texts.sourceAuthorizationSucceeded), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'browser cancellation closes quietly and ignores late completion',
    (tester) async {
      useBrowserVerification(tester);
      authorization.pendingBrowserAuthorization = Completer<void>();
      await mount(tester);
      await tester.tap(find.text(texts.sourceBrowserAuthorize));
      await settle(tester);
      await tester.tap(find.widgetWithText(TextButton, texts.cancel));
      await settle(tester);
      expect(authorization.browserCancellations, 1);
      expect(authorization.authorized, isFalse);
      expect(find.byType(ContentSourceAuthorizationForm), findsNothing);
      expect(find.text(texts.operationFailedDetails), findsNothing);
      expect(find.text(texts.sourceAuthorizationSucceeded), findsNothing);

      authorization.pendingBrowserAuthorization!.complete();
      await settle(tester);
      expect(find.text('Configure source'), findsOneWidget);
      expect(find.text(texts.sourceAuthorizationSucceeded), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('disposing a browser form cancels its pending callback', (
    tester,
  ) async {
    useBrowserVerification(tester);
    authorization.pendingBrowserAuthorization = Completer<void>();
    await mount(tester);
    await tester.tap(find.text(texts.sourceBrowserAuthorize));
    await settle(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester);
    expect(authorization.browserCancellations, 1);
    expect(authorization.authorized, isFalse);
    expect(tester.takeException(), isNull);
    authorization.pendingBrowserAuthorization!.complete();
    await tester.pump();
  });

  testWidgets('browser launch failure uses shared feedback and permits retry', (
    tester,
  ) async {
    useBrowserVerification(tester, launchSucceeds: false);
    final original = authorization.verification;
    authorization.verification = ContentSourceVerification(
      link: original.link,
      browser: original.browser,
    );
    await mount(tester);
    expect(find.text(texts.sourceBrowserAuthorizationHint), findsOneWidget);
    await tester.tap(find.text(texts.sourceBrowserAuthorize));
    await settle(tester);
    expect(find.text(texts.sourceBrowserOpenFailed), findsOneWidget);
    expect(authorization.authorized, isFalse);
    expect(find.byType(ContentSourceAuthorizationForm), findsOneWidget);
    expect(find.text(texts.sourceBrowserAuthorizationWaiting), findsNothing);
    expect(browserAuthorizeButton(tester).onPressed, isNotNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'browser port and timeout failures show localized retry guidance',
    (tester) async {
      final launches = useBrowserVerification(tester);
      authorization.authorizationError =
          const ContentSourceBrowserAuthException(
            ContentSourceBrowserAuthFailure.portUnavailable,
            port: 8801,
          );
      await mount(tester);
      await tester.tap(find.text(texts.sourceBrowserAuthorize));
      await settle(tester);
      expect(
        find.text(texts.sourceBrowserPortUnavailable(8801)),
        findsOneWidget,
      );
      expect(launches, isEmpty);
      expect(browserAuthorizeButton(tester).onPressed, isNotNull);

      authorization.authorizationError =
          const ContentSourceBrowserAuthException(
            ContentSourceBrowserAuthFailure.timedOut,
          );
      await tester.tap(find.text(texts.sourceBrowserAuthorize));
      await settle(tester);
      expect(
        find.text(texts.sourceBrowserAuthorizationTimedOut),
        findsOneWidget,
      );
      expect(find.byType(ContentSourceAuthorizationForm), findsOneWidget);
      expect(browserAuthorizeButton(tester).onPressed, isNotNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
