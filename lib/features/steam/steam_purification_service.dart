import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../core/resource_coordinator.dart';
import '../../core/steam_process_actions.dart';
import '../../core/task_center.dart';
import '../../l10n/localization.dart';
import '../cloud/cloud_service.dart';
import '../kernel/kernel_service.dart';
import '../library/library_service.dart';
import '../library/lua_directories.dart';
import 'steam_purification_files.dart';

enum SteamPurificationStep {
  closeSteam,
  cleanFiles,
  restoreComponents,
  startSteam,
}

class SteamPurificationException implements Exception {
  const SteamPurificationException(this.code, this.cause);

  final String code;
  final Object cause;

  @override
  String toString() => 'SteamPurificationException($code): $cause';
}

class SteamPurificationResult {
  const SteamPurificationResult({
    required this.deletedCount,
    required this.skippedCount,
  });

  final int deletedCount, skippedCount;
}

class SteamPurificationService extends ChangeNotifier {
  SteamPurificationService({
    required this.kernel,
    required this.cloud,
    required this.library,
    SteamProcessActions? steam,
    this.files = const SteamPurificationFiles(),
    this.stoolPath,
  }) : _steam = steam ?? library.processActions;

  final KernelService kernel;
  final CloudService cloud;
  final LibraryService library;
  final SteamProcessActions _steam;
  final SteamPurificationFiles files;
  final String? stoolPath;
  bool busy = false;
  SteamPurificationStep? activeStep;
  String message = '';
  bool _disposed = false;

  Future<SteamPurificationResult> run({TaskContext? context}) async {
    if (busy) throw const TaskExclusiveException();
    busy = true;
    _notify();
    try {
      final steamRoot = kernel.steamRoot;
      final installRoot = kernel.installRoot;
      final installMode = kernel.installMode;
      final texts = localizationsFor(kernel.settings.language);
      void checkLocation() {
        if (!LuaDirectories.samePath(steamRoot, kernel.steamRoot) ||
            !LuaDirectories.samePath(installRoot, kernel.installRoot) ||
            installMode != kernel.installMode) {
          throw StateError(texts.kernelInstallationChanged);
        }
      }

      // Purification replaces the client while the core, Lua, plugin and
      // settings services share its files and their own named resources.
      final result = await ResourceCoordinator.shared.run(
        [ResourceAccess.write(ResourceScope.application())],
        () {
          checkLocation();
          return _run(context);
        },
      );
      context?.checkCancelled();
      checkLocation();

      final controls = await library.readSteamUpdateControl();
      if (controls.disableUpdateCheck || controls.disableForcedUpdate) {
        await library.setSteamUpdateControl(const SteamUpdateControlSettings());
      }
      context?.checkCancelled();
      checkLocation();
      _report(SteamPurificationStep.startSteam, texts.startSteam, context);
      await _steam.start();
      final summary = texts.steamPurificationCompleted(
        result.deletedCount,
        result.skippedCount,
      );
      context?.setResultSummary(summary);
      context?.report(summary, 1);
      return result;
    } on SteamPurificationFileException catch (error) {
      throw SteamPurificationException('invalidDirectory', error);
    } on TaskCancelled {
      if (activeStep == SteamPurificationStep.restoreComponents) {
        await library.readSteamUpdateControl();
      }
      rethrow;
    } finally {
      busy = false;
      activeStep = null;
      message = '';
      _notify();
    }
  }

  Future<SteamPurificationResult> _run(TaskContext? context) async {
    context?.checkCancelled();
    final texts = localizationsFor(kernel.settings.language);
    final steamRoot = kernel.steamRoot;
    final installRoot = kernel.installRoot;
    final protected = [
      kernel.paths.root,
      kernel.paths.defaultRoot,
      if (kernel.installMode == KernelInstallMode.dedicatedDirectory)
        installRoot,
      p.join(installRoot, 'opensteamtool'),
      p.join(installRoot, 'tomls'),
      ...LuaDirectories(steamRoot, configRoot: installRoot).loadOrder,
      ...await cloud.purificationProtectedPaths(),
    ];
    final plan = await files.prepare(
      steamPath: steamRoot,
      protectedPaths: protected,
      stoolPath: stoolPath,
    );
    context?.checkCancelled();
    _report(SteamPurificationStep.closeSteam, texts.stopSteam, context);
    await _steam.stop();
    context?.checkCancelled();
    if (await _steam.isRunning()) throw const SteamRunningException();

    final kernelSnapshot = await kernel.preparePurification(context: context);
    final cloudSnapshot = await cloud.preparePluginPurification(
      context: context,
    );
    context?.checkCancelled();

    late SteamPurificationFileResult cleaned;
    try {
      _report(
        SteamPurificationStep.cleanFiles,
        texts.steamPurificationCleaning,
        context,
      );
      cleaned = await files.clean(plan, context: context);
    } finally {
      _report(
        SteamPurificationStep.restoreComponents,
        texts.steamPurificationRestoring,
        context,
      );
      // Cancellation may arrive after a core DLL was removed. Finish restoring
      // the captured components before observing cancellation or restarting.
      await _restore(kernelSnapshot, cloudSnapshot, context);
    }
    return SteamPurificationResult(
      deletedCount: cleaned.deletedCount,
      skippedCount: cleaned.skippedCount,
    );
  }

  Future<void> _restore(
    KernelPurificationSnapshot? kernelSnapshot,
    CloudPluginPurificationSnapshot? cloudSnapshot,
    TaskContext? context,
  ) async {
    Object? failure;
    if (kernelSnapshot != null) {
      try {
        await kernel.restorePurification(kernelSnapshot);
      } catch (error) {
        failure = error;
        context?.log('$error');
      }
    }
    if (cloudSnapshot != null) {
      try {
        await cloud.restorePluginPurification(cloudSnapshot);
      } catch (error) {
        failure ??= error;
        context?.log('$error');
      }
    }
    if (failure != null) {
      throw SteamPurificationException('restoreFailed', failure);
    }
  }

  void _report(SteamPurificationStep step, String text, TaskContext? context) {
    activeStep = step;
    message = text;
    context?.report(text, step.index / SteamPurificationStep.values.length);
    context?.log(text);
    _notify();
  }

  void _notify() {
    if (!_disposed) {
      ResourceCoordinator.shared.publish(notifyListeners);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
