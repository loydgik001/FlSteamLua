import 'dart:async';
import 'dart:io';

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:share_plus/share_plus.dart';

import '../../app/feedback.dart' as appui;
import '../../app/presentation/dialogs.dart' as appui;
import '../../l10n/localization.dart';
import '../../platform/desktop/folder_launcher.dart';
import 'lua_extraction_service.dart';

Future<void> showLuaExtractionHistory(
  BuildContext context,
  LuaExtractionService service,
) => ui.showModalSideSheet<void>(
  context: context,
  builder: (_) => LuaExtractionHistorySheet(service: service),
);

class LuaExtractionHistorySheet extends StatefulWidget {
  const LuaExtractionHistorySheet({super.key, required this.service});
  final LuaExtractionService service;
  @override
  State<LuaExtractionHistorySheet> createState() =>
      _LuaExtractionHistorySheetState();
}

class _LuaExtractionHistorySheetState extends State<LuaExtractionHistorySheet> {
  static const _recordActionExtent = 48.0;

  final _scroll = ScrollController();
  final _selected = <String>{};
  late final _search = flapp.AppBarSearchState(
    onSearch: (value) => setState(() => _query = value.trim().toLowerCase()),
  );
  String _query = '';
  bool _loading = true;
  bool _busy = false;
  bool _managing = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await widget.service.load();
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(LuaExtractionRecord record) => _run(() async {
    final directory = widget.service.directoryOf(record);
    final missingMessage = context.l10n.outputDirectoryDoesNotExist;
    if (!await Directory(directory).exists()) {
      throw FileSystemException(missingMessage, directory);
    }
    await openFolder(directory);
  });

