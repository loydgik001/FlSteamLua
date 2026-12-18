// Pattern rules adapted from huanyuejue/steam-monitor ac09fad0,
// tools/resolve_patterns.py.
part of 'local_toml_builder.dart';

class _ResolvedPattern {
  const _ResolvedPattern(this.rva, this.signature);
  final int rva;
  final String signature;
}

class _PatternResolution {
  const _PatternResolution(this.found, this.failures);
  final Map<String, _ResolvedPattern> found;
  final Map<String, String> failures;
}

typedef _PatternPick = (int?, String?);

const _patternAnchors = {
  'steamclient': {
    'BuildSpawnEnvBlock': 'STEAM_OVERLAY_WINDOW_BLACKLIST',
    'CloseAppCloud': 'hidecloudui',
    'CUtlBufferEnsureCapacity': 'num >= 0',
    'GetAppDataFromAppInfo': 'name_localized/%s',
    'IPCProcessMessage': 'Unknown IPC command code /+/ %u.  %s',
    'OptedInMask': 'GSteamEngine().IsEngineThreadRunning()',
    'PchMsgNameFromEMsg': 'GetMessageFlags',
    'SpawnProcess': 'SpawnProcessInternal',
  },
  'steamui': {
    'AddProtobufAsBinary': 'CJSMethodArgs::AddProtobufAsBinary',
    'BuildCompleteAppOverviewChange': 'BuildCompleteAppOverviewChange',
    'FillInAppOverview': 'CSteamUIAppController::FillInAppOverview',
  },
};

const _coldPatternRefs = {
  r'<SRC>\public\tier1\utlrbtree.h',
  'IsValidIndex( elem )',
};
const _buildDepotAnchor = 'CUserAppManager::BuildDepotDependency';
const _growPatternPrefix =
    '48 89 5C 24 10 57 48 83 EC 30 8B FA 48 8B D9 8B 51 08 8B 49 10 '
    '8D 04 39 3B C2 0F 8E';
const _packagePatternPrefix =
    '48 89 5C 24 18 89 54 24 10 55 56 57 48 83 EC 20 44 8B 49 20';
const _capacityPatternPrefix =
    '48 89 5C 24 08 57 48 83 EC 30 48 8B D9 8D 7A 01 0F B6 49 1F';
const _pipeClientPatternPrefix =
    '85 D2 74 30 44 0F B7 CA 44 3B 49 60 73 26 48 8B 41 40 45 8B C1 '
    '4D 03 C0';

_PatternResolution _resolveSteamPatterns(_PeImage image, String module) =>
    _SteamPatternResolver(_PatternContext(image)).resolve(module);

class _SteamPatternResolver {
  _SteamPatternResolver(this.context);
  final _PatternContext context;
  late final refs = context.refsByFunc();
  late final callers = context.callersMap();
  final found = <String, _ResolvedPattern>{};
  final failures = <String, String>{};

  _PeImage get image => context.image;
  List<String> _refs(int function) => refs[function] ?? const [];
  Iterable<int> _calls(int function) => context.callees(function).keys;
  int _callerCount(int function) => callers[function]?.length ?? 0;

  static bool _sameRefs(Iterable<String> values, Set<String> wanted) {
    final actual = values.toSet();
    return actual.length == wanted.length && actual.containsAll(wanted);
  }

  static _PatternPick _only(Iterable<int> values, String description) {
    final candidates = values.toList();
    return candidates.length == 1
        ? (candidates.single, null)
        : (null, '${candidates.length} $description');
  }

  static _PatternPick _rank(
    Iterable<(int, int)> values,
    String description, {
    bool maximum = false,
  }) {
    final candidates = values.toList()
      ..sort((a, b) => maximum ? b.$2.compareTo(a.$2) : a.$2.compareTo(b.$2));
    if (candidates.isEmpty) return (null, '0 $description');
    if (candidates.length > 1 && candidates[0].$2 == candidates[1].$2) {
      return (null, 'tie $description');
    }
    return (candidates.first.$1, null);
  }

  bool _hasPrefix(int rva, Uint8List prefix) {
    final offset = image.rvaToOffset(rva);
    return offset != null && _matchesAt(image.bytes, offset, prefix);
  }

  _PatternPick _previous(int function, String description) {
    final index = context.entries.indexOf(function);
    return index > 0
        ? (context.entries[index - 1], null)
        : (null, '$description has no preceding function');
  }

