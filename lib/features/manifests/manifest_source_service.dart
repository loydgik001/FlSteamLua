import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../core/app_paths.dart';
import '../../core/atomic_file.dart';
import '../../core/settings_store.dart';
import '../../core/task_center.dart';
import '../network/network_preferences.dart';
import '../content_sources/content_models.dart';
import '../content_sources/content_source_authorization.dart';
import '../content_sources/content_source_browser_auth.dart';
import 'encrypted_secret_store.dart';
import 'manifest_http_host.dart';
import 'manifest_models.dart';
import 'manifest_script_parser.dart';
import 'manifest_script_runner.dart';

export 'manifest_models.dart';

part 'manifest_source_authorization.dart';

class ManifestSourceService extends ChangeNotifier {
  ManifestSourceService({
    required this.paths,
    this.settings,
    http.Client? client,
    SecretValueStore? secrets,
    ManifestScriptRunner? runner,
    Future<String> Function(String)? assetLoader,
  }) : _client =
           client ??
           (settings == null
               ? http.Client()
               : NetworkHttpClient(settings: settings)),
       _ownsClient = client == null,
       _secrets = secrets ?? EncryptedManifestSecretStore(paths),
       _runner = runner ?? const QuickJsManifestRunner(),
       _loadAsset = assetLoader ?? rootBundle.loadString;

  final AppPaths paths;
  final SettingsStore? settings;
  final http.Client _client;
  final bool _ownsClient;
  final SecretValueStore _secrets;
  final ManifestScriptRunner _runner;
  final Future<String> Function(String) _loadAsset;
  final Map<String, ManifestSourceDefinition> _sources = {};
  final Map<String, ManifestSourceConfig> _configs = {};
  final Map<String, Map<String, dynamic>> _sessions = {};
  final Map<String, int> _sessionRevisions = {};
  final Map<String, _ScriptSourceAuthorization> _authorizations = {};
  List<ManifestSourceDefinition> get sources =>
      List.unmodifiable(_sources.values);
  Directory get scriptDirectory => paths.directory('data/manifest-scripts');

  static ManifestSourceDefinition _parseQuery(
    String script, {
    bool builtIn = false,
  }) {
    final definition = ManifestScriptParser.parse(script, builtIn: builtIn);
    if (definition.kind != ContentSourceKind.query) {
      throw const FormatException('This source is not a query source');
    }
    return definition;
  }

