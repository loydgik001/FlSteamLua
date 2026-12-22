import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/dialogs.dart' as appui;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/services.dart';

import '../../core/game_entry.dart';
import '../../core/task_center.dart';
import '../content_sources/lua_import_summary.dart';
import '../content_sources/lua_structure_page.dart';
import '../editor/editor_development_guide.dart';
import '../steam_protocol/steam_dlc_catalog.dart';
import 'library_service.dart';
import 'file_recovery_sheet.dart';
import 'manifest_validation_feedback.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

class LuaEditorPage extends StatefulWidget {
  const LuaEditorPage({
    super.key,
    required this.library,
    required this.game,
    this.tasks,
    this.catalogService,
  });

  final LibraryService library;
  final GameEntry game;
  final TaskCenter? tasks;
  final SteamDlcCatalogService? catalogService;

  @override
  State<LuaEditorPage> createState() => _LuaEditorPageState();
}

class _LuaEditorPageState extends State<LuaEditorPage> {
  final _editor = flapp.CodeEditorController();
  String _saved = '';
  Object? _loadError;
  bool _loading = true;
  bool _saving = false;
  bool _loaded = false;
  bool _allowPop = false;
  bool get _dirty => _editor.text != _saved;

  @override
  void initState() {
    super.initState();
    _editor.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final text = await widget.library.readLua(widget.game.appId);
      if (!mounted) return;
      _saved = text;
      _editor.text = text;
      setState(() {
        _loaded = true;
      });
    } catch (error) {
      if (mounted) {
        if (_loaded) {
          appui.showAppError(context, error);
        } else {
          setState(() => _loadError = error);
        }
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    final localeText = context.l10n;
    if (_loading || _saving || !_dirty || !_loaded) return;
    setState(() => _saving = true);
    final text = _editor.text;
    try {
      final validation = await widget.library.saveLua(widget.game.appId, text);
      if (!mounted) return;
      setState(() => _saved = text);
      if (!showLuaValidationFeedback(
        context,
        validation,
        gameName: widget.game.name,
      )) {
        appui.showAppSuccess(
          context,
          localeText.luaSavedTheOriginalWasBackedUp,
        );
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _backups() async {
    if (_dirty) {
      final discard = await appui.AppDialogs.confirm(
        context,
        title: context.l10n.discardUnsavedChanges,
        message: context.l10n.theseChangesHaveNotBeenSavedToTheLuaFile,
        confirmText: context.l10n.discard,
        destructive: true,
      );
      if (discard != true || !mounted) return;
    }
    final restored = await showFileRecoverySheet(
      context: context,
      library: widget.library,
      tasks: widget.tasks,
      appId: widget.game.appId,
    );
    if (restored && mounted) await _load();
  }

  Future<void> _close() async {
    final localeText = context.l10n;
    if (_saving) return;
    if (_dirty) {
      final discard = await ui.showFloatingDialog<bool>(
        context: context,
        child: Builder(
          builder: (context) => ui.AlertDialog(
            title: localeText.discardUnsavedChanges,
            destructive: true,
            actions: [
              ui.TextButton(
                child: Text(localeText.keepEditing),
                onPressed: () => Navigator.pop(context, false),
              ),
              ui.TextButton(
                child: Text(localeText.discard),
                onPressed: () => Navigator.pop(context, true),
              ),
            ],
            child: Text(localeText.theseChangesHaveNotBeenSavedToTheLuaFile),
          ),
        ),
      );
      if (discard != true || !mounted) return;
    }
    if (!mounted) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  void _insert(String text) {
    final selection = _editor.selection;
    final start = selection.isValid ? selection.start : _editor.text.length;
    final end = selection.isValid ? selection.end : start;
    _editor.replaceRange(start, end, text);
    _editor.requestFocus();
  }

  void _setPins(bool enabled) {
    var changed = 0;
    final text = _editor.text.replaceAllMapped(
      RegExp(
        r'^([ \t]*)(--[ \t]*)?(setManifestid[ \t]*\([^\r\n]*\))[ \t]*$',
        multiLine: true,
      ),
      (match) {
        if ((match[2] == null) == enabled) return match[0]!;
        changed++;
        return '${match[1]}${enabled ? '' : '-- '}${match[3]}';
      },
    );
    _editor.replaceRange(0, _editor.text.length, text);
    appui.showAppFeedback(
      context,
      context.l10n.manifestPinsSaveToApply(
        (changed).toString(),
        ((enabled ? context.l10n.enabled2 : context.l10n.commented)).toString(),
      ),
    );
  }

  Future<void> _inspect() => showLuaStructureSheet(
    context,
    summary: LuaImportSummary.parse(
      source: _editor.text,
      targetAppId: widget.game.appId,
      storeDlcIds: const [],
    ),
    catalogService: widget.catalogService,
  );

  @override
  void dispose() {
    _editor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Like FlClash's editor, keep drag-back disabled during text selection.
    canPop: _allowPop,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) _close();
    },
    child: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): _save,
      },
      child: flapp.AppScaffold(
        isLoading: _saving,
        title:
            '${context.l10n.editLua} · ${widget.game.name}${_dirty ? ' *' : ''}',
        backAction: _close,
        actions: [
          flapp.DashboardIconButton(
            key: const ValueKey('lua-editor-inspect'),
            tooltip: context.l10n.contentImportLuaStructure,
            glyph: flapp.AppGlyphs.info,
            onPressed: _loading || _saving || !_loaded ? null : _inspect,
          ),
          flapp.DashboardIconButton(
            key: const ValueKey('lua-editor-search'),
            tooltip: context.l10n.search,
            glyph: flapp.AppGlyphs.search,
            onPressed: _loading || _saving || !_loaded ? null : _editor.search,
          ),
          flapp.DashboardIconButton(
            key: const ValueKey('lua-editor-backups'),
            glyph: flapp.AppGlyphs.undo,
            tooltip: context.l10n.fileRecoveryTitle,
            onPressed: _loading || _saving ? null : _backups,
          ),
          ui.PopupAnchor(
            key: const ValueKey('lua-editor-tools'),
            targetBuilder: (open) => IconButton(
              tooltip: context.l10n.more,
              onPressed: _loading || _saving ? null : open,
              style: ButtonStyle.from(
                minimumSize: const Size.square(40),
                fixedSize: const Size.square(40),
                tapTargetSize: TapTargetSize.shrinkWrap,
                shape: const CircleBorder(),
              ),
              icon: const ui.GlyphIcon(flapp.AppGlyphs.more, size: 20),
            ),
            popupBuilder: (_) => ui.PopupMenu(
              items: [
                ..._editor.menuItems(
                  context,
                  enabled: !_loading && !_saving && _loaded,
                ),
                ui.PopupMenuItem(
                  glyph: flapp.AppGlyphs.info,
                  label: context.l10n.editorDevelopmentGuide,
                  section: const ui.PopupMenuSection(),
                  onPressed: () => showEditorDevelopmentGuide(
                    context,
                    kind: EditorGuideKind.lua,
                  ),
                ),
                ui.PopupMenuItem(
                  glyph: flapp.AppGlyphs.code,
                  label: 'addappid(AppID)',
                  section: const ui.PopupMenuSection(),
                  onPressed: _loading || _saving || !_loaded
                      ? null
                      : () => _insert('addappid(${widget.game.appId})\n'),
                ),
                ui.PopupMenuItem(
                  glyph: flapp.AppGlyphs.code,
                  label: 'addappid(DepotID, 1, "key")',
                  onPressed: _loading || _saving || !_loaded
                      ? null
                      : () => _insert('addappid(DepotID, 1, "key")\n'),
                ),
                ui.PopupMenuItem(
                  glyph: flapp.AppGlyphs.code,
                  label: 'addtoken(AppID, "token")',
                  onPressed: _loading || _saving || !_loaded
                      ? null
                      : () => _insert(
                          'addtoken(${widget.game.appId}, "token")\n',
                        ),
                ),
                ui.PopupMenuItem(
                  glyph: flapp.AppGlyphs.code,
                  label: 'setManifestid',
                  onPressed: _loading || _saving || !_loaded
                      ? null
                      : () => _insert(
                          'setManifestid(DepotID, "manifestId", 0)\n',
                        ),
                ),
                ui.PopupMenuItem(
                  glyph: flapp.AppGlyphs.pin,
                  label: context.l10n.enablePins,
                  section: const ui.PopupMenuSection(),
                  onPressed: _loading || _saving || !_loaded
                      ? null
                      : () => _setPins(true),
                ),
                ui.PopupMenuItem(
                  glyph: flapp.AppGlyphs.lockOpen,
                  label: context.l10n.disablePins,
                  onPressed: _loading || _saving || !_loaded
                      ? null
                      : () => _setPins(false),
                ),
              ],
            ),
          ),
        ],
        trailingAction: IconButton(
          key: const ValueKey('lua-editor-save'),
          tooltip: context.l10n.save,
          onPressed: _loading || _saving || !_dirty || !_loaded ? null : _save,
          icon: const ui.GlyphIcon(flapp.AppGlyphs.check, size: 20),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ui.NullStatusSwitcher(
                isLoading: _loading && !_loaded,
                isEmpty: !_loaded,
                nullStatus: ui.NullStatus(
                  label: context.l10n.operationFailed,
                  description: _loadError?.toString(),
                  illustration: flapp.AppIllustration.error,
                  action: ui.TonalButton(
                    label: context.l10n.retry,
                    onPressed: _loading ? null : _load,
                  ),
                ),
                child: flapp.CommonCodeEditor(
                  key: const ValueKey('lua-editor-content'),
                  controller: _editor,
                  language: flapp.CodeEditorLanguage.lua,
                  readOnly: _loading || _saving || !_loaded,
                  topInset: flapp.pageContentTopInset,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'AppID ${widget.game.appId} · ${widget.game.luaPath}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ui.AppTextStyle.caption1.of(context),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    context.l10n.editorStatus(
                      _editor.line,
                      _editor.column,
                      _editor.lineCount,
                    ),
                    style: ui.AppTextStyle.caption1.of(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