  String? _signature(int rva) {
    final offset = image.rvaToOffset(rva);
    if (offset == null) return null;
    for (var length = 24; length <= 80; length++) {
      if (offset + length > image.bytes.length) return null;
      final bytes = Uint8List.sublistView(image.bytes, offset, offset + length);
      final hits = image.scan(bytes);
      if (hits.length == 1 && hits.single == rva) {
        return bytes
            .map((byte) => byte.toRadixString(16).padLeft(2, '0').toUpperCase())
            .join(' ');
      }
    }
    return null;
  }

  void _emit(String name, _PatternPick picked) {
    final (rva, error) = picked;
    if (error != null || rva == null) {
      failures[name] = error ?? 'No candidate';
      return;
    }
    final root = image.functionRoots[rva];
    if (root != null && root != rva) {
      failures[name] =
          'Chained pdata fragment ${_hex(rva)}, root ${_hex(root)}';
      return;
    }
    final signature = _signature(rva);
    if (signature == null) {
      failures[name] = 'Signature not unique within 80 bytes';
      return;
    }
    found[name] = _ResolvedPattern(rva, signature);
  }

  Set<int> _anchorCandidates(String name, String anchor) {
    if (name == 'OptedInMask') {
      return context
          .referencingFuncs(r'<SRC>\clientdll\controller.cpp')
          .intersection(context.referencingFuncs(anchor));
    }
    if (name == 'PchMsgNameFromEMsg') {
      return context
          .referencingFuncs(anchor)
          .where(
            (function) =>
                _calls(function).any((callee) => _refs(callee).isEmpty),
          )
          .toSet();
    }
    if (name == 'CUtlBufferEnsureCapacity') {
      const source = r'<SRC>\public\tier1\utlmemory.h';
      final prefix = _signatureBytes(_capacityPatternPrefix);
      return refs.entries
          .where((entry) {
            return _sameRefs(entry.value, {source, 'num >= 0'}) &&
                _calls(entry.key).any((callee) {
                  final strings = _refs(callee);
                  return strings.length == 1 && strings.single == source;
                }) &&
                _hasPrefix(entry.key, prefix);
          })
          .map((entry) => entry.key)
          .toSet();
    }
    return context.referencingFuncs(anchor);
  }

  _PatternResolution resolve(String module) {
    for (final entry in _patternAnchors[module]!.entries) {
      _emit(
        entry.key,
        _only(
          _anchorCandidates(entry.key, entry.value),
          'referencing functions',
        ),
      );
    }
    if (module == 'steamui') {
      _resolveUi();
    } else {
      _resolveClient();
      // These names are consumed by the application's OpenSteamTool core.
      // They refer to the same resolved functions, without another scan.
      for (final entry in const {
        'FindOrCreateKey': 'KeyValues_FindOrCreateKey',
        'ReadAsBinary': 'KeyValues_ReadAsBinary',
      }.entries) {
        final pattern = found[entry.value];
        if (pattern != null) {
          found[entry.key] = pattern;
        } else {
          failures[entry.key] = failures[entry.value]!;
        }
      }
    }
    return _PatternResolution(found, failures);
  }

  void _resolveUi() {
    final fill = found['FillInAppOverview']?.rva;
    final build = found['BuildCompleteAppOverviewChange']?.rva;
    if (fill == null || build == null) {
      for (final name in [
        'ShouldShowAppInLibrary',
        'GetAppByID',
        'CSteamUIAppControllerRunFrame',
        'RepeatedFieldUint32_Add',
      ]) {
        failures[name] =
            'FillInAppOverview/BuildCompleteAppOverviewChange unresolved';
      }
    } else {
      final tiny = _calls(fill)
          .where(
            (callee) =>
                _refs(callee).isEmpty && context.funcSize(callee) <= 0x20,
          )
          .toSet();
      _emit(
        'ShouldShowAppInLibrary',
        _only(
          _calls(build).where(
            (function) =>
                function != fill && _calls(function).any(tiny.contains),
          ),
          'ShouldShow candidates',
        ),
      );
      final cold = refs.entries
          .where((entry) => _sameRefs(entry.value, _coldPatternRefs))
          .map((entry) => entry.key)
          .toList();
      final appId = _only(
        _calls(fill).where(
          (callee) =>
              _refs(callee).isEmpty &&
              _calls(callee).isEmpty &&
              _callerCount(callee) >= 100 &&
              cold.any(
                (function) => context.callees(function).containsKey(callee),
              ),
        ),
        'GetAppByID candidates',
      );
      _emit('GetAppByID', appId);
      if (appId.$1 == null) {
        failures['CSteamUIAppControllerRunFrame'] = 'GetAppByID unresolved';
      } else {
        final coldRun = _only(
          cold.where(
            (function) => context.callees(function).containsKey(appId.$1),
          ),
          'RunFrameCold candidates',
        );
        var runFrame = coldRun.$1 == null
            ? coldRun
            : _previous(coldRun.$1!, 'RunFrame');
        if (runFrame.$1 != null && context.funcSize(runFrame.$1!) > 0x20) {
          runFrame = (null, 'RunFrame preceding function too large');
        } else if (runFrame.$1 != null) {
          runFrame = (image.functionRoots[runFrame.$1]!, null);
        }
        _emit('CSteamUIAppControllerRunFrame', runFrame);
      }
      _emit('RepeatedFieldUint32_Add', _repeatedField(fill));
    }
    final mru = _only(
      context.referencingFuncs('CUpdateManager::GetMRUApps - Regenerate'),
      'MRU referrers',
    );
    _emit(
      'MarkAppChange',
      mru.$1 == null ? mru : _only(_calls(mru.$1!), 'MarkAppChange candidates'),
    );
    _emit('LoadModuleWithPath', _loadModuleWithPath());
    _emit('GetTopManager', _topManager());
  }

