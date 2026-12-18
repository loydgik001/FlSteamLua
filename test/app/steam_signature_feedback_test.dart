import 'dart:io';

import 'package:fl_steam_lua/app/app_services.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/features/kernel/kernel_service.dart';
import 'package:fl_steam_lua/l10n/localization.dart';
import 'package:fl_steam_lua/main.dart';
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:prism_ui/prism_ui.dart' as ui;

class _SignatureServices extends AppServices {
  _SignatureServices(AppPaths paths, http.Client client)
    : super(
        paths,
        libraryProcessRunner: (_, _) async => ProcessResult(1, 0, '', ''),
        libraryProcessSnapshotReader: () async => [],
      ) {
    super.kernel.dispose();
    _fixture = KernelService(
      paths: paths,
      settings: settings,
      client: client,
      isSteamRunning: () async => false,
    );
  }

  KernelService? _fixture;

  @override
  KernelService get kernel => _fixture ?? super.kernel;
}

void main() {
  testWidgets(
    'sidebar signature update reflects pending files and clears after they are applied',
    (tester) async {
      late Directory temporary;
      late AppServices services;
      late MockClient client;
      final old = <File>[];
      await tester.runAsync(() async {
        temporary = await Directory.systemTemp.createTemp(
          'steam-signature-feedback-',
        );
        client = MockClient(
          (_) async => http.Response('signature = "updated"\n', 200),
        );
        services = _SignatureServices(
          AppPaths(p.join(temporary.path, 'app')),
          client,
        );
        await services.paths.initialize();
        final steam = await Directory(p.join(temporary.path, 'Steam')).create();
        for (final name in ['steam.exe', 'steamclient64.dll', 'SteamUI.dll']) {
          await File(p.join(steam.path, name)).writeAsString(name);
        }
        await services.settings.set('steamPath', steam.path);
        await services.settings.set('language', 'en');
        await services.settings.set('quickStartDismissed', true);
        await services.settings.set('sidebarExpanded', true);
        for (final path in [
          'pattern/steamclient',
          'pattern/steamui',
          'ipc/steamclient',
        ]) {
          final file = File(
            p.join(steam.path, 'opensteamtool', path, 'old.toml'),
          );
          await file.parent.create(recursive: true);
          await file.writeAsString('old signature');
          old.add(file);
        }
        await services.kernel.signatureUpdates.checkForUpdate();
      });
      addTearDown(() async {
        await services.shutdown();
        services.dispose();
        client.close();
        await temporary.delete(recursive: true);
      });
      await tester.binding.setSurfaceSize(const Size(1280, 820));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appServicesProvider.overrideWithValue(services)],
          child: const FlSteamLuaApp(),
        ),
      );
      await tester.pumpAndSettle();
      final texts = localizationsFor('en');
      final footer = find
          .byWidgetPredicate(
            (widget) =>
                widget is flapp.SidebarFooterButton &&
                widget.label == texts.availableUpdates,
          )
          .hitTestable();
      expect(footer, findsOneWidget);
      await tester.tap(footer);
      await tester.pumpAndSettle();
      final menu = tester.widget<ui.PopupMenu>(find.byType(ui.PopupMenu));
      expect(menu.items, hasLength(1));
      final label = texts.steamSignatureUpdateAvailable(texts.unknownVersion);
      expect(menu.items.single.label, label);
      expect(menu.items.single.onPressed, isNotNull);
      await tester.pumpWidget(const SizedBox.shrink());
      final updates = services.kernel.signatureUpdates;
      try {
        await tester.runAsync(() async {
          expect(await updates.applyUpdate(), 3);
        });
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appServicesProvider.overrideWithValue(services)],
            child: const FlSteamLuaApp(),
          ),
        );
        await tester.pumpAndSettle();
        expect(updates.updateInfo, isNull);
        expect(footer, findsNothing);
        await tester.runAsync(() async {
          for (final file in old) {
            expect(await file.exists(), isFalse);
            final signatures = await file.parent
                .list()
                .where((entity) => entity.path.endsWith('.toml'))
                .toList();
            expect(signatures, hasLength(1));
          }
        });
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
      }
    },
  );
}
