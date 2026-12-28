import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../core/async_setting.dart';
import '../../core/game_launch_mode.dart';
import '../../core/resource_coordinator.dart';
import '../../core/settings_store.dart';

abstract class _SettingEntry {
  bool get isPending;
  void acceptConfirmed(SettingsStore store);
  void dispose();
}

class _TypedSettingEntry<T> implements _SettingEntry {
  _TypedSettingEntry(this.state, this.read);

  final AsyncSetting<T> state;
  final T Function(SettingsStore) read;

  @override
  bool get isPending => state.isPending;

  @override
  void acceptConfirmed(SettingsStore store) =>
      state.acceptConfirmed(read(store));

  @override
  void dispose() => state.dispose();
}

/// App-owned edit states; disk-backed settings remain confirmed until saved.
class SettingsController extends ChangeNotifier {
  SettingsController._(this.store) {
    store.addListener(_confirmedChanged);
  }

  static final _controllers = Expando<SettingsController>();

  static SettingsController forStore(SettingsStore store) =>
      _controllers[store] ??= SettingsController._(store);

  static void disposeForStore(SettingsStore store) {
    _controllers[store]?.dispose();
  }

  final SettingsStore store;
  final _entries = <String, _SettingEntry>{};

  AsyncSetting<T> setting<T>(
    String key,
    T fallback, {
    T Function(SettingsStore)? read,
    Object Function(T)? encode,
  }) {
    if (_entries[key] case final entry?) {
      return (entry as _TypedSettingEntry<T>).state;
    }
    final readValue =
        read ?? (SettingsStore store) => store.get<T>(key, fallback);
    final settingsFile = p.normalize(
      p.absolute(p.join(store.paths.defaultRoot, 'settings.json')),
    );
    final state = AsyncSetting<T>(
      readValue(store),
      resources: [
        ResourceAccess.write(ResourceScope.file(settingsFile)),
        ResourceAccess.write(
          ResourceScope.named('preference', [
            Platform.isWindows ? settingsFile.toLowerCase() : settingsFile,
            key,
          ]),
        ),
      ],
      save: (target) async {
        await store.set(key, encode == null ? target : encode(target));
        return readValue(store);
      },
    )..addListener(notifyListeners);
    _entries[key] = _TypedSettingEntry(state, readValue);
    return state;
  }

  AsyncSetting<String> get theme => setting('theme', 'system');
  AsyncSetting<bool> get pureBlack => setting('themePureBlack', false);
  AsyncSetting<bool> get themeFollowSystem =>
      setting('themeFollowSystem', true);
  AsyncSetting<int> get themeSeed => setting('themeSeed', 0xff007aff);
  AsyncSetting<List<int>> get themeColors => setting<List<int>>(
    'themeColors',
    const [],
    read: (store) => store.themeColors,
  );
  AsyncSetting<String> get colorStyle => setting('themeColorStyle', 'vivid');
  AsyncSetting<bool> get sidebarFloating => setting('sidebarFloating', false);
  AsyncSetting<bool> get sidebarBlur => setting('sidebarBlur', false);
  AsyncSetting<bool> get modalBackdropBlur =>
      setting('modalBackdropBlur', true);
  AsyncSetting<String> get taskPanelStyle => setting(
    'taskPanelStyle',
    'stacked',
    read: (store) => store.taskPanelStyle,
  );
  AsyncSetting<GameLaunchMode> get gameLaunchMode => setting(
    'gameLaunchMode',
    GameLaunchMode.steamReadyExecutable,
    read: (store) => store.gameLaunchMode,
    encode: (value) => value.name,
  );
  AsyncSetting<int> get expandedActivityCount => setting(
    'expandedActivityCount',
    3,
    read: (store) => store.expandedActivityCount,
  );
  AsyncSetting<String> get tabAnimation => setting('tabAnimation', 'fade');
  AsyncSetting<String> get liquidGlass => setting(
    'liquidGlass',
    'ultra',
    read: (store) => switch (store.liquidGlass) {
      'none' => 'none',
      'standard' => 'standard',
      _ => 'ultra',
    },
  );
  AsyncSetting<String> get fontFamily => setting('fontFamily', '');
  AsyncSetting<bool> get textScaleEnabled => setting('textScaleEnabled', false);
  AsyncSetting<double> get textScale => setting('textScale', 1.0);

  void _confirmedChanged() {
    for (final entry in List.of(_entries.values)) {
      entry.acceptConfirmed(store);
    }
  }

  Future<void> flush() async {
    if (!_entries.values.any((entry) => entry.isPending)) return;
    final completed = Completer<void>();
    void check() {
      if (!completed.isCompleted &&
          !_entries.values.any((entry) => entry.isPending)) {
        completed.complete();
      }
    }

    addListener(check);
    try {
      check();
      await completed.future;
    } finally {
      removeListener(check);
    }
  }

  @override
  void dispose() {
    store.removeListener(_confirmedChanged);
    _controllers[store] = null;
    for (final entry in _entries.values) {
      entry.dispose();
    }
    super.dispose();
  }
}
