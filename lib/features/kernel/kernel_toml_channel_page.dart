import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../core/steam_process_actions.dart';
import '../../core/task_center.dart';
import '../../app/presentation/dialogs.dart';
import '../tasks/progress_task_activity.dart';

import 'package:prism_ui/context.dart';
import 'package:fl_steam_lua/l10n/localization.dart';

import '../steam/steam_close_action.dart';
import 'kernel_service.dart';
import 'kernel_toml_build_sheet.dart';
import 'kernel_toml_sheet.dart';

const _customRepository = '__custom__';

class KernelTomlChannelPage extends StatefulWidget {
  const KernelTomlChannelPage({
    super.key,
    required this.service,
    required this.tasks,
    this.steamProcess,
  });

  final KernelService service;
  final TaskCenter tasks;
  final SteamProcessActions? steamProcess;

  @override
  State<KernelTomlChannelPage> createState() => _KernelTomlChannelPageState();
}

class _KernelTomlChannelPageState extends State<KernelTomlChannelPage> {
  bool _busy = false;

  Future<void> _editSource() async {
    final saved = await ui.showFormSheet<bool>(
      context: context,
      builder: (_) => _KernelTomlSourceForm(service: widget.service),
    );
    if (saved == true && mounted) {
      setState(() {});
      appui.showAppSuccess(context, context.l10n.operationCompleted);
    }
  }

