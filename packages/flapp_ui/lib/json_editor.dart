// Adapts the entry-editing pattern from FlClash MapEditView/ListEditorPage.
// SPDX-License-Identifier: GPL-3.0-only
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'collapsible_section.dart';
import 'feedback.dart';
import 'form_page.dart';
import 'form_row.dart';
import 'icons.dart';
import 'l10n.dart';

/// A controlled tree editor for values returned by `jsonDecode`.
///
/// Containers expand into individual entries. Entry forms edit JSON types
/// directly and return a new value while retaining all untouched properties.
/// The parent owns scrolling and persistence.
class CommonJsonEditor extends StatelessWidget {
  const CommonJsonEditor({
    super.key,
    required this.value,
    required this.onChanged,
    this.title,
    this.fieldLabelBuilder,
  });

  final Object? value;
  final ValueChanged<Object?> onChanged;
  final String? title;
  final String Function(String key)? fieldLabelBuilder;

  @override
  Widget build(BuildContext context) => _JsonNode(
    value: value,
    label: title ?? FlappLocalizations.of(context).value,
    path: '',
    depth: 0,
    fieldLabelBuilder: fieldLabelBuilder,
    onChanged: onChanged,
    onEdited: (entry) => onChanged(entry.value),
  );
}

enum _JsonType {
  string,
  number,
  boolean,
  nil,
  object,
  array;

  static _JsonType of(Object? value) => switch (value) {
    String() => string,
    num() => number,
    bool() => boolean,
    null => nil,
    Map<String, Object?>() => object,
    List<Object?>() => array,
    _ => throw ArgumentError.value(value, 'value', 'Expected a JSON value'),
  };

  String label(FlappLocalizations texts) => switch (this) {
    string => texts.jsonEditorString,
    number => texts.jsonEditorNumber,
    boolean => texts.jsonEditorBoolean,
    nil => texts.jsonEditorNull,
    object => texts.jsonEditorObject,
    array => texts.jsonEditorArray,
  };
}

class _JsonEntry {
  const _JsonEntry(this.key, this.value);

  final String key;
  final Object? value;
}

class _JsonNode extends StatelessWidget {
  const _JsonNode({
    super.key,
    required this.value,
    required this.label,
    required this.path,
    required this.depth,
    required this.fieldLabelBuilder,
    required this.onChanged,
    required this.onEdited,
    this.entryKey,
    this.siblingKeys = const {},
    this.onDelete,
  });

  final Object? value;
  final String label;
  final String path;
  final int depth;
  final String Function(String key)? fieldLabelBuilder;
  final ValueChanged<Object?> onChanged;
  final ValueChanged<_JsonEntry> onEdited;
  final String? entryKey;
  final Set<String> siblingKeys;
  final VoidCallback? onDelete;

  bool get _isContainer =>
      value is Map<String, Object?> || value is List<Object?>;

  Future<void> _edit(BuildContext context) async {
    final result = await showFormSheet<_JsonEntry>(
      context: context,
      builder: (_) => _JsonEntryForm(
        value: value,
        entryKey: entryKey,
        originalKey: entryKey,
        existingKeys: siblingKeys,
        adding: false,
      ),
    );
    if (result != null && context.mounted) onEdited(result);
  }

  Future<void> _add(BuildContext context) async {
    final map = value is Map<String, Object?>
        ? value as Map<String, Object?>
        : null;
    final result = await showFormSheet<_JsonEntry>(
      context: context,
      builder: (_) => _JsonEntryForm(
        value: '',
        entryKey: map == null ? null : '',
        originalKey: null,
        existingKeys: map?.keys.toSet() ?? const {},
        adding: true,
      ),
    );
    if (result == null || !context.mounted) return;
    onChanged(
      map == null
          ? <Object?>[...value as List<Object?>, result.value]
          : <String, Object?>{...map, result.key: result.value},
    );
  }

