enum GroupScope {
  library('libraryGroups'),
  contentSources('contentSourceGroups');

  const GroupScope(this.key);

  final String key;
}

/// Group names preserve creation order. Only custom memberships are stored.
class CollectionGroups {
  CollectionGroups._(this._members);

  factory CollectionGroups.fromJson(Object? value) {
    final groups = <String, Set<String>>{};
    if (value is Map<String, dynamic>) {
      final used = <String>{};
      for (final entry in value.entries) {
        final name = entry.key.trim();
        final members = entry.value;
        if (members is! List || name.isEmpty || !used.add(name.toLowerCase())) {
          continue;
        }
        groups[name] = members
            .whereType<String>()
            .where((id) => id.isNotEmpty)
            .toSet();
      }
    }
    return CollectionGroups._(groups);
  }

  final Map<String, Set<String>> _members;

  Iterable<String> get names => _members.keys;

  bool contains(String name, String id) => _members[name]!.contains(id);

  bool nameTaken(String name, {String? except}) => names.any(
    (key) => key != except && key.toLowerCase() == name.toLowerCase(),
  );

  void create(String name) {
    if (!nameTaken(name)) _members[name] = {};
  }

  void rename(String name, String next) {
    if (nameTaken(next, except: name)) return;
    final updated = {
      for (final entry in _members.entries)
        (entry.key == name ? next : entry.key): entry.value,
    };
    _members
      ..clear()
      ..addAll(updated);
  }

  void delete(String name) => _members.remove(name);

  void setMember(String name, String id, bool included) {
    final members = _members[name];
    if (included) {
      members?.add(id);
    } else {
      members?.remove(id);
    }
  }

  void removeItem(String id) {
    for (final members in _members.values) {
      members.remove(id);
    }
  }

  Map<String, List<String>> toJson() => {
    for (final entry in _members.entries) entry.key: entry.value.toList(),
  };
}