  _PatternPick _repeatedField(int fill) {
    final prefixes = context.prefixIndex(27);
    final candidates = <int>{};
    for (final callee in _calls(fill)) {
      final offset = image.rvaToOffset(callee);
      if (offset == null || offset + 28 > image.bytes.length) continue;
      final key = String.fromCharCodes(
        image.bytes.sublist(offset, offset + 27),
      );
      for (final sibling in prefixes[key] ?? const <int>[]) {
        if (sibling == callee) continue;
        final other = image.rvaToOffset(sibling);
        if (other != null &&
            other + 28 <= image.bytes.length &&
            ((image.bytes[offset + 27] >> 6) & 3) !=
                ((image.bytes[other + 27] >> 6) & 3)) {
          candidates.add(callee);
          break;
        }
      }
    }
    return _only(candidates, 'RepeatedFieldUint32 candidates');
  }

  _PatternPick _loadModuleWithPath() {
    final slots = context.iatSlots('vstdlib', 'V_IsAbsolutePath').toSet();
    if (slots.isEmpty) return (null, 'No V_IsAbsolutePath import slot');
    final candidates = <int>{};
    for (final function
        in context.ff15Refs(slots).values.expand((value) => value).toSet()) {
      final previous = _previous(function, 'LoadModuleWithPath').$1;
      if (previous != null &&
          context.funcSize(previous) <= 0x10 &&
          _refs(function).isEmpty) {
        candidates.add(previous);
      }
    }
    return _only(candidates, 'LoadModuleWithPath candidates');
  }

  _PatternPick _topManager() {
    final candidates = <int>{};
    for (final entry in context.entries) {
      if (context.funcSize(entry) > 0x40 || _refs(entry).isNotEmpty) continue;
      final offset = image.rvaToOffset(entry + 0x20);
      if (offset == null || offset + 8 > image.bytes.length) continue;
      final bytes = image.bytes;
      if (bytes[offset] == 0x48 &&
          bytes[offset + 1] == 0x8b &&
          bytes[offset + 2] == 0x05 &&
          bytes[offset + 7] == 0xc3) {
        candidates.add(entry + 0x20);
      }
    }
    final counts = context.e8CountMany(candidates);
    return _only(
      candidates.where((rva) => counts[rva]! >= 100),
      'GetTopManager candidates',
    );
  }

