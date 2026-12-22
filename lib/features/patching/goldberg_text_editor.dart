import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'goldberg_game_settings.dart';
import 'goldberg_settings_schema.dart';

enum _TextKind {
  leaderboard,
  clan,
  keyValue,
  line;

  static _TextKind forPath(String path) => switch (path) {
    'leaderboards.txt' => leaderboard,
    'subscribed_groups_clans.txt' => clan,
    'purchased_keys.txt' => keyValue,
    _ when path.startsWith('controller/') && path.endsWith('.txt') => keyValue,
    _ => line,
  };

  Object parse(String line) => switch (this) {
    leaderboard => GoldbergSettingsSchema.leaderboardEntries(line).single,
    clan => GoldbergSettingsSchema.clanEntries(line).single,
    keyValue => GoldbergSettingsSchema.keyValueEntries(line).single,
    _TextKind.line => line,
  };

  bool ignores(String line) {
    if (this == _TextKind.line) return false;
    final trimmed = line.trimLeft();
    return trimmed.isEmpty ||
        trimmed.startsWith('#') ||
        (this != clan && trimmed.startsWith(';'));
  }
}

/// Structured entry forms for Goldberg's text configuration formats.
///
/// Updates replace only the chosen source line, preserving comments, blank
/// lines, and the remaining entries. The parent owns the scroll bar and saving.
class GoldbergTextEditor extends StatelessWidget {
  const GoldbergTextEditor({
    super.key,
    required this.document,
    required this.onChanged,
  });

  final GoldbergSettingsDocument document;
  final ValueChanged<String> onChanged;

  void _updateLines(List<String> lines) =>
      onChanged(GoldbergSettingsSchema.encodeTextLines(lines));

  Future<void> _edit(
    BuildContext context,
    _TextKind kind,
    List<String> lines, {
    int? index,
    Object? entry,
  }) async {
    final result = await ui.showFormSheet<String>(
      context: context,
      builder: (_) => _TextEntryForm(kind: kind, entry: entry),
    );
    if (result == null || !context.mounted) return;
    _updateLines(
      index == null ? [...lines, result] : ([...lines]..[index] = result),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kind = _TextKind.forPath(document.path);
    final lines = GoldbergSettingsSchema.textLines(document.rawText);
    try {
      final entries = [
        for (final (index, line) in lines.indexed)
          if (!kind.ignores(line)) (index, kind.parse(line)),
      ];
      return ListView(
        key: ValueKey('goldberg-text-list:${document.path}'),
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          ui.generateSection(
            title: context.l10n.goldbergManagerEntries,
            items: [
              ui.DecorationListItem(
                key: const ValueKey('goldberg-text-add'),
                title: Text(context.l10n.goldbergManagerAddEntry),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.add),
                onPressed: () => _edit(context, kind, lines),
              ),
              for (final (index, entry) in entries)
                ui.DecorationListItem(
                  key: ValueKey('goldberg-text-row:$index'),
                  title: Text(
                    _title(context, entry, index),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: _subtitle(context, entry),
                  onPressed: () =>
                      _edit(context, kind, lines, index: index, entry: entry),
                  trailing: IconButton(
                    key: ValueKey('goldberg-text-delete:$index'),
                    tooltip: context.l10n.goldbergManagerDelete,
                    icon: const ui.GlyphIcon(flapp.AppGlyphs.delete, size: 18),
                    onPressed: () => _updateLines([...lines]..removeAt(index)),
                  ),
                ),
            ],
          ),
        ],
      );
    } on FormatException catch (error) {
      return ui.NullStatus(
        label: context.l10n.goldbergManagerInvalidText,
        description: error.message,
        illustration: flapp.AppIllustration.error,
      );
    }
  }

  String _title(BuildContext context, Object entry, int index) =>
      switch (entry) {
        GoldbergLeaderboardEntry(:final name) => name,
        GoldbergClanEntry(:final name) => name,
        GoldbergKeyValueEntry(:final key) => key,
        String line =>
          line.isEmpty ? context.l10n.goldbergManagerEntry(index + 1) : line,
        _ => throw StateError('Unknown text entry'),
      };

  Widget? _subtitle(BuildContext context, Object entry) => switch (entry) {
    GoldbergLeaderboardEntry(:final sortMethod, :final displayType) => Text(
      '${context.l10n.goldbergLeaderboardSortMethod}: $sortMethod · '
      '${context.l10n.goldbergLeaderboardDisplayType}: $displayType',
    ),
    GoldbergClanEntry(:final id, :final tag) => Text('$id · $tag'),
    GoldbergKeyValueEntry(:final value) => Text(
      value,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    ),
    _ => null,
  };
}

class _TextEntryForm extends StatefulWidget {
  const _TextEntryForm({required this.kind, required this.entry});

  final _TextKind kind;
  final Object? entry;

