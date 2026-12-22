import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;

import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:path/path.dart' as p;

import '../../core/game_entry.dart';
import '../../core/task_center.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../library/local_game_picker.dart';
import 'conversion_inputs.dart';
import 'ks_lua_converter.dart';
import 'lua_vdf_converter.dart';
import 'tools_service.dart';

class ToolConverterPage extends StatelessWidget {
  const ToolConverterPage({
    super.key,
    required this.service,
    required this.tasks,
    this.game,
  });

  final ToolsService service;
  final TaskCenter tasks;
  final GameEntry? game;

  @override
  Widget build(BuildContext context) =>
      _ConversionWorkspace(service: service, tasks: tasks, game: game);
}

class KsLuaConverterPage extends StatelessWidget {
  const KsLuaConverterPage({
    super.key,
    required this.service,
    required this.tasks,
    this.converter,
  });

  final ToolsService service;
  final TaskCenter tasks;
  final KsLuaConverter? converter;

  @override
  Widget build(BuildContext context) => _ConversionWorkspace(
    service: service,
    tasks: tasks,
    ksConverter: converter ?? KsLuaConverter(),
  );
}

// A conversion workspace composes FlClash's frame, surfaces, controls and list
// transitions. File selection and results share one queue instead of a form.
class _ConversionWorkspace extends StatefulWidget {
  const _ConversionWorkspace({
    required this.service,
    required this.tasks,
    this.game,
    this.ksConverter,
  });

  final ToolsService service;
  final TaskCenter tasks;
  final GameEntry? game;
  final KsLuaConverter? ksConverter;

  @override
  State<_ConversionWorkspace> createState() => _ConversionWorkspaceState();
}

class _ConversionWorkspaceState extends State<_ConversionWorkspace> {
  late final _appId = TextEditingController(
    text: widget.game?.appId.toString() ?? '',
  );
  final _scroll = ScrollController();
  List<ConversionInput> _inputs = [];
  final Map<String, ConversionResult> _results = {};
  final Set<String> _deletedSources = {};
  String? _output;
  bool _pins = false;
  bool _deleteSource = false;
  bool _overwrite = false;
  bool _scanning = false;
  bool _dragging = false;
  TaskContext? _task;

  bool get _ks => widget.ksConverter != null;
  bool get _busy => _scanning || _task != null;
  String get _title =>
      _ks ? context.l10n.ksLuaConversion : context.l10n.luaVdfConversion;
  Set<String> get _extensions => _ks ? {'.ks'} : {'.lua', '.vdf', '.acf'};
  List<ConversionInput> get _visibleInputs => _inputs.where((input) {
    final root = input.rootDirectory;
    final output = _output;
    if (root == null || output == null) return true;
    final sourceRoot = p.normalize(root).toLowerCase();
    final destination = p.normalize(output).toLowerCase();
    final source = p.normalize(input.path).toLowerCase();
    return !(p.isWithin(sourceRoot, destination) &&
        p.isWithin(destination, source));
  }).toList();
  List<ConversionInput> get _pending => _visibleInputs
      .where((input) => _results[input.path]?.succeeded != true)
      .toList();

  @override
  void dispose() {
    _appId.dispose();
    _scroll.dispose();
    if (_task case final task?) widget.tasks.cancel(task.task.id);
    super.dispose();
  }