  void _resolveClient() {
    final config = _configStore();
    _emit('ConfigStoreGetBinary', config);
    _emit('LoadDepotDecryptionKey', config);
    _emit('BBuildAndAsyncSendFrame', _buildFrame());
    final hub = _only(
      refs.entries
          .where(
            (entry) =>
                entry.value.contains(
                  '( &src < m_Memory.Base() ) || ( &src >= ( m_Memory.Base() + m_Size ) )',
                ) &&
                entry.value.contains(
                  'CPICSJobRequestProductInfoUpdate::BParseResponseMessage',
                ),
          )
          .map((entry) => entry.key),
      'hub candidates',
    );
    if (hub.$1 == null) {
      for (final name in [
        'CUtlMemoryGrow',
        'LoadPackage',
        'MarkLicenseAsChanged',
        'KeyValues_ReadAsBinary',
        'KeyValues_FindOrCreateKey',
      ]) {
        failures[name] = 'Hub unresolved: ${hub.$2}';
      }
    } else {
      final callees = _calls(hub.$1!).toList();
      final growPrefix = _signatureBytes(_growPatternPrefix);
      _emit(
        'CUtlMemoryGrow',
        _only(
          callees.where((callee) => _hasPrefix(callee, growPrefix)),
          'Grow candidates',
        ),
      );
      final package = _rank(
        callees.map((callee) => (callee, _calls(callee).length)),
        'LoadPackage candidates',
        maximum: true,
      );
      _emit('LoadPackage', package);
      _emit(
        'MarkLicenseAsChanged',
        _only(
          callees.where(
            (callee) =>
                _calls(callee).isEmpty &&
                _refs(callee).isEmpty &&
                _callerCount(callee) >= 2 &&
                _callerCount(callee) <= 10,
          ),
          'MarkLicense candidates',
        ),
      );
      if (package.$1 == null) {
        failures['KeyValues_ReadAsBinary'] = 'LoadPackage unresolved';
        failures['KeyValues_FindOrCreateKey'] = 'LoadPackage unresolved';
      } else {
        final binary = _rank(
          _calls(package.$1!)
              .where(
                (callee) => _calls(callee).isEmpty && _refs(callee).isEmpty,
              )
              .map((callee) => (callee, _callerCount(callee))),
          'ReadAsBinary candidates',
        );
        _emit('KeyValues_ReadAsBinary', binary);
        if (binary.$1 == null) {
          failures['KeyValues_FindOrCreateKey'] = 'ReadAsBinary unresolved';
        } else {
          _emit('KeyValues_FindOrCreateKey', _findCreate(binary.$1!));
        }
      }
    }
    _emit('ProcessPendingLicenseUpdates', _pendingLicenses());
    _emit('RecvPkt', _receivePacket());
    _emit('GetAppIDForCurrentPipe', _appIdPipe());
    _emit('GetPipeClient', _pipeClient());
    final appData = found['GetAppDataFromAppInfo']?.rva;
    _emit(
      'GetOrAddAppData',
      appData == null
          ? (null, 'GetAppDataFromAppInfo unresolved')
          : _only(
              _calls(appData).where(
                (callee) =>
                    context.funcSize(callee) <= 0x10 &&
                    _callerCount(callee) >= 10,
              ),
              'GetOrAdd candidates',
            ),
    );
    final depot = _only(
      context.referencingFuncs(_buildDepotAnchor),
      'BuildDepot referrers',
    );
    if (depot.$1 == null) {
      failures['BuildDepotDependency'] = depot.$2!;
      failures['CheckAppOwnership'] = depot.$2!;
      failures['DepotLicenseGate'] = depot.$2!;
    } else {
      final buildDepot = _previous(depot.$1!, 'BuildDepotDependency');
      _emit('BuildDepotDependency', buildDepot);
      final checkApp = _rank(
        _calls(depot.$1!).map((callee) => (callee, _callerCount(callee))),
        'CheckApp candidates',
      );
      _emit('CheckAppOwnership', checkApp);
      _emit('DepotLicenseGate', _depotLicenseGate(buildDepot.$1, checkApp.$1));
    }
    final callback = _only(
      context.referencingFuncs(
        '( hSteamPipeChatDestinationNew == 0 ) || ( hSteamPipeChatDestinationNew != hSteamPipeChatDestinationPrev )',
      ),
      'SendCallback referrers',
    );
    _emit(
      'SendCallbackToPipe',
      callback.$1 == null
          ? callback
          : _only(_calls(callback.$1!), 'SendCallback candidates'),
    );
    final packagePrefix = _signatureBytes(_packagePatternPrefix);
    _emit(
      'GetPackageInfo',
      _only(
        context.entries.where((entry) => _hasPrefix(entry, packagePrefix)),
        'GetPackageInfo candidates',
      ),
    );
  }

  _PatternPick _configStore() {
    final candidates = <int>[];
    for (final function in context.referencingFuncs(
      'unhandled EConfigStore (%u)',
    )) {
      final strings = _calls(function).expand(_refs).toList();
      if (strings.any((value) => value.startsWith('RGBA: ')) &&
          !strings.any((value) => value.startsWith('num >= 0'))) {
        candidates.add(function);
      }
    }
    if (candidates.length != 2) {
      return (null, '${candidates.length} ConfigStore candidates');
    }
    final first = _calls(candidates[0]).toSet();
    final second = _calls(candidates[1]).toSet();
    if (first.length > second.length && first.containsAll(second)) {
      return (candidates[0], null);
    }
    if (second.length > first.length && second.containsAll(first)) {
      return (candidates[1], null);
    }
    return (null, 'ConfigStore has no strict callee superset');
  }

