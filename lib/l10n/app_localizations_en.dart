// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get kernelResidualKeySteam => 'KeySteamTool / MoeGhost';

  @override
  String get kernelResidualKeySteamDescription =>
      'The wsock32.dll injection entry in the Steam directory (KeySteamTool / MoeGhost) conflicts with this kernel.';

  @override
  String get shortcutIconRefreshCache => 'Refresh icon cache';

  @override
  String get shortcutIconCacheRefreshed =>
      'Windows was asked to refresh its icon cache';

  @override
  String get shortcutIconInvalidSource => 'Choose an existing local folder.';

  @override
  String get shortcutIconMetadataMissing =>
      'Steam did not provide a valid game icon.';

  @override
  String get shortcutIconChanged => 'The shortcut changed. Scan again.';

  @override
  String get shortcutIconInvalidSteamPath =>
      'Set a valid Steam installation directory first.';

  @override
  String get shortcutIconTitle => 'Repair blank icons';

  @override
  String get shortcutIconDescription => 'Restore missing game shortcut icons';

  @override
  String get shortcutIconChooseFolder => 'Choose scan folder';

  @override
  String get shortcutIconScan => 'Scan shortcuts';

  @override
  String get shortcutIconRepair => 'Repair selected icons';

  @override
  String get shortcutIconInitial => 'Scan a folder for Steam shortcuts';

  @override
  String get shortcutIconNoIssues => 'No shortcuts need repair';

  @override
  String get shortcutIconMissing => 'Missing icon';

  @override
  String get shortcutIconInvalid => 'Invalid icon';

  @override
  String shortcutIconSummary(String count, String skipped) {
    return '$count to repair · $skipped skipped';
  }

  @override
  String shortcutIconComplete(String count, String failed) {
    return 'Repaired $count; failed $failed';
  }

  @override
  String get shortcutIconRefreshFailed =>
      'Icons were saved, but the system icon cache could not be refreshed';

  @override
  String get customStatusTitle => 'Custom status';

  @override
  String get customStatusDescription =>
      'Customize your game status in the Steam friends list';

  @override
  String get customStatusConnect => 'Connect Steam account';

  @override
  String get customStatusNonSteam => 'Non-Steam game';

  @override
  String get customStatusOwnedApp => 'Owned game';

  @override
  String get customStatusDisplayText => 'Display text';

  @override
  String get customStatusMode => 'Status type';

  @override
  String get customStatusStart => 'Go online and show status';

  @override
  String get customStatusUpdate => 'Update status';

  @override
  String get customStatusStop => 'Stop status';

  @override
  String get customStatusActive => 'Status sent';

  @override
  String get customStatusInactive => 'Inactive';

  @override
  String get customStatusConnectFirst => 'Connect an account first';

  @override
  String get customStatusSaveDraft => 'Save draft';

  @override
  String get customStatusDraftSaved => 'Draft saved';

  @override
  String get customStatusStarted => 'Status sent';

  @override
  String get customStatusStopped => 'Custom status stopped';

  @override
  String get customStatusHint =>
      'Starting brings this session online in Steam Friends. To stay invisible, save a draft. Closing the panel keeps the status active. Stopping or quitting takes this session offline.';

  @override
  String get customStatusInvalidApp => 'Enter a valid AppID';

  @override
  String get customStatusTextRequired => 'Enter display text';

  @override
  String get customStatusPlayingElsewhere =>
      'This account is playing in another session. End that game first.';

  @override
  String get customStatusLoginRequired =>
      'No usable Steam session was found. Sign in to the Steam client first.';

  @override
  String get achievementOfflineReadOnly =>
      'This item cannot be edited offline. Switch to online mode.';

  @override
  String get captionSteamRunning => 'Steam is running. Click to restart';

  @override
  String get captionSteamStopped => 'Steam is not running. Click to start';

  @override
  String get captionSteamBusy => 'Working on Steam…';

  @override
  String get captionSteamStatusFailed => 'Could not read Steam process status';

  @override
  String get achievementOfflineMode => 'Offline editing';

  @override
  String get achievementOnlineMode => 'Online editing';

  @override
  String get achievementOfflineSaved =>
      'Local achievement files saved. Steam can read these changes after restarting.';

  @override
  String get achievementSaveLocal => 'Save locally';

  @override
  String get achievementOfflineSaveHint =>
      'Updates the selected account\'s local achievement file, which Steam reads after restarting.';

  @override
  String get achievementUnknownState => 'State unknown';

  @override
  String get achievementUnknownValue => 'Value unknown';

  @override
  String get achievementOfflineLoadHint =>
      'Select a local Steam account. This game\'s achievement definitions are required; a missing state file is created only when you save.';

  @override
  String get achievementSwitchDiscardHint =>
      'Switching games, edit modes or accounts discards unsaved achievement, time and statistic changes.';

  @override
  String get achievementEditTime => 'Edit unlock time';

  @override
  String get achievementUnlockTime => 'Unlock time';

  @override
  String get achievementDate => 'Date';

  @override
  String get achievementTime => 'Time';

  @override
  String get achievementTimeFormatHint =>
      'Enter local time as YYYY-MM-DD and HH:mm:ss.';

  @override
  String get achievementInvalidTime => 'Enter a valid local date and time.';

  @override
  String get achievementClearTime => 'Clear time';

  @override
  String get achievementNoTime => 'Time not recorded';

  @override
  String get achievementDateFormat => 'YYYY-MM-DD';

  @override
  String get achievementTimeFormat => 'HH:mm:ss';

  @override
  String get customGroups => 'Groups';

  @override
  String get createGroup => 'New group';

  @override
  String get groupName => 'Group name';

  @override
  String get groupNameTaken => 'This group name is already in use.';

  @override
  String get addToGroup => 'Add to group';

  @override
  String get removeFromGroup => 'Remove from group';

  @override
  String get renameGroup => 'Rename group';

  @override
  String get deleteGroup => 'Delete group';

  @override
  String deleteGroupConfirm(String name) {
    return 'Delete the group “$name”?';
  }

  @override
  String get likedGroup => 'Favorites';

  @override
  String get emptyGroup => 'This group is empty';

  @override
  String logFilterCount(String label, int count) {
    return '$label $count';
  }

  @override
  String get liveActivities => 'Live Activities';

  @override
  String get taskPanelStyle => 'Task center style';

  @override
  String get modalBackdrop => 'Modal backdrop';

  @override
  String get modalBackdropBlurDescription =>
      'Blur the content behind the task center, Live Activities and dialogs.';

  @override
  String get stackedCards => 'Stacked cards';

  @override
  String get taskSidebar => 'Sidebar';

  @override
  String get expandedActivityCount => 'Expanded in the title bar';

  @override
  String liveActivityPosition(int position, int count) {
    return '$position of $count';
  }

  @override
  String activityProgress(int value) {
    return '$value%';
  }

  @override
  String get steamActive => 'Steam is running';

  @override
  String get steamInactive => 'Steam is not running';

  @override
  String get captionStatusChecking => 'Checking components';

  @override
  String get captionStatusReadFailed => 'Component check failed';

  @override
  String captionKernelDetails(String status) {
    return 'Core: $status';
  }

  @override
  String captionCloudDetails(String status) {
    return 'Cloud-save plugin: $status';
  }

  @override
  String get v38Configuration => 'V38 configuration';

  @override
  String get v38SectionUserGeneral => 'User settings';

  @override
  String get v38SectionUserSaves => 'Save settings';

  @override
  String get v38SectionAppGeneral => 'Game settings';

  @override
  String get v38SectionController => 'Controller';

  @override
  String get onlineFixConfiguration => 'OnlineFix configuration';

  @override
  String get onlineFixTranslateFields => 'Show fields in the app language';

  @override
  String get onlineFixShowRawFields => 'Show original field names';

  @override
  String get onlineFixSectionMain => 'Main settings';

  @override
  String get onlineFixSectionMisc => 'Other settings';

  @override
  String get onlineFixSectionInterfaces => 'Interfaces';

  @override
  String get onlineFixSectionAchievements => 'Achievements';

  @override
  String get onlineFixSectionDlc => 'DLC';

  @override
  String get onlineFixSectionHashes => 'Hashes';

  @override
  String get onlineFixFieldRealAppId => 'Real AppID';

  @override
  String get onlineFixFieldFakeAppId => 'Override AppID';

  @override
  String get onlineFixFieldBuildId => 'Build ID';

  @override
  String get onlineFixFieldInstallDir => 'Installation directory';

  @override
  String get onlineFixFieldUnlockAllDlc => 'Unlock all DLC';

  @override
  String get onlineFixFieldLanguage => 'Game language';

  @override
  String get onlineFixFieldPurchaseUnixTime => 'Purchase timestamp';

  @override
  String get onlineFixFieldEnableOverlay => 'Enable in-game overlay';

  @override
  String get onlineFixFieldExtraProtection => 'Extra protection';

  @override
  String get onlineFixFieldPhotonIntegration => 'Photon integration';

  @override
  String get onlineFixFieldEmulateTicket => 'Emulate ticket';

  @override
  String get onlineFixFieldSteamRemotePlay => 'Steam Remote Play';

  @override
  String get onlineFixInterfaceApps => 'Apps';

  @override
  String get onlineFixInterfaceUser => 'User';

  @override
  String get onlineFixInterfaceUtils => 'Utilities';

  @override
  String get onlineFixInterfaceStorage => 'Storage';

  @override
  String get onlineFixInterfaceUserStats => 'User statistics';

  @override
  String get onlineFixInterfaceFriends => 'Friends';

  @override
  String get onlineFixInterfaceUgc => 'User-generated content';

  @override
  String get onlineFixInterfaceInventory => 'Inventory';

  @override
  String get onlineFixInterfaceAppTicket => 'App ticket';

  @override
  String get onlineFixConfigurationSaved => 'OnlineFix configuration saved';

  @override
  String get onlineFixNoConfiguration => 'No OnlineFix configuration found';

  @override
  String get onlineFixNoConfigurationHint =>
      'This installation does not include OnlineFix.ini.';

  @override
  String get patchLanguagePresets => 'Common languages';

  @override
  String get onlineFixLanguageOverride => 'Override game language';

  @override
  String get patchDropArchives => 'Drop patch archives here';

  @override
  String get patchLanguageManual => 'Enter language code';

  @override
  String get patchLanguageSimplifiedChinese => 'Simplified Chinese';

  @override
  String get patchLanguageTraditionalChinese => 'Traditional Chinese';

  @override
  String get patchLanguageEnglish => 'English';

  @override
  String get patchLanguageJapanese => 'Japanese';

  @override
  String get patchLanguageKorean => 'Korean';

  @override
  String get patchLanguageFrench => 'French';

  @override
  String get patchLanguageGerman => 'German';

  @override
  String get patchLanguageSpanish => 'Spanish';

  @override
  String get patchLanguageRussian => 'Russian';

  @override
  String get patchLanguagePortuguese => 'Portuguese';

  @override
  String get patchLanguageBrazilian => 'Portuguese (Brazil)';

  @override
  String get v38ConfigurationFile => 'Configuration file';

  @override
  String get v38UseCurrentAccount => 'Write current Steam account';

  @override
  String get v38WriteAccountOnInstall => 'Write current Steam user information';

  @override
  String get v38AccountWriteHint =>
      'Writes the nickname to account_name and SteamID64 to account_steamid in configs.user.ini.';

  @override
  String get v38AccountWritten => 'Current Steam user information written';

  @override
  String get v38ConfigurationSaved => 'V38 configuration saved';

  @override
  String get v38NoConfiguration => 'No V38 configuration files found';

  @override
  String get v38NoConfigurationHint =>
      'This installation does not include configs.user.ini or configs.app.ini.';

  @override
  String get v38NoUserConfiguration =>
      'This installation plan has no writable configs.user.ini.';

  @override
  String cloudGameFiles(int count, String size) {
    return '$count files · $size';
  }

  @override
  String get cloudViewFiles => 'View files';

  @override
  String get cloudCollapse => 'Collapse';

  @override
  String get cloudCacheReset => 'Reset local CloudRedirect cache';

  @override
  String get cloudCacheResetDescription =>
      'Delete the plugin\'s local cache. The provider will synchronize again the next time Steam starts.';

  @override
  String get cloudCacheResetConfirm =>
      'The cache directories below will be cleared, including local changes that have not been uploaded. Plugin settings, provider repositories and cloud files are kept. Synchronization resumes the next time Steam starts.';

  @override
  String get cloudCacheResetComplete =>
      'Local cache reset. Synchronization resumes the next time Steam starts.';

  @override
  String get cloudCacheResetPathInvalid =>
      'Configure a valid Steam or core directory first.';

  @override
  String get cloudCacheResetPathChanged =>
      'The runtime directory changed. Review the cache reset again.';

  @override
  String get cloudCacheResetLinkedPath =>
      'The cache path contains a link and cannot be reset.';

  @override
  String get cloudCacheResetStorageOverlap =>
      'The cache directory overlaps a storage folder and cannot be reset.';

  @override
  String get languageName => 'English';

  @override
  String get quickStartBrand => 'FlSteamLua';

  @override
  String get quickStart => 'Quick start';

  @override
  String get quickStartBasics => 'Language & theme';

  @override
  String get quickStartConnection => 'Steam & downloads';

  @override
  String get quickStartComponents => 'Install components';

  @override
  String get quickStartContent => 'Content & start';

  @override
  String get setupTitle => 'Core & plugins';

  @override
  String get setupAll => 'Set up automatically';

  @override
  String get setupAllConfirm =>
      'Install the latest OpenSteamTool core and CloudRedirect plugin and enable them? Steam Cloud 760 will be selected when supported; otherwise your current storage settings will be kept. Existing core files are backed up before replacement.';

  @override
  String get setupSteam760Skipped => 'Skipped: not supported by this plugin';

  @override
  String setupProgress(int completed, int total) {
    return '$completed of $total completed';
  }

  @override
  String get setupCloudEnable => 'Enable cloud saves';

  @override
  String get setupAdvanced => 'Core settings & maintenance';

  @override
  String get setupSteam => 'Steam';

  @override
  String get setupStorage => 'Storage';

  @override
  String get setupReady => 'Configured';

  @override
  String get setupRunning => 'In progress';

  @override
  String get setupPending => 'Not configured';

  @override
  String get setupBusy => 'Setup is in progress.';

  @override
  String get setupPrerequisiteRequired =>
      'Complete the preceding setup steps first.';

  @override
  String get setupStepIncomplete =>
      'This step could not be confirmed. Check its status and retry.';

  @override
  String get setupNoKernelRelease => 'No installable core release was found.';

  @override
  String get steamPurification => 'Purify Steam';

  @override
  String get steamPurificationDescription =>
      'Clean client files and tool remnants while keeping games, saves and Lua scripts. Restore installed components and restart Steam to update.';

  @override
  String get steamPurificationConfirm =>
      'Steam will close. Client files, other tools and unprotected custom files in its installation folder will be deleted without a backup. Games, user data, account records, Lua scripts and configured cloud-save folders will be kept. Installed OpenSteamTool and CloudRedirect components will be restored, and Steam updates will be allowed before it restarts. Make sure Steam can connect to the network. Continue?';

  @override
  String get steamPurificationStart => 'Purify';

  @override
  String get steamPurificationCleaning =>
      'Cleaning Steam client files and tool remnants';

  @override
  String get steamPurificationRestoring =>
      'Restoring the installed core and plugin';

  @override
  String steamPurificationCompleted(int deleted, int skipped) {
    return 'Purification finished: $deleted removed, $skipped skipped. Steam has been launched to update the client.';
  }

  @override
  String get steamPurificationInvalidDirectory =>
      'Choose a regular Steam installation folder containing steam.exe. Linked folders and system roots cannot be purified.';

  @override
  String get steamPurificationRestoreFailed =>
      'Could not restore the installed core or plugin. Steam has not been restarted. Check the task log before reinstalling the affected component.';

  @override
  String get githubMirrorSmart => 'Smart (default)';

  @override
  String get githubMirrorSmartDescription =>
      'Available only when the effective request does not use a proxy (Dart proxy is Direct, or System mode has no enabled Windows system proxy), no active VPN virtual adapter is detected, and the public IP is in China. It probes direct GitHub, preset mirrors, and the custom mirror concurrently, then uses the fastest source. Later downloads reuse the last best source until a failed or slow download clears it for a fresh probe. Other conditions connect to GitHub directly while still following the Dart proxy above.';

  @override
  String get quickStartSkip => 'Skip setup';

  @override
  String get quickStartBack => 'Back';

  @override
  String get quickStartNext => 'Next';

  @override
  String get quickStartEnter => 'Enter app';

  @override
  String quickStartSources(int count) {
    return '$count configured sources enabled';
  }

  @override
  String quickStartStep(int current, int total) {
    return '$current / $total';
  }

  @override
  String get updateKeySubscriptions => 'Update key subscriptions';

  @override
  String keyCacheUpdateDepotSummary(
    int total,
    int added,
    int removed,
    int changed,
  ) {
    return 'Depot keys: $total total, $added added, $removed removed, $changed changed';
  }

  @override
  String keyCacheUpdateTokenSummary(
    int total,
    int added,
    int removed,
    int changed,
  ) {
    return 'App tokens: $total total, $added added, $removed removed, $changed changed';
  }

  @override
  String keyCacheUpdateSkippedSummary(int depots, int tokens) {
    return 'Skipped invalid entries: $depots depot keys, $tokens app tokens';
  }

  @override
  String launch(String value1) {
    return 'Launch $value1';
  }

  @override
  String stop(String value1) {
    return 'Stop $value1';
  }

  @override
  String get deleteLuaRecord => 'Delete Lua?';

  @override
  String get onlyThisLuaFileWillBeDeletedTheGameStaysInstalled =>
      'Only this Lua file will be deleted. The game stays installed.';

  @override
  String get cancel => 'Cancel';

  @override
  String get back => 'Back';

  @override
  String get deleteLuaRecord2 => 'Delete Lua';

  @override
  String get unfavorite => 'Unfavorite';

  @override
  String get favorite => 'Favorite';

  @override
  String get manage => 'Manage';

  @override
  String get manageSaves => 'Manage saves';

  @override
  String get manageAchievements => 'Manage achievements';

  @override
  String get trainers => 'Trainers';

  @override
  String get onlineFixes => 'Online fixes';

  @override
  String get dlcAnalysis => 'DLC management';

  @override
  String get keySubscriptionsOfflineLua => 'Get Lua / manifests';

  @override
  String get installOrRestorePatches => 'Install or restore patches';

  @override
  String get extractAccountGameData => 'Extract account game data';

  @override
  String get running => 'Running';

  @override
  String get installed => 'Installed';

  @override
  String get luaConfigured => 'Lua configured';

  @override
  String get luaDisabled => 'Lua disabled';

  @override
  String get accountOwnsThisGame => 'Account owns this game';

  @override
  String get notOwnedByAccount => 'Not owned by account';

  @override
  String get ownershipUnknown => 'Ownership unknown';

  @override
  String get stopGame => 'Stop game';

  @override
  String get play => 'Play';

  @override
  String get onlineLaunch => 'Launch online';

  @override
  String get onlineLaunchOptions => 'Online launch options';

  @override
  String get onlineFixOnly => 'Online launch (-onlinefix)';

  @override
  String get onlineFixWithRealAppId => 'Online launch (-onlinefix -realappid)';

  @override
  String get otherLaunchMethods => 'Other launch methods';

  @override
  String get gameLaunchModes => 'Launch methods';

  @override
  String get defaultGameLaunchMethod => 'Default game launch method';

  @override
  String get gameLaunchModeSteam => 'Steam launch';

  @override
  String get gameLaunchModeSteamReady => 'Steam ready, then launch program';

  @override
  String get gameLaunchModeExecutableOnly => 'Program only';

  @override
  String get gameLaunchModeGoldbergLan => 'Goldberg LAN play';

  @override
  String get gameLaunchModeGoldbergLanDescription =>
      'Restores files on game exit';

  @override
  String get gameLaunchLanRestoreFailed =>
      'Could not restore the temporary Goldberg patch. Close the game and check the files before launching again.';

  @override
  String get gameLaunchModeSteamDescription =>
      'Let Steam queue the launch and pass its configured arguments.';

  @override
  String get gameLaunchModeSteamReadyDescription =>
      'Start Steam, wait for the client to become ready, then run the game program directly.';

  @override
  String get gameLaunchModeExecutableOnlyDescription =>
      'Run the game program directly without starting or checking Steam.';

  @override
  String get steamNotReady =>
      'Steam did not finish starting or signing in within the time limit.';

  @override
  String get gameExecutableMissing =>
      'The game executable could not be found for direct launch.';

  @override
  String get gameLaunchInvalidExecutable =>
      'The launch option contains an invalid executable path.';

  @override
  String get gameLaunchInvalidArguments =>
      'The launch option contains invalid command-line arguments.';

  @override
  String get installWithSteam => 'Install with Steam';

  @override
  String get getLuaManifests => 'Get Lua / manifests';

  @override
  String get addToLibrary => 'Add to Lua library';

  @override
  String get openGameFolder => 'Open game folder';

  @override
  String get playtime => 'Playtime';

  @override
  String playtimeHours(String hours) {
    return '$hours hours';
  }

  @override
  String minutes(String playtimeMinutes) {
    return '$playtimeMinutes minutes';
  }

  @override
  String get lastPlayed => 'Last played';

  @override
  String get notRecorded => 'Not recorded';

  @override
  String get diskSpace => 'Disk space';

  @override
  String get storePrice => 'Store price';

  @override
  String get achievements => 'Achievements';

  @override
  String get viewAndManageGameAchievements =>
      'View and manage game achievements';

  @override
  String get cloudSaves => 'Cloud saves';

  @override
  String get backUpSyncAndRestoreProgress => 'View save locations and backups';

  @override
  String get luaRecord => 'Lua record';

  @override
  String get enabledTakesEffectAfterRestartingSteam =>
      'Enabled; the core can reload this Lua automatically';

  @override
  String get disabledFileIsPreserved => 'Disabled; file is preserved';

  @override
  String get changeLuaState => 'Change Lua state';

  @override
  String get aboutThisGame => 'About this game';

  @override
  String get steamStore => 'Steam store';

  @override
  String get gameArtwork => 'Artwork';

  @override
  String get gameArtworkHero => 'Background';

  @override
  String get gameArtworkPortrait => 'Portrait cover';

  @override
  String get gameArtworkHeader => 'Landscape cover';

  @override
  String get gameArtworkLogo => 'Logo';

  @override
  String get gameArtworkEmpty => 'No library artwork is available';

  @override
  String get gameLocalOverview => 'Overview';

  @override
  String get gameLocalVersions => 'Builds';

  @override
  String get gameLocalDepots => 'Depots';

  @override
  String get gameLocalApplication => 'App info';

  @override
  String get gameLocalLatest => 'Latest build';

  @override
  String get gameLocalInstalled => 'Local build';

  @override
  String get gameLocalBuild => 'Build updated';

  @override
  String get gameLocalBranch => 'Branch';

  @override
  String get gameLocalUpdated => 'Branch updated';

  @override
  String get gameLocalInstalledManifest => 'Local manifest';

  @override
  String get gameLocalLatestManifest => 'Branch manifest';

  @override
  String get gameLocalVersionMatches => 'Matches';

  @override
  String get gameLocalVersionDiffers => 'Different';

  @override
  String get gameLocalUpdateUnavailable => 'No build published for this branch';

  @override
  String gameLocalSharedDepot(int id) {
    return 'Shared by AppID $id';
  }

  @override
  String gameLocalDlcDepot(int id) {
    return 'DLC $id';
  }

  @override
  String gameDepotId(int id) {
    return 'Depot $id';
  }

  @override
  String get gameLocalNoDepots => 'No depot information available';

  @override
  String get gameLocalMetadataError => 'Could not refresh SteamCMD data';

  @override
  String get gameLocalDataUnavailable => 'No game information available';

  @override
  String get gameLocalManifestError =>
      'Could not read the local installation manifest';

  @override
  String get gameLocalCached => 'Showing cached data';

  @override
  String get gameLocalLocation => 'Local files';

  @override
  String get gameLocalTargetBuild => 'Target build';

  @override
  String get gameLocalChangeNumber => 'Change number';

  @override
  String get gameLocalBranchPassword => 'Password required';

  @override
  String get gameLocalNoBranches => 'No published branches';

  @override
  String get gameLocalComparison => 'Build comparison';

  @override
  String get gameLocalBranchList => 'Branches';

  @override
  String get gameLocalBranchMatch => 'Up to date';

  @override
  String get gameLocalBranchDifferent => 'Builds differ';

  @override
  String get gameLocalSizeBreakdown => 'Installed content';

  @override
  String get gameLocalMain => 'Base game';

  @override
  String get gameLocalOther => 'Other';

  @override
  String gameLocalInstalledCount(int count) {
    return '$count installed depots';
  }

  @override
  String gameLocalManifestMatch(int matched, int count) {
    return '$matched of $count comparable manifests match';
  }

  @override
  String get gameLocalPinnedManifest => 'Lua pin';

  @override
  String get gameLocalPinsError => 'Could not read pinned manifests';

  @override
  String get gameLocalDownload => 'Download size';

  @override
  String get gameLocalDepotSize => 'Unpacked size';

  @override
  String get gameLocalCheckBranch => 'View manifests';

  @override
  String get gameLocalOnly => 'Local only';

  @override
  String get gameLocalUnavailable => 'Not published';

  @override
  String get gameLocalNoDlc => 'No DLC listed';

  @override
  String gameLocalDlcCount(int count) {
    return '$count add-ons';
  }

  @override
  String get gameLocalShared => 'Shared';

  @override
  String get gameSteamReviews => 'Positive reviews';

  @override
  String get gameSteamDeck => 'Steam Deck';

  @override
  String gameDeckSupport(String rating) {
    String _temp0 = intl.Intl.selectLogic(rating, {
      'verified': 'Verified',
      'playable': 'Playable',
      'unsupported': 'Unsupported',
      'other': 'Unknown',
    });
    return '$_temp0';
  }

  @override
  String get gameIdCopied => 'AppID copied';

  @override
  String get storeAddGame => 'Add to library';

  @override
  String get storeMediaPrevious => 'Previous media';

  @override
  String get storeMediaNext => 'Next media';

  @override
  String get storePlayTrailer => 'Play trailer';

  @override
  String get storePauseTrailer => 'Pause';

  @override
  String get storeVideoFailed => 'Could not play this trailer';

  @override
  String get storeVideoVolume => 'Volume';

  @override
  String get storeMuteVideo => 'Mute';

  @override
  String get storeUnmuteVideo => 'Unmute';

  @override
  String get storeVideoProgress => 'Playback position';

  @override
  String get storeEdition => 'Editions & DLC';

  @override
  String get storeEditionsAndDemos => 'Editions & demos';

  @override
  String get storeSpecsAndLanguages => 'Specs & languages';

  @override
  String get storeContentAndLegal => 'Ratings & notices';

  @override
  String get storeLanguageName => 'Language';

  @override
  String get storeDetailsUnavailable =>
      'Steam has no store details for this app right now.';

  @override
  String get storePublisher => 'Publisher';

  @override
  String get storeDemo => 'Demo';

  @override
  String get storePackages => 'Purchase options';

  @override
  String storePackageId(int id) {
    return 'Package $id';
  }

  @override
  String storeDiscount(int percent) {
    return '-$percent%';
  }

  @override
  String storeDlcCount(int count) {
    return 'DLC ($count)';
  }

  @override
  String get storeDlcNamesUnavailable =>
      'Could not load DLC names. You can still open each AppID.';

  @override
  String get storeFeatures => 'Features';

  @override
  String get storeFullController => 'Full controller support';

  @override
  String get storePartialController => 'Partial controller support';

  @override
  String get storeSystemRequirements => 'System requirements';

  @override
  String get storeMinimum => 'Minimum';

  @override
  String get storeRecommended => 'Recommended';

  @override
  String get storeRecommendations => 'Steam recommendations';

  @override
  String get storeReviews => 'Reviews';

  @override
  String get storeMetacritic => 'Metacritic';

  @override
  String storeAchievementCount(int count) {
    return 'Achievements ($count)';
  }

  @override
  String get storeContentNotes => 'Content description';

  @override
  String get storeRatings => 'Age ratings';

  @override
  String storeRequiredAge(int age) {
    return 'Ages $age+';
  }

  @override
  String get storeDrm => 'Third-party DRM';

  @override
  String get storeThirdPartyAccount => 'Third-party account';

  @override
  String get storeLegalNotice => 'Legal notices';

  @override
  String get storeWebsite => 'Official website';

  @override
  String get storeSupportWebsite => 'Support website';

  @override
  String get storeSupportEmail => 'Support email';

  @override
  String get storeTrailer => 'Trailer';

  @override
  String get libraryLocalizedNames => 'Localized names';

  @override
  String get libraryInterface => 'Interface';

  @override
  String get libraryFullAudio => 'Full audio';

  @override
  String get librarySubtitles => 'Subtitles';

  @override
  String get libraryLaunchOptions => 'Launch options';

  @override
  String get libraryCloudSettings => 'Steam Cloud (UFS)';

  @override
  String get libraryCloudQuota => 'Storage limit';

  @override
  String get libraryCloudMaxFiles => 'File limit';

  @override
  String get libraryCloudRecursive => 'Includes subfolders';

  @override
  String get libraryCloudFlat => 'This folder only';

  @override
  String libraryCloudRoot(String root) {
    return 'Root folder · $root';
  }

  @override
  String libraryReleaseState(String state) {
    String _temp0 = intl.Intl.selectLogic(state, {
      'released': 'Released',
      'prerelease': 'Pre-release',
      'unavailable': 'Unavailable',
      'other': '$state',
    });
    return '$_temp0';
  }

  @override
  String librarySteamLanguage(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'arabic': 'Arabic',
      'brazilian': 'Portuguese (Brazil)',
      'bulgarian': 'Bulgarian',
      'czech': 'Czech',
      'danish': 'Danish',
      'dutch': 'Dutch',
      'english': 'English',
      'finnish': 'Finnish',
      'french': 'French',
      'german': 'German',
      'greek': 'Greek',
      'hungarian': 'Hungarian',
      'indonesian': 'Indonesian',
      'italian': 'Italian',
      'japanese': 'Japanese',
      'koreana': 'Korean',
      'latam': 'Spanish (Latin America)',
      'norwegian': 'Norwegian',
      'polish': 'Polish',
      'portuguese': 'Portuguese (Portugal)',
      'romanian': 'Romanian',
      'russian': 'Russian',
      'schinese': 'Simplified Chinese',
      'spanish': 'Spanish (Spain)',
      'swedish': 'Swedish',
      'tchinese': 'Traditional Chinese',
      'thai': 'Thai',
      'turkish': 'Turkish',
      'ukrainian': 'Ukrainian',
      'vietnamese': 'Vietnamese',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String get retry => 'Retry';

  @override
  String get developer => 'Developer';

  @override
  String get released => 'Released';

  @override
  String get selectDlcManifestsToRetrieveThisDoesNotPurchaseOrInstallDlc =>
      'Select DLC manifests to retrieve. This does not purchase or install DLC.';

  @override
  String get loadDlcNames => 'Load DLC names';

  @override
  String get clearSelection => 'Clear selection';

  @override
  String getSelected(String selectedDlcCount) {
    return 'Get selected ($selectedDlcCount)';
  }

  @override
  String get importLuaAndManifests => 'Import Lua and manifests';

  @override
  String get importResults => 'Import results';

  @override
  String completedSkippedFailed(
    String writtenCount,
    String skippedCount,
    String errorsCount,
  ) {
    return 'Completed $writtenCount · Skipped $skippedCount · Failed $errorsCount';
  }

  @override
  String get completed => 'Completed';

  @override
  String get existingFilesLeftUnchanged => 'Existing files, left unchanged';

  @override
  String get errors => 'Errors';

  @override
  String get close => 'Close';

  @override
  String get backUpAndReimportWithOverwrite =>
      'Back up and reimport with overwrite';

  @override
  String get fetchGameNamesAndCovers => 'Fetch game names and covers';

  @override
  String get chooseALuaAndManifestFolder => 'Choose a Lua and manifest folder';

  @override
  String get exportLuaToFolder => 'Export Lua to folder';

  @override
  String get exportLua => 'Export Lua';

  @override
  String get exportResults => 'Export results';

  @override
  String get enableSelectedLua => 'Enable selected Lua';

  @override
  String get disableSelectedLua => 'Disable selected Lua';

  @override
  String get deleteLua => 'Delete Lua';

  @override
  String deleteLuaFiles(String targetsCount) {
    return 'Delete $targetsCount Lua files?';
  }

  @override
  String onlySelectedLuaFilesWillBeDeletedSteamGamesAndSavesAreKept(
    String value1,
  ) {
    return 'Only the selected Lua files will be deleted. Steam games and saves are not affected.\n\n$value1';
  }

  @override
  String get gameDetails => 'Game details';

  @override
  String get editLua => 'Edit Lua';

  @override
  String get disableLua => 'Disable Lua';

  @override
  String get enableLua => 'Enable Lua';

  @override
  String get openLuaFolder => 'Open Lua folder';

  @override
  String get pinLatestPublicVersion => 'Pin latest public version';

  @override
  String get pinInstalledVersion => 'Pin installed version';

  @override
  String get unpinVersion => 'Unpin version';

  @override
  String get dlcManagementAndAnalysis => 'DLC management and analysis';

  @override
  String get manageGameSaves => 'Manage game saves';

  @override
  String get editAchievements => 'Edit achievements';

  @override
  String get manageGamePatches => 'Manage game patches';

  @override
  String get copyAppid => 'Copy AppID';

  @override
  String get updateManifestPins => 'Update manifest pins';

  @override
  String get launchGame => 'Launch game';

  @override
  String manage2(String value1) {
    return 'Manage $value1';
  }

  @override
  String min(String playtimeMinutes) {
    return '$playtimeMinutes min';
  }

  @override
  String get luaEnabled => 'Lua enabled';

  @override
  String get luaDisabled2 => 'Lua disabled';

  @override
  String get game => 'Game';

  @override
  String get status => 'Status';

  @override
  String get luaFile => 'Lua file';

  @override
  String selected(String selectedCount, String gamesCount) {
    return 'Selected $selectedCount / $gamesCount';
  }

  @override
  String get selectAllFiltered => 'Select all filtered';

  @override
  String get clearSelection2 => 'Clear selection';

  @override
  String get enableSelected => 'Enable selected';

  @override
  String get disableSelected => 'Disable selected';

  @override
  String get export => 'Export';

  @override
  String get library => 'Library';

  @override
  String get manageLuaConfigurationsAndInstalledGames =>
      'Manage Lua configurations and installed games.';

  @override
  String get import => 'Import';

  @override
  String get importFilesOrArchives => 'Import files or archives';

  @override
  String get importFolder => 'Import folder';

  @override
  String get luaLibrary => 'Lua library';

  @override
  String get gameLibraries => 'Game libraries';

  @override
  String get lua => 'Lua';

  @override
  String get manifests => 'Manifests';

  @override
  String get steamGames => 'Steam games';

  @override
  String get searchGameNamesOrAppid => 'Search game names or AppID';

  @override
  String get gameNameOrAppId => 'Game name or AppID';

  @override
  String get directContentEntry => 'Direct content access';

  @override
  String get appIdOrStoreLink => 'AppID or Steam store link';

  @override
  String get invalidDirectAppId =>
      'Enter a numeric AppID or a store.steampowered.com/app link.';

  @override
  String appIdFallback(String appId) {
    return 'AppID $appId';
  }

  @override
  String get rescan => 'Rescan';

  @override
  String get view => 'View';

  @override
  String get style => 'Style';

  @override
  String get gridView => 'Grid view';

  @override
  String get coverView => 'Cover view';

  @override
  String get listView => 'List view';

  @override
  String get tableView => 'Table view';

  @override
  String get libraryItemSize => 'Size';

  @override
  String get small => 'Small';

  @override
  String get medium => 'Medium';

  @override
  String get large => 'Large';

  @override
  String get sort => 'Sort';

  @override
  String get filter => 'Filter';

  @override
  String get nameAscending => 'Name ascending';

  @override
  String get nameDescending => 'Name descending';

  @override
  String get recentlyPlayed => 'Recently played';

  @override
  String get libraryActions => 'Library actions';

  @override
  String get refreshGameInformation => 'Refresh game information';

  @override
  String get disableSteamOfflineMode => 'Disable Steam offline mode';

  @override
  String get enableSteamOfflineMode => 'Enable Steam offline mode';

  @override
  String get all => 'All';

  @override
  String get enabled => 'Enabled';

  @override
  String get disabled => 'Disabled';

  @override
  String get favorites => 'Favorites';

  @override
  String get done => 'Done';

  @override
  String get select => 'Select';

  @override
  String informationCouldNotBeLoadedForGamesLocalRecordsAreKept(
    String metadataErrorsCount,
  ) {
    return 'Information could not be loaded for $metadataErrorsCount games. Local records are kept.';
  }

  @override
  String get libraryDetails => 'Library details';

  @override
  String get details => 'Details';

  @override
  String get descriptionLabel => 'Description';

  @override
  String get connectYourSteamLibrary => 'Connect your Steam library';

  @override
  String
  get chooseYourSteamInstallationToReadLuaConfigurationsAndInstalledGames =>
      'Choose your Steam installation to read Lua configurations and installed games.';

  @override
  String get chooseSteamFolder => 'Choose Steam folder';

  @override
  String get noMatchingLuaConfigurations => 'No matching Lua configurations';

  @override
  String get noMatchingInstalledGames => 'No matching installed games';

  @override
  String get noSearchResults => 'No matching results';

  @override
  String get dropLuaFilesManifestsOrArchivesHereOrChangeTheFilter =>
      'Drop Lua files, manifests or archives here, or change the filter.';

  @override
  String
  get installedGamesAreReadFromSteamAppmanifestFilesLuaConfigurationsAreInTheFirstTab =>
      'Installed games are read from Steam appmanifest files. Lua configurations are in the first tab.';

  @override
  String get importLua => 'Import Lua';

  @override
  String get chooseASteamFolderFirst => 'Choose a Steam folder first';

  @override
  String get dropToImportLuaManifestsOrArchives =>
      'Drop to import Lua, manifests, archives or authorization files';

  @override
  String get owned => 'Owned';

  @override
  String get tasks => 'Tasks';

  @override
  String get clearCompleted => 'Clear finished tasks';

  @override
  String get allClear => 'All clear';

  @override
  String get downloadsImportsAndBackupsWillAppearHere =>
      'Downloads, imports and backups will appear here.';

  @override
  String get cancelling => 'Cancelling…';

  @override
  String get showLogs => 'Show logs';

  @override
  String get start => 'Start';

  @override
  String get stop2 => 'Stop';

  @override
  String linkedTrainer(String Stop, String appId) {
    return '$Stop linked trainer · $appId';
  }

  @override
  String get discardPendingChanges => 'Discard pending changes?';

  @override
  String
  get reloadingOrSwitchingGamesDiscardsUnsavedAchievementAndStatisticChanges =>
      'Reloading or switching games discards unsaved achievement and statistic changes.';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get discardAndContinue => 'Discard and continue';

  @override
  String chooseAGameToManageAchievementsAndStatisticsGames(
    String allGamesCount,
  ) {
    return 'Choose a game to manage achievements and statistics. $allGamesCount games';
  }

  @override
  String get searchGamesOrAppid => 'Search games or AppID';

  @override
  String get appidAscending => 'AppID ascending';

  @override
  String get appidDescending => 'AppID descending';

  @override
  String continueEditing(String value1) {
    return 'Continue editing $value1';
  }

  @override
  String get pendingChanges => 'pending changes';

  @override
  String get yourLibraryHasNoGamesYet => 'Your library has no games yet';

  @override
  String get noMatchingGames => 'No matching games';

  @override
  String saveChanges(String count) {
    return 'Save $count changes';
  }

  @override
  String get unlock => 'Unlock';

  @override
  String get lock => 'Lock';

  @override
  String get saveToSteam => 'Save to Steam';

  @override
  String get savedAndConfirmedByReadingBackFromSteam =>
      'Saved and confirmed by reading back from Steam.';

  @override
  String get integerValue => 'Integer value';

  @override
  String get value => 'Value';

  @override
  String get enterAValidValueInRange => 'Enter a valid value in range';

  @override
  String get stageChange => 'Stage change';

  @override
  String get chooseAGame => 'Choose a game';

  @override
  String get reload => 'Reload';

  @override
  String get unlocked => 'unlocked';

  @override
  String get couldNotLoadAchievements => 'Could not load achievements';

  @override
  String get startSteamSignInThenSelectReload =>
      'Start Steam, sign in, then select Reload.';

  @override
  String get statistics => 'Statistics';

  @override
  String get searchAchievements => 'Search achievements';

  @override
  String get unlocked2 => 'Unlocked';

  @override
  String get locked => 'Locked';

  @override
  String get pending => 'Pending';

  @override
  String get unlockAll => 'Unlock all';

  @override
  String get lockAll => 'Lock all';

  @override
  String get invert => 'Invert';

  @override
  String get noMatchingAchievements => 'No matching achievements';

  @override
  String get thisAchievementIsManagedByTheGameServer =>
      'This achievement is managed by the game server';

  @override
  String get hiddenAchievement => 'Hidden achievement';

  @override
  String get searchStatisticNameOrId => 'Search statistic name or ID';

  @override
  String get noReadableLocalStatisticsForThisGame =>
      'No readable local statistics for this game';

  @override
  String get noMatchingStatistics => 'No matching statistics';

  @override
  String get editStatistic => 'Edit statistic';

  @override
  String changesPending(String value1) {
    return '$value1 changes pending';
  }

  @override
  String get changesAreSubmittedToSteamWhenSaved =>
      'Changes are submitted to Steam when saved';

  @override
  String get discard => 'Discard';

  @override
  String get saveChanges2 => 'Save changes';

  @override
  String get loadCloudSaves => 'Load cloud saves';

  @override
  String get completed2 => 'Completed';

  @override
  String get localFolder => 'Local folder';

  @override
  String get configureLocalRedirectionAndRemoteStorageSeparately =>
      'Configure local redirection and remote storage separately.';

  @override
  String get refresh => 'Refresh';

  @override
  String get refreshCloudSaves => 'Refresh cloud saves';

  @override
  String get localSaveRedirection => 'Save redirection';

  @override
  String get enabledRestartSteamAfterChanges =>
      'Enabled in configuration; restart Steam after changes';

  @override
  String get disabledEnablingDownloadsAndVerifiesTheCloudredirectDll =>
      'Disabled; enabling downloads and verifies the CloudRedirect DLL';

  @override
  String get enableSaveRedirection => 'Enable save redirection';

  @override
  String
  get downloadCloudredirectAndUpdateSteamFilesAndKernelConfigurationRestartSteamAfterwards =>
      'Download CloudRedirect and update Steam files and kernel configuration. Restart Steam afterwards.';

  @override
  String get configureRedirection => 'Configure redirection';

  @override
  String get localSaveFolder => 'Folder-provider directory';

  @override
  String get remoteStorage => 'Remote storage';

  @override
  String get configured => 'Configured';

  @override
  String get remoteSyncIsNotConfigured => 'Remote storage is not configured';

  @override
  String get configure => 'Configure';

  @override
  String get testCloudConnection => 'Test cloud connection';

  @override
  String get testConnection => 'Test connection';

  @override
  String get connectCloudAccount => 'Connect cloud account';

  @override
  String get authorize => 'Authorize';

  @override
  String get disconnectAccount => 'Disconnect account';

  @override
  String get removeLocalCredentialsRemoteSavesRemain =>
      'Remove local credentials. Remote saves remain.';

  @override
  String get disconnectAccount2 => 'Disconnect account';

  @override
  String get disconnect => 'Disconnect';

  @override
  String get gameSaves => 'Game saves';

  @override
  String get backups => 'Backups';

  @override
  String get dataManagement => 'Data management';

  @override
  String get storageUsage => 'Storage usage';

  @override
  String get storageLocations => 'Storage locations';

  @override
  String get storageLocationsDescription =>
      'Open a location to browse its files. Lua stays managed by Steam and game files.';

  @override
  String get storageBasePath => 'Base path';

  @override
  String get storageBasePathDescription =>
      'App data, cache, downloads, backups, and logs share one base path. Changing it creates a data migration task.';

  @override
  String get storageMigrationCleanupFailed =>
      'The base path was updated, but migration cleanup did not finish. Check the task log.';

  @override
  String storageMigrationProgress(String file, String current, String total) {
    return '$file · $current/$total';
  }

  @override
  String get appCache => 'Cache';

  @override
  String get logs => 'Logs';

  @override
  String get appData => 'App data';

  @override
  String get lanTransferCache => 'Transfer staging';

  @override
  String get cleanup => 'Cleanup';

  @override
  String get clearCache => 'Clear cache';

  @override
  String get clearCacheDescription =>
      'Remove covers, cached metadata, key caches, and LAN transfer chunks.';

  @override
  String get clearCacheConfirmation =>
      'Clear all cached files? Backups, downloads, settings, and save data are not removed.';

  @override
  String get clearingCache => 'Clearing cached files';

  @override
  String get cacheCleared => 'Cache cleared';

  @override
  String get scanningStorage => 'Calculating storage usage';

  @override
  String get changeStorageFolder => 'Change folder';

  @override
  String get chooseStorageFolder => 'Choose storage folder';

  @override
  String get storageChangeBlockedByTasks =>
      'Wait for running tasks to finish before continuing.';

  @override
  String get chooseSeparateStorageFolder =>
      'Choose a folder that does not overlap any storage location.';

  @override
  String get chooseEmptyStorageFolder => 'Choose an empty destination folder.';

  @override
  String moveStorageData(String name) {
    return 'Move $name';
  }

  @override
  String get moveStorageDataDescription =>
      'Existing files will be copied to the new folder, then removed from the old folder.';

  @override
  String get preparingStorageFolder => 'Preparing storage folder';

  @override
  String get storageFolderUpdated => 'Storage folder updated';

  @override
  String get restoreDefault => 'Use default folder';

  @override
  String get noRedirectedSavesFound => 'No redirected saves found';

  @override
  String
  get chooseAFolderOrConnectRemoteStoragePlayAGameWithRedirectionEnabledToCreateSaves =>
      'Choose a folder or connect remote storage. Play a game with redirection enabled to create saves.';

  @override
  String get remote => 'Remote';

  @override
  String get local => 'Local';

  @override
  String get files => 'files';

  @override
  String get openFolder => 'Open folder';

  @override
  String get backUpThisGame => 'Back up selected save location';

  @override
  String get downloadToFolder => 'Export raw repository';

  @override
  String get uploadToRemote => 'Copy folder repository to remote';

  @override
  String get previewDeletion => 'Preview deletion';

  @override
  String get confirm => 'Confirm';

  @override
  String get chooseSaveFolder => 'Choose save folder';

  @override
  String get changeSaveFolder => 'Change save folder';

  @override
  String
  get closeSteamAndAllGamesThenChooseAnEmptyFolderCurrentSavesWillBeCopiedToTheNewFolderAnd =>
      'Close Steam and all games, then choose an empty folder. Current saves will be copied to the new folder and the originals retained. Existing destination files will not be overwritten. Restart Steam when finished.';

  @override
  String get setSaveFolder => 'Set save folder';

  @override
  String get backUpSaves => 'Back up saves';

  @override
  String get downloadSaves => 'Export save repository';

  @override
  String get uploadSaves => 'Copy save repository';

  @override
  String get remoteFilesWithTheSameNamesWillBeReplacedCloseTheGameFirst =>
      'Remote files with the same names will be replaced. Close the game first.';

  @override
  String get prepareDeletionPreview => 'Prepare deletion preview';

  @override
  String get deleteThisGameSSaves =>
      'Delete saves at the selected account and location';

  @override
  String get aCompleteBackupIsCreatedBeforeDeleting =>
      'Back up and then delete the selected locations:';

  @override
  String get backupLocation => 'Backup location';

  @override
  String get saveBackups => 'Save backups';

  @override
  String get noBackupsYet => 'No backups yet';

  @override
  String get restoreBackup => 'Restore backup';

  @override
  String
  get restoreToTheCurrentConfiguredLocationsExistingLocalSavesArePreservedInAPreRestoreBack =>
      'Restore to the current configured locations. Existing local saves are preserved in a pre-restore backup; remote files with the same names are replaced. Close the game first.';

  @override
  String get restoreSaves => 'Restore saves';

  @override
  String get restore => 'Restore';

  @override
  String get configureStorage => 'Configure storage';

  @override
  String get provider => 'Provider';

  @override
  String get saveThenChooseAuthorizeToSignInUsingYourBrowser =>
      'Save, then choose Authorize to sign in using your browser.';

  @override
  String get authentication => 'Authentication';

  @override
  String
  get usesTheWindowsCredentialsEnteredBelowDomainUsernameOrUsernameDomain =>
      'Uses the Windows credentials entered below: DOMAIN\\username or username@domain.';

  @override
  String get allowHttpCredentialsAndSavesAreSentWithoutEncryption =>
      'Allow HTTP (credentials and saves are sent without encryption)';

  @override
  String get skipTlsCertificateValidationUnsafeTrustedSelfHostedServersOnly =>
      'Skip TLS certificate validation (unsafe; trusted self-hosted servers only)';

  @override
  String get signRequestPayload => 'Sign request payload';

  @override
  String get save => 'Save';

  @override
  String get saveCloudConfiguration => 'Save cloud configuration';

  @override
  String get operationCompleted => 'Operation completed';

  @override
  String get operationCancelled => 'Operation cancelled';

  @override
  String get continueLabel => 'Continue';

  @override
  String get importKernelPackage => 'Import kernel package';

  @override
  String get switchKernel => 'Switch kernel';

  @override
  String currentKernelFilesWillBeBackedUpBeforeInstallingCloseSteamFirst(
    String displayName,
  ) {
    return 'FlSteamLua will prepare the Steam signatures, back up and replace old kernel entries, and remove known incompatible injection files before installing $displayName. Close Steam first.';
  }

  @override
  String kernelSignaturesUnavailable(String build, String files, String error) {
    return 'Could not prepare Steam signatures for build $build. Missing: $files. $error. The kernel was not installed.';
  }

  @override
  String get kernelSignatureFallbackUnavailable =>
      'Local signature generation did not produce all required files';

  @override
  String get noInstalledKernelFilesFound => 'No installed kernel files found.';

  @override
  String get uninstallKernel => 'Uninstall kernel';

  @override
  String get onlyTheseFilesWillBeRemovedAfterSavingABackupCloseSteamFirst =>
      'Only these files will be removed, after saving a backup. Close Steam first.';

  @override
  String get noOtherKernelFilesFound => 'No other kernel files found.';

  @override
  String get cleanOtherKernels => 'Clean other kernels';

  @override
  String
  get selectFilesToRemoveTheyWillBeBackedUpLuaFoldersAndSteamCfgArePreserved =>
      'Select files to remove. They will be backed up; Lua folders and steam.cfg are preserved.';

  @override
  String get backUpAndRemove => 'Back up and remove';

  @override
  String get kernelManagement => 'Kernel management';

  @override
  String get coreAndPlugins => 'Core and plugins';

  @override
  String get installationMode => 'Installation mode';

  @override
  String get installationLocation => 'Installation location';

  @override
  String get kernelInstallationDirectory => 'Kernel installation directory';

  @override
  String get steamDirectoryInstallation => 'Steam directory';

  @override
  String get steamDirectoryInstallationDescription =>
      'Write the kernel, configuration and plugins inside the Steam directory and keep the current launch flow.';

  @override
  String get flSteamLuaDirectoryInstallation => 'FlSteamLua directory';

  @override
  String get flSteamLuaDirectoryInstallationDescription =>
      'Move the kernel, configuration and plugins into the ost directory inside FlSteamLua\'s local application data folder.';

  @override
  String get dedicatedLaunch => 'Dedicated launch';

  @override
  String get dedicatedLaunchRequired =>
      'Dedicated-directory mode requires Steam to be started by FlSteamLua or its dedicated shortcut. Starting steam.exe directly does not load the kernel or plugins.';

  @override
  String get createKernelLaunchShortcut => 'Create Steam launch shortcut';

  @override
  String get createKernelLaunchShortcutDescription =>
      'Create a desktop shortcut that starts Steam in dedicated-directory mode.';

  @override
  String kernelLaunchShortcutCreated(String path) {
    return 'Launch shortcut created: $path';
  }

  @override
  String get kernelInstallationChanged => 'Installation mode changed';

  @override
  String get flSteamLuaDedicatedLaunch => 'FlSteamLua dedicated launch';

  @override
  String get flSteamLuaDedicatedLaunchDescription =>
      'FlSteamLua starts Steam suspended and injects OpenSteamTool from the dedicated directory without using dwmapi.dll or version.dll as a loader.';

  @override
  String get downloadsAndNetwork => 'Downloads and network';

  @override
  String get cloudRedirectPlugin => 'CloudRedirect save plugin';

  @override
  String get cloudRedirectUpdateAvailable => 'CloudRedirect update available';

  @override
  String cloudRedirectVersion(String version) {
    return 'Latest version: $version';
  }

  @override
  String get pluginManagement => 'Plugin management';

  @override
  String get cloudPluginOverview => 'Plugin overview';

  @override
  String get installOrUpdatePlugin => 'Install or update plugin';

  @override
  String get cloudRedirectPluginDescription =>
      'Loaded by OpenSteamTool inside Steam to redirect cloud saves for added games.';

  @override
  String get openSteamtoolCore => 'OpenSteamTool core';

  @override
  String get actions => 'Actions';

  @override
  String get path => 'Path';

  @override
  String get removeCloudRedirectPlugin => 'Remove CloudRedirect plugin';

  @override
  String get removeCloudRedirectPluginDescription =>
      'Disable kernel integration, back up and remove the CloudRedirect DLL from the Steam folder.';

  @override
  String
  get officialAndLocalKernelPackagesAreCachedForOfflineSwitchingCloseSteamBeforeChangingIts =>
      'Repository and local kernel packages are cached for offline switching. Close Steam before changing its files.';

  @override
  String get currentKernel => 'Current kernel';

  @override
  String get unknownVersion => 'Unknown version';

  @override
  String get noKernelInstalled => 'No kernel installed';

  @override
  String get disabled2 => 'Disabled';

  @override
  String get selectYourSteamFolderInSettingsFirst =>
      'Select your Steam folder in settings first.';

  @override
  String get bothInjectionEntriesAreActiveSelectOneEntry =>
      'Both injection entries are active. Select one entry.';

  @override
  String get enableKernel => 'Enable kernel';

  @override
  String get disableKernel => 'Disable kernel';

  @override
  String get kernelFilesWillBeRenamedAfterSavingABackupCloseSteamFirst =>
      'Kernel files will be renamed after saving a backup. Close Steam first.';

  @override
  String get disable => 'Disable';

  @override
  String get enable => 'Enable';

  @override
  String get entryDwmapi => 'Entry: dwmapi';

  @override
  String get entryVersion => 'Entry: version';

  @override
  String get changeInjectionEntry => 'Change injection entry';

  @override
  String get onlyTheSelectedEntryWillRemainActiveCloseSteamFirst =>
      'The selected primary entry will be enabled and other primary entries disabled; the backup entry keeps its current state. Close Steam first.';

  @override
  String get fetchSteamSignatures => 'Download compatibility data';

  @override
  String get uninstall => 'Uninstall';

  @override
  String get availablePackages => 'Available packages';

  @override
  String get importZip => 'Import ZIP';

  @override
  String get refreshKernelReleases => 'Refresh kernel releases';

  @override
  String get refreshToLoadOfficialReleasesOrImportALocalKernelZip =>
      'Refresh to load releases from the selected repository, or import a local kernel ZIP.';

  @override
  String get active => 'Active';

  @override
  String get local2 => 'Local';

  @override
  String get official => 'Official';

  @override
  String get cached => 'Cached';

  @override
  String get notDownloaded => 'Not downloaded';

  @override
  String get downloadOnly => 'Download only';

  @override
  String get downloadKernel => 'Download kernel';

  @override
  String get switchLabel => 'Switch';

  @override
  String get deleteCache => 'Delete cache';

  @override
  String deleteTheCachedPackageBackupsArePreserved(String displayName) {
    return 'Delete the cached $displayName package? Backups are preserved.';
  }

  @override
  String get switchAndRecoveryBackups => 'Switch and recovery backups';

  @override
  String get kernelOperationBackups => 'Kernel operation backups';

  @override
  String get operationBackupRecovery => 'Restore operation backups';

  @override
  String get recoverLuaAndImports => 'Lua edits and imported files';

  @override
  String get recoverKernelCleanupAndMigration =>
      'Kernel cleanup and installation migration';

  @override
  String get recoverCloudPluginAndMigration =>
      'Cloud plugin and save migration';

  @override
  String get kernelBackupRetention => 'Backup retention';

  @override
  String kernelBackupKeepCount(int count) {
    return 'Keep the latest $count backups';
  }

  @override
  String get kernelBackupRetentionDescription =>
      'Old backups are removed after a successful kernel operation. Backups from failed or interrupted operations are kept separately until you delete them.';

  @override
  String get kernelBackupRetentionSaved =>
      'Retention saved. Excess backups will be removed after the next successful kernel operation.';

  @override
  String get kernelBackupPrune => 'Remove excess backups';

  @override
  String kernelBackupPruneConfirmation(int count) {
    return 'Keep the latest $count ordinary backups and delete older ones? Protected backups will be kept.';
  }

  @override
  String kernelBackupPruned(int count) {
    return 'Removed $count excess backups.';
  }

  @override
  String get kernelBackupDeleteConfirmation =>
      'Delete this backup permanently? It will no longer be available for recovery.';

  @override
  String get kernelBackupProtected => 'Protected recovery backup';

  @override
  String kernelBackupCleanupFailed(String error) {
    return 'The kernel operation completed, but old backups could not be cleaned up: $error';
  }

  @override
  String get aRecoverableSnapshotIsSavedBeforeSwitchingOrUninstalling =>
      'A recoverable snapshot is saved before switching or uninstalling.';

  @override
  String get restoreKernelBackup => 'Restore kernel backup';

  @override
  String
  get restoreTheseFilesAndRemoveKernelFilesAbsentFromThisSnapshotCloseSteamFirst =>
      'Restore these files and remove kernel files absent from this snapshot. Close Steam first.';

  @override
  String get repository => 'Repository';

  @override
  String get luaSavedTheOriginalWasBackedUp =>
      'Lua saved. The original was backed up.';

  @override
  String get discardUnsavedChanges => 'Discard unsaved changes?';

  @override
  String get theseChangesHaveNotBeenSavedToTheLuaFile =>
      'These changes have not been saved to the Lua file.';

  @override
  String get enabled2 => 'enabled';

  @override
  String get commented => 'commented';

  @override
  String manifestPinsSaveToApply(String changed, String commented) {
    return '$changed manifest pins $commented. Save to apply.';
  }

  @override
  String get enablePins => 'Enable pins';

  @override
  String get disablePins => 'Disable pins';

  @override
  String ctrlSToSaveOriginalBackedUpBeforeSavingLines(String value1) {
    return 'Ctrl+S to save · Original backed up before saving · $value1 lines';
  }

  @override
  String get directGithub => 'Direct GitHub';

  @override
  String get testCoverSources => 'Test scraping sources';

  @override
  String get testGithubDownloadSources => 'Test GitHub download sources';

  @override
  String get testCancelled => 'Test cancelled';

  @override
  String get networkAndDownloadSources => 'Network and download sources';

  @override
  String get proxySettings => 'Proxy';

  @override
  String get dartHttpProxy => 'Dart HTTP proxy';

  @override
  String get followWindowsProxy => 'Follow Windows system proxy';

  @override
  String get manualProxy => 'Manual proxy';

  @override
  String get directConnection => 'No proxy (direct)';

  @override
  String get proxyUrl => 'Proxy URL';

  @override
  String get proxyUrlHint =>
      'Use an http:// or https:// proxy, for example http://127.0.0.1:7890.';

  @override
  String get proxySettingsDescription =>
      'Applies only to network requests initiated by Dart HttpClient inside this app; browsers, Steam, and other processes use their own proxy settings. System mode reads the current Windows proxy configuration, manual mode specifies an HTTP proxy, and direct mode bypasses proxies.';

  @override
  String
  get chooseCoverAndPublicDownloadSourcesForYourConnectionTestsShowCurrentResultsWithoutCha =>
      'Choose cover and public download sources for your connection. Tests show current results without changing your preferences.';

  @override
  String get scrapeSource => 'Scraping source';

  @override
  String get preferredSource => 'Preferred source';

  @override
  String get scrapeSourceDescription =>
      'Used for library names and images. Image-only sources use Steam for names; automatic mode follows the selected provider\'s capabilities.';

  @override
  String get scrapeNamesAndImages => 'Names and images';

  @override
  String get scrapeImagesOnly => 'Images only';

  @override
  String scrapeSourceCapabilities(String source, String capabilities) {
    return '$source · $capabilities';
  }

  @override
  String scrapeNameUnavailable(String source) {
    return '$source returned no game name';
  }

  @override
  String get githubDownloads => 'GitHub downloads';

  @override
  String get preferredPublicDownloadSource =>
      'Preferred public download source';

  @override
  String get customGithubMirror => 'Custom GitHub mirror';

  @override
  String get githubMirrorHint => 'https://mirror.example.com';

  @override
  String get directDefault => 'Direct (default)';

  @override
  String
  get mirrorsApplyOnlyToAnonymousPublicGithubFileDownloadsSignInApiTokenAndCredentialBearin =>
      'Mirrors apply only to anonymous public GitHub file downloads. Sign-in, API, token and credential-bearing requests do not use mirrors, while still following the Dart proxy above. The selected mirror processes those public download requests.';

  @override
  String get testPublicDownloadSources => 'Test public download sources';

  @override
  String
  get testingSourcesViewOrCancelTheOperationInGlobalTasksNavigationKeepsItRunning =>
      'Testing sources. View or cancel the operation in global tasks; navigation keeps it running.';

  @override
  String get failed => 'Failed';

  @override
  String get gameManagement2 => 'Game management';

  @override
  String get patchSettings => 'Patch tools';

  @override
  String get patchSettingsDescription =>
      'Verify game files, manage Goldberg and download network patches.';

  @override
  String get patchTools => 'Patch tools';

  @override
  String get patchToolsDescription =>
      'Inspect game files, download network patches, and manage their installation from a game-bound patch inventory.';

  @override
  String get gamePatchDownload => 'Game patch download';

  @override
  String get gamePatchDownloadDescription =>
      'Download network patch archives, then install or uninstall them from the patch manager.';

  @override
  String get goldbergEmulator => 'Goldberg emulator';

  @override
  String get goldbergSettings => 'Goldberg settings';

  @override
  String get goldbergDescription =>
      'Download, deploy and configure the Goldberg emulator for this game.';

  @override
  String get goldbergSettingsFooter =>
      'Only the standardized Goldberg deployment is automated. Generic patch archives remain manual.';

  @override
  String get authorizationTicketDescription =>
      'Import and verify TXT or CW ticket files';

  @override
  String get matchingLua => 'Matching Lua';

  @override
  String get matchingLuaFound => 'A matching Lua file was found for this game.';

  @override
  String get matchingLuaMissing =>
      'No matching Lua file was found. The ticket can still be applied.';

  @override
  String get networkSource => 'Network source';

  @override
  String get selectedPatch => 'Selected';

  @override
  String get loadPatches => 'Load patches';

  @override
  String patchSourceLoaded(String count) {
    return 'Loaded $count patch options.';
  }

  @override
  String get choosePatchType => 'Choose a patch type first.';

  @override
  String get patchType => 'Patch type';

  @override
  String get noPatchesAvailable => 'No patches available';

  @override
  String get noPatchesAvailableDescription =>
      'This game has no entry in the configured network patch table.';

  @override
  String downloadingPatch(String label) {
    return 'Downloading $label';
  }

  @override
  String get downloadPatch => 'Download patch';

  @override
  String patchDownloadComplete(String files, String size, String path) {
    return 'Downloaded $files files ($size) to $path.';
  }

  @override
  String patchDownloadFailed(String error) {
    return 'Patch download failed: $error';
  }

  @override
  String get patchExtracted => 'Patch extracted';

  @override
  String virtualMachinePatch(String buildId) {
    return 'Virtual machine (BuildID: $buildId)';
  }

  @override
  String get v38Patch => 'V38 patch';

  @override
  String get onlinePatch => 'Online patch (fix)';

  @override
  String get offlinePatch => 'Local file patch';

  @override
  String get vbsPatch => 'VBS patch';

  @override
  String get vnsScript => 'VNS script';

  @override
  String get configurationScripts => 'Configuration scripts';

  @override
  String configurationScriptLabel(String label) {
    return '$label · configuration script';
  }

  @override
  String get vbsConfigurationScript => 'VBS';

  @override
  String get vnsConfigurationScript => 'VNS';

  @override
  String get virtualMachinePrerequisite =>
      'Required before using a virtual-machine patch.';

  @override
  String get configurationScriptDescription =>
      'A pre-run configuration script. It is not installed as a game patch.';

  @override
  String patchManifestVersion(String count) {
    return '$count manifest versions from the patch source';
  }

  @override
  String get lockPatchVersion => 'Lock patch version';

  @override
  String patchManifestLockConfirmation(String gameName, String changes) {
    return 'Lock this patch\'s manifest versions in $gameName\'s Lua configuration? This will modify the game\'s Lua file.\n\n$changes';
  }

  @override
  String patchManifestLockChange(
    String depotId,
    String currentVersion,
    String targetVersion,
  ) {
    return 'Depot $depotId: currently locked to $currentVersion → will lock to $targetVersion';
  }

  @override
  String get manifestVersionNotLocked => 'Not locked';

  @override
  String get patchManifestLockUnavailable =>
      'A matching Lua file is required to lock manifest versions.';

  @override
  String get lockVersion => 'Lock version';

  @override
  String get lockingPatchVersion =>
      'Locking the manifest versions from the patch source';

  @override
  String get patchVersionLocked =>
      'The patch manifest versions were written to the Lua file.';

  @override
  String get downloadedPatches => 'Downloaded patches';

  @override
  String get downloadedPatchesDescription =>
      'Install or uninstall downloaded patch archives for a bound game.';

  @override
  String get install => 'Install';

  @override
  String get installPatch => 'Install patch';

  @override
  String get patchInstallComplete =>
      'The patch was installed and the original files were backed up.';

  @override
  String get patchPackage => 'Patch package';

  @override
  String patchFileCount(String count) {
    return '$count files';
  }

  @override
  String get installedPatchState => 'Installed';

  @override
  String get patchConflictTitle => 'Possible conflict';

  @override
  String patchConflictWarning(String count) {
    return '$count files were already touched by an installed patch. Installing this archive may override its files.';
  }

  @override
  String get patchWillReplaceFiles => 'Files to back up and replace';

  @override
  String get noFilesWillBeReplaced =>
      'No existing game files will be replaced.';

  @override
  String get patchWillAddFiles => 'Files to add';

  @override
  String get noFilesWillBeAdded => 'This patch adds no new files.';

  @override
  String andMoreFiles(String count) {
    return 'and $count more files';
  }

  @override
  String get uninstallPatch => 'Uninstall patch';

  @override
  String get uninstallPatchConfirmation =>
      'Restore the original files recorded by the patch manifest and remove files added by this patch?';

  @override
  String get patchUninstallComplete =>
      'The patch was uninstalled and the recorded files were restored.';

  @override
  String get patchArchiveUnavailable =>
      'The downloaded patch archive is no longer available.';

  @override
  String get gameVersionUnavailable =>
      'The Steam build ID could not be read from appmanifest. Patch files cannot be changed safely without it.';

  @override
  String gameBuildVersion(String version) {
    return 'Steam build $version';
  }

  @override
  String get gameVersionMismatchShort =>
      'backup invalid for the current game version';

  @override
  String get patchVersionChangedBeforeInstall =>
      'The game version changed after the existing patch was installed. Uninstall the existing patch and validate the game files in Steam before installing another patch.';

  @override
  String get patchBackupInvalidatedTitle => 'Game version changed';

  @override
  String patchBackupInvalidatedMessage(String installed, String current) {
    return 'The patch was installed for build $installed, but the current build is $current. FlSteamLua removed files added by this patch and kept existing game files unchanged because the old-version backup is no longer safe. Validate the game files in Steam to restore updated originals.';
  }

  @override
  String get bindGame => 'Bind game';

  @override
  String boundGame(String game, String appId) {
    return '$game · AppID $appId';
  }

  @override
  String get bindGameToManagePatches => 'Bind a game to manage patches';

  @override
  String get bindGameToManagePatchesDescription =>
      'Patch installation, conflict checks, backups, and uninstall records belong to one installed game.';

  @override
  String get gameDirectoryRequiredForPatchManager => 'Game directory required';

  @override
  String get gameDirectoryRequiredForPatchManagerDescription =>
      'The patch manager cannot install or uninstall files until this game has a local installation directory.';

  @override
  String get installedPatches => 'Installed patches';

  @override
  String get noInstalledPatches =>
      'No patch from this manager is currently installed.';

  @override
  String installedAtLabel(String date) {
    return 'Installed $date';
  }

  @override
  String get patchArchives => 'Downloaded archives';

  @override
  String get noDownloadedPatches => 'No downloaded patches';

  @override
  String get noDownloadedPatchesDescription =>
      'Drop patch archives here or import files.';

  @override
  String get gameDirectoryUnavailable => 'The game directory is unavailable.';

  @override
  String get emulatorNotDownloaded => 'No Goldberg release is cached.';

  @override
  String currentEmulatorVersion(String version) {
    return 'Cached version: $version';
  }

  @override
  String get goldbergDeployDescription =>
      'Replace the Steam API DLLs found in this game with the cached Goldberg build.';

  @override
  String get connectionAndIdentity => 'Connection and identity';

  @override
  String get steamId => 'SteamID';

  @override
  String get dlcIds => 'DLC IDs';

  @override
  String get depotIds => 'Depot IDs';

  @override
  String get steamInterfaces => 'Steam interfaces';

  @override
  String get steamInput => 'Steam Input';

  @override
  String get contentConfiguration => 'Content configuration';

  @override
  String get behavior => 'Behavior';

  @override
  String get configurationActions => 'Configuration actions';

  @override
  String get jsonDefinitions => 'JSON definitions';

  @override
  String get luaExtraction => 'Lua extraction';

  @override
  String get extractionStageWaiting => 'Waiting to extract';

  @override
  String get extractionStageConnecting => 'Connecting to Steam';

  @override
  String get extractionStageReading => 'Reading Steam data';

  @override
  String get extractionStageExtracting => 'Collecting extracted files';

  @override
  String get extractionStageWriting => 'Writing to the folder';

  @override
  String get extractionOutputFolder => 'Output folder';

  @override
  String get luaExtractionAppIdsHint => 'Enter one or more AppIDs…';

  @override
  String get luaExtractionDescription => 'Extract game Lua files and manifests';

  @override
  String get luaExtractionBatchHint =>
      'Enter one or more AppIDs, separated by spaces, commas or new lines. Picking a local game adds it to the list.';

  @override
  String get luaExtractionManagedOutput =>
      'The app manages extraction files. Tasks show live progress and logs; completed files are available from extraction history.';

  @override
  String get luaExtractionAccountHint =>
      'The selected account connects independently of the Steam client. Current is the default; you can select a remembered account or sign in to another account.';

  @override
  String luaExtractionDefaultAccount(String accountName) {
    return 'Current · $accountName';
  }

  @override
  String get luaExtractionCredentialsRequired =>
      'Enter your account name and password.';

  @override
  String luaExtractionSignInRequired(String accountName) {
    return 'Sign in to $accountName from the extraction page, then retry the task.';
  }

  @override
  String luaExtractionQueued(int count) {
    return '$count extraction tasks added. You can continue adding games.';
  }

  @override
  String luaExtractionWaiting(String appId) {
    return 'Waiting to extract AppID $appId';
  }

  @override
  String luaExtractionUsingAccount(String accountName) {
    return 'Connecting extraction account $accountName';
  }

  @override
  String luaExtractionQueryingApp(String appId) {
    return 'Querying Steam app $appId';
  }

  @override
  String luaExtractionRequestingKey(String id) {
    return 'Requesting depot key $id';
  }

  @override
  String luaExtractionDownloadingManifest(String id) {
    return 'Downloading manifest for depot $id';
  }

  @override
  String luaExtractionManifestCode(String id) {
    return 'Requesting manifest code for depot $id';
  }

  @override
  String get luaExtractionContentServer => 'Selecting a Steam content server';

  @override
  String luaExtractionCdnAuthorization(String id) {
    return 'Requesting CDN authorization for depot $id';
  }

  @override
  String luaExtractionDlcWarning(String id, String error) {
    return 'DLC $id: $error';
  }

  @override
  String luaExtractionDepotWarning(String id, String error) {
    return 'Depot $id: $error';
  }

  @override
  String luaExtractionManifestWarning(String id, String error) {
    return 'Manifest $id: $error';
  }

  @override
  String get luaExtractionNoKeys =>
      'No authorized depot keys were returned. Check that this account owns the game.';

  @override
  String luaExtractionCompletedWithWarnings(
    String keys,
    String manifests,
    int count,
  ) {
    return '$keys depot keys · $manifests manifests · $count items incomplete';
  }

  @override
  String get luaExtractionHistory => 'Extraction history';

  @override
  String get luaExtractionHistoryEmpty => 'No extraction history';

  @override
  String get luaExtractionHistoryEmptyHint =>
      'Completed extractions appear here. Share Lua files or the complete ZIP, extract again, or delete files.';

  @override
  String get luaExtractionShareLua => 'Share Lua';

  @override
  String get luaExtractionShareZip => 'Share complete ZIP';

  @override
  String get luaExtractionShared => 'Extraction files shared';

  @override
  String get luaExtractionShareUnavailable =>
      'File sharing is unavailable. Open the extraction folder to access the files.';

  @override
  String luaExtractionDeleteConfirmation(int count) {
    return 'Delete $count extraction records and their saved files?';
  }

  @override
  String luaExtractionDeleted(int count) {
    return 'Deleted $count extraction records';
  }

  @override
  String denuvoExtractionTask(String name) {
    return 'Extract tickets · $name';
  }

  @override
  String denuvoExtractionWaiting(String name) {
    return 'Waiting to extract tickets for $name';
  }

  @override
  String denuvoExtractionReading(String name) {
    return 'Reading tickets for $name from local Steam';
  }

  @override
  String get denuvoExtractionSaving => 'Saving tickets and extraction history';

  @override
  String denuvoExtractionSaved(String name) {
    return 'Tickets for $name saved to extraction history';
  }

  @override
  String get denuvoExtractionValidityNotice =>
      'Obtaining ETicket starts a 30-minute validity window immediately. Exporting again does not fetch new Steam credentials or reset the timer.';

  @override
  String get denuvoExtractionQueued =>
      'Ticket extraction added to tasks. You can continue extracting other games.';

  @override
  String get denuvoExtractionManagedOutput =>
      'The app manages ticket files. View progress and logs in Tasks, and manage completed files from extraction history in the toolbar.';

  @override
  String get denuvoExtractionHistory => 'Ticket extraction history';

  @override
  String get denuvoExtractionHistoryEmpty => 'No ticket extraction history';

  @override
  String get denuvoExtractionShared => 'Ticket file shared';

  @override
  String get denuvoExtractionExported => 'Ticket file exported';

  @override
  String denuvoExtractionDeleteConfirmation(int count) {
    return 'Delete $count ticket extraction records and their saved files?';
  }

  @override
  String get denuvoShareTxt => 'Share TXT tickets';

  @override
  String get denuvoShareCw => 'Share CW tickets';

  @override
  String denuvoExtractionRecordedAt(String time) {
    return 'Extracted · $time';
  }

  @override
  String denuvoCwExportedAt(String time) {
    return 'Latest CW export · $time';
  }

  @override
  String get denuvoDeleteExpiredRecords =>
      'Delete records with expired ETickets';

  @override
  String get denuvoTicketExtraction => 'Denuvo ticket extraction';

  @override
  String get denuvoTicketExtractionDescription =>
      'Extract AppTicket and ETicket from the signed-in local Steam user. The account must own the game.';

  @override
  String get denuvoTicketExtractionSummary =>
      'Extract game authorization tickets from Steam';

  @override
  String get steamLoginRequired =>
      'Sign in to Steam before extracting Lua content.';

  @override
  String get useLocalSteamLogin => 'Use local Steam login';

  @override
  String get useLocalSteamLoginDescription =>
      'Read the signed-in Steam account from local.vdf without entering a password.';

  @override
  String get localSteamLoginUnavailable =>
      'No usable local Steam login was found. Start Steam and sign in, or use the manual login below.';

  @override
  String get realOwnershipRequiredNotice =>
      'Real ownership is required: only use extraction for games you personally own. This app does not verify purchases.';

  @override
  String get notSignedIn => 'Not signed in';

  @override
  String get luaLoginDescription =>
      'Extraction will try the local Steam session. You can also sign in from the account page.';

  @override
  String get appIdForExtraction => 'Game AppID';

  @override
  String get outputDirectory => 'Output directory';

  @override
  String get useDefaultOutputDirectory =>
      'Use the application downloads directory';

  @override
  String get extractionTarget => 'Extraction target';

  @override
  String get extractionOptions => 'Extraction options';

  @override
  String get copyAchievements => 'Include local achievement cache';

  @override
  String get extractionResult => 'Extraction result';

  @override
  String extractingLua(String appId) {
    return 'Extracting Lua for AppID $appId';
  }

  @override
  String get extractLua => 'Extract Lua';

  @override
  String luaExtractionComplete(String keys, String manifests) {
    return '$keys depot keys · $manifests manifests';
  }

  @override
  String get ownershipRequired =>
      'This Steam account does not truly own this game.';

  @override
  String get steamMustBeRunningAndSignedIn =>
      'Start Steam and sign in to the account that owns this game first.';

  @override
  String get outputDirectoryDoesNotExist =>
      'The output directory does not exist.';

  @override
  String get ticketExtractionFileHeader =>
      'Extracted by FlSteamLua. Use the ticket before it expires.';

  @override
  String ticketExtractionComplete(String path) {
    return 'Ticket written to $path';
  }

  @override
  String get ticketExtractionOptions => 'Ticket options';

  @override
  String get extractDenuvoTicket => 'Extract tickets';

  @override
  String get openAuthorizationPage => 'Open authorization page';

  @override
  String get patchesRestore => 'Patches & restore';

  @override
  String get tickets => 'Tickets';

  @override
  String get gameDirectory => 'Game directory';

  @override
  String get selectGameDirectory => 'Select game directory';

  @override
  String get choose => 'Choose';

  @override
  String get patchInstallation => 'Patch installation';

  @override
  String
  get previewFilesBeforeInstallationOriginalsAreBackedUpAndLaterChangesAreCheckedBeforeRest =>
      'Preview files before installation. Originals are backed up, and later changes are checked before restoration.';

  @override
  String get choosePatchArchive => 'Choose patch archive';

  @override
  String get inspectExecutable => 'Inspect executable';

  @override
  String
  get downloadTheUpstreamWindowsReleaseOnDemandDeploymentReplacesExistingSteamApiDllsAndCre =>
      'Download the upstream Windows release on demand. Deployment replaces existing Steam API DLLs and creates a restorable backup; edit configuration in the next tab.';

  @override
  String get downloadUpdateEmulator => 'Download/update emulator';

  @override
  String get deployGoldberg => 'Deploy Goldberg';

  @override
  String
  get replaceSteamApiDllsInThisGameDirectoryOriginalFilesWillBeSavedInApplicationBackups =>
      'Replace Steam API DLLs in this game directory? Original files will be saved in application backups.';

  @override
  String get deployToThisGame => 'Deploy to this game';

  @override
  String get patchBackups => 'Patch backups';

  @override
  String get noPatchBackupsForThisGame => 'No patch backups for this game.';

  @override
  String get restored => 'Restored';

  @override
  String get available => 'Available';

  @override
  String get restore2 => 'Restore';

  @override
  String get inspectPatchArchive => 'Inspect patch archive';

  @override
  String get thisArchiveContainsManifestsOnlyImportItFromTheLibrary =>
      'This archive contains manifests only. Import it from the library.';

  @override
  String get restorePatchBackup => 'Restore patch backup';

  @override
  String get restorePatch => 'Restore patch';

  @override
  String get fileHasChanged => 'File has changed';

  @override
  String
  get theseFilesWereModifiedAfterPatchInstallationReplaceThemWithTheOriginalBackupsAnyway =>
      'These files were modified after patch installation. Replace them with the original backups anyway?';

  @override
  String get inspectPeExecutable => 'Inspect PE executable';

  @override
  String
  get aBindSectionWasFoundAutomaticUnpackingIsNotIncludedTheOriginalSteamlessCodeDeclaresCc =>
      'A .bind section was found. Automatic unpacking is not included: the original Steamless code declares CC BY-NC-ND 4.0 and cannot be ported into this GPL distribution. This file was not modified.';

  @override
  String get noBindSectionFoundThisDoesNotIdentifyOtherProtectionTypes =>
      'No .bind section found; this does not identify other protection types.';

  @override
  String get downloadGoldberg => 'Download Goldberg';

  @override
  String get downloadEmulator => 'Download emulator';

  @override
  String get emulatorConfiguration => 'Emulator configuration';

  @override
  String
  get unknownIniKeysArePreservedInputIsValidatedAndConfigurationFilesAreBackedUpBeforeSavin =>
      'Unknown INI keys are preserved. Input is validated and configuration files are backed up before saving.';

  @override
  String get accountName => 'Account name';

  @override
  String get applicationTicketBase64 => 'Application ticket (Base64)';

  @override
  String get languageCode => 'Language code';

  @override
  String get listenPort => 'Listen port';

  @override
  String get localSavePath => 'Local save path';

  @override
  String get supportedLanguages => 'Supported languages';

  @override
  String get customBroadcasts => 'Custom broadcasts';

  @override
  String get disableNetworking => 'Disable networking';

  @override
  String get offlineMode => 'Offline mode';

  @override
  String get allDlc => 'All DLC';

  @override
  String get emulatedCloudSaves => 'Emulated cloud saves';

  @override
  String get createCloudDirectory => 'Create cloud directory';

  @override
  String get experimentalOverlay => 'Experimental overlay';

  @override
  String get saveGoldbergConfiguration => 'Save Goldberg configuration';

  @override
  String get saveConfiguration => 'Save configuration';

  @override
  String get achievementsStatsItemsJson => 'Achievements/stats/items JSON';

  @override
  String get exportZip => 'Export ZIP';

  @override
  String get importConfigurationZip => 'Import configuration ZIP';

  @override
  String get reload2 => 'Reload';

  @override
  String get editJsonDefinitions => 'Edit JSON definitions';

  @override
  String get applyToDraft => 'Apply to draft';

  @override
  String get exportConfiguration => 'Export configuration';

  @override
  String get exportGoldbergConfiguration => 'Export Goldberg configuration';

  @override
  String get importConfiguration => 'Import configuration';

  @override
  String get existingConfigurationWillBeBackedUpBeforeReplacementContinue =>
      'Existing configuration will be backed up before replacement. Continue?';

  @override
  String get importGoldbergConfiguration => 'Import Goldberg configuration';

  @override
  String get authorizationTickets => 'Authorization';

  @override
  String get authorizationInformation => 'Authorization details';

  @override
  String get noActiveAuthorization => 'No authorization file is loaded.';

  @override
  String get ticketWarnings => 'Attention';

  @override
  String get ticketTools => 'Ticket tools';

  @override
  String get ticketExport => 'Export';

  @override
  String get ticketRecovery => 'Credential rollback';

  @override
  String get useAuthorization => 'Use authorization';

  @override
  String get ticketRecords => 'Records';

  @override
  String get ticketRecordApplied => 'Applied';

  @override
  String ticketRecordSummary(String time, String source, String appId) {
    return '$time · $source · AppID $appId';
  }

  @override
  String ticketRecordOwner(String steamId) {
    return 'Authorization account $steamId';
  }

  @override
  String get ticketRecordWriteFailed =>
      'Authorization was applied, but the usage record could not be saved.';

  @override
  String get ticketRecordLoadFailed =>
      'Authorization records could not be read. The record file may be damaged.';

  @override
  String get ticketSourceText => 'FlSteamLua TXT';

  @override
  String get denuvoAuthorization => 'Denuvo authorization';

  @override
  String get denuvoAuthorizationDescription =>
      'Extract, import and manage AppTicket, ETicket and usage records in TXT or CW ticket files. Changing authorization identity requires an explicit selection.';

  @override
  String
  get importedTicketsTxtFilesAreCheckedForAppidAndPayloadLengthsLocalBackupsUseCurrentUserW =>
      'Imported TXT or CW ticket files are checked for AppID, identity and payload lengths. Applying a ticket automatically creates an encrypted backup of the credentials being replaced; the Steam registry changes only on apply.';

  @override
  String get importTicketFile => 'Import ticket file';

  @override
  String get importOneTicketFileAtATime => 'Import one ticket file at a time.';

  @override
  String get dropAuthorizationTicketFile =>
      'Drop to import an authorization file';

  @override
  String get ticketFileTypeUnsupported =>
      'Only TXT or CW ticket files are supported.';

  @override
  String get applyToSteam => 'Apply to Steam';

  @override
  String get exportPlaintextFile => 'Export plaintext file';

  @override
  String get validateTicketFile => 'Validate ticket file';

  @override
  String get applySteamTicket => 'Apply tickets';

  @override
  String get applyTicket => 'Write tickets';

  @override
  String get exportPlaintextTicket => 'Export plaintext ticket';

  @override
  String get exportTicket => 'Export ticket';

  @override
  String get configureTheReleaseRepositoryForThisFlutterApplicationFirst =>
      'Configure the release repository for this Flutter application first.';

  @override
  String get checkApplicationUpdates => 'Check application updates';

  @override
  String get setStartupRegistration => 'Set startup registration';

  @override
  String get setSteamOfflineMode => 'Set Steam offline mode';

  @override
  String get selectTheSteamFolderFirst => 'Select the Steam folder first.';

  @override
  String get setFriendPresence => 'Set friend presence';

  @override
  String get backgroundAndStartupPreferences => 'Background and startup';

  @override
  String get refreshStartupState => 'Refresh startup state';

  @override
  String get refreshSteamState => 'Refresh Steam state';

  @override
  String get automaticTasks => 'Automatic tasks';

  @override
  String get refreshTheLibraryAutomatically =>
      'Refresh the library automatically';

  @override
  String
  get watchManifestsAndLuaFilesAndScanAtTheSelectedIntervalRefreshManuallyFromTheLibraryWhe =>
      'Watch manifests and Lua files and scan at the selected interval. Refresh manually from the library when disabled.';

  @override
  String get refreshInterval => 'Refresh interval';

  @override
  String seconds(String seconds) {
    return '$seconds seconds';
  }

  @override
  String get checkForApplicationUpdatesAutomatically =>
      'Check for application updates automatically';

  @override
  String
  get checkAtStartupAndEvery24HoursUsingTheConfiguredFlutterApplicationReleaseRepository =>
      'Check when the selected interval has elapsed using the configured Flutter application release repository.';

  @override
  String get applicationUpdateCheckInterval => 'Application update interval';

  @override
  String get checkForKernelUpdatesAutomatically =>
      'Check for kernel updates automatically';

  @override
  String get kernelUpdateCheckInterval => 'Kernel update interval';

  @override
  String get checkForCloudPluginUpdatesAutomatically =>
      'Check for cloud save plugin updates automatically';

  @override
  String get cloudPluginUpdateCheckInterval =>
      'Cloud save plugin update interval';

  @override
  String get checkCloudPluginUpdate => 'Check cloud save plugin updates';

  @override
  String cloudPluginUpdateNotification(String version) {
    return 'Cloud save plugin $version is available';
  }

  @override
  String get everyHour => 'Every hour';

  @override
  String get everyDay => 'Every day';

  @override
  String everyHours(String hours) {
    return 'Every $hours hours';
  }

  @override
  String everyDays(String days) {
    return 'Every $days days';
  }

  @override
  String get updateKeySubscriptionsAutomatically =>
      'Update database sources automatically';

  @override
  String
  get whenEnabledCheckEnabledSubscriptionsHourlyAndDownloadUpdatesWhenTheirSourceIntervalIs =>
      'When enabled, check enabled subscriptions hourly and download updates when their source interval is due.';

  @override
  String newVersion(String version) {
    return 'New version $version';
  }

  @override
  String get viewReleaseNotesAndDownloadsInSettings =>
      'View release notes and downloads in Settings.';

  @override
  String get startup => 'Startup';

  @override
  String get steamState => 'Steam state';

  @override
  String get launchFlsteamluaAtSignIn => 'Launch FlSteamLua at sign-in';

  @override
  String get rememberLastTab => 'Reopen the last tab on startup';

  @override
  String get readTheCurrentStateWithTheRefreshButton =>
      'Read the current state with the refresh button.';

  @override
  String get startWhenTheCurrentUserSignsInToWindows =>
      'Start when the current user signs in to Windows.';

  @override
  String get broadcastPlayStatusToFriends => 'Friend presence for Lua games';

  @override
  String
  get allowTheKernelToShowPlayStatusToSteamFriendsThroughSpacewarDisableToHideTheseBroadcas =>
      'Allow the kernel to show play status to Steam friends through Spacewar. Disable to hide these broadcasts.';

  @override
  String get broadcastStateHasNotBeenReadYet =>
      'Broadcast state has not been read yet.';

  @override
  String get steamOfflineMode => 'Steam offline mode';

  @override
  String
  get setOfflineOptionsForTheMostRecentAccountAppliesOnTheNextSteamLaunchWithoutRestartingS =>
      'Set offline options for the most recent account. Applies on the next Steam launch without restarting Steam automatically.';

  @override
  String get noRecentSteamAccountWasReadSignInToSteamThenRefreshTheState =>
      'No recent Steam account was read. Sign in to Steam, then refresh the state.';

  @override
  String lastBackgroundTaskFailure(String backgroundError) {
    return 'Last background task failure: $backgroundError';
  }

  @override
  String get steamGuardVerification => 'Steam Guard verification';

  @override
  String get enterTheCodeFromYourEmail => 'Enter the code from your email.';

  @override
  String get enterYourSteamMobileAuthenticatorCode =>
      'Enter your Steam mobile authenticator code.';

  @override
  String get approveThisSignInInTheSteamMobileAppThenContinue =>
      'Approve this sign-in in the Steam mobile app, then continue.';

  @override
  String get code => 'Code';

  @override
  String get signInToSteam => 'Sign in to Steam';

  @override
  String get enterAValidAppid => 'Enter a valid AppID';

  @override
  String get selectTheExportFolder => 'Select the export folder';

  @override
  String extractGame(String id) {
    return 'Extract game $id';
  }

  @override
  String get depotKeys => 'Depot keys';

  @override
  String get savedManifests => 'Saved manifests';

  @override
  String get itemsNotCompleted => 'Items not completed';

  @override
  String get filesSaved => 'Files saved';

  @override
  String get steamAccountExtraction => 'Steam account & extraction';

  @override
  String
  get connectToSteamToExportManifestsAccessibleToThisAccountYourPasswordIsUsedOnlyForSignIn =>
      'Connect to Steam to export manifests accessible to this account. Your password is used only for sign-in.';

  @override
  String get connectedToSteam => 'Connected to Steam';

  @override
  String get signOut => 'Sign out';

  @override
  String get signOutAndForgetSession => 'Sign out and forget session';

  @override
  String get accountName2 => 'Account name';

  @override
  String get password => 'Password';

  @override
  String get signIn => 'Sign in';

  @override
  String get restoreSteamSession => 'Restore Steam session';

  @override
  String get useSavedSession => 'Use saved session';

  @override
  String get exportLuaManifests => 'Export Lua & manifests';

  @override
  String get includeAccessibleDlc => 'Include accessible DLC';

  @override
  String get downloadManifestFiles => 'Download manifest files';

  @override
  String get pinCurrentPublicManifestVersions =>
      'Pin current public manifest versions';

  @override
  String get chooseFolderExport => 'Choose folder & export';

  @override
  String get store => 'Store';

  @override
  String get storeDlcLabel => 'DLC';

  @override
  String get viewBaseGame => 'View base game';

  @override
  String get baseGameUnavailable =>
      'Steam did not provide the base game for this DLC.';

  @override
  String get dlcAddRedirectedToBaseGame =>
      'Add this DLC through its base game. The base game page has been opened.';

  @override
  String get discoverGamesPurchaseAndInstallThroughSteam =>
      'Discover games. Purchase and install through Steam.';

  @override
  String get searchGameTitles => 'Search game titles';

  @override
  String get showAdultContent => 'Show adult content';

  @override
  String get hideAdultContent => 'Hide adult content';

  @override
  String get storeRegion => 'Store region';

  @override
  String get regionChinaMainland => 'Mainland China';

  @override
  String get regionHongKong => 'Hong Kong, China';

  @override
  String get regionTaiwan => 'Taiwan, China';

  @override
  String get regionUnitedStates => 'United States';

  @override
  String get regionJapan => 'Japan';

  @override
  String get regionSouthKorea => 'South Korea';

  @override
  String get regionSingapore => 'Singapore';

  @override
  String get regionUnitedKingdom => 'United Kingdom';

  @override
  String get regionGermany => 'Germany';

  @override
  String get regionFrance => 'France';

  @override
  String get regionCanada => 'Canada';

  @override
  String get regionAustralia => 'Australia';

  @override
  String get regionBrazil => 'Brazil';

  @override
  String get regionRussia => 'Russia';

  @override
  String get regionArgentina => 'Argentina';

  @override
  String get search => 'Search';

  @override
  String get popular => 'Popular';

  @override
  String get newReleases => 'New releases';

  @override
  String get specials => 'Specials';

  @override
  String get comingSoon => 'Coming soon';

  @override
  String get noMatchingGames2 => 'No matching games';

  @override
  String get storeUnavailable => 'Store unavailable';

  @override
  String get reload3 => 'Reload';

  @override
  String ofGames(String itemsCount, String total) {
    return '$itemsCount of $total games';
  }

  @override
  String get loadMore => 'Load more';

  @override
  String get allResultsLoaded => 'All results loaded';

  @override
  String get viewStorePrice => 'View store price';

  @override
  String get viewFixFiles => 'View fix files';

  @override
  String get fixFiles => 'Fix files';

  @override
  String get downloadOnlineFix => 'Download online fix';

  @override
  String get downloaded => 'Downloaded';

  @override
  String get archivePasswordOnlineFixMe => 'Archive password: online-fix.me';

  @override
  String get copyPassword => 'Copy password';

  @override
  String get instructionsOriginalText => 'Instructions (original text)';

  @override
  String get showMore => 'Show more';

  @override
  String get showLess => 'Show less';

  @override
  String get filesAndInstructionsAreSavedInASeparateFolderForEachGame =>
      'Files and instructions are saved in a separate folder for each game.';

  @override
  String get sourcePage => 'Source page';

  @override
  String get parentFolder => 'Parent folder';

  @override
  String get cancelDownload => 'Cancel download';

  @override
  String get download => 'Download';

  @override
  String get noFixFilesAreAvailableInThisDirectory =>
      'No fix files are available in this directory.';

  @override
  String get noMatchingOnlineFixes => 'No matching online fixes';

  @override
  String get noOnlineFixesAvailable =>
      'No online fixes are available right now';

  @override
  String get searchAGameForFixFilesAndInstructions =>
      'Search a game for fix files and instructions';

  @override
  String get sourceOnlineFixMe => 'Source: online-fix.me';

  @override
  String get onlineFixPatchSource => 'Online patches (OnlineFix)';

  @override
  String get fixActions => 'Fix actions';

  @override
  String get backToResults => 'Back to results';

  @override
  String get searchOnlineFixes => 'Search online fixes';

  @override
  String get patchDownloadAndInstall => 'Download and install';

  @override
  String get spacewar480Multiplayer => 'Spacewar (480) multiplayer';

  @override
  String
  get withAKernelThatSupportsOst480MultiplayerLaunchOptionsMapTheGameToSpacewarBothPlayersM =>
      'With a kernel that supports OST 480 multiplayer, launch options map the game to Spacewar. Both players must use the same multiplayer method.';

  @override
  String get setup => 'Setup';

  @override
  String
  get message1RightClickTheGameInSteamAndOpenProperties2AddTheOptionBelowToLaunchOptions3St =>
      '1. Right-click the game in Steam and open Properties.\n2. Add the option below to Launch Options.\n3. Start the game. Remove the option to restore the default.';

  @override
  String get copyLaunchOption => 'Copy launch option';

  @override
  String
  get requiresACompatibleKernelAndLobbyBasedGameOnlyOneSuchGameCanRunAtATime =>
      'Requires a compatible kernel and lobby-based game; only one such game can run at a time.';

  @override
  String get downloads => 'Downloads';

  @override
  String get spacewar480 => 'Spacewar (480)';

  @override
  String get previousPage => 'Previous page';

  @override
  String get nextPage => 'Next page';

  @override
  String get goToPage => 'Go to page';

  @override
  String get pageNumber => 'Page';

  @override
  String pageOutOfRange(int totalPages) {
    return 'Enter a page between 1 and $totalPages';
  }

  @override
  String get downloadTrainer => 'Download trainer';

  @override
  String get thisArchiveIsAvailableForDirectDownload =>
      'This archive is available for direct download.';

  @override
  String get addGameBinding => 'Add game binding';

  @override
  String get editGameBinding => 'Edit game binding';

  @override
  String get chooseFromLibrary => 'Choose from library';

  @override
  String get enterAValidAppid2 => 'Enter a valid AppID';

  @override
  String get gameName => 'Game name';

  @override
  String get enterTheGameName => 'Enter the game name';

  @override
  String get gameExecutable => 'Game executable';

  @override
  String get chooseGameExecutable => 'Choose game executable';

  @override
  String get trainerExecutable => 'Trainer executable';

  @override
  String get chooseTrainerExecutable => 'Choose trainer executable';

  @override
  String get useADownloadedTrainer => 'Use a downloaded trainer';

  @override
  String get startAndStopWithTheGame => 'Start and stop with the game';

  @override
  String get deleteTrainer => 'Delete trainer';

  @override
  String get associatedGameBindingsWillAlsoBeRemoved =>
      'Associated game bindings will also be removed.';

  @override
  String get delete => 'Delete';

  @override
  String get searchGameNames => 'Search game names';

  @override
  String get clear => 'Clear';

  @override
  String get recentUpdates => 'Recent updates';

  @override
  String get allTrainers => 'All trainers';

  @override
  String get archive => 'Archive';

  @override
  String get trainers2 => 'trainers';

  @override
  String get loadingFling => 'Loading FLiNG…';

  @override
  String get noMatchingTrainers => 'No matching trainers';

  @override
  String get downloadAgain => 'Download again';

  @override
  String get myTrainers => 'My trainers';

  @override
  String get downloadFolder => 'Download folder';

  @override
  String get noDownloadedTrainers => 'No downloaded trainers';

  @override
  String get downloadFromBrowseThenOpenArchivesToExtractAndBindAnExecutable =>
      'Download from Browse, then open archives to extract and bind an executable.';

  @override
  String get stop3 => 'Stop';

  @override
  String get open => 'Open';

  @override
  String get manageTrainer => 'Manage trainer';

  @override
  String get bindToGame => 'Bind to game';

  @override
  String get openContainingFolder => 'Open containing folder';

  @override
  String get createDesktopShortcut => 'Create desktop shortcut';

  @override
  String get gameAndTrainerBindings => 'Game and trainer bindings';

  @override
  String get addBinding => 'Add binding';

  @override
  String get bindALocalTrainerToAGame => 'Bind a local trainer to a game';

  @override
  String get enabledTrainersStartAndStopWithTheDetectedGameProcess =>
      'Enabled trainers start and stop with the detected game process.';

  @override
  String get launch2 => 'Launch';

  @override
  String get editBinding => 'Edit binding';

  @override
  String get removeBinding => 'Remove binding';

  @override
  String get browse => 'Browse';

  @override
  String get gameBindings => 'Game bindings';

  @override
  String get operationFailed => 'Operation failed';

  @override
  String get startupConfiguration => 'Startup configuration';

  @override
  String get databaseSourceConfigurationIncompatible =>
      'Incompatible database source configuration';

  @override
  String get databaseSourceConfigurationIncompatibleDescription =>
      'The database source configuration is incompatible with this version, so database sources could not load. Removing key-cache-subscriptions.json will restore the bundled sources. Custom sources and parameters will need to be configured again.';

  @override
  String get databaseSourceConfigurationKeep => 'Not now';

  @override
  String get databaseSourceConfigurationRemove => 'Remove old configuration';

  @override
  String get databaseSourceConfigurationRemoved =>
      'The old configuration was removed and the bundled database sources were restored.';

  @override
  String get appStarting => 'Starting FlSteamLua…';

  @override
  String get startupFailed => 'FlSteamLua could not start';

  @override
  String startupConfigurationIncomplete(String count) {
    return '$count startup configuration steps did not finish. Open Details for the cause.';
  }

  @override
  String get chooseOutputFolder => 'Choose output folder';

  @override
  String get luaVdfConversion => 'Lua / VDF conversion';

  @override
  String get writesNewFilesWithoutOverwritingLuaToVdfRequiresAnAppid =>
      'Writes new files without overwriting. Lua to VDF requires an AppID.';

  @override
  String get appidOptional => 'AppID (optional)';

  @override
  String get includeManifestPinsWhenConvertingVdf =>
      'Include manifest pins when converting VDF';

  @override
  String get convert => 'Convert';

  @override
  String get convertFiles => 'Convert files';

  @override
  String get chooseSourceFolder => 'Choose source folder';

  @override
  String get batchConversion => 'Batch conversion';

  @override
  String get pinGameVersion => 'Pin game version';

  @override
  String get addDlcAppids => 'Add DLC AppIDs';

  @override
  String get dlcAppidsSeparatedBySpacesCommasOrNewlines =>
      'DLC AppIDs separated by spaces, commas or newlines';

  @override
  String get addToLua => 'Add to Lua';

  @override
  String get addDlc => 'Add DLC';

  @override
  String get environmentDiagnostics => 'Environment diagnostics';

  @override
  String get manifestMonitorAndDownloadRepair =>
      'Manifest monitor and download repair';

  @override
  String
  get watchNewSteamContentLogRequestsAndDownloadManifestsFromCodeProvidersAndSteamCdnIntoDe =>
      'Watch new Steam content_log requests and download manifests through request codes and Steam CDN or the selected manifest file source into depotcache. Tasks continue across pages.';

  @override
  String get noLogEntriesYet => 'No log entries yet';

  @override
  String get stopMonitoring => 'Stop monitoring';

  @override
  String get startMonitoring => 'Start monitoring';

  @override
  String get tools => 'Tools';

  @override
  String get convertLuaVdfAndAcfFilesToASeparateOutputFolder =>
      'Convert Lua, VDF and ACF files or folders';

  @override
  String get convertAFolder => 'Convert a folder';

  @override
  String get processAllSupportedFilesInAFolder =>
      'Process all supported files in a folder';

  @override
  String get manifestMonitoring => 'Manifest request monitoring';

  @override
  String get fetchMissingManifestsRequestedBySteam =>
      'Fetch missing manifests for Steam downloads';

  @override
  String get appendDlcEntriesWithoutDuplicatingExistingRecords =>
      'Append DLC entries without duplicating existing records';

  @override
  String get gameTools => 'Game tools';

  @override
  String get gamePatchesToolDescription =>
      'Get and manage online and offline patches';

  @override
  String get searchDownloadAndBindTrainers =>
      'Find, download and bind game trainers';

  @override
  String get findOnlineFixesAndDownloadFiles =>
      'Find online fixes and download files';

  @override
  String get openTool => 'Open tool';

  @override
  String get maintenance => 'Maintenance';

  @override
  String get diagnostics => 'Diagnostics';

  @override
  String get steamPathClientAndDataDirectories =>
      'Steam path, client and data directories';

  @override
  String get openLogFolder => 'Open log folder';

  @override
  String get logFolder => 'Log folder';

  @override
  String get openBackupFolder => 'Open backup folder';

  @override
  String get backupFolder => 'Backup folder';

  @override
  String get openFlsteamlua => 'Open FlSteamLua';

  @override
  String get quit => 'Quit';

  @override
  String get collapseSidebar => 'Collapse sidebar';

  @override
  String get expandSidebar => 'Expand sidebar';

  @override
  String get contentSources => 'Content sources';

  @override
  String get allSources => 'All';

  @override
  String get luaSources => 'Lua';

  @override
  String get manifestSources => 'Manifests';

  @override
  String get enabledSources => 'Enabled';

  @override
  String get failedSources => 'Needs attention';

  @override
  String get databaseSource => 'Database source';

  @override
  String get databaseDetails => 'Database details';

  @override
  String get databaseRecordCount => 'Total records';

  @override
  String databaseRecordUnit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'records',
      one: 'record',
    );
    return '$_temp0';
  }

  @override
  String get databaseCollectionCount => 'Collections';

  @override
  String get databaseValueDataSize => 'Value data size';

  @override
  String get databaseCollections => 'Collections';

  @override
  String databaseCollectionSummary(int recordCount, String valueSize) {
    final intl.NumberFormat recordCountNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String recordCountString = recordCountNumberFormat.format(
      recordCount,
    );

    return '$recordCountString records · Value data $valueSize';
  }

  @override
  String get databaseRecentUpdate => 'Last update';

  @override
  String get databaseAddedRecords => 'Added';

  @override
  String get databaseRemovedRecords => 'Removed';

  @override
  String get databaseChangedRecords => 'Changed';

  @override
  String get databaseSkippedRecords => 'Skipped';

  @override
  String get databaseUpdateStatisticsScope =>
      'Changes in Depot keys and App tokens from the last update.';

  @override
  String get databaseNoUpdateStatistics => 'No update statistics yet';

  @override
  String get databaseNoCollections => 'No collection records yet';

  @override
  String get databaseNotUpdatedDescription =>
      'This source has no saved database records yet. Update the source, then refresh to view them.';

  @override
  String get databaseLastUpdated => 'Updated at';

  @override
  String get databaseRevision => 'Database revision';

  @override
  String get databaseManualUpdates => 'Manual updates only';

  @override
  String get databaseStatus => 'Database status';

  @override
  String get sourceType => 'Type';

  @override
  String get sourceOrigin => 'Script origin';

  @override
  String get builtInSource => 'Built-in';

  @override
  String get databaseSharedFile => 'Shared database file';

  @override
  String get databaseSharedFileSize => 'Shared file size';

  @override
  String get databaseEncryption => 'Database encryption';

  @override
  String get databaseSqlCipher => 'SQLCipher';

  @override
  String get databaseSharedFileDescription =>
      'File size is for the main database shared by all sources and excludes WAL files. Value data sizes cover only this source\'s JSON values, excluding record keys and database overhead.';

  @override
  String get databaseDepotKeys => 'Depot keys';

  @override
  String get databaseAppTokens => 'App tokens';

  @override
  String get querySource => 'Online query source';

  @override
  String get manifestIds => 'Manifest IDs';

  @override
  String get manifestFiles => 'Manifest files';

  @override
  String get addContentSource => 'Add content source';

  @override
  String get newContentSource => 'New content source';

  @override
  String get newDatabaseSource => 'Blank database source';

  @override
  String get newQuerySource => 'Blank online query source';

  @override
  String get createSourceFromTemplate => 'Create from template';

  @override
  String get databaseTemplate => 'Database template';

  @override
  String get repositoryContentSource => 'GitHub repository query';

  @override
  String get importScriptSource => 'Import from local JS file';

  @override
  String get importScriptFromUrl => 'Import from URL';

  @override
  String get importLocalContent => 'Import local content';

  @override
  String get editSource => 'Edit';

  @override
  String get editScript => 'Edit script';

  @override
  String get configureSource => 'Configure source';

  @override
  String get validateScript => 'Validate script';

  @override
  String get restoreBuiltInScript => 'Restore built-in script';

  @override
  String get openScriptFolder => 'Open script folder';

  @override
  String get scriptSaved => 'Script saved';

  @override
  String get scriptIsValid => 'Script syntax and metadata are valid';

  @override
  String get theseScriptChangesHaveNotBeenSaved =>
      'These script changes have not been saved.';

  @override
  String get testSource => 'Test';

  @override
  String get updateSource => 'Update';

  @override
  String get enableSource => 'Enable';

  @override
  String get disableSource => 'Disable';

  @override
  String get deleteSource => 'Delete';

  @override
  String get deleteSourceConfirm =>
      'Delete this content source and its local configuration?';

  @override
  String get sourceConfigurationRequired => 'Setup required';

  @override
  String get sourceConfigured => 'Configured';

  @override
  String get sourceNotTested => 'Configured; not tested yet';

  @override
  String get sourceNeverUpdated => 'Not updated';

  @override
  String get noContentSources => 'No content sources yet';

  @override
  String get contentImport => 'Add to Lua library';

  @override
  String get contentImportDlcSelection => 'Choose DLC to include';

  @override
  String get contentImportDlcValidationFailed =>
      'Selected DLC content is incomplete.';

  @override
  String contentImportDlcInvalidAppIds(String ids) {
    return 'DLCs that cannot be attached or are missing content: $ids';
  }

  @override
  String contentImportDlcInvalidDepotIds(String ids) {
    return 'Depots with missing or mismatched keys: $ids';
  }

  @override
  String get contentImportDlcReconfirm =>
      'Invalid selections were cleared. Confirm the DLC selection again before previewing.';

  @override
  String contentImportDlcSelectionSummary(int selected, int total) {
    return '$selected/$total selected';
  }

  @override
  String get contentImportLuaStructure => 'Lua structure';

  @override
  String get contentImportRawLua => 'View raw Lua';

  @override
  String get contentImportAppRecords => 'App records';

  @override
  String get contentImportFiles => 'Files to import';

  @override
  String get contentImportLuaFile => 'Lua file';

  @override
  String contentImportFilesCount(int count) {
    return '$count files';
  }

  @override
  String contentImportAppIdLabel(int appId) {
    return 'AppID $appId';
  }

  @override
  String get contentImportTargetApp => 'Target game';

  @override
  String get contentImportDlcRecords => 'DLC';

  @override
  String get contentImportOtherAppRecords => 'Other or unclassified AppIDs';

  @override
  String get contentImportKeyPresent => 'Key configured';

  @override
  String get contentImportKeyAbsent => 'No key detected';

  @override
  String get contentImportNoKeyValue => 'No literal depot key provided';

  @override
  String contentImportTokenRecordInfo(int appId) {
    return 'AppID $appId · token value hidden';
  }

  @override
  String get contentImportTokenRecords => 'Access-token records';

  @override
  String get contentImportManifestPins => 'Manifest versions in Lua';

  @override
  String get contentImportStoreComparison => 'Steam Store DLC comparison';

  @override
  String get contentImportStoreMissingDlc =>
      'Listed in the Store, absent from Lua';

  @override
  String get contentImportStoreDlcUnavailable =>
      'Steam Store DLC list was unavailable; other AppIDs cannot be classified yet';

  @override
  String get contentImportNoStoreMissingDlc =>
      'All Store-listed DLCs are present in Lua';

  @override
  String get contentImportManifestCache => 'Manifest cache';

  @override
  String contentImportManifestBuildId(int buildId) {
    return 'Build ID $buildId';
  }

  @override
  String get contentImportManifestCacheNote =>
      'Steam\'s depotcache is shared by the client. An existing filename only means that cache path already has a file; the cache does not record which game originally produced it.';

  @override
  String get contentImportCacheMatches =>
      'The target already has identical content';

  @override
  String get contentImportCacheConflict =>
      'The target already has different content';

  @override
  String get contentImportCacheWillWrite => 'This cache file will be written';

  @override
  String contentImportManifestIdentity(int depotId, String manifestId) {
    return 'Depot $depotId · Manifest $manifestId';
  }

  @override
  String contentImportLuaCommandCount(int count) {
    return '$count supported Lua commands parsed';
  }

  @override
  String get luaContentSource => 'Lua content source';

  @override
  String get manifestContentSource => 'Manifest source (optional)';

  @override
  String get noManifestSource =>
      'None; let Steam or the kernel retrieve manifests';

  @override
  String get previewContent => 'Preview content';

  @override
  String get importContent => 'Import';

  @override
  String get contentImportComplete => 'Import complete';

  @override
  String get contentImportReplace => 'Replace existing files and back up';

  @override
  String get configureContentSources => 'Manage content sources';

  @override
  String get sourceName => 'Name';

  @override
  String get depotKeysUrl => 'Depot keys JSON URL';

  @override
  String get appTokensUrl => 'App tokens JSON URL';

  @override
  String get dynamicSubscriptionSource => 'Database script';

  @override
  String get dynamicSubscriptionScriptNotConfigured => 'Not configured';

  @override
  String get dynamicSubscriptionScriptDescription =>
      'The settings below come from the script\'s @param metadata.';

  @override
  String get invalidSubscriptionScript =>
      'The script needs valid metadata with @type database and update(ctx), query(ctx) and download(ctx) entry points.';

  @override
  String get sourceUpdateInterval => 'Update interval (hours)';

  @override
  String get sourceEnabled => 'Enable this content source';

  @override
  String get requiredField => 'Required';

  @override
  String get invalidUrl => 'Enter an HTTP or HTTPS URL';

  @override
  String get invalidUpdateInterval => 'Enter a whole number from 0 to 8760.';

  @override
  String get sourceTestSucceeded => 'Test succeeded';

  @override
  String get sourceTestFailed => 'Test failed';

  @override
  String get sourceUpdateComplete => 'Updated';

  @override
  String get includeDlc => 'Include DLC';

  @override
  String get pinManifestVersions => 'Pin manifest versions';

  @override
  String get refreshContentMetadata => 'Refresh depot metadata online';

  @override
  String get contentImportNoLuaSource =>
      'Add or enable a content source that provides Lua first';

  @override
  String get originalCoverUrl => 'Original cover URL';

  @override
  String get steamStoreApi => 'Steam Store API';

  @override
  String get heyboxApi => 'Heybox API';

  @override
  String get akamaiMain => 'Akamai main';

  @override
  String get akamaiBackup => 'Akamai backup';

  @override
  String get cloudflareCdn => 'Cloudflare CDN';

  @override
  String get akamaiPortrait => 'Akamai portrait';

  @override
  String get contentImportNoLocalLua =>
      'No Lua configuration with a valid addappid was found. Manifest files alone cannot add a game.';

  @override
  String get contentImportPerGame =>
      'Each game is imported independently. Failed games are listed without undoing successfully imported games.';

  @override
  String get settings => 'Settings';

  @override
  String get tools2 => 'Tools';

  @override
  String get downloadManageTrainers => 'Download & manage trainers';

  @override
  String get addLuaFromAContentSource => 'Add Lua from a content source';

  @override
  String get accountExtraction => 'Account & extraction';

  @override
  String get patchesLicenses => 'Patches & licenses';

  @override
  String get manageAchievements2 => 'Manage achievements';

  @override
  String get dashboard => 'Dashboard';

  @override
  String get showPanel => 'Show panel';

  @override
  String get hidePanel => 'Hide panel';

  @override
  String get accountExtraction2 => 'Account & extraction';

  @override
  String get steamAccount => 'Steam account';

  @override
  String get accountManagement => 'Account management';

  @override
  String get steamAccounts => 'Steam accounts';

  @override
  String get addSteamAccount => 'Add Steam account';

  @override
  String get addSteamAccountDescription =>
      'Open Steam\'s own sign-in flow. FlSteamLua never asks for your Steam password.';

  @override
  String get currentSteamAccount => 'Current';

  @override
  String get switchSteamAccount => 'Switch account';

  @override
  String get steamWillRestartToSwitchAccount =>
      'Steam will restart and switch to this account.';

  @override
  String get steamWillOpenItsOwnLogin =>
      'Steam will open its own sign-in flow. Sign in there, then return and refresh the account list.';

  @override
  String get noSteamAccounts => 'No Steam accounts found';

  @override
  String get noSteamAccountsDescription =>
      'Start Steam and sign in, then refresh this page.';

  @override
  String get searchSteamAccounts => 'Search names, accounts or Steam IDs';

  @override
  String get launchSteamOnline => 'Launch Steam online';

  @override
  String get launchSteamOffline => 'Launch Steam offline';

  @override
  String get openSteamAccountUserdata => 'Open userdata folder';

  @override
  String get copySteamId64 => 'Copy SteamID64';

  @override
  String get copySteamId3 => 'Copy SteamID3 (numeric)';

  @override
  String get steamAccountIdCopied => 'Steam account ID copied';

  @override
  String get removeSteamAccount => 'Remove account';

  @override
  String removeSteamAccountConfirm(String name) {
    return 'Remove the saved account record for “$name”? Userdata files and game saves will be kept.';
  }

  @override
  String get steamAccountRemoved => 'Account removed';

  @override
  String get chooseAFolder => 'Choose a folder';

  @override
  String get chooseTheSteamInstallationFolderContainingSteamExe =>
      'Choose the Steam installation folder containing steam.exe.';

  @override
  String get theLuaFolderDoesNotExistChooseAnExistingFolder =>
      'The Lua folder does not exist. Choose an existing folder.';

  @override
  String get refreshGameLibrary => 'Refresh game library';

  @override
  String get pathsSavedAndGameLibraryRefreshed =>
      'Paths saved and game library refreshed.';

  @override
  String get useOwnerRepositoryForExampleYournameFlsteamlua =>
      'Use owner/repository, for example yourname/FlSteamLua.';

  @override
  String get theFlsteamluaReleaseRepositoryIsNotConfigured =>
      'The FlSteamLua release repository is not configured.';

  @override
  String get youAreUsingTheLatestPublishedVersion =>
      'You are using the latest published version.';

  @override
  String get noReleaseNotesWereProvided => 'No release notes were provided.';

  @override
  String get later => 'Later';

  @override
  String get releasePage => 'Release page';

  @override
  String get downloadUpdate => 'Download update';

  @override
  String get updateLatestInstalled => 'Latest version installed';

  @override
  String get updateReinstall => 'Download and reinstall';

  @override
  String updateLatestVersion(String version) {
    return 'Latest version: $version';
  }

  @override
  String updateCurrentVersion(String version) {
    return 'Installed version: $version';
  }

  @override
  String get downloadApplicationUpdate => 'Download application update';

  @override
  String updateDownloaded(String path) {
    return 'Update downloaded: $path';
  }

  @override
  String get updateReadyTitle => 'Update ready';

  @override
  String get updateReadyDescription =>
      'The download was verified. Close FlSteamLua on the next step and run the installer now?';

  @override
  String get installUpdateNow => 'Install now';

  @override
  String get openFolder2 => 'Open folder';

  @override
  String get makeYourGameCompanionFeelAtHome =>
      'Make your game companion feel at home.';

  @override
  String get steamClientSettings => 'Steam client';

  @override
  String get steamInstallationFolder => 'Steam installation folder';

  @override
  String get theFolderContainingSteamExe => 'The folder containing steam.exe';

  @override
  String get luaFolder => 'Lua folder';

  @override
  String get saveAndRefreshLibrary => 'Save and refresh library';

  @override
  String get appearanceAndInteraction => 'Appearance and interaction';

  @override
  String get theme => 'Theme';

  @override
  String get followTheSystemOrChooseALightOrDarkAppearance =>
      'Follow the system or choose a light or dark appearance.';

  @override
  String get system => 'System';

  @override
  String get light => 'Light';

  @override
  String get dark => 'Dark';

  @override
  String get switchToLightTheme => 'Switch to light theme';

  @override
  String get switchToDarkTheme => 'Switch to dark theme';

  @override
  String get displayLanguage => 'Display language';

  @override
  String get appliesImmediatelyWithoutRestarting =>
      'Applies immediately without restarting.';

  @override
  String get expandedSidebar => 'Expanded sidebar';

  @override
  String get showDestinationLabelsAlongsideIcons =>
      'Show destination labels alongside icons.';

  @override
  String get keepRunningInTheTray => 'Keep running in the tray';

  @override
  String get keepBackgroundTasksRunningQuitFromTheTrayMenu =>
      'Keep background tasks running; quit from the tray menu.';

  @override
  String get closeSteamToContinue => 'Close Steam to continue';

  @override
  String get closeSteamToContinueDescription =>
      'This change updates Steam files. Steam and its game processes must be closed before the change can continue.';

  @override
  String get closeAndContinue => 'Close and continue';

  @override
  String get steamClient => 'Steam client';

  @override
  String get steamClientRunning => 'Running';

  @override
  String get steamClientNotRunning => 'Not running';

  @override
  String get steamClientChecking => 'Checking...';

  @override
  String get steamUpdateControl => 'Steam update control';

  @override
  String get steamUpdateControlDescription =>
      'Manage Steam client update behavior globally.';

  @override
  String get disableSteamUpdateCheck => 'Disable Steam update checks';

  @override
  String get disableSteamForcedUpdate => 'Disable forced Steam updates';

  @override
  String get notEnabled => 'Not enabled';

  @override
  String get startSteam => 'Start Steam';

  @override
  String get stopSteam => 'Close Steam';

  @override
  String get restartSteam => 'Restart Steam';

  @override
  String get downloadsKernelAndAccount => 'Downloads, kernel and account';

  @override
  String get kernelManager => 'Kernel manager';

  @override
  String get downloadImportOrSwitchKernelsAndRestoreBackups =>
      'Download, import or switch kernels and restore backups.';

  @override
  String get steamAccountAndExtraction => 'Steam account and extraction';

  @override
  String get signInVerifySteamGuardAndExtractLicensedContent =>
      'Sign in, verify Steam Guard and extract licensed content.';

  @override
  String get chooseCoverAndGithubDownloadSourcesAndTestTheirLatency =>
      'Choose cover and GitHub download sources and test their latency.';

  @override
  String get applicationUpdates => 'Application updates';

  @override
  String get flsteamluaReleaseRepository => 'FlSteamLua release repository';

  @override
  String get useTheReleaseRepositoryForThisFlutterApplication =>
      'Use the release repository for this Flutter application.';

  @override
  String get saveRepository => 'Save repository';

  @override
  String get checkForUpdates => 'Check for updates';

  @override
  String viewNewVersion(String value1) {
    return 'View new version $value1';
  }

  @override
  String get aboutFlsteamlua => 'About FlSteamLua';

  @override
  String get anOpenSourceDesktopCompanionForYourLibraryAchievementsAndSaves =>
      'An open-source desktop companion for your library, achievements and saves.';

  @override
  String get projectThanks => 'Project thanks';

  @override
  String
  get uiComponentsAndMotionAreAdaptedFromFlclashFeaturesAreBasedOnFluentSteamLuaAndReimplem =>
      'UI components and motion are adapted from FlClash. Features are based on Fluent-Steam-Lua and reimplemented in Flutter and Dart.';

  @override
  String get openSourceLicenses => 'Open-source licenses';

  @override
  String get searchLicenseComponents => 'Search components';

  @override
  String licenseNoticeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count license notices',
      one: '1 license notice',
    );
    return '$_temp0';
  }

  @override
  String get noLicenseComponents => 'No licensed components found';

  @override
  String get browseFolders => 'Browse folders';

  @override
  String get stopGame2 => 'Stop game';

  @override
  String get updateSubscriptionCaches => 'Update subscription caches';

  @override
  String get refreshLibrary => 'Refresh library';

  @override
  String enabled3(String enabledLua) {
    return '$enabledLua enabled';
  }

  @override
  String get manageLua => 'Manage Lua';

  @override
  String get steamLibrary => 'Steam library';

  @override
  String running2(String runningCount) {
    return '$runningCount running';
  }

  @override
  String get steamIsNotConnected => 'Steam is not connected';

  @override
  String get openLibrary => 'Open library';

  @override
  String get kernel => 'Kernel';

  @override
  String get couldNotReadKernel => 'Could not read kernel';

  @override
  String get detectingKernel => 'Detecting kernel';

  @override
  String get notInstalled => 'Not installed';

  @override
  String get manageKernel => 'Manage kernel';

  @override
  String enabled4(String enabledSources) {
    return '$enabledSources enabled';
  }

  @override
  String get someSourcesNeedConfigurationOrTesting =>
      'Some sources need configuration or testing';

  @override
  String get manageSources => 'Manage sources';

  @override
  String get updateCaches => 'Update caches';

  @override
  String get running3 => 'Running';

  @override
  String get viewTasks => 'View tasks';

  @override
  String get activeTasks => 'Active tasks';

  @override
  String get continuePlaying => 'Continue playing';

  @override
  String get allGames => 'All games';

  @override
  String get cancelling2 => 'Cancelling';

  @override
  String get cancelTask => 'Cancel task';

  @override
  String get enterAValidAppid3 => 'Enter a valid AppID.';

  @override
  String dlcAnalysis2(String appId) {
    return 'DLC management: $appId';
  }

  @override
  String get dlcDepotStructure => 'DLC depot structure';

  @override
  String get allDlcStructures => 'All structures';

  @override
  String get confirmDlcAdditions => 'Confirm DLC additions';

  @override
  String
  get theExistingLuaWillBeBackedUpOnlyTheSelectedLinesBelowAreAppendedExistingScriptsKeysAn =>
      'The existing Lua will be backed up. Only the selected lines below are appended; existing scripts, keys and manifest pins are preserved.';

  @override
  String get backUpAndAppend => 'Back up and append';

  @override
  String saveDlcSuggestions(String appId) {
    return 'Save DLC suggestions: $appId';
  }

  @override
  String appendedLinesAnalyzeAgainToVerifyTheCurrentConfiguration(
    String count,
  ) {
    return 'Appended $count lines. Analyze again to verify the current configuration.';
  }

  @override
  String get queryFailedUnknown => 'Query failed / unknown';

  @override
  String get noIndependentDepot => 'No independent depot';

  @override
  String get singleDepot => 'Single depot';

  @override
  String get multipleDepots => 'Multiple depots';

  @override
  String get inTheMainGame => 'In the main game';

  @override
  String
  get compareSteamDepotMetadataWithTheCurrentLuaAndTheContentSourceSelectedForThisAnalysisP =>
      'Compare Steam depot metadata with the current Lua and the content source selected for this analysis. Preview the DLC configuration before appending.';

  @override
  String get contentSourceOptional => 'Content source (optional)';

  @override
  String get doNotUseAContentSourceCache => 'Do not use a content source cache';

  @override
  String get contentSourceSubscriptionOptional =>
      'Content-source subscription (optional)';

  @override
  String get doNotUseASubscriptionCache => 'Do not use a subscription cache';

  @override
  String get existingLuaFile => 'Existing Lua file';

  @override
  String get leaveEmptyToSearchTheConfiguredLuaFolderOrSelectADisabledLuaFile =>
      'Leave empty to search the configured Lua folder, or select a disabled Lua file.';

  @override
  String get chooseLua => 'Choose Lua';

  @override
  String get analyzeDlc => 'Refresh DLC';

  @override
  String get previewDlcChanges => 'Preview Lua changes';

  @override
  String mainDepotsDlcReferencedByLua(String mainDepotCount, String value2) {
    return '$mainDepotCount main depots · $value2 DLC referenced by Lua.';
  }

  @override
  String get allLayouts => 'All layouts';

  @override
  String get steamReturnedNoDlcForThisGame =>
      'Steam returned no DLC for this game.';

  @override
  String get referenced => 'referenced';

  @override
  String get notConfigured => 'not configured';

  @override
  String luaSuggestedLines(String value1, String suggestionsCount) {
    return 'Lua $value1 · $suggestionsCount suggested lines';
  }

  @override
  String missingKeysSkipped(String join) {
    return 'Missing keys, skipped: $join';
  }

  @override
  String get selectedAdditions => 'Selected additions';

  @override
  String get noLinesSelected => 'No lines selected.';

  @override
  String get copySuggestions => 'Copy suggestions';

  @override
  String get previewAndAppendToLua => 'Preview and append to Lua';

  @override
  String get free => 'Free';

  @override
  String get pinWindow => 'Pin window';

  @override
  String get unpinWindow => 'Unpin window';

  @override
  String get minimizeWindow => 'Minimize';

  @override
  String get maximizeWindow => 'Maximize';

  @override
  String get restoreWindow => 'Restore';

  @override
  String get closeWindow => 'Close';

  @override
  String get layout => 'Layout';

  @override
  String get comfortable => 'Comfortable';

  @override
  String get standard => 'Standard';

  @override
  String get compact => 'Compact';

  @override
  String get themeMode => 'Theme mode';

  @override
  String get themeColor => 'Theme color';

  @override
  String get pureBlackMode => 'Pure black mode';

  @override
  String get pureBlack => 'Pure black';

  @override
  String get colorStyle => 'Palette style';

  @override
  String get vivid => 'Vivid';

  @override
  String get tinted => 'Tinted';

  @override
  String get soft => 'Soft';

  @override
  String get monochrome => 'Monochrome';

  @override
  String get navigationBarStyle => 'Sidebar style';

  @override
  String get floating => 'Floating';

  @override
  String get docked => 'Docked';

  @override
  String get tabAnimation => 'Page transition';

  @override
  String get slide => 'Slide';

  @override
  String get fade => 'Fade';

  @override
  String get liquidGlass => 'Liquid glass';

  @override
  String get none => 'None';

  @override
  String get ultra => 'Ultra';

  @override
  String get sidebar => 'Sidebar';

  @override
  String get backgroundBlur => 'Background blur';

  @override
  String get sidebarBlurDesc => 'Blur the desktop behind a floating sidebar.';

  @override
  String get fontFamily => 'Font';

  @override
  String get defaultText => 'Default';

  @override
  String get textScale => 'Text scale';

  @override
  String get followSystem => 'Follow system';

  @override
  String get custom => 'Custom';

  @override
  String get textScalePreview => 'Text in the app will use this size.';

  @override
  String get customColor => 'Custom color';

  @override
  String get reset => 'Reset';

  @override
  String get resetTip => 'Restore the default FlClash-style appearance?';

  @override
  String get backgroundStyle => 'Background style';

  @override
  String get grid => 'Grid';

  @override
  String get spectrum => 'Spectrum';

  @override
  String get sliders => 'Sliders';

  @override
  String get hue => 'Hue';

  @override
  String get saturation => 'Saturation';

  @override
  String get brightness => 'Brightness';

  @override
  String get hex => 'Hex';

  @override
  String get color => 'Color';

  @override
  String get opacity => 'Opacity';

  @override
  String get edit => 'Edit';

  @override
  String get installedFonts => 'Installed fonts';

  @override
  String get deleteColorTip => 'Delete this custom color?';

  @override
  String get generalGroup => 'General';

  @override
  String get general => 'General';

  @override
  String get other => 'Other';

  @override
  String get add => 'Add';

  @override
  String get auto => 'Auto';

  @override
  String get tip => 'Tip';

  @override
  String get basicInfo => 'Basic information';

  @override
  String get cloudConnection => 'Connection';

  @override
  String get credentials => 'Credentials';

  @override
  String get advanced => 'Advanced';

  @override
  String get url => 'URL';

  @override
  String get endpoint => 'Endpoint';

  @override
  String get region => 'Region';

  @override
  String get bucket => 'Bucket';

  @override
  String get accountId => 'Account ID';

  @override
  String get accessKeyId => 'Access key ID';

  @override
  String get secretAccessKey => 'Secret access key';

  @override
  String get keyPrefix => 'Key prefix';

  @override
  String get extraHeaders => 'Extra headers';

  @override
  String get timeoutSeconds => 'Timeout (seconds)';

  @override
  String get optional => 'Optional';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String sourceDefinitionNotFound(Object sourceId) {
    return 'Source definition not found: $sourceId';
  }

  @override
  String get kernelOverview => 'Kernel overview';

  @override
  String get kernelStateHealthy => 'Ready';

  @override
  String get kernelStateDisabled => 'Disabled';

  @override
  String get kernelStateMissingEntry => 'Injection entry missing';

  @override
  String get kernelStateConflict => 'Injection entry conflict';

  @override
  String get kernelStateNotInstalled => 'Not installed';

  @override
  String get kernelVersion => 'Version';

  @override
  String kernelUpdateAvailable(Object version) {
    return 'Version $version is available';
  }

  @override
  String get kernelUpToDate => 'Up to date';

  @override
  String get checkKernelUpdate => 'Check for kernel updates';

  @override
  String get installOrUpdateKernel => 'Install, update or repair kernel';

  @override
  String get installAndRuntime => 'Install and runtime';

  @override
  String get repositorySubscription => 'Repository subscription';

  @override
  String get localKernelPackage => 'Local kernel package';

  @override
  String get kernelRepository => 'Kernel repository';

  @override
  String get kernelRepositoryHint =>
      'GitHub owner/repository or a GitHub / Gitee repository URL';

  @override
  String get appUpdateSource => 'Application update source';

  @override
  String get giteeSource => 'Gitee';

  @override
  String get githubSource => 'GitHub';

  @override
  String get repositoryPackage => 'Repository';

  @override
  String get repositoryShortcuts => 'Repository shortcuts';

  @override
  String get repositoryShortcutsDescription =>
      'Choose a shortcut to fill the field above, then save to switch the kernel source.';

  @override
  String get repositorySelfMaintained => 'FlSteamLua maintained · Gitee';

  @override
  String get repositoryCommunityActive => 'Actively maintained community fork';

  @override
  String get repositoryOfficialArchived =>
      'Official repository · No longer maintained';

  @override
  String get fillRepository => 'Fill';

  @override
  String get repositoryMainline => 'Mainline repository';

  @override
  String get repositoryFork => 'Fork';

  @override
  String get repositoryArchived => 'Archived repository';

  @override
  String get defaultBranch => 'Default branch';

  @override
  String get lastPush => 'Last push';

  @override
  String get kernelLocalNoUpdates =>
      'Local kernel packages do not check for updates';

  @override
  String get releaseAnnouncement => 'Release notes';

  @override
  String get manifestSettings => 'Manifest request codes';

  @override
  String get manifestProvider => 'Manifest provider';

  @override
  String get manifestModeBuiltIn => 'Built-in provider';

  @override
  String get manifestModeCustom => 'Custom server (through this app)';

  @override
  String get manifestModeLocalProxy => 'Local proxy';

  @override
  String get manifestUrlTemplate => 'Manifest URL template';

  @override
  String get manifestHeader => 'Request header';

  @override
  String get manifestFormat => 'Response format';

  @override
  String get manifestFailover => 'Fail over between providers';

  @override
  String get manifestRequestCodes => 'Manifest request codes';

  @override
  String get noManifestCodeSources =>
      'No enabled content source can provide manifest request codes';

  @override
  String get selectAtLeastOneManifestCodeSource =>
      'Select at least one manifest request-code source';

  @override
  String get manifestLocalProxyDescription =>
      'Resolve the current depot/GID through the selected scripts while this app stays running. The core may still use a built-in source if scripts fail.';

  @override
  String get manifestCustomHint =>
      'Include a gid or manifestId placeholder; appId and depotId are optional. Keep this app running; the core can fall back to a built-in source.';

  @override
  String get steamClientDataChannel => 'Steam compatibility';

  @override
  String get steamCompatibilityDataSource => 'Data source';

  @override
  String get steamCompatibilityActions => 'Compatibility data';

  @override
  String get steamCompatibilityDetectVersion => 'Detect Steam version';

  @override
  String get steamCompatibilityDownloadDescription =>
      'Download configuration for the current Steam version from the saved data source.';

  @override
  String get channelRepository => 'Data repository';

  @override
  String get channelName => 'Git branch';

  @override
  String get channelFormat => 'Repository format';

  @override
  String get channelFormatBranch => 'Separate pattern / ipc branches';

  @override
  String get channelFormatDirectory =>
      'Pattern / ipc directories in one branch';

  @override
  String get defaultRepository => 'Default';

  @override
  String get customRepository => 'Custom repository';

  @override
  String get localTemporaryBuild => 'Generate compatibility data locally';

  @override
  String get localTemporaryBuildDescription =>
      'When online data is unavailable, scan local Steam files to generate compatibility configuration. Unknown versions may not match completely.';

  @override
  String get localBuildTitle => 'Generate compatibility data locally';

  @override
  String get localBuildIdleDescription =>
      'Read local Steam files and generate compatibility data for the current version.';

  @override
  String get localBuildSteamDlls => 'Steam DLLs';

  @override
  String localBuildDllLocated(String name, String size, String path) {
    return '$name · $size · $path';
  }

  @override
  String localBuildHashComputed(String name, String sha) {
    return '$name SHA256 · $sha';
  }

  @override
  String localBuildPatternScan(String component) {
    return 'Resolving $component hooks';
  }

  @override
  String localBuildHookResolved(String name, String rva, String bytes) {
    return '$name → $rva · $bytes byte signature';
  }

  @override
  String localBuildHookMissing(String name) {
    return '$name · no unique match';
  }

  @override
  String localBuildComponentWritten(
    String component,
    String resolved,
    String total,
  ) {
    return '$component · $resolved/$total written';
  }

  @override
  String localBuildComponentRejected(
    String component,
    String resolved,
    String total,
  ) {
    return '$component · $resolved/$total; existing file was not overwritten';
  }

  @override
  String localBuildIpcWrapper(String name, String rva) {
    return '$name · wrapper $rva';
  }

  @override
  String localBuildIpcVtable(String name, String rva) {
    return '$name · vtable $rva';
  }

  @override
  String localBuildCompleted(String written, String total) {
    return '$written/$total files written';
  }

  @override
  String get localBuildStart => 'Start generating';

  @override
  String get localBuildRestart => 'Generate again';

  @override
  String get localBuildLog => 'Build log';

  @override
  String get localBuildCloseSteam =>
      'Close Steam before starting the local build.';

  @override
  String get kernelEntryDwmapiDescription =>
      'Best compatibility and the recommended daily entry';

  @override
  String get kernelEntryVersionDescription =>
      'Useful when a first-load isolation entry is required';

  @override
  String get kernelActions => 'Kernel actions';

  @override
  String get kernelResidualScan => 'Scan kernel residuals';

  @override
  String get kernelResidualScanDescription =>
      'Read-only scan of known kernel files and folders; clean only after confirmation';

  @override
  String get kernelUpdateCheckOnStartup =>
      'Check for kernel updates at startup';

  @override
  String get kernelUpdateCheckOnStartupDescription =>
      'Show when the installed kernel has a newer release in the selected repository';

  @override
  String get kernelLatest => 'Latest';

  @override
  String get kernelScanTitle => 'Kernel residuals';

  @override
  String kernelScanSummary(Object cleanable, Object count, Object size) {
    return '$count items found, $cleanable cleanable, $size';
  }

  @override
  String get kernelResidualOpenSteamTool => 'OpenSteamTool';

  @override
  String get kernelResidualOpenSteamToolDescription =>
      'OpenSteamTool core files, configuration, or cached data';

  @override
  String get kernelResidualSteamTools => 'SteamTools';

  @override
  String get kernelResidualSteamToolsDescription =>
      'SteamTools injection DLLs or plugin data';

  @override
  String get kernelResidualTbBiao => 'TB / BIAO';

  @override
  String get kernelResidualTbBiaoDescription =>
      'TB/BIAO or GreenLuma injection files';

  @override
  String get kernelResidualSteamConfig => 'Steam configuration';

  @override
  String get kernelResidualSteamConfigDescription =>
      'Steam settings that may disable updates or change startup behavior';

  @override
  String get kernelResidualInfo => 'Info';

  @override
  String get kernelResidualWarning => 'Warning';

  @override
  String get kernelResidualHigh => 'High risk';

  @override
  String get kernelResidualCanClean => 'Cleanable';

  @override
  String get kernelResidualReportOnly => 'Report only';

  @override
  String get kernelResidualDirectory => 'Folder';

  @override
  String get kernelResidualFile => 'File';

  @override
  String get kernelResidualBackupAndClean => 'Back up and clean';

  @override
  String get kernelResidualRescan => 'Rescan';

  @override
  String get kernelResidualNoResults => 'No known kernel residuals were found';

  @override
  String get kernelResidualSelectCleanable => 'Select cleanable items';

  @override
  String kernelResidualCleanupCompleted(Object count) {
    return 'Backed up and removed $count residual items';
  }

  @override
  String kernelResidualCleanupPartial(Object deleted, Object failed) {
    return 'Removed $deleted; $failed failed';
  }

  @override
  String get kernelTomlPreviewTitle => 'Download compatibility data';

  @override
  String get kernelBuildId => 'Build ID';

  @override
  String get kernelClientSha => 'steamclient64 SHA256';

  @override
  String get kernelUiSha => 'steamui SHA256';

  @override
  String get kernelTomlFiles => 'Compatibility files to download';

  @override
  String get kernelStartFetch => 'Start download';

  @override
  String get kernelTomlResults => 'Compatibility download results';

  @override
  String get kernelTomlReady => 'Downloaded';

  @override
  String get kernelTomlNoUpstream => 'Not published upstream';

  @override
  String get kernelTomlFailed => 'Failed';

  @override
  String get kernelNoUpdate => 'No update is available';

  @override
  String get injectionEntry => 'Injection entry';

  @override
  String get primaryInjectionEntry => 'Primary injection entry';

  @override
  String get backupInjectionEntry => 'xinput1_4.dll backup entry';

  @override
  String get selectAnOutputFolder => 'Choose an output folder.';

  @override
  String get chooseFilesToConvert => 'Choose at least one file to convert.';

  @override
  String get noSupportedFilesFound =>
      'No supported Lua, VDF or ACF files were found.';

  @override
  String convertedFileCount(String count) {
    return 'Converted $count files.';
  }

  @override
  String get conversionOptions => 'Conversion options';

  @override
  String fileCount(String count) {
    return '$count files selected';
  }

  @override
  String get noFilesSelected => 'No files selected';

  @override
  String get chooseLuaVdfOrAcfFiles =>
      'Choose Lua, VDF or ACF files. Existing output files are never overwritten.';

  @override
  String get chooseFiles => 'Choose files';

  @override
  String get notSelected => 'Not selected';

  @override
  String get monitorRunning => 'Monitoring Steam content requests';

  @override
  String get monitorStopped => 'Manifest monitor is stopped';

  @override
  String get activityLog => 'Activity log';

  @override
  String get enterValidDlcAppIds => 'Enter one or more valid DLC AppIDs.';

  @override
  String addedDlcCount(String count) {
    return 'Added $count DLC entries.';
  }

  @override
  String get removeDlc => 'Remove DLC entry';

  @override
  String removedDlcEntry(String appId) {
    return 'Removed AppID $appId.';
  }

  @override
  String get luaEntries => 'Lua entries';

  @override
  String diagnosticsSummary(String passed, String total) {
    return '$passed of $total checks passed';
  }

  @override
  String get missing => 'Missing';

  @override
  String get noDiagnosticsFound => 'No diagnostic checks are available.';

  @override
  String get diagnosticsFooter =>
      'Diagnostics only read the configured paths and do not modify Steam files.';

  @override
  String get applicationFolders => 'Application folders';

  @override
  String get applicationFoldersFooter =>
      'Logs and backups stay inside the application data directory. Opening a folder does not modify its contents.';

  @override
  String get openLogsAndBackups => 'Open log and backup folders';

  @override
  String get luaDlcCurrentTitle => 'Current Lua';

  @override
  String get luaDlcSteamCmdSource => 'SteamCMD';

  @override
  String get luaDlcSharedDepot => 'Base-game content';

  @override
  String luaDlcUnusedSeparateDepots(String ids) {
    return 'Unused separate depots: $ids';
  }

  @override
  String get luaDlcSeparateDepotUnused => 'Separate depot unused';

  @override
  String get luaDlcDepotUnknown => 'Depot not confirmed';

  @override
  String luaDlcSeparateDepots(String ids) {
    return 'Separate depots: $ids';
  }

  @override
  String get luaDlcSeparateNeedsKeySource =>
      'Separate depot: select a content source with matching keys';

  @override
  String luaDlcMissingDepotKeys(String ids) {
    return 'Missing keys: $ids';
  }

  @override
  String luaDlcMissingKeyCount(int count) {
    return 'Missing keys: $count';
  }

  @override
  String get contentImportDepotRecords => 'Depot records';

  @override
  String get contentImportSteamCmdComparison => 'SteamCMD DLC comparison';

  @override
  String get contentImportSteamCmdMissingDlc =>
      'Listed by SteamCMD, absent from Lua';

  @override
  String get contentImportSteamCmdDlcUnavailable =>
      'SteamCMD metadata is unavailable; DLC and depot classification is incomplete';

  @override
  String get contentImportNoSteamCmdMissingDlc =>
      'All SteamCMD-listed DLCs are present in Lua';

  @override
  String luaDlcSourceLabel(String source) {
    return 'DLC source: $source';
  }

  @override
  String get luaDlcNoFile =>
      'This game does not have a Lua file in the library.';

  @override
  String get luaDlcCurrentEmpty =>
      'No DLC AppIDs are configured in this Lua file.';

  @override
  String get luaDlcSourceEmpty => 'The selected source has no DLC entries.';

  @override
  String get luaDlcSourceChanged =>
      'The Lua file changed. Reload it before editing DLC.';

  @override
  String get luaDlcHasKey => 'Key included';

  @override
  String get luaDlcAppIdOnly => 'AppID only';

  @override
  String get luaDlcApplySourceAgain =>
      'Already in Lua. Apply this source again';

  @override
  String get luaDlcAddAll => 'Add all';

  @override
  String get luaDlcSupplementKeys => 'Find DLC keys';

  @override
  String get luaDlcKeyLookupComplete =>
      'Lookup complete. Available keys are matched to DLC.';

  @override
  String get luaDlcNoChanges => 'There are no DLC changes to save.';

  @override
  String get luaDlcDraftUpdated =>
      'DLC changes are pending. Select Save to write the Lua file.';

  @override
  String get luaDlcUnsavedTitle => 'Save DLC changes?';

  @override
  String get luaDlcSaveAndLeave => 'Save and leave';

  @override
  String get luaDlcSaveAndReload => 'Save and reload';

  @override
  String get managePatchesAndLicenses =>
      'Apply patches and manage license configuration.';

  @override
  String get kernelDownloadsAndNetwork => 'Kernel, downloads and network';

  @override
  String get conversionResults => 'Conversion results';

  @override
  String get versionLabel => 'Version';

  @override
  String get platformLabel => 'Platform';

  @override
  String get updatedLabel => 'Updated';

  @override
  String get fileSizeLabel => 'Size';

  @override
  String get sourceLabel => 'Source';

  @override
  String get destinationLabel => 'Destination';

  @override
  String get actionsLabel => 'Actions';

  @override
  String get lanTransfer => 'LAN transfer';

  @override
  String get lanTransferDescription =>
      'Transfer games and related files over LAN';

  @override
  String get allowLanTransfers => 'Allow transfers to this device';

  @override
  String get allowLanTransfersDescription =>
      'Run the encrypted receiver while FlSteamLua stays open or in the tray.';

  @override
  String lanTransferTask(String game) {
    return 'Transfer $game';
  }

  @override
  String get lanNearbyDevices => 'Nearby devices';

  @override
  String get lanNearbyDevicesDescription =>
      'Devices appear automatically on the same private network. Unknown devices still need approval before sending files.';

  @override
  String get lanNoDevices => 'No receiving device found';

  @override
  String get lanNoDevicesDescription =>
      'Enable receiving on the other PC, or add its IP address manually.';

  @override
  String get lanAddDevice => 'Add device';

  @override
  String get lanDeviceAddress => 'Device address';

  @override
  String get lanDeviceAddressHint => '192.168.1.20';

  @override
  String get lanConnectDevice => 'Connect';

  @override
  String get lanManualDevice => 'Manual address';

  @override
  String get lanTrusted => 'Trusted';

  @override
  String get lanUntrusted => 'Needs approval';

  @override
  String get lanSendGame => 'Send game';

  @override
  String get lanChooseDevice => 'Receiver';

  @override
  String get lanSendToLan => 'Send over LAN';

  @override
  String get lanReceiveTransfer => 'Receive transfer';

  @override
  String lanIncomingTransferTitle(String game) {
    return 'Receive $game';
  }

  @override
  String lanTransferFromDevice(String device) {
    return 'From $device';
  }

  @override
  String get lanAccept => 'Accept';

  @override
  String get lanReject => 'Reject';

  @override
  String get lanRememberDevice => 'Trust this device';

  @override
  String get lanAcceptAndRemember => 'Accept and trust';

  @override
  String get lanContentToTransfer => 'Content to transfer';

  @override
  String get lanOfficialFiles => 'Official game files';

  @override
  String get lanModifiedFiles => 'Modified game files';

  @override
  String get lanExtraFiles => 'Additional files and mods';

  @override
  String get lanLuaAndManifests => 'Lua and manifests';

  @override
  String get lanDepotManifests => 'Depot manifests';

  @override
  String get lanExtrasWarning =>
      'Additional files may include mods, patches or saves stored inside the game folder. Select only what the receiver needs.';

  @override
  String get lanNoManifestWarning =>
      'No local depot manifest was found. Official files cannot be identified automatically, so every game file requires manual selection.';

  @override
  String get lanNetworkSpeed => 'Network';

  @override
  String get lanDiskWriteSpeed => 'Disk writes';

  @override
  String get lanDownloadProgress => 'Downloading data';

  @override
  String get lanUploadProgress => 'Sending data';

  @override
  String get lanInstallProgress => 'Writing files';

  @override
  String lanNetworkTransferred(String bytes) {
    return 'Transferred over the network: $bytes';
  }

  @override
  String get lanPeakSpeed => 'Peak';

  @override
  String get lanProgress => 'Transferring game data';

  @override
  String get lanRemainingTime => 'Time remaining';

  @override
  String get lanPause => 'Pause transfer';

  @override
  String get lanPaused => 'Paused';

  @override
  String get lanResume => 'Resume transfer';

  @override
  String get lanRetryTransfer => 'Retry transfer';

  @override
  String get lanCancelTransfer => 'Cancel transfer';

  @override
  String get lanWaitingApproval => 'Waiting for the receiver to approve';

  @override
  String get lanWaitingSteam =>
      'Waiting for Steam to close before installation';

  @override
  String get lanWaitingSteamNotice =>
      'Files have been received and verified. Exit Steam on this PC, including its tray icon; installation will continue automatically. The sender has finished and can leave.';

  @override
  String get lanSendCompleted => 'Sending completed';

  @override
  String get lanSendCompletedNotice =>
      'The receiver has all files and has verified them. Installation continues independently on that PC. You can exit FlSteamLua.';

  @override
  String get lanCompleted => 'Completed';

  @override
  String get lanFailed => 'Failed';

  @override
  String get lanActiveTransfer => 'Active transfer';

  @override
  String get lanRecentTransfers => 'Recent transfers';

  @override
  String get lanHistoryEmpty => 'Completed transfers will appear here.';

  @override
  String get lanClearHistory => 'Clear history';

  @override
  String get lanRemoveHistoryRecord => 'Remove this record';

  @override
  String get lanDestinationLibrary => 'Destination Steam library';

  @override
  String get lanSteamRestartNotice =>
      'FlSteamLua sees the game immediately. Restart Steam after installation to refresh its installed-game list.';

  @override
  String get lanForgetDevice => 'Forget device';

  @override
  String get lanDeviceFingerprint => 'Device fingerprint';

  @override
  String get lanReceiveDisabled => 'Receiving is off';

  @override
  String get lanReceiveEnabled => 'Ready to receive';

  @override
  String get lanTransferSettings => 'This PC';

  @override
  String get lanConnectionSettings => 'Transfer settings';

  @override
  String get lanDeviceName => 'Device name';

  @override
  String get lanDeviceNameRequired => 'Enter a device name.';

  @override
  String get lanNetworkSettings => 'Network settings';

  @override
  String get lanListenPort => 'Listen port (TCP)';

  @override
  String get lanDiscoveryPort => 'Discovery port (UDP)';

  @override
  String get lanMulticastAddress => 'Multicast address';

  @override
  String get lanPortInvalid =>
      'Ports must be whole numbers between 1 and 65535.';

  @override
  String get lanMulticastInvalid =>
      'Enter an IPv4 multicast address from 224.0.0.0 to 239.255.255.255.';

  @override
  String get lanNetworkSettingsDescription =>
      'Devices on the LAN need the same discovery port and multicast address. Finish all transfers before changing network settings.';

  @override
  String get lanNetworkSettingsBusy =>
      'Network settings cannot change while a transfer is unfinished. Complete or cancel these transfers first.';

  @override
  String get lanTransferOptions => 'Transfer options';

  @override
  String get lanParallelStreams => 'Parallel transfers';

  @override
  String get lanParallelStreamsDescription =>
      'More parallel transfers can improve throughput and may increase disk pressure. Changes apply to new tasks.';

  @override
  String get lanAutoAcceptTrusted => 'Automatically accept trusted devices';

  @override
  String get lanAutoAcceptTrustedDescription =>
      'Automatically accept new transfers from remembered devices. Other devices still require confirmation. Changes apply to new tasks.';

  @override
  String get lanReportEnabled => 'Output transfer reports';

  @override
  String get lanReportEnabledDescription =>
      'Immediately control additional transfer timings and performance probes. Stage and periodic reports appear only in task logs; no report files are created. Disabling stops extra diagnostic sampling immediately.';

  @override
  String get lanNoLibrary => 'No writable Steam library was found.';

  @override
  String get lanDiskUsage => 'Disk activity';

  @override
  String get lanGameFiles => 'Game files';

  @override
  String get lanPreparing => 'Preparing files';

  @override
  String lanCalculatingFileDifferences(Object file) {
    return 'Calculating file differences: $file';
  }

  @override
  String get lanPatchedCandidateHint =>
      'Preparation only marks obvious size differences; actual hashes are calculated when transfer starts.';

  @override
  String get lanFileSizeDiffers => 'File size differs';

  @override
  String get lanContentDiffers => 'Content may differ';

  @override
  String get lanPatchedFiles => 'Patched game files';

  @override
  String get lanVerifying => 'Verifying files';

  @override
  String get lanCommitting => 'Installing game';

  @override
  String get lanCancelled => 'Cancelled';

  @override
  String get lanSelectDestinationDescription =>
      'Choose a registered Steam library with enough free space.';

  @override
  String get lanNoSelectedFiles => 'No files selected';

  @override
  String get lanRefreshDevices => 'Refresh devices';

  @override
  String get lanChunkProgress => 'Chunk progress';

  @override
  String get lanCachedChunks => 'Cached chunks';

  @override
  String get lanChunkCache => 'Transfer staging';

  @override
  String get lanChunkCacheDescription =>
      'Unfinished game data kept for resuming transfers.';

  @override
  String get lanClearChunkCache => 'Clear transfer staging';

  @override
  String get lanClearChunkCacheConfirmation =>
      'Clear unfinished transfer data? Resuming these transfers will require retransmission.';

  @override
  String get lanChunkCacheCleared => 'Transfer staging cleared.';

  @override
  String get lanManualAddressInvalid =>
      'Enter a valid IPv4 address or host name.';

  @override
  String get more => 'More';

  @override
  String get screenshots => 'Screenshots';

  @override
  String get previewImage => 'Preview image';

  @override
  String get previousImage => 'Previous image';

  @override
  String get nextImage => 'Next image';

  @override
  String get selectAll => 'Select all';

  @override
  String get contentPreview => 'Content preview';

  @override
  String get updateChangelog => 'Changelog';

  @override
  String get versionPinned => 'Version pinned';

  @override
  String get clearDownloadedManifests => 'Clear Steam manifest cache';

  @override
  String clearDownloadedManifestsDescription(String game) {
    return 'Clear every manifest file for \"$game\" from all Steam depotcache locations? Lua files are not changed.';
  }

  @override
  String downloadedManifestsCleared(String count) {
    return 'Cleared $count Steam manifest file(s).';
  }

  @override
  String get noDownloadedManifests =>
      'No manifest files were found for this game in Steam depotcache.';

  @override
  String get luaDirectories => 'Lua directories';

  @override
  String get addLuaDirectory => 'Add Lua directory';

  @override
  String get luaDirectoryAlreadyAdded => 'This directory is already listed.';

  @override
  String get defaultLuaWriteDirectory => 'Default write directory';

  @override
  String get luaDirectoriesSaved =>
      'Lua directories saved to the core configuration and library refreshed.';

  @override
  String get coreLuaDirectory => 'Fixed directory';

  @override
  String get remove => 'Remove';

  @override
  String get configurationEnabled => 'Enabled in configuration';

  @override
  String get cloudPluginCache => 'Plugin relay cache';

  @override
  String get cloudFolderRepository => 'Folder repository';

  @override
  String get cloudRepositoryGroup => 'Repositories';

  @override
  String get cloudLastSaved => 'Last saved';

  @override
  String get cloudConfigurationSavedRestart =>
      'Configuration saved. It will take effect the next time Steam starts.';

  @override
  String get cloudConfigurationRestartDescription =>
      'Steam loads this configuration at startup.';

  @override
  String get cloudMetadataSync => 'Achievement and playtime sync';

  @override
  String get cloudSyncAchievements => 'Sync achievements and statistics';

  @override
  String get cloudAchievementSyncMode => 'Achievement upload format';

  @override
  String get cloudAchievementSyncJson => 'JSON (default)';

  @override
  String get cloudAchievementSyncBinary => 'Binary (stats.bin)';

  @override
  String get cloudAchievementSyncJsonDescription =>
      'JSON stores achievements and statistics in an account summary. It does not include complete achievement definitions.';

  @override
  String get cloudAchievementSyncBinaryDescription =>
      'Binary stores each game\'s achievements and statistics with its existing definitions in stats.bin. It cannot supply definitions missing on the source computer.';

  @override
  String get cloudAchievementSyncModeDescription =>
      'Applies to future uploads after restarting Steam. Downloads follow each game\'s recorded cloud format. Both formats merge unlocked achievements; playtime stays in the account JSON and merges by device. Games not uploaded again remain unchanged. A successful binary upload replaces that game\'s JSON achievement records.';

  @override
  String get cloudAchievementSyncModeInvalid =>
      'Invalid achievement sync format. Expected json or binary.';

  @override
  String get cloudSyncPlaytime => 'Sync playtime';

  @override
  String get cloudRepositoryDescription =>
      'Manage CloudRedirect repositories and caches here. Exports preserve hashed objects and metadata; the plugin inside Steam restores saves through synchronization.';

  @override
  String get manifestConfigurationSaved =>
      'Request-code configuration saved. Restart Steam to apply script changes; custom and local proxy modes require this app to stay running.';

  @override
  String get kernelChannelDescription =>
      'After saving, both automatic core retrieval and manual downloads use this data source. Existing cached files remain in use.';

  @override
  String get onlineFixRealAppIdDescription =>
      'On the maintained fork, try keeping the real AppID for black-screen or loading issues. Games requiring the Spacewar AppID should use the option above.';

  @override
  String get luaPresenceDescription =>
      'Controls friend presence for Lua games, without changing Steam-wide privacy. Requires a fork with presence support; the discontinued mainline does not support it.';

  @override
  String get customLuaDirectories => 'Custom directories';

  @override
  String get noCustomLuaDirectories => 'No custom directories';

  @override
  String get luaDirectoriesSort => 'Directory order';

  @override
  String get currentSteamLoginAccount => 'Current Steam account';

  @override
  String get ticketOwnerAccount => 'Ticket owner';

  @override
  String get cachedAuthorizationIdentity =>
      'Cached authorization identity for this game';

  @override
  String get ticketCwMetadata => 'CW format';

  @override
  String get ticketSourceFormat => 'Authorization file format';

  @override
  String ticketSourceCw(String version) {
    return 'CloudRedirect CW $version';
  }

  @override
  String get ticketValidity => 'ETicket validity';

  @override
  String ticketTimeRange(String created, String expires) {
    return 'Valid from $created · expires $expires';
  }

  @override
  String ticketRemaining(String time) {
    return 'ETicket expires in $time';
  }

  @override
  String get ticketRemainingLabel => 'ETicket time remaining';

  @override
  String get ticketExpiredLabel => 'ETicket expired';

  @override
  String ticketExpired(String expires) {
    return 'This ETicket expired on $expires. The tickets can still be imported, but only starting the game can confirm whether authorization succeeds.';
  }

  @override
  String get ticketCwDecryptFailed =>
      'The CW file could not be decrypted. It may be damaged or use an incompatible encryption format.';

  @override
  String get ticketCwUnsupportedVersion =>
      'This CW file version is not supported.';

  @override
  String get ticketCwInvalidFile =>
      'The CW file is invalid or its AppID, SteamID and ticket data could not be verified.';

  @override
  String get exportCwTicket => 'Export as CW file';

  @override
  String get ticketExportFormat => 'Extracted file format';

  @override
  String get ticketFormatTxt => 'TXT plaintext';

  @override
  String get ticketFormatCw => 'CW encrypted';

  @override
  String get ticketExtractionFormatDescription =>
      'TXT is easy to inspect. CW uses AES-256 encryption for compatible tools. Obtaining ETicket starts a 30-minute validity window immediately.';

  @override
  String get ticketIdentityNotSet => 'Not set';

  @override
  String get ticketAccountUnavailable => 'Not signed in or unavailable';

  @override
  String get applyTicketPreserveIdentity => 'Apply tickets, preserve identity';

  @override
  String get ticketIdentityAction => 'Authorization identity';

  @override
  String get ticketIdentityPreserve => 'Preserve cached identity';

  @override
  String get ticketIdentityPreserveDescription =>
      'Replace only the two tickets without changing the registry SteamID.';

  @override
  String syncAuthorizationIdentity(String steamId) {
    return 'Also set authorization identity to $steamId';
  }

  @override
  String get ticketIdentityClear => 'Clear cached authorization identity';

  @override
  String get ticketIdentityClearDescription =>
      'Delete the registry SteamID so the core derives identity from this ticket. This may affect saves stored in SteamID-specific directories.';

  @override
  String get ticketIdentitySaveWarning =>
      'Changing the authorization identity may affect game saves stored in SteamID-specific directories.';

  @override
  String get ticketCachedIdentityWarning =>
      'The cached authorization identity differs from the ticket owner. Preserving it may affect authorization; only starting the game can confirm authorization.';

  @override
  String get ticketIdentityWarningLabel => 'Identity mismatch';

  @override
  String get ticketApplyBackupDescription =>
      'Back up the previous AppTicket, ETicket and SteamID with encryption before applying. By default, only the two tickets are replaced.';

  @override
  String get ticketWrittenVerified => 'Tickets written and verified';

  @override
  String get restorePreApplyCredentials => 'Restore previous credentials';

  @override
  String get ticketRestoreCompleteSet =>
      'Restore both tickets and SteamID from this backup, deleting values that were originally absent. Restore associated Lua files too and save the current credentials in an encrypted backup.';

  @override
  String get ticketCredentialsRestored =>
      'Previous credential set restored and verified';

  @override
  String get ticketLuaCleanup => 'Ticket statements to remove from Lua';

  @override
  String ticketLuaRemovalCount(String count) {
    return 'Found $count old ticket statements';
  }

  @override
  String get ticketLuaCleanupDescription =>
      'Confirming backs up the Lua files and removes these statements before applying, preventing the core from reloading old tickets.';

  @override
  String get ticketStopSteamForLua =>
      'Steam will close after confirmation to prevent Lua hot reload from overwriting credentials. Restart it manually afterwards.';

  @override
  String get ticketPreviewChanged =>
      'Credentials changed after the preview. Review them again.';

  @override
  String get ticketLuaChanged =>
      'Lua changed after the preview or backup. The current file was not overwritten; review it again.';

  @override
  String get ticketInvalidBackup => 'Invalid credential backup.';

  @override
  String get ticketWriteNotVerified =>
      'Credential read-back verification failed; restoration of the previous values was attempted.';

  @override
  String get ticketRollbackIncomplete =>
      'The operation failed and rollback was incomplete. Restore the full credential set and Lua files from the encrypted backup.';

  @override
  String get ticketOperationBusy =>
      'Another credential operation is still running.';

  @override
  String get ticketLuaManualCleanup =>
      'The Lua ticket call is not a removable stand-alone statement. Edit it in the Lua editor before applying.';

  @override
  String get copyAchievementsHint =>
      'Copies local cache files only; unlocked achievements are not transferred.';

  @override
  String get lanRememberDeviceHint =>
      'Remember this device. Confirm the installation location before each transfer.';

  @override
  String get noInstalledGamesToTransfer => 'No installed games to transfer';

  @override
  String get installGameBeforeTransfer =>
      'Install a game, then refresh the library.';

  @override
  String get noAdditionalFiles => 'No additional files';

  @override
  String sourceNeedsConfiguration(String name) {
    return '$name · Needs configuration';
  }

  @override
  String get configureManifestSource => 'Configure selected manifest source';

  @override
  String sourceTestPassed(String name) {
    return '$name passed the test.';
  }

  @override
  String get fileWillBeBackedUpAndReplaced => 'Will be backed up and replaced';

  @override
  String get fileExistsChooseReplace =>
      'File exists; confirm backup and replacement';

  @override
  String luaImportReady(String game) {
    return 'Lua configuration for “$game” is saved. You can now open Steam to install it.';
  }

  @override
  String get httpsUrlRequired => 'Enter a valid HTTPS URL.';

  @override
  String get subscriptionAutoUpdateScope =>
      'Applies to all database sources, each using its own update interval.';

  @override
  String get subscriptionIntervalDescription =>
      'An interval of 0 means manual updates only. Enable automatic updates above to use the interval.';

  @override
  String get sourceOutputType => 'Content to retrieve';

  @override
  String get sourceArchiveOutput => 'Manifest archive';

  @override
  String get sourceCredentialHint =>
      'Sign in on the source website and obtain this credential from account settings.';

  @override
  String get sourceOutputHint =>
      'Lua retrieves configuration text; the archive option retrieves the source’s manifest package.';

  @override
  String get sourceProviderHint =>
      'Choose the manifest provider used by this service.';

  @override
  String get sourceGameNameHint =>
      'Used only by the source service; leave blank if unnecessary.';

  @override
  String get sourceDepotManifestHint =>
      'Enter Depot ID and Manifest ID together, or leave both blank to request the game package.';

  @override
  String get openSourceWebsite => 'Open source website';

  @override
  String get luaDirectoryRemoved =>
      'Directory removed from configuration. Its files are kept.';

  @override
  String get undo => 'Undo';

  @override
  String get bearerToken => 'Bearer token';

  @override
  String fillRequiredFields(String fields) {
    return 'Complete these required fields: $fields.';
  }

  @override
  String get cloudAddressInvalid =>
      'Enter a complete HTTPS URL, or enable Allow HTTP to use an HTTP URL.';

  @override
  String get cloudTimeoutInvalid => 'Timeout must be from 0 to 300 seconds.';

  @override
  String get connectionFailedRetry =>
      'Could not connect. Check your network and try again.';

  @override
  String get repositoryRequestRateLimited =>
      'The repository request limit has been reached. Try again later.';

  @override
  String get fileOperationFailedHint =>
      'Could not access the files. Check folder permissions, disk space, and whether a file is in use.';

  @override
  String get remoteCredentialsRejected =>
      'Remote access was denied. Check your credentials and folder permissions.';

  @override
  String get remoteLocationMissing =>
      'The remote location was not found. Check the configured address or folder.';

  @override
  String get remoteOperationFailedHint =>
      'The remote operation could not finish. Check the connection or open Details.';

  @override
  String get invalidInputHint =>
      'The content format is invalid. Check the form or imported file.';

  @override
  String get operationFailedDetails =>
      'The operation could not finish. Open Details for the cause.';

  @override
  String get steamLocalSave => 'Steam local saves';

  @override
  String selectBackupProvider(String provider) {
    return 'This backup includes remote data from $provider. Select that storage provider before restoring.';
  }

  @override
  String get steamUpdateChecks => 'Steam update checks';

  @override
  String get steamForcedUpdates => 'Steam forced updates';

  @override
  String get blockedSetting => 'Blocked';

  @override
  String get allowedSetting => 'Allowed';

  @override
  String get confirmApplyTickets => 'Confirm ticket application';

  @override
  String get reviewExtractedTickets => 'Review and apply these tickets';

  @override
  String get extractTrainerBeforeBinding =>
      'Extract this archive first, then select the trainer executable to bind it to a game.';

  @override
  String get testAndUpdateSubscription => 'Test and update key subscription';

  @override
  String get cloudOperationBusy =>
      'Wait for the current save operation to finish.';

  @override
  String get cloudInvalidBackup => 'Invalid backup record.';

  @override
  String get cloudBackupChecksumFailed =>
      'Backup checksum failed. Saves were not overwritten.';

  @override
  String get cloudPinnedBackup => 'Unpin the backup before deleting it.';

  @override
  String get cloudInvalidRetention =>
      'Retention count and size must be nonnegative integers.';

  @override
  String get cloudBackupTargetUnknown =>
      'This backup has no storage identity and cannot be restored remotely.';

  @override
  String get cloudBackupTargetChanged =>
      'Storage location or account has changed. Review the destination.';

  @override
  String get cloudSyncActiveOnly =>
      'Activate this storage before pulling to the plugin cache.';

  @override
  String get cloudSteamMustStop => 'Close Steam and games before continuing.';

  @override
  String get cloudInstallPluginFirst =>
      'Install the CloudRedirect plugin first.';

  @override
  String get cloudSyncMetadataMissing =>
      'Repository sync metadata is missing or invalid.';

  @override
  String get cloudSyncNotVerified =>
      'The core did not confirm synchronization. The pre-operation backup is retained; check the task log.';

  @override
  String get cloudCurrentStorage => 'Current core configuration';

  @override
  String get cloudFolderAbsolute => 'Choose an absolute save-folder path.';

  @override
  String get cloudCredentialsRequired =>
      'Enter credentials for the selected authentication method.';

  @override
  String get cloudUnknownStorage => 'Invalid storage type.';

  @override
  String get cloudProviderUnavailable => 'Unavailable';

  @override
  String get cloudSwitchProviderHint =>
      'This provider is unavailable. Select an available provider before enabling save redirection.';

  @override
  String get cloudSwitchProviderHintShort =>
      'This provider is unavailable. Switch storage.';

  @override
  String get cloudStorageUnavailableHint =>
      'Invalid storage type. Select another storage.';

  @override
  String get cloud760UnavailableHint =>
      'This plugin cannot use Steam 760. Update it or switch storage.';

  @override
  String get cloudAuthorizeFirst => 'Authorize an account in this form first.';

  @override
  String get cloudAccountLookupFailed =>
      'Could not read the authorized account identity.';

  @override
  String get cloudWriteProbeFailed => 'Test-file readback verification failed.';

  @override
  String get cloudStorageNameRequired => 'Enter a storage name.';

  @override
  String get cloudActiveStorageDelete =>
      'Switch the active sync target before removing it.';

  @override
  String get cloudDisableBeforeDisconnect =>
      'Disable redirection before disconnecting the active target.';

  @override
  String get cloudStorages => 'Storage management';

  @override
  String get cloudAddStorage => 'Add storage';

  @override
  String get cloudStorageName => 'Storage name';

  @override
  String get cloudActivate => 'Use for synchronization';

  @override
  String cloudActivateConfirm(String name) {
    return 'Use “$name” for synchronization? This takes effect the next time Steam starts.';
  }

  @override
  String get cloudActiveTarget => 'Sync target';

  @override
  String get cloudBrowse => 'Browse saves';

  @override
  String get cloudBrowsing => 'Browsing';

  @override
  String get cloudDuplicate => 'Duplicate configuration';

  @override
  String get cloudSortStorages => 'Storage order';

  @override
  String get cloudStorageSaved => 'Storage saved';

  @override
  String get cloudStorageRemoved =>
      'Remove local configuration and credentials. Remote files are retained.';

  @override
  String get cloudStorageActivated =>
      'Sync target updated; it takes effect on the next Steam launch.';

  @override
  String get cloudTestRead => 'Test reading';

  @override
  String get cloudTestWrite => 'Test writing and cleanup';

  @override
  String get cloudTestWriteHint =>
      'Creates a temporary test file, verifies it, then deletes it.';

  @override
  String get cloudReadVerified => 'Reading verified';

  @override
  String get cloudWriteVerified => 'Reading and writing verified';

  @override
  String get cloudNotTested => 'Not tested';

  @override
  String get cloudDiscardDraft => 'Discard unsaved changes?';

  @override
  String get cloudPendingRestart => 'Pending Steam restart';

  @override
  String get cloudCoreMissing => 'Core or loader not ready';

  @override
  String get cloudNotRuntimeVerified => 'Runtime not verified';

  @override
  String get cloudLastChecked => 'Last checked';

  @override
  String get cloudAllAccounts => 'All accounts';

  @override
  String get cloudAccountFilter => 'Account filter';

  @override
  String get cloudLocationFilter => 'Location filter';

  @override
  String get cloudAllLocations => 'All locations';

  @override
  String get cloudDetails => 'Save details';

  @override
  String get cloudLoadFiles => 'View files';

  @override
  String get cloudPull => 'Pull to plugin cache';

  @override
  String get cloudPullHint =>
      'CloudRedirect pulls this game after backing up its cache. Launch the game afterward to verify save loading.';

  @override
  String get cloudSyncVerified =>
      'Core sync completed; cache metadata verified';

  @override
  String get cloudCompare => 'Compare local and remote inventories';

  @override
  String get cloudLocalOnly => 'Local only';

  @override
  String get cloudRemoteOnly => 'Remote only';

  @override
  String get cloudChangedFiles => 'Different content';

  @override
  String get cloudManifestEqual => 'File contents match';

  @override
  String get cloudCompareHint =>
      'Compares file contents and sizes, ignoring modification time differences.';

  @override
  String get cloudExportRepository => 'Export repository copy';

  @override
  String get cloudExportHint =>
      'Exports hashed objects and metadata. The destination must be empty.';

  @override
  String get cloudPreOperationBackup => 'Automatic pre-operation backup';

  @override
  String get cloudConfirmOperation => 'Confirm save operation';

  @override
  String get cloudStopAndContinue => 'Close Steam and continue';

  @override
  String get cloudBackupDetails => 'Backup details';

  @override
  String get cloudBackupNote => 'Note';

  @override
  String get cloudBackupPinned => 'Keep pinned';

  @override
  String get cloudVerifyBackup => 'Verify backup';

  @override
  String get cloudBackupVerified => 'Backup verified';

  @override
  String get cloudRetention => 'Clean up backups';

  @override
  String get cloudRetentionCount => 'Backups to keep per game';

  @override
  String get cloudRetentionSize => 'Size limit per game (MiB)';

  @override
  String get cloudRetentionHint =>
      '0 means unlimited. Pinned backups are excluded. Files are deleted only after reviewing the list.';

  @override
  String get cloudNothingToClean => 'No backups to clean up';

  @override
  String get cloudBackupManual => 'Manual backup';

  @override
  String get cloudBackupBeforeDelete => 'Before deletion';

  @override
  String get cloudBackupBeforeRestore => 'Before restore';

  @override
  String get cloudBackupBeforeUpload => 'Before upload';

  @override
  String get cloudBackupBeforeSync => 'Before pull';

  @override
  String get cloudDestination => 'Destination';

  @override
  String get cloudRepositoryCopy => 'Copy to sync target';

  @override
  String get cloudGameAccount => 'Game / account';

  @override
  String get cloudTargetChangedDuringOperation =>
      'The destination changed during the operation. Stopped.';

  @override
  String get cloudExportNotEmpty =>
      'Choose an empty directory. Existing files were not overwritten.';

  @override
  String get cloudNoRestoreTargets => 'The backup has no restore locations.';

  @override
  String get cloudRestartForSettings =>
      'Settings saved. Verify runtime behavior after restarting Steam.';

  @override
  String get cloudLoadFailed => 'Could not load cloud saves';

  @override
  String get cloudDisconnectConfirm =>
      'Remove this storage’s local credentials. Remote files are retained.';

  @override
  String get cloudNoFiles => 'No files';

  @override
  String get steamVersionTitle => 'Steam client versions';

  @override
  String get steamVersionDescription =>
      'Download, install and restore Steam client versions';

  @override
  String get steamVersionBusy =>
      'Wait for the current version operation to finish.';

  @override
  String get steamVersionInvalidCatalog =>
      'The version catalogue is invalid or incomplete.';

  @override
  String get steamVersionManifestMismatch =>
      'The manifest architecture or build does not match the request.';

  @override
  String get steamVersionInvalidFilter =>
      'Use YYYYMMDD dates; the start date must not exceed the end date.';

  @override
  String steamVersionDownloading(String file) {
    return 'Downloading and verifying $file';
  }

  @override
  String steamVersionDownloadProgress(
    String file,
    String received,
    String total,
  ) {
    return '$file · $received/$total bytes';
  }

  @override
  String get steamVersionRangeInvalid =>
      'The server returned an incorrect resume range.';

  @override
  String get steamVersionChecksumFailed =>
      'File size or SHA-256 verification failed.';

  @override
  String steamVersionPackageInvalid(String file) {
    return 'Missing or invalid package: $file';
  }

  @override
  String get steamVersionSameImport =>
      'This directory is already in the version library.';

  @override
  String get steamVersionStaging =>
      'Installing and verifying the version in a temporary directory';

  @override
  String get steamVersionInstallUnverified =>
      'The target installation could not be verified; it was not applied to Steam.';

  @override
  String get steamVersionLinkedPath =>
      'Version files contain an unsupported link.';

  @override
  String steamVersionApplying(String current, String total) {
    return 'Applying client file $current/$total';
  }

  @override
  String get steamVersionTargetRequired =>
      'Choose a Steam directory containing steam.exe, or an empty directory for a new installation.';

  @override
  String get steamVersionInvalidBackup => 'Invalid client backup.';

  @override
  String get steamVersionBackupTargetChanged =>
      'This backup belongs to a different Steam directory.';

  @override
  String get steamVersionLatest => 'Sync official releases';

  @override
  String get steamVersionHistory => 'Update history index';

  @override
  String get steamVersionImport => 'Import downloaded version';

  @override
  String get steamVersionCurrent => 'Current client';

  @override
  String get steamVersionUnknown => 'Version not identified';

  @override
  String get steamVersionTarget => 'Installation directory';

  @override
  String get steamVersionEmpty => 'No cached versions';

  @override
  String get steamVersionOfficial => 'Official CDN';

  @override
  String get steamVersionArchive => 'Wayback archive';

  @override
  String get steamVersionLocal => 'Local import';

  @override
  String get steamVersionPackages => 'Client packages';

  @override
  String get steamVersionReady => 'Downloaded';

  @override
  String steamVersionPartial(String current, String total) {
    return '$current/$total packages downloaded';
  }

  @override
  String get steamVersionDownload => 'Download and verify';

  @override
  String get steamVersionVerify => 'Verify downloads';

  @override
  String get steamVersionInstall => 'Install this version';

  @override
  String get steamVersionInstallHint =>
      'Installs offline in a temporary directory, then backs up and replaces client files with rollback on failure. Games, account settings, Lua and plugins are retained. Update behavior follows Settings → Steam update control.';

  @override
  String get steamVersionInstalled =>
      'Client files applied and version checked. Start Steam to verify runtime behavior.';

  @override
  String get steamVersionDeleteDownload =>
      'Delete local download packages while retaining the catalogue entry and client backups.';

  @override
  String get steamVersionBackups => 'Client backups';

  @override
  String get steamVersionRestoreHint =>
      'Restore client files from before this operation, after backing up the current state.';

  @override
  String get steamVersionArchitecture => 'Client architecture';

  @override
  String get steamVersionStartDate => 'Start date';

  @override
  String get steamVersionEndDate => 'End date';

  @override
  String get steamVersionHistoryLimit => 'Manifest limit';

  @override
  String get steamVersionHistoryHint =>
      'Historical files may be incomplete. Installation requires every package to pass verification.';

  @override
  String get steamVersionRefreshLocal => 'Refresh local status';

  @override
  String get steamVersionStartSteam => 'Start Steam';

  @override
  String get steamVersionDetails => 'Version details';

  @override
  String get steamVersionDownloadedVerified =>
      'All client packages passed verification';

  @override
  String get steamVersionStopSteam => 'Close Steam before installation';

  @override
  String get steamVersionBackupBefore => 'Back up client files before applying';

  @override
  String get steamVersionWaybackSettings => 'Wayback and cache';

  @override
  String get steamVersionWaybackAddress => 'Wayback address';

  @override
  String get steamVersionWaybackHint =>
      'Defaults to web.archive.org. You can enter a custom Wayback address.';

  @override
  String get steamVersionWaybackInvalid =>
      'Enter a complete HTTPS address without credentials or query parameters.';

  @override
  String steamVersionCacheHit(String stamp) {
    return 'Reusing cached historical manifest: $stamp';
  }

  @override
  String steamVersionCacheSaved(String stamp) {
    return 'Historical manifest cached: $stamp';
  }

  @override
  String get steamVersionCacheHint =>
      'The built-in catalogue provides initial choices. Refresh the version library to discover new releases. History indexes are cached for 24 hours; selected manifests are fetched on demand and saved.';

  @override
  String get steamVersionForceHistory => 'Force refresh history index';

  @override
  String get steamVersionWaybackDefault => 'Restore default address';

  @override
  String get steamVersionRefreshCatalog => 'Refresh version library';

  @override
  String get steamVersionBuiltin => 'Built-in catalogue';

  @override
  String get steamVersionManifestPending => 'Manifest not loaded';

  @override
  String get steamVersionLoadManifest => 'Load version manifest';

  @override
  String steamVersionSnapshot(String date) {
    return 'Historical snapshot $date';
  }

  @override
  String get supportAuthor => 'Support the author';

  @override
  String get supportAuthorThanks =>
      'Buy me a coffee. Thank you for supporting FlSteamLua.';

  @override
  String get feedbackGroup => 'Join the feedback group';

  @override
  String get feedbackGroupHint =>
      'Search for this group number in QQ to join and share feedback.';

  @override
  String get copyGroupNumber => 'Copy group number';

  @override
  String get groupNumberCopied => 'Group number copied';

  @override
  String get wechatPay => 'WeChat Pay';

  @override
  String get alipay => 'Alipay';

  @override
  String get availableUpdates => 'Available updates';

  @override
  String applicationUpdateAvailable(String version) {
    return 'FlSteamLua $version is available';
  }

  @override
  String kernelUpdateNotification(String version) {
    return 'Kernel $version is available';
  }

  @override
  String get viewChangelogHistory => 'View changelog history';

  @override
  String get gamePatches => 'Game patches';

  @override
  String get acquirePatches => 'Get patches';

  @override
  String get localPatches => 'Local patches';

  @override
  String get launchPatches => 'Launch patches';

  @override
  String get patchCatalogSource => 'Patch catalog';

  @override
  String get patchSource => 'Patch source';

  @override
  String get patchRelatedTools => 'Related tools';

  @override
  String get patchUnbound => 'Unbound';

  @override
  String patchBindConfirmation(String patch, String game, String appId) {
    return 'Bind “$patch” to $game (AppID $appId)? Verify the source instructions before choosing a game.';
  }

  @override
  String get patchImport => 'Import package';

  @override
  String get patchRemoveDownload => 'Remove download';

  @override
  String get patchRemoveDownloadConfirmation =>
      'Remove this managed download? Installed files and their restore snapshots are kept.';

  @override
  String get patchNotDirectlyInstallable =>
      'This file can be downloaded and managed, but cannot be installed directly.';

  @override
  String get patchNoGameDownloads =>
      'Choose a game to browse its catalog. Local and unbound downloads remain available in Local patches.';

  @override
  String get patchCatalogFailed => 'The patch catalog could not be loaded.';

  @override
  String get patchTargetBuild => 'Patch target build';

  @override
  String get patchUnknownCompatibility =>
      'Compatibility unknown — confirm the package is suitable for this game.';

  @override
  String get patchArchiveRoot => 'Package root';

  @override
  String get patchArchiveRootHint =>
      'Leave empty to preserve package paths. Online fixes match the installation folder using existing game files.';

  @override
  String get patchInstallOptions => 'Installation options';

  @override
  String get patchPreview => 'Preview file changes';

  @override
  String patchPathMapping(String source, String target) {
    return '$source → $target';
  }

  @override
  String get patchPackageRoot => 'Package root';

  @override
  String get patchWillRemoveFiles => 'Files to remove';

  @override
  String get patchWillRestoreFiles => 'Files to restore';

  @override
  String get patchWillReapplyFiles => 'Files restored from other patches';

  @override
  String get patchWillPreserveFiles => 'Modified files to keep';

  @override
  String get patchAffectedInstallations => 'Affected installed patches';

  @override
  String get patchRestoreIncomplete =>
      'Some files were kept because their original backups are missing, they were modified, or the game build changed. Verify game files if originals still need to be restored.';

  @override
  String get patchRecoveryRequired => 'Patch recovery needs attention';

  @override
  String get patchRecoveryRetry => 'Retry recovery';

  @override
  String get patchAlreadyInstalled =>
      'This package version is already installed.';

  @override
  String get patchTargetChanged =>
      'The target game changed. Create a new preview before installing.';

  @override
  String patchDownloadedForGame(String game, String appId) {
    return '$game · AppID $appId';
  }

  @override
  String get patchOnlineFixBindingNotice =>
      'Confirm the selected game name, AppID and patch version before installation.';

  @override
  String get goldbergDeploymentTargets => 'Goldberg deployment targets';

  @override
  String get goldbergConfigurationLocation => 'Configuration location';

  @override
  String get goldbergRestoreConfiguration => 'Restore configuration';

  @override
  String get goldbergRestoreConfigurationConfirm =>
      'Restore the configuration files to their state before editing with FlSteamLua?';

  @override
  String goldbergDeployedVersion(String version) {
    return 'Deployed: $version';
  }

  @override
  String goldbergCachedVersion(String version) {
    return 'Downloaded: $version';
  }

  @override
  String get goldbergSelectTarget =>
      'Choose the Steam API directory to configure.';

  @override
  String get goldbergNoDeployment => 'Not deployed to this game';

  @override
  String get goldbergPreviewDeployment => 'Preview deployment';

  @override
  String get goldbergNoApiFiles =>
      'No Steam API DLLs found in this game directory.';

  @override
  String get goldbergInvalidIds =>
      'Enter positive DLC and depot IDs separated by commas or spaces.';

  @override
  String get goldbergInvalidJsonDefinitions =>
      'Achievements and stats must be arrays; items and default_items must be JSON objects.';

  @override
  String get patchOnlineFixSource => 'OnlineFix';

  @override
  String get cloudPluginRepository => 'Update repository';

  @override
  String get cloudPluginUpstream => 'Upstream';

  @override
  String get cloudPluginCommunity => '760 enabled fork';

  @override
  String get cloudPluginRepositoryHint =>
      'GitHub owner/repository or GitHub/Gitee HTTPS URL';

  @override
  String get cloudPluginSource => 'Installed from';

  @override
  String get cloudPluginHash => 'SHA256';

  @override
  String get cloudPluginReplace => 'Replace the installed plugin?';

  @override
  String cloudGameLabel(int appId) {
    return 'App $appId';
  }

  @override
  String cloudStatsSummary(String playtime, int unlocked, int total) {
    return '$playtime · $unlocked/$total achievements';
  }

  @override
  String cloudStatsRecentPlaytime(String playtime) {
    return 'Last two weeks: $playtime';
  }

  @override
  String cloudStatsAchievementsCount(int count) {
    return 'Achievements ($count)';
  }

  @override
  String cloudStatsValuesCount(int count) {
    return 'Statistics ($count)';
  }

  @override
  String get cloudStatsEmptyHint =>
      'This storage has no playtime, achievement or statistics records uploaded by CloudRedirect yet.';

  @override
  String get cloudStatsLoadFailed => 'Could not load cloud statistics';

  @override
  String get cloudStatsNoAchievements =>
      'No cloud achievement records for this game';

  @override
  String get cloudStatsNoValues => 'No cloud statistic values for this game';

  @override
  String get cloudRemoteStats => 'Cloud stats';

  @override
  String get cloudRemoteMigration => 'Storage migration';

  @override
  String get cloudMigrationScanning => 'Scanning source games';

  @override
  String get cloudMigrationPreparing => 'Preparing migration preview';

  @override
  String get cloudMigrationChooseStorage => 'Choose storage';

  @override
  String get cloudMigrationSwap => 'Swap source and destination';

  @override
  String get cloudMigrationStart => 'Start migration';

  @override
  String get cloudMigrationComplete => 'Migration complete';

  @override
  String get cloudMigrationPartial => 'Migration finished with errors';

  @override
  String get cloudMigrationPreserveSource =>
      'Source data stays in place. Enable the destination explicitly after migration.';

  @override
  String get cloudMigrationBack => 'Back to game selection';

  @override
  String get cloudMigrationNeedStorages =>
      'Configure at least two storages to migrate';

  @override
  String get cloudMigrationNoSourceData =>
      'No game data found in the source storage';

  @override
  String get cloudMigrationScanFailed => 'Could not scan source games';

  @override
  String cloudMigrationProgressCount(int done, int total) {
    return '$done / $total files processed';
  }

  @override
  String cloudMigrationTransfer(String size, String speed) {
    return 'Transferred $size · $speed/s';
  }

  @override
  String cloudMigrationEta(int seconds) {
    return 'About $seconds seconds remaining';
  }

  @override
  String cloudMigrationPreviewSummary(int count, String size) {
    return '$count files · $size';
  }

  @override
  String get cloudRemoteAccount => 'Account';

  @override
  String get cloudRemoteUnlockTime => 'Unlock time';

  @override
  String get cloudRemoteFailed => 'Failed';

  @override
  String get cloudRemoteSource => 'Source storage';

  @override
  String get cloudRemoteDestination => 'Destination storage';

  @override
  String get cloudRemotePreview => 'Preview';

  @override
  String get cloudRemoteConflicts => 'Conflicts';

  @override
  String get cloudRemoteSameContent => 'Identical';

  @override
  String get cloudRemoteCopying => 'Copying';

  @override
  String get cloudRemoteActivateDestination => 'Activate destination storage';

  @override
  String get cloudRemoteRetryFailed => 'Retry failed items';

  @override
  String get cloudRemoteBackup => 'Conflict backup';

  @override
  String get cloudRemoteStatsEmpty => 'No cloud statistics found';

  @override
  String get cloudRemoteFilesToCopy => 'Files to copy';

  @override
  String get cloudRemoteConflictsNeedReview =>
      'Conflicting files will be backed up before replacement';

  @override
  String get cloudRemoteProgress => 'Migration progress';

  @override
  String get cloud760Mode => 'Steam Cloud 760';

  @override
  String get cloud760StorageDescription =>
      'Managed AppID 760 files use the signed-in Steam account.';

  @override
  String get cloud760OAuthUnavailable =>
      'Steam 760 uses the signed-in Steam account.';

  @override
  String get cloud760DirectManagement =>
      'Use the Steam 760 file manager for this storage.';

  @override
  String get cloud760AccountChanged =>
      'The signed-in Steam account changed. Refresh the save list before continuing.';

  @override
  String get cloud760Title => 'Steam Cloud 760 files';

  @override
  String get cloud760Connect => 'Connect / refresh';

  @override
  String get cloud760Search => 'Search games, AppIDs or file paths';

  @override
  String get cloud760OtherFiles => 'Other files';

  @override
  String get cloud760GameFilter => 'Filter by game';

  @override
  String get cloud760AllGames => 'All files';

  @override
  String cloud760Game(int appId) {
    return 'AppID $appId';
  }

  @override
  String get cloud760ClearGame => 'Clear one game';

  @override
  String get cloud760ClearAll => 'Clear all 760 files';

  @override
  String get cloud760DeleteSelected => 'Delete selected files';

  @override
  String get cloud760Target => 'Steam Cloud AppID';

  @override
  String get cloud760FileDetails => 'File details';

  @override
  String get cloud760Persisted => 'Saved to the cloud';

  @override
  String get cloud760Yes => 'Yes';

  @override
  String get cloud760No => 'No';

  @override
  String get cloud760SharedQuota => 'Shared AppID 760 quota';

  @override
  String cloud760QuotaUsage(String used, String total) {
    return '$used used / $total';
  }

  @override
  String cloud760Selection(int selected, int total) {
    return '$selected selected / $total visible files';
  }

  @override
  String get cloud760InventoryHint =>
      'Files and quota come from Steam Cloud. All game namespaces share the AppID 760 quota.';

  @override
  String get cloud760DeleteWarning =>
      'These files will be deleted from Steam Cloud. Check the selected files before continuing. This action cannot be undone.';

  @override
  String get cloud760ClearAllWarning =>
      'Delete every AppID 760 file from Steam Cloud, including screenshots, legacy files and files outside st/<AppID>/. This action cannot be undone.';

  @override
  String get cloud760Accepted => 'Deleted';

  @override
  String get cloud760AcceptedHint =>
      'Steam Cloud has confirmed deletion of successful entries. Refresh the list to see the latest files.';

  @override
  String cloud760DeleteResult(int accepted, int failed) {
    return '$accepted deleted · $failed failed';
  }

  @override
  String get cloud760DeletionResults => 'Deletion results';

  @override
  String get cloud760OpenConsole => 'Open Steam console';

  @override
  String get cloud760CopyCommand => 'Copy cloud_sync_up 760';

  @override
  String get cloud760CommandCopied => 'Copied cloud_sync_up 760';

  @override
  String get cloud760ConsoleFailed => 'Steam console could not be opened.';

  @override
  String get cloud760SteamRequired =>
      'Start Steam and sign in before connecting to AppID 760.';

  @override
  String get cloud760Unsupported =>
      'The installed CloudRedirect plugin does not support Steam 760 synchronization.';

  @override
  String get cloud760Connecting => 'Connecting to Steam Cloud 760';

  @override
  String cloud760OperationFailed(String error) {
    return 'Steam Cloud 760 operation failed: $error';
  }

  @override
  String get cloudParentalSettings => 'Family settings';

  @override
  String get cloudUploadBuffer => 'Google Drive upload buffer (MiB)';

  @override
  String get cloudUploadBufferHint =>
      'Saved with this Google Drive storage, from 24 to 64 MiB. Applies after enabling this storage and restarting Steam. Increasing it can cause large save uploads to fail.';

  @override
  String get cloudParentalBypass => 'Override family playtime limits';

  @override
  String get cloudParentalIgnore => 'Ignore family playtime accounting';

  @override
  String get cloudUploadBufferInvalid =>
      'Enter a Google Drive upload buffer from 24 to 64 MiB.';

  @override
  String get cloudChangeNumber => 'Change number';

  @override
  String get cloudRootTokens => 'Root tokens';

  @override
  String get cloudFileTokens => 'File tokens';

  @override
  String get cloudRecoveryTitle => 'Cloud and plugin recovery';

  @override
  String get cloudMigrationBackups => 'Migration replacement backups';

  @override
  String get cloudPluginBackups => 'Plugin recovery backups';

  @override
  String get cloudRecoveryEmpty => 'No recovery backups';

  @override
  String get cloudRecoveryRemoveFile =>
      'Restore absence (delete the current file)';

  @override
  String get cloudMigrationRecoveryScope =>
      'Restore only the listed files to the recorded storage target. Other migrated files are kept. Current contents are backed up first so this recovery can be undone from this list.';

  @override
  String get cloudPluginRecoveryScope =>
      'Restore the plugin file, its installation record and enabled state. Current storage selection and credentials are preserved. The current plugin state is backed up first.';

  @override
  String get cloudRecoveryLegacyPlugin =>
      'This older DLL backup has no recorded installation path or version. Restore it to the current plugin path below? The installation record will be cleared and the plugin kept disabled until you review and enable it.';

  @override
  String get kernelRecoveryHistory => 'Kernel data recovery';

  @override
  String get kernelRecoveryResidual => 'Residual cleanup backup';

  @override
  String get kernelRecoveryInstallation => 'Installation target backup';

  @override
  String get kernelRecoveryBeforeRestore => 'Before recovery';

  @override
  String get kernelRecoveryRestore => 'Restore kernel data';

  @override
  String get kernelRecoveryChooseTarget => 'Select recovery target';

  @override
  String get kernelRecoveryOldBackup =>
      'This older backup does not record its original directory. Select the target and review the affected files.';

  @override
  String get kernelRecoveryConfirmation =>
      'Recovery replaces the files or directories listed below and saves their current contents first. Steam must be stopped. Installation backups restore only the listed data without changing the installation mode.';

  @override
  String get kernelRecoveryAffectedFiles => 'Paths to restore or replace';

  @override
  String get kernelRecoveryInvalidBackup =>
      'The backup contents or paths are invalid and cannot be restored.';

  @override
  String get kernelRecoveryTargetMismatch =>
      'The backup target does not match the configured Steam or kernel directory. Check the installation directory first.';

  @override
  String get kernelRecoveryTargetChanged =>
      'The backup or target files changed after the preview. Preview the recovery again.';

  @override
  String get kernelRecoveryEmpty => 'This backup contains no files to restore.';

  @override
  String get fileRecoveryTitle => 'Lua and imported-file backups';

  @override
  String get fileRecoveryEmpty => 'No content backups';

  @override
  String get fileRecoveryChooseTarget => 'Choose recovery destination';

  @override
  String get fileRecoveryMissingTarget =>
      'Choose the original destination before restoring';

  @override
  String get fileRecoverySource => 'Backup file';

  @override
  String get fileRecoveryTarget => 'Recovery destination';

  @override
  String get fileRecoveryRestore => 'Restore file backup';

  @override
  String get fileRecoveryRestored => 'File restored and library refreshed.';

  @override
  String get fileRecoveryRestoreConfirmation =>
      'Restore this file to the destination below? The current file will be backed up before replacement. Steam must be closed.';

  @override
  String get fileRecoveryLuaEdit => 'Before editing Lua';

  @override
  String get fileRecoveryContentImport => 'Before importing content';

  @override
  String get fileRecoveryBeforeRestore => 'Before recovery';

  @override
  String get fileRecoveryLuaTools => 'Before changing Lua content';

  @override
  String get fileRecoveryDlcAnalysis => 'Before adding DLC';

  @override
  String get fileRecoveryLegacy => 'Destination not recorded';

  @override
  String get openSteamConsole => 'Open Steam console';

  @override
  String get copyLuaDownloadCommands => 'Copy download commands';

  @override
  String get luaDownloadCommandsCopied =>
      'Download commands copied. Paste them into the Steam console to run.';

  @override
  String get luaDownloadCommandsUnavailable =>
      'This Lua has no valid manifest versions to generate download commands.';

  @override
  String get validateGameFiles => 'Verify game files';

  @override
  String gameValidationConfirmation(String gameName) {
    return 'Ask Steam to verify the game files for $gameName. Steam will check files against the currently active manifests and download the required content, including shared runtimes when needed. View verification and download progress in Steam.';
  }

  @override
  String gameValidationRequested(String gameName) {
    return 'Game file verification requested for $gameName. View progress in Steam.';
  }

  @override
  String gameValidationExitFirst(String gameName) {
    return '$gameName is running. Exit the game before verifying its files.';
  }

  @override
  String gameValidationNotInstalled(String gameName) {
    return 'No local installation was found for $gameName. Its game files cannot be verified.';
  }

  @override
  String luaValidationRequested(String gameName) {
    return 'Lua saved for $gameName. Steam has been asked to verify game files against the current manifests. View progress in Steam.';
  }

  @override
  String luaValidationSkippedRunning(String gameName) {
    return 'Lua saved for $gameName. The game is running. After exiting, select Verify game files from its context menu.';
  }

  @override
  String luaValidationSkippedKernelUnavailable(String gameName) {
    return 'Lua saved for $gameName. Automatic verification was skipped because the kernel is not enabled. Enable the kernel, then select Verify game files from the game\'s context menu.';
  }

  @override
  String luaValidationFailed(String gameName) {
    return 'Lua saved for $gameName, but the Steam verification request failed. Retry with Verify game files in its context menu.';
  }

  @override
  String get patchExecutableFiles => 'Executable files';

  @override
  String get patchExecutableSelectionHint =>
      'Select an EXE to use the patch version; clear it to keep the current file.';

  @override
  String patchExecutableSizes(String currentSize, String patchSize) {
    return 'Current: $currentSize · Patch: $patchSize';
  }

  @override
  String get patchExecutableMissing => 'No local file';

  @override
  String get patchExecutablePreserved => 'Keep current file';

  @override
  String get patchExecutableDeploy => 'Use patch file';

  @override
  String get patchExecutableSkipped => 'Skip this file';

  @override
  String get patchOtherFilesSummary => 'Other files';

  @override
  String get patchManageFiles => 'Manage files';

  @override
  String get patchRepairInstall => 'Repair installation';

  @override
  String patchInstallSummary(String written, String preserved) {
    return 'Wrote $written files; kept $preserved files.';
  }

  @override
  String get patchFileStatePatched => 'Matches patch';

  @override
  String get patchFileStateOriginal => 'Matches pre-install file';

  @override
  String get patchFileStateModified => 'Modified externally';

  @override
  String get patchFileStateMissing => 'Missing file';

  @override
  String get patchFileStatePreserved => 'Kept by your choice';

  @override
  String get patchFileStateOverridden => 'Managed by another patch';

  @override
  String get patchRestoreFile => 'Restore pre-install state';

  @override
  String get patchReapplyFile => 'Reapply patch file';

  @override
  String patchRestoreFileConfirmation(String path) {
    return 'Restore the pre-install contents of “$path”. A patch-added file will be removed; an underlying patch will be restored if present. Reinstallation will keep this choice.';
  }

  @override
  String patchReapplyFileConfirmation(String path) {
    return 'Replace the current contents of “$path” with the saved patch file and stop keeping this file unchanged.';
  }

  @override
  String get patchFileChanged =>
      'The file and installation record were updated.';

  @override
  String get patchNoManagedFiles => 'No managed files';

  @override
  String get patchFilesInspectFailed => 'Could not inspect patch files';

  @override
  String get sourceEnterVerificationCode =>
      'Enter the verification code first.';

  @override
  String get sourceAuthorizationSucceeded => 'Content source authorized.';

  @override
  String get sourceRefreshVerification => 'Refresh verification code link';

  @override
  String get sourceAuthorized => 'Authorized';

  @override
  String get sourceAuthorizationRequired => 'Authorization required';

  @override
  String sourceAuthorizationExpiresAt(String time) {
    return 'Expires at $time';
  }

  @override
  String get sourceVerificationHint =>
      'Scan the code to get a verification code, then enter it below. If it expires, refresh the link and get a new code.';

  @override
  String get sourceOpenVerification => 'Open verification link';

  @override
  String get sourceVerificationCode => 'Verification code';

  @override
  String get sourceVerificationCodeHint => 'Enter or paste the code';

  @override
  String get sourceVerificationUnavailable =>
      'Could not load the verification link';

  @override
  String get sourceApiKey => 'API key';

  @override
  String get sourceApiKeyHint => 'Enter or paste the API key';

  @override
  String get sourceCookieLabel => 'Cookie';

  @override
  String get sourceCookieHint =>
      'Enter or paste the website\'s complete Cookie header';

  @override
  String get sourceOpenAuthorizationWebsite => 'Open authorization website';

  @override
  String get sourceBrowserAuthorize => 'Authorize in browser';

  @override
  String get sourceBrowserAuthorizationHint =>
      'Sign in and authorize this content source in your browser. Return here when finished; the result will be received automatically.';

  @override
  String get sourceBrowserAuthorizationWaiting =>
      'Waiting for browser authorization…';

  @override
  String sourceBrowserPortUnavailable(int port) {
    return 'Local authorization port $port is unavailable. Close the app using this port, then try again.';
  }

  @override
  String get sourceBrowserOpenFailed =>
      'Could not open the browser. Check your default browser and try again.';

  @override
  String get sourceBrowserAuthorizationTimedOut =>
      'Browser authorization timed out. Try again and complete sign-in in the browser.';

  @override
  String get chooseLocalGame => 'Choose a local game';

  @override
  String get noLocalGamesForPicker => 'No Lua library or installed games';

  @override
  String get dashboardEditPanels => 'Customize dashboard';

  @override
  String get dashboardChooseGame => 'Choose a game from your library';

  @override
  String get dashboardNoActiveTasks => 'No tasks running';

  @override
  String dashboardAppId(String id) {
    return 'AppID $id';
  }

  @override
  String dashboardSourceErrors(int count) {
    return '$count failed';
  }

  @override
  String dashboardSourcesPending(int count) {
    return '$count need setup';
  }

  @override
  String get dashboardEnableCloud => 'Enable cloud saves';

  @override
  String get dashboardDisableCloud => 'Disable cloud saves';

  @override
  String get openSteamDb => 'Open SteamDB';

  @override
  String get openTicketRegistry => 'Open ticket registry';

  @override
  String get openSteamStore => 'Open Steam Store';

  @override
  String get clearTicketAuthorization => 'Clear tickets';

  @override
  String get ticketClearDescription =>
      'Clear this game\'s listed ticket values and old Lua ticket statements. An encrypted backup is saved first; restore it from Authorization tickets → Tools → Restore previous credentials.';

  @override
  String get ticketNothingToClear =>
      'No tickets or cached identity to clear for this game.';

  @override
  String get ticketCleared =>
      'Tickets cleared. The previous credentials can be restored from the authorization page.';

  @override
  String get logsTitle => 'Logs';

  @override
  String get logsDescription => 'Application, core and cloud-save plugin logs';

  @override
  String get logsApplication => 'Application';

  @override
  String get logsTrace => 'Trace';

  @override
  String get logsDebug => 'Debug';

  @override
  String get logsInfo => 'Info';

  @override
  String get logsWarning => 'Warning';

  @override
  String get logsError => 'Error';

  @override
  String get logsUnspecified => 'Unspecified';

  @override
  String get logsCopied => 'Logs copied';

  @override
  String get logsExportShare => 'Export or share logs';

  @override
  String get logsExport => 'Export logs';

  @override
  String get logsShare => 'Share logs';

  @override
  String get logsExported => 'Logs exported';

  @override
  String get logsShared => 'Logs shared';

  @override
  String get logsShareText => 'FlSteamLua logs';

  @override
  String get logsDetail => 'Log details';

  @override
  String get logsTime => 'Time';

  @override
  String get logsSource => 'Source';

  @override
  String get logsLevel => 'Level';

  @override
  String get logsModule => 'Module';

  @override
  String get logsMessage => 'Message';

  @override
  String get logsFile => 'Log file';

  @override
  String get logsFilter => 'Filter sources and levels';

  @override
  String get logsPause => 'Pause follow';

  @override
  String get logsFollow => 'Follow latest';

  @override
  String get logsCopyVisible => 'Copy filtered logs';

  @override
  String get logsClearView => 'Clear view';

  @override
  String get logsCapture => 'Capture application logs';

  @override
  String get logsSearch => 'Search log content or module';

  @override
  String get logsEmpty => 'No logs yet';

  @override
  String get logsEmptyDescription =>
      'New application events and available core or cloud-save logs appear here.';

  @override
  String get logsNoMatches => 'No matching logs';

  @override
  String get manifestMonitorDefaultInterface => 'Request code + Steam CDN';

  @override
  String get manifestMonitorDownloadInterface => 'Download interface';

  @override
  String get manifestMonitorSourceUnavailable =>
      'The selected content source is unavailable. Select another source.';

  @override
  String manifestMonitorTargetMissing(int depotId, String manifestId) {
    return 'The source did not return manifest $manifestId for depot $depotId.';
  }

  @override
  String get luaStructureMissingDlc => 'Unconfigured DLC';

  @override
  String get luaStructureNoRecords => 'No records';

  @override
  String get editorDevelopmentGuide => 'Development guide';

  @override
  String get editorRedo => 'Redo';

  @override
  String get editorFontSize => 'Font size';

  @override
  String get editorFontLarge => 'Large';

  @override
  String get editorFontExtraLarge => 'Extra large';

  @override
  String get editorLineWrap => 'Line wrap';

  @override
  String get editorReplace => 'Replace';

  @override
  String get editorReplaceAll => 'Replace all';

  @override
  String get editorPreviousMatch => 'Previous match';

  @override
  String get editorNextMatch => 'Next match';

  @override
  String get editorMatchCase => 'Match case';

  @override
  String get editorRegex => 'Regular expression';

  @override
  String editorStatus(int line, int column, int lines) {
    return 'Line $line, column $column · $lines lines';
  }

  @override
  String get ksLuaConversion => 'KS to Lua';

  @override
  String get ksLuaConversionDescription => 'Convert KS files to Lua';

  @override
  String get conversionInput => 'Input files';

  @override
  String get conversionAddFiles => 'Add files';

  @override
  String get conversionAddFolder => 'Add folder';

  @override
  String get conversionDropFiles => 'Drop files or folders here';

  @override
  String get conversionKsHint =>
      'Accepts only .ks files, including subfolders.';

  @override
  String get conversionLuaVdfHint =>
      'Accepts .lua, .vdf and .acf. Conversion follows each file’s type.';

  @override
  String get conversionOpenOutput => 'Open output folder';

  @override
  String get conversionAutoAppId => 'Detect automatically';

  @override
  String get conversionKeepManifests =>
      'Keep manifest versions when converting VDF to Lua';

  @override
  String get conversionPreserveSources =>
      'Source files are kept. Existing output files are not overwritten.';

  @override
  String get conversionOutputExists =>
      'The output file already exists. Choose another folder or move that file.';

  @override
  String get conversionSourceEqualsOutput =>
      'The output would replace the source. Choose another folder.';

  @override
  String get conversionInvalidContent =>
      'This file’s content cannot be converted.';

  @override
  String get conversionDecryptFailed =>
      'Decryption or validation failed. No output file was created.';

  @override
  String conversionSaved(String path) {
    return 'Saved · $path';
  }

  @override
  String conversionSummary(String succeeded, String failed) {
    return '$succeeded succeeded · $failed failed';
  }

  @override
  String get conversionChooseFolder => 'Choose folder';

  @override
  String get conversionDeleteKs => 'Delete original KS files';

  @override
  String get conversionForceOverwrite => 'Force overwrite';

  @override
  String get conversionSourceDeleteFailed =>
      'Lua was saved, but the original KS file could not be deleted.';

  @override
  String get libraryExternalLinks => 'External links';

  @override
  String get steamStoreIntegration => 'Steam extension';

  @override
  String get storeIntegrationEnable => 'Enable Windows flsteamlua:// links';

  @override
  String get storeIntegrationEnableDescription =>
      'Register this app to handle flsteamlua:// links from browsers.';

  @override
  String get storeIntegrationExtensionFiles => 'Extension files';

  @override
  String get storeIntegrationFilesReady => 'Available';

  @override
  String get storeIntegrationFilesMissing => 'Missing';

  @override
  String get storeIntegrationMissingHint =>
      'Reinstall the latest FlSteamLua package.';

  @override
  String get storeIntegrationSetup => 'Install in Steam';

  @override
  String get storeIntegrationOpenSteam => 'Open the Steam store';

  @override
  String get storeIntegrationNewTabHint =>
      'In the Steam store, right-click a game cover or link and choose Open link in new tab.';

  @override
  String get storeIntegrationNewTabSummary =>
      'Right-click a game and open it in a new tab.';

  @override
  String get storeIntegrationCopyAddress => 'Copy the extensions page address';

  @override
  String get storeIntegrationAddressHint =>
      'Paste chrome://extensions/ into a Steam tab to enable or inspect the FlSteamLua extension.';

  @override
  String get storeIntegrationAddressSummary =>
      'Copy this into a Steam tab\'s address bar.';

  @override
  String get storeIntegrationOpenFolder => 'Open the extension folder';

  @override
  String get storeIntegrationLoadHint =>
      'Enable Developer mode, then drag the steam-store folder into the extensions page or select Load unpacked.';

  @override
  String get storeIntegrationRefreshHint =>
      'After enabling the Steam extension, refresh the game page. Add to FlSteamLua appears above the purchase area and opens the import preview through the local host.';

  @override
  String get storeIntegrationTest => 'Test native opening of FlSteamLua';

  @override
  String get storeIntegrationTestHint =>
      'Check whether the local host opens the Portal 2 import preview.';

  @override
  String get storeIntegrationTestDetail =>
      'This checks the local host and FlSteamLua only. Verify Steam Native Messaging by clicking the extension button on a Steam store page.';

  @override
  String get storeIntegrationTestPassed =>
      'The native host opened FlSteamLua successfully';

  @override
  String get storeIntegrationAddressCopied => 'Extensions page address copied';

  @override
  String get storeIntegrationOpenFailed =>
      'Could not open the requested application or folder.';

  @override
  String get storeIntegrationInstallSteam => 'Install to Steam';

  @override
  String get storeIntegrationUpdateSteam =>
      'Reinstall / update Steam extension';

  @override
  String get storeIntegrationSteamInstallHint =>
      'Install the signed extension and register the local host, then enable the extension in Steam.';

  @override
  String get storeIntegrationSteamInstallSummary =>
      'Register the extension and local host.';

  @override
  String get storeIntegrationSteamRegistered => 'Registered';

  @override
  String get storeIntegrationNotRegistered => 'Not registered';

  @override
  String get storeIntegrationSteamEnableHint =>
      'In the Steam store, right-click a game and open its link in a new tab. Enter chrome://extensions/ in the address bar and enable FlSteamLua, then refresh the game page. Add to FlSteamLua opens the import preview through the local host. Fully exit and restart Steam if the extension list has not refreshed. Updates to an installed extension do not need to be enabled again.';

  @override
  String get storeIntegrationGuide => 'Steam extension setup guide';

  @override
  String get storeIntegrationGuideStep1 => '1. Open a game in a new tab';

  @override
  String get storeIntegrationGuideStep2 => '2. Open the extensions page';

  @override
  String get storeIntegrationGuideStep3 => '3. Enable the FlSteamLua extension';

  @override
  String get storeIntegrationUpdateDoesNotNeedReenable =>
      'Updates to an installed extension do not need to be enabled again.';

  @override
  String get storeIntegrationBrowserSetup => 'Install to a browser';

  @override
  String get storeIntegrationBrowser => 'Target browser';

  @override
  String get storeIntegrationEdge => 'Microsoft Edge';

  @override
  String get storeIntegrationChrome => 'Google Chrome';

  @override
  String get storeIntegrationInstallBrowser =>
      'Prepare and open browser installation';

  @override
  String get storeIntegrationBrowserInstallHint =>
      'Turn on Developer mode, choose Load unpacked, paste the copied folder path and load it. Then refresh the Steam game page.';

  @override
  String get storeIntegrationBrowserInstallSummary =>
      'Prepare the files and open the extension manager.';

  @override
  String get storeIntegrationBrowserPrepared => 'Files prepared';

  @override
  String get storeIntegrationNotPrepared => 'Not prepared';

  @override
  String get storeIntegrationBrowserMissing =>
      'The selected browser was not found. Install it first.';

  @override
  String get storeIntegrationUninstall => 'Uninstall management';

  @override
  String get storeIntegrationUninstallSteam => 'Uninstall Steam extension';

  @override
  String get storeIntegrationUninstallSteamHint =>
      'Remove the Steam extension registration, local host and deployed files. Remove any manually loaded browser copy in its extension manager.';

  @override
  String get storeIntegrationUninstallBrowser => 'Uninstall in browser';

  @override
  String get storeIntegrationUninstallBrowserHint =>
      'Open the selected browser\'s extension manager and remove FlSteamLua. Repeat for each profile.';

  @override
  String get storeIntegrationRemoveBrowserFiles =>
      'Clean up selected browser\'s extension files';

  @override
  String get storeIntegrationRemoveBrowserFilesHint =>
      'Remove the extension in the browser first, then clean up its local files. Profiles still loading this folder will show an extension error.';

  @override
  String get familySharing => 'Family sharing';

  @override
  String get familyShareDescription =>
      'Simultaneous family play keeps the listed shared games from occupying the lender\'s running slot. Friends will not see you playing these games, and multiplayer, join links and playtime tracking may be affected. This applies only to shared games already in Lua that your current account can access; games you own are unaffected. An empty list has no effect. Turning the switch off keeps the list. The kernel reloads saved changes automatically; running games reflect them on the next status report.';

  @override
  String get familyShareEnabled => 'Enable simultaneous family play';

  @override
  String get familyShareAllowlist => 'Enabled games';

  @override
  String get familyShareEmpty => 'No games in the list';

  @override
  String get familyShareEmptyDescription =>
      'Add shared games you want to play simultaneously, then enable simultaneous family play.';

  @override
  String get familyShareAdd => 'Add game';

  @override
  String get familyShareAddByAppId => 'Add by AppID';

  @override
  String get familyShareInvalidAppId =>
      'Enter an AppID from 1 to 16777215. AppID 480 is not supported.';

  @override
  String get familyShareAlreadyAdded => 'This game is already in the list.';

  @override
  String familyShareKernelRequired(String version) {
    return 'Kernel $version or later is required. The list is read-only.';
  }

  @override
  String familyShareRemove(String name) {
    return 'Remove $name from the list';
  }

  @override
  String familySharingRequiresKernel(String version) {
    return 'Install or update to OpenSteamTool $version or later first.';
  }

  @override
  String get familySharingInvalidConfig =>
      'The family sharing configuration is invalid. Check family_share in opensteamtool.toml.';

  @override
  String scrapeProviderFailed(String source, String error) {
    return '$source could not load game information: $error';
  }

  @override
  String scrapeInvalidResponse(String source) {
    return '$source returned invalid game information.';
  }

  @override
  String get lanQueued => 'Waiting for a transfer slot';

  @override
  String get lanChooseDevices => 'Receivers';

  @override
  String lanSelectedDevices(int count) {
    return 'Selected $count devices';
  }

  @override
  String lanBatchTitle(String game, int count) {
    return '$game · $count devices';
  }

  @override
  String lanBatchSummary(
    int completed,
    int active,
    int failed,
    int rejected,
    int cancelled,
  ) {
    return '$completed completed · $active active · $failed failed · $rejected rejected · $cancelled cancelled';
  }

  @override
  String get lanBatchDevices => 'Device transfers';

  @override
  String get lanBatchTotalSpeed => 'Total network speed';

  @override
  String get lanPauseBatch => 'Pause all';

  @override
  String get lanResumeBatch => 'Resume paused devices';

  @override
  String get lanCancelBatch => 'Cancel unfinished transfers';

  @override
  String get lanRetryFailedDevices => 'Retry failed or rejected devices';

  @override
  String get lanBatchDetails => 'View all devices';

  @override
  String get lanDeviceDetails => 'View device transfer';

  @override
  String lanBatchActionError(String device, String error) {
    return '$device: $error';
  }

  @override
  String get lanCompressionEnabled => 'Compress compressible data';

  @override
  String get lanCompressionDescription =>
      'Optional. May reduce network traffic for compressible files; uses more CPU.';

  @override
  String get lanRejected => 'Rejected';

  @override
  String get kernelProgressMigratingFiles => 'Migrating kernel files';

  @override
  String get kernelProgressBackingUpInactiveData =>
      'Backing up inactive installation data';

  @override
  String kernelProgressFetchingRepository(String repository) {
    return 'Fetching kernel repository $repository';
  }

  @override
  String kernelProgressDownloading(String version) {
    return 'Downloading $version';
  }

  @override
  String kernelProgressInstalling(String packageName) {
    return 'Installing $packageName';
  }

  @override
  String kernelProgressBackingUpItem(String name) {
    return 'Backing up $name';
  }

  @override
  String kernelProgressRemovingItem(String name) {
    return 'Removing $name';
  }

  @override
  String kernelProgressFetchingFile(String path) {
    return 'Fetching $path';
  }

  @override
  String get kernelProgressDownloadingSignatures =>
      'Downloading Steam signatures';

  @override
  String get kernelProgressBuildingSignatures =>
      'Building missing Steam signatures';

  @override
  String kernelProgressRemovingConflict(String name) {
    return 'Removing conflicting $name';
  }

  @override
  String manifestMonitorTaskTitle(int depotId) {
    return 'Manifest $depotId';
  }

  @override
  String get manifestProgressResolvingCode => 'Resolving manifest request code';

  @override
  String manifestProgressDownloading(String host) {
    return 'Downloading manifest from $host';
  }

  @override
  String get onlineFix666PatchSource => 'OnlineFix666';

  @override
  String get cloudDriveLinks => 'Cloud drive links';

  @override
  String get onlineFix666CloudDriveHint =>
      'Opens the source\'s cloud drive link in your browser.';

  @override
  String get openCloudDrive => 'Open cloud drive';

  @override
  String cloudDriveAccessCode(String code) {
    return 'Access code: $code';
  }

  @override
  String get copyCloudDriveAccessCode => 'Copy access code';

  @override
  String get noCloudDriveLinks => 'No cloud drive links available';

  @override
  String get offlinePatchTitle => 'Offline patch';

  @override
  String get offlinePatchDescription =>
      'Deploy Goldberg and edit the game configuration';

  @override
  String get offlinePatchToolMissing => 'Goldberg has not been downloaded';

  @override
  String get offlinePatchToolMissingDescription =>
      'Choose a GitHub release to install and configure the tool.';

  @override
  String get offlinePatchNoReleases => 'No installable Windows packages';

  @override
  String get offlinePatchPrerelease => 'Pre-release';

  @override
  String get offlinePatchInstalled => 'Installed';

  @override
  String get offlinePatchReleaseNotes => 'Release notes';

  @override
  String get offlinePatchTarget => 'Target game';

  @override
  String get offlinePatchAppId => 'Steam AppID';

  @override
  String get offlinePatchRestore => 'Restore original files';

  @override
  String get offlinePatchRestoreConfirm =>
      'Restore original files from .bak backups and remove patch files deployed by this app?';

  @override
  String get offlinePatchGameLanguage => 'Game language';

  @override
  String get offlinePatchComplete => 'Operation completed';

  @override
  String get offlinePatchInvalidConfiguration =>
      'Check the configuration values.';

  @override
  String offlinePatchPackageSize(String size) {
    return '$size MiB';
  }

  @override
  String get offlinePatchBusy =>
      'Wait for the current tool operation to finish.';

  @override
  String get offlinePatchInvalidRelease =>
      'The release information is invalid. Refresh and try again.';

  @override
  String get offlinePatchInvalidArchive =>
      'The release package is missing required files or contains invalid binaries.';

  @override
  String get offlinePatchUnsupportedRelease =>
      'This release has no supported Windows package.';

  @override
  String get offlinePatchDownloadFailed =>
      'Could not retrieve the GitHub release. Check the connection and try again.';

  @override
  String get offlinePatchToolFailed => 'The tool failed. Check the task log.';

  @override
  String get offlinePatchInstallationInvalid =>
      'The tool installation is incomplete. Install the selected release again.';

  @override
  String get offlinePatchOpenFailed => 'Could not open the folder.';

  @override
  String get offlinePatchInvalidDirectory => 'Select an existing game folder.';

  @override
  String get spacewarLanguage => 'Multiplayer language';

  @override
  String get spacewarLanguageHint =>
      'Applies to games using AppID 480 for multiplayer. Close Steam before changing this setting, then start Steam again to apply it.';

  @override
  String get spacewarLanguageUnavailable =>
      'Install Spacewar to change the multiplayer language.';

  @override
  String get spacewarLanguageSaved =>
      'Language saved. Start Steam again to apply it.';

  @override
  String get installSpacewar => 'Install Spacewar';

  @override
  String get goldbergCategoryMain => 'Main configuration';

  @override
  String get goldbergCategoryUser => 'Player and saves';

  @override
  String get goldbergCategoryApp => 'Game and DLCs';

  @override
  String get goldbergCategoryOverlay => 'In-game overlay';

  @override
  String get goldbergCategoryAchievements => 'Achievements';

  @override
  String get goldbergCategoryStats => 'Statistics';

  @override
  String get goldbergCategoryItems => 'Inventory';

  @override
  String get goldbergCategoryMods => 'Workshop';

  @override
  String get goldbergCategoryLeaderboards => 'Leaderboards';

  @override
  String get goldbergCategoryController => 'Controller';

  @override
  String get goldbergCategoryNetwork => 'Network and multiplayer';

  @override
  String get goldbergCategoryMetadata => 'Other settings';

  @override
  String get goldbergSectionMainGeneral => 'General';

  @override
  String get goldbergSectionMainStats => 'Statistics';

  @override
  String get goldbergSectionMainConnectivity => 'Connectivity';

  @override
  String get goldbergSectionMainMisc => 'Miscellaneous';

  @override
  String get goldbergSectionAppPaths => 'Application paths';

  @override
  String get goldbergSectionCloudGeneral => 'Cloud save settings';

  @override
  String get goldbergSectionCloudWindows => 'Windows cloud paths';

  @override
  String get goldbergSectionCloudLinux => 'Linux cloud paths';

  @override
  String get goldbergSectionOverlayGeneral => 'Overlay behavior';

  @override
  String get goldbergSectionOverlayHotkeys => 'Overlay hotkeys';

  @override
  String get goldbergSectionOverlayAppearance => 'Overlay appearance';

  @override
  String goldbergNamedSection(String name) {
    return '$name';
  }

  @override
  String goldbergNamedSetting(String name) {
    return '$name';
  }

  @override
  String get goldbergFieldIpCountry => 'Reported country code';

  @override
  String get goldbergFieldAltSteamId => 'Alternate SteamID';

  @override
  String get goldbergFieldAltSteamIdCount => 'Calls before switching SteamID';

  @override
  String get goldbergFieldSavesFolderName => 'Save folder name';

  @override
  String get goldbergFieldEnableAccountAvatar => 'Enable account avatar';

  @override
  String get goldbergChooseAccountAvatar => 'Choose account avatar';

  @override
  String get goldbergAvatarUnavailable =>
      'No local avatar is available for this Steam account. Sign in to Steam and let it load the avatar first.';

  @override
  String get goldbergAvatarInvalidImage =>
      'The account avatar is not a supported PNG or JPEG image, or is too large.';

  @override
  String get goldbergFieldSteamDeck => 'Pretend to run on Steam Deck';

  @override
  String get goldbergFieldSteamHardwareType => 'Steam hardware type';

  @override
  String get goldbergFieldSteamHardwareDefaultConfig =>
      'Hardware default profile';

  @override
  String get goldbergFieldIsUnderProton => 'Pretend to run under Proton';

  @override
  String get goldbergFieldBranchName => 'Current branch';

  @override
  String get goldbergFieldIsBetaBranch => 'Report beta branch';

  @override
  String get goldbergFieldControllerType => 'Controller type';

  @override
  String get goldbergFieldCreateSpecificCloudDirs =>
      'Create configured cloud directories';

  @override
  String get goldbergFieldOverlayHotkey => 'Show or hide overlay';

  @override
  String get goldbergManagerSearchFiles => 'Search files';

  @override
  String get goldbergManagerVisualMode => 'Visual';

  @override
  String get goldbergManagerTextMode => 'Text';

  @override
  String get goldbergManagerSave => 'Save';

  @override
  String get goldbergManagerClose => 'Close';

  @override
  String get goldbergManagerUnsaved => 'Unsaved';

  @override
  String get goldbergManagerLoading => 'Loading settings…';

  @override
  String get goldbergManagerNoFiles => 'No settings files';

  @override
  String get goldbergManagerNoSearchResults => 'No matching settings files';

  @override
  String get goldbergManagerAdd => 'Add';

  @override
  String get goldbergManagerDelete => 'Delete';

  @override
  String get goldbergManagerAddEntry => 'Add entry';

  @override
  String get goldbergManagerInvalidText =>
      'The text is not valid for this setting.';

  @override
  String get goldbergManagerKey => 'Key';

  @override
  String get goldbergManagerValue => 'Value';

  @override
  String get goldbergManagerId => 'ID';

  @override
  String get goldbergManagerSection => 'Section';

  @override
  String get goldbergManagerLineEditor => 'Line editor';

  @override
  String get goldbergManagerSaved => 'Configuration saved';

  @override
  String get goldbergManagerDiscardMessage =>
      'There are unsaved changes. Discard them before closing?';

  @override
  String get goldbergManagerLoadFailed => 'Could not load configuration';

  @override
  String get goldbergManagerEntries => 'Entries';

  @override
  String goldbergManagerEntry(int index) {
    return 'Entry $index';
  }

  @override
  String get goldbergManagerKeyRequired => 'This key cannot be empty.';

  @override
  String get goldbergManagerInvalidJsonValue => 'Enter a valid JSON value.';

  @override
  String get goldbergManagerSelectLocalAccount => 'Select local Steam account';

  @override
  String get goldbergGetTicket => 'Get encrypted app ticket';

  @override
  String get goldbergTicketFromRegistry => 'Find in registry';

  @override
  String get goldbergFillTicket => 'Fill ticket';

  @override
  String goldbergTicketNotFound(int appId) {
    return 'No encrypted app ticket was found for AppID $appId in the registry.';
  }

  @override
  String goldbergTicketAppIdMismatch(int expected, int actual) {
    return 'The authorization file is for AppID $actual. The current game is AppID $expected.';
  }

  @override
  String get goldbergManagerFillCurrentAppId => 'Fill current game\'s AppID';

  @override
  String get goldbergManagerUseConfiguredToolLanguage =>
      'Use the language selected in the patch tool';

  @override
  String get goldbergManagerUseGameLanguage =>
      'Use the language selected for this Steam game';

  @override
  String goldbergConfigField(String field) {
    String _temp0 = intl.Intl.selectLogic(field, {
      'new_app_ticket': 'Generate modern application tickets',
      'gc_token': 'Include Game Coordinator token',
      'block_unknown_clients': 'Block unknown clients',
      'steam_deck': 'Report Steam Deck hardware',
      'steam_hardware_type': 'Steam hardware type',
      'steam_hardware_default_config': 'Hardware default profile',
      'is_under_proton': 'Report running under Proton',
      'enable_account_avatar': 'Enable account avatars',
      'enable_voice_chat': 'Enable voice chat',
      'immediate_gameserver_stats': 'Immediately synchronize server statistics',
      'matchmaking_server_list_actual_type': 'Return actual server list types',
      'matchmaking_server_details_via_source_query':
          'Query server details using Source',
      'crash_printer_location': 'Crash report location',
      'disable_leaderboards_create_unknown':
          'Prevent unknown leaderboard creation',
      'allow_unknown_stats': 'Allow unknown statistics',
      'stat_achievement_progress_functionality':
          'Track statistics linked to achievements',
      'save_only_higher_stat_achievement_progress':
          'Save only higher achievement progress',
      'paginated_achievements_icons': 'Achievement icons per batch',
      'record_playtime': 'Record playtime',
      'pause_total_when_unfocused': 'Pause total playtime when unfocused',
      'pause_session_when_unfocused': 'Pause session playtime when unfocused',
      'disable_lan_only': 'Allow external network requests',
      'disable_networking': 'Disable Steam networking',
      'listen_port': 'Listening port',
      'offline': 'Report Steam offline mode',
      'disable_sharing_stats_with_gameserver':
          'Prevent sharing statistics with servers',
      'disable_source_query': 'Disable Source server queries',
      'share_leaderboards_over_network': 'Share leaderboards over the network',
      'disable_lobby_creation': 'Prevent lobby creation',
      'download_steamhttp_requests': 'Download Steam HTTP responses',
      'achievements_bypass': 'Always accept achievement updates',
      'force_steamhttp_success': 'Force Steam HTTP requests to succeed',
      'disable_steamoverlaygameid_env_var':
          'Omit SteamOverlayGameId environment variable',
      'enable_steam_preowned_ids': 'Enable predefined owned AppIDs',
      'steam_game_stats_reports_dir': 'Game statistics report directory',
      'free_weekend': 'Report a free weekend account',
      'use_32bit_inventory_item_ids': 'Use 32-bit inventory item IDs',
      'account_name': 'Account name',
      'account_steamid': 'Account SteamID64',
      'language': 'Game language',
      'ip_country': 'Reported country code',
      'ticket': 'Encrypted application ticket',
      'alt_steamid': 'Alternate SteamID',
      'alt_steamid_count': 'Calls before switching SteamID',
      'local_save_path': 'Local save path',
      'saves_folder_name': 'Save folder name',
      'is_beta_branch': 'Report beta branch',
      'branch_name': 'Current branch',
      'unlock_all': 'Unlock all DLCs',
      'steam_input': 'Enable Steam Input',
      'type': 'Type',
      'create_default_dir': 'Create the default cloud directory',
      'create_specific_dirs': 'Create configured cloud directories',
      'enable_experimental_overlay': 'Enable experimental overlay',
      'hook_delay_sec': 'Renderer hook delay in seconds',
      'renderer_detector_timeout_sec': 'Renderer detection timeout in seconds',
      'disable_achievement_notification': 'Disable achievement notifications',
      'disable_friend_notification': 'Disable friend notifications',
      'disable_achievement_progress':
          'Disable achievement progress notifications',
      'disable_warning_any': 'Disable all overlay warnings',
      'disable_warning_bad_appid': 'Disable invalid AppID warnings',
      'disable_warning_local_save': 'Disable local save warnings',
      'upload_achievements_icons_to_gpu': 'Upload achievement icons to the GPU',
      'fps_averaging_window': 'Frames averaged for FPS',
      'overlay_always_show_user_info': 'Always show user information',
      'overlay_always_show_fps': 'Always show FPS',
      'overlay_always_show_frametime': 'Always show frame time',
      'overlay_always_show_playtime': 'Always show playtime',
      'enable_screenshot': 'Enable screenshots',
      'show_button_user_info': 'Show user information button',
      'show_button_achievements': 'Show achievements button',
      'show_button_test_achievement': 'Show test achievement button',
      'show_button_copy_id': 'Show copy ID button',
      'show_button_screenshots': 'Show screenshots button',
      'show_button_history': 'Show notification history button',
      'show_button_settings': 'Show settings button',
      'show_checkbox_fps': 'Show FPS checkbox',
      'show_checkbox_frametime': 'Show frame time checkbox',
      'show_checkbox_playtime': 'Show playtime checkbox',
      'key_combo': 'Overlay hotkey',
      'screenshot_combo': 'Screenshot hotkey',
      'Font_Override': 'Custom font file',
      'Font_Override_Achievement_Title': 'Achievement title font',
      'Font_Override_Achievement_Description': 'Achievement description font',
      'Font_Size': 'Font size',
      'Font_Size_FPS': 'FPS font size',
      'Font_Size_Achievement_Title': 'Achievement title font size',
      'Font_Size_Achievement_Description': 'Achievement description font size',
      'Font_Achievement_Title_Bold': 'Bold achievement titles',
      'Icon_Size': 'Icon size',
      'Font_Glyph_Extra_Spacing_x': 'Horizontal character spacing',
      'Font_Glyph_Extra_Spacing_y': 'Vertical character spacing',
      'Notification_R': 'Notification background red',
      'Notification_G': 'Notification background green',
      'Notification_B': 'Notification background blue',
      'Notification_A': 'Notification background alpha',
      'Notification_Rounding': 'Notification corner radius',
      'Notification_Margin_x': 'Notification horizontal margin',
      'Notification_Margin_y': 'Notification vertical margin',
      'Notification_Animation': 'Notification animation duration',
      'Notification_Duration_Progress': 'Progress notification duration',
      'Notification_Duration_Achievement': 'Achievement notification duration',
      'Notification_Duration_Invitation': 'Invitation notification duration',
      'Notification_Duration_Chat': 'Chat notification duration',
      'Notification_Duration_Screenshot': 'Screenshot notification duration',
      'Achievement_Notification_Delay': 'Achievement notification delay',
      'Achievement_Unlock_Datetime_Format': 'Achievement unlock date format',
      'Screenshot_Datetime_Format': 'Screenshot date format',
      'Show_Notification_History': 'Show notification history',
      'Show_Achievement_List': 'Show achievement list',
      'Unlocked_Expanded': 'Expand unlocked achievements by default',
      'Locked_Expanded': 'Expand locked achievements by default',
      'Show_Playtime_In_User_Info': 'Show playtime in user information',
      'Background_R': 'Overlay background red',
      'Background_G': 'Overlay background green',
      'Background_B': 'Overlay background blue',
      'Background_A': 'Overlay background alpha',
      'Element_R': 'Element red',
      'Element_G': 'Element green',
      'Element_B': 'Element blue',
      'Element_A': 'Element alpha',
      'ElementHovered_R': 'Hovered element red',
      'ElementHovered_G': 'Hovered element green',
      'ElementHovered_B': 'Hovered element blue',
      'ElementHovered_A': 'Hovered element alpha',
      'ElementActive_R': 'Active element red',
      'ElementActive_G': 'Active element green',
      'ElementActive_B': 'Active element blue',
      'ElementActive_A': 'Active element alpha',
      'PosAchievement': 'Achievement notification position',
      'PosInvitation': 'Invitation notification position',
      'PosChatMsg': 'Chat notification position',
      'Stats_Background_R': 'Statistics background red',
      'Stats_Background_G': 'Statistics background green',
      'Stats_Background_B': 'Statistics background blue',
      'Stats_Background_A': 'Statistics background alpha',
      'Stats_Text_R': 'Statistics text red',
      'Stats_Text_G': 'Statistics text green',
      'Stats_Text_B': 'Statistics text blue',
      'Stats_Text_A': 'Statistics text alpha',
      'Stats_Pos_x': 'Statistics horizontal position',
      'Stats_Pos_y': 'Statistics vertical position',
      'name': 'Name',
      'displayName': 'Display name',
      'description': 'Description',
      'hidden': 'Hidden',
      'icon': 'Icon path',
      'icongray': 'Locked icon path',
      'unlock_percentage': 'Global unlock percentage',
      'default': 'Default value',
      'global': 'Global value',
      'build_id': 'Build ID',
      'protected': 'Password protected branch',
      'time_updated': 'Last updated time',
      'quantity': 'Quantity',
      'definition': 'Item definition',
      'title': 'Title',
      'primary_filename': 'Primary filename',
      'preview_filename': 'Preview filename',
      'gc_profile': 'Game Coordinator profile',
      'gc_version': 'Game Coordinator version',
      'other': '$field',
    });
    return '$_temp0';
  }

  @override
  String get jsonEditorKey => 'Key';

  @override
  String get jsonEditorType => 'Type';

  @override
  String get jsonEditorObject => 'Object';

  @override
  String get jsonEditorArray => 'Array';

  @override
  String get jsonEditorString => 'String';

  @override
  String get jsonEditorNumber => 'Number';

  @override
  String get jsonEditorBoolean => 'Boolean';

  @override
  String get jsonEditorNull => 'Null';

  @override
  String get jsonEditorDuplicateKey => 'This key already exists.';

  @override
  String get goldbergLeaderboardSortMethod => 'Sort method';

  @override
  String get goldbergLeaderboardDisplayType => 'Display type';

  @override
  String get goldbergClanTag => 'Clan tag';

  @override
  String goldbergDocumentName(String document) {
    String _temp0 = intl.Intl.selectLogic(document, {
      'main': 'Main configuration',
      'user': 'Player identity and saves',
      'app': 'Application and DLCs',
      'overlay': 'Overlay and notifications',
      'achievements': 'Achievement definitions',
      'stats': 'Statistics',
      'items': 'Item definitions',
      'default_items': 'Initial inventory',
      'leaderboards': 'Leaderboards',
      'mods': 'Workshop mods',
      'branches': 'Game branches',
      'gc': 'Game Coordinator',
      'broadcasts': 'Broadcast destinations',
      'invites': 'Automatic invitations',
      'depots': 'Installed depots',
      'installed_apps': 'Installed applications',
      'keys': 'Product keys',
      'groups': 'Joined Steam groups',
      'clans': 'Group names and clan tags',
      'languages': 'Supported languages',
      'appid': 'Game AppID',
      'interfaces': 'Steam interface versions',
      'game_controls': 'Gameplay controls',
      'menu_controls': 'Menu controls',
      'controller': 'Controller action mappings',
      'other': 'Additional configuration',
    });
    return '$_temp0';
  }

  @override
  String goldbergDocumentSummary(String document) {
    String _temp0 = intl.Intl.selectLogic(document, {
      'main': 'Configure authentication tickets, networking, statistics and game compatibility.',
      'user': 'Set the player name, SteamID64, language and save location reported to the game.',
      'app': 'Configure the active branch, DLCs, Steam Input and cloud save directories.',
      'overlay': 'Configure the experimental in-game overlay, notifications, hotkeys and appearance.',
      'achievements': 'Define internal achievement names, display text and achievement icons.',
      'stats': 'Define the statistics the game can read or update, their types, initial values and global values.',
      'items': 'Configure names, types and other game-specific properties by item definition ID.',
      'default_items': 'Assign an item definition and initial quantity to each inventory instance.',
      'leaderboards':
          'Define leaderboard names, sort methods and score display types.',
      'mods': 'Provide mod titles, files and previews by Workshop file ID.',
      'branches':
          'List branches and build information that the game can query.',
      'gc': 'Specify a Game Coordinator profile and version.',
      'broadcasts': 'Specify additional IP addresses or domains for network discovery broadcasts.',
      'invites': 'Specify SteamID64 values whose game or lobby invitations are accepted automatically.',
      'depots':
          'Report installed depot IDs; some games use these to identify DLCs.',
      'installed_apps': 'Report the listed AppIDs as installed; this does not install any games.',
      'keys':
          'Provide CD keys or proof-of-purchase keys requested by the game.',
      'groups': 'Report the Steam group IDs the player has joined.',
      'clans': 'Configure group IDs, names and the clan tags shown in games.',
      'languages': 'List supported Steam API language codes; the first entry is also the fallback language.',
      'appid': 'Specify the Steam AppID used by this game.',
      'interfaces':
          'Record the interface version names used by the original Steam API.',
      'game_controls':
          'Bind buttons, sticks and triggers to the gameplay action set.',
      'menu_controls': 'Bind navigation, select, back and other actions in the menu action set.',
      'controller': 'Configure another controller action set for this game.',
      'other': 'Edit additional configuration for this game.',
    });
    return '$_temp0';
  }

  @override
  String goldbergDocumentFormat(String format) {
    String _temp0 = intl.Intl.selectLogic(format, {
      'ini': 'INI: use [section] headers and key=value entries. Booleans use 1 for enabled and 0 for disabled. Enter numbers directly and keep only the options you need to override. Lines beginning with # or ; are comments.',
      'achievements': 'JSON array: each entry is an achievement object, and name is its internal game identifier. icon and icongray paths are relative to steam_settings; unlock_percentage is 0–100. Keep the original value types.',
      'stats': 'JSON array: each entry contains name, type, default and global. Use int, float or avgrate for type, with matching default and global values.',
      'items': 'JSON object: each key is an item definition ID and each value is its property object. Use IDs and properties belonging to the game, and retain unknown properties.',
      'default_items': 'JSON object: each key is an inventory instance ID. definition refers to an item definition ID, and quantity is its initial amount. This is separate from item definitions.',
      'mods': 'JSON object keyed by Workshop file ID. primary_filename names a file under steam_settings/mods/the-ID; preview_filename names an image under steam_settings/mod_images/the-ID.',
      'branches': 'JSON array: entries describe branches and may contain name, description, protected, build_id and time_updated. The application setting branch_name must match a name here.',
      'gc': 'JSON object: gc_profile is a profile name and gc_version is a version number. Use values appropriate for the game.',
      'leaderboards': 'One NAME=sort=display entry per line. sort: 0=none, 1=ascending, 2=descending. display: 0=none, 1=numeric, 2=seconds, 3=milliseconds. Use the internal leaderboard names queried by the game.',
      'broadcasts': 'Enter one IP address or domain per line, without key=value syntax. These are destinations for discovery broadcast packets.',
      'invites': 'Enter one SteamID64 per line. An existing empty file accepts invitations from anyone. When IDs are listed, only their invitations are accepted automatically; other invitations remain in the overlay.',
      'depots': 'Enter one decimal depot ID per line. Do not substitute an AppID or a depot manifest ID.',
      'installed_apps': 'Enter one decimal AppID per line. 4294967295 is not allowed. Removing the file differs from saving an empty file, which represents an empty list.',
      'keys': 'Enter AppID=product-key on each line. Lines beginning with # are comments, and blank lines are ignored. Account passwords do not belong here.',
      'groups': 'Enter one 64-bit Steam group ID per line, rather than a player SteamID64, group URL, name or tag.',
      'clans': 'Each line contains a group ID, name and tag separated by tabs; visual editing inserts the separators. Use a valid 64-bit group ID.',
      'languages': 'Enter one Steam API language code per line, such as english, schinese or japanese. The player language should be listed here; otherwise the emulator uses the first entry.',
      'appid': 'The file contains one decimal AppID, optionally followed by a newline. Do not enter a game name or store URL.',
      'interfaces': 'Enter one interface version identifier from the original DLL per line, such as SteamClient015. Generate these from the original game DLL instead of guessing version numbers.',
      'controller': 'Use action=button on each line, separating multiple buttons with commas. Sticks and triggers may use action=analog-input=input-mode. Action names and action-set filenames must match the game; controller support is for XInput.',
      'text': 'Plain text configuration: enter one line at a time according to the game or tool version, preserving the meaning of existing entries.',
      'json': 'Use a valid JSON object or array, double-quoted strings, no comments and no trailing commas. Preserve existing properties and value types.',
      'other': 'Plain text configuration: enter one line at a time according to the game or tool version, preserving the meaning of existing entries.',
    });
    return '$_temp0';
  }

  @override
  String goldbergFieldDescription(String field) {
    String _temp0 = intl.Intl.selectLogic(field, {
      'new_app_ticket': 'Generate a modern authentication ticket; very old games may need this disabled.',
      'gc_token': 'Include a Game Coordinator token in the modern authentication ticket.',
      'block_unknown_clients': 'Make the game server accept connections only from legitimate Steam clients and known emulators.',
      'steam_deck': 'Legacy Steam Deck switch. This option is deprecated; use the Steam hardware type instead.',
      'steam_hardware_type': '0=ordinary device, 1=Steam Deck, 2=Steam Machine, 3=Steam Frame. This changes the hardware type reported to the game.',
      'steam_hardware_default_config': '0=automatic or unspecified; 1/2/3/4=low/medium/high/maximum; 5/6/7=Deck/Machine/Frame. When unspecified, the emulator can derive a profile from the hardware type.',
      'is_under_proton': 'Report to the game that it is running under Proton.',
      'enable_account_avatar':
          'Enable account avatars; an avatar image must also be provided.',
      'enable_voice_chat': 'Enable experimental voice chat. The package notes that it can increase resource usage, reduce performance or cause crashes.',
      'immediate_gameserver_stats': 'Synchronize user statistics and achievements immediately instead of waiting for the next callback. The package recommends leaving this disabled.',
      'matchmaking_server_list_actual_type': 'Return the requested server-list type instead of always reporting LAN servers. The package notes that this can break some games.',
      'matchmaking_server_details_via_source_query': 'Retrieve matchmaking server details with a real Source query instead of local broadcast data. The package notes that this can break some games.',
      'crash_printer_location': 'Output file for basic crash logging. Relative paths start at the emulator DLL directory; leave empty to keep it unspecified.',
      'disable_leaderboards_create_unknown': 'Disable the default behavior that creates unknown leaderboards and reports successful lookups.',
      'allow_unknown_stats': 'Allow updates to statistics missing from the definitions; otherwise those requests are rejected.',
      'stat_achievement_progress_functionality': 'Write progress and show overlay notifications for statistics tied to achievements. Disable this to reduce disk writes and notifications from frequent updates.',
      'save_only_higher_stat_achievement_progress': 'Save linked achievement progress only when it increases, avoiding repeated lower-value writes. The statistic itself is unchanged.',
      'paginated_achievements_icons': 'Achievements whose icons are loaded per callback; each has locked and unlocked icons. -1 disables loading and 0 loads on demand. Large batches can delay startup.',
      'record_playtime': 'Record playtime.txt in the game GSE save directory, updating every minute and continuing across launches.',
      'pause_total_when_unfocused':
          'Pause total playtime recording while the game window is unfocused.',
      'pause_session_when_unfocused': 'Pause session playtime recording while the game window is unfocused.',
      'disable_lan_only': 'Windows experimental builds only: stop hooking system networking APIs and allow external requests.',
      'disable_networking': 'Disable Steam networking interfaces and related features such as lobbies. Direct system-network requests remain possible.',
      'listen_port': 'UDP/TCP listening port, 0–65535, default 47584. Players connecting together should use the same port.',
      'offline': 'Report Steam offline mode, mainly changing BLoggedOn. This does not disconnect system networking.',
      'disable_sharing_stats_with_gameserver': 'Do not share statistics or achievements with game servers; also disable ISteamGameServerStats.',
      'disable_source_query': 'Do not send game-server details to the server browser. Applies only to game servers.',
      'share_leaderboards_over_network': 'Share leaderboard scores with players on the same network and game. Synchronization may be incomplete.',
      'disable_lobby_creation':
          'Prevent the game from creating lobbies through Steam matchmaking.',
      'download_steamhttp_requests': 'Download Steam HTTP responses into steam_settings/http. External requests must be allowed and Steam networking enabled; native system HTTP calls are not covered.',
      'achievements_bypass': 'Make the achievement-setting API always return success as a compatibility workaround.',
      'force_steamhttp_success': 'Make Steam HTTP sends always return success as a compatibility workaround.',
      'disable_steamoverlaygameid_env_var': 'Omit SteamOverlayGameId to help Steam Input work when the game is added as a non-Steam title.',
      'enable_steam_preowned_ids': 'Include the emulator preset list of owned application and DLC IDs, used by some Source games.',
      'steam_game_stats_reports_dir': 'Write ISteamGameStats reports here. Empty disables output and the directory must be writable. Relative paths start at the DLL directory.',
      'free_weekend': 'Report the player as a free-weekend participant, which can affect game-specific rewards or achievements.',
      'use_32bit_inventory_item_ids': 'Generate only 32-bit inventory instance IDs for older games that mishandle 64-bit IDs.',
      'account_name': 'The player name reported to the game; it can be selected from a local Steam account.',
      'account_steamid': 'SteamID64 reported to the game. Enter decimal digits or select a local account. The emulator ignores invalid IDs and generates another one.',
      'ticket': 'A Base64-encoded encrypted application ticket. Paste the encoded value without quotes or line breaks.',
      'alt_steamid': 'An alternate SteamID for encrypted saves; set this only when an existing save requires that identity.',
      'alt_steamid_count': 'Number of API calls before the emulator switches to the alternate SteamID.',
      'language': 'Use a Steam API language code listed in supported languages, such as english or schinese.',
      'ip_country': 'The two-letter ISO country code returned to the game, such as US or CN.',
      'local_save_path': 'Override global save and settings storage with an absolute path or a path relative to the emulator DLL. Setting this makes the emulator ignore the global settings directory.',
      'saves_folder_name': 'Base folder name for global saves. Used only when no local save path is set.',
      'is_beta_branch':
          'Report a beta branch instead of the default non-beta branch.',
      'branch_name': 'The active branch name must exist in the branch definitions; otherwise the emulator uses public.',
      'unlock_all': '1 reports all DLCs as unlocked; 0 reports only the listed DLCs. Some games check hidden or nonexistent DLCs, so choose according to the game.',
      'steam_input': 'Enable Steam Input. Action sets in the controller directory also enable it automatically; controller support is for XInput.',
      'controller_type': 'Controller type reported to Steam Input; choose an Xbox, PlayStation or Switch identifier.',
      'create_default_dir': 'Create the default cloud-save directory for the current account and AppID under Steam userdata at startup.',
      'create_specific_dirs': 'Create the cloud-save directories listed for the current OS at startup, for games that require them to exist.',
      'dlc_entry': 'Use a decimal DLC AppID as the key and the DLC name as its value, with one entry per DLC. Replace example IDs with game-specific ones.',
      'app_path': 'Use an application or DLC AppID as the key and its install directory as the value. Relative paths start at the Steam API DLL directory; an empty value explicitly reports no path.',
      'cloud_path': 'Use keys such as dir1 and dir2 for directories to create at startup. The example shows the double-colon syntax for cloud directory variables.',
      'enable_experimental_overlay': 'Enable the experimental in-game overlay; a supporting emulator build is required, and crashes are possible.',
      'hook_delay_sec': 'Seconds to wait before attempting to detect and hook a renderer such as DirectX or OpenGL.',
      'renderer_detector_timeout_sec':
          'Renderer detection timeout, in seconds.',
      'disable_achievement_notification': 'Hide achievement-unlock notifications without changing achievement state.',
      'disable_friend_notification':
          'Hide notifications for friend invitations and chat messages.',
      'disable_achievement_progress': 'Hide achievement-progress notifications without changing achievement or statistic progress.',
      'disable_warning_any': 'Hide all warnings in the overlay.',
      'disable_warning_bad_appid':
          'Hide invalid-AppID warnings in the overlay.',
      'disable_warning_local_save':
          'Hide local-save configuration warnings in the overlay.',
      'upload_achievements_icons_to_gpu': 'Upload achievement icons to the GPU for display. Disabling avoids frame drops from repeated failed uploads, but the overlay will not show the icons.',
      'fps_averaging_window': 'Frames used to average FPS and frame time, minimum 1. Larger values smooth the display but hide short-term changes.',
      'overlay_always_show_user_info':
          'Keep user information visible when the main overlay is closed.',
      'overlay_always_show_fps':
          'Keep FPS visible without opening the main overlay.',
      'overlay_always_show_frametime':
          'Keep frame time visible without opening the main overlay.',
      'overlay_always_show_playtime':
          'Keep playtime visible without opening the main overlay.',
      'enable_screenshot': 'Enable the screenshot hotkey. Disabling it leaves the screenshot gallery and pinned images available.',
      'overlay_button': 'Show or hide the corresponding overlay button or checkbox: 1=show, 0=hide.',
      'key_combo': 'Hotkey to show or hide the overlay; join keys with +, for example shift + tab.',
      'screenshot_combo': 'Screenshot hotkey, using the same syntax as the overlay hotkey, for example f12.',
      'font_file': 'Custom TrueType font. Absolute paths are allowed; relative paths are searched in this game steam_settings/fonts first, then the global fonts directory. Empty uses the default font.',
      'font_size': 'Global overlay font size. Multiples of 16 are recommended for the built-in font.',
      'independent_font_size': 'Independent font size; values at or below 0 use the global overlay font size.',
      'font_achievement_title_bold': 'Use bold text for achievement titles without changing their descriptions.',
      'icon_size': 'Size used when loading achievement icons, affecting both overlay icons and images returned by related APIs.',
      'glyph_spacing':
          'Extra horizontal or vertical spacing between font characters.',
      'color': 'Red, green, blue or alpha component of the color, normally 0–1. Alpha 0 is transparent and 1 is opaque.',
      'active_color': 'Color component for active interface elements. The package default -1 keeps the default configuration; otherwise use 0–1.',
      'notification_rounding': 'Corner rounding for notification backgrounds.',
      'notification_margin':
          'Horizontal or vertical margin around notifications.',
      'notification_animation':
          'Notification animation duration in seconds; 0 disables animation.',
      'notification_duration':
          'How long this notification type stays visible, in seconds.',
      'achievement_notification_delay': 'Minimum seconds between achievement notifications; 0 displays all notifications immediately.',
      'datetime_format': 'Use strftime date/time syntax. Output is limited to 79 characters; longer output uses the built-in format.',
      'show_notification_history':
          'Show notification history by default when the overlay opens.',
      'show_achievement_list':
          'Show the achievement-list window by default when the overlay opens.',
      'unlocked_expanded': 'Expand unlocked achievements by default when the achievement list opens.',
      'locked_expanded': 'Expand locked achievements by default when the achievement list opens.',
      'show_playtime_in_user_info': 'Show playtime in user information; playtime recording must also be enabled in the main configuration.',
      'notification_position': 'Notification position: top/bot means top/bottom, and left/center/right selects its horizontal alignment.',
      'stats_pos_x': 'Horizontal FPS-panel position, 0–1: 0=left and 1=right.',
      'stats_pos_y': 'Vertical FPS-panel position, 0–1: 0=top and 1=bottom.',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get goldbergFormatHelpTitle => 'Format and editing guide';

  @override
  String get goldbergFormatHelpAction => 'Format and editing guide';

  @override
  String get goldbergExampleTitle => 'Format example';

  @override
  String get goldbergFieldKeyLabel => 'Configuration key';

  @override
  String get goldbergFormatHelpExampleNote =>
      'Examples explain the format only. Replace IDs, names and paths with values for this game; examples are not written automatically.';

  @override
  String get offlinePatchInstallTitle => 'Install offline patch';

  @override
  String get offlinePatchDeploy => 'Deploy';

  @override
  String get offlinePatchBasicSettings => 'Basic settings';

  @override
  String get offlinePatchBuildMode => 'Deployment mode';

  @override
  String get offlinePatchBuildSingle => 'Single player · Standard Steam API';

  @override
  String get offlinePatchBuildLan => 'LAN multiplayer · Steam API';

  @override
  String get offlinePatchBuildOnlineFix =>
      'LAN multiplayer · OnlineFix compatible';

  @override
  String get offlinePatchBuildOnlineFixHelp =>
      'Allows multiplayer patches to reach external sign-in services and enables GBE LAN networking and the overlay for friend invitations in games supporting Steam invitation APIs.';

  @override
  String get offlinePatchBuildClient =>
      'LAN multiplayer · SteamClient injection';

  @override
  String get offlinePatchGameExecutable => 'Game executable';

  @override
  String get offlinePatchSteamSavePath => 'Use Steam save location';

  @override
  String get offlinePatchSteamSaveUnavailable =>
      'Available after selecting a local Steam account and game.';

  @override
  String get offlinePatchSteamless => 'Steamless unpacking';

  @override
  String get offlinePatchUnpackAction => 'Unpack manually';

  @override
  String get offlinePatchUtilities => 'Patch tools';

  @override
  String get offlinePatchGoldbergPackages => 'Goldberg versions';

  @override
  String get offlinePatchSteamlessPackages => 'Steamless versions';

  @override
  String get offlinePatchRedeploy => 'Redeploy';

  @override
  String get offlinePatchUnsupportedFeature =>
      'This option is unavailable with the installed single-player patch.';

  @override
  String get offlinePatchSteamApiMissing =>
      'No Steam API DLL was found in the selected directory.';

  @override
  String get offlinePatchExecutableRequired =>
      'Select the game executable first.';

  @override
  String get offlinePatchInvalidExecutable =>
      'Select a valid Windows executable inside the game directory.';

  @override
  String get offlinePatchInvalidPe =>
      'The file is not a supported Windows x86 or x64 executable.';

  @override
  String get offlinePatchInvalidBackup =>
      'The backup record could not be read. See details.';

  @override
  String get offlinePatchInvalidUnpackedOutput =>
      'Steamless did not produce a valid unpacked executable. The original file was preserved.';

  @override
  String get offlinePatchSourceChanged =>
      'The original executable changed during unpacking. Select it again and retry.';

  @override
  String get goldbergGenerateInfo => 'Generate game configuration';

  @override
  String get goldbergGeneratingInfo => 'Generating…';

  @override
  String get goldbergGenerationLeavePageWarning =>
      'Leaving this page will interrupt generation.';

  @override
  String get goldbergGenerateHint =>
      'Fetch available definitions for this AppID; some data may be unavailable. Existing configuration takes priority. Generated content is staged in the draft and written to the current location only when saved.';

  @override
  String get goldbergGenerateApplication => 'Languages, depots and branches';

  @override
  String get goldbergGenerateLocalConfiguration => 'Local game configuration';

  @override
  String get goldbergGenerateInterfaces => 'Steam interface versions';

  @override
  String goldbergGenerateTaskTitle(String game) {
    return 'Generate configuration · $game';
  }

  @override
  String goldbergGenerateProgress(String phase, int completed, int total) {
    return '$phase · $completed/$total';
  }

  @override
  String get goldbergGenerateDlc => 'DLC definitions';

  @override
  String get goldbergGenerateSchema => 'Achievement and stat definitions';

  @override
  String get goldbergGenerateInventory => 'Item definitions';

  @override
  String get goldbergGenerateControllers => 'Controller configuration';

  @override
  String get goldbergGenerateImages => 'Achievement icons';

  @override
  String get goldbergGenerateComplete => 'Definition retrieval completed';

  @override
  String get goldbergGeneratePartial => 'Some definitions were retrieved';

  @override
  String goldbergGenerateStaged(int count) {
    return '$count files pending save';
  }

  @override
  String goldbergGenerateCount(int count) {
    return '$count entries';
  }

  @override
  String get goldbergGenerateCached =>
      'Using game definitions from the local cache.';

  @override
  String get goldbergGenerateInvalidData =>
      'The returned definitions could not be parsed. Existing configuration was preserved.';

  @override
  String get goldbergGenerateUnavailable =>
      'Unavailable. Steam account access may be required, or the game may not publish these definitions.';

  @override
  String get goldbergGenerateStatusComplete => 'Retrieved';

  @override
  String get goldbergGenerateStatusPartial => 'Partial';

  @override
  String get goldbergGenerateStatusUnavailable => 'Unavailable';

  @override
  String get goldbergGenerateStatusEmpty => 'No data';

  @override
  String get steamlessConfigurationTitle => 'Steamless options';

  @override
  String get steamlessKeepBind => 'Keep .bind section';

  @override
  String get steamlessKeepBindHelp =>
      'Preserve the executable\'s .bind section. Enabled by default.';

  @override
  String get steamlessKeepStub => 'Keep DOS stub';

  @override
  String get steamlessKeepStubHelp => 'Preserve the original DOS stub data.';

  @override
  String get steamlessRealign => 'Realign sections';

  @override
  String get steamlessRealignHelp =>
      'Realign the sections in the unpacked executable.';

  @override
  String get steamlessRecalculateChecksum => 'Recalculate checksum';

  @override
  String get steamlessRecalculateChecksumHelp =>
      'Recalculate the unpacked executable\'s PE checksum.';

  @override
  String get steamlessExperimental => 'Experimental features';

  @override
  String get steamlessExperimentalHelp =>
      'Enable experimental processing provided by the installed Steamless version.';

  @override
  String get steamlessStartUnpack => 'Start unpacking';

  @override
  String get uiCopy => 'Copy';

  @override
  String get uiCut => 'Cut';

  @override
  String get uiPaste => 'Paste';

  @override
  String get steamExitRequestFailed => 'Could not ask Steam to exit normally.';

  @override
  String get steamExitTimedOut => 'Steam did not exit within the timeout.';

  @override
  String get steamUpdateCheckBlocked =>
      'Allow Steam update checks and forced updates above before triggering an update.';

  @override
  String get triggerSteamUpdate => 'Trigger Steam update check';

  @override
  String get triggerSteamUpdateHint =>
      'Exit Steam normally, request a client update check, then restart Steam.';

  @override
  String get triggerSteamUpdateDescription =>
      'Steam will exit normally and restart to check for client updates. Allow both Steam update options before continuing.';

  @override
  String get steamUpdateTriggered =>
      'Steam has restarted with an update check requested.';

  @override
  String get checkSteamSignaturesAtStartup =>
      'Check Steam signature updates at startup';

  @override
  String get checkSteamSignatureUpdates => 'Check Steam signature updates';

  @override
  String get updateSteamSignatures => 'Update Steam signatures';

  @override
  String steamSignatureUpdateAvailable(String build) {
    return 'Steam signature update available · $build';
  }

  @override
  String steamSignatureUpdateFiles(int count) {
    return '$count signature files to update';
  }

  @override
  String steamSignaturesUpdated(int count) {
    return 'Updated $count Steam signature files. Restart Steam to apply them.';
  }

  @override
  String get steamSignatureUpdateChanged =>
      'The Steam version or signature source changed. Check for signature updates again.';

  @override
  String get deleteSteamSignatures => 'Delete Steam signatures';

  @override
  String get deleteSteamSignaturesDescription =>
      'Clear cached signatures so the kernel can fetch them from the saved source the next time Steam starts.';

  @override
  String get deleteSteamSignaturesConfirmation =>
      'Steam will exit before its signature files are deleted from the current kernel installation. The kernel will fetch signatures from the saved source the next time Steam starts.';

  @override
  String steamSignaturesDeleted(int count) {
    return 'Deleted $count Steam signature files. The kernel will fetch them when Steam next starts.';
  }

  @override
  String get mpPickPorts => 'Choose ports';

  @override
  String get mpPickSinglePort => 'Choose a port';

  @override
  String get mpPickerManual => 'Add manually';

  @override
  String get mpPickerProtocol => 'Protocol';

  @override
  String get mpPickerAddress => 'Local or LAN address';

  @override
  String get mpPickerAddressInvalid =>
      'Enter a local or LAN IPv4 address or a hostname that resolves to one.';

  @override
  String get mpPickerMap => 'Map to a different port';

  @override
  String get mpPickerExposed => 'Mapped port';

  @override
  String get mpPickerConflict =>
      'This protocol already uses that mapped port. Remove the conflicting entry or choose another port.';

  @override
  String get mpPickerLimit => 'You can track up to 32 applications.';

  @override
  String get mpPickerOnePort =>
      'Only one port can be shared. Choosing a port or tracking an app replaces your current selection.';

  @override
  String get mpPickerUnsupported =>
      'Open Selected and remove ports that use unsupported protocols.';

  @override
  String get mpPickerInvalid =>
      'The saved port settings are invalid. Choose ports again.';

  @override
  String get mpPickerProcesses => 'Local processes';

  @override
  String get mpPickerSearch => 'Search by process name or port';

  @override
  String get mpPickerHideTemporary => 'Hide ephemeral ports';

  @override
  String mpPickerBackground(int count) {
    return 'Show background services ($count)';
  }

  @override
  String get mpPickerAddAll => 'Add all visible ports for this process';

  @override
  String get mpPickerTrack => 'Track';

  @override
  String get mpPickerTrackHelp =>
      'Tracking uses the full executable path to find listening ports. Filters only affect this list.';

  @override
  String get mpPickerExclude => 'Exclude from tracking';

  @override
  String get mpPickerExcludeInvalid =>
      'Separate ports or ranges with commas, for example 80,443,9000-9010.';

  @override
  String get mpPickerNoPorts => 'No matching listening ports';

  @override
  String get mpPickerScanFailed =>
      'Could not read local listening ports. Refresh to try again.';

  @override
  String get mpTitle => 'Multiplayer';

  @override
  String get mpSummary =>
      'Host or join a room using shared game ports or a virtual LAN.';

  @override
  String get mpMethod => 'Connection method';

  @override
  String get mpHost => 'Host a room';

  @override
  String get mpJoin => 'Join a room';

  @override
  String get mpLeave => 'Leave room';

  @override
  String get mpEnd => 'Close room';

  @override
  String get mpOpening => 'Connecting…';

  @override
  String get mpHosting => 'Hosting';

  @override
  String get mpJoined => 'Connected';

  @override
  String get mpStopping => 'Stopping…';

  @override
  String get mpAddress => 'Game address';

  @override
  String get mpLanLocal => 'Your virtual IP';

  @override
  String get mpLanDevices => 'LAN devices';

  @override
  String get mpCode => 'Invite code';

  @override
  String get mpCopy => 'Copy';

  @override
  String get mpCopied => 'Copied';

  @override
  String mpPeers(int count) {
    return 'Connected players: $count';
  }

  @override
  String get mpSettings => 'Connection settings';

  @override
  String get mpPickPng => 'Choose a PNG image';

  @override
  String get mpImagePathInvalid =>
      'Choose a PNG image with a file path of at most 4,096 bytes.';

  @override
  String get mpPorts => 'Game ports';

  @override
  String get mpPortsRequired => 'Choose at least one port to share.';

  @override
  String mpPortsLimit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ports',
      one: '1 port',
    );
    return 'This plugin can share up to $_temp0. Choose ports manually or adjust tracking.';
  }

  @override
  String get mpPortsFixed =>
      'Shared ports are locked when you create the room.';

  @override
  String get mpPrimaryConflict =>
      'The primary port already uses this service or mapped port. Choose another port.';

  @override
  String get mpPrimaryFixed =>
      'The primary port locks when you create the room. You can add extra ports from the lobby.';

  @override
  String get mpWaitingForPort =>
      'Wait for the game to open a port or choose one manually.';

  @override
  String mpResolvedPorts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count matching ports',
      one: '1 matching port',
    );
    return '$_temp0';
  }

  @override
  String mpPortCount(int ports, int apps) {
    return '$ports manual ports, $apps tracked apps';
  }

  @override
  String get mpShared => 'Shared ports';

  @override
  String get mpSharedFixed => 'Locked shared ports';

  @override
  String get mpWaiting => 'Waiting for the game to open ports';

  @override
  String get mpNoSharedPorts => 'No ports shared yet';

  @override
  String get mpWaitingForHost => 'Waiting for the host to share ports';

  @override
  String get mpLocal => 'Local ports';

  @override
  String get mpPluginFolder => 'Open multiplayer plugin folder';

  @override
  String get mpMissing => 'No multiplayer plugins found';

  @override
  String get mpInvalid =>
      'Check the manifests, executables and duplicate IDs for these plugins.';

  @override
  String get mpConfigError => 'Check the required fields and settings.';

  @override
  String get mpRuntimeError =>
      'The multiplayer engine could not start. Check the installation.';

  @override
  String get mpProtocolError => 'The plugin returned invalid data.';

  @override
  String get mpLaunchError =>
      'The multiplayer plugin failed to start or exited unexpectedly.';

  @override
  String get mpDisconnected => 'The room connection was lost.';

  @override
  String get mpTimeout => 'Connection timed out. Try again.';

  @override
  String get mpBindError =>
      'Could not bind the local game port. Check if it is in use.';

  @override
  String get mpInviteError => 'Invalid invite code for this connection method.';

  @override
  String get mpPortError =>
      'Check your port rules. Valid ports range from 1 to 65535.';

  @override
  String get mpClearHistoryMessage =>
      'Remove all session history? Saved room presets will still be available.';

  @override
  String mpError(String code) {
    return 'Multiplayer operation failed ($code)';
  }

  @override
  String get mpFriends => 'Invite friends';

  @override
  String get mpNoFriends => 'No friends yet';

  @override
  String get mpNoOnlineFriends => 'No friends online';

  @override
  String get mpFriendOnline => 'Online';

  @override
  String get mpFriendOffline => 'Offline';

  @override
  String get mpHideOffline => 'Hide offline friends';

  @override
  String get mpShowOffline => 'Show offline friends';

  @override
  String get mpSendInvite => 'Send invite code';

  @override
  String get mpSent => 'Sent';

  @override
  String get mpSendFailed => 'Could not send the invitation. Try again.';

  @override
  String get mpAccount => 'Multiplayer account';

  @override
  String get mpPlayerProfile => 'Player profile';

  @override
  String get mpSignedIn => 'Signed in';

  @override
  String get mpCheckingAccount => 'Checking sign-in status';

  @override
  String get mpAccountUnknown => 'Sign-in status unknown';

  @override
  String get mpPlayerNameInvalid =>
      'Enter a valid nickname of up to 256 bytes.';

  @override
  String get mpCheck => 'Check sign-in status';

  @override
  String get mpSignedOut => 'Signed out';

  @override
  String get mpLoginWait => 'Complete authorization in your browser';

  @override
  String get mpLoginOpen => 'Open authorization page';

  @override
  String get mpLoginError => 'Could not open the authorization page.';

  @override
  String get mpSaved => 'Multiplayer settings saved';

  @override
  String get mpSaveError => 'Could not save multiplayer settings.';

  @override
  String get mpRefresh => 'Refresh plugins';

  @override
  String get mpTrackExecutable => 'Choose a game executable to track';

  @override
  String get mpPluginHint =>
      'Put the plugin folder in the multiplayer plugin directory, then refresh. Run only trusted plugins.';

  @override
  String get mpTracking => 'Tracked apps';

  @override
  String get mpRefreshAccount => 'Refresh account';

  @override
  String mpPickerSelected(int count) {
    return 'Selected ($count)';
  }

  @override
  String mpPickerProcessInfo(int pid, String memory) {
    return 'PID $pid · $memory';
  }

  @override
  String mpPickerMappedTo(int port) {
    return 'Mapped to port $port';
  }

  @override
  String mpPickerTracking(String name) {
    return 'Tracking · $name';
  }

  @override
  String get mpShowCode => 'Show invite code';

  @override
  String get mpHideCode => 'Hide invite code';

  @override
  String get mpPluginManager => 'Manage multiplayer plugins';

  @override
  String get mpBuiltinPlugins => 'Built-in plugins';

  @override
  String get mpExternalPlugins => 'External plugins';

  @override
  String get mpNoExternalPlugins => 'No external plugins installed';

  @override
  String get mpInstallPlugin => 'Install plugin';

  @override
  String get mpDropPlugin => 'Drop a plugin ZIP or folder here to install it.';

  @override
  String get mpPluginId => 'Plugin ID';

  @override
  String get mpPluginEntry => 'Entry point';

  @override
  String get mpReleaseTag => 'Release tag';

  @override
  String get mpInstallGithub => 'Install from GitHub';

  @override
  String get mpInstallGithubHint =>
      'Enter a repository URL to download the Windows x64 plugin package from the latest stable release.';

  @override
  String get mpInstallZip => 'Choose a ZIP archive';

  @override
  String get mpInstallDirectory => 'Choose a plugin folder';

  @override
  String get mpInstallDirectoryHint =>
      'Select the folder containing plugin.toml.';

  @override
  String get mpInstallTrust =>
      'Plugins can run programs on your computer. Check the source and install only plugins you trust.';

  @override
  String get mpUpdatePlugin => 'Update plugin';

  @override
  String get mpUpdateWarning =>
      'This will replace all files in the plugin folder.';

  @override
  String get mpUninstallPlugin => 'Uninstall plugin';

  @override
  String get mpUninstallWarning =>
      'The plugin folder below and all its files will be deleted.';

  @override
  String get mpInstalled => 'Multiplayer plugin installed';

  @override
  String get mpUpdated => 'Multiplayer plugin updated';

  @override
  String get mpUninstalled => 'Multiplayer plugin uninstalled';

  @override
  String get mpPluginCurrent => 'This plugin is up to date';

  @override
  String get mpInvalidRepo => 'Enter a valid GitHub repository URL.';

  @override
  String get mpReleaseMissing =>
      'The latest stable release has no unique Windows x64 ZIP package. Download the package manually and install it locally.';

  @override
  String get mpDownloadFailed =>
      'Could not fetch the release or download the plugin. Check the repository URL and your connection.';

  @override
  String get mpGithubRateLimited =>
      'GitHub’s request limit has been reached. Try again later or download the Windows x64 ZIP from Releases and drop it onto the plugin manager.';

  @override
  String get mpPackageInvalid =>
      'Invalid package. Check plugin.toml, the language files, and the plugin entry point.';

  @override
  String get mpPluginConflict =>
      'The plugin ID or folder conflicts with an existing installation. Check the source and installation folder.';

  @override
  String get mpPluginLocked =>
      'Finish the current multiplayer task to manage plugins.';

  @override
  String get mpEmptyRoom => 'Start now and share ports from the lobby.';

  @override
  String get mpBrowse => 'Browse rooms';

  @override
  String get mpRecent => 'Recent sessions';

  @override
  String get mpAllHistory => 'Session history';

  @override
  String get mpNoHistory => 'No recent sessions';

  @override
  String get mpNoHistoryHint => 'Rooms appear here after you host or join.';

  @override
  String get mpRejoin => 'Join again';

  @override
  String get mpRehost => 'Host again';

  @override
  String get mpRemember => 'Save session history';

  @override
  String get mpPreferences => 'Preferences';

  @override
  String get mpConnection => 'Connection settings';

  @override
  String get mpLobbySettings => 'Room settings';

  @override
  String get mpMembers => 'Members';

  @override
  String get mpOwner => 'Host';

  @override
  String get mpMemberDetails => 'Member details';

  @override
  String get mpMemberCanChat => 'Supports room chat';

  @override
  String get mpMemberNoChat => 'Room chat unavailable';

  @override
  String get mpGuest => 'Guest';

  @override
  String get mpSelf => 'You';

  @override
  String get mpMemberGone => 'This player has left the room.';

  @override
  String get mpMemberId => 'Member ID';

  @override
  String get mpOpenProfile => 'Open profile';

  @override
  String get mpPluginVersion => 'Plugin version';

  @override
  String get mpKick => 'Kick';

  @override
  String get mpBan => 'Ban';

  @override
  String get mpUnban => 'Unban';

  @override
  String get mpBanList => 'Banned players';

  @override
  String get mpBanListEmpty => 'No one is banned from this room';

  @override
  String mpConfirmKick(String name) {
    return 'Remove $name from this room? They can rejoin.';
  }

  @override
  String mpConfirmBan(String name) {
    return 'Ban $name from this room? They will be removed and cannot rejoin with this identity until you lift the ban or close the room.';
  }

  @override
  String get mpKicked => 'The host removed you from the room.';

  @override
  String get mpBanned => 'The host has banned you from this room.';

  @override
  String get mpLinkRoute => 'Connection type';

  @override
  String get mpLinkDirect => 'Direct P2P';

  @override
  String get mpLinkRelay => 'Relay';

  @override
  String get mpLinkViaHost => 'Via host';

  @override
  String get mpLinkUnknown => 'Unknown route';

  @override
  String get mpLinkPing => 'Transport ping';

  @override
  String get mpEndToEnd => 'End-to-end RTT';

  @override
  String get mpProbeAll => 'Test latency to all members';

  @override
  String get mpProbe => 'Test latency';

  @override
  String get mpProbing => 'Testing…';

  @override
  String get mpProbeTimeout => 'Test timed out';

  @override
  String mpPingMs(int ms) {
    return 'Ping $ms ms';
  }

  @override
  String mpProbeMs(int ms) {
    return 'End-to-end $ms ms';
  }

  @override
  String get mpLinkLocal => 'Incoming quality';

  @override
  String get mpLinkRemote => 'Outgoing quality';

  @override
  String mpLinkMs(int ms) {
    return '$ms ms';
  }

  @override
  String mpLinkQuality(int value) {
    return '$value%';
  }

  @override
  String get mpChat => 'Room chat';

  @override
  String get mpMessage => 'Type a message';

  @override
  String get mpSend => 'Send';

  @override
  String get mpChatStart => 'Say hello to the room';

  @override
  String get mpLongMessage =>
      'The message is too long. Shorten it and try again.';

  @override
  String get mpEmptyLobby => 'No rooms available';

  @override
  String get mpFriendsRooms => 'Friends';

  @override
  String get mpPublicRooms => 'All rooms';

  @override
  String get mpRoomSearch => 'Search rooms or hosts';

  @override
  String get mpLocked => 'Password required';

  @override
  String get mpFull => 'Full';

  @override
  String get mpPickGame => 'Choose game';

  @override
  String get mpNoGame => 'No game selected';

  @override
  String get mpRoomUnavailable => 'This plugin is disabled or missing.';

  @override
  String get mpJoinHint => 'Enter invite code';

  @override
  String get mpEditPorts => 'Configure ports';

  @override
  String get mpExtraPorts => 'Extra ports';

  @override
  String get mpEditExtraPorts => 'Configure extra ports';

  @override
  String get mpHistoryDisabled => 'History is off';

  @override
  String get mpClearHistory => 'Clear session history';

  @override
  String get mpPreset => 'Room presets';

  @override
  String get mpPresetName => 'Preset name';

  @override
  String get mpNoneEnabled => 'Enable a plugin to get started';

  @override
  String get mpInviteNeeded => 'Enter an invite code for this session.';

  @override
  String get mpStatusBar => 'Show multiplayer status in the title bar';

  @override
  String get mpReturnRoom => 'Return to room';

  @override
  String get mpCoreSettings => 'Core settings';

  @override
  String get mpVirtualLan => 'Virtual LAN';

  @override
  String get mpAdapter => 'Virtual adapter';

  @override
  String get mpAdapterHint => 'MTU, subnet, game discovery and firewall';

  @override
  String get mpAdapterShared =>
      'These settings apply to all plugins that use this adapter, starting with the next session.';

  @override
  String mpAdapterMtu(int mtu) {
    return 'This plugin recommends an MTU of $mtu bytes.';
  }

  @override
  String get mpAdapterPorts =>
      'Separate ports or ranges from 1 to 65535 with commas. The tcp: and udp: prefixes are optional.';

  @override
  String get mpNoRelays => 'No relay locations available';

  @override
  String get mpPluginSettings => 'Plugin settings';

  @override
  String get mpJoinCode => 'Join by code';

  @override
  String get mpRoomSettings => 'Room settings';

  @override
  String get mpRememberRoom => 'Remember room settings';

  @override
  String get mpRememberPorts => 'Remember ports';

  @override
  String get mpRememberAll => 'All';

  @override
  String get mpRememberManual => 'Manual';

  @override
  String get mpRememberTracked => 'Tracked';

  @override
  String get mpRememberNone => 'Start empty';

  @override
  String get mpLibraryTrack => 'Auto-track the selected game';

  @override
  String get mpTrackMissing =>
      'Game executable not found yet. Select it manually in the port picker.';

  @override
  String get mpCheckingRelease => 'Checking the plugin release';

  @override
  String get mpCheckingPackage => 'Checking the plugin package';

  @override
  String get mpConfirmInstall => 'Waiting for installation confirmation';

  @override
  String get mpSessionEnded => 'Session ended';

  @override
  String get mpEndBeforeMaintenance =>
      'Leave the multiplayer room before continuing.';

  @override
  String get mpCopyInvite => 'Copy invite code';

  @override
  String mpPortChanges(int count) {
    return 'Sharing $count ports';
  }

  @override
  String get mpTrackSeconds => 'Tracking interval (s)';

  @override
  String get mpExcludeTCP => 'Exclude TCP ports';

  @override
  String get mpExcludeUDP => 'Exclude UDP ports';

  @override
  String get mpTrackNote =>
      'Global exclusions apply to tracked programs. Manual ports are still shared.';

  @override
  String get mpTrackSettings => 'Port tracking';

  @override
  String get mpAvatars => 'Show player avatars from plugins';

  @override
  String get mpInterface => 'Interface and history';

  @override
  String get mpAppearance => 'Room appearance';

  @override
  String get mpRoomBackground => 'Room background';

  @override
  String get mpGameArt => 'Game artwork';

  @override
  String get mpGameArtHint =>
      'Use the selected game’s artwork or Orbit when unavailable.';

  @override
  String get mpOrbit => 'Orbit';

  @override
  String get mpSunset => 'Sunset';

  @override
  String get mpPeaks => 'Peaks';

  @override
  String get mpNameplate => 'My nameplate';

  @override
  String get mpFrame => 'Avatar frame';

  @override
  String get mpRing => 'Halo';

  @override
  String get mpStarlight => 'Starlight';

  @override
  String get mpNameColor => 'Name and frame color';

  @override
  String get mpLocalAppearance => 'Only visible on this device.';

  @override
  String get mpNextRoom =>
      'Tracking and memory settings apply to the next room.';

  @override
  String get mpHideLocked => 'Hide password-protected rooms';

  @override
  String get mpHideFull => 'Hide full rooms';

  @override
  String get mpNoMatches => 'No matching rooms';

  @override
  String get mpNoPing => 'Unmeasured';

  @override
  String get mpMeasure => 'Measure relay latency';

  @override
  String get mpWaitingApproval => 'Awaiting approval';

  @override
  String get mpApprove => 'Approve';

  @override
  String get mpRemap => 'Change local port';

  @override
  String get mpRevoke => 'Revoke';

  @override
  String get mpLocalPort => 'Local port';

  @override
  String get mpRangeError => 'Check the numeric range.';

  @override
  String get mpRoomPluginInfo =>
      'Connection settings apply to the next session.';

  @override
  String get mpRoomPassword => 'Enter room password';

  @override
  String get mpAnonymous => 'Anonymous mode';

  @override
  String get mpMemberDivider => 'Resize member list';

  @override
  String get mpPortsDivider => 'Resize port panel';
}
