import 'package:flutter/foundation.dart';

import '../../core/steam_process_actions.dart';
import '../../core/task_center.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../cloud/cloud_service.dart';
import 'kernel_service.dart';

enum KernelSetupStep {
  kernelInstall,
  kernelEnable,
  cloudInstall,
  steam760,
  cloudEnable,
}

enum KernelSetupStepStatus { pending, running, complete, skipped, failed }

class KernelSetupSnapshot {
  const KernelSetupSnapshot({
    this.kernelInstalled = false,
    this.kernelEnabled = false,
    this.cloudInstalled = false,
    this.cloudEnabled = false,
    this.steam760Selected = false,
    this.supportsSteam760 = false,
    this.kernelVersion,
    this.cloudVersion,
  });

  final bool kernelInstalled, kernelEnabled, cloudInstalled, cloudEnabled;
  final bool steam760Selected, supportsSteam760;
  final String? kernelVersion, cloudVersion;

  bool skipped(KernelSetupStep step) =>
      step == KernelSetupStep.steam760 && cloudInstalled && !supportsSteam760;

  bool completed(KernelSetupStep step) => switch (step) {
    KernelSetupStep.kernelInstall => kernelInstalled,
    KernelSetupStep.kernelEnable => kernelInstalled && kernelEnabled,
    KernelSetupStep.cloudInstall => cloudInstalled,
    KernelSetupStep.steam760 => steam760Selected,
    KernelSetupStep.cloudEnable => cloudInstalled && cloudEnabled,
  };
}

abstract interface class KernelSetupBackend {
  Future<KernelSetupSnapshot> inspect();
  Future<void> perform(KernelSetupStep step, {TaskContext? context});
}

class KernelSetupService extends ChangeNotifier {
  KernelSetupService({
    required KernelService kernel,
    required CloudService cloud,
    required SteamProcessActions steam,
  }) : this.withBackend(
         _InstalledKernelSetup(kernel: kernel, cloud: cloud, steam: steam),
         language: () => kernel.settings.language,
       );

  KernelSetupService.withBackend(this._backend, {String Function()? language})
    : _language = language ?? (() => 'en');

  final KernelSetupBackend _backend;
  final String Function() _language;
  final Map<KernelSetupStep, KernelSetupStepStatus> _states = {
    for (final step in KernelSetupStep.values)
      step: KernelSetupStepStatus.pending,
  };
  KernelSetupSnapshot snapshot = const KernelSetupSnapshot();
  KernelSetupStep? activeStep;
  Object? error;
  bool busy = false;

  KernelSetupStepStatus statusOf(KernelSetupStep step) => _states[step]!;
  int get completedCount => KernelSetupStep.values
      .where((step) => statusOf(step) == KernelSetupStepStatus.complete)
      .length;
  int get stepCount =>
      KernelSetupStep.values.where((step) => !snapshot.skipped(step)).length;
  bool get complete => completedCount == stepCount;
  bool canRun(KernelSetupStep step) => !busy && _prerequisitesMet(step);

  bool _prerequisitesMet(KernelSetupStep step) => switch (step) {
    KernelSetupStep.kernelInstall => true,
    KernelSetupStep.kernelEnable => snapshot.kernelInstalled,
    KernelSetupStep.cloudInstall =>
      snapshot.kernelInstalled && snapshot.kernelEnabled,
    KernelSetupStep.steam760 =>
      snapshot.cloudInstalled && snapshot.supportsSteam760,
    KernelSetupStep.cloudEnable =>
      snapshot.completed(KernelSetupStep.kernelEnable) &&
          snapshot.cloudInstalled &&
          (!snapshot.steam760Selected || snapshot.supportsSteam760),
  };

  Future<void> refresh() async {
    if (busy) return;
    await _inspect();
    error = null;
    notifyListeners();
  }

  Future<void> _inspect() async {
    snapshot = await _backend.inspect();
    for (final step in KernelSetupStep.values) {
      if (step == activeStep) continue;
      _states[step] = snapshot.skipped(step)
          ? KernelSetupStepStatus.skipped
          : snapshot.completed(step)
          ? KernelSetupStepStatus.complete
          : KernelSetupStepStatus.pending;
    }
  }

  Future<void> runStep(KernelSetupStep step, {TaskContext? context}) =>
      _run([step], context: context);

