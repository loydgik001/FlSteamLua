import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;

import '../../core/app_paths.dart';
import '../../core/settings_store.dart';
import '../../core/steam_process_actions.dart';
import '../kernel/kernel_install_paths.dart';
import '../library/library_service.dart';
import '../library/lua_directories.dart';
import 'ticket_confirmation_sheet.dart';
import '../../core/game_entry.dart';
import '../../core/task_center.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'cw_authorization.dart';
import 'ticket_authorization.dart';
import 'ticket_authorization_record.dart';

class TicketPage extends StatefulWidget {
  const TicketPage({
    super.key,
    required this.paths,
    required this.tasks,
    required this.settings,
    required this.library,
    this.store,
    this.steamProcess,
    this.currentAccountReader,
    this.game,
    this.games = const [],
    this.initialTicket,
  });

  final AppPaths paths;
  final TaskCenter tasks;
  final SettingsStore settings;
  final LibraryService library;
  final TicketAuthorizationStore? store;
  final SteamProcessActions? steamProcess;
  final Future<String?> Function()? currentAccountReader;
  final GameEntry? game;
  final List<GameEntry> games;
  final AuthorizationTicket? initialTicket;

  @override
  State<TicketPage> createState() => _TicketPageState();
}

class _TicketPageState extends State<TicketPage> {
  late final TicketAuthorizationStore _store;
  late final TicketAuthorizationRecordStore _recordStore;
  AuthorizationTicket? _ticket;
  bool? _luaFound;
  bool _busy = false;
  bool _dragging = false;
  late final LibraryService _library;
  SteamProcessActions get _steam =>
      widget.steamProcess ?? _library.processActions;
  TicketApplyPlan? _plan;
  String? _currentAccount;
  String? _warning;
  List<TicketCredentialBackup> _credentialBackups = [];
  List<TicketAuthorizationRecord> _records = const [];
  final _scroll = ScrollController();
  Timer? _validityTimer;