  Future<void> _share(LuaExtractionRecord record, {required bool zip}) => _run(
    () async {
      final texts = context.l10n;
      final file = zip
          ? await widget.service.createZip(record)
          : File(widget.service.luaFileOf(record));
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
          FileSystemEntityType.file) {
        throw FileSystemException(texts.outputDirectoryDoesNotExist, file.path);
      }
      final result = await SharePlus.instance.share(
        ShareParams(
          title: '${record.appName} · ${record.appId}',
          files: [
            XFile(file.path, mimeType: zip ? 'application/zip' : 'text/plain'),
          ],
        ),
      );
      if (!mounted) return;
      if (result.status == ShareResultStatus.success) {
        appui.showAppSuccess(context, texts.luaExtractionShared);
      } else if (result.status == ShareResultStatus.unavailable) {
        appui.showAppError(
          context,
          StateError(texts.luaExtractionShareUnavailable),
        );
      }
    },
  );

  Future<void> _delete(List<LuaExtractionRecord> records) async {
    final texts = context.l10n;
    final confirmed = await appui.AppDialogs.confirm(
      context,
      title: texts.delete,
      message: texts.luaExtractionDeleteConfirmation(records.length),
      confirmText: texts.delete,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      await widget.service.delete(records);
      if (!mounted) return;
      setState(() {
        _selected.removeAll(records.map((record) => record.id));
      });
      appui.showAppSuccess(context, texts.luaExtractionDeleted(records.length));
    });
  }

  void _extractAgain(LuaExtractionRecord record) {
    try {
      final count = widget.service.submit(
        [record.appId],
        accountName: record.accountName,
        options: record.options,
      );
      appui.showAppSuccess(context, context.l10n.luaExtractionQueued(count));
    } catch (error) {
      appui.showAppError(context, error);
    }
  }

  void _toggle(LuaExtractionRecord record) => setState(() {
    if (!_selected.add(record.id)) _selected.remove(record.id);
  });

  Widget _menu(LuaExtractionRecord record) => ui.PopupAnchor(
    targetBuilder: (open) => flapp.DashboardIconButton(
      tooltip: context.l10n.more,
      glyph: flapp.AppGlyphs.more,
      onPressed: _busy ? null : open,
    ),
    popupBuilder: (_) => ui.PopupMenu(
      items: [
        ui.PopupMenuItem(
          label: context.l10n.luaExtractionShareLua,
          onPressed: () => _share(record, zip: false),
        ),
        ui.PopupMenuItem(
          label: context.l10n.luaExtractionShareZip,
          onPressed: () => _share(record, zip: true),
        ),
        ui.PopupMenuItem(
          label: context.l10n.openFolder,
          onPressed: () => _open(record),
        ),
        ui.PopupMenuItem(
          label: context.l10n.extractLua,
          onPressed: () => _extractAgain(record),
        ),
        ui.PopupMenuItem(
          label: context.l10n.delete,
          onPressed: () => _delete([record]),
        ),
      ],
    ),
  );

  Widget _row(BuildContext context, LuaExtractionRecord record) {
    final texts = context.l10n;
    final summary = record.warnings.isEmpty
        ? texts.luaExtractionComplete(
            '${record.keyCount}',
            '${record.manifestCount}',
          )
        : texts.luaExtractionCompletedWithWarnings(
            '${record.keyCount}',
            '${record.manifestCount}',
            record.warnings.length,
          );
    final date = record.createdAt.toLocal().toString().split('.').first;
    return ui.ItemPositionProvider(
      position: ui.ItemPosition.startAndEnd,
      child: ui.DecorationListItem(
        key: ValueKey('lua-extraction-record-${record.id}'),
        leading: ui.GlyphIcon(
          record.warnings.isEmpty
              ? flapp.AppGlyphs.checkCircle
              : flapp.AppGlyphs.info,
        ),
        title: Text(
          '${record.appName} · ${record.appId}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text('$summary\n${record.accountName} · $date'),
        isSelected: _managing ? _selected.contains(record.id) : null,
        onPressed: _busy
            ? null
            : () => _managing ? _toggle(record) : _open(record),
        trailing: SizedBox.square(
          dimension: _recordActionExtent,
          child: Center(
            child: _managing
                ? ui.Checkbox(
                    value: _selected.contains(record.id),
                    onChanged: _busy ? null : (_) => _toggle(record),
                  )
                : _menu(record),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.service,
    builder: (context, _) {
      final all = widget.service.records;
      final records = all
          .where(
            (record) =>
                '${record.appId} ${record.appName} ${record.accountName}'
                    .toLowerCase()
                    .contains(_query),
          )
          .toList();
      return flapp.SideSheetScaffold(
        title: context.l10n.luaExtractionHistory,
        searchState: _search,
        isLoading: _loading || _busy,
        actions: [
          if (_managing) ...[
            flapp.SideSheetHeaderButton(
              tooltip: context.l10n.selectAll,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.selectAll),
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _selected.addAll(records.map((record) => record.id));
                    }),
            ),
            flapp.SideSheetHeaderButton(
              tooltip: context.l10n.delete,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.delete),
              onPressed: _busy || _selected.isEmpty
                  ? null
                  : () => _delete(
                      all
                          .where((record) => _selected.contains(record.id))
                          .toList(),
                    ),
            ),
          ],
          flapp.SideSheetHeaderButton(
            tooltip: _managing ? context.l10n.done : context.l10n.manage,
            icon: ui.GlyphIcon(
              _managing ? flapp.AppGlyphs.check : flapp.AppGlyphs.more,
            ),
            onPressed: all.isEmpty || _busy
                ? null
                : () => setState(() {
                    _managing = !_managing;
                    _selected.clear();
                  }),
          ),
        ],
        body: Padding(
          padding: const EdgeInsets.only(
            top: flapp.SideSheetScaffold.headerHeight + 16,
          ),
          child: _error != null
              ? ui.NullStatus(
                  label: context.l10n.operationFailedDetails,
                  description: '$_error',
                  illustration: flapp.AppIllustration.data,
                )
              : ui.NullStatusSwitcher(
                  isLoading: _loading,
                  isEmpty: all.isEmpty,
                  isSearching: _query.isNotEmpty && records.isEmpty,
                  nullStatus: ui.NullStatus(
                    label: context.l10n.luaExtractionHistoryEmpty,
                    description: context.l10n.luaExtractionHistoryEmptyHint,
                    illustration: flapp.AppIllustration.data,
                  ),
                  searchStatus: ui.NullStatus(
                    label: context.l10n.noSearchResults,
                    illustration: flapp.AppIllustration.search,
                  ),
                  child: ui.Scrollbar(
                    controller: _scroll,
                    child: ui.KeyedAnimatedList<LuaExtractionRecord>(
                      controller: _scroll,
                      items: records,
                      keyOf: (record) => record.id,
                      itemBuilder: _row,
                      separator: const SizedBox(height: 8),
                      padding: EdgeInsets.fromLTRB(
                        16,
                        0,
                        16,
                        24 + MediaQuery.paddingOf(context).bottom,
                      ),
                    ),
                  ),
                ),
        ),
      );
    },
  );
}
