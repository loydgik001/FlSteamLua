import 'dart:async';
import 'dart:typed_data';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../app/feedback.dart' as appui;
import '../../core/storage_manager.dart';
import '../../l10n/localization.dart';
import 'cw_authorization.dart';
import 'ticket_authorization.dart';

class GoldbergTicketSheet extends StatefulWidget {
  const GoldbergTicketSheet({super.key, required this.appId, this.registry});

  final int appId;
  final TicketRegistry? registry;

  @override
  State<GoldbergTicketSheet> createState() => _GoldbergTicketSheetState();
}

class _GoldbergTicketSheetState extends State<GoldbergTicketSheet> {
  final _scroll = ScrollController();
  late final _registry = widget.registry ?? WindowsTicketRegistry();
  Uint8List? _ticket;
  BigInt? _owner;
  String? _source;
  bool _busy = false;
  bool _dragging = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _run(FutureOr<void> Function() operation) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _dragging = false;
      _ticket = null;
      _owner = null;
      _source = null;
    });
    try {
      await operation();
    } catch (error) {
      if (mounted) {
        appui.showAppError(context, error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickFile() => _run(() async {
    final selected = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: authorizationTicketExtensions,
    );
    if (!mounted) return;
    final path = selected?.files.single.path;
    if (path != null) await _readPaths([path]);
  });

  Future<void> _readPaths(List<String> paths) async {
    final texts = context.l10n;
    if (paths.length != 1) {
      appui.showAppError(context, texts.importOneTicketFileAtATime);
      return;
    }
    final path = paths.single;
    if (!isAuthorizationTicketFile(path)) {
      appui.showAppError(context, texts.ticketFileTypeUnsupported);
      return;
    }
    final authorization = await readAuthorizationTicketFile(path);
    if (!mounted) return;
    if (authorization.appId != widget.appId) {
      appui.showAppError(
        context,
        texts.goldbergTicketAppIdMismatch(widget.appId, authorization.appId),
      );
      return;
    }
    setState(() {
      _ticket = authorization.eTicket;
      _owner = authorization.steamId;
      _source = path;
    });
  }

  Future<void> _findInRegistry() => _run(() {
    final ticket = _registry.read(widget.appId)['ETicket'];
    if (ticket == null || ticket.isEmpty) {
      appui.showAppError(
        context,
        context.l10n.goldbergTicketNotFound(widget.appId),
      );
      return;
    }
    setState(() {
      _ticket = Uint8List.fromList(ticket);
      _source = context.l10n.goldbergTicketFromRegistry;
    });
  });

  @override
  Widget build(BuildContext context) {
    final texts = context.l10n;
    final ticket = _ticket;
    return flapp.SideSheetScaffold(
      key: const ValueKey('goldberg-ticket-sheet'),
      title: texts.goldbergGetTicket,
      isLoading: _busy,
      fadeBottom: false,
      body: DropTarget(
        enable: !_busy,
        onDragEntered: (_) {
          if (!_busy) setState(() => _dragging = true);
        },
        onDragExited: (_) => setState(() => _dragging = false),
        onDragDone: (details) {
          unawaited(
            _run(
              () => _readPaths(details.files.map((file) => file.path).toList()),
            ),
          );
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              children: [
                Expanded(
                  child: ui.Scrollbar(
                    controller: _scroll,
                    child: ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(
                        16,
                        flapp.SideSheetScaffold.headerHeight + 16,
                        16,
                        16,
                      ),
                      children: [
                        ui.generateGroup([
                          ui.DecorationListItem(
                            key: const ValueKey('goldberg-ticket-file'),
                            leading: const ui.GlyphIcon(
                              flapp.AppGlyphs.importFile,
                            ),
                            title: Text(texts.importTicketFile),
                            subtitle: Text(texts.dropAuthorizationTicketFile),
                            onPressed: _busy ? null : _pickFile,
                          ),
                          ui.DecorationListItem(
                            key: const ValueKey('goldberg-ticket-registry'),
                            leading: const ui.GlyphIcon(flapp.AppGlyphs.key),
                            title: Text(texts.goldbergTicketFromRegistry),
                            subtitle: Text(
                              texts.appIdFallback(widget.appId.toString()),
                            ),
                            onPressed: _busy ? null : _findInRegistry,
                          ),
                        ]),
                        if (ticket != null)
                          ui.generateSection(
                            title: texts.authorizationInformation,
                            items: [
                              ui.DecorationListItem(
                                leading: const ui.GlyphIcon(
                                  flapp.AppGlyphs.key,
                                ),
                                title: Text(_source!),
                                subtitle: Text(
                                  '${texts.appIdFallback(widget.appId.toString())} · '
                                  'ETicket ${formatStorageBytes(ticket.length)}',
                                ),
                              ),
                              if (_owner case final owner?)
                                ui.DecorationListItem(
                                  title: Text(texts.ticketOwnerAccount),
                                  subtitle: Text(owner.toString()),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      ui.TonalButton(
                        key: const ValueKey('goldberg-ticket-fill'),
                        label: texts.goldbergFillTicket,
                        onPressed: _busy || ticket == null
                            ? null
                            : () => Navigator.of(context).pop(ticket),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_dragging)
              Positioned.fill(
                child: flapp.FileDropOverlay(
                  message: texts.dropAuthorizationTicketFile,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