  Future<void> runAll({TaskContext? context}) =>
      _run(KernelSetupStep.values, context: context);

  Future<void> _run(List<KernelSetupStep> steps, {TaskContext? context}) async {
    final texts = localizationsFor(_language());
    if (busy) throw StateError(texts.setupBusy);
    busy = true;
    error = null;
    notifyListeners();
    try {
      await _inspect();
      for (final step in steps) {
        context?.checkCancelled();
        if (snapshot.skipped(step)) continue;
        activeStep = step;
        _states[step] = KernelSetupStepStatus.running;
        notifyListeners();
        try {
          if (!_prerequisitesMet(step)) {
            throw StateError(texts.setupPrerequisiteRequired);
          }
          // Install steps always look up the latest release. Other completed
          // steps need no mutation when resuming a partially finished setup.
          if (step == KernelSetupStep.kernelInstall ||
              step == KernelSetupStep.cloudInstall ||
              !snapshot.completed(step)) {
            await _backend.perform(step, context: context);
          }
          await _inspect();
          if (!snapshot.completed(step)) {
            throw StateError(texts.setupStepIncomplete);
          }
          _states[step] = KernelSetupStepStatus.complete;
        } on TaskCancelled {
          _states[step] = KernelSetupStepStatus.pending;
          rethrow;
        } catch (failure) {
          error = failure;
          _states[step] = KernelSetupStepStatus.failed;
          rethrow;
        } finally {
          activeStep = null;
          notifyListeners();
        }
      }
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}

class _InstalledKernelSetup implements KernelSetupBackend {
  _InstalledKernelSetup({
    required this.kernel,
    required this.cloud,
    required this.steam,
  });

  final KernelService kernel;
  final CloudService cloud;
  final SteamProcessActions steam;

  @override
  Future<KernelSetupSnapshot> inspect() async {
    await kernel.refreshInstallation();
    await cloud.refreshStatus();
    final plugin = await cloud.inspectPlugin();
    return KernelSetupSnapshot(
      kernelInstalled: kernel.installed.installed,
      kernelEnabled: kernel.installed.enabled,
      cloudInstalled: plugin.installed,
      cloudEnabled: plugin.enabled,
      steam760Selected: cloud.provider == 'steam760',
      supportsSteam760: cloud.supportsSteam760,
      kernelVersion: kernel.installed.version,
      cloudVersion: plugin.managedVersion ?? plugin.version,
    );
  }

  @override
  Future<void> perform(KernelSetupStep step, {TaskContext? context}) async {
    context?.checkCancelled();
    switch (step) {
      case KernelSetupStep.kernelInstall:
        await _requireStoppedSteam();
        final update = await kernel.checkLatestForSetup(context: context);
        if (update == null) {
          throw StateError(
            localizationsFor(kernel.settings.language).setupNoKernelRelease,
          );
        }
        if (!kernel.installed.installed || update.hasUpdate) {
          final result = await kernel.switchTo(
            update.package,
            context: context,
          );
          if (!result.success) throw StateError(result.message);
        }
      case KernelSetupStep.kernelEnable:
        await _requireStoppedSteam();
        await kernel.setEnabled(true);
      case KernelSetupStep.cloudInstall:
        await _requireStoppedSteam();
        final release = await cloud.refreshPluginRelease(context: context);
        final plugin = await cloud.inspectPlugin();
        final installed = await cloud.installedPluginMetadata();
        if (!plugin.installed ||
            installed?.tag != release.tag ||
            installed?.repository != release.repository.value) {
          await cloud.runMutation(
            () => cloud.installPlugin(context: context, release: release),
          );
        }
      case KernelSetupStep.steam760:
        await cloud.refreshStatus();
        if (cloud.provider == 'steam760') return;
        final existing = cloud.savedStorageProfiles
            .where((profile) => profile.provider == 'steam760')
            .firstOrNull;
        final profile =
            existing ??
            await cloud.saveStorage(
              name: localizationsFor(kernel.settings.language).cloud760Mode,
              kind: 'steam760',
              values: const {},
            );
        await cloud.activateStorage(profile.id);
      case KernelSetupStep.cloudEnable:
        await cloud.runMutation(() => cloud.enableRedirect(context: context));
    }
  }

  Future<void> _requireStoppedSteam() async {
    if (await steam.isRunning()) throw const SteamRunningException();
  }
}
