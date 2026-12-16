import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:share_plus/share_plus.dart';

import '../../app/feedback.dart' as appui;
import '../../app/presentation/dialogs.dart' as appui;
import '../../core/game_entry.dart';
import '../../l10n/localization.dart';
import '../../platform/desktop/folder_launcher.dart';
import '../patching/ticket_authorization.dart';
import 'denuvo_extraction_service.dart';

Future<AuthorizationTicket?> showDenuvoExtractionHistory(
  BuildContext context,
  DenuvoExtractionService service,
) => ui.showModalSideSheet<AuthorizationTicket>(
  context: context,
  builder: (_) => DenuvoExtractionHistorySheet(service: service),
);

class DenuvoExtractionHistorySheet extends StatefulWidget {
  const DenuvoExtractionHistorySheet({super.key, required this.service});
  final DenuvoExtractionService service;
  @override
  State<DenuvoExtractionHistorySheet> createState() =>
      _DenuvoExtractionHistorySheetState();
}

class _DenuvoExtractionHistorySheetState
    extends State<DenuvoExtractionHistorySheet> {
  final _scroll = ScrollController();
  final _selected = <String>{};
  late final _search = flapp.AppBarSearchState(
    onSearch: (value) => setState(() => _query = value.trim().toLowerCase()),
  );
  late final Timer _clock;
  String _query = '';
  bool _loading = true;
  bool _busy = false;
  bool _managing = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
    unawaited(_load());
  }

  @override
  void dispose() {
    _clock.cancel();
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
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _review(DenuvoExtractionRecord record) => _run(() async {
    final ticket = await widget.service.readTicket(record);
    if (mounted) Navigator.of(context).pop(ticket);
  });

  Future<void> _share(
    DenuvoExtractionRecord record,
    TicketExportFormat format,
  ) => _run(() async {
    final texts = context.l10n;
    final file = await widget.service.exportFile(record, format);
    final result = await SharePlus.instance.share(
      ShareParams(
        title: record.gameName,
        files: [
          XFile(
            file.path,
            mimeType: format == TicketExportFormat.cw
                ? 'application/octet-stream'
                : 'text/plain',
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (result.status == ShareResultStatus.success) {
      appui.showAppSuccess(context, texts.denuvoExtractionShared);
    }
    if (result.status == ShareResultStatus.unavailable) {
      appui.showAppError(
        context,
        StateError(texts.luaExtractionShareUnavailable),
      );
    }
  });

  Future<void> _export(
    DenuvoExtractionRecord record,
    TicketExportFormat format,
  ) => _run(() async {
    final texts = context.l10n;
    final path = await FilePicker.platform.saveFile(
      dialogTitle: format == TicketExportFormat.cw
          ? texts.exportCwTicket
          : texts.exportPlaintextTicket,
      fileName:
          '${record.appId}.${format == TicketExportFormat.cw ? 'cw' : 'txt'}',
    );
    if (path == null) return;
    final file = await widget.service.exportFile(record, format);
    if (file.path != path) await file.copy(path);
    if (mounted) appui.showAppSuccess(context, texts.denuvoExtractionExported);
  });

  Future<void> _open(DenuvoExtractionRecord record) => _run(() async {
    final directory = widget.service.directoryOf(record);
    final message = context.l10n.outputDirectoryDoesNotExist;
    if (!await Directory(directory).exists()) {
      throw FileSystemException(message, directory);
    }
    await openFolder(directory);
  });

  void _extractAgain(DenuvoExtractionRecord record) {
    try {
      widget.service.submit(
        record.appId,
        game: GameEntry(appId: record.appId, name: record.gameName),
        format: record.format,
      );
      appui.showAppSuccess(context, context.l10n.denuvoExtractionQueued);
    } catch (error) {
      appui.showAppError(context, error);
    }
  }

  Future<void> _delete(List<DenuvoExtractionRecord> records) async {
    final texts = context.l10n;
    final confirmed = await appui.AppDialogs.confirm(
      context,
      title: texts.delete,
      message: texts.denuvoExtractionDeleteConfirmation(records.length),
      confirmText: texts.delete,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      await widget.service.delete(records);
      if (mounted) {
        setState(() => _selected.removeAll(records.map((record) => record.id)));
      }
    });
  }

  void _toggle(DenuvoExtractionRecord record) => setState(() {
    if (!_selected.add(record.id)) _selected.remove(record.id);
  });

  String _date(DateTime at) =>
      DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag())
          .add_Hms()
          .format(at.toLocal());

  String _validity(DenuvoExtractionRecord record) {
    final expiresAt = record.expiresAt;
    if (expiresAt == null) return context.l10n.denuvoCwNotExported;
    if (record.isExpiredAt(widget.service.now)) {
      return context.l10n.ticketCwExpiredLabel;
    }
    final seconds =
        (expiresAt.difference(widget.service.now).inMilliseconds / 1000).ceil();
    final time =
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    return context.l10n.denuvoCwRemaining(time);
  }

  Widget _menu(DenuvoExtractionRecord record) => ui.PopupAnchor(
    targetBuilder: (open) => flapp.DashboardIconButton(
      tooltip: context.l10n.more,
      glyph: flapp.AppGlyphs.more,
      onPressed: _busy ? null : open,
    ),
    popupBuilder: (_) => ui.PopupMenu(
      items: [
        ui.PopupMenuItem(
          label: context.l10n.reviewExtractedTickets,
          onPressed: () => _review(record),
        ),
        ui.PopupMenuItem(
          label: context.l10n.denuvoShareTxt,
          onPressed: () => _share(record, TicketExportFormat.text),
        ),
        ui.PopupMenuItem(
          label: context.l10n.denuvoShareCw,
          onPressed: () => _share(record, TicketExportFormat.cw),
        ),
        ui.PopupMenuItem(
          label: context.l10n.exportPlaintextFile,
          onPressed: () => _export(record, TicketExportFormat.text),
        ),
        ui.PopupMenuItem(
          label: context.l10n.exportCwTicket,
          onPressed: () => _export(record, TicketExportFormat.cw),
        ),
        ui.PopupMenuItem(
          label: context.l10n.openFolder,
          onPressed: () => _open(record),
        ),
        ui.PopupMenuItem(
          label: context.l10n.extractDenuvoTicket,
          onPressed: () => _extractAgain(record),
        ),
        ui.PopupMenuItem(
          label: context.l10n.delete,
          onPressed: () => _delete([record]),
        ),
      ],
    ),
  );

  Widget _row(
    BuildContext context,
    DenuvoExtractionRecord record,
  ) => ui.ItemPositionProvider(
    position: ui.ItemPosition.startAndEnd,
    child: ui.DecorationListItem(
      key: ValueKey('denuvo-extraction-record-${record.id}'),
      leading: const ui.GlyphIcon(flapp.AppGlyphs.key),
      title: Text(
        '${record.gameName} · ${record.appId}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${context.l10n.denuvoExtractionRecordedAt(_date(record.createdAt))}\n${record.steamId}\n'
        '${record.cwExportedAt == null ? '' : '${context.l10n.denuvoCwExportedAt(_date(record.cwExportedAt!))}\n'}${_validity(record)}',
      ),
      isSelected: _managing ? _selected.contains(record.id) : null,
      onPressed: _busy
          ? null
          : () => _managing ? _toggle(record) : _review(record),
      trailing: _managing
          ? ui.Checkbox(
              value: _selected.contains(record.id),
              onChanged: _busy ? null : (_) => _toggle(record),
            )
          : _menu(record),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.service,
    builder: (context, _) {
      final all = widget.service.records;
      final records = all
          .where(
            (record) => '${record.gameName} ${record.appId} ${record.steamId}'
                .toLowerCase()
                .contains(_query),
          )
          .toList();
      final expired = all
          .where((record) => record.isExpiredAt(widget.service.now))
          .toList();
      return flapp.SideSheetScaffold(
        title: context.l10n.denuvoExtractionHistory,
        searchState: _search,
        isLoading: _loading || _busy,
        actions: [
          if (_managing) ...[
            flapp.SideSheetHeaderButton(
              tooltip: context.l10n.selectAll,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.selectAll),
              onPressed: _busy
                  ? null
                  : () => setState(
                      () =>
                          _selected.addAll(records.map((record) => record.id)),
                    ),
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
          ] else if (expired.isNotEmpty)
            flapp.SideSheetHeaderButton(
              tooltip: context.l10n.denuvoDeleteExpiredRecords,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.clearAll),
              onPressed: _busy ? null : () => _delete(expired),
            ),
          flapp.SideSheetHeaderButton(
            tooltip: _managing ? context.l10n.done : context.l10n.manage,
            icon: ui.GlyphIcon(
              _managing ? flapp.AppGlyphs.check : flapp.AppGlyphs.more,
            ),
            onPressed: _busy || all.isEmpty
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
                    label: context.l10n.denuvoExtractionHistoryEmpty,
                    description: context.l10n.denuvoExtractionValidityNotice,
                    illustration: flapp.AppIllustration.data,
                  ),
                  searchStatus: ui.NullStatus(
                    label: context.l10n.noSearchResults,
                    illustration: flapp.AppIllustration.search,
                  ),
                  child: ui.Scrollbar(
                    controller: _scroll,
                    child: ui.KeyedAnimatedList<DenuvoExtractionRecord>(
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
