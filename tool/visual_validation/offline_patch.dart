import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/routes.dart' as appui;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/app/presentation/window_header.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

// Render the production offline-patch workflow with isolated, offline fixtures.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as graphics;

import 'package:fl_steam_lua/app/task_panel.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/library/local_game_picker.dart';
import 'package:fl_steam_lua/features/library/steam_account_picker.dart';
import 'package:fl_steam_lua/features/patching/goldberg_game_info_service.dart';
import 'package:fl_steam_lua/features/patching/goldberg_game_settings.dart';
import 'package:fl_steam_lua/features/patching/goldberg_generation_session.dart';
import 'package:fl_steam_lua/features/patching/goldberg_generation_sheet.dart';
import 'package:fl_steam_lua/features/patching/goldberg_local_context.dart';
import 'package:fl_steam_lua/features/patching/goldberg_settings_page.dart';
import 'package:fl_steam_lua/features/patching/offline_patch_backup.dart';
import 'package:fl_steam_lua/features/patching/offline_patch_config.dart';
import 'package:fl_steam_lua/features/patching/offline_patch_page.dart';
import 'package:fl_steam_lua/features/patching/offline_patch_releases_sheet.dart';
import 'package:fl_steam_lua/features/patching/offline_patch_service.dart';
import 'package:fl_steam_lua/features/patching/patch_ini.dart';
import 'package:fl_steam_lua/features/patching/steamless_options.dart';
import 'package:fl_steam_lua/features/patching/steamless_config_sheet.dart';
import 'package:fl_steam_lua/features/steam_protocol/steam_protocol_service.dart';
import 'package:fl_steam_lua/features/steam_protocol/steam_avatar.dart';
import 'package:flapp_ui/json_editor.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:window_manager/window_manager.dart';

import '../../test/helpers/prism_test_app.dart';

final _captureKey = GlobalKey();
final _navigatorKey = GlobalKey<NavigatorState>();
final _textScale = ValueNotifier<double>(1);
final _assertions = <String, bool>{};
final _captures = <String>[];
final _errors = <String>[];
final _geometry = <String, Object?>{};
final _edgePixels = <String, Object?>{};
final _tasks = TaskCenter();
final _installGate = Completer<void>();
late Directory _output;
late _FixtureService _service;
late _FixtureInfoGenerator _infoGenerator;
late GameEntry _game;
late File _gameUserFile;
late File _gameAchievementsFile;
late File _gameAppIdFile;
late File _rootUserFile;
late File _gameAvatarFile;
late File _fixtureAvatarFile;
late Uint8List _fixtureAvatarBytes;
late File _gameExecutable;
late String _baselineUser;
late String _baselineAchievements;
late String _baselineAppId;
late Object _workspaceRoute;
late SteamLocalAccount _fixtureAccount;
late SteamLocalAccount _otherAccount;
const _initialUserSettings =
    '# Keep the game-specific values and comment.\n'
    '[user::general]\naccount_name=Original player\n'
    'account_steamid=76561197960287930\nlanguage=english\n'
    '[user::saves]\nsaves_folder_name=Fixture saves\n';
const _initialAchievements = '''[
  {
    "name": "FIRST_SESSION",
    "displayName": "首次启动",
    "description": "完成游戏配置",
    "hidden": false,
    "icon": "images/first_session.png",
    "progress": {"value": 3, "max": 10}
  }
]
''';
const _generatedImagePath = 'achievement_images/generated-fixture.png';
const _generatedControllerPath = 'controller/FixtureControls.txt';
const _generatedControls = 'Move=LJOY=joystick_move\nConfirm=A\n';
final _generatedImageBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a1e0AAAAASUVORK5CYII=',
);
final _originalAvatarBytes = Uint8List.fromList(_generatedImageBytes);
var _networkAttempts = 0;
var _processCalls = 0;
var _accountLoads = 0;
var _gameLanguageLoads = 0;

class _OfflineOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    _networkAttempts++;
    throw StateError('Offline-patch fixture must not access the network');
  }
}

class _FixtureInfoGenerator extends GoldbergGameInfoService {
  _FixtureInfoGenerator(
    SettingsStore settings,
    SteamProtocolService steam,
    MockClient client,
  ) : super(settings: settings, steam: steam, client: client);

  final gates = List.generate(2, (_) => Completer<void>());
  final contexts = <TaskContext>[];
  int calls = 0;

  @override
  Future<GoldbergGameInfoResult> generate(
    int appId, {
    String language = 'english',
    GoldbergLocalContext? localContext,
    TaskContext? task,
  }) async {
    final call = calls++;
    _require(
      call < gates.length && appId == _game.appId && language == 'german',
      'generation-$call-receives-the-selected-game-and-unsaved-language',
    );
    _require(
      localContext != null &&
          localContext.gameDirectory == p.dirname(_gameUserFile.parent.path) &&
          localContext.games.length == 1 &&
          localContext.games.single.appId == _game.appId &&
          localContext.games.single.installPath == _game.installPath &&
          localContext.games.single.name == _game.name &&
          localContext.accountName == _fixtureAccount.personaName &&
          localContext.steamId == _fixtureAccount.steamId &&
          localContext.language == 'german',
      'generation-$call-receives-the-selected-nested-directory-and-current-local-context',
    );
    contexts.add(task!);
    task.reportProgress(
      localizationsFor(settings.language).goldbergGenerateSchema,
      .25,
    );
    await gates[call].future;
    task.checkCancelled();
    return GoldbergGameInfoResult(
      files: {
        'configs.user.ini': '[user::general]\naccount_name=Fetched player\nlanguage=english\nip_country=DE\n',
        'supported_languages.txt': 'german\nfrench\n',
        'achievements.json': jsonEncode([
          {
            'name': 'FIRST_SESSION',
            'displayName': 'Fetched title',
            'description': 'Fetched description',
            'hidden': true,
          },
          {
            'name': 'GENERATED_FIXTURE',
            'displayName': '生成的成就定义',
            'description': '来自隔离生成样本',
            'hidden': false,
            'icon': _generatedImagePath,
          },
        ]),
        _generatedControllerPath: _generatedControls,
      },
      assets: {_generatedImagePath: Uint8List.fromList(_generatedImageBytes)},
      parts: const [
        GoldbergInfoPart(
          GoldbergInfoKind.application,
          GoldbergInfoStatus.complete,
          2,
        ),
        GoldbergInfoPart(
          GoldbergInfoKind.dlc,
          GoldbergInfoStatus.unavailable,
          0,
          issue: GoldbergInfoIssue.sourceUnavailable,
        ),
        GoldbergInfoPart(
          GoldbergInfoKind.localConfiguration,
          GoldbergInfoStatus.complete,
          1,
        ),
        GoldbergInfoPart(
          GoldbergInfoKind.interfaces,
          GoldbergInfoStatus.empty,
          0,
        ),
        GoldbergInfoPart(
          GoldbergInfoKind.achievements,
          GoldbergInfoStatus.complete,
          1,
        ),
        GoldbergInfoPart(
          GoldbergInfoKind.statistics,
          GoldbergInfoStatus.unavailable,
          0,
          issue: GoldbergInfoIssue.sourceUnavailable,
        ),
        GoldbergInfoPart(
          GoldbergInfoKind.inventory,
          GoldbergInfoStatus.empty,
          0,
        ),
        GoldbergInfoPart(
          GoldbergInfoKind.controllers,
          GoldbergInfoStatus.complete,
          1,
        ),
        GoldbergInfoPart(
          GoldbergInfoKind.images,
          GoldbergInfoStatus.partial,
          1,
          issue: GoldbergInfoIssue.sourceUnavailable,
        ),
      ],
    );
  }
}

class _FixtureService extends OfflinePatchService {
  _FixtureService(AppPaths paths, SettingsStore settings)
    : super(
        paths: paths,
        settings: settings,
        client: MockClient((_) async {
          _networkAttempts++;
          throw StateError('Fixture does not download remote data');
        }),
        processRunner:
            (
              executable,
              arguments, {
              required workingDirectory,
              required environment,
              required onLog,
              task,
            }) async {
              _processCalls++;
              throw StateError('Visual fixtures must not launch tools');
            },
      );

  final installations = <OfflinePatchTool, OfflinePatchInstallation>{};
  OfflineGameInstallation? gameInstallation;
  final requestedPages = <(OfflinePatchTool, int)>[];
  final installedVersions = <(OfflinePatchTool, String)>[];
  int deployments = 0;
  int unpacks = 0;
  int restores = 0;

  @override
  Future<OfflinePatchInstallation?> inspect({
    OfflinePatchTool tool = OfflinePatchTool.goldberg,
  }) async => installations[tool];

  @override
  Future<OfflinePatchReleasePage> releases({
    int page = 1,
    OfflinePatchTool tool = OfflinePatchTool.goldberg,
  }) async {
    requestedPages.add((tool, page));
    final goldberg = tool == OfflinePatchTool.goldberg;
    final versions = goldberg
        ? ['release-2026_09_27', 'release-2026_09_20']
        : ['v3.1.0.5', 'v3.1.0.4'];
    final assetName = goldberg
        ? 'emu-win-release-vs22.7z'
        : 'Steamless.v3.1.0.5.zip';
    return OfflinePatchReleasePage(
      releases: [
        for (final version in versions)
          OfflinePatchRelease(
            version: version,
            name: 'Version $version',
            notes: 'Offline fixture release notes.',
            publishedAt: DateTime.utc(2026, 9, 27),
            assets: [
              OfflinePatchAsset(
                name: assetName,
                tool: tool,
                url: Uri.https('example.invalid', '/$version/$assetName'),
                size: 14050918,
              ),
            ],
          ),
      ],
      hasMore: false,
    );
  }

  @override
  Future<void> install(
    OfflinePatchRelease release,
    OfflinePatchAsset asset, {
    OfflinePatchTool tool = OfflinePatchTool.goldberg,
    TaskContext? task,
  }) async {
    task?.reportProgress(asset.name, .5);
    if (tool == OfflinePatchTool.goldberg) await _installGate.future;
    final root = toolDirectory(tool);
    await Directory(root).create(recursive: true);
    installedVersions.add((tool, release.version));
    installations[tool] = OfflinePatchInstallation(
      version: release.version,
      executable: tool == OfflinePatchTool.steamless
          ? p.join(root, 'Steamless.CLI.exe')
          : null,
      root: root,
    );
    task?.log('Fixture release installed: ${release.version}');
  }

  @override
  Future<OfflineGameInstallation?> inspectGame(String directory) async =>
      gameInstallation;

  @override
  Future<String?> detectExecutable(String directory) async =>
      _gameExecutable.path;

  @override
  Future<List<String>> gameExecutables(String directory) async => [
    _gameExecutable.path,
  ];

  @override
  Future<bool> hasBackup(String directory) =>
      OfflinePatchBackupStore(directory).hasBackup();

  @override
  Future<void> unpack(
    String directory,
    String executable, {
    SteamlessOptions options = const SteamlessOptions(),
    TaskContext? task,
  }) async {
    _require(
      directory == _game.installPath && executable == _gameExecutable.path,
      'manual-unpack-receives-the-selected-game-executable',
    );
    _require(
      gameInstallation == null && deployments == 0,
      'manual-unpack-is-available-before-goldberg-deployment',
    );
    _geometry['manual-unpack-options'] = options.toJson();
    unpacks++;
    await OfflinePatchBackupStore(directory).transaction((transaction) async {
      await transaction.writeBytes(executable, _peBytes('unpacked fixture'));
      transaction.updateMetadata({'executable': executable});
    }, task: task);
    task?.log('Fixture executable unpacked');
  }

  @override
  Future<void> deploy(
    String directory,
    OfflinePatchConfig config, {
    required String appId,
    String? executable,
    TaskContext? task,
  }) async {
    _require(
      directory == _game.installPath &&
          appId == '${_game.appId}' &&
          executable == _gameExecutable.path,
      'deployment-receives-the-automatically-filled-target',
    );
    _require(
      config.accountName == _fixtureAccount.personaName &&
          config.steamId == _fixtureAccount.steamId &&
          config.language == 'french',
      'deployment-receives-the-most-recent-account-and-game-language',
    );
    _require(
      config.build == OfflinePatchBuild.regular && unpacks == 1,
      'deployment-does-not-implicitly-call-the-independent-unpacker',
    );
    deployments++;
    final locations = [_gameUserFile.parent.path, _rootUserFile.parent.path];
    await OfflinePatchBackupStore(directory).transaction((transaction) async {
      // Fixtures provide the deployment result; the production editor still
      // loads and saves these real files through GoldbergGameSettingsService.
      final user = updatePatchIniEntries(_initialUserSettings, [
        PatchIniEntry(
          section: 'user::general',
          key: 'account_name',
          value: config.accountName,
        ),
        PatchIniEntry(
          section: 'user::general',
          key: 'account_steamid',
          value: config.steamId,
        ),
        PatchIniEntry(
          section: 'user::general',
          key: 'language',
          value: config.language,
        ),
      ]);
      await transaction.writeBytes(_gameUserFile.path, utf8.encode(user));
      await transaction.writeBytes(
        _gameAppIdFile.path,
        utf8.encode('$appId\n'),
      );
      await transaction.writeBytes(
        p.join(_gameUserFile.parent.path, 'configs.main.ini'),
        utf8.encode(
          '[main::general]\nnew_app_ticket=1\n[main::connectivity]\ndisable_networking=1\n',
        ),
      );
      await transaction.writeBytes(
        p.join(directory, 'bin', 'steam_api64.dll'),
        _peBytes('Goldberg fixture'),
      );
      transaction.updateMetadata({'executable': executable});
    }, task: task);
    gameInstallation = OfflineGameInstallation(
      build: config.build,
      version: installations[OfflinePatchTool.goldberg]!.version,
      settingsLocations: locations,
      executable: executable,
    );
    _baselineUser = await _gameUserFile.readAsString(encoding: utf8);
    _baselineAchievements = await _gameAchievementsFile.readAsString(
      encoding: utf8,
    );
    _baselineAppId = await _gameAppIdFile.readAsString(encoding: utf8);
    task?.log('Fixture Goldberg deployment completed');
  }

