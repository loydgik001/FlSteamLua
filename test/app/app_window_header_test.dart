import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/app/presentation/window_header.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'package:fl_steam_lua/app/app_window_header.dart';
import 'package:fl_steam_lua/core/steam_client_status.dart';
import 'package:fl_steam_lua/features/cloud/cloud_models.dart';
import 'package:fl_steam_lua/features/kernel/kernel_models.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/prism_test_app.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('window_manager');
  final calls = <String>[];
  const readyKernel = KernelInstallation(
    installed: true,
    enabled: true,
    entryState: InjectionEntryState.active,
    injectionEntry: InjectionEntry.dwmapi,
    version: '1.5.5.5',
  );

  CloudStatus cloud({
    bool installed = true,
    bool enabled = true,
    bool pendingRestart = false,
  }) => CloudStatus(
    enabled: enabled,
    pluginInstalled: installed,
    syncPath: '',
    provider: 'folder',
    configured: false,
    coreReady: false,
    pendingRestart: pendingRestart,
  );

  setUp(() {
    calls.clear();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call.method);
      return switch (call.method) {
        'isAlwaysOnTop' || 'isMaximized' || 'isFullScreen' => false,
        _ => null,
      };
    });
  });

  tearDown(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    binding.platformDispatcher.clearPlatformBrightnessTestValue();
  });

  Future<void> mount(
    WidgetTester tester, {
    KernelInstallation kernel = readyKernel,
    CloudStatus? cloudStatus,
    bool kernelReading = false,
    bool cloudReading = false,
    bool kernelReadFailed = false,
    bool cloudReadFailed = false,
    SteamClientStatus? steamStatus,
    VoidCallback? onSetup,
  }) async {
    await tester.pumpWidget(
      TestApp(
        theme: appui.buildAppTheme(),
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TestPage(
          child: Column(
            children: [
              appui.WindowHeader(
                leading: KernelPluginStatusIndicator(
                  kernel: kernel,
                  cloud: cloudStatus ?? cloud(),
                  kernelReading: kernelReading,
                  cloudReading: cloudReading,
                  kernelReadFailed: kernelReadFailed,
                  cloudReadFailed: cloudReadFailed,
                  steamStatus: steamStatus,
                  onSetup: onSetup,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
  }

  ColorScheme colors(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(KernelPluginStatusIndicator)))
          .colorScheme;

  Color? iconColor(WidgetTester tester, String component) => tester
      .widget<ui.GlyphIcon>(
        find.byKey(ValueKey('caption-$component-status-icon')),
      )
      .color;

  testWidgets('reading and failures affect only their own status icon', (
    tester,
  ) async {
    await mount(tester, kernelReading: true);
    expect(iconColor(tester, 'kernel'), colors(tester).onSurfaceVariant);
    expect(iconColor(tester, 'cloud'), colors(tester).success);

    await mount(tester, cloudReading: true);
    expect(iconColor(tester, 'kernel'), colors(tester).success);
    expect(iconColor(tester, 'cloud'), colors(tester).onSurfaceVariant);

    await mount(tester, kernelReadFailed: true);
    expect(iconColor(tester, 'kernel'), colors(tester).warning);
    expect(iconColor(tester, 'cloud'), colors(tester).success);

    await mount(tester, cloudReadFailed: true);
    expect(iconColor(tester, 'kernel'), colors(tester).success);
    expect(iconColor(tester, 'cloud'), colors(tester).warning);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
