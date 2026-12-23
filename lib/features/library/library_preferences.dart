import '../../core/async_setting.dart';
import '../../core/game_entry.dart';
import '../preferences/settings_controller.dart';

enum LibraryStyle { grid, covers, list, table }

enum LibraryLayout { compact, standard, comfortable }

enum LibrarySize { small, medium, large }

enum LibrarySort {
  name,
  nameDescending,
  appId,
  appIdDescending,
  recent,
  playtime,
}

enum LibraryFilter {
  all,
  enabled,
  disabled,
  running,
  favorites;

  static const lua = [all, enabled, disabled, favorites];
  static const steam = [all, running, favorites];

  bool matches(GameEntry game) => switch (this) {
    all => true,
    enabled => game.luaEnabled,
    disabled => !game.luaEnabled,
    running => game.isRunning,
    favorites => game.isFavorite,
  };
}

extension LibraryPreferences on SettingsController {
  AsyncSetting<int> get libraryTab => setting(
    'libraryTab',
    0,
    read: (store) => store.get<int>('libraryTab', 0) == 1 ? 1 : 0,
  );

  AsyncSetting<LibraryFilter> libraryFilter(int tab) => tab == 0
      ? _choice('luaLibraryFilter', LibraryFilter.lua, LibraryFilter.all)
      : _choice('steamLibraryFilter', LibraryFilter.steam, LibraryFilter.all);

  AsyncSetting<LibraryStyle> get libraryStyle =>
      _choice('libraryStyle', LibraryStyle.values, LibraryStyle.grid);

  AsyncSetting<LibrarySort> get librarySort =>
      _choice('librarySort', LibrarySort.values, LibrarySort.name);

  AsyncSetting<LibraryLayout> get libraryLayout =>
      _choice('libraryLayout', LibraryLayout.values, LibraryLayout.standard);

  AsyncSetting<LibrarySize> get librarySize =>
      _choice('librarySize', LibrarySize.values, LibrarySize.medium);

  AsyncSetting<T> _choice<T extends Enum>(
    String key,
    List<T> options,
    T initial,
  ) => setting(
    key,
    initial,
    read: (store) => options.asNameMap()[store.get<String>(key, '')] ?? initial,
    encode: (value) => value.name,
  );
}
