import 'package:flapp_ui/flapp_ui.dart' as flapp;

// SPDX-License-Identifier: GPL-3.0-only
import 'dart:async';
import 'dart:io';

import 'package:flapp_ui/feedback.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../core/game_launch_mode.dart';
import '../core/release_repository_client.dart';
import '../core/task_center.dart';
import '../features/cloud/remote/remote_store.dart';
import '../features/multiplayer/multiplayer_service.dart';
import '../features/multiplayer/plugin_installer.dart';
import '../features/patching/cw_authorization.dart';
import '../features/patching/goldberg_capabilities.dart';
import '../features/patching/offline_patch_backup.dart';
import '../features/patching/offline_patch_config.dart';
import '../features/patching/offline_patch_service.dart';
import '../features/patching/steamless_service.dart';
import '../features/steam/steam_purification_service.dart';
import '../l10n/localization.dart';

final appFeedbackKey = GlobalKey<flapp.StatusManagerState>();

void showAppFeedback(
  BuildContext context,
  String text, {
  flapp.MessageLevel level = flapp.MessageLevel.info,
  flapp.MessageActionState? actionState,
}) {
  final manager =
      flapp.FeedbackScope.maybeOf(context) ?? appFeedbackKey.currentState;
  manager?.message(text, level: level, actionState: actionState);
}

void showAppSuccess(BuildContext context, String text) =>
    showAppFeedback(context, text, level: flapp.MessageLevel.success);

String appErrorText(BuildContext context, Object error) {
  final texts = context.l10n;
  if (error is TaskCancelled) return texts.operationCancelled;
  if (error is PluginInstallError) return error.message(texts);
  if (error case MultiplayerFailure(message: final message?)) return message;
  if (error is TaskExclusiveException) return texts.storageChangeBlockedByTasks;
  if (error is RepositoryRateLimitedException) {
    return texts.repositoryRequestRateLimited;
  }
  if (error is RepositoryAccessException &&
      (error.cause is IOException || error.cause is TimeoutException)) {
    return texts.connectionFailedRetry;
  }
  if (error is GameLaunchException) {
    return switch (error.failure) {
      GameLaunchFailure.executableMissing => texts.gameExecutableMissing,
      GameLaunchFailure.invalidExecutable => texts.gameLaunchInvalidExecutable,
      GameLaunchFailure.invalidArguments => texts.gameLaunchInvalidArguments,
      GameLaunchFailure.steamNotReady => texts.steamNotReady,
    };
  }
  if (error is SocketException || error is TimeoutException) {
    return texts.connectionFailedRetry;
  }
  if (error is FileSystemException) return texts.fileOperationFailedHint;
  if (error is CwAuthorizationException) {
    return switch (error.failure) {
      CwAuthorizationFailure.decrypt => texts.ticketCwDecryptFailed,
      CwAuthorizationFailure.unsupportedVersion =>
        texts.ticketCwUnsupportedVersion,
      CwAuthorizationFailure.invalidFile => texts.ticketCwInvalidFile,
    };
  }
  if (error is SteamPurificationException) {
    return switch (error.code) {
      'invalidDirectory' => texts.steamPurificationInvalidDirectory,
      'restoreFailed' => texts.steamPurificationRestoreFailed,
      _ => texts.operationFailedDetails,
    };
  }
  if (error is OfflinePatchConfigException) {
    return texts.offlinePatchInvalidConfiguration;
  }
  if (error is GoldbergUnsupportedFeatureException) {
    return texts.offlinePatchUnsupportedFeature;
  }
  if (error is OfflinePatchBackupException) {
    return switch (error.code) {
      'restoreLan' => texts.gameLaunchLanRestoreFailed,
      'busy' => texts.offlinePatchBusy,
      'invalidDirectory' => texts.offlinePatchInvalidDirectory,
      _ => texts.offlinePatchInvalidBackup,
    };
  }
  if (error is SteamlessException) {
    return switch (error.code) {
      'notInstalled' => texts.offlinePatchSteamlessPackages,
      'invalidDirectory' => texts.offlinePatchInvalidDirectory,
      'invalidExecutable' => texts.offlinePatchInvalidExecutable,
      'invalidOutput' => texts.offlinePatchInvalidUnpackedOutput,
      'sourceChanged' => texts.offlinePatchSourceChanged,
      _ => texts.offlinePatchToolFailed,
    };
  }
  if (error is OfflinePatchException) {
    return switch (error.code) {
      'busy' => texts.offlinePatchBusy,
      'notInstalled' => texts.offlinePatchToolMissing,
      'invalidRelease' => texts.offlinePatchInvalidRelease,
      'invalidArchive' => texts.offlinePatchInvalidArchive,
      'unsupportedRelease' => texts.offlinePatchUnsupportedRelease,
      'downloadFailed' => texts.offlinePatchDownloadFailed,
      'toolFailed' => texts.offlinePatchToolFailed,
      'invalidDirectory' => texts.offlinePatchInvalidDirectory,
      'invalidInstallation' => texts.offlinePatchInstallationInvalid,
      'invalidConfig' => texts.offlinePatchInvalidConfiguration,
      'steamApiMissing' => texts.offlinePatchSteamApiMissing,
      'executableRequired' => texts.offlinePatchExecutableRequired,
      'invalidExecutable' => texts.offlinePatchInvalidExecutable,
      'invalidPe' || 'unsupportedArchitecture' => texts.offlinePatchInvalidPe,
      'invalidBackup' => texts.offlinePatchInvalidBackup,
      'openFailed' => texts.offlinePatchOpenFailed,
      _ => texts.operationFailedDetails,
    };
  }
  if (error is RemoteStoreException) {
    return switch (error.statusCode) {
      401 || 403 => texts.remoteCredentialsRejected,
      404 => texts.remoteLocationMissing,
      _ => texts.remoteOperationFailedHint,
    };
  }
  final message = error is FormatException
      ? error.message
      : error is StateError
      ? error.message
      : '$error';
  // Localized validation messages keep their actionable wording. Technical
  // exceptions remain available through Details instead of becoming UI copy.
  if (error is String || RegExp(r'[\u4e00-\u9fff]').hasMatch(message)) {
    return message;
  }
  return error is FormatException
      ? texts.invalidInputHint
      : texts.operationFailedDetails;
}

void showAppError(BuildContext context, Object error) {
  final text = appErrorText(context, error);
  final details = '$error';
  showAppFeedback(
    context,
    text,
    level: error is TaskCancelled
        ? flapp.MessageLevel.info
        : flapp.MessageLevel.error,
    actionState: error is TaskCancelled || text == details
        ? null
        : flapp.MessageActionState(
            actionText: context.l10n.details,
            action: () => _showErrorDetails(
              context,
              title: context.l10n.operationFailed,
              message: details,
            ),
          ),
  );
}

Future<void> _showErrorDetails(
  BuildContext context, {
  required String title,
  required String message,
}) => prism.showFloatingDialog<void>(
  context: context,
  child: Builder(
    builder: (dialogContext) => prism.AlertDialog(
      title: title,
      actions: [
        prism.TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(dialogContext.l10n.confirm),
        ),
      ],
      child: prism.SelectableText(message),
    ),
  ),
);
