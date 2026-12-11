import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;

import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;

import '../features/cloud/cloud_redirect_plugin_page.dart';
import '../features/cloud/cloud_storage_page.dart';
import '../features/kernel/kernel_settings_page.dart';
import '../features/kernel/kernel_setup_panel.dart';
import '../features/steam/steam_purification_action.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'app_services.dart';
import 'settings_page.dart' show SteamFilesPage;

Future<void> showKernelSetupSheet(
  BuildContext context, {
  required AppServices services,
  required ValueChanged<Widget> onOpenPage,
}) async {
  final page = await ui.showModalSideSheet<Widget>(
    context: context,
    builder: (_) => KernelSetupSheet(services: services),
  );
  if (context.mounted && page != null) onOpenPage(page);
}

class KernelSetupSheet extends StatefulWidget {
  const KernelSetupSheet({super.key, required this.services});
  final AppServices services;

  @override
  State<KernelSetupSheet> createState() => _KernelSetupSheetState();
}

class _KernelSetupSheetState extends State<KernelSetupSheet> {
  bool _loading = true;
  bool _steamAvailable = false;
  final _scroll = ScrollController();
  AppServices get services => widget.services;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      final available = await File(
        p.join(services.settings.steamPath, 'steam.exe'),
      ).exists();
      if (mounted) setState(() => _steamAvailable = available);
      await services.kernelSetup.refresh();
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _open(Widget page) => Navigator.of(context).pop(page);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      services.kernelSetup,
      services.steamPurification,
    ]),
    builder: (context, _) => flapp.SideSheetScaffold(
      key: const ValueKey('kernel-setup-sheet'),
      title: context.l10n.setupTitle,
      actions: [
        flapp.SideSheetHeaderButton(
          icon: _loading
              ? const ui.ActivityIndicator(size: 22)
              : const ui.GlyphIcon(flapp.AppGlyphs.refresh, size: 22),
          tooltip: context.l10n.refresh,
          onPressed:
              services.kernelSetup.busy ||
                  services.steamPurification.busy ||
                  _loading
              ? null
              : _refresh,
        ),
      ],
      body: ui.Scrollbar(
        controller: _scroll,
        child: ListView(
          controller: _scroll,
          padding: ui.Scrollbar.pageContentPadding(
            context,
            top: flapp.SideSheetScaffold.headerHeight + 16,
            bottom: 24,
          ),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    KernelSetupPanel(
                      service: services.kernelSetup,
                      tasks: services.tasks,
                      steamProcess: services.library.processActions,
                      steamAvailable: _steamAvailable && !_loading,
                    ),
                    const ui.ListSectionGap(),
                    _tools(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _tools() {
    final disabled =
        services.kernelSetup.busy || services.steamPurification.busy;
    return GridView(
      key: const ValueKey('kernel-setup-tools'),
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        mainAxisExtent:
            64 +
            ui.MeasureScope.of(context)
                    .textHeight(ui.AppTextStyle.subheadline) *
                2,
      ),
      children: [
        _KernelToolCard(
          key: const ValueKey('kernel-setup-steam'),
          title: context.l10n.setupSteam,
          glyph: flapp.AppGlyphs.resources,
          onPressed: disabled
              ? null
              : () => _open(SteamFilesPage(services: services)),
        ),
        _KernelToolCard(
          key: const ValueKey('kernel-setup-core'),
          title: context.l10n.kernel,
          glyph: flapp.AppGlyphs.wrench,
          onPressed: disabled
              ? null
              : () => _open(
                  KernelSettingsPage(
                    service: services.kernel,
                    tasks: services.tasks,
                    settings: services.settings,
                    steamProcess: services.library.processActions,
                  ),
                ),
        ),
        _KernelToolCard(
          key: const ValueKey('kernel-setup-cloud'),
          title: context.l10n.cloudSaves,
          glyph: flapp.AppGlyphs.cloudSync,
          onPressed: disabled
              ? null
              : () => _open(
                  CloudRedirectPluginPage(
                    service: services.cloud,
                    tasks: services.tasks,
                    steamProcess: services.library.processActions,
                  ),
                ),
        ),
        _KernelToolCard(
          key: const ValueKey('kernel-setup-storage'),
          title: context.l10n.setupStorage,
          glyph: flapp.AppGlyphs.cloudDownload,
          onPressed: disabled
              ? null
              : () => _open(
                  CloudStoragePage(
                    service: services.cloud,
                    tasks: services.tasks,
                    steam: services.library.processActions,
                  ),
                ),
        ),
        SteamPurificationRow(
          key: const ValueKey('kernel-setup-purification'),
          services: services,
          enabled: _steamAvailable && !_loading,
          actionBuilder: (context, onPressed, busy) => _KernelToolCard(
            title: context.l10n.steamPurificationStart,
            glyph: flapp.AppGlyphs.delete,
            onPressed: onPressed,
            busy: busy,
          ),
        ),
      ],
    );
  }
}

class _KernelToolCard extends StatelessWidget {
  const _KernelToolCard({
    super.key,
    required this.title,
    required this.glyph,
    required this.onPressed,
    this.busy = false,
  });

  final String title;
  final ui.Glyph glyph;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) => ui.Card(
    onPressed: onPressed,
    padding: const EdgeInsets.all(16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        busy
            ? const ui.ActivityIndicator(size: 24)
            : ui.GlyphIcon(glyph, size: 24),
        const SizedBox(height: 8),
        Text(
          title,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    ),
  );
}
