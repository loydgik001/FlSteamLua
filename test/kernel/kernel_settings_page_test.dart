import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/app/presentation/update_release_sheet.dart'
    as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/content_sources/content_models.dart';
import 'package:fl_steam_lua/features/kernel/kernel_manifest_settings_page.dart';
import 'package:fl_steam_lua/features/kernel/kernel_service.dart';
import 'package:fl_steam_lua/features/kernel/kernel_settings_page.dart';
import 'package:fl_steam_lua/features/kernel/kernel_toml_channel_page.dart';
import 'package:fl_steam_lua/features/preferences/friend_presence_settings.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

import '../support/windows_test_paths.dart';
import '../helpers/prism_test_app.dart';

class _StoredPresenceSettings extends FriendPresenceSettings {
  int reads = 0;
  late Future<bool> latestRead;

  @override
  Future<bool> read(String steamPath) {
    reads++;
    return latestRead = super.read(steamPath);
  }
}

class _PresenceSettings extends FriendPresenceSettings {
  final reads = <String>[];
  final writes = <(String, bool)>[];
  bool enabled = true;
  Object? readError;

  @override
  Future<bool> read(String steamPath) async {
    reads.add(steamPath);
    final error = readError;
    if (error != null) throw error;
    return enabled;
  }

  @override
  Future<void> write(String steamPath, bool value) async {
    writes.add((steamPath, value));
    enabled = value;
  }
}

class _KernelUpdateFixture extends KernelService {
  _KernelUpdateFixture({
    required super.paths,
    required super.settings,
    required this.installedVersion,
  });

  String installedVersion;
  int checks = 0;
  int installs = 0;
  int localLoads = 0;
  static const latest = KernelPackage(
    id: 'latest-fixture',
    version: 'v1.5.5.6',
    displayName: 'v1.5.5.6',
    source: KernelSource.official,
    releaseNotes: 'Latest kernel announcement',
  );

  @override
  KernelInstallation get installed => KernelInstallation(
    installed: true,
    enabled: true,
    entryState: InjectionEntryState.active,
    injectionEntry: InjectionEntry.dwmapi,
    availableInjectionEntries: const [InjectionEntry.dwmapi],
    version: installedVersion,
  );

  @override
  Future<void> loadLocal() async {
    localLoads++;
  }

  @override
  Future<KernelUpdateInfo?> checkForUpdate({TaskContext? context}) async {
    checks++;
    return KernelUpdateInfo(
      localVersion: installedVersion,
      package: latest,
      hasUpdate: installedVersion != '1.5.5.6',
    );
  }

  @override
  Future<KernelSwitchResult> switchTo(
    KernelPackage package, {
    TaskContext? context,
  }) async {
    installs++;
    installedVersion = '1.5.5.6';
    notifyListeners();
    return const KernelSwitchResult(success: true, message: 'Installed');
  }
}