  Widget _actions(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        key: ValueKey('json-edit:$path'),
        tooltip: FlappLocalizations.of(context).edit,
        onPressed: () => _edit(context),
        icon: const GlyphIcon(AppGlyphs.compose, size: 18),
      ),
      if (onDelete != null)
        IconButton(
          key: ValueKey('json-delete:$path'),
          tooltip: FlappLocalizations.of(context).delete,
          onPressed: onDelete,
          icon: const GlyphIcon(AppGlyphs.delete, size: 18),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final children = switch (value) {
      Map<String, Object?> map => _objectChildren(map),
      List<Object?> list => _arrayChildren(list),
      _ => null,
    };
    if (children != null) {
      final groups = <Widget>[
        generateGroup([
          DecorationListItem(
            key: ValueKey('json-add:$path'),
            title: Text(FlappLocalizations.of(context).add),
            subtitle: Text(
              _JsonType.of(value).label(FlappLocalizations.of(context)),
            ),
            leading: const GlyphIcon(AppGlyphs.add),
            trailing: _actions(context),
            onPressed: () => _add(context),
          ),
        ]),
      ];
      var scalarRows = <_JsonNode>[];
      void addScalarGroup() {
        if (scalarRows.isEmpty) return;
        groups.add(
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: generateGroup(scalarRows),
          ),
        );
        scalarRows = [];
      }

      for (final child in children) {
        if (child._isContainer) {
          addScalarGroup();
          groups.add(
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 12),
              child: child,
            ),
          );
        } else {
          scalarRows.add(child);
        }
      }
      addScalarGroup();

      return CollapsibleSection(
        key: ValueKey('json-section:$path'),
        label: label,
        showCount: false,
        initiallyExpanded: depth < 2,
        itemCount: groups.length,
        itemBuilder: (context, index) => groups[index],
      );
    }
    final row = FormRow(
      key: ValueKey('json-value:$path'),
      title: label,
      onPressed: () => _edit(context),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (value case final bool boolean)
            Switch(
              key: ValueKey('json-boolean:$path'),
              value: boolean,
              onChanged: onChanged,
              semanticLabel: label,
            )
          else
            Flexible(
              child: Text(
                switch (value) {
                  null => _JsonType.nil.label(FlappLocalizations.of(context)),
                  '' => '""',
                  _ => value.toString(),
                },
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          _actions(context),
        ],
      ),
    );
    return depth == 0 ? generateGroup([row]) : row;
  }

  List<_JsonNode> _objectChildren(Map<String, Object?> map) => [
    for (final entry in map.entries)
      _JsonNode(
        key: ValueKey(entry.key),
        value: entry.value,
        label: entry.key.isEmpty
            ? '""'
            : fieldLabelBuilder?.call(entry.key) ?? entry.key,
        path: '$path/${entry.key.replaceAll('~', '~0').replaceAll('/', '~1')}',
        depth: depth + 1,
        fieldLabelBuilder: fieldLabelBuilder,
        entryKey: entry.key,
        siblingKeys: map.keys.toSet(),
        onChanged: (value) => onChanged({...map, entry.key: value}),
        onEdited: (edited) => onChanged(<String, Object?>{
          for (final current in map.entries)
            if (current.key == entry.key)
              edited.key: edited.value
            else
              current.key: current.value,
        }),
        onDelete: () => onChanged({...map}..remove(entry.key)),
      ),
  ];

  List<_JsonNode> _arrayChildren(List<Object?> list) => [
    for (final (index, item) in list.indexed)
      _JsonNode(
        key: ValueKey(index),
        value: item,
        label: '[${index + 1}]',
        path: '$path/$index',
        depth: depth + 1,
        fieldLabelBuilder: fieldLabelBuilder,
        onChanged: (value) => onChanged([...list]..[index] = value),
        onEdited: (edited) => onChanged([...list]..[index] = edited.value),
        onDelete: () => onChanged([...list]..removeAt(index)),
      ),
  ];
}

class _JsonEntryForm extends StatefulWidget {
  const _JsonEntryForm({
    required this.value,
    required this.entryKey,
    required this.originalKey,
    required this.existingKeys,
    required this.adding,
  });

