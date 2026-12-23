import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../core/collection_groups.dart';
import '../../core/settings_store.dart';
import '../../l10n/localization.dart';
import '../widgets.dart';
import 'dialogs.dart';
import 'group_tabs.dart';

export '../../core/collection_groups.dart' show GroupScope;

/// Selection is local to each page. Favorites are read from the library.
mixin GroupedPage<T extends StatefulWidget> on State<T> {
  GroupScope get groupScope;
  SettingsStore get groupSettings;

  CollectionGroups get _groups => groupSettings.groups(groupScope);
  String? _selected;

  // Empty names are reserved for the automatic group, null selects all.
  static const _favorites = '';

  String? get selectedGroup => _selected;
  bool get groupSelected => _selected != null;

  void resetGroup() => _selected = null;

  bool matchesGroup(String id, {bool isFavorite = false}) =>
      switch (_selected) {
        null => true,
        _favorites => isFavorite,
        final name => _groups.contains(name, id),
      };

  PopupMenuItem get createGroupItem => PopupMenuItem(
    label: context.l10n.createGroup,
    glyph: flapp.AppGlyphs.layers,
    onPressed: () => _editGroup(),
  );

  PopupMenuItem? membershipItem(String id, {PopupMenuItem? favorite}) {
    final groups = _groups;
    if (favorite == null && groups.names.isEmpty) return null;
    return PopupMenuItem(
      label: context.l10n.addToGroup,
      glyph: flapp.AppGlyphs.layers,
      subItems: [
        ?favorite,
        for (final name in groups.names)
          PopupMenuItem(
            label: name,
            checked: groups.contains(name, id),
            onPressed: () => _save(
              (current) =>
                  current.setMember(name, id, !groups.contains(name, id)),
            ),
          ),
      ],
    );
  }

  List<PopupMenuItem> batchGroupItems(Iterable<String> selectedIds) {
    final ids = selectedIds.toList();
    final groups = _groups;
    return [
      createGroupItem,
      if (ids.isNotEmpty && groups.names.isNotEmpty)
        PopupMenuItem(
          label: context.l10n.addToGroup,
          glyph: flapp.AppGlyphs.layers,
          subItems: [
            for (final name in groups.names)
              PopupMenuItem(
                label: name,
                checked: ids.every((id) => groups.contains(name, id)),
                onPressed: () => _setMembers(name, ids, true),
              ),
          ],
        ),
      if (ids.isNotEmpty &&
          groups.names.any(
            (name) => ids.any((id) => groups.contains(name, id)),
          ))
        PopupMenuItem(
          label: context.l10n.removeFromGroup,
          glyph: flapp.AppGlyphs.layers,
          subItems: [
            for (final name in groups.names)
              if (ids.any((id) => groups.contains(name, id)))
                PopupMenuItem(
                  label: name,
                  onPressed: () => _setMembers(name, ids, false),
                ),
          ],
        ),
    ];
  }

  Future<void> _setMembers(String name, List<String> ids, bool included) =>
      _save((groups) {
        for (final id in ids) {
          groups.setMember(name, id, included);
        }
      });

  Future<void> _save(
    void Function(CollectionGroups groups) update, {
    VoidCallback? onSaved,
  }) => showAction(context, () async {
    await groupSettings.updateGroups(groupScope, update);
    if (mounted && onSaved != null) setState(onSaved);
  });

  Future<void> _editGroup([String? original]) async {
    final labels = context.l10n;
    final result = await AppDialogs.input(
      context,
      title: original == null ? labels.createGroup : labels.renameGroup,
      value: original ?? '',
      hintText: labels.groupName,
      keyboardType: TextInputType.text,
      validator: (value) {
        final name = value?.trim() ?? '';
        if (name.isEmpty) return labels.requiredField;
        if (name.toLowerCase() == labels.all.toLowerCase() ||
            (groupScope == GroupScope.library &&
                name.toLowerCase() == labels.likedGroup.toLowerCase()) ||
            _groups.nameTaken(name, except: original)) {
          return labels.groupNameTaken;
        }
        return null;
      },
    );
    final name = result?.trim();
    if (!mounted || name == null || name == original) return;
    if (original == null) {
      await _save((groups) => groups.create(name), onSaved: resetGroup);
    } else {
      await _save(
        (groups) => groups.rename(original, name),
        onSaved: () {
          if (_selected == original) _selected = name;
        },
      );
    }
  }

  Future<void> _deleteGroup(String name) async {
    final labels = context.l10n;
    final approved = await AppDialogs.confirm(
      context,
      title: labels.deleteGroup,
      message: labels.deleteGroupConfirm(name),
      confirmText: labels.delete,
      destructive: true,
    );
    if (!mounted || approved != true) return;
    await _save(
      (groups) => groups.delete(name),
      onSaved: () {
        if (_selected == name) resetGroup();
      },
    );
  }

  PreferredSizeWidget? groupHeader({bool hasFavorites = false}) {
    final names = _groups.names;
    final values = <String?>[null, if (hasFavorites) _favorites, ...names];
    if (!values.contains(_selected)) resetGroup();
    if (!hasFavorites && names.isEmpty) return null;
    return GroupTabs(
      names: [
        context.l10n.all,
        if (hasFavorites) context.l10n.likedGroup,
        ...names,
      ],
      selected: values.indexOf(_selected),
      onSelected: (index) => setState(() => _selected = values[index]),
      firstCustomIndex: hasFavorites ? 2 : 1,
      menuBuilder: (name) => [
        PopupMenuItem(
          label: context.l10n.renameGroup,
          glyph: flapp.AppGlyphs.edit,
          onPressed: () => _editGroup(name),
        ),
        PopupMenuItem(
          label: context.l10n.deleteGroup,
          glyph: flapp.AppGlyphs.delete,
          danger: true,
          onPressed: () => _deleteGroup(name),
        ),
      ],
    );
  }
}