  Future<void> _download() async {
    final texts = context.l10n;
    setState(() => _busy = true);
    try {
      final info = await widget.tasks.run(
        texts.steamCompatibilityDetectVersion,
        (_) => widget.service.detectSteamDllInfo(),
      );
      if (!mounted) return;
      setState(() => _busy = false);
      if (info == null) {
        appui.showAppError(context, texts.selectYourSteamFolderInSettingsFirst);
        return;
      }
      final confirmed = await showKernelTomlPreviewSheet(
        context: context,
        info: info,
      );
      if (confirmed != true || !mounted) return;
      final steam = widget.steamProcess;
      if (steam != null && !await confirmAndStopSteam(context, steam)) return;
      if (!mounted) return;
      Future<List<TomlFetchResult>> fetch() async {
        setState(() => _busy = true);
        try {
          return await widget.tasks.run(
            texts.fetchSteamSignatures,
            (task) => widget.service.fetchTomlFiles(context: task, info: info),
            activity: ProgressTaskActivity.download,
          );
        } finally {
          if (mounted) setState(() => _busy = false);
        }
      }

      List<TomlFetchResult> results;
      try {
        results = await fetch();
      } on SteamRunningException {
        if (steam == null || !mounted) rethrow;
        if (!await confirmAndStopSteam(context, steam)) return;
        if (!mounted) return;
        results = await fetch();
      }
      if (!mounted) return;
      if (results.every((result) => result.success)) {
        appui.showAppSuccess(context, texts.operationCompleted);
      }
      await showKernelTomlResultSheet(context: context, results: results);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openLocalBuild() => showLocalTomlBuildSheet(
    context: context,
    service: widget.service,
    steamProcess: widget.steamProcess,
  );

  Future<void> _deleteSignatures() async {
    final texts = context.l10n;
    final confirmed = await AppDialogs.confirm(
      context,
      title: texts.deleteSteamSignatures,
      message: texts.deleteSteamSignaturesConfirmation,
      confirmText: texts.delete,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final steam = widget.steamProcess;
      if (steam != null && !await confirmAndStopSteam(context, steam)) return;
      if (!mounted) return;
      final count = await widget.tasks.run(
        texts.deleteSteamSignatures,
        (task) => widget.service.clearSteamSignatures(context: task),
      );
      if (mounted) {
        appui.showAppSuccess(context, texts.steamSignaturesDeleted(count));
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.service.tomlChannelSettings;
    final sourceLayout = source.mode == KernelTomlChannelMode.directory
        ? source.channel
        : context.l10n.channelFormatBranch;
    return flapp.AppScaffold(
      title: context.l10n.steamClientDataChannel,
      isLoading: _busy,
      body: ListView(
        padding: ui.Scrollbar.pageContentPadding(
          context,
          top: flapp.pageContentTopInset,
          bottom: 20 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          ui.generateSection(
            items: [
              ui.DecorationListItem(
                key: const ValueKey('steam-compatibility-source'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.link),
                title: Text(context.l10n.steamCompatibilityDataSource),
                subtitle: Text('${source.repository} · $sourceLayout'),
                onPressed: _busy ? null : _editSource,
                trailing: const ui.GlyphIcon(
                  flapp.AppGlyphs.chevronForward,
                  size: 18,
                ),
              ),
            ],
          ),
          ui.generateSection(
            title: context.l10n.steamCompatibilityActions,
            items: [
              ui.DecorationListItem(
                key: const ValueKey('steam-compatibility-download'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.cloudDownload),
                title: Text(context.l10n.fetchSteamSignatures),
                subtitle: Text(
                  context.l10n.steamCompatibilityDownloadDescription,
                ),
                onPressed: _busy ? null : _download,
                trailing: const ui.GlyphIcon(
                  flapp.AppGlyphs.chevronForward,
                  size: 18,
                ),
              ),
              ui.DecorationListItem(
                key: const ValueKey('steam-compatibility-local-build'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.wrench),
                title: Text(context.l10n.localTemporaryBuild),
                subtitle: Text(context.l10n.localTemporaryBuildDescription),
                onPressed: _busy ? null : _openLocalBuild,
                trailing: const ui.GlyphIcon(
                  flapp.AppGlyphs.chevronForward,
                  size: 18,
                ),
              ),
              ui.DecorationListItem(
                key: const ValueKey('steam-compatibility-delete-signatures'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.delete),
                title: Text(context.l10n.deleteSteamSignatures),
                subtitle: Text(context.l10n.deleteSteamSignaturesDescription),
                onPressed: _busy ? null : _deleteSignatures,
                trailing: const ui.GlyphIcon(
                  flapp.AppGlyphs.chevronForward,
                  size: 18,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KernelTomlSourceForm extends StatefulWidget {
  const _KernelTomlSourceForm({required this.service});

  final KernelService service;

  @override
  State<_KernelTomlSourceForm> createState() => _KernelTomlSourceFormState();
}

class _KernelTomlSourceFormState extends State<_KernelTomlSourceForm> {
  final _repository = TextEditingController();
  final _channel = TextEditingController();
  late String _repositoryChoice;
  String _customRepositoryValue = '';
  KernelTomlChannelMode _mode = KernelTomlChannelMode.branch;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final value = widget.service.tomlChannelSettings;
    _repository.text = value.repository;
    _channel.text = value.channel;
    final preset = kernelTomlChannelRepositories.contains(value.repository);
    _repositoryChoice = preset ? value.repository : _customRepository;
    if (!preset) _customRepositoryValue = value.repository;
    _mode = value.mode;
  }

  @override
  void dispose() {
    _repository.dispose();
    _channel.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final repository = _repositoryChoice == _customRepository
        ? _repository.text.trim()
        : _repositoryChoice;
    final channel = _channel.text.trim();
    if (repository.isEmpty || channel.isEmpty) {
      appui.showAppError(context, context.l10n.kernelRepositoryHint);
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.service.saveTomlChannelSettings(
        KernelTomlChannelSettings(
          repository: repository,
          channel: channel,
          mode: _mode,
        ),
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _selectRepository(String? value) {
    if (value == null) return;
    setState(() {
      if (_repositoryChoice == _customRepository) {
        _customRepositoryValue = _repository.text;
      }
      _repositoryChoice = value;
      _repository.text = value == _customRepository
          ? _customRepositoryValue
          : value;
    });
  }

  @override
  Widget build(BuildContext context) {
    final custom = _repositoryChoice == _customRepository;
    return flapp.FormPage(
      key: const ValueKey('steam-compatibility-source-form'),
      title: context.l10n.steamCompatibilityDataSource,
      saving: _saving,
      onSave: _save,
      children: [
        ui.generateSection(
          items: [
            flapp.FormRowSelect<String>(
              key: const ValueKey('steam-compatibility-repository'),
              title: context.l10n.channelRepository,
              value: _repositoryChoice,
              options: [
                for (final repository in kernelTomlChannelRepositories)
                  (
                    repository,
                    repository == kernelDefaultTomlRepository
                        ? '$repository · ${context.l10n.defaultRepository}'
                        : repository,
                  ),
                (_customRepository, context.l10n.customRepository),
              ],
              onChanged: _saving ? (_) {} : _selectRepository,
            ),
            AnimatedSize(
              duration: context.motionDuration(
                const Duration(milliseconds: 220),
              ),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: custom
                  ? ui.FadeBox(
                      child: flapp.FormRow(
                        title: context.l10n.channelRepository,
                        trailing: flapp.FormRowTextField(
                          key: const ValueKey(
                            'steam-compatibility-custom-repository',
                          ),
                          controller: _repository,
                          keyboardType: TextInputType.url,
                          hintText: context.l10n.kernelRepositoryHint,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            if (_mode == KernelTomlChannelMode.directory)
              flapp.FormRow(
                title: context.l10n.channelName,
                trailing: flapp.FormRowTextField(
                  key: const ValueKey('steam-compatibility-branch'),
                  controller: _channel,
                  hintText: 'main',
                ),
              ),
            flapp.FormRowSelect<KernelTomlChannelMode>(
              key: const ValueKey('steam-compatibility-format'),
              title: context.l10n.channelFormat,
              value: _mode,
              options: [
                (
                  KernelTomlChannelMode.branch,
                  context.l10n.channelFormatBranch,
                ),
                (
                  KernelTomlChannelMode.directory,
                  context.l10n.channelFormatDirectory,
                ),
              ],
              onChanged: _saving
                  ? (_) {}
                  : (value) {
                      if (value != null) setState(() => _mode = value);
                    },
            ),
          ],
          footer: context.l10n.kernelChannelDescription,
        ),
      ],
    );
  }
}