  Future<void> _addPaths(Iterable<String> paths) async {
    if (_busy) return;
    setState(() {
      _scanning = true;
      _dragging = false;
    });
    try {
      final selected = paths.toList();
      String? defaultOutput;
      if (_ks && _output == null) {
        for (final path in selected) {
          if (await FileSystemEntity.type(path, followLinks: false) ==
              FileSystemEntityType.directory) {
            defaultOutput = p.normalize(p.absolute(path));
            break;
          }
        }
      }
      final found = await resolveConversionInputs(
        selected,
        extensions: _extensions,
        outputDirectory: _output,
      );
      if (!mounted) return;
      setState(() {
        _output ??= defaultOutput;
        if (found.isNotEmpty) {
          final known = _inputs
              .map((input) => p.normalize(input.path).toLowerCase())
              .toSet();
          _inputs = [
            ..._inputs,
            ...found.where(
              (input) => known.add(p.normalize(input.path).toLowerCase()),
            ),
          ];
        }
      });
      if (found.isEmpty) {
        appui.showAppError(context, context.l10n.noSupportedFilesFound);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _pickFiles() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: _extensions.map((ext) => ext.substring(1)).toList(),
      );
      if (result != null && mounted) {
        await _addPaths(result.paths.whereType<String>());
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _pickFolder({bool output = false}) async {
    try {
      final path = await FilePicker.platform.getDirectoryPath(
        dialogTitle: output
            ? context.l10n.chooseOutputFolder
            : context.l10n.chooseSourceFolder,
        initialDirectory: output ? _output : null,
      );
      if (path == null || !mounted) return;
      if (output) {
        setState(() {
          _output = path;
          _results.removeWhere(
            (source, _) => !_deletedSources.contains(source),
          );
        });
      } else {
        await _addPaths([path]);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _openOutput() async {
    try {
      await widget.service.openPath(_output!);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _convert() async {
    final l10n = context.l10n;
    final text = _appId.text.trim();
    final appId = text.isEmpty ? null : int.tryParse(text);
    if (!_ks && text.isNotEmpty && (appId == null || appId <= 0)) {
      appui.showAppError(context, l10n.enterAValidAppid3);
      return;
    }
    final files = _pending;
    if (_output == null || files.isEmpty || _busy) return;
    final task = widget.tasks.begin(_title);
    task.setOutputPath(_output!);
    setState(() {
      _task = task;
    });
    try {
      // Each completed row is retained if the user cancels a later file.
      void completed(ConversionResult result) {
        if (mounted) {
          setState(() {
            _results[result.source] = result;
            if (_ks && _deleteSource && result.succeeded) {
              _deletedSources.add(result.source);
            }
          });
        }
      }

      final results = _ks
          ? await widget.ksConverter!.convertFiles(
              files,
              outputDirectory: _output!,
              task: task,
              locale: l10n.localeName,
              deleteSource: _deleteSource,
              overwrite: _overwrite,
              onResult: completed,
            )
          : await widget.service.converter.convertInputs(
              files,
              outputDirectory: _output!,
              appId: appId,
              includeManifestIds: _pins,
              task: task,
              onResult: completed,
            );
      final failed = results.where((result) => !result.succeeded).length;
      if (failed == 0) {
        widget.tasks.complete(
          task,
          message: l10n.convertedFileCount('${files.length}'),
        );
      } else {
        widget.tasks.fail(
          task,
          l10n.conversionSummary('${files.length - failed}', '$failed'),
        );
      }
    } on TaskCancelled {
      widget.tasks.cancelManual(task);
    } catch (error) {
      widget.tasks.fail(task, error);
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _task = null);
    }
  }

  @override
  Widget build(BuildContext context) => flapp.AppScaffold(
    title: _title,
    actions: [
      IconButton(
        key: const ValueKey('conversion-clear'),
        tooltip: context.l10n.clear,
        onPressed: _busy || _inputs.isEmpty
            ? null
            : () => setState(() {
                _inputs = [];
                _results.clear();
                _deletedSources.clear();
              }),
        icon: const ui.GlyphIcon(flapp.AppGlyphs.clearAll),
      ),
      IconButton(
        tooltip: context.l10n.conversionOpenOutput,
        onPressed: _output == null ? null : _openOutput,
        icon: const ui.GlyphIcon(flapp.AppGlyphs.resources),
      ),
    ],
    body: Padding(
      padding: EdgeInsets.only(
        top: flapp.pageContentTopInset,
        bottom: 16 + context.bottomInset,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Keep the same compact breakpoint as the padded workspace had.
          final contentWidth = constraints.maxWidth - 40;
          final compact = contentWidth < 680;
          final content = [
            Expanded(child: _queue(compact)),
            const SizedBox(height: 12),
            _configuration(compact),
          ];
          // At short window heights the whole workspace scrolls; the file queue
          // remains independently scrollable and keeps a useful minimum height.
          if (constraints.maxHeight < (compact ? 560 : 420)) {
            return SingleChildScrollView(
              padding: ui.Scrollbar.pageContentPadding(context, horizontal: 20),
              child: SizedBox(
                height: compact ? 660 : 540,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: content,
                ),
              ),
            );
          }
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: content,
            ),
          );
        },
      ),
    ),
  );

  Widget _queue(bool compact) => DropTarget(
    enable: !_busy,
    onDragEntered: (_) => setState(() => _dragging = true),
    onDragExited: (_) => setState(() => _dragging = false),
    onDragDone: (details) => _addPaths(details.files.map((file) => file.path)),
    child: Stack(
      fit: StackFit.expand,
      children: [
        ui.Card(
          inert: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 14, 12),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 10,
                  children: [
                    Text(
                      _visibleInputs.isEmpty
                          ? context.l10n.conversionInput
                          : context.l10n.fileCount('${_visibleInputs.length}'),
                      style: AppTextStyle.subheadline.of(context),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        flapp.ActionButton(
                          key: const ValueKey('conversion-pick-files'),
                          glyph: flapp.AppGlyphs.importFile,
                          label: context.l10n.conversionAddFiles,
                          onPressed: _busy ? null : _pickFiles,
                        ),
                        flapp.ActionButton(
                          key: const ValueKey('conversion-pick-folder'),
                          glyph: flapp.AppGlyphs.resources,
                          label: context.l10n.conversionAddFolder,
                          onPressed: _busy ? null : () => _pickFolder(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 1,
                child: ColoredBox(
                  color: context.colorScheme.outlineVariant.withValues(
                    alpha: .45,
                  ),
                ),
              ),
              Expanded(
                child: _scanning && _visibleInputs.isEmpty
                    ? const Center(child: ui.ActivityIndicator.page())
                    : _visibleInputs.isEmpty
                    ? ui.NullStatus(
                        illustration: _ks
                            ? flapp.AppIllustration.lua
                            : flapp.AppIllustration.data,
                        label: context.l10n.conversionDropFiles,
                        description: _ks
                            ? context.l10n.conversionKsHint
                            : context.l10n.conversionLuaVdfHint,
                      )
                    : ui.Scrollbar(
                        controller: _scroll,
                        child: ui.KeyedAnimatedList<ConversionInput>(
                          controller: _scroll,
                          items: _visibleInputs,
                          keyOf: (item) => item.path,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          duration: context.motionDuration(ui.commonDuration),
                          itemBuilder: (context, input) =>
                              _fileRow(input, compact),
                        ),
                      ),
              ),
              SizedBox(
                height: 4,
                child: _scanning || _task != null
                    ? ListenableBuilder(
                        listenable: widget.tasks,
                        builder: (context, _) => ui.LinearProgressIndicator(
                          value: _scanning ? null : _task?.task.progress,
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
        if (_dragging)
          IgnorePointer(
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: ui.AppShape.md.copyWith(
                  side: BorderSide(
                    color: context.colorScheme.primary,
                    width: 2,
                  ),
                ),
                color: context.colorScheme.primaryContainer.withValues(
                  alpha: .92,
                ),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ui.GlyphIcon(
                      flapp.AppGlyphs.importFile,
                      size: 48,
                      color: context.colorScheme.onPrimaryContainer,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.l10n.conversionDropFiles,
                      style: AppTextStyle.headline
                          .of(context)
                          .copyWith(
                            color: context.colorScheme.onPrimaryContainer,
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );

  String _resultError(ConversionResult result) => switch (result.errorCode) {
    'output_exists' => context.l10n.conversionOutputExists,
    'source_output_same' => context.l10n.conversionSourceEqualsOutput,
    'invalid_content' => context.l10n.conversionInvalidContent,
    'script_error' => context.l10n.conversionDecryptFailed,
    'source_delete_failed' => context.l10n.conversionSourceDeleteFailed,
    _ => result.error ?? context.l10n.conversionInvalidContent,
  };

  Widget _fileRow(ConversionInput input, bool compact) {
    final result = _results[input.path];
    final extension = _ks || p.extension(input.path).toLowerCase() != '.lua'
        ? '.lua'
        : '.vdf';
    final target = p.setExtension(input.relativePath, extension);
    final stateColor = result == null
        ? context.colorScheme.onSurfaceVariant
        : result.succeeded
        ? context.colorScheme.primary
        : context.colorScheme.error;
    return Padding(
      key: ValueKey('conversion-file-${input.path}'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Row(
        children: [
          ui.GlyphIcon(
            result == null
                ? flapp.AppGlyphs.profiles
                : result.succeeded
                ? flapp.AppGlyphs.checkCircle
                : flapp.AppGlyphs.error,
            size: 24,
            color: stateColor,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Tooltip(
                  message: input.path,
                  child: Text(
                    input.relativePath,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.body.of(context),
                  ),
                ),
                const SizedBox(height: 4),
                Tooltip(
                  message:
                      result?.output ??
                      (result != null ? _resultError(result) : target),
                  child: Text(
                    result == null
                        ? '→ $target'
                        : result.succeeded
                        ? context.l10n.conversionSaved(target)
                        : _resultError(result),
                    maxLines: compact ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: stateColor),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: context.l10n.remove,
            onPressed: _busy
                ? null
                : () => setState(() {
                    _inputs = _inputs
                        .where((item) => item.path != input.path)
                        .toList();
                    _results.remove(input.path);
                    _deletedSources.remove(input.path);
                  }),
            icon: const ui.GlyphIcon(flapp.AppGlyphs.close, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _configuration(bool compact) => ui.Card(
    inert: true,
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const ui.GlyphIcon(flapp.AppGlyphs.resources, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.destinationLabel,
                    style: AppTextStyle.caption1.of(context),
                  ),
                  const SizedBox(height: 3),
                  Tooltip(
                    message: _output ?? context.l10n.chooseOutputFolder,
                    child: Text(
                      _output ?? context.l10n.chooseOutputFolder,
                      style: AppTextStyle.subheadline.of(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            flapp.ActionButton(
              key: const ValueKey('conversion-output'),
              label: context.l10n.conversionChooseFolder,
              onPressed: _busy ? null : () => _pickFolder(output: true),
            ),
          ],
        ),
        if (!_ks) ...[
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final appId = Row(
                children: [
                  Text(
                    context.l10n.appidOptional,
                    style: AppTextStyle.footnote.of(context),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppIdPickerField(
                      controller: _appId,
                      hintText: context.l10n.conversionAutoAppId,
                      keyboardType: TextInputType.number,
                      enabled: !_busy,
                      onChanged: (_) => setState(() {
                        _results.clear();
                      }),
                    ),
                  ),
                ],
              );
              final pins = Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.conversionKeepManifests,
                      style: AppTextStyle.subheadline.of(context),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ui.Switch(
                    value: _pins,
                    onChanged: _busy
                        ? null
                        : (value) => setState(() {
                            _pins = value;
                            _results.clear();
                          }),
                  ),
                ],
              );
              return compact
                  ? Column(children: [appId, const SizedBox(height: 10), pins])
                  : Row(
                      children: [
                        Expanded(child: appId),
                        const SizedBox(width: 32),
                        Expanded(child: pins),
                      ],
                    );
            },
          ),
        ],
        const SizedBox(height: 14),
        SizedBox(
          height: 1,
          child: ColoredBox(
            color: context.colorScheme.outlineVariant.withValues(alpha: .45),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _ks
                  ? Wrap(
                      spacing: 24,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _conversionSwitch(
                          key: const ValueKey('conversion-delete-source'),
                          label: context.l10n.conversionDeleteKs,
                          value: _deleteSource,
                          onChanged: (value) =>
                              setState(() => _deleteSource = value),
                        ),
                        _conversionSwitch(
                          key: const ValueKey('conversion-overwrite'),
                          label: context.l10n.conversionForceOverwrite,
                          value: _overwrite,
                          onChanged: (value) =>
                              setState(() => _overwrite = value),
                        ),
                      ],
                    )
                  : Text(
                      _results.isEmpty
                          ? context.l10n.conversionPreserveSources
                          : context.l10n.conversionSummary(
                              '${_results.values.where((r) => r.succeeded).length}',
                              '${_results.values.where((r) => !r.succeeded).length}',
                            ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.footnote
                          .of(context)
                          .copyWith(
                            color: context.colorScheme.onSurfaceVariant,
                          ),
                    ),
            ),
            const SizedBox(width: 16),
            SizedBox(
              width: 112,
              height: ui.TonalButtonSize.bar.button,
              child: _task != null
                  ? ui.TonalButton(
                      size: ui.TonalButtonSize.bar,
                      label: context.l10n.cancel,
                      onPressed: () => widget.tasks.cancel(_task!.task.id),
                    )
                  : ui.TonalButton(
                      key: const ValueKey('conversion-convert'),
                      size: ui.TonalButtonSize.bar,
                      glyph: flapp.AppGlyphs.swap,
                      label: context.l10n.convert,
                      onPressed: _busy || _output == null || _pending.isEmpty
                          ? null
                          : _convert,
                    ),
            ),
          ],
        ),
        if (_ks)
          Visibility(
            visible: _results.isNotEmpty,
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                context.l10n.conversionSummary(
                  '${_results.values.where((r) => r.succeeded).length}',
                  '${_results.values.where((r) => !r.succeeded).length}',
                ),
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: context.colorScheme.onSurfaceVariant),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
      ],
    ),
  );

  Widget _conversionSwitch({
    required Key key,
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) => MergeSemantics(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: AppTextStyle.subheadline.of(context)),
        const SizedBox(width: 12),
        ui.Switch(key: key, value: value, onChanged: _busy ? null : onChanged),
      ],
    ),
  );
}
