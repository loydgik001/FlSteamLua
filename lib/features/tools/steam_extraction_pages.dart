import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;

import '../../app/feedback.dart' as appui;
import '../../app/presentation/routes.dart' as appui;
import '../../app/task_panel.dart';
import '../../core/game_entry.dart';
import '../../l10n/localization.dart';
import '../library/local_game_picker.dart';
import '../patching/ticket_authorization.dart';
import '../patching/ticket_page.dart';
import 'denuvo_extraction_history_sheet.dart';
import 'denuvo_extraction_service.dart';

class DenuvoExtractionPage extends StatefulWidget {
  const DenuvoExtractionPage({
    super.key,
    required this.service,
    this.game,
    this.games = const [],
  });
  final DenuvoExtractionService service;
  final GameEntry? game;
  final List<GameEntry> games;
  @override
  State<DenuvoExtractionPage> createState() => _DenuvoExtractionPageState();
}

class _DenuvoExtractionPageState extends State<DenuvoExtractionPage> {
  late final _appId = TextEditingController(
    text: widget.game?.appId.toString() ?? '',
  );
  TicketExportFormat _format = TicketExportFormat.text;

  @override
  void dispose() {
    _appId.dispose();
    super.dispose();
  }

  void _extract() {
    final texts = context.l10n;
    final id = int.tryParse(_appId.text.trim());
    if (id == null || id <= 0 || id > 0xffffffff) {
      appui.showAppError(context, FormatException(texts.enterAValidAppid));
      return;
    }
    try {
      final game = widget.game?.appId == id
          ? widget.game
          : widget.games.where((game) => game.appId == id).firstOrNull;
      widget.service.submit(id, game: game, format: _format);
      _appId.clear();
      appui.showAppFeedback(
        context,
        texts.denuvoExtractionQueued,
        level: flapp.MessageLevel.success,
        actionState: flapp.MessageActionState(
          actionText: texts.tasks,
          action: () => showTaskPanel(
            context: context,
            tasks: widget.service.tasks,
            sidebar: widget.service.settings.taskPanelStyle == 'sidebar',
          ),
        ),
      );
    } catch (error) {
      appui.showAppError(context, error);
    }
  }

  Future<void> _history() async {
    final ticket = await showDenuvoExtractionHistory(context, widget.service);
    if (ticket != null && mounted) await _openTicketPage(ticket);
  }

  Future<void> _openTicketPage([AuthorizationTicket? ticket]) async {
    final games = [...widget.games];
    if (widget.game case final game?) {
      if (!games.any((entry) => entry.appId == game.appId)) games.add(game);
    }
    final id = ticket?.appId ?? int.tryParse(_appId.text.trim());
    final game = id == null || id <= 0
        ? null
        : games.where((game) => game.appId == id).firstOrNull ??
              GameEntry(appId: id, name: 'AppID $id');
    await Navigator.of(context).push(
      appui.buildAppPageRoute<void>(
        context: context,
        builder: (_) => TicketPage(
          library: widget.service.library,
          settings: widget.service.settings,
          paths: widget.service.paths,
          tasks: widget.service.tasks,
          game: game,
          games: games,
          initialTicket: ticket,
        ),
        reduceMotion: MediaQuery.disableAnimationsOf(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.l10n;
    return flapp.AppScaffold(
      title: texts.denuvoTicketExtraction,
      actions: [
        ui.IconButton(
          key: const ValueKey('denuvo-extraction-history'),
          tooltip: texts.denuvoExtractionHistory,
          onPressed: _history,
          icon: const ui.GlyphIcon(flapp.AppGlyphs.clock),
        ),
        ui.IconButton(
          tooltip: texts.openAuthorizationPage,
          onPressed: _openTicketPage,
          icon: const ui.GlyphIcon(flapp.AppGlyphs.key),
        ),
      ],
      body: ui.Scrollbar(
        controller: null,
        child: ListView(
          padding: ui.Scrollbar.pageContentPadding(
            context,
            top: flapp.pageContentTopInset,
            bottom: 28 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            flapp.CommonNotice(
              message: texts.realOwnershipRequiredNotice,
              level: flapp.MessageLevel.warning,
            ),
            const SizedBox(height: 16),
            ui.Card(
              inert: true,
              shape: ui.AppShape.xl,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: Text(
                          texts.appIdForExtraction,
                          style: ui.AppTextStyle.headline.of(context),
                        ),
                      ),
                      LocalGamePickerButton(
                        selectedAppId: int.tryParse(_appId.text.trim()),
                        onSelected: (game) {
                          final text = '${game.appId}';
                          _appId.value = TextEditingValue(
                            text: text,
                            selection: TextSelection.collapsed(
                              offset: text.length,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ui.TextField(
                    key: const ValueKey('denuvo-extraction-app-id'),
                    controller: _appId,
                    keyboardType: TextInputType.number,
                    autocorrect: false,
                    enableSuggestions: false,
                    onSubmitted: (_) => _extract(),
                    decoration: ui.InputDecoration(
                      hintText: 'AppID',
                      filled: true,
                      border: ui.AppShape.input,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    texts.denuvoTicketExtractionDescription,
                    style: ui.AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: context.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    texts.ticketExportFormat,
                    style: ui.AppTextStyle.subheadline.of(
                      context,
                      emphasized: true,
                    ),
                  ),
                  const SizedBox(height: 12 + ui.segmentedControlOverhangY),
                  ui.SegmentedControl<TicketExportFormat>(
                    key: const ValueKey('ticket-extraction-format'),
                    segments: [
                      (TicketExportFormat.text, texts.ticketFormatTxt),
                      (TicketExportFormat.cw, texts.ticketFormatCw),
                    ],
                    value: _format,
                    onChanged: (format) => setState(() => _format = format),
                  ),
                  const SizedBox(height: 12 + ui.segmentedControlOverhangY),
                  Text(
                    texts.ticketExtractionFormatDescription,
                    style: ui.AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: context.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 24),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: ui.TonalButton(
                      key: const ValueKey('denuvo-extraction-submit'),
                      glyph: flapp.AppGlyphs.cloudDownload,
                      label: texts.extractDenuvoTicket,
                      onPressed: _extract,
                    ),
                  ),
                ],
              ),
            ),
            ui.ListFooter(
              text: texts.denuvoExtractionManagedOutput,
              last: true,
            ),
            const SizedBox(height: 16),
            ui.Card(
              key: const ValueKey('denuvo-extraction-guidance'),
              inert: true,
              shape: ui.AppShape.xl,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  _DenuvoGuidancePoint(
                    index: 1,
                    text: texts.ticketExtractionFormatDescription,
                  ),
                  _DenuvoGuidancePoint(
                    index: 2,
                    text: texts.denuvoExtractionManagedOutput,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DenuvoGuidancePoint extends StatelessWidget {
  const _DenuvoGuidancePoint({required this.index, required this.text});

  final int index;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: 12,
      children: [
        DecoratedBox(
          decoration: ShapeDecoration(
            color: context.raisedSurfaceLevel.colorOf(colorScheme),
            shape: ui.AppShape.full,
          ),
          child: SizedBox.square(
            dimension: 28,
            child: Center(
              child: Text(
                '$index',
                style: ui.AppTextStyle.caption1
                    .of(context, emphasized: true)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ),
          ),
        ),
        Expanded(
          child: Text(
            text,
            style: ui.AppTextStyle.subheadline
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurface),
          ),
        ),
      ],
    );
  }
}
