import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/dialogs.dart' as appui;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:file_picker/file_picker.dart';

import '../../core/steam_process_actions.dart';
import '../../core/task_center.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'cloud_service.dart';
import 'cloud_storage_form.dart';
import 'cloud_workflows.dart';

class CloudStoragePage extends StatefulWidget {
  const CloudStoragePage({
    super.key,
    required this.service,
    this.appId,
    this.tasks,
    this.steam,
  });
  final CloudService service;
  final int? appId;
  final TaskCenter? tasks;
  final SteamProcessActions? steam;
  @override
  State<CloudStoragePage> createState() => _CloudStoragePageState();
}

class _CloudStoragePageState extends State<CloudStoragePage> {
  CloudService get service => widget.service;
  @override
  void initState() {
    super.initState();
    service.addListener(_changed);
  }

  @override
  void dispose() {
    service.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _edit([CloudStorageProfile? profile, bool copy = false]) async {
    try {
      final values = profile == null
          ? <String, dynamic>{}
          : await service.storageValues(profile.id);
      if (!mounted) return;
      final saved = await ui.showFormSheet<bool>(
        context: context,
        builder: (_) => CloudStorageForm(
          service: service,
          profileId: copy ? null : profile?.id,
          initialProvider: profile?.provider ?? 'folder',
          initialValues: values,
          initialName: profile?.name ?? '',
        ),
      );
      if (saved == true && mounted) {
        appui.showAppSuccess(context, context.l10n.cloudStorageSaved);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _move(CloudStorageProfile profile) async {
    final destination = await FilePicker.platform.getDirectoryPath();
    if (destination == null || !mounted) return;
    try {
      if (!await confirmCloudOperation(
        context,
        title: context.l10n.changeSaveFolder,
        steam: widget.steam,
        stopSteam: true,
        explanation: context
            .l10n
            .closeSteamAndAllGamesThenChooseAnEmptyFolderCurrentSavesWillBeCopiedToTheNewFolderAnd,
        details: [
          (profile.name, profile.folder),
          (context.l10n.cloudDestination, destination),
        ],
      )) {
        return;
      }
      if (!mounted) return;
      await runCloudOperation(
        context,
        service,
        title: context.l10n.changeSaveFolder,
        tasks: widget.tasks,
        mutation: false,
        action: (task) => service.moveActiveFolder(destination, context: task),
        success: context.l10n.cloudStorageActivated,
      );
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _action(String action, CloudStorageProfile profile) async {
    if (action == 'edit' || action == 'copy') {
      await _edit(profile, action == 'copy');
      return;
    }
    if (action == 'activate') {
      if (profile.id == service.activeStorageId) return;
      if (await appui.AppDialogs.confirm(
            context,
            title: context.l10n.cloudActivate,
            message: context.l10n.cloudActivateConfirm(profile.name),
          ) !=
          true) {
        return;
      }
      if (!mounted) return;
    }
    try {
      if (action == 'browse') {
        await service.browseStorage(profile.id, appId: widget.appId);
        if (mounted) Navigator.of(context).pop(true);
      } else if (action == 'activate') {
        await service.activateStorage(profile.id);
        if (mounted) {
          appui.showAppSuccess(context, context.l10n.cloudStorageActivated);
        }
      } else if (action == 'testRead' || action == 'testWrite') {
        final write = action == 'testWrite';
        await runCloudOperation(
          context,
          service,
          title: write
              ? context.l10n.cloudTestWrite
              : context.l10n.cloudTestRead,
          tasks: widget.tasks,
          mutation: false,
          action: (task) async {
            await service.testStorage(profile.id, write: write, context: task);
          },
          success: write
              ? context.l10n.cloudWriteVerified
              : context.l10n.cloudReadVerified,
        );
      } else if (action == 'remove' || action == 'disconnect') {
        if (!await confirmCloudOperation(
          context,
          title: action == 'remove'
              ? context.l10n.delete
              : context.l10n.disconnect,
          details: [(profile.name, profile.summary)],
          explanation: action == 'remove'
              ? context.l10n.cloudStorageRemoved
              : context.l10n.cloudDisconnectConfirm,
        )) {
          return;
        }
        if (action == 'remove') {
          await service.removeStorage(profile.id);
        } else {
          await service.disconnectStorage(profile.id);
        }
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  List<ui.PopupMenuItem> _menuItems(CloudStorageProfile profile) => [
    ui.PopupMenuItem(
      label: context.l10n.cloudBrowse,
      glyph: flapp.AppGlyphs.resources,
      onPressed: service.providerAvailable(profile.provider)
          ? () => _action('browse', profile)
          : null,
    ),
    ui.PopupMenuItem(
      label: context.l10n.edit,
      glyph: flapp.AppGlyphs.edit,
      onPressed: () => _action('edit', profile),
    ),
    ui.PopupMenuItem(
      label: context.l10n.cloudTestRead,
      glyph: flapp.AppGlyphs.cloudDownload,
      onPressed: service.providerAvailable(profile.provider)
          ? () => _action('testRead', profile)
          : null,
    ),
    ui.PopupMenuItem(
      label: context.l10n.cloudTestWrite,
      subtitle: context.l10n.cloudTestWriteHint,
      glyph: flapp.AppGlyphs.cloudSync,
      onPressed: service.providerAvailable(profile.provider)
          ? () => _action('testWrite', profile)
          : null,
    ),
    if (profile.provider == 'folder' && profile.id == service.activeStorageId)
      ui.PopupMenuItem(
        label: context.l10n.changeSaveFolder,
        glyph: flapp.AppGlyphs.resources,
        onPressed: () => _move(profile),
      ),
    ui.PopupMenuItem(
      label: context.l10n.cloudDuplicate,
      glyph: flapp.AppGlyphs.copy,
      onPressed: () => _action('copy', profile),
    ),
    if (service.hasProviderCredentials(profile.provider))
      ui.PopupMenuItem(
        label: context.l10n.disconnect,
        glyph: flapp.AppGlyphs.close,
        onPressed: () => _action('disconnect', profile),
      ),
    if (profile.id != service.activeStorageId)
      ui.PopupMenuItem(
        label: context.l10n.delete,
        glyph: flapp.AppGlyphs.delete,
        danger: true,
        onPressed: () => _action('remove', profile),
      ),
  ];

  Widget _storageRow(CloudStorageProfile profile, {required bool disabled}) {
    final selected = profile.id == service.activeStorageId;
    final available = service.providerAvailable(profile.provider);
    final items = _menuItems(profile);
    final description = service.usesNativeProvider(profile.provider)
        ? context.l10n.cloud760StorageDescription
        : '${cloudProviderName(context, profile.provider)} · ${profile.summary}';
    final verification = !available
        ? context.l10n.cloudSwitchProviderHint
        : profile.checkedAt == null
        ? context.l10n.cloudNotTested
        : '${profile.writeTested ? context.l10n.cloudWriteVerified : context.l10n.cloudReadVerified} · ${profile.checkedAt!.toLocal()}';
    return ui.ContextMenuRegion(
      key: ValueKey(profile.id),
      menuItems: disabled ? null : items,
      child: ui.DecorationListItem(
        isSelected: selected,
        leading: const ui.GlyphIcon(flapp.AppGlyphs.cloudDownload),
        title: Text(profile.name),
        subtitle: Text('$description\n$verification'),
        onPressed: disabled || selected || !available
            ? null
            : () => _action('activate', profile),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ui.MetaChip(label: context.l10n.cloudActiveTarget),
            if (!available)
              ui.MetaChip(label: context.l10n.cloudProviderUnavailable),
            ui.PopupAnchor(
              targetBuilder: (open) => IconButton(
                tooltip: context.l10n.manage,
                onPressed: disabled ? null : open,
                icon: const ui.GlyphIcon(flapp.AppGlyphs.more),
              ),
              popupBuilder: (_) => ui.PopupMenu(items: items),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sort() async {
    final order = await ui.showModalSideSheet<List<String>>(
      context: context,
      builder: (_) => _StorageSortSheet(profiles: service.savedStorageProfiles),
    );
    if (order == null) return;
    try {
      await service.reorderStorages(order);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final disabled = service.storageBusy;
    final profiles = service.storageProfiles;
    return flapp.AppScaffold(
      title: context.l10n.cloudStorages,
      isLoading: false,
      actions: [
        flapp.DashboardIconButton(
          glyph: flapp.AppGlyphs.add,
          tooltip: context.l10n.cloudAddStorage,
          onPressed: disabled ? null : () => _edit(),
        ),
        flapp.DashboardIconButton(
          glyph: flapp.AppGlyphs.sort,
          tooltip: context.l10n.cloudSortStorages,
          onPressed: disabled || profiles.length < 2 ? null : _sort,
        ),
      ],
      body: ListView(
        padding: ui.Scrollbar.pageContentPadding(
          context,
          top: flapp.pageContentTopInset,
          bottom: 24,
        ),
        children: [
          ui.AnimatedEntries(
            grouped: true,
            children: [
              for (final profile in profiles)
                _storageRow(
                  profile,
                  disabled: service.isStorageBusy(profile.id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// Adapter of FlClash ReorderableProfilesSheet and the shared Lua directory sheet.
class _StorageSortSheet extends StatefulWidget {
  const _StorageSortSheet({required this.profiles});
  final List<CloudStorageProfile> profiles;
  @override
  State<_StorageSortSheet> createState() => _StorageSortSheetState();
}

class _StorageSortSheetState extends State<_StorageSortSheet> {
  late final _profiles = [...widget.profiles];
  Widget _row(int index) => ui.ReorderDragStartListener(
    key: ValueKey(_profiles[index].id),
    index: index,
    child: ui.ItemPositionProvider(
      position: ui.ItemPosition.get(index, _profiles.length),
      child: ui.DecorationListItem(
        title: Text(_profiles[index].name),
        subtitle: Text(_profiles[index].summary),
        trailing: ui.SortHandle(index: index),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => flapp.SideSheetScaffold(
    title: context.l10n.cloudSortStorages,
    actions: [
      flapp.SideSheetHeaderButton(
        tooltip: context.l10n.save,
        icon: const ui.GlyphIcon(flapp.AppGlyphs.checkCircle),
        onPressed: () =>
            Navigator.of(context).pop(_profiles.map((v) => v.id).toList()),
      ),
    ],
    body: ui.PrismReorderableListView(
      padding: const EdgeInsets.fromLTRB(
        16,
        flapp.SideSheetScaffold.headerHeight + 16,
        16,
        24,
      ),
      itemCount: _profiles.length,
      itemBuilder: (_, i) => _row(i),
      proxyDecorator: (child, index, animation) =>
          ui.commonProxyDecorator(_row(index), index, animation),
      onReorderItem: (oldIndex, newIndex) => setState(
        () => _profiles.insert(newIndex, _profiles.removeAt(oldIndex)),
      ),
    ),
  );
}