  @override
  Future<void> restore(String directory, {TaskContext? task}) async {
    restores++;
    await OfflinePatchBackupStore(directory).restore(task: task);
    gameInstallation = null;
    task?.log('Fixture managed files restored');
  }
}

Uint8List _peBytes(String marker) {
  final bytes = Uint8List(512 + marker.length);
  final data = ByteData.sublistView(bytes);
  data.setUint16(0, 0x5a4d, Endian.little);
  data.setUint32(0x3c, 0x80, Endian.little);
  data.setUint32(0x80, 0x4550, Endian.little);
  data.setUint16(0x84, 0x8664, Endian.little);
  bytes.setRange(512, bytes.length, latin1.encode(marker));
  return bytes;
}

Future<Uint8List> _avatarPng(Color background) async {
  final recorder = graphics.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawColor(background, BlendMode.src);
  final paint = Paint()..color = const Color(0xfff5eadb);
  canvas.drawCircle(const Offset(32, 24), 12, paint);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(11, 40, 42, 35),
      const Radius.circular(20),
    ),
    paint,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(64, 64);
  try {
    final bytes = (await image.toByteData(
      format: graphics.ImageByteFormat.png,
    ))!;
    return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
  } finally {
    image.dispose();
    picture.dispose();
  }
}

List<Element> _elements([Element? root]) {
  final result = <Element>[];
  void visit(Element element) {
    result.add(element);
    element.visitChildren(visit);
  }

  visit(root ?? _captureKey.currentContext! as Element);
  return result;
}

Element _keyed(String key) =>
    _elements().lastWhere((element) => element.widget.key == ValueKey(key));

Element _ofType<T extends Widget>() =>
    _elements().lastWhere((element) => element.widget is T);

void _require(bool value, String name) {
  _assertions[name] = value;
  if (!value) throw StateError(name);
}

Future<void> _settle([int milliseconds = 450]) async {
  await Future<void>.delayed(Duration(milliseconds: milliseconds));
  WidgetsBinding.instance.scheduleFrame();
  await WidgetsBinding.instance.endOfFrame;
}

class _CapturedPixels {
  const _CapturedPixels(this.bytes, this.width, this.origin);

  final ByteData bytes;
  final int width;
  final Offset origin;

  List<double> rgb(Offset point) {
    final x = ((point.dx - origin.dx) * 1.25).floor();
    final y = ((point.dy - origin.dy) * 1.25).floor();
    final offset = (y * width + x) * 4;
    return [
      for (var channel = 0; channel < 3; channel++)
        bytes.getUint8(offset + channel).toDouble(),
    ];
  }
}

Future<void> _capture(
  String name, {
  void Function(_CapturedPixels pixels)? inspect,
}) async {
  final boundary =
      _captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 1.25);
  try {
    final bytes = await image.toByteData(format: graphics.ImageByteFormat.png);
    await File(p.join(_output.path, '$name.png')).writeAsBytes(
      bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    );
    _captures.add('$name.png');
    if (inspect != null) {
      final raw = await image.toByteData(
        format: graphics.ImageByteFormat.rawRgba,
      );
      inspect(
        _CapturedPixels(raw!, image.width, boundary.localToGlobal(Offset.zero)),
      );
    }
  } finally {
    image.dispose();
  }
}