  _PatternPick _depotLicenseGate(int? buildDepot, int? checkApp) {
    if (buildDepot == null) return (null, 'BuildDepotDependency unresolved');
    if (checkApp == null) return (null, 'CheckAppOwnership unresolved');
    final callees = <int>{};
    for (final fragment in context.functionChunks(buildDepot)) {
      callees.addAll(context.directCallees(fragment).keys);
    }
    return _only(
      callees.where(
        (callee) =>
            callee != checkApp &&
            image.functionRoots[callee] == callee &&
            context.directCallees(callee).containsKey(checkApp),
      ),
      'DepotLicenseGate candidates',
    );
  }

  _PatternPick _buildFrame() {
    final refs = context.referencingFuncs(
      'CWebSocketConnection::BBuildAndAsyncSendFrame',
    );
    if (refs.length != 3) return (null, '${refs.length} frame referrers');
    final candidates = <int>{};
    for (final function in refs) {
      final previous = _previous(function, 'BBuildAndAsyncSendFrame').$1;
      if (previous != null && context.funcSize(previous) <= 0x10) {
        candidates.add(previous);
      }
    }
    return _only(candidates, 'BBuildAndAsyncSendFrame candidates');
  }

  _PatternPick _findCreate(int binary) {
    final base = binary & ~0xffff;
    List<int> leaves(int low, int high) => context.entries
        .where(
          (entry) =>
              entry >= low &&
              entry < high &&
              _refs(entry).isEmpty &&
              _calls(entry).isEmpty &&
              _callerCount(entry) >= 100,
        )
        .toList();
    var candidates = leaves(base, base + 0x10000);
    // The upstream rule accounts for the helpers crossing a 64 KiB boundary.
    if (candidates.isEmpty) candidates = leaves(base - 0x10000, base);
    return _rank(
      candidates.map((entry) => (entry, _callerCount(entry))),
      'FindOrCreate candidates',
      maximum: true,
    );
  }

  _PatternPick _pendingLicenses() {
    final run = _only(
      context.referencingFuncs('User().RunFrame()'),
      'UserRunFrame referrers',
    );
    if (run.$1 == null) return run;
    final candidates = <int>[];
    for (final callee in _calls(run.$1!)) {
      final offset = image.rvaToOffset(callee);
      final next = context.entries.where((entry) => entry > callee).firstOrNull;
      final end = next == null ? null : image.rvaToOffset(next);
      if (offset == null || end == null) continue;
      for (var index = offset; index + 1 < end; index++) {
        if (image.bytes[index] == 0x83 && image.bytes[index + 1] == 0xb9) {
          candidates.add(callee);
          break;
        }
      }
    }
    return _rank(
      candidates.map((entry) => (entry, context.funcSize(entry))),
      'PendingLicense candidates',
    );
  }

  _PatternPick _receivePacket() {
    final runs = context
        .vtableRuns()
        .where(
          (run) => run.$2.any(
            (function) =>
                _refs(function).contains('CCMInterface::ConnectCompleted()'),
          ),
        )
        .toList();
    if (runs.length != 1) {
      return (null, '${runs.length} ConnectCompleted vtables');
    }
    return _only(
      runs.single.$2.where(
        (function) =>
            _refs(function).isEmpty && context.funcSize(function) <= 0x20,
      ),
      'RecvPkt candidates',
    );
  }

  _PatternPick _appIdPipe() {
    final candidates = context.entries
        .where(
          (entry) => _refs(entry).isEmpty && context.funcSize(entry) == 0x174,
        )
        .map((entry) => entry + 0xa4)
        .toSet();
    final counts = context.e8CountMany(candidates);
    return _only(
      candidates.where((entry) => counts[entry]! >= 200),
      'GetAppIDForCurrentPipe candidates',
    );
  }

  _PatternPick _pipeClient() {
    final candidates = context.entries
        .where(
          (entry) => _refs(entry).isEmpty && context.funcSize(entry) == 0x150,
        )
        .map((entry) => entry + 0xa0)
        .toSet();
    final counts = context.e8CountMany(candidates);
    final hot = candidates.where((entry) => counts[entry]! >= 5).toList();
    if (hot.length == 1) return (hot.single, null);
    // On observed builds this leaf can share a .pdata chunk with its neighbor.
    return _only(
      image
          .scan(_signatureBytes(_pipeClientPatternPrefix))
          .where((entry) => _refs(entry).isEmpty),
      'GetPipeClient candidates',
    );
  }
}