  @override
  State<_TextEntryForm> createState() => _TextEntryFormState();
}

class _TextEntryFormState extends State<_TextEntryForm> {
  late final _primary = TextEditingController(
    text: switch (widget.entry) {
      GoldbergLeaderboardEntry(:final name) => name,
      GoldbergClanEntry(:final id) => id,
      GoldbergKeyValueEntry(:final key) => key,
      String line => line,
      _ => '',
    },
  );
  late final _secondary = TextEditingController(
    text: switch (widget.entry) {
      GoldbergClanEntry(:final name) => name,
      GoldbergKeyValueEntry(:final value) => value,
      _ => '',
    },
  );
  late final _tag = TextEditingController(
    text: switch (widget.entry) {
      GoldbergClanEntry(:final tag) => tag,
      _ => '',
    },
  );
  late int _sortMethod = switch (widget.entry) {
    GoldbergLeaderboardEntry(:final sortMethod) => sortMethod,
    _ => 0,
  };
  late int _displayType = switch (widget.entry) {
    GoldbergLeaderboardEntry(:final displayType) => displayType,
    _ => 0,
  };

  @override
  void dispose() {
    _primary.dispose();
    _secondary.dispose();
    _tag.dispose();
    super.dispose();
  }

  void _save() {
    if (widget.kind == _TextKind.clan &&
        (_secondary.text.isEmpty || _tag.text.isEmpty)) {
      appui.showAppError(context, context.l10n.goldbergManagerInvalidText);
      return;
    }
    try {
      final encoded = switch (widget.kind) {
        _TextKind.leaderboard =>
          GoldbergSettingsSchema.encodeLeaderboardEntries([
            GoldbergLeaderboardEntry(
              name: _primary.text,
              sortMethod: _sortMethod,
              displayType: _displayType,
            ),
          ]),
        _TextKind.clan => GoldbergSettingsSchema.encodeClanEntries([
          GoldbergClanEntry(
            id: _primary.text,
            name: _secondary.text,
            tag: _tag.text,
          ),
        ]),
        _TextKind.keyValue => GoldbergSettingsSchema.encodeKeyValueEntries([
          GoldbergKeyValueEntry(_primary.text, _secondary.text),
        ]),
        _TextKind.line => GoldbergSettingsSchema.encodeTextLines([
          _primary.text,
        ]),
      };
      Navigator.of(context)
          .pop(GoldbergSettingsSchema.textLines(encoded).single);
    } on FormatException {
      appui.showAppError(context, context.l10n.goldbergManagerInvalidText);
    }
  }

  Widget _field(
    String label,
    TextEditingController controller,
    String key, {
    bool autofocus = false,
    TextInputType? keyboardType,
  }) => flapp.FormRow(
    title: label,
    trailing: flapp.FormRowTextField(
      key: ValueKey(key),
      controller: controller,
      autofocus: autofocus,
      keyboardType: keyboardType,
      autocorrect: false,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final texts = context.l10n;
    return flapp.FormPage(
      key: const ValueKey('goldberg-text-entry-form'),
      title: widget.entry == null ? texts.add : texts.edit,
      onSave: _save,
      children: [
        ui.generateSection(
          items: [
            _field(
              switch (widget.kind) {
                _TextKind.leaderboard => texts.goldbergConfigField('name'),
                _TextKind.clan => texts.goldbergManagerId,
                _TextKind.keyValue => texts.goldbergManagerKey,
                _TextKind.line => texts.goldbergManagerValue,
              },
              _primary,
              'goldberg-text-primary',
              autofocus: true,
              keyboardType: widget.kind == _TextKind.clan
                  ? TextInputType.number
                  : null,
            ),
            if (widget.kind == _TextKind.leaderboard) ...[
              flapp.FormRowSelect<int>(
                key: const ValueKey('goldberg-text-sort-method'),
                title: texts.goldbergLeaderboardSortMethod,
                value: _sortMethod,
                options: [
                  for (var index = 0; index <= 2; index++) (index, '$index'),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _sortMethod = value);
                },
              ),
              flapp.FormRowSelect<int>(
                key: const ValueKey('goldberg-text-display-type'),
                title: texts.goldbergLeaderboardDisplayType,
                value: _displayType,
                options: [
                  for (var index = 0; index <= 3; index++) (index, '$index'),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _displayType = value);
                },
              ),
            ],
            if (widget.kind == _TextKind.clan ||
                widget.kind == _TextKind.keyValue)
              _field(
                widget.kind == _TextKind.clan
                    ? texts.goldbergConfigField('name')
                    : texts.goldbergManagerValue,
                _secondary,
                'goldberg-text-secondary',
              ),
            if (widget.kind == _TextKind.clan)
              _field(texts.goldbergClanTag, _tag, 'goldberg-text-clan-tag'),
          ],
        ),
      ],
    );
  }
}