Rect _rect(Element element) {
  final box = element.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

bool _contains(Rect outer, Rect inner) =>
    inner.left >= outer.left - .5 &&
    inner.top >= outer.top - .5 &&
    inner.right <= outer.right + .5 &&
    inner.bottom <= outer.bottom + .5;

void _press(String key) {
  final widget = _keyed(key).widget;
  switch (widget) {
    case IconButton():
      widget.onPressed!();
    case ui.TonalButton():
      widget.onPressed!();
    case ui.Card():
      widget.onPressed!();
    case ui.DecorationListItem():
      widget.onPressed!();
    case ui.TonalChip():
      widget.onPressed!();
    case flapp.SideSheetHeaderButton():
      widget.onPressed!();
    case SteamAccountSelectorButton():
      _elements(_keyed(key))
          .map((element) => element.widget)
          .whereType<flapp.DashboardIconButton>()
          .single
          .onPressed!();
    default:
      throw StateError('No typed callback for $key');
  }
}

Future<void> _closeRoute(Element element) async {
  Navigator.of(element).pop();
  await _settle();
}

Future<void> _checkJsonEntryCaret() async {
  _press('json-add:');
  await _settle();
  final field = _keyed('json-field-value:string');
  final editableElement = _elements(
    field,
  ).singleWhere((element) => element.widget is EditableText) as StatefulElement;
  final editable = editableElement.widget as EditableText;
  editable.focusNode.requestFocus();
  await _settle(50);
  final render = (editableElement.state as EditableTextState).renderEditable;
  final row = _elements(_keyed('json-entry-form'))
      .lastWhere((element) => element.widget is flapp.FormRow);
  final label = _elements(row)
      .singleWhere((element) => element.widget is ui.TooltipLabel);
  final caret = render.getLocalRectForCaret(const TextPosition(offset: 0));
  final caretCenter = render.localToGlobal(caret.center);
  _geometry['json-empty-value-caret'] = {
    'caretCenterY': caretCenter.dy,
    'labelCenterY': _rect(label).center.dy,
    'fieldHeight': render.size.height,
    'lineHeight': render.preferredLineHeight,
  };
  _require(
    (caretCenter.dy - _rect(label).center.dy).abs() < 2 &&
        (render.size.height - render.preferredLineHeight).abs() < 1,
    'json-empty-value-caret-aligns-with-its-row-label',
  );
  await _capture('30-json-empty-value-caret-1280');

  const multiline = '第一行\n第二行\n第三行';
  editable.controller.value = TextEditingValue(
    text: multiline,
    selection: TextSelection.collapsed(offset: multiline.length),
  );
  await _settle(50);
  _require(
    (render.size.height - render.preferredLineHeight * 3).abs() < 1,
    'json-value-field-grows-to-its-three-text-lines',
  );
  await _capture('31-json-multiline-value-caret-1280');
  await _closeRoute(field);
}

Future<void> _reveal(
  String key,
  Element root, {
  Axis axis = Axis.vertical,
}) async {
  final scroll = _elements(root)
      .whereType<StatefulElement>()
      .map((element) => element.state)
      .whereType<ScrollableState>()
      .where((state) => state.position.axis == axis)
      .first;
  for (var index = 0; index < 25; index++) {
    final targets = _elements(root)
        .where((element) => element.widget.key == ValueKey(key));
    if (targets.isNotEmpty) {
      await Scrollable.ensureVisible(targets.last, alignment: .35);
      await _settle(100);
      return;
    }
    // A lazy list can have recycled a target before its current offset.
    final position = scroll.position;
    position.jumpTo(
      index == 0
          ? position.minScrollExtent
          : (position.pixels + 240).clamp(
              position.minScrollExtent,
              position.maxScrollExtent,
            ),
    );
    await _settle(40);
  }
  throw StateError('Could not reveal $key');
}

void _checkInstallField(String key, String assertion) {
  final page = _rect(_ofType<OfflinePatchPage>());
  final fieldRect = _rect(_keyed(key));
  _require(_contains(page, fieldRect), assertion);
  _require(
    fieldRect.top >= page.top + ui.pageToolbarHeight,
    '$assertion-clears-page-header',
  );
  _geometry[assertion] = [
    fieldRect.left,
    fieldRect.top,
    fieldRect.width,
    fieldRect.height,
  ];
}

void _checkGameHeader(String state) {
  final page = _rect(_ofType<GoldbergGameSettingsPage>());
  final header = Rect.fromLTWH(
    page.left,
    page.top,
    page.width,
    ui.pageToolbarHeight,
  );
  final cancel = _rect(_keyed('goldberg-manager-close'));
  final save = _rect(_keyed('goldberg-manager-save'));
  _require(
    _contains(header, cancel) && _contains(header, save),
    '$state-save-and-cancel-in-app-bar',
  );
  _require(cancel.right <= save.left, '$state-cancel-before-save');
  _require(
    _contains(header, _rect(_keyed('offline-restore-toolbar'))) &&
        _contains(header, _rect(_keyed('offline-utilities-button'))),
    '$state-restore-and-tools-remain-in-app-bar',
  );
  _require(
    _rect(_keyed('goldberg-file-selector')).top >=
        page.top + flapp.pageContentTopInset,
    '$state-editor-clears-app-bar',
  );
  _checkGameFileNameVisible((_gameFileName().widget as Text).data!, state);
  final editorFade = _keyed('goldberg-editor-fade').widget as flapp.FadeEdge;
  _require(
    editorFade.side == flapp.FadeEdgeSide.both && editorFade.extent == 16,
    '$state-editor-fades-both-scroll-edges',
  );
  final navigationFades = _elements(_ofType<GoldbergGameSettingsPage>())
      .where(
        (element) =>
            element.widget.key == const ValueKey('goldberg-navigation-fade'),
      )
      .map((element) => element.widget as flapp.FadeEdge);
  for (final fade in navigationFades) {
    _require(
      fade.side == flapp.FadeEdgeSide.both && fade.extent == 16,
      '$state-navigation-fades-both-scroll-edges',
    );
  }
  final editor = _rect(_keyed('goldberg-editor-fade'));
  final fileBar = _rect(_keyed('goldberg-file-selector'));
  final modes = _elements(_ofType<GoldbergGameSettingsPage>())
      .singleWhere((element) => element.widget is ui.SegmentedControl<bool>);
  _geometry['$state-editor-edges'] = {
    'fileToolbar': [fileBar.left, fileBar.top, fileBar.right, fileBar.bottom],
    'editor': [editor.left, editor.top, editor.right, editor.bottom],
    'modesRight': _rect(modes).right,
  };
  _require(
    (fileBar.left - editor.left).abs() < .5 &&
        (_rect(modes).right - editor.right).abs() < .5,
    '$state-file-toolbar-and-body-share-horizontal-edges',
  );
  if (navigationFades.isNotEmpty) {
    final navigation = _rect(_keyed('goldberg-navigation-fade'));
    _require(
      (navigation.left - page.left - 16).abs() < .5 &&
          (editor.right - page.right + 16).abs() < .5,
      '$state-two-panes-retain-the-same-page-inset',
    );
    final navScroll =
        _keyed('goldberg-navigation-scroll').widget as SingleChildScrollView;
    final navPadding = navScroll.padding!.resolve(TextDirection.ltr);
    _require(
      navPadding.top == 16 && navPadding.bottom == 16,
      '$state-navigation-clears-both-fades-with-16px-padding',
    );
  }
  final editorLists = _elements(_keyed('goldberg-editor-fade'))
      .map((element) => element.widget)
      .whereType<ListView>();
  if (editorLists.isNotEmpty) {
    final padding = editorLists.first.padding!.resolve(TextDirection.ltr);
    _require(
      padding.top == 16 && padding.bottom == 16,
      '$state-editor-list-clears-both-fades-with-16px-padding',
    );
  }
}

Element _rowCard(String key) =>
    _elements(_keyed(key)).singleWhere((element) => element.widget is ui.Card);

BorderRadius _cardCorners(Element card, String name) {
  final shape = (card.widget as ui.Card).shape;
  _require(shape is RoundedSuperellipseBorder, '$name-uses-common-card-shape');
  final corners = (shape! as RoundedSuperellipseBorder).borderRadius.resolve(
    TextDirection.ltr,
  );
  final surface = _elements(card)
      .map((element) => element.widget)
      .whereType<ui.PressSurface>()
      .first;
  final paintedShape = surface.shape;
  _require(
    paintedShape is RoundedSuperellipseBorder &&
        paintedShape.borderRadius.resolve(TextDirection.ltr) == corners,
    '$name-button-paints-the-common-card-shape',
  );
  return corners;
}

void _checkCardGroup(List<Element> cards, String name) {
  final evidence = <Object?>[];
  final first = _rect(cards.first);
  Rect? previous;
  for (final (index, card) in cards.indexed) {
    final corners = _cardCorners(card, '$name-$index');
    final top = index == 0 ? ui.AppCorner.listGroup : 0.0;
    final bottom = index == cards.length - 1 ? ui.AppCorner.listGroup : 0.0;
    _require(
      corners.topLeft == Radius.circular(top) &&
          corners.topRight == Radius.circular(top) &&
          corners.bottomLeft == Radius.circular(bottom) &&
          corners.bottomRight == Radius.circular(bottom),
      '$name-$index-has-the-expected-four-corners',
    );
    final bounds = _rect(card);
    _require(
      (bounds.left - first.left).abs() < .5 &&
          (bounds.right - first.right).abs() < .5 &&
          (previous == null || (previous.bottom - bounds.top).abs() < .5),
      '$name-$index-joins-the-same-group-without-a-gap',
    );
    evidence.add({
      'rect': [bounds.left, bounds.top, bounds.width, bounds.height],
      'corners': [
        corners.topLeft.x,
        corners.topRight.x,
        corners.bottomLeft.x,
        corners.bottomRight.x,
      ],
    });
    previous = bounds;
  }
  _geometry[name] = evidence;
}

ScrollableState _fadeScroll(String key) =>
    _elements(_keyed(key))
        .whereType<StatefulElement>()
        .map((element) => element.state)
        .whereType<ScrollableState>()
        .first;

Future<void> _checkUserGroups() async {
  _fadeScroll('goldberg-navigation-fade').position.jumpTo(0);
  _fadeScroll('goldberg-editor-fade').position.jumpTo(0);
  await _settle(80);
  _checkSidebarSelection('user');
  _checkCardGroup([_rowCard('goldberg-add-ini-entry')], 'ini-add-group');
  _checkCardGroup([
    for (final key in [
      'account_name',
      'account_steamid',
      'language',
      'ip_country',
      'ticket',
      'alt_steamid',
      'alt_steamid_count',
    ])
      _rowCard('goldberg-field-user::general\u0000$key'),
  ], 'user-general-group');
  final accountHelp = _elements(
    _keyed('goldberg-field-user::general\u0000account_name'),
  ).map((element) => element.widget).whereType<ui.Tooltip>();
  _require(
    accountHelp.any((info) => info.message.contains('account_name')),
    'user-field-explanation-is-available-from-the-compact-info-target',
  );
  final firstNavigationSurface = _rect(
    _elements(_keyed('goldberg-category-main'))
        .firstWhere((element) => element.widget is ui.PressRegion),
  );
  final fileToolbar = _rect(_keyed('goldberg-file-selector'));
  _geometry['wide-initial-top-alignment'] = {
    'navigationSurface': firstNavigationSurface.top,
    'fileToolbar': fileToolbar.top,
    'navigationScroll': _fadeScroll('goldberg-navigation-fade').position.pixels,
  };
  _require(
    (firstNavigationSurface.top - fileToolbar.top).abs() < .5,
    'wide-navigation-first-surface-aligns-with-file-toolbar-top',
  );
  _require(
    (_rect(_rowCard('goldberg-add-ini-entry')).left -
                _rect(_keyed('goldberg-file-selector')).left)
            .abs() <
        .5,
    'wide-add-group-aligns-with-file-toolbar-left',
  );
}

Element? _gameSidebar() => _elements(_ofType<GoldbergGameSettingsPage>())
    .where(
      (element) =>
          element.widget
              is flapp.SidebarNavigationList<GoldbergSettingsCategory>,
    )
    .firstOrNull;

void _checkSidebarSelection(String name) {
  final sidebar = _gameSidebar()!;
  final navigation =
      sidebar.widget as flapp.SidebarNavigationList<GoldbergSettingsCategory>;
  _require(navigation.value?.name == name, 'shared-sidebar-selects-$name');
  final selectedRows = _elements(sidebar)
      .map((element) => element.widget)
      .whereType<Semantics>()
      .where((widget) => widget.properties.selected == true);
  _require(
    selectedRows.length == 1,
    'shared-sidebar-$name-has-one-selected-row',
  );
  final selected = _keyed('goldberg-category-$name');
  final scheme = Theme.of(selected).colorScheme;
  final surfaces = _elements(selected)
      .map((element) => element.widget)
      .whereType<ui.PressRegion>();
  _require(
    surfaces.any(
      (surface) => surface.fill == scheme.onSurface.withValues(alpha: .08),
    ),
    'shared-sidebar-$name-uses-the-app-selected-gray-surface',
  );
  _require(
    !_elements(sidebar).any(
      (element) => element.widget.key.toString().contains('goldberg-file-'),
    ),
    'shared-sidebar-contains-categories-without-file-children',
  );
  final indicator = _rect(_keyed('sidebar-navigation-indicator'));
  _require(
    (indicator.height - 16).abs() < .5 &&
        (indicator.center.dy - _rect(selected).center.dy).abs() < .5,
    'shared-sidebar-$name-indicator-settles-at-the-selected-row',
  );
  _geometry['sidebar-$name-selection'] = {
    'indicator': [
      indicator.left,
      indicator.top,
      indicator.width,
      indicator.height,
    ],
    'selectedRow': [_rect(selected).top, _rect(selected).height],
  };
}

Element _popupItemRow(Element menu, String label) =>
    _elements(menu).singleWhere(
      (element) =>
          element.widget is ui.PressRegion &&
          (element.widget as ui.PressRegion).onTap != null &&
          _elements(element).any(
            (child) =>
                child.widget is ui.EmojiText &&
                (child.widget as ui.EmojiText).text == label,
          ),
    );

Future<void> _positionFadeForSampling(String key) async {
  final fade = _rect(_keyed(key));
  final scroll = _fadeScroll(key).position;
  final cards =
      _elements(_keyed(key))
          .where((element) => element.widget is ui.Card)
          .map(
            (element) => (
              bounds: _rect(element),
              corners:
                  ((element.widget as ui.Card).shape!
                          as RoundedSuperellipseBorder)
                      .borderRadius
                      .resolve(TextDirection.ltr),
            ),
          )
          .where((card) => card.bounds.top.isFinite)
          .toList()
        ..sort((a, b) => a.bounds.top.compareTo(b.bounds.top));
  final surfaces = <({Rect bounds, BorderRadius corners})>[];
  for (final card in cards) {
    if (surfaces.isNotEmpty) {
      final previous = surfaces.last;
      final joined =
          (previous.bounds.left - card.bounds.left).abs() < .5 &&
          (previous.bounds.right - card.bounds.right).abs() < .5 &&
          (previous.bounds.bottom - card.bounds.top).abs() < .5 &&
          previous.corners.bottomLeft == Radius.zero &&
          previous.corners.bottomRight == Radius.zero &&
          card.corners.topLeft == Radius.zero &&
          card.corners.topRight == Radius.zero;
      if (joined) {
        surfaces[surfaces.length - 1] = (
          bounds: previous.bounds.expandToInclude(card.bounds),
          corners: BorderRadius.only(
            topLeft: previous.corners.topLeft,
            topRight: previous.corners.topRight,
            bottomLeft: card.corners.bottomLeft,
            bottomRight: card.corners.bottomRight,
          ),
        );
        continue;
      }
    }
    surfaces.add(card);
  }
  final x = fade.left + 4;
  bool covered(double top, double bottom, double offset) => surfaces.any((
    surface,
  ) {
    final shifted = surface.bounds.shift(Offset(0, scroll.pixels - offset));
    // At x=4, stay below/above the whole rounded corner. Internal square
    // row seams are continuous paint at this x; their separators start at 16.
    final topClearance = surface.corners.topLeft.y + 2;
    final bottomClearance = surface.corners.bottomLeft.y + 2;
    return x > shifted.left + 2 &&
        x < shifted.right - 2 &&
        top > shifted.top + topClearance &&
        bottom < shifted.bottom - bottomClearance;
  });
  double? target;
  for (var offset = 32.0; offset < scroll.maxScrollExtent - 16; offset += 4) {
    if (covered(fade.top + .5, fade.top + 23, offset) &&
        covered(fade.bottom - 23, fade.bottom - .5, offset)) {
      target = offset;
      break;
    }
  }
  Map<String, Object?> describe(
    ({Rect bounds, BorderRadius corners}) surface,
  ) => {
    'rect': [
      surface.bounds.left,
      surface.bounds.top,
      surface.bounds.width,
      surface.bounds.height,
    ],
    'corners': [
      surface.corners.topLeft.y,
      surface.corners.topRight.y,
      surface.corners.bottomLeft.y,
      surface.corners.bottomRight.y,
    ],
  };
  _geometry['$key-sampling'] = {
    'fade': [fade.left, fade.top, fade.width, fade.height],
    'sampleX': x,
    'scroll': {
      'initialOffset': scroll.pixels,
      'minimum': scroll.minScrollExtent,
      'maximum': scroll.maxScrollExtent,
      'viewport': scroll.viewportDimension,
      'target': target,
    },
    'cards': cards.map(describe).toList(),
    'surfaces': surfaces.map(describe).toList(),
  };
  _require(
    target != null,
    '$key-has-a-fixed-scroll-sample-through-card-surfaces',
  );
  scroll.jumpTo(target!);
  await _settle(100);
  _geometry['$key-scroll'] = {
    'offset': scroll.pixels,
    'maximum': scroll.maxScrollExtent,
    'viewport': scroll.viewportDimension,
  };
  _require(
    scroll.extentBefore > 0 && scroll.extentAfter > 0,
    '$key-screenshot-samples-the-middle-of-scrollable-content',
  );
}

void _checkFadePixels(_CapturedPixels pixels, String key) {
  final fade = _rect(_keyed(key));
  final evidence = <String, Object?>{};
  double distance(List<double> a, List<double> b) => math.sqrt(
    List.generate(
      3,
      (index) => math.pow(a[index] - b[index], 2),
    ).reduce((a, b) => a + b).toDouble(),
  );
  for (final top in [true, false]) {
    final edge = top ? 'top' : 'bottom';
    double y(double depth) => top ? fade.top + depth : fade.bottom - depth;
    final background = pixels.rgb(Offset(fade.left - 3, y(22)));
    final depths = [.5, 4.0, 8.0, 12.0, 16.0, 22.0];
    final samples = [
      for (final depth in depths) pixels.rgb(Offset(fade.left + 4, y(depth))),
    ];
    final differences = [
      for (final sample in samples) distance(sample, background),
    ];
    final surface = differences.last;
    evidence[edge] = {
      'background': background,
      'depths': depths,
      'rgbaRgb': samples,
      'distanceFromBackground': differences,
    };
    _edgePixels[key] = evidence;
    _require(
      surface > 5,
      '$key-$edge-interior-pixel-is-a-visible-card-surface',
    );
    _require(
      differences.first < surface * .25 + 2 &&
          differences[2] > surface * .15 &&
          differences[2] < surface * .85 + 2 &&
          differences[4] > surface * .7,
      '$key-$edge-pixels-fade-from-background-through-midpoint-to-surface',
    );
    _require(
      List.generate(
        differences.length - 1,
        (index) => differences[index] <= differences[index + 1] + 3,
      ).every((value) => value),
      '$key-$edge-pixels-form-a-continuous-gradient',
    );
  }
}

void _checkRawSurfaceCorners(_CapturedPixels pixels, String state) {
  final surface = _keyed('goldberg-raw-surface');
  final clip = surface.widget as ClipRSuperellipse;
  final corners = clip.borderRadius.resolve(Directionality.of(surface));
  final bounds = _rect(surface);
  final fadeBounds = _rect(_keyed('goldberg-editor-fade'));
  final fade = _keyed('goldberg-editor-fade').widget as flapp.FadeEdge;
  final path = ui.AppShape.xl.getOuterPath(bounds);
  final geometry = <String, Object?>{
    'surface': [bounds.left, bounds.top, bounds.width, bounds.height],
    'corners': [
      corners.topLeft.x,
      corners.topRight.x,
      corners.bottomLeft.x,
      corners.bottomRight.x,
    ],
    'clipBehavior': clip.clipBehavior.name,
    'fade': {
      'rect': [
        fadeBounds.left,
        fadeBounds.top,
        fadeBounds.width,
        fadeBounds.height,
      ],
      'extent': fade.extent,
      'side': fade.side.name,
    },
    'pixelRatio': 1.25,
  };
  _geometry['$state-raw-surface-corners'] = geometry;
  _require(
    clip.borderRadius == ui.AppRadius.xl && clip.clipBehavior != Clip.none,
    '$state-raw-surface-uses-the-shared-xl-superellipse-clip',
  );
  _require(
    (bounds.left - fadeBounds.left).abs() < .5 &&
        (bounds.top - fadeBounds.top).abs() < .5 &&
        (bounds.right - fadeBounds.right).abs() < .5 &&
        (bounds.bottom - fadeBounds.bottom).abs() < .5 &&
        fade.side == flapp.FadeEdgeSide.both &&
        fade.extent == 16,
    '$state-raw-clip-and-fade-retain-the-same-surface-bounds',
  );

  // rgb() reads a physical pixel by flooring. Select and record that pixel's
  // center, then keep its whole footprint clear of the superellipse edge.
  Offset pixelCenter(Offset point) => Offset(
    pixels.origin.dx +
        (((point.dx - pixels.origin.dx) * 1.25).floor() + .5) / 1.25,
    pixels.origin.dy +
        (((point.dy - pixels.origin.dy) * 1.25).floor() + .5) / 1.25,
  );
  List<Offset> pixelFootprint(Offset point) => [
    for (final x in [-.4, .4])
      for (final y in [-.4, .4]) point + Offset(x, y),
  ];
  List<double> position(Offset point) => [point.dx, point.dy];
  double distance(List<double> a, List<double> b) => math.sqrt(
    List.generate(
      3,
      (index) => math.pow(a[index] - b[index], 2),
    ).reduce((a, b) => a + b).toDouble(),
  );

  final cornerGeometry = <String, Object?>{};
  final cornerPixels = <String, Object?>{};
  geometry['samples'] = cornerGeometry;
  _edgePixels['$state-raw-surface-corners'] = cornerPixels;
  for (final top in [true, false]) {
    for (final left in [true, false]) {
      final corner = '${top ? 'top' : 'bottom'}-${left ? 'left' : 'right'}';
      final candidates = <Object?>[];
      ({Offset outside, Offset inside, Offset background, double depth})?
      sample;
      for (final depth in [8.0, 7.2, 6.4]) {
        for (final inset in [.4, .8, 1.2, 1.6, 2.4, 3.2]) {
          final outside = pixelCenter(
            Offset(
              left ? bounds.left + inset : bounds.right - inset,
              top ? bounds.top + depth : bounds.bottom - depth,
            ),
          );
          final footprint = pixelFootprint(outside);
          final entirelyOutside =
              footprint.every(bounds.inflate(.001).contains) &&
              footprint.every((point) => !path.contains(point));
          candidates.add({
            'point': position(outside),
            'wholePixelOutsidePath': entirelyOutside,
          });
          if (!entirelyOutside) continue;
          final inside = pixelCenter(
            Offset(
              left
                  ? bounds.left + ui.AppCorner.xl + 4
                  : bounds.right - ui.AppCorner.xl - 4,
              outside.dy,
            ),
          );
          if (!pixelFootprint(inside).every(path.contains)) continue;
          sample = (
            outside: outside,
            inside: inside,
            background: pixelCenter(
              Offset(left ? bounds.left - 3 : bounds.right + 3, outside.dy),
            ),
            depth: top ? outside.dy - bounds.top : bounds.bottom - outside.dy,
          );
          break;
        }
        if (sample != null) break;
      }
      cornerGeometry[corner] = {
        'candidates': candidates,
        if (sample case final selected?) ...{
          'outside': position(selected.outside),
          'outsideFootprint': [
            for (final point in pixelFootprint(selected.outside))
              position(point),
          ],
          'inside': position(selected.inside),
          'background': position(selected.background),
          'fadeDepth': selected.depth,
          'fadeFraction': selected.depth / fade.extent,
        },
      };
      _require(
        sample != null && sample.depth >= 6,
        '$state-$corner-samples-the-cutout-with-a-visible-fade-fraction',
      );
      final selected = sample!;
      final background = pixels.rgb(selected.background);
      final outside = pixels.rgb(selected.outside);
      final inside = pixels.rgb(selected.inside);
      final outsideDifference = distance(outside, background);
      final insideDifference = distance(inside, background);
      cornerPixels[corner] = {
        'pageBackground': background,
        'outsideSharedShape': outside,
        'adjacentInsideSurface': inside,
        'outsideDistanceFromBackground': outsideDifference,
        'insideDistanceFromBackground': insideDifference,
      };
      _require(
        insideDifference > 5,
        '$state-$corner-adjacent-surface-paints-through-the-fade',
      );
      _require(
        outsideDifference <= 2.5 && outsideDifference < insideDifference * .3,
        '$state-$corner-superellipse-cutout-matches-the-page-background',
      );
    }
  }
}

Future<void> _captureScrolledGameEdges() async {
  await windowManager.setSize(const Size(1280, 560));
  await _settle();
  await _selectGameCategory('main');
  final navigation = _fadeScroll('goldberg-navigation-fade').position;
  navigation.jumpTo(navigation.maxScrollExtent / 2);
  await _settle(100);
  _require(
    navigation.extentBefore > 0 && navigation.extentAfter > 0,
    'shared-sidebar-scroll-capture-shows-both-faded-edges',
  );
  _geometry['goldberg-navigation-fade-scroll'] = {
    'offset': navigation.pixels,
    'maximum': navigation.maxScrollExtent,
    'viewport': navigation.viewportDimension,
  };
  await _positionFadeForSampling('goldberg-editor-fade');
  await _capture(
    '13-game-scroll-edges-1280',
    inspect: (pixels) {
      _checkFadePixels(pixels, 'goldberg-editor-fade');
    },
  );
  await windowManager.setSize(const Size(1280, 820));
  await _settle();
}

Future<void> _selectGameCategory(
  String name, {
  bool captureMiddle = false,
}) async {
  final key = 'goldberg-category-$name';
  final sidebar = _gameSidebar();
  await _reveal(
    key,
    _ofType<GoldbergGameSettingsPage>(),
    axis: sidebar == null ? Axis.horizontal : Axis.vertical,
  );
  if (sidebar != null) {
    final navigation =
        sidebar.widget as flapp.SidebarNavigationList<GoldbergSettingsCategory>;
    final item = navigation.items.singleWhere(
      (item) => item.value.name == name,
    );
    final before = _rect(_keyed('sidebar-navigation-indicator'));
    navigation.onChanged(item.value);
    if (captureMiddle && navigation.value != item.value) {
      await _settle(100);
      final moving = _rect(_keyed('sidebar-navigation-indicator'));
      _require(
        moving.height > 16.5 && moving != before,
        'shared-sidebar-indicator-stretches-during-selection',
      );
      _geometry['sidebar-selection-intermediate'] = {
        'before': [before.top, before.height],
        'during': [moving.top, moving.height],
      };
      await _capture('09-navigation-entering-1280');
    }
  } else {
    _press(key);
  }
  await _settle();
  if (sidebar != null) _checkSidebarSelection(name);
}

Future<void> _gameTextMode(bool value) async {
  final control = _elements(_ofType<GoldbergGameSettingsPage>())
      .map((element) => element.widget)
      .whereType<ui.SegmentedControl<bool>>()
      .single;
  control.onChanged(value);
  await _settle();
}

Future<void> _checkFormatHelpDraft() async {
  final editor =
      _ofType<flapp.CommonCodeEditor>().widget as flapp.CommonCodeEditor;
  final draft = editor.controller.text;
  final before = _rect(_keyed('goldberg-file-selector'));
  _require(
    (_keyed('goldberg-manager-save').widget as IconButton).onPressed != null &&
        !_elements().any(
          (element) =>
              element.widget.key ==
              const ValueKey('goldberg-format-help-sheet'),
        ),
    'dirty-raw-draft-keeps-format-help-closed-until-requested',
  );
  final info = _keyed('goldberg-document-info').widget as ui.Tooltip;
  _require(
    info.message.contains('configs.user.ini'),
    'document-info-retains-the-technical-file-and-format-details',
  );
  _press('goldberg-format-help');
  await _settle();
  final help = _keyed('goldberg-format-help-sheet');
  _require(
    help.widget is flapp.SideSheetScaffold,
    'format-help-opens-in-the-shared-side-sheet',
  );
  _require(
    _elements(help)
        .map((element) => element.widget)
        .whereType<SelectableText>()
        .any((text) => text.data == 'configs.user.ini'),
    'format-help-shows-the-current-file-path',
  );
  await _capture('12-format-help-1280');
  await _closeRoute(help);
  _require(
    editor.controller.text == draft &&
        _rect(_keyed('goldberg-file-selector')) == before &&
        (_keyed('goldberg-manager-save').widget as IconButton).onPressed !=
            null,
    'closing-format-help-preserves-the-raw-draft-and-dirty-state',
  );
  await _checkGameFilesUntouched('format-help');
}

String _iniFieldValue(String key) {
  final field = _elements(_keyed('goldberg-field-user::general\u0000$key'))
      .map((element) => element.widget)
      .whereType<flapp.FormRowTextField>()
      .single;
  return field.controller?.text ?? field.initialValue!;
}

String? _gameLanguageValue() =>
    (_keyed('goldberg-field-user::general\u0000language').widget
            as flapp.FormRowSelect<String>)
        .value;

Future<void> _selectGameLanguageSource(
  String label,
  String value, {
  String? capture,
}) async {
  final row = _keyed('goldberg-field-user::general\u0000language');
  final before = _rect(row);
  final fileBarBefore = _rect(_keyed('goldberg-file-selector'));
  final button = _elements(row)
      .map((element) => element.widget)
      .whereType<TextButton>()
      .single;
  button.onPressed!();
  await _settle();
  final menu = _ofType<ui.PopupMenu>();
  final source = (menu.widget as ui.PopupMenu).items.singleWhere(
    (item) => item.label == label,
  );
  _require(
    source.subtitle == value && source.onPressed != null,
    'language-source-menu-offers-$value-with-its-value',
  );
  final sourceLabel = _elements(menu).firstWhere((element) {
    final widget = element.widget;
    return widget is Text &&
        (widget.data ?? widget.textSpan?.toPlainText()) == label;
  });
  await Scrollable.ensureVisible(sourceLabel, alignment: .3);
  await _settle();
  if (capture != null) await _capture(capture);
  (_popupItemRow(menu, label).widget as ui.PressRegion).onTap!();
  await _settle(650);
  _require(
    _gameLanguageValue() == value,
    'language-source-menu-stages-$value-in-the-visible-choice',
  );
  _require(
    _rect(_keyed('goldberg-field-user::general\u0000language')) == before &&
        _rect(_keyed('goldberg-file-selector')) == fileBarBefore &&
        !_elements().any((element) => element.widget is ui.PopupMenu),
    'language-source-$value-closes-its-menu-with-stable-form-geometry',
  );
  _require(
    !_elements(_ofType<GoldbergGameSettingsPage>()).any(
      (element) =>
          element.widget.key == const ValueKey('goldberg-use-tool-language') ||
          element.widget.key == const ValueKey('goldberg-use-steam-language'),
    ),
    'language-sources-remain-in-the-menu-without-interleaved-buttons',
  );
}

Element _gameFileName([String? path]) =>
    _elements(_keyed('goldberg-file-selector')).singleWhere(
      (element) =>
          element.widget.key == const ValueKey('goldberg-current-file') &&
          element.widget is Text &&
          (path == null || (element.widget as Text).data == path),
    );

Rect _checkGameFileNameVisible(String path, String state) {
  final selector = _keyed('goldberg-file-selector');
  _require(
    selector.widget is ui.TonalButtonGroup,
    '$state-file-selector-uses-the-toolbar-group',
  );
  final label = _gameFileName(path);
  var insidePopupSource = false;
  label.visitAncestorElements((ancestor) {
    if (ancestor.widget is ui.PopupAnchor) insidePopupSource = true;
    return true;
  });
  _require(!insidePopupSource, '$state-file-name-is-outside-popup-source');
  final box = label.findRenderObject()! as RenderBox;
  _require(
    box.attached && box.hasSize && !box.size.isEmpty,
    '$state-file-name-has-painted-bounds',
  );
  var visible = true;
  for (RenderObject? object = box; object != null; object = object.parent) {
    if (object is RenderOpacity && object.opacity < .99) visible = false;
    if (object is RenderAnimatedOpacity && object.opacity.value < .99) {
      visible = false;
    }
    if (object is RenderOffstage && object.offstage) visible = false;
  }
  _require(visible, '$state-file-name-keeps-full-opacity');
  final bounds = _rect(label);
  _require(
    _contains(_rect(selector), bounds),
    '$state-file-name-stays-inside-its-toolbar',
  );
  return bounds;
}

Future<void> _checkGameFilesUntouched(String state) async {
  _require(
    await _gameUserFile.readAsString(encoding: utf8) == _baselineUser &&
        await _gameAchievementsFile.readAsString(encoding: utf8) ==
            _baselineAchievements &&
        await _gameAppIdFile.readAsString(encoding: utf8) == _baselineAppId,
    '$state-keeps-game-files-unchanged-before-save',
  );
  _require(
    base64Encode(await _gameAvatarFile.readAsBytes()) ==
            base64Encode(_originalAvatarBytes) &&
        !await File('${_gameAvatarFile.path}.bak').exists(),
    '$state-keeps-the-original-avatar-unchanged-before-save',
  );
}

Future<void> _openGameFileMenu() async {
  final path = (_gameFileName().widget as Text).data!;
  final before = _checkGameFileNameVisible(path, 'before-file-menu');
  _press('goldberg-file-choose');
  await _settle();
  _require(
    _checkGameFileNameVisible(path, 'open-file-menu') == before,
    'open-file-menu-keeps-file-name-position',
  );
}

Future<void> _pickGameFileMenu(String path) async {
  _checkGameFileNameVisible(
    (_gameFileName().widget as Text).data!,
    'before-closing-file-menu',
  );
  final menu = _ofType<ui.PopupMenu>();
  final item = (menu.widget as ui.PopupMenu).items.singleWhere(
    (item) => item.subtitle == path,
  );
  _require(
    item.onPressed != null && item.label != path,
    'file-menu-offers-business-label-with-$path-subtitle',
  );
  final label = _popupItemRow(menu, item.label);
  await Scrollable.ensureVisible(label, alignment: .35);
  await _settle(80);
  final menuRoute = ModalRoute.of(menu)!;
  (label.widget as ui.PressRegion).onTap!();
  await menuRoute.completed;
  await _settle();
  _checkGameFileNameVisible(item.label, 'closed-file-menu');
}

Future<void> _selectLocation(String label) async {
  final selector = _keyed('goldberg-location-selector');
  final button = _elements(selector)
      .map((element) => element.widget)
      .whereType<IconButton>()
      .single;
  button.onPressed!();
  await _settle();
  final menu = _ofType<ui.PopupMenu>();
  (_popupItemRow(menu, label).widget as ui.PressRegion).onTap!();
  await _settle(650);
}

void _checkRegularCapabilities() {
  final editor =
      _ofType<GoldbergGameSettingsPage>().widget as GoldbergGameSettingsPage;
  _require(
    editor.capabilities.singlePlayer,
    'regular-deployment-passes-single-player-capabilities-to-the-real-editor',
  );
  final navigation =
      _gameSidebar()!.widget
          as flapp.SidebarNavigationList<GoldbergSettingsCategory>;
  for (final name in ['network', 'overlay']) {
    final item = navigation.items.singleWhere(
      (item) => item.value.name == name,
    );
    final row = _keyed('goldberg-category-$name');
    final ink = _elements(row)
        .map((element) => element.widget)
        .whereType<ui.PressRegion>()
        .single;
    final label = _elements(row)
        .map((element) => element.widget)
        .whereType<Text>()
        .single;
    _require(
      !item.enabled &&
          ink.onTap == null &&
          label.style!.color ==
              Theme.of(row).colorScheme.onSurface.withValues(alpha: .38),
      'regular-$name-category-is-gray-and-has-no-activation-callback',
    );
  }
}

String _currentRawText() =>
    (_ofType<flapp.CommonCodeEditor>().widget as flapp.CommonCodeEditor)
        .controller
        .text;

ui.Switch _avatarEnabledSwitch() =>
    _elements(_keyed('goldberg-field-main::general\u0000enable_account_avatar'))
        .map((element) => element.widget)
        .whereType<ui.Switch>()
        .single;

void _checkAvatarActions(String state) {
  final row = _keyed('goldberg-field-main::general\u0000enable_account_avatar');
  final bounds = _rect(row);
  final select = _rect(_keyed('goldberg-select-account-avatar'));
  final toggle = _rect(
    _elements(row).singleWhere((element) => element.widget is ui.Switch),
  );
  final page = _rect(_ofType<GoldbergGameSettingsPage>());
  _require(
    _contains(bounds, select) &&
        _contains(bounds, toggle) &&
        select.right <= toggle.left &&
        select.top >= page.top + ui.pageToolbarHeight &&
        (select.center.dy - toggle.center.dy).abs() < .5,
    '$state-avatar-selector-and-switch-fit-on-the-same-row-below-the-toolbar',
  );
  _require(
    _elements(_keyed('goldberg-select-account-avatar'))
                .map((element) => element.widget)
                .whereType<flapp.DashboardIconButton>()
                .single
                .onPressed !=
            null &&
        _avatarEnabledSwitch().onChanged != null,
    '$state-avatar-selector-and-enable-switch-have-independent-actions',
  );
  _geometry['$state-avatar-actions'] = {
    'row': [bounds.left, bounds.top, bounds.width, bounds.height],
    'selector': [select.left, select.top, select.width, select.height],
    'switch': [toggle.left, toggle.top, toggle.width, toggle.height],
  };
}

Future<void> _runAvatarDraft() async {
  await _selectGameCategory('main');
  await _reveal(
    'goldberg-select-account-avatar',
    _keyed('goldberg-editor-fade'),
  );
  _checkAvatarActions('wide');
  _require(
    !_avatarEnabledSwitch().value &&
        (_keyed('goldberg-manager-save').widget as IconButton).onPressed ==
            null,
    'avatar-selection-starts-with-the-original-disabled-setting-and-clean-draft',
  );
  _press('goldberg-select-account-avatar');
  await _settle();
  final accountRow = _keyed(
    'steam-account-option-${_fixtureAccount.accountId}',
  );
  final otherRow = _keyed('steam-account-option-${_otherAccount.accountId}');
  for (final (row, account) in [
    (accountRow, _fixtureAccount),
    (otherRow, _otherAccount),
  ]) {
    final avatar = _elements(row)
        .map((element) => element.widget)
        .whereType<SteamAvatar>()
        .single;
    final image = _elements(row)
        .map((element) => element.widget)
        .whereType<Image>()
        .single;
    _require(
      avatar.path == account.avatarPath &&
          avatar.size == 28 &&
          image.image is FileImage &&
          (image.image as FileImage).file.path == account.avatarPath,
      'unified-account-selector-uses-the-real-local-avatar-for-${account.accountId}',
    );
  }
  _require(
    (accountRow.widget as ui.DecorationListItem).isSelected == true,
    'avatar-selector-defaults-to-the-account-configured-in-the-current-game',
  );
  await _capture('28-account-avatar-picker-1280');
  await _closeRoute(accountRow);
  _require(
    (_keyed('goldberg-manager-save').widget as IconButton).onPressed == null &&
        !_avatarEnabledSwitch().value,
    'cancelling-account-avatar-selection-keeps-the-draft-and-enable-setting-unchanged',
  );
  await _checkGameFilesUntouched('avatar-picker-cancelled');

  _press('goldberg-select-account-avatar');
  await _settle();
  _press('steam-account-option-${_fixtureAccount.accountId}');
  await _settle(650);
  _require(
    (_keyed('goldberg-manager-save').widget as IconButton).onPressed != null &&
        !_avatarEnabledSwitch().value,
    'selected-account-avatar-is-staged-without-changing-the-enable-setting',
  );
  await _checkGameFilesUntouched('avatar-staged');
  _textScale.value = 1.5;
  await windowManager.setSize(const Size(760, 560));
  await _settle();
  await _reveal(
    'goldberg-select-account-avatar',
    _keyed('goldberg-editor-fade'),
  );
  _checkAvatarActions('narrow-large-text');
  await _capture('29-account-avatar-large-text-760');
  _textScale.value = 1;
  await windowManager.setSize(const Size(1280, 820));
  await _settle();
  await _selectGameCategory('user');
  _require(
    _iniFieldValue('account_name') == _fixtureAccount.personaName &&
        _iniFieldValue('account_steamid') == _fixtureAccount.steamId,
    'selecting-an-avatar-keeps-the-current-game-account-identity',
  );
}

File _generatedTarget(String relative, {bool root = false}) => File(
  p.joinAll([
    root ? _rootUserFile.parent.path : _gameUserFile.parent.path,
    ...p.posix.split(relative),
  ]),
);

Future<void> _checkGeneratedFilesAbsent(String state) async {
  for (final relative in [_generatedImagePath, _generatedControllerPath]) {
    for (final root in [false, true]) {
      final target = _generatedTarget(relative, root: root);
      _require(
        !await target.exists() && !await File('${target.path}.bak').exists(),
        '$state-${root ? 'root' : 'nested'}-$relative-remains-only-in-memory',
      );
    }
  }
}

void _checkGenerationProgress(TaskProgress task, String state) {
  final progress = _keyed('goldberg-generation-progress');
  _require(
    _keyed('goldberg-generation-loading').widget is ui.ActivityIndicator &&
        progress.widget is ui.LinearProgressIndicator &&
        (progress.widget as ui.LinearProgressIndicator).value ==
            task.progress &&
        (_keyed('goldberg-generation-phase').widget as Text).data ==
            task.message &&
        (_keyed('goldberg-generation-percent').widget as Text).data ==
            '${(task.progress! * 100).round()}%',
    '$state-displays-the-shared-loading-animation-and-actual-task-progress',
  );
  _require(
    _rect(_keyed('goldberg-generation-progress-panel')).top >=
        _rect(_keyed('goldberg-generation-sheet')).top +
            flapp.SideSheetScaffold.headerHeight,
    '$state-progress-panel-clears-the-side-sheet-header',
  );
}

void _checkGenerationSession(
  TaskProgress task,
  Future<GoldbergGenerationReport> result,
  int calls,
  int taskCount,
  String state,
) {
  final sheet =
      _ofType<GoldbergGenerationSheet>().widget as GoldbergGenerationSheet;
  _require(
    identical(sheet.task, task) &&
        identical(sheet.result, result) &&
        identical(sheet.tasks, _tasks) &&
        identical(_tasks.tasks.first, task) &&
        _infoGenerator.calls == calls &&
        _tasks.tasks.length == taskCount,
    '$state-reopens-the-same-task-and-future-without-starting-another-request',
  );
}

Future<void> _reopenGenerationFromTaskPanel(
  TaskProgress task,
  Future<GoldbergGenerationReport> result,
  String state,
) async {
  final calls = _infoGenerator.calls;
  final taskCount = _tasks.tasks.length;
  unawaited(
    showTaskPanel(context: _ofType<GoldbergGameSettingsPage>(), tasks: _tasks),
  );
  await _settle(450);
  final panel = _ofType<TaskPanel>();
  final card = _elements(panel)
      .map((element) => element.widget)
      .whereType<ui.Card>()
      .first;
  _require(
    (panel.widget as TaskPanel).onTaskPressed == null &&
        task.details is GoldbergGenerationSession &&
        identical((task.details as GoldbergGenerationSession).result, result) &&
        card.onPressed != null &&
        !card.inert,
    '$state-task-panel-recognizes-generation-details-without-an-external-callback',
  );
  card.onPressed!();
  await _settle(700);
  _require(
    !_elements().any((element) => element.widget is TaskPanel),
    '$state-task-panel-closes-before-opening-generation-details',
  );
  _checkGenerationSession(task, result, calls, taskCount, state);
}

double _generationProgressWidth() =>
    _elements(_keyed('goldberg-generation-progress'))
        .map((element) => element.widget)
        .whereType<FractionallySizedBox>()
        .single
        .widthFactor!;

List<double> _generationLoadingPixels(_CapturedPixels pixels) {
  final bounds = _rect(_keyed('goldberg-generation-loading'));
  return [
    for (var y = 0; y < 12; y++)
      for (var x = 0; x < 12; x++)
        ...pixels.rgb(
          Offset(
            bounds.left + bounds.width * (x + .5) / 12,
            bounds.top + bounds.height * (y + .5) / 12,
          ),
        ),
  ];
}

Future<void> _runInfoGeneration() async {
  await _gameTextMode(true);
  final achievementsDraft = _currentRawText();
  await _selectGameCategory('user');
  await _gameTextMode(true);
  final userDraft = _currentRawText();
  _require(
    userDraft.contains('language=german') &&
        userDraft.contains('# Keep the game-specific values and comment.'),
    'generation-starts-with-an-unsaved-user-draft-and-existing-comment',
  );
  await _selectGameCategory('achievements');
  await _gameTextMode(true);
  final locationButton = _elements(_keyed('goldberg-location-selector'))
      .map((element) => element.widget)
      .whereType<IconButton>()
      .single;
  _require(
    locationButton.tooltip!.endsWith(p.dirname(_gameUserFile.parent.path)),
    'generation-starts-in-the-selected-nested-configuration-location',
  );
  _geometry['generation-selected-location'] = {
    'tooltip': locationButton.tooltip,
    'settingsDirectory': _gameUserFile.parent.path,
  };

  _press('goldberg-generate-info');
  await _settle(400);
  _require(
    _infoGenerator.calls == 1 &&
        _tasks.tasks.first.status == TaskStatus.running &&
        (_keyed('goldberg-manager-save').widget as IconButton).onPressed ==
            null,
    'generation-running-state-blocks-save-until-the-service-result-arrives',
  );
  final runningSheet = _keyed('goldberg-generation-sheet');
  final runningTask = _tasks.tasks.first;
  final runningResult =
      (_ofType<GoldbergGenerationSheet>().widget as GoldbergGenerationSheet)
          .result;
  final runningTaskCount = _tasks.tasks.length;
  _require(
    runningSheet.widget is flapp.SideSheetScaffold &&
        (_keyed('goldberg-generation-cancel').widget as ui.TonalButton)
                .onPressed !=
            null,
    'generation-progress-uses-the-production-side-sheet-and-cancel-action',
  );
  _checkGenerationProgress(runningTask, 'generation-running');
  await _checkGameFilesUntouched('generation-running');
  await _checkGeneratedFilesAbsent('generation-running');
  await _capture('21-generation-running-1280');

  final panelBounds = _rect(_keyed('goldberg-generation-progress-panel'));
  final beforeWidth = _generationProgressWidth();
  _infoGenerator.contexts[0].reportProgress(
    runningSheet.l10n.goldbergGenerateImages,
    .75,
  );
  await _settle(60);
  final middleWidth = _generationProgressWidth();
  _require(
    beforeWidth == .25 && middleWidth > .25 && middleWidth < .75,
    'generation-progress-bar-is-sampled-between-its-old-and-new-values',
  );
  List<double>? firstLoadingPixels;
  await _capture(
    '26-generation-progress-entering-1280',
    inspect: (pixels) => firstLoadingPixels = _generationLoadingPixels(pixels),
  );
  await _settle(240);
  final completedWidth = _generationProgressWidth();
  _checkGenerationProgress(runningTask, 'generation-progress-updated');
  _require(
    (completedWidth - .75).abs() < .001 &&
        _rect(_keyed('goldberg-generation-progress-panel')) == panelBounds,
    'generation-progress-finishes-its-tween-without-moving-the-panel',
  );
  _geometry['generation-progress-animation'] = {
    'delaysMs': [60, 240],
    'widths': [beforeWidth, middleWidth, completedWidth],
    'panel': [
      panelBounds.left,
      panelBounds.top,
      panelBounds.width,
      panelBounds.height,
    ],
  };
  await _capture(
    '27-generation-progress-advanced-1280',
    inspect: (pixels) {
      final second = _generationLoadingPixels(pixels);
      var distance = 0.0;
      for (var index = 0; index < second.length; index++) {
        distance += (second[index] - firstLoadingPixels![index]).abs();
      }
      _edgePixels['generation-loading-animation'] = {
        'sampleGrid': [12, 12],
        'changedChannelDistance': distance,
      };
      _require(
        distance > 1,
        'generation-loading-circle-changes-real-pixels-between-fixed-samples',
      );
    },
  );

  await _closeRoute(_keyed('goldberg-generation-sheet'));
  _require(
    runningTask.status == TaskStatus.running &&
        !runningTask.cancellationRequested &&
        !_infoGenerator.gates[0].isCompleted &&
        (_keyed('goldberg-generate-info').widget as IconButton).onPressed !=
            null,
    'closing-generation-details-keeps-the-task-running-and-app-bar-entry-available',
  );
  _press('goldberg-generate-info');
  await _settle(400);
  _checkGenerationSession(
    runningTask,
    runningResult,
    1,
    runningTaskCount,
    'running-app-bar',
  );
  _checkGenerationProgress(runningTask, 'running-app-bar');
  await _closeRoute(_keyed('goldberg-generation-sheet'));
  _infoGenerator.contexts[0].reportProgress(
    localizationsFor(_infoGenerator.settings.language).goldbergGenerateImages,
    .9,
  );
  await _reopenGenerationFromTaskPanel(
    runningTask,
    runningResult,
    'running-generation',
  );
  _checkGenerationProgress(runningTask, 'running-task-panel');
  _press('goldberg-generation-cancel');
  _infoGenerator.gates[0].complete();
  await _settle(650);
  _require(
    _tasks.tasks.first.status == TaskStatus.cancelled,
    'generation-cancel-reaches-the-shared-task-cancelled-state',
  );
  await _closeRoute(_keyed('goldberg-generation-sheet'));
  _require(
    _currentRawText() == achievementsDraft,
    'generation-cancel-preserves-the-unsaved-json-draft-exactly',
  );
  await _selectGameCategory('user');
  await _gameTextMode(true);
  _require(
    _currentRawText() == userDraft,
    'generation-cancel-preserves-the-unsaved-ini-draft-and-comments-exactly',
  );
  await _checkGameFilesUntouched('generation-cancelled');
  await _checkGeneratedFilesAbsent('generation-cancelled');
  await _selectGameCategory('achievements');
  await _gameTextMode(true);

  _press('goldberg-generate-info');
  await _settle(400);
  final completedTask = _tasks.tasks.first;
  final completedResult =
      (_ofType<GoldbergGenerationSheet>().widget as GoldbergGenerationSheet)
          .result;
  await _closeRoute(_keyed('goldberg-generation-sheet'));
  _require(
    completedTask.status == TaskStatus.running &&
        !completedTask.cancellationRequested,
    'generation-details-can-close-before-the-service-result-arrives',
  );
  _infoGenerator.gates[1].complete();
  await _settle(700);
  final report = await completedResult;
  _require(
    _infoGenerator.calls == 2 &&
        completedTask.status == TaskStatus.succeeded &&
        !_elements().any(
          (element) => element.widget is GoldbergGenerationSheet,
        ) &&
        report.result.incomplete &&
        report.stagedCount > 0,
    'generation-partial-result-stages-available-definitions-without-failing-the-task',
  );
  await _reopenGenerationFromTaskPanel(
    completedTask,
    completedResult,
    'completed-generation',
  );
  _require(
    !_elements().any(
      (element) =>
          element.widget.key == const ValueKey('goldberg-generation-loading') ||
          element.widget.key == const ValueKey('goldberg-generation-progress'),
    ),
    'completed-generation-reopens-the-report-without-running-progress',
  );
  for (final part in report.result.parts) {
    final row = _keyed('goldberg-generation-${part.kind.name}');
    final badge = _elements(row)
        .map((element) => element.widget)
        .whereType<ui.MetaChip>()
        .single;
    final texts = row.l10n;
    final expected = switch (part.status) {
      GoldbergInfoStatus.complete => texts.goldbergGenerateStatusComplete,
      GoldbergInfoStatus.partial => texts.goldbergGenerateStatusPartial,
      GoldbergInfoStatus.unavailable => texts.goldbergGenerateStatusUnavailable,
      GoldbergInfoStatus.empty => texts.goldbergGenerateStatusEmpty,
    };
    _require(
      badge.label == expected,
      'generation-report-${part.kind.name}-shows-its-actual-part-status',
    );
  }
  _require(
    _rect(_keyed('goldberg-generation-application')).top >=
        _rect(_keyed('goldberg-generation-sheet')).top +
            flapp.SideSheetScaffold.headerHeight,
    'generation-report-items-clear-the-side-sheet-header',
  );
  await _checkGameFilesUntouched('generation-partial-report');
  await _checkGeneratedFilesAbsent('generation-partial-report');
  await _capture('22-generation-partial-report-1280');
  await _closeRoute(_keyed('goldberg-generation-sheet'));
  final generatedAchievements = jsonDecode(_currentRawText()) as List;
  final original = generatedAchievements.first as Map;
  _require(
    original['displayName'] == '离线旅程' &&
        original['description'] == '来自原文草稿' &&
        original['hidden'] == false &&
        (original['progress'] as Map)['value'] == 5 &&
        generatedAchievements.any(
          (value) =>
              (value as Map)['name'] == 'GENERATED_FIXTURE' &&
              value['icon'] == _generatedImagePath,
        ),
    'generation-merges-new-definitions-without-overwriting-unsaved-json-values',
  );
  await _selectGameCategory('user');
  await _gameTextMode(true);
  final mergedUser = _currentRawText();
  _require(
    mergedUser.contains('language=german') &&
        mergedUser.contains('account_name=${_fixtureAccount.personaName}') &&
        mergedUser.contains('# Keep the game-specific values and comment.') &&
        mergedUser.contains('ip_country=DE'),
    'generation-adds-missing-ini-values-and-preserves-the-user-draft-and-comments',
  );
  await _selectGameCategory('controller');
  await _openGameFileMenu();
  await _pickGameFileMenu(_generatedControllerPath);
  await _gameTextMode(true);
  _require(
    _currentRawText() == _generatedControls &&
        (_keyed('goldberg-manager-save').widget as IconButton).onPressed !=
            null,
    'generated-controller-mapping-is-editable-in-the-shared-unsaved-draft',
  );
  _checkGameHeader('wide-generated-controller-draft');
  await _checkGameFilesUntouched('generated-controller-draft');
  await _checkGeneratedFilesAbsent('generated-controller-draft');
  await _capture(
    '23-generated-controller-draft-1280',
    inspect: (pixels) =>
        _checkRawSurfaceCorners(pixels, 'generated-controller'),
  );
}

Future<void> _runGameSettingsWide() async {
  final editorElement = _ofType<GoldbergGameSettingsPage>();
  _require(
    identical(ModalRoute.of(editorElement), _workspaceRoute),
    'successful-deployment-enters-the-editor-on-the-existing-route',
  );
  final editor = editorElement.widget as GoldbergGameSettingsPage;
  _require(
    editor.configurationLocations!.first ==
            p.dirname(_gameUserFile.parent.path) &&
        editor.configurationLocations!.contains(_game.installPath),
    'editor-receives-the-actual-settings-parents-without-double-steam-settings',
  );
  _checkGameHeader('wide-game-editor');
  _checkRegularCapabilities();
  final initialLocation = _elements(_keyed('goldberg-location-selector'))
      .map((element) => element.widget)
      .whereType<IconButton>()
      .single;
  _require(
    initialLocation.tooltip!.endsWith(_game.installPath!),
    'editor-defaults-to-the-game-root-even-when-the-installed-location-list-starts-with-bin',
  );
  await _checkGameFilesUntouched('opening-editor');
  await _capture('08-deployed-editor-1280');

  await _selectGameCategory('user', captureMiddle: true);
  _require(
    _iniFieldValue('account_name') == 'Root player' &&
        _gameLanguageValue() == 'english',
    'location-selector-loads-the-root-configuration',
  );
  await _selectLocation('bin');
  _require(
    _iniFieldValue('account_name') == _fixtureAccount.personaName &&
        _iniFieldValue('account_steamid') == _fixtureAccount.steamId &&
        _gameLanguageValue() == 'french',
    'location-selector-restores-the-nested-configuration-values',
  );
  await _runAvatarDraft();
  final texts = editorElement.l10n;
  await _selectGameLanguageSource(
    texts.goldbergManagerUseGameLanguage,
    'french',
    capture: '10-language-sources-1280',
  );
  final language =
      _keyed('goldberg-field-user::general\u0000language').widget
          as flapp.FormRowSelect<String>;
  language.onChanged!('german');
  await _settle();
  await _checkUserGroups();
  _checkGameHeader('wide-user-editor');
  await _capture('11-user-groups-1280');
  await _gameTextMode(true);
  final userEditor =
      _ofType<flapp.CommonCodeEditor>().widget as flapp.CommonCodeEditor;
  _require(
    userEditor.controller.text.contains('language=german') &&
        userEditor.controller.text.contains('account_name=本机玩家') &&
        userEditor.controller.text.contains('Fixture saves'),
    'visual-language-edits-and-preserved-values-share-the-raw-draft',
  );
  await _checkFormatHelpDraft();
  await _gameTextMode(false);
  await _captureScrolledGameEdges();

  await _selectGameCategory('achievements');
  final jsonEditor = _ofType<CommonJsonEditor>().widget as CommonJsonEditor;
  final entries = [
    for (final item in jsonEditor.value as List)
      Map<String, dynamic>.from(item as Map),
  ];
  entries.first['displayName'] = '离线旅程';
  entries.first['progress'] = {'value': 5, 'max': 10};
  jsonEditor.onChanged(entries);
  await _settle();
  _checkGameHeader('wide-json-editor');
  await _capture('14-json-visual-1280');
  await _checkJsonEntryCaret();
  await _gameTextMode(true);
  final rawEditor =
      _ofType<flapp.CommonCodeEditor>().widget as flapp.CommonCodeEditor;
  final rawEntries = jsonDecode(rawEditor.controller.text) as List;
  _require(
    rawEntries.first['displayName'] == '离线旅程' &&
        rawEntries.first['progress']['value'] == 5,
    'json-visual-edits-survive-switching-to-raw',
  );
  rawEntries.first['description'] = '来自原文草稿';
  rawEditor.controller.text =
      '${const JsonEncoder.withIndent('  ').convert(rawEntries)}\n';
  await _settle();
  await _capture(
    '15-json-raw-1280',
    inspect: (pixels) => _checkRawSurfaceCorners(pixels, 'json-raw'),
  );
  await _gameTextMode(false);
  _require(
    ((_ofType<CommonJsonEditor>().widget as CommonJsonEditor).value as List)
            .first['description'] ==
        '来自原文草稿',
    'json-raw-edits-survive-returning-to-visual',
  );
  await _checkGameFilesUntouched('staged-shared-draft');
  await _runInfoGeneration();
  _press('goldberg-manager-save');
  await _settle(700);
  final savedUser = await _gameUserFile.readAsString(encoding: utf8);
  final savedAchievements = jsonDecode(
    await _gameAchievementsFile.readAsString(encoding: utf8),
  ) as List;
  _require(
    savedUser.contains('language=german') &&
        savedUser.contains('# Keep the game-specific values and comment.') &&
        savedAchievements.first['description'] == '来自原文草稿' &&
        await _rootUserFile.readAsString(encoding: utf8) ==
            '[user::general]\naccount_name=Root player\nlanguage=english\n' &&
        !await Directory(p.join(_gameUserFile.parent.path, 'steam_settings'))
            .exists(),
    'one-save-persists-the-selected-nested-location-without-touching-the-root',
  );
  _require(
    await _generatedTarget(_generatedControllerPath)
                .readAsString(encoding: utf8) ==
            _generatedControls &&
        base64Encode(
              await _generatedTarget(_generatedImagePath).readAsBytes(),
            ) ==
            base64Encode(_generatedImageBytes) &&
        !await _generatedTarget(
          _generatedControllerPath,
          root: true,
        ).exists() &&
        !await _generatedTarget(_generatedImagePath, root: true).exists() &&
        savedAchievements.any(
          (value) =>
              (value as Map)['name'] == 'GENERATED_FIXTURE' &&
              value['icon'] == _generatedImagePath,
        ) &&
        await File('${_gameAchievementsFile.path}.bak')
                .readAsString(encoding: utf8) ==
            _initialAchievements,
    'one-save-writes-generated-controller-and-image-only-to-the-selected-location-with-backup',
  );
  _require(
    base64Encode(await _gameAvatarFile.readAsBytes()) ==
            base64Encode(_fixtureAvatarBytes) &&
        base64Encode(await File('${_gameAvatarFile.path}.bak').readAsBytes()) ==
            base64Encode(_originalAvatarBytes) &&
        !await _generatedTarget('account_avatar.png', root: true).exists(),
    'one-save-writes-the-selected-avatar-only-beside-the-current-settings-and-preserves-its-first-bak',
  );
  _require(
    (_keyed('goldberg-manager-save').widget as IconButton).onPressed == null,
    'one-save-clears-all-shared-draft-dirty-state',
  );
}

Future<void> _runGameSettingsNarrow() async {
  _textScale.value = 1.5;
  await windowManager.setSize(const Size(760, 560));
  await _settle();
  await _selectGameCategory('metadata');
  await _openGameFileMenu();
  _require(
    (_ofType<ui.PopupMenu>().widget as ui.PopupMenu).items.any(
      (item) => item.subtitle == 'steam_appid.txt',
    ),
    'narrow-large-text-menu-offers-app-id-by-its-business-name',
  );
  await _capture('16-file-menu-large-text-760');
  await _pickGameFileMenu('steam_appid.txt');
  _checkGameHeader('narrow-metadata-editor');
  _require(
    (_keyed('goldberg-app-id-value').widget as flapp.FormRowTextField)
            .controller!
            .text ==
        '${_game.appId}',
    'narrow-app-id-retains-the-deployed-game-value',
  );
  await _capture('17-appid-large-text-760');
  await _selectGameCategory('user');
  _require(
    _gameLanguageValue() == 'german' &&
        _iniFieldValue('account_name') == _fixtureAccount.personaName,
    'narrow-category-navigation-retains-the-saved-profile',
  );
  _checkGameHeader('narrow-user-editor');
  await _capture('18-user-large-text-760');
  _textScale.value = 1;
  await windowManager.setSize(const Size(1280, 820));
  await _settle();
}

Widget _workspace() => OfflinePatchPage(
  service: _service,
  infoGenerator: _infoGenerator,
  tasks: _tasks,
  game: _game,
  games: [_game],
  loadSteamAccounts: () async {
    _accountLoads++;
    return [_otherAccount, _fixtureAccount];
  },
  loadGameSteamLanguage: (game) async {
    _gameLanguageLoads++;
    _require(
      game.appId == _game.appId,
      'language-loader-receives-the-selected-fixture-game',
    );
    return 'french';
  },
);

Future<void> _openToolAction(String label) async {
  _press('offline-utilities-button');
  await _settle();
  final menu = _ofType<ui.PopupMenu>();
  final row = _popupItemRow(menu, label);
  await Scrollable.ensureVisible(row, alignment: .35);
  await _settle(50);
  final menuRoute = ModalRoute.of(menu)!;
  (row.widget as ui.PressRegion).onTap!();
  await menuRoute.completed;
  final elapsed = Stopwatch()..start();
  while (elapsed.elapsed < const Duration(seconds: 5)) {
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
    final sheets = _elements().where(
      (element) =>
          element.widget is flapp.SideSheetScaffold &&
          ModalRoute.of(element)!.isCurrent,
    );
    if (sheets.isEmpty) continue;
    final sheet = sheets.last;
    if (!ModalRoute.of(sheet)!.animation!.isCompleted) continue;
    _require(
      _contains(_rect(_captureKey.currentContext! as Element), _rect(sheet)),
      'tool-action-side-sheet-settles-inside-the-viewport',
    );
    return;
  }
  throw StateError('Tool action did not finish opening its side sheet: $label');
}

Future<void> _confirmRestore() async {
  _press('offline-restore-toolbar');
  await _settle();
  final dialog = _ofType<ui.AlertDialog>();
  final action = _elements(dialog)
      .map((element) => element.widget)
      .whereType<ui.TextButton>()
      .last;
  action.onPressed!();
  await _settle(650);
  await _closeRoute(_ofType<TaskPanel>());
}

String _installText(String key) {
  final field = _keyed(key).widget;
  return switch (field) {
    flapp.FormRowTextField() => field.controller!.text,
    AppIdPickerField() => field.controller!.text,
    _ => throw StateError('Expected a production field for $key'),
  };
}

Widget _app() => TestApp(
  navigatorKey: _navigatorKey,
  theme: appui.buildAppTheme(),
  locale: const Locale('zh'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: appLocalizationsDelegates,
  scrollBehavior: const ui.BaseScrollBehavior(),
  builder: (context, child) => ValueListenableBuilder<double>(
    valueListenable: _textScale,
    child: child,
    builder: (context, scale, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(scale),
        disableAnimations: false,
      ),
      child: ui.LiquidGlassScope(
        enabled: true,
        quality: ui.LiquidGlassQuality.ultra,
        child: ui.LiquidGlassHost(
          enabled: true,
          child: flapp.StatusManager(
            topOffset: appui.windowHeaderHeight + ui.pageToolbarHeight,
            child: child!,
          ),
        ),
      ),
    ),
  ),
  home: _shell(),
);

Widget _shell() => TestPage(
  child: Column(
    children: [
      const appui.WindowHeader(),
      Expanded(child: _workspace()),
    ],
  ),
);

void _replaceWithShell() {
  final navigator = _navigatorKey.currentState;
  if (navigator == null || !navigator.mounted) return;
  final routeContext = navigator.context;
  unawaited(
    navigator.pushReplacement<void, void>(
      appui.buildAppPageRoute<void>(
        context: routeContext,
        builder: (_) => _shell(),
      ),
    ),
  );
}

Future<void> _runScenario() async {
  _workspaceRoute = ModalRoute.of(_ofType<OfflinePatchPage>())!;
  _require(
    !_elements().any(
          (element) => element.widget is OfflinePatchReleasesSheet,
        ) &&
        _service.requestedPages.isEmpty &&
        _service.installedVersions.isEmpty,
    'missing-goldberg-opens-the-install-form-without-opening-history-or-downloading',
  );
  _require(
    (_keyed('offline-deploy').widget as ui.TonalButton).onPressed == null &&
        (_keyed('offline-install-toolbar').widget as IconButton).onPressed !=
            null &&
        (_keyed('offline-install-empty').widget as ui.TonalButton).onPressed !=
            null,
    'missing-goldberg-keeps-deploy-disabled-and-both-install-entrypoints-visible',
  );
  _require(
    _installText('offline-target-directory') == _game.installPath &&
        _installText('offline-target-app-id') == '${_game.appId}' &&
        _installText('offline-executable') == _gameExecutable.path,
    'installation-form-autofills-the-known-game-app-id-and-executable',
  );
  _checkInstallField(
    'offline-target-directory',
    'wide-install-directory-clears-toolbar',
  );
  await _capture('01-install-form-missing-goldberg-1280');
  await _reveal('offline-account-name', _ofType<OfflinePatchPage>());
  _require(
    _installText('offline-account-name') == _fixtureAccount.personaName &&
        _installText('offline-steam-id') == _fixtureAccount.steamId &&
        (_keyed('offline-language').widget as flapp.FormRowSelect<String>)
                .value ==
            'french',
    'installation-form-selects-most-recent-account-even-when-it-is-not-first',
  );
  await _reveal('offline-steam-save-path', _ofType<OfflinePatchPage>());
  _require(
    _installText('offline-steam-save-path') ==
        p.join(
          _service.settings.steamPath,
          'userdata',
          _fixtureAccount.accountId,
          '${_game.appId}',
          'remote',
        ),
    'installation-form-derives-the-real-account-and-app-save-path',
  );
  _textScale.value = 1.5;
  await windowManager.setSize(const Size(760, 560));
  await _settle();
  await _reveal('offline-account-name', _ofType<OfflinePatchPage>());
  _checkInstallField(
    'offline-account-name',
    'narrow-large-text-account-field-fits',
  );
  _checkInstallField(
    'offline-steam-id',
    'narrow-large-text-steam-id-field-fits',
  );
  await _capture('02-install-large-text-760');
  _textScale.value = 1;
  await windowManager.setSize(const Size(1280, 820));
  await _settle();
  await _reveal('offline-tool-status', _ofType<OfflinePatchPage>());

  final texts = _ofType<OfflinePatchPage>().l10n;
  await _openToolAction(texts.offlinePatchSteamlessPackages);
  _require(
    (_ofType<OfflinePatchReleasesSheet>().widget as OfflinePatchReleasesSheet)
                .tool ==
            OfflinePatchTool.steamless &&
        _service.requestedPages.every(
          (request) => request.$1 == OfflinePatchTool.steamless,
        ),
    'steamless-history-uses-only-the-steamless-tool-api',
  );
  await _capture('03-steamless-history-1280');
  _press('offline-release-v3.1.0.5-Steamless.v3.1.0.5.zip');
  await _settle(650);
  await _closeRoute(_ofType<OfflinePatchReleasesSheet>());
  _require(
    _service.installations.containsKey(OfflinePatchTool.steamless) &&
        !_service.installations.containsKey(OfflinePatchTool.goldberg) &&
        _service.deployments == 0 &&
        _service.unpacks == 0,
    'installing-steamless-does-not-install-goldberg-or-touch-the-game',
  );
  await _openToolAction(texts.offlinePatchUnpackAction);
  final optionsSheet = _ofType<SteamlessConfigSheet>();
  final optionsRoute = ModalRoute.of(optionsSheet)!;
  _require(
    _service.unpacks == 0 &&
        !await File('${_gameExecutable.path}.bak').exists(),
    'manual-unpack-opens-options-without-starting-a-task-or-changing-the-executable',
  );
  final keepStub = _elements(_keyed('steamless-config-keep-stub'))
      .map((element) => element.widget)
      .whereType<ui.Switch>()
      .single;
  keepStub.onChanged!(true);
  _press('form-side-sheet-cancel');
  await optionsRoute.completed;
  await _settle();
  _require(
    _service.unpacks == 0 &&
        !await File(p.join(_service.dataDirectory, 'steamless.json')).exists(),
    'cancelling-manual-unpack-options-keeps-preferences-and-game-untouched',
  );
  await _openToolAction(texts.offlinePatchUnpackAction);
  final configuration = _ofType<SteamlessConfigSheet>();
  _require(
    (configuration.widget as SteamlessConfigSheet).options
            .toJson()
            .toString() ==
        const SteamlessOptions().toJson().toString(),
    'cancelled-option-draft-does-not-replace-the-saved-unpack-preferences',
  );
  for (final name in ['realign', 'checksum']) {
    final toggle = _elements(_keyed('steamless-config-$name'))
        .map((element) => element.widget)
        .whereType<ui.Switch>()
        .single;
    toggle.onChanged!(true);
  }
  await _settle();
  final configFrame = _rect(_ofType<flapp.FormSideSheet>());
  final configHeader = Rect.fromLTWH(
    configFrame.left,
    configFrame.top,
    configFrame.width,
    flapp.SideSheetScaffold.headerHeight,
  );
  _require(
    _contains(configHeader, _rect(_keyed('form-side-sheet-save'))) &&
        _contains(configHeader, _rect(_keyed('form-side-sheet-cancel'))) &&
        (_keyed('form-side-sheet-save').widget as flapp.SideSheetHeaderButton)
                .tooltip ==
            texts.steamlessStartUnpack,
    'manual-unpack-start-and-cancel-stay-in-the-configuration-app-bar',
  );
  await _capture('24-steamless-options-1280');
  _textScale.value = 1.5;
  await windowManager.setSize(const Size(760, 560));
  await _settle();
  await _reveal('steamless-config-experimental', configuration);
  final narrowConfig = _rect(_ofType<flapp.FormSideSheet>());
  _require(
    _contains(narrowConfig, _rect(_keyed('steamless-config-experimental'))) &&
        _rect(_keyed('form-side-sheet-save')).top <
            narrowConfig.top + flapp.SideSheetScaffold.headerHeight,
    'manual-unpack-options-fit-the-narrow-large-text-sheet-with-fixed-header-actions',
  );
  await _capture('25-steamless-options-large-text-760');
  _textScale.value = 1;
  await windowManager.setSize(const Size(1280, 820));
  await _settle();
  final confirmationRoute = ModalRoute.of(configuration)!;
  _press('form-side-sheet-save');
  await confirmationRoute.completed;
  await _settle(700);
  _require(
    _service.unpacks == 1 &&
        await File('${_gameExecutable.path}.bak').exists() &&
        _tasks.tasks.first.status == TaskStatus.succeeded &&
        !_elements().any(
          (element) => element.widget is GoldbergGameSettingsPage,
        ),
    'manual-unpack-before-deploy-creates-adjacent-backup-and-remains-in-installation',
  );
  final actualOptions = _geometry['manual-unpack-options'] as Map<String, bool>;
  final savedOptions = await _service.loadSteamlessOptions();
  _require(
    actualOptions['keepBind'] == true &&
        actualOptions['keepStub'] == false &&
        actualOptions['realign'] == true &&
        actualOptions['recalculateChecksum'] == true &&
        savedOptions.toJson().toString() == actualOptions.toString(),
    'manual-unpack-confirmation-passes-and-persists-the-selected-options',
  );
  await _capture('04-manual-unpack-before-deploy-1280');
  await _closeRoute(_ofType<TaskPanel>());
  _require(
    (_keyed('offline-restore-toolbar').widget as IconButton).onPressed != null,
    'manual-unpack-enables-the-shared-app-bar-restore-action',
  );
  await _confirmRestore();
  _require(
    _service.restores == 1 &&
        !await File('${_gameExecutable.path}.bak').exists() &&
        latin1
            .decode(await _gameExecutable.readAsBytes())
            .contains('original fixture'),
    'manual-unpack-can-restore-before-any-goldberg-deployment',
  );

  _press('offline-install-toolbar');
  await _settle(90);
  final sheet = _ofType<OfflinePatchReleasesSheet>();
  final animation = ModalRoute.of(sheet)!.animation!.value;
  _require(
    animation > 0 && animation < 1,
    'goldberg-side-sheet-is-sampled-during-its-entry-animation',
  );
  _geometry['goldberg-history-entry'] = {
    'progress': animation,
    'sheetRect': [
      _rect(sheet).left,
      _rect(sheet).top,
      _rect(sheet).width,
      _rect(sheet).height,
    ],
  };
  await _capture('05-goldberg-history-entering-1280');
  await _settle();
  _require(
    (sheet.widget as OfflinePatchReleasesSheet).tool ==
            OfflinePatchTool.goldberg &&
        _service.requestedPages.last == (OfflinePatchTool.goldberg, 1),
    'goldberg-history-uses-its-independent-tool-api',
  );
  const older = 'offline-release-release-2026_09_20-emu-win-release-vs22.7z';
  await _reveal(older, sheet);
  final before = _rect(_keyed(older));
  _require(
    before.top >= flapp.SideSheetScaffold.headerHeight,
    'goldberg-release-assets-clear-the-side-sheet-header',
  );
  await _capture('06-goldberg-history-1280');
  _press(older);
  await _settle(120);
  final during = _rect(_keyed(older));
  _require(
    (before.top - during.top).abs() < .5 &&
        (before.height - during.height).abs() < .5,
    'goldberg-install-progress-keeps-the-selected-release-row-in-place',
  );
  await _capture('07-goldberg-installing-1280');
  _installGate.complete();
  await _settle(650);
  await _closeRoute(sheet);
  _require(
    _service.installedVersions.contains((
          OfflinePatchTool.goldberg,
          'release-2026_09_20',
        )) &&
        _service.deployments == 0 &&
        _service.unpacks == 1 &&
        (_keyed('offline-deploy').widget as ui.TonalButton).onPressed != null,
    'selected-goldberg-release-only-enables-explicit-deployment',
  );
  _press('offline-deploy');
  await _settle(750);
  _require(
    _service.deployments == 1 &&
        _tasks.tasks.first.status == TaskStatus.succeeded,
    'explicit-deploy-completes-through-the-shared-task-panel',
  );
  await _closeRoute(_ofType<TaskPanel>());
  await _runGameSettingsWide();
  await _runGameSettingsNarrow();

  _replaceWithShell();
  await _settle(750);
  _require(
    _elements().any((element) => element.widget is GoldbergGameSettingsPage) &&
        !_elements().any(
          (element) =>
              element.widget.key ==
              const ValueKey('offline-deployment-content'),
        ),
    'reentering-a-deployed-game-opens-the-real-editor-directly',
  );
  await _selectGameCategory('user');
  _require(
    _iniFieldValue('account_name') == 'Root player' &&
        _gameLanguageValue() == 'english',
    'reentering-defaults-to-the-game-root-and-leaves-nested-saved-settings-independent',
  );
  await _selectLocation('bin');
  _require(
    _gameLanguageValue() == 'german',
    'reentering-loads-the-saved-language-from-the-selected-settings-location',
  );
  _require(
    base64Encode(await _gameAvatarFile.readAsBytes()) ==
        base64Encode(_fixtureAvatarBytes),
    'reentering-retains-the-explicitly-saved-account-avatar',
  );
  await _capture('19-reentered-editor-1280');
  await _confirmRestore();
  _require(
    _service.restores == 2 &&
        _service.gameInstallation == null &&
        !_elements().any(
          (element) => element.widget is GoldbergGameSettingsPage,
        ) &&
        _elements().any(
          (element) =>
              element.widget.key ==
              const ValueKey('offline-deployment-content'),
        ) &&
        await _gameUserFile.readAsString(encoding: utf8) ==
            _initialUserSettings &&
        !await File('${_gameUserFile.path}.bak').exists() &&
        await _gameAchievementsFile.readAsString(encoding: utf8) ==
            _initialAchievements &&
        !await File('${_gameAchievementsFile.path}.bak').exists() &&
        !await _generatedTarget(_generatedImagePath).exists() &&
        !await _generatedTarget(_generatedControllerPath).exists() &&
        base64Encode(await _gameAvatarFile.readAsBytes()) ==
            base64Encode(_originalAvatarBytes) &&
        !await File('${_gameAvatarFile.path}.bak').exists(),
    'restoring-a-deployed-game-returns-to-installation-and-restores-original-files',
  );
  await _checkGeneratedFilesAbsent('restored-generation');
  _require(
    _infoGenerator.calls == 2,
    'reentering-and-restoring-do-not-trigger-another-generation-request',
  );
  await _capture('20-restored-install-form-1280');
  _require(
    _networkAttempts == 0 && _processCalls == 0,
    'visual-scenario-performs-no-network-or-tool-process-operations',
  );
  _require(
    _accountLoads >= 2 && _gameLanguageLoads >= 2,
    'initial-and-reentered-workspaces-use-only-injected-local-data',
  );
  _require(_errors.isEmpty, 'no-rendering-errors');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _output = Directory(Platform.environment['FLSTEAMLUA_VISUAL_OUTPUT']!);
  await _output.create(recursive: true);
  FlutterError.onError = (details) => _errors.add(details.toString());
  graphics.PlatformDispatcher.instance.onError = (error, stack) {
    _errors.add('$error\n$stack');
    return true;
  };
  final previousOverrides = HttpOverrides.current;
  HttpOverrides.global = _OfflineOverrides();
  final deadline = Timer(const Duration(seconds: 115), () => exit(124));
  SettingsStore? settings;
  MockClient? generationClient;
  SteamProtocolService? generationSteam;
  GoldbergGameInfoService? generator;
  var code = 0;
  try {
    final paths = AppPaths(p.join(_output.path, 'fixture', 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    await settings.set('language', 'zh');
    final steam = await Directory(p.join(_output.path, 'fixture', 'Steam'))
        .create(recursive: true);
    await settings.set('steamPath', steam.path);
    final avatars = await Directory(p.join(steam.path, 'config', 'avatarcache'))
        .create(recursive: true);
    _fixtureAvatarBytes = await _avatarPng(const Color(0xff287cb4));
    _fixtureAvatarFile = File(p.join(avatars.path, '76561198000000000.png'));
    await _fixtureAvatarFile.writeAsBytes(_fixtureAvatarBytes);
    final otherAvatar = File(p.join(avatars.path, '76561198000000001.png'));
    await otherAvatar.writeAsBytes(await _avatarPng(const Color(0xffb77c2b)));
    _fixtureAccount = SteamLocalAccount(
      steamId: '76561198000000000',
      accountName: 'fixture-login',
      personaName: '本机玩家',
      mostRecent: true,
      avatarPath: _fixtureAvatarFile.path,
    );
    _otherAccount = SteamLocalAccount(
      steamId: '76561198000000001',
      accountName: 'older-login',
      personaName: '其他账号',
      avatarPath: otherAvatar.path,
    );
    final game = await Directory(p.join(_output.path, 'fixture', 'game'))
        .create(recursive: true);
    _game = GameEntry(
      appId: 123456,
      name: 'Fixture game',
      installPath: game.path,
    );
    final gameBin = await Directory(p.join(game.path, 'bin')).create();
    _gameExecutable = File(p.join(gameBin.path, 'FixtureGame.exe'));
    await _gameExecutable.writeAsBytes(_peBytes('original fixture'));
    await File(p.join(gameBin.path, 'steam_api64.dll'))
        .writeAsBytes(_peBytes('SteamClient020'));
    final gameSettings = await Directory(p.join(gameBin.path, 'steam_settings'))
        .create(recursive: true);
    _rootUserFile = File(
      p.join(game.path, 'steam_settings', 'configs.user.ini'),
    );
    await _rootUserFile.parent.create(recursive: true);
    await _rootUserFile.writeAsString(
      '[user::general]\naccount_name=Root player\nlanguage=english\n',
      encoding: utf8,
    );
    _gameUserFile = File(p.join(gameSettings.path, 'configs.user.ini'));
    _gameAchievementsFile = File(
      p.join(gameSettings.path, 'achievements.json'),
    );
    _gameAppIdFile = File(p.join(gameSettings.path, 'steam_appid.txt'));
    _gameAvatarFile = File(p.join(gameSettings.path, 'account_avatar.png'));
    await _gameAvatarFile.writeAsBytes(_originalAvatarBytes);
    await _gameUserFile.writeAsString(_initialUserSettings, encoding: utf8);
    await _gameAchievementsFile.writeAsString(
      _initialAchievements,
      encoding: utf8,
    );
    _service = _FixtureService(paths, settings);
    generationClient = MockClient((_) async {
      _networkAttempts++;
      throw StateError('Generation fixture must not access the network');
    });
    generationSteam = SteamProtocolService(
      paths: paths,
      settings: settings,
      httpClient: generationClient,
    );
    _infoGenerator = _FixtureInfoGenerator(
      settings,
      generationSteam,
      generationClient,
    );
    generator = _infoGenerator;
    await windowManager.ensureInitialized();
    await windowManager.waitUntilReadyToShow(
      const WindowOptions(
        size: Size(1280, 820),
        minimumSize: Size(600, 500),
        center: false,
        titleBarStyle: TitleBarStyle.hidden,
        windowButtonVisibility: false,
      ),
    );
    await windowManager.setPosition(const Offset(-2400, -1800));
    await windowManager.setSkipTaskbar(true);
    runApp(RepaintBoundary(key: _captureKey, child: _app()));
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
    await _settle();
    await _runScenario();
  } catch (error, stack) {
    _errors.add('$error\n$stack');
    code = 1;
  } finally {
    runApp(const SizedBox.shrink());
    await _settle(50);
    generator?.close();
    generationSteam?.dispose();
    generationClient?.close();
    settings?.dispose();
    _tasks.dispose();
    _textScale.dispose();
    HttpOverrides.global = previousOverrides;
    if (_errors.isNotEmpty || _assertions.containsValue(false)) code = 1;
    await File(p.join(_output.path, 'render-result.json')).writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'exit': code,
        'errors': _errors,
        'assertions': _assertions,
        'captures': _captures,
        'geometry': _geometry,
        'edgePixels': _edgePixels,
        'steamIpc': false,
        'network': false,
        'inputInjection': false,
      }),
    );
    deadline.cancel();
    exit(code);
  }
}