  final Object? value;
  final String? entryKey;
  final String? originalKey;
  final Set<String> existingKeys;
  final bool adding;

  @override
  State<_JsonEntryForm> createState() => _JsonEntryFormState();
}

class _JsonEntryFormState extends State<_JsonEntryForm> {
  late final _keyController = TextEditingController(text: widget.entryKey);
  late final _valueController = TextEditingController(
    text: switch (widget.value) {
      String string => string,
      num number => number.toString(),
      _ => '',
    },
  );
  late var _type = _JsonType.of(widget.value);
  late var _boolean = widget.value == true;

  @override
  void dispose() {
    _keyController.dispose();
    _valueController.dispose();
    super.dispose();
  }

  void _selectType(_JsonType? type) {
    if (type == null || type == _type) return;
    setState(() {
      _type = type;
      _valueController.text = switch (type) {
        _JsonType.string =>
          widget.value is String ? widget.value! as String : '',
        _JsonType.number => widget.value is num ? widget.value.toString() : '0',
        _ => '',
      };
    });
  }

  void _save() {
    final key = _keyController.text;
    final number = _type == _JsonType.number
        ? num.tryParse(_valueController.text.trim())
        : null;
    if (widget.entryKey != null &&
        key != widget.originalKey &&
        widget.existingKeys.contains(key)) {
      context.showFeedback(
        FlappLocalizations.of(context).jsonEditorDuplicateKey,
        level: MessageLevel.error,
      );
      return;
    }
    if (_type == _JsonType.number && (number == null || !number.isFinite)) {
      context.showFeedback(
        FlappLocalizations.of(context).invalidInputHint,
        level: MessageLevel.error,
      );
      return;
    }
    final result = switch (_type) {
      _JsonType.string => _valueController.text,
      _JsonType.number => number,
      _JsonType.boolean => _boolean,
      _JsonType.nil => null,
      _JsonType.object =>
        widget.value is Map<String, Object?>
            ? widget.value
            : <String, Object?>{},
      _JsonType.array =>
        widget.value is List<Object?> ? widget.value : <Object?>[],
    };
    Navigator.of(context).pop(_JsonEntry(key, result));
  }

  @override
  Widget build(BuildContext context) => FormPage(
    key: const ValueKey('json-entry-form'),
    title: widget.adding
        ? FlappLocalizations.of(context).add
        : FlappLocalizations.of(context).edit,
    onSave: _save,
    children: [
      generateSection(
        items: [
          if (widget.entryKey != null)
            FormRow(
              title: FlappLocalizations.of(context).jsonEditorKey,
              trailing: FormRowTextField(
                key: const ValueKey('json-field-key'),
                controller: _keyController,
                autofocus: widget.adding,
                autocorrect: false,
              ),
            ),
          FormRowSelect<_JsonType>(
            key: const ValueKey('json-field-type'),
            title: FlappLocalizations.of(context).jsonEditorType,
            value: _type,
            options: [
              for (final type in _JsonType.values)
                (type, type.label(FlappLocalizations.of(context))),
            ],
            onChanged: _selectType,
          ),
          FormRow(
            title: FlappLocalizations.of(context).value,
            trailing: switch (_type) {
              _JsonType.string || _JsonType.number => FormRowTextField(
                key: ValueKey('json-field-value:${_type.name}'),
                controller: _valueController,
                maxLines: _type == _JsonType.string ? 4 : 1,
                keyboardType: _type == _JsonType.number
                    ? const TextInputType.numberWithOptions(
                        signed: true,
                        decimal: true,
                      )
                    : TextInputType.multiline,
                autocorrect: false,
              ),
              _JsonType.boolean => Switch(
                key: const ValueKey('json-field-boolean'),
                value: _boolean,
                onChanged: (value) => setState(() => _boolean = value),
              ),
              _ => Text(_type.label(FlappLocalizations.of(context))),
            },
          ),
        ],
      ),
    ],
  );
}