  Future<void> initialize() async {
    final definitions = <String, ManifestSourceDefinition>{};
    for (final name in [
      'luatools',
      'ryuu',
      'hubcap',
      'manifesthub2',
      'keysteam',
      'liushuile',
      'trionine',
      'steamtoolsapp',
      'maniluahub',
      'steammanifestcache',
    ]) {
      final script = await _loadAsset('assets/manifest_sources/$name.js');
      final definition = _parseQuery(script, builtIn: true);
      definitions[definition.id] = definition;
    }
    await scriptDirectory.create(recursive: true);
    await for (final file in scriptDirectory.list()) {
      if (file is! File || p.extension(file.path).toLowerCase() != '.js') {
        continue;
      }
      final definition = _parseQuery(await file.readAsString(encoding: utf8));
      final existing = definitions[definition.id];
      if (existing != null && !existing.builtIn) {
        throw FormatException('Duplicate manifest source ID: ${definition.id}');
      }
      definitions[definition.id] = existing?.builtIn == true
          ? ManifestSourceDefinition(
              id: definition.id,
              name: definition.name,
              script: definition.script,
              kind: definition.kind,
              description: definition.description,
              homepage: definition.homepage,
              author: definition.author,
              version: definition.version,
              builtIn: true,
              parameters: definition.parameters,
              capabilities: definition.capabilities,
              hasCapabilityDeclaration: definition.hasCapabilityDeclaration,
            )
          : definition;
    }
    final file = File(paths.file('data/manifest-sources.json'));
    final configs = <String, ManifestSourceConfig>{};
    if (await file.exists()) {
      final json = jsonDecode(await file.readAsString());
      if (json is! Map<String, dynamic> ||
          json['version'] != 2 ||
          json['sources'] is! Map) {
        throw const FormatException('Invalid manifest source settings');
      }
      for (final entry in (json['sources'] as Map).entries) {
        final value = Map<String, dynamic>.from(entry.value as Map);
        final values = Map<String, String>.from(value['values'] as Map? ?? {});
        final source = definitions[entry.key];
        if (source != null) {
          for (final parameter in source.parameters.where(
            (parameter) => parameter.isSecret,
          )) {
            final secret = await _secrets.read('${entry.key}.${parameter.key}');
            if (secret != null) values[parameter.key] = secret;
          }
        }
        configs['${entry.key}'] = ManifestSourceConfig(
          values: values,
          lastTestedAt: DateTime.tryParse(
            value['lastTestedAt'] as String? ?? '',
          ),
          lastTestSucceeded: value['lastTestSucceeded'] as bool?,
          lastTestMessage: value['lastTestMessage'] as String?,
        );
      }
    }
    _sources
      ..clear()
      ..addAll(definitions);
    _configs
      ..clear()
      ..addAll(configs);
    for (final id in _authorizations.keys.toList()) {
      if (!definitions.containsKey(id) ||
          !_supportsAuthorization(definitions[id]!)) {
        _authorizations.remove(id)!.dispose();
        _sessions.remove(id);
      }
    }
    for (final source in definitions.values.where(_supportsAuthorization)) {
      final raw = await _secrets.read('${source.id}.authorization');
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic>) {
          throw const FormatException('Invalid content source authorization');
        }
        _sessions[source.id] = decoded;
      } else {
        _sessions.remove(source.id);
      }
      await _authorizations
          .putIfAbsent(
            source.id,
            () => _ScriptSourceAuthorization(this, source.id),
          )
          .refresh();
    }
    notifyListeners();
  }

  bool _supportsAuthorization(ManifestSourceDefinition source) =>
      RegExp(r'\bfunction\s+authorization\s*\(').hasMatch(source.script) &&
      RegExp(r'\bfunction\s+authorize\s*\(').hasMatch(source.script);

  ContentSourceAuthorization? authorizationFor(String sourceId) =>
      _authorizations[sourceId];

  ManifestSourceConfig configFor(String sourceId) =>
      _configs[sourceId] ?? const ManifestSourceConfig();

  Future<void> saveConfig(
    String sourceId,
    Map<String, String> values, {
    String? name,
  }) async {
    final source = _source(sourceId);
    ManifestSourceDefinition? renamed;
    final normalizedName = name?.trim();
    if (normalizedName != null) {
      if (normalizedName.isEmpty || name!.contains(RegExp(r'[\r\n\u0000]'))) {
        throw const FormatException('Invalid content source name');
      }
      if (normalizedName != source.name) {
        if (source.builtIn) {
          throw StateError(
            'The name of a bundled query source cannot be changed',
          );
        }
        final declaration = RegExp(
          r'^[ \t]*//[ \t]*@name(?:[ \t]+[^\r\n]*)?[ \t]*$',
          multiLine: true,
          caseSensitive: false,
        );
        renamed = _parseQuery(
          declaration.hasMatch(source.script)
              ? source.script.replaceFirst(
                  declaration,
                  '// @name $normalizedName',
                )
              : '// @name $normalizedName\n${source.script}',
        );
      }
    }
    final persisted = <String, String>{};
    for (final parameter in source.parameters.where(
      (parameter) => !parameter.isAppId,
    )) {
      final value = values[parameter.key] ?? parameter.defaultValue;
      if (parameter.isSecret) {
        if (value.isEmpty) {
          await _secrets.delete('$sourceId.${parameter.key}');
        } else {
          await _secrets.write('$sourceId.${parameter.key}', value);
        }
      }
      persisted[parameter.key] = value;
    }
    final previousConfig = _configs[sourceId];
    _configs[sourceId] = ManifestSourceConfig(
      values: Map.unmodifiable(persisted),
    );
    File? scriptFile;
    String? previousScript;
    var scriptWritten = false;
    try {
      if (renamed != null) {
        scriptFile = scriptFileFor(sourceId);
        previousScript = await scriptFile.exists()
            ? await scriptFile.readAsString(encoding: utf8)
            : null;
        await writeStringAtomic(scriptFile, renamed.script);
        scriptWritten = true;
      }
      await _save();
    } catch (_) {
      if (previousConfig == null) {
        _configs.remove(sourceId);
      } else {
        _configs[sourceId] = previousConfig;
      }
      if (scriptWritten) {
        if (previousScript == null) {
          await scriptFile!.delete();
        } else {
          await writeStringAtomic(scriptFile!, previousScript);
        }
      }
      rethrow;
    }
    if (renamed != null) _sources[sourceId] = renamed;
    notifyListeners();
  }

  Future<void> _save() async {
    final data = <String, Object?>{};
    for (final entry in _configs.entries) {
      final source = _sources[entry.key];
      if (source == null) continue;
      final secretKeys = source.parameters
          .where((parameter) => parameter.isSecret)
          .map((parameter) => parameter.key)
          .toSet();
      data[entry.key] = {
        'values': {
          for (final value in entry.value.values.entries)
            if (!secretKeys.contains(value.key)) value.key: value.value,
        },
        'lastTestedAt': entry.value.lastTestedAt?.toIso8601String(),
        'lastTestSucceeded': entry.value.lastTestSucceeded,
        'lastTestMessage': entry.value.lastTestMessage,
      };
    }
    await paths.directory('data').create(recursive: true);
    final temp = File(paths.file('data/manifest-sources.json.tmp'));
    await temp.writeAsString(
      const JsonEncoder.withIndent('  ')
          .convert({'version': 2, 'sources': data}),
      flush: true,
    );
    await temp.rename(paths.file('data/manifest-sources.json'));
  }

  bool supportsTest(String sourceId) =>
      RegExp(r'\bfunction\s+test\s*\(').hasMatch(_source(sourceId).script);

  Future<ManifestTestResult> testSource(
    String sourceId, {
    Map<String, String>? values,
    TaskContext? task,
  }) async {
    final source = _source(sourceId);
    final selected = values ?? configFor(sourceId).values;
    final logs = <String>[];
    late ManifestTestResult result;
    try {
      final params = _parameters(source, selected);
      if (!supportsTest(sourceId)) {
        result = const ManifestTestResult(
          success: false,
          message: 'This source does not provide a connection test',
          errorKind: 'not_configured',
        );
      } else {
        final output = await _invoke(
          source,
          'test',
          params,
          selected,
          logs,
          task,
        );
        if (output is! Map) {
          throw const ManifestSourceException(
            'invalid_response',
            'Source test must return an object',
          );
        }
        final ok = output['ok'] == true || output['success'] == true;
        result = ManifestTestResult(
          success: ok,
          message: _redact(
            '${output['message'] ?? output['error'] ?? (ok ? 'Connection succeeded' : 'Connection failed')}',
            selected,
            source,
          ),
          errorKind: output['errorKind'] as String?,
          statusCode: (output['statusCode'] as num?)?.toInt(),
          logs: List.unmodifiable(logs),
        );
      }
    } on TaskCancelled {
      rethrow;
    } catch (error) {
      task?.checkCancelled();
      result = ManifestTestResult(
        success: false,
        message: _redact('$error', selected, source),
        errorKind: error is ManifestSourceException
            ? error.kind
            : 'script_error',
        statusCode: error is ManifestSourceException ? error.statusCode : null,
        logs: List.unmodifiable(logs),
      );
    }
    if (values == null) {
      _configs[sourceId] = ManifestSourceConfig(
        values: selected,
        lastTestedAt: DateTime.now(),
        lastTestSucceeded: result.success,
        lastTestMessage: result.message,
      );
      await _save();
      notifyListeners();
    }
    return result;
  }

  Future<ManifestDownloadResult> downloadContent(
    String sourceId,
    int appId, {
    TaskContext? task,
    Map<String, String>? values,
    Set<ContentCapability>? requestedCapabilities,
    ({int depotId, String manifestId})? manifestRequest,
    List<ManifestPin> manifestPins = const [],
  }) async {
    if (appId <= 0) throw ArgumentError.value(appId, 'appId');
    final source = _source(sourceId);
    final selected = values ?? configFor(sourceId).values;
    final params = _parameters(source, selected)
      ..['appid'] = appId
      ..['requestedCapabilities'] = requestedCapabilities
          ?.map((value) => value.name)
          .toList()
      ..['manifestPins'] = [
        for (final pin in manifestPins)
          {'depotId': pin.depotId, 'manifestId': pin.manifestId},
      ];
    if (manifestRequest != null) {
      params['depotid'] = manifestRequest.depotId;
      params['gid'] = manifestRequest.manifestId;
    }
    final logs = <String>[];
    task?.report('Connecting to ${source.name}');
    try {
      final output = await _invoke(
        source,
        'download',
        params,
        selected,
        logs,
        task,
      );
      task?.checkCancelled();
      if (output is! Map) {
        throw const ManifestSourceException(
          'invalid_response',
          'Source download must return an object',
        );
      }
      if (output['error'] != null) {
        throw ManifestSourceException(
          output['errorKind'] as String? ?? 'unknown',
          _redact('${output['error']}', selected, source),
          statusCode: (output['statusCode'] as num?)?.toInt(),
        );
      }
      final artifacts = <ManifestArtifact>[];
      if (output['filename'] != null || output['content'] != null) {
        artifacts.add(_decodeArtifact(output, logs));
      }
      if (output['artifacts'] != null) {
        if (output['artifacts'] is! List) {
          throw const FormatException('Source artifacts must be a list');
        }
        for (final value in output['artifacts'] as List) {
          if (value is! Map) {
            throw const FormatException('Invalid source artifact');
          }
          artifacts.add(_decodeArtifact(value, logs));
        }
      }
      final pins = <ManifestPin>[];
      if (output['manifestPins'] != null) {
        if (output['manifestPins'] is! List) {
          throw const FormatException('Source manifestPins must be a list');
        }
        for (final value in output['manifestPins'] as List) {
          if (value is! Map ||
              value['depotId'] is! int ||
              (value['depotId'] as int) <= 0 ||
              value['manifestId'] is! String) {
            throw const FormatException('Invalid manifest pin');
          }
          final id = value['manifestId'] as String;
          if (!RegExp(r'^[1-9]\d*$').hasMatch(id) ||
              BigInt.parse(id) > (BigInt.one << 64) - BigInt.one) {
            throw const FormatException('Invalid manifest ID');
          }
          pins.add(
            ManifestPin(
              depotId: value['depotId'] as int,
              manifestId: id,
              sourceId: 'script:$sourceId',
            ),
          );
        }
      }
      final requestCodes = <ManifestRequestCode>[];
      if (output['manifestRequestCodes'] != null) {
        if (output['manifestRequestCodes'] is! List) {
          throw const FormatException(
            'Source manifestRequestCodes must be a list',
          );
        }
        for (final value in output['manifestRequestCodes'] as List) {
          if (value is! Map ||
              value['depotId'] is! int ||
              (value['depotId'] as int) <= 0 ||
              value['manifestId'] is! String ||
              value['requestCode'] is! String) {
            throw const FormatException('Invalid manifest request code');
          }
          final manifestId = value['manifestId'] as String;
          final requestCode = value['requestCode'] as String;
          if (!_isUint64(manifestId) || !_isUint64(requestCode)) {
            throw const FormatException('Invalid manifest request code');
          }
          requestCodes.add(
            ManifestRequestCode(
              depotId: value['depotId'] as int,
              manifestId: manifestId,
              requestCode: requestCode,
              sourceId: 'script:$sourceId',
            ),
          );
        }
      }
      if (artifacts.isEmpty && pins.isEmpty && requestCodes.isEmpty) {
        throw const FormatException('Source returned no content');
      }
      return ManifestDownloadResult(
        artifacts: List.unmodifiable(artifacts),
        manifestPins: List.unmodifiable(pins),
        requestCodes: List.unmodifiable(requestCodes),
        logs: List.unmodifiable(logs),
      );
    } on TaskCancelled {
      rethrow;
    } catch (error) {
      task?.checkCancelled();
      if (error is ManifestSourceException) {
        throw ManifestSourceException(
          error.kind,
          _redact(error.message, selected, source),
          statusCode: error.statusCode,
        );
      }
      throw ManifestSourceException(
        'script_error',
        _redact('$error', selected, source),
      );
    }
  }

  ManifestArtifact _decodeArtifact(
    Map<Object?, Object?> output,
    List<String> logs,
  ) {
    final filename = output['filename'];
    final content = output['content'];
    if (filename is! String ||
        content is! String ||
        content.isEmpty ||
        filename != p.basename(filename) ||
        filename.contains('\\') ||
        filename.contains('/') ||
        RegExp(r'[<>:"|?*\x00-\x1f]').hasMatch(filename) ||
        RegExp(
          r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])(?:\.|$)',
          caseSensitive: false,
        ).hasMatch(filename) ||
        !{
          '.lua',
          '.bin',
          '.manifest',
          '.zip',
          '.7z',
          '.rar',
        }.contains(p.extension(filename).toLowerCase())) {
      throw const ManifestSourceException(
        'invalid_response',
        'Source returned an invalid artifact',
      );
    }
    final encoding = output['encoding'] ?? 'text';
    if (encoding != 'text' && encoding != 'base64') {
      throw const FormatException(
        'Source returned an unknown content encoding',
      );
    }
    final bytes = encoding == 'base64'
        ? base64Decode(content)
        : Uint8List.fromList(utf8.encode(content));
    if (bytes.isEmpty || bytes.length > 128 * 1024 * 1024) {
      throw const FormatException('Source artifact is empty or too large');
    }
    final capability = switch (output['capability']) {
      null => null,
      'lua' => ContentCapability.lua,
      'manifestFiles' => ContentCapability.manifestFiles,
      _ => throw const FormatException('Invalid source artifact capability'),
    };
    return ManifestArtifact(
      filename: filename,
      bytes: bytes,
      capability: capability,
      contentType:
          output['contentType'] as String? ?? 'application/octet-stream',
      logs: List.unmodifiable(logs),
    );
  }

  Future<ManifestArtifact> download(
    String sourceId,
    int appId, {
    TaskContext? task,
    Map<String, String>? values,
  }) async {
    final result = await downloadContent(
      sourceId,
      appId,
      task: task,
      values: values,
    );
    if (result.artifacts.length != 1) {
      throw const FormatException(
        'This operation requires one downloadable file',
      );
    }
    return result.artifacts.single;
  }

  Future<void> removeScript(String sourceId) async {
    final source = _source(sourceId);
    if (source.builtIn) throw StateError('Built-in sources cannot be deleted');
    final file = File(p.join(scriptDirectory.path, '$sourceId.js'));
    await file.delete();
    for (final parameter in source.parameters.where(
      (value) => value.isSecret,
    )) {
      await _secrets.delete('$sourceId.${parameter.key}');
    }
    await _saveSession(sourceId, null);
    _authorizations.remove(sourceId)?.dispose();
    _sources.remove(sourceId);
    _configs.remove(sourceId);
    await _save();
    notifyListeners();
  }

  Future<File> downloadToFile(
    String sourceId,
    int appId, {
    TaskContext? task,
    Map<String, String>? values,
  }) async {
    final artifact = await download(
      sourceId,
      appId,
      task: task,
      values: values,
    );
    final directory = paths.directory(
      'downloads/manifests/${DateTime.now().microsecondsSinceEpoch}-$appId',
    );
    await directory.create(recursive: true);
    task?.checkCancelled();
    final output = File(p.join(directory.path, artifact.filename));
    await output.writeAsBytes(artifact.bytes, flush: true);
    task?.setOutputPath(output.path);
    return output;
  }

  Future<String> downloadScript(String address) async {
    final uri = Uri.tryParse(address.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      throw const FormatException(
        'Content source scripts require an HTTPS URL',
      );
    }
    final response = await ManifestHttpHost(_client).request({
      'method': 'GET',
      'url': uri.toString(),
      'options': {'responseType': 'base64', 'maxBytes': 1024 * 1024},
    });
    return utf8.decode(base64Decode(response['base64'] as String));
  }

  Future<void> importScript(File file) async =>
      importScriptText(await file.readAsString(encoding: utf8));

  Future<void> importScriptText(String script) async {
    final definition = _parseQuery(script);
    if (_sources.containsKey(definition.id)) {
      throw const FormatException('A source with this ID already exists');
    }
    await scriptDirectory.create(recursive: true);
    await File(p.join(scriptDirectory.path, '${definition.id}.js'))
        .writeAsString(script, encoding: utf8, flush: true);
    _sources[definition.id] = definition;
    notifyListeners();
  }

  Future<ManifestSourceDefinition> createFromTemplate(
    String templateAsset, {
    String? name,
  }) async {
    var script = await _loadAsset(templateAsset);
    final template = _parseQuery(script);
    var suffix = DateTime.now().microsecondsSinceEpoch;
    var id = '${template.id}_$suffix';
    while (_sources.containsKey(id)) {
      id = '${template.id}_${++suffix}';
    }
    script = script.replaceFirst(
      RegExp(r'^[ \t]*//[ \t]*@id[ \t]+[^\r\n]+', multiLine: true),
      '// @id $id',
    );
    if (name != null) {
      if (name.trim().isEmpty || name.contains(RegExp(r'[\r\n]'))) {
        throw const FormatException('Invalid content source name');
      }
      script = script.replaceFirst(
        RegExp(r'^[ \t]*//[ \t]*@name[ \t]+[^\r\n]+', multiLine: true),
        '// @name ${name.trim()}',
      );
    }
    final definition = ManifestScriptParser.parse(script);
    await writeStringAtomic(scriptFileFor(id), script);
    _sources[id] = definition;
    notifyListeners();
    return definition;
  }

  String scriptFor(String sourceId) => _source(sourceId).script;

  File scriptFileFor(String sourceId) =>
      File(p.join(scriptDirectory.path, '$sourceId.js'));

  Future<void> saveScript(String sourceId, String script) async {
    final existing = _source(sourceId);
    final definition = _parseQuery(script);
    if (definition.id != sourceId) {
      throw FormatException(
        'Script ID changed from $sourceId to ${definition.id}',
      );
    }
    await scriptDirectory.create(recursive: true);
    await scriptFileFor(sourceId)
        .writeAsString(script, encoding: utf8, flush: true);
    _sources[sourceId] = ManifestSourceDefinition(
      id: definition.id,
      name: definition.name,
      script: definition.script,
      kind: definition.kind,
      description: definition.description,
      homepage: definition.homepage,
      author: definition.author,
      version: definition.version,
      builtIn: existing.builtIn,
      parameters: definition.parameters,
      capabilities: definition.capabilities,
      hasCapabilityDeclaration: definition.hasCapabilityDeclaration,
    );
    notifyListeners();
  }

  Future<void> restoreBuiltInScript(String sourceId) async {
    final source = _source(sourceId);
    if (!source.builtIn) {
      throw StateError('Only built-in sources can be restored');
    }
    final file = scriptFileFor(sourceId);
    if (await file.exists()) await file.delete();
    await initialize();
  }

  Future<Object?> _invoke(
    ManifestSourceDefinition source,
    String function,
    Map<String, Object?> params,
    Map<String, String> values,
    List<String> logs,
    TaskContext? task, {
    Map<String, Object?> input = const {},
  }) async {
    final host = ManifestHttpHost(_client);
    final session = _sessions[source.id] ?? const <String, dynamic>{};
    final revision = _sessionRevisions[source.id] ?? 0;
    Object? output;
    try {
      output = await _runner.invoke(
        script: source.script,
        function: function,
        params: params,
        environment: {
          'session': session,
          'input': input,
          'locale': settings?.language ?? 'en',
          'now': DateTime.now().millisecondsSinceEpoch,
        },
        task: task,
        request: (request) => host.request(request, task: task),
        log: (message) {
          final safe = _redactSession(
            _redactSession(_redact(message, values, source), session),
            input,
          );
          logs.add(safe);
          task?.report(safe);
        },
      );
    } on TaskCancelled {
      rethrow;
    } catch (error) {
      task?.checkCancelled();
      throw ManifestSourceException(
        error is ManifestSourceException ? error.kind : 'script_error',
        _redactSession(
          _redactSession(_redact('$error', values, source), session),
          input,
        ),
        statusCode: error is ManifestSourceException ? error.statusCode : null,
      );
    }
    task?.checkCancelled();
    if ((_sessionRevisions[source.id] ?? 0) != revision) {
      throw const TaskCancelled();
    }
    if (output is Map && output.containsKey('session')) {
      final next = output['session'];
      if (next != null && next is! Map<String, dynamic>) {
        throw const FormatException(
          'Invalid content source authorization state',
        );
      }
      if (jsonEncode(next).length > 64 * 1024) {
        throw const FormatException(
          'Content source authorization state is too large',
        );
      }
      await _saveSession(source.id, next as Map<String, dynamic>?);
      if (_sessionRevisions[source.id] != revision + 1) {
        throw const TaskCancelled();
      }
      output = Map<String, dynamic>.from(output)..remove('session');
      for (final key in ['error', 'message']) {
        if (output[key] is String) {
          output[key] = _redactSession(output[key] as String, next);
        }
      }
      if (function != 'authorization' && function != 'authorize') {
        await _authorizations[source.id]?.refresh();
      }
    }
    if (output is Map) {
      output = Map<String, dynamic>.from(output);
      for (final key in ['error', 'message']) {
        if (output[key] is String) {
          output[key] = _redactSession(
            _redactSession(output[key] as String, session),
            input,
          );
        }
      }
    }
    return output;
  }

  Future<void> _saveSession(String id, Map<String, dynamic>? value) async {
    final revision = (_sessionRevisions[id] ?? 0) + 1;
    _sessionRevisions[id] = revision;
    if (value == null) {
      _sessions.remove(id);
      await _secrets.delete('$id.authorization');
    } else {
      await _secrets.write('$id.authorization', jsonEncode(value));
      if (_sessionRevisions[id] == revision) _sessions[id] = value;
    }
  }

  String _redactSession(String message, Object? value) {
    if (value is String && value.length >= 6) {
      return message
          .replaceAll(value, '[redacted]')
          .replaceAll(Uri.encodeComponent(value), '[redacted]');
    }
    if (value is Map) {
      for (final entry in value.values) {
        message = _redactSession(message, entry);
      }
    } else if (value is List) {
      for (final entry in value) {
        message = _redactSession(message, entry);
      }
    }
    return message;
  }

  Map<String, Object?> _parameters(
    ManifestSourceDefinition source,
    Map<String, String> values,
  ) {
    final result = <String, Object?>{};
    for (final parameter in source.parameters.where(
      (parameter) => !parameter.isAppId,
    )) {
      final value = values[parameter.key] ?? parameter.defaultValue;
      if (parameter.required && value.trim().isEmpty) {
        throw ManifestSourceException(
          parameter.isSecret ? 'missing_key' : 'not_configured',
          'Missing ${parameter.label}',
        );
      }
      result[parameter.key] = switch (parameter.type) {
        ManifestParameterType.number =>
          value.isEmpty
              ? null
              : num.tryParse(value) ??
                    (throw FormatException(
                      'Invalid number: ${parameter.label}',
                    )),
        ManifestParameterType.boolean =>
          value.toLowerCase() == 'true' || value == '1',
        _ => value,
      };
    }
    return result;
  }

  ManifestSourceDefinition _source(String sourceId) =>
      _sources[sourceId] ??
      (throw ArgumentError.value(
        sourceId,
        'sourceId',
        'Unknown manifest source',
      ));

  String _redact(
    String message,
    Map<String, String> values,
    ManifestSourceDefinition source,
  ) {
    for (final parameter in source.parameters.where(
      (parameter) => parameter.isSecret,
    )) {
      final value = values[parameter.key];
      if (value != null && value.isNotEmpty) {
        message = message
            .replaceAll(value, '[redacted]')
            .replaceAll(Uri.encodeComponent(value), '[redacted]');
      }
    }
    return message;
  }

  @override
  void dispose() {
    for (final authorization in _authorizations.values) {
      authorization.dispose();
    }
    if (_ownsClient) _client.close();
    super.dispose();
  }
}

bool _isUint64(String value) {
  if (!RegExp(r'^[1-9]\d*$').hasMatch(value)) return false;
  return BigInt.tryParse(value) != null &&
      BigInt.parse(value) <= (BigInt.one << 64) - BigInt.one;
}