void main() {
  late Directory temp;
  late Directory steam;
  late SettingsStore settings;
  late KernelService service;
  late TaskCenter tasks;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kernel-page-');
    steam = await Directory(p.join(temp.path, 'Steam')).create();
    await File(p.join(steam.path, 'steam.exe')).writeAsString('fixture');
    final paths = AppPaths(p.join(temp.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    await settings.set('steamPath', steam.path);
    service = KernelService(
      paths: paths,
      settings: settings,
      isSteamRunning: () async => false,
      client: MockClient((_) async => http.Response('[]', 200)),
    );
    tasks = TaskCenter();
  });

  tearDown(() async {
    service.dispose();
    settings.dispose();
    tasks.dispose();
    await temp.delete(recursive: true);
  });

  testWidgets('presence state survives rebuilds and follows its directory', (
    tester,
  ) async {
    service.dispose();
    service = _KernelUpdateFixture(
      paths: AppPaths(p.join(temp.path, 'app')),
      settings: settings,
      installedVersion: '1.5.5.6',
    );
    final presence = _PresenceSettings();
    await tester.binding.setSurfaceSize(const Size(1100, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: appui.buildAppTheme(),
        home: KernelSettingsPage(
          service: service,
          tasks: tasks,
          settings: settings,
          friendPresenceSettings: presence,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(presence.reads, [steam.path]);

    await tester.runAsync(() => settings.set('theme', 'dark'));
    await tester.pumpAndSettle();
    expect(presence.reads, [steam.path]);

    final toggle = find.descendant(
      of: find.byKey(const ValueKey('friend-broadcast-switch')),
      matching: find.byType(ui.Switch),
    );
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(presence.writes, [(steam.path, false)]);
    expect(presence.reads, [steam.path, steam.path]);
    expect(tester.widget<ui.Switch>(toggle).value, isFalse);

    final secondRoot = p.join(temp.path, 'SecondSteam');
    await tester.runAsync(() => settings.set('steamPath', secondRoot));
    await tester.pumpAndSettle();
    expect(presence.reads, [steam.path, steam.path, secondRoot]);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('presence read failures use feedback with a working retry', (
    tester,
  ) async {
    service.dispose();
    service = _KernelUpdateFixture(
      paths: AppPaths(p.join(temp.path, 'app')),
      settings: settings,
      installedVersion: '1.5.5.6',
    );
    final presence = _PresenceSettings()
      ..readError = const FileSystemException('Unreadable presence settings');
    await tester.binding.setSurfaceSize(const Size(1100, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: appui.buildAppTheme(),
        home: flapp.StatusManager(
          child: KernelSettingsPage(
            service: service,
            tasks: tasks,
            settings: settings,
            friendPresenceSettings: presence,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final texts = lookupAppLocalizations(const Locale('en'));
    expect(find.text(texts.fileOperationFailedHint), findsOneWidget);
    expect(find.text(texts.retry), findsOneWidget);
    final toggle = find.descendant(
      of: find.byKey(const ValueKey('friend-broadcast-switch')),
      matching: find.byType(ui.Switch),
    );
    expect(tester.widget<ui.Switch>(toggle).onChanged, isNull);

    presence.readError = null;
    await tester.tap(find.text(texts.retry));
    await tester.pumpAndSettle();

    expect(presence.reads, [steam.path, steam.path]);
    expect(tester.widget<ui.Switch>(toggle).value, isTrue);
    expect(tester.widget<ui.Switch>(toggle).onChanged, isNotNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('same-directory recovery refreshes the cached presence state', (
    tester,
  ) async {
    late KernelRecoveryPreview preview;
    await tester.runAsync(() async {
      service.dispose();
      final root = shortPathWhenAvailable(temp.path);
      steam = Directory(p.join(root, 'Steam'));
      await settings.set('steamPath', steam.path);
      service = KernelService(
        paths: AppPaths(p.join(root, 'app')),
        settings: settings,
        isSteamRunning: () async => false,
        client: MockClient((_) async => http.Response('[]', 200)),
      );
      await File(p.join(steam.path, 'opensteamtool.toml'))
          .writeAsString('[presence]\ndisplay = "spacewar"\n');
      final backupRoot = service.paths.directory(
        'backups/kernel-install-mode/presence-fixture',
      );
      await backupRoot.create(recursive: true);
      final saved = File(p.join(backupRoot.path, 'opensteamtool.toml'));
      await saved.writeAsString('[presence]\ndisplay = "none"\n');
      await File(p.join(backupRoot.path, 'recovery.json')).writeAsString(
        jsonEncode({
          'createdAt': DateTime.now().toUtc().toIso8601String(),
          'targetRoot': steam.path,
          'kind': 'installation',
          'items': [
            {
              'path': 'opensteamtool.toml',
              'digest': 'file:${sha256.convert(await saved.readAsBytes())}',
            },
          ],
        }),
      );
      final backup = (await service.recoveryBackups()).single;
      preview = await service.previewRecovery(backup);
    });
    final presence = _StoredPresenceSettings();
    await tester.binding.setSurfaceSize(const Size(1100, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() async {
      // Start initState file reads in the same real-async zone that awaits them.
      await tester.pumpWidget(
        TestApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          theme: appui.buildAppTheme(),
          home: KernelSettingsPage(
            service: service,
            tasks: tasks,
            settings: settings,
            friendPresenceSettings: presence,
          ),
        ),
      );
      await presence.latestRead;
      await service.loadLocal();
    });
    await tester.pumpAndSettle();
    final toggle = find.descendant(
      of: find.byKey(const ValueKey('friend-broadcast-switch')),
      matching: find.byType(ui.Switch),
    );
    expect(tester.widget<ui.Switch>(toggle).value, isTrue);
    expect(presence.reads, 1);
    expect(service.configurationRevision, 0);

    await tester.runAsync(() => service.setBackupRetentionCount(9));
    await tester.pumpAndSettle();
    expect(presence.reads, 1);

    await tester.runAsync(() async {
      await service.restoreRecovery(preview);
      await presence.latestRead;
    });
    await tester.pumpAndSettle();

    expect(service.installRoot, steam.path);
    expect(service.configurationRevision, 1);
    expect(presence.reads, 2);
    expect(tester.widget<ui.Switch>(toggle).value, isFalse);
    expect(tester.widget<ui.Switch>(toggle).onChanged, isNotNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final isCurrent in [false, true]) {
    testWidgets(
      isCurrent
          ? 'latest kernel check opens update sheet and permits reinstall without reopening'
          : 'kernel update check opens latest release sheet and cancellation does not install',
      (tester) async {
        service.dispose();
        final fixture = _KernelUpdateFixture(
          paths: AppPaths(p.join(temp.path, 'app')),
          settings: settings,
          installedVersion: isCurrent ? '1.5.5.6' : '1.5.5.5',
        );
        service = fixture;
        await tester.binding.setSurfaceSize(const Size(1100, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          TestApp(
            locale: const Locale('en'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: appLocalizationsDelegates,
            theme: appui.buildAppTheme(),
            home: KernelSettingsPage(
              service: service,
              tasks: tasks,
              settings: settings,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final texts = lookupAppLocalizations(const Locale('en'));
        final check = isCurrent
            ? find.text(texts.installOrUpdateKernel)
            : find.byTooltip(texts.refreshKernelReleases);
        await tester.ensureVisible(check);
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(check);
        });
        final deadline = DateTime.now().add(const Duration(seconds: 5));
        while (find.byType(appui.UpdateReleaseSheet).evaluate().isEmpty &&
            DateTime.now().isBefore(deadline)) {
          await tester.runAsync(settings.flush);
          await tester.pump(const Duration(milliseconds: 50));
        }
        await tester.pumpAndSettle();
        expect(find.byType(appui.UpdateReleaseSheet), findsOneWidget);
        expect(find.byType(ui.AlertDialog), findsNothing);
        expect(find.text('Latest kernel announcement'), findsOneWidget);
        final sheet = tester.widget<appui.UpdateReleaseSheet>(
          find.byType(appui.UpdateReleaseSheet),
        );
        expect(sheet.version, 'v1.5.5.6');
        expect(sheet.currentVersion, isCurrent ? '1.5.5.6' : '1.5.5.5');
        expect(sheet.onDownload, isNotNull);
        expect(sheet.isCurrent, isCurrent);
        expect(
          find.text(texts.updateLatestInstalled),
          isCurrent ? findsOneWidget : findsNothing,
        );
        expect(fixture.installs, 0);
        if (isCurrent) {
          await tester.runAsync(() async {
            await tester.tap(find.byTooltip(texts.updateReinstall));
            await Future<void>.delayed(const Duration(milliseconds: 100));
          });
          await tester.pumpAndSettle();
          expect(fixture.installs, 1);
          expect(fixture.checks, 1);
          expect(find.byType(appui.UpdateReleaseSheet), findsNothing);
        } else {
          await tester.tap(find.byKey(const ValueKey('side-sheet-close')));
          await tester.pumpAndSettle();
          expect(fixture.installs, 0);
          expect(find.byType(appui.UpdateReleaseSheet), findsNothing);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('kernel page uses grouped rows and opens residual side sheet', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(
      () => File(p.join(steam.path, 'midimap.dll')).writeAsString('residual'),
    );
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: appui.buildAppTheme(),
        home: KernelSettingsPage(
          service: service,
          tasks: tasks,
          settings: settings,
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Kernel overview'), findsOneWidget);
    expect(find.text('Install and runtime'), findsOneWidget);
    expect(find.text('Repository subscription'), findsOneWidget);
    expect(find.text('Local kernel package'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.byType(flapp.FormRowSelect<String>), findsNothing);
    final overviewTop = tester.getTopLeft(find.text('Kernel overview')).dy;
    final sourceSwitchTop = tester
        .getTopLeft(find.byType(ui.SegmentedControl<KernelSourceMode>))
        .dy;
    final repositoryTop = tester.getTopLeft(find.text('Kernel repository')).dy;
    expect(overviewTop, lessThan(sourceSwitchTop));
    expect(sourceSwitchTop, lessThan(repositoryTop));

    final scan = find.text('Scan kernel residuals');
    await tester.scrollUntilVisible(
      scan,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Maintenance'), findsOneWidget);
    expect(find.text('Manifest request codes'), findsOneWidget);
    expect(find.text('Built-in provider · 20770407'), findsOneWidget);
    expect(find.text('huanyuejue/steam-monitor · main'), findsOneWidget);
    await tester.tap(scan);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
    expect(find.text('Kernel residuals'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'injection entry selector only lists installed primary entries with backup toggle',
    (tester) async {
      await tester.runAsync(() async {
        await File(p.join(steam.path, 'OpenSteamTool.dll'))
            .writeAsString('core');
        await File(p.join(steam.path, 'dwmapi.dll')).writeAsString('dwm');
        await File(p.join(steam.path, 'xinput1_4.dll')).writeAsString('backup');
        await service.loadLocal();
      });
      await tester.binding.setSurfaceSize(const Size(1200, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        TestApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          theme: appui.buildAppTheme(),
          home: KernelSettingsPage(
            service: service,
            tasks: tasks,
            settings: settings,
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final selector = find.byKey(const ValueKey('primary-injection-entry'));
      expect(selector, findsOneWidget);
      expect(find.text('Primary injection entry'), findsOneWidget);
      expect(find.text('version.dll'), findsNothing);
      await tester.tap(selector);
      await tester.pumpAndSettle();
      final menu = tester.widget<ui.PopupMenu>(find.byType(ui.PopupMenu));
      expect(menu.items.map((item) => item.label), ['dwmapi.dll']);
      Navigator.of(tester.element(find.byType(ui.PopupMenu))).pop();
      await tester.pumpAndSettle();

      final backup = find.byKey(const ValueKey('backup-injection-entry'));
      expect(backup, findsOneWidget);
      expect(find.text('xinput1_4.dll backup entry'), findsOneWidget);
      final backupSwitch = find.descendant(
        of: backup,
        matching: find.byType(ui.Switch),
      );
      expect(tester.widget<ui.Switch>(backupSwitch).value, isTrue);
      expect(tester.widget<ui.Switch>(backupSwitch).onChanged, isNotNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('recovery backups move to a side sheet', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: appui.buildAppTheme(),
        home: KernelSettingsPage(
          service: service,
          tasks: tasks,
          settings: settings,
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final backups = find.text('Switch and recovery backups');
    await tester.scrollUntilVisible(
      backups,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(backups);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
    expect(find.text('Switch and recovery backups'), findsWidgets);
    expect(
      find.text(
        'A recoverable snapshot is saved before switching or uninstalling.',
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('repository switch offers source shortcuts and fills the field', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: appui.buildAppTheme(),
        home: KernelSettingsPage(
          service: service,
          tasks: tasks,
          settings: settings,
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Kernel repository').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Repository shortcuts'), findsOneWidget);
    expect(find.text(kernelMaintainedRepository), findsOneWidget);
    expect(find.text(kernelCommunityRepository), findsWidgets);
    expect(find.text(kernelArchivedOfficialRepository), findsOneWidget);
    expect(find.text('FlSteamLua maintained · Gitee'), findsOneWidget);
    expect(
      find.text('Actively maintained community fork · Default'),
      findsOneWidget,
    );
    expect(
      find.text('Official repository · No longer maintained'),
      findsOneWidget,
    );
    expect(find.text('Fill'), findsNWidgets(3));

    await tester.tap(find.text(kernelMaintainedRepository));
    await tester.pump();
    final field = tester.widget<flapp.FormRowTextField>(
      find.byType(flapp.FormRowTextField),
    );
    expect(field.controller!.text, kernelMaintainedRepository);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.byType(flapp.FormPage), findsNothing);
    for (var attempt = 0; attempt < 20; attempt++) {
      await tester.pump(const Duration(milliseconds: 20));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      if (service.repositorySlug == kernelMaintainedRepository) break;
    }
    expect(service.repositorySlug, kernelMaintainedRepository);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('data channel uses presets and a custom repository field', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: appui.buildAppTheme(),
        home: KernelTomlChannelPage(service: service, tasks: tasks),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('steam-compatibility-source')));
    await tester.pumpAndSettle();
    final repository = find.text('huanyuejue/steam-monitor · Default');
    expect(repository, findsOneWidget);
    await tester.tap(repository);
    await tester.pump();
    await tester.tap(find.text('Custom repository').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(flapp.FormRowTextField), findsNWidgets(2));

    final texts = lookupAppLocalizations(const Locale('en'));
    await tester.tap(find.text(texts.cancel));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('steam-compatibility-local-build')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
    expect(find.text(texts.localBuildTitle), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('local manifest proxy selects existing content sources', (
    tester,
  ) async {
    service.dispose();
    service = KernelService(
      paths: AppPaths(p.join(temp.path, 'app')),
      settings: settings,
      isSteamRunning: () async => false,
      manifestCodeSources: () => const [
        ContentSourceDefinition(
          id: 'script:request-codes',
          name: 'Request codes',
          kind: ContentSourceKind.script,
          capabilities: {ContentCapability.manifestRequestCodes},
        ),
      ],
      resolveManifestRequestCode: ({
        required sourceId,
        required appId,
        required depotId,
        required gid,
      }) async => '123456789',
    );
    await tester.binding.setSurfaceSize(const Size(900, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: appui.buildAppTheme(),
        builder: (_, child) => flapp.StatusManager(child: child!),
        home: KernelManifestSettingsPage(service: service),
      ),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Local proxy'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Manifest URL template'), findsNothing);
    expect(
      find.byKey(const ValueKey('manifest-code-source-script:request-codes')),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Save'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.text(localizationsFor('en').selectAtLeastOneManifestCodeSource),
      findsOneWidget,
    );
    expect(find.byType(ui.NullStatus), findsNothing);

    await tester.tap(find.text('Request codes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final save = tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Save'),
        matching: find.byType(IconButton),
      ),
    );
    await tester.runAsync(() async {
      save.onPressed!();
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(settings.get<List<dynamic>>('kernelManifestSourceIds', const []), [
      'script:request-codes',
    ]);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('source mode switches animate without refetching repositories', (
    tester,
  ) async {
    service.dispose();
    var requests = 0;
    service = KernelService(
      paths: AppPaths(p.join(temp.path, 'app')),
      settings: settings,
      isSteamRunning: () async => false,
      client: MockClient((_) async {
        requests++;
        return http.Response('[]', 200);
      }),
    );
    await tester.binding.setSurfaceSize(const Size(900, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: appui.buildAppTheme(),
        home: KernelSettingsPage(
          service: service,
          tasks: tasks,
          settings: settings,
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(requests, 0);

    final localSegment = tester.widget<ui.PressSurface>(
      find.ancestor(
        of: find.text('Local kernel package'),
        matching: find.byType(ui.PressSurface),
      ),
    );
    await tester.runAsync(() async {
      localSegment.onPressed!();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(requests, 0);
    expect(service.sourceMode, KernelSourceMode.local);
    expect(find.byType(ui.FadeBox), findsOneWidget);
    expect(find.byType(AnimatedSize), findsWidgets);

    final repositorySegment = tester.widget<ui.PressSurface>(
      find.ancestor(
        of: find.text('Repository subscription'),
        matching: find.byType(ui.PressSurface),
      ),
    );
    await tester.runAsync(() async {
      repositorySegment.onPressed!();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(requests, 0);
    expect(service.sourceMode, KernelSourceMode.repository);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