  @override
  void initState() {
    super.initState();
    _library = widget.library;
    _store =
        widget.store ??
        TicketAuthorizationStore(paths: widget.paths, library: _library);
    _recordStore = TicketAuthorizationRecordStore(paths: widget.paths);
    _ticket = widget.initialTicket;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_loadCredentialBackups());
      unawaited(_loadRecords());
      if (_ticket case final ticket?) {
        unawaited(_refreshContext(ticket));
      }
    });
    _updateValidityTimer();
  }

  void _updateValidityTimer() {
    _validityTimer?.cancel();
    final expiresAt = _ticket?.expiresAt;
    if (expiresAt == null || !DateTime.now().toUtc().isBefore(expiresAt)) {
      return;
    }
    _validityTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {});
      if (!DateTime.now().toUtc().isBefore(expiresAt)) timer.cancel();
    });
  }

  @override
  void dispose() {
    _validityTimer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadCredentialBackups() async {
    try {
      final backups = await _store.credentialBackups();
      if (mounted) {
        setState(() => _credentialBackups = backups);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, _errorText(error));
    }
  }

  Future<void> _loadRecords() async {
    try {
      final records = await _recordStore.load();
      if (mounted) setState(() => _records = records);
    } catch (_) {
      if (mounted) {
        appui.showAppError(
          context,
          FormatException(context.l10n.ticketRecordLoadFailed),
        );
      }
    }
  }

  Future<void> _run(
    String title,
    Future<void> Function(TaskContext task) action, {
    String? successMessage,
    bool announce = true,
  }) async {
    setState(() {
      _busy = true;
    });
    try {
      await widget.tasks.run(
        title,
        action,
        appId: _ticket?.appId ?? widget.game?.appId,
      );
      if (mounted && announce) {
        appui.showAppSuccess(context, successMessage ?? title);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, _errorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  GameEntry? _matchingGame(int appId) =>
      widget.games.where((game) => game.appId == appId).firstOrNull ??
      (widget.game?.appId == appId ? widget.game : null);

  String _gameName(int appId) => _matchingGame(appId)?.name ?? 'AppID $appId';

  String _errorText(Object error) {
    final texts = context.l10n;
    if (error is TicketLuaCleanupException) return texts.ticketLuaManualCleanup;
    if (error is CwAuthorizationException) {
      return switch (error.failure) {
        CwAuthorizationFailure.decrypt => texts.ticketCwDecryptFailed,
        CwAuthorizationFailure.unsupportedVersion =>
          texts.ticketCwUnsupportedVersion,
        CwAuthorizationFailure.invalidFile => texts.ticketCwInvalidFile,
      };
    }
    if (error is TicketOperationException) {
      return switch (error.failure) {
        TicketOperationFailure.stalePreview => texts.ticketPreviewChanged,
        TicketOperationFailure.luaChanged => texts.ticketLuaChanged,
        TicketOperationFailure.invalidBackup => texts.ticketInvalidBackup,
        TicketOperationFailure.verification => texts.ticketWriteNotVerified,
        TicketOperationFailure.rollback => texts.ticketRollbackIncomplete,
      };
    }
    return '$error';
  }

  Future<TicketApplyPlan> _readPlan(AuthorizationTicket ticket) async {
    final paths = <String>{};
    final explicit = _matchingGame(ticket.appId)?.luaPath;
    if (explicit != null) paths.add(explicit);
    if (widget.settings.steamPath.isNotEmpty) {
      for (final root in LuaDirectories(
        widget.settings.steamPath,
        configRoot: kernelInstallRootOf(widget.settings),
      ).loadOrder) {
        paths.add(p.join(root, '${ticket.appId}.lua'));
        paths.add(p.join(root, 'Disable', '${ticket.appId}.lua'));
      }
    }
    final existing = <String>[];
    for (final path in paths) {
      if (await File(path).exists()) existing.add(path);
    }
    final plan = await _store.prepare(ticket, luaPaths: existing);
    final current = widget.currentAccountReader != null
        ? await widget.currentAccountReader!()
        : await _steam.isRunning()
        ? WindowsTicketRegistry.activeSteamId()
        : null;
    if (mounted && _ticket?.appId == ticket.appId) {
      setState(() {
        _luaFound = existing.isNotEmpty;
        _plan = plan;
        _currentAccount = current;
        _warning = plan.before.identityMismatch(ticket.steamId)
            ? context.l10n.ticketCachedIdentityWarning
            : null;
      });
    }
    return plan;
  }

  Future<void> _refreshContext(AuthorizationTicket ticket) async {
    try {
      await _readPlan(ticket);
    } catch (error) {
      if (mounted) appui.showAppError(context, _errorText(error));
    }
  }

  Future<void> _refresh() async {
    await _loadCredentialBackups();
    await _loadRecords();
    if (_ticket case final ticket?) await _refreshContext(ticket);
  }

  Future<void> _recordApplied(
    AuthorizationTicket ticket, {
    required TicketIdentityUpdate identityUpdate,
  }) async {
    try {
      await _recordStore.add(
        TicketAuthorizationRecord(
          appId: ticket.appId,
          gameName: _gameName(ticket.appId),
          steamId: ticket.steamId.toString(),
          source: ticket.source,
          appliedAt: DateTime.now().toUtc(),
          identitySynchronized: identityUpdate == TicketIdentityUpdate.ticket,
          formatVersion: ticket.formatVersion,
          ticketCreatedAt: ticket.createdAt,
          ticketExpiresAt: ticket.expiresAt,
          steamAccount: _currentAccount,
        ),
      );
      await _loadRecords();
    } catch (_) {
      if (mounted) {
        appui.showAppFeedback(
          context,
          context.l10n.ticketRecordWriteFailed,
          level: flapp.MessageLevel.warning,
        );
      }
    }
  }

  Future<void> _setTicket(AuthorizationTicket ticket) async {
    if (!mounted) return;
    setState(() {
      _ticket = ticket;
      _luaFound = null;
      _plan = null;
      _warning = null;
    });
    _updateValidityTimer();
    await _readPlan(ticket);
  }

  Future<void> _import() async {
    final selected = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: authorizationTicketExtensions,
    );
    final path = selected?.files.single.path;
    if (path == null) return;
    await _importPaths([path]);
  }

  Future<void> _importPaths(List<String> paths) async {
    if (_busy) return;
    final texts = context.l10n;
    if (paths.length != 1) {
      appui.showAppError(
        context,
        FormatException(texts.importOneTicketFileAtATime),
      );
      return;
    }
    final path = paths.single;
    if (!isAuthorizationTicketFile(path)) {
      appui.showAppError(
        context,
        FormatException(texts.ticketFileTypeUnsupported),
      );
      return;
    }
    await _run(texts.validateTicketFile, (task) async {
      final file = File(path);
      if (await file.length() > 2 * 1024 * 1024) {
        throw const FormatException('Ticket file exceeds 2 MiB');
      }
      task.checkCancelled();
      final ticket = parseAuthorizationTicketFile(
        path,
        await file.readAsBytes(),
      );
      await _setTicket(ticket);
    });
  }

  Future<void> _apply() async {
    final ticket = _ticket;
    if (ticket == null) return;
    final texts = context.l10n;
    try {
      final plan = await _readPlan(ticket);
      final stopSteam = plan.lua.isNotEmpty && await _steam.isRunning();
      if (!mounted) return;
      final identityUpdate = await showTicketApplySheet(
        context,
        plan: plan,
        currentAccount: _currentAccount,
        stopSteam: stopSteam,
      );
      if (identityUpdate == null || !mounted) return;
      await _run(texts.applyTicket, (task) async {
        task.checkCancelled();
        if (stopSteam) await _steam.stop();
        final result = await _store.apply(
          ticket,
          identityUpdate: identityUpdate,
          plan: plan,
        );
        await _recordApplied(ticket, identityUpdate: identityUpdate);
        await _refreshContext(ticket);
        await _loadCredentialBackups();
        if (!mounted) return;
        appui.showAppSuccess(context, texts.ticketWrittenVerified);
        if (result.identityMismatch) {
          appui.showAppFeedback(
            context,
            texts.ticketCachedIdentityWarning,
            level: flapp.MessageLevel.warning,
          );
        }
      }, announce: false);
    } catch (error) {
      if (mounted) appui.showAppError(context, _errorText(error));
    }
  }

  Future<void> _restore(TicketCredentialBackup backup) async {
    final texts = context.l10n;
    try {
      final plan = await _store.prepareRestore(backup);
      final stopSteam = plan.lua.isNotEmpty && await _steam.isRunning();
      if (!mounted) return;
      final accepted = await showTicketRestoreSheet(
        context,
        plan: plan,
        gameName: _gameName(backup.appId),
        stopSteam: stopSteam,
      );
      if (accepted != true || !mounted) return;
      await _run(texts.restorePreApplyCredentials, (task) async {
        task.checkCancelled();
        if (stopSteam) await _steam.stop();
        await _store.restoreCredentials(plan);
        if (_ticket != null) await _refreshContext(_ticket!);
        await _loadCredentialBackups();
      }, successMessage: texts.ticketCredentialsRestored);
    } catch (error) {
      if (mounted) appui.showAppError(context, _errorText(error));
    }
  }

  Future<void> _export({required bool cw}) async {
    final ticket = _ticket;
    if (ticket == null) return;
    final texts = context.l10n;
    final path = await FilePicker.platform.saveFile(
      dialogTitle: cw ? texts.exportCwTicket : texts.exportPlaintextTicket,
      fileName: cw ? '${ticket.appId}.cw' : 'tickets.txt',
    );
    if (path == null) return;
    await _run(texts.exportTicket, (task) async {
      task.checkCancelled();
      final bytes = cw
          ? CwAuthorizationFile.encode(ticket)
          : utf8.encode(ticket.exportText());
      await File(path).writeAsBytes(bytes, flush: true);
    });
  }

  String _formatDateTime(DateTime value) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    return DateFormat.yMMMd(locale).add_Hm().format(value.toLocal());
  }

  String _remaining(DateTime expiresAt) {
    final seconds =
        (expiresAt.difference(DateTime.now().toUtc()).inMilliseconds / 1000)
            .ceil()
            .clamp(0, 1800);
    final time =
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    return context.l10n.denuvoCwRemaining(time);
  }

  Widget _recordRow(AppLocalizations texts, TicketAuthorizationRecord record) {
    final source = record.source == AuthorizationTicketSource.cw
        ? texts.ticketSourceCw(record.formatVersion ?? '3.0')
        : texts.ticketSourceText;
    return ui.DecorationListItem(
      key: ValueKey(
        'authorization-record-${record.appId}-'
        '${record.appliedAt.microsecondsSinceEpoch}',
      ),
      leading: const ui.GlyphIcon(flapp.AppGlyphs.key, size: 20),
      title: Text(record.gameName),
      subtitle: Text(
        '${texts.ticketRecordSummary(_formatDateTime(record.appliedAt), source, record.appId.toString())}\n'
        '${texts.ticketRecordOwner(record.steamId)}',
      ),
      trailing: ui.MetaChip(label: texts.ticketRecordApplied),
    );
  }

  Widget _toolsMenu(AppLocalizations texts) => ui.PopupAnchor(
    key: const ValueKey('ticket-tools-menu'),
    targetBuilder: (open) => flapp.DashboardIconButton(
      tooltip: texts.ticketTools,
      onPressed: _busy ? null : open,
      glyph: flapp.AppGlyphs.tools,
    ),
    popupBuilder: (_) => ui.PopupMenu(
      items: [
        ui.PopupMenuItem(
          glyph: flapp.AppGlyphs.export,
          label: texts.exportPlaintextFile,
          section: ui.PopupMenuSection(title: texts.ticketExport),
          onPressed: _busy || _ticket == null ? null : () => _export(cw: false),
        ),
        ui.PopupMenuItem(
          glyph: flapp.AppGlyphs.export,
          label: texts.exportCwTicket,
          onPressed: _busy || _ticket == null ? null : () => _export(cw: true),
        ),
        if (_credentialBackups.isNotEmpty)
          ui.PopupMenuItem(
            glyph: flapp.AppGlyphs.undo,
            label: texts.restorePreApplyCredentials,
            section: ui.PopupMenuSection(title: texts.ticketRecovery),
            subItems: [
              for (final backup in _credentialBackups)
                ui.PopupMenuItem(
                  label: _gameName(backup.appId),
                  subtitle: _formatDateTime(backup.createdAt),
                  onPressed: _busy ? null : () => _restore(backup),
                ),
            ],
          ),
      ],
    ),
  );

  Widget _emptyState(AppLocalizations texts) => Padding(
    key: const ValueKey('ticket-empty-state'),
    padding: EdgeInsets.only(
      top: flapp.pageContentTopInset,
      bottom: MediaQuery.paddingOf(context).bottom,
    ),
    child: LayoutBuilder(
      builder: (context, constraints) => ui.Scrollbar(
        controller: _scroll,
        child: SingleChildScrollView(
          controller: _scroll,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ui.NullStatus(
                  key: const ValueKey('ticket-empty-content'),
                  scrollable: false,
                  label: texts.noActiveAuthorization,
                  illustration: flapp.AppIllustration.data,
                  action: flapp.ActionButton(
                    key: const ValueKey('empty-import-ticket'),
                    size: ui.TonalButtonSize.bar,
                    glyph: flapp.AppGlyphs.importFile,
                    label: texts.importTicketFile,
                    onPressed: _busy ? null : _import,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final texts = context.l10n;
    final ticket = _ticket;
    final game = ticket == null ? null : _matchingGame(ticket.appId);
    final expiresAt = ticket?.expiresAt;
    final cwExpired =
        ticket?.source == AuthorizationTicketSource.cw &&
        expiresAt != null &&
        !DateTime.now().toUtc().isBefore(expiresAt);
    final warningRows = <Widget>[
      if (_warning != null)
        ui.DecorationListItem(
          key: const ValueKey('ticket-identity-warning'),
          leading: const ui.GlyphIcon(flapp.AppGlyphs.warning, size: 20),
          title: Text(texts.ticketIdentityWarningLabel),
          subtitle: Text(_warning!),
        ),
      if (cwExpired)
        ui.DecorationListItem(
          key: const ValueKey('ticket-cw-expired-warning'),
          leading: const ui.GlyphIcon(flapp.AppGlyphs.warning, size: 20),
          title: Text(texts.ticketCwExpiredLabel),
          subtitle: Text(texts.ticketCwExpired(_formatDateTime(expiresAt))),
        ),
    ];
    return flapp.AppScaffold(
      title: texts.authorizationTickets,
      isLoading: _busy,
      actionGroupBuilder: (actions) =>
          flapp.ActionButtonGroup(children: actions),
      actions: [
        flapp.DashboardIconButton(
          tooltip: texts.refresh,
          onPressed: _busy ? null : _refresh,
          glyph: flapp.AppGlyphs.refresh,
        ),
        _toolsMenu(texts),
        Tooltip(
          message: texts.importTicketFile,
          child: flapp.ActionButton(
            key: const ValueKey('import-ticket'),
            size: ui.TonalButtonSize.compact,
            glyph: flapp.AppGlyphs.importFile,
            label: texts.import,
            onPressed: _busy ? null : _import,
          ),
        ),
      ],
      trailingAction: flapp.DashboardIconButton(
        key: const ValueKey('apply-ticket'),
        tooltip: texts.useAuthorization,
        glyph: flapp.AppGlyphs.checkCircle,
        selected: _plan != null,
        iconSize: 20,
        onPressed: _busy || _plan == null ? null : _apply,
      ),
      body: DropTarget(
        onDragEntered: (_) {
          if (!_busy) setState(() => _dragging = true);
        },
        onDragExited: (_) => setState(() => _dragging = false),
        onDragDone: (details) {
          setState(() => _dragging = false);
          unawaited(
            _importPaths(details.files.map((file) => file.path).toList()),
          );
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (ticket == null && _records.isEmpty)
              _emptyState(texts)
            else
              ui.Scrollbar(
                controller: _scroll,
                child: ListView(
                  controller: _scroll,
                  padding: ui.Scrollbar.pageContentPadding(
                    context,
                    top: flapp.pageContentTopInset,
                    bottom: 28 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    if (ticket != null) ...[
                      ui.generateSection(
                        title: texts.authorizationInformation,
                        items: [
                          ui.DecorationListItem(
                            leading: const ui.GlyphIcon(
                              flapp.AppGlyphs.key,
                              size: 20,
                            ),
                            title: Text(_gameName(ticket.appId)),
                            subtitle: Text(
                              'AppID ${ticket.appId} · '
                              'AppTicket ${ticket.appTicket.length} bytes · '
                              'ETicket ${ticket.eTicket.length} bytes',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ui.DecorationListItem(
                            title: Text(texts.currentSteamLoginAccount),
                            subtitle: Text(
                              _currentAccount ?? texts.ticketAccountUnavailable,
                            ),
                          ),
                          ui.DecorationListItem(
                            title: Text(texts.ticketOwnerAccount),
                            subtitle: Text(ticket.steamId.toString()),
                          ),
                          ui.DecorationListItem(
                            title: Text(texts.cachedAuthorizationIdentity),
                            subtitle: Text(
                              _plan == null
                                  ? texts.ticketAccountUnavailable
                                  : _plan!.before.steamId ??
                                        texts.ticketIdentityNotSet,
                            ),
                          ),
                          if (_luaFound != null)
                            ui.DecorationListItem(
                              leading: ui.GlyphIcon(
                                _luaFound!
                                    ? flapp.AppGlyphs.checkCircle
                                    : flapp.AppGlyphs.code,
                                size: 20,
                              ),
                              title: Text(texts.matchingLua),
                              subtitle: Text(
                                _luaFound!
                                    ? '${texts.matchingLuaFound}${game?.luaPath == null ? '' : '\n${game!.luaPath}'}'
                                    : texts.matchingLuaMissing,
                              ),
                            ),
                        ],
                      ),
                      if (ticket.source == AuthorizationTicketSource.cw)
                        ui.generateSection(
                          title: texts.ticketCwMetadata,
                          items: [
                            ui.DecorationListItem(
                              title: Text(texts.ticketSourceFormat),
                              subtitle: Text(
                                texts.ticketSourceCw(
                                  ticket.formatVersion ?? '3.0',
                                ),
                              ),
                            ),
                            if (ticket.createdAt != null &&
                                ticket.expiresAt != null)
                              ui.DecorationListItem(
                                title: Text(texts.ticketValidity),
                                subtitle: Text(
                                  texts.ticketCwTimeRange(
                                    _formatDateTime(ticket.createdAt!),
                                    _formatDateTime(ticket.expiresAt!),
                                  ),
                                ),
                              ),
                            if (expiresAt != null && !cwExpired)
                              ui.DecorationListItem(
                                title: Text(texts.denuvoCwRemainingLabel),
                                subtitle: Text(_remaining(expiresAt)),
                              ),
                          ],
                        ),
                      if (warningRows.isNotEmpty)
                        ui.generateSection(
                          title: texts.ticketWarnings,
                          items: warningRows,
                        ),
                      if (_plan != null && _plan!.lua.isNotEmpty)
                        ui.generateSection(
                          title: texts.ticketLuaCleanup,
                          items: [
                            for (final edit in _plan!.lua)
                              ui.DecorationListItem(
                                title: Text(p.basename(edit.path)),
                                subtitle: Text(
                                  texts.ticketLuaRemovalCount(
                                    edit.statements.length.toString(),
                                  ),
                                ),
                              ),
                          ],
                        ),
                    ],
                    if (_records.isNotEmpty)
                      ui.generateSection(
                        title: texts.ticketRecords,
                        items: [
                          for (final record in _records)
                            _recordRow(texts, record),
                        ],
                      ),
                  ],
                ),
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
