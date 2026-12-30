// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// No description provided for @kernelResidualKeySteam.
  ///
  /// In en, this message translates to:
  /// **'KeySteamTool / MoeGhost'**
  String get kernelResidualKeySteam;

  /// No description provided for @kernelResidualKeySteamDescription.
  ///
  /// In en, this message translates to:
  /// **'The wsock32.dll injection entry in the Steam directory (KeySteamTool / MoeGhost) conflicts with this kernel.'**
  String get kernelResidualKeySteamDescription;

  /// No description provided for @shortcutIconRefreshCache.
  ///
  /// In en, this message translates to:
  /// **'Refresh icon cache'**
  String get shortcutIconRefreshCache;

  /// No description provided for @shortcutIconCacheRefreshed.
  ///
  /// In en, this message translates to:
  /// **'Windows was asked to refresh its icon cache'**
  String get shortcutIconCacheRefreshed;

  /// No description provided for @shortcutIconInvalidSource.
  ///
  /// In en, this message translates to:
  /// **'Choose an existing local folder.'**
  String get shortcutIconInvalidSource;

  /// No description provided for @shortcutIconMetadataMissing.
  ///
  /// In en, this message translates to:
  /// **'Steam did not provide a valid game icon.'**
  String get shortcutIconMetadataMissing;

  /// No description provided for @shortcutIconChanged.
  ///
  /// In en, this message translates to:
  /// **'The shortcut changed. Scan again.'**
  String get shortcutIconChanged;

  /// No description provided for @shortcutIconInvalidSteamPath.
  ///
  /// In en, this message translates to:
  /// **'Set a valid Steam installation directory first.'**
  String get shortcutIconInvalidSteamPath;

  /// No description provided for @shortcutIconTitle.
  ///
  /// In en, this message translates to:
  /// **'Repair blank icons'**
  String get shortcutIconTitle;

  /// No description provided for @shortcutIconDescription.
  ///
  /// In en, this message translates to:
  /// **'Restore missing game shortcut icons'**
  String get shortcutIconDescription;

  /// No description provided for @shortcutIconChooseFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose scan folder'**
  String get shortcutIconChooseFolder;

  /// No description provided for @shortcutIconScan.
  ///
  /// In en, this message translates to:
  /// **'Scan shortcuts'**
  String get shortcutIconScan;

  /// No description provided for @shortcutIconRepair.
  ///
  /// In en, this message translates to:
  /// **'Repair selected icons'**
  String get shortcutIconRepair;

  /// No description provided for @shortcutIconInitial.
  ///
  /// In en, this message translates to:
  /// **'Scan a folder for Steam shortcuts'**
  String get shortcutIconInitial;

  /// No description provided for @shortcutIconNoIssues.
  ///
  /// In en, this message translates to:
  /// **'No shortcuts need repair'**
  String get shortcutIconNoIssues;

  /// No description provided for @shortcutIconMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing icon'**
  String get shortcutIconMissing;

  /// No description provided for @shortcutIconInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid icon'**
  String get shortcutIconInvalid;

  /// No description provided for @shortcutIconSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} to repair · {skipped} skipped'**
  String shortcutIconSummary(String count, String skipped);

  /// No description provided for @shortcutIconComplete.
  ///
  /// In en, this message translates to:
  /// **'Repaired {count}; failed {failed}'**
  String shortcutIconComplete(String count, String failed);

  /// No description provided for @shortcutIconRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Icons were saved, but the system icon cache could not be refreshed'**
  String get shortcutIconRefreshFailed;

  /// No description provided for @customStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Custom status'**
  String get customStatusTitle;

  /// No description provided for @customStatusDescription.
  ///
  /// In en, this message translates to:
  /// **'Customize your game status in the Steam friends list'**
  String get customStatusDescription;

  /// No description provided for @customStatusConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect Steam account'**
  String get customStatusConnect;

  /// No description provided for @customStatusNonSteam.
  ///
  /// In en, this message translates to:
  /// **'Non-Steam game'**
  String get customStatusNonSteam;

  /// No description provided for @customStatusOwnedApp.
  ///
  /// In en, this message translates to:
  /// **'Owned game'**
  String get customStatusOwnedApp;

  /// No description provided for @customStatusDisplayText.
  ///
  /// In en, this message translates to:
  /// **'Display text'**
  String get customStatusDisplayText;

  /// No description provided for @customStatusMode.
  ///
  /// In en, this message translates to:
  /// **'Status type'**
  String get customStatusMode;

  /// No description provided for @customStatusStart.
  ///
  /// In en, this message translates to:
  /// **'Go online and show status'**
  String get customStatusStart;

  /// No description provided for @customStatusUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update status'**
  String get customStatusUpdate;

  /// No description provided for @customStatusStop.
  ///
  /// In en, this message translates to:
  /// **'Stop status'**
  String get customStatusStop;

  /// No description provided for @customStatusActive.
  ///
  /// In en, this message translates to:
  /// **'Status sent'**
  String get customStatusActive;

  /// No description provided for @customStatusInactive.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get customStatusInactive;

  /// No description provided for @customStatusConnectFirst.
  ///
  /// In en, this message translates to:
  /// **'Connect an account first'**
  String get customStatusConnectFirst;

  /// No description provided for @customStatusSaveDraft.
  ///
  /// In en, this message translates to:
  /// **'Save draft'**
  String get customStatusSaveDraft;

  /// No description provided for @customStatusDraftSaved.
  ///
  /// In en, this message translates to:
  /// **'Draft saved'**
  String get customStatusDraftSaved;

  /// No description provided for @customStatusStarted.
  ///
  /// In en, this message translates to:
  /// **'Status sent'**
  String get customStatusStarted;

  /// No description provided for @customStatusStopped.
  ///
  /// In en, this message translates to:
  /// **'Custom status stopped'**
  String get customStatusStopped;

  /// No description provided for @customStatusHint.
  ///
  /// In en, this message translates to:
  /// **'Starting brings this session online in Steam Friends. To stay invisible, save a draft. Closing the panel keeps the status active. Stopping or quitting takes this session offline.'**
  String get customStatusHint;

  /// No description provided for @customStatusInvalidApp.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid AppID'**
  String get customStatusInvalidApp;

  /// No description provided for @customStatusTextRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter display text'**
  String get customStatusTextRequired;

  /// No description provided for @customStatusPlayingElsewhere.
  ///
  /// In en, this message translates to:
  /// **'This account is playing in another session. End that game first.'**
  String get customStatusPlayingElsewhere;

  /// No description provided for @customStatusLoginRequired.
  ///
  /// In en, this message translates to:
  /// **'No usable Steam session was found. Sign in to the Steam client first.'**
  String get customStatusLoginRequired;

  /// No description provided for @achievementOfflineReadOnly.
  ///
  /// In en, this message translates to:
  /// **'This item cannot be edited offline. Switch to online mode.'**
  String get achievementOfflineReadOnly;

  /// No description provided for @captionSteamRunning.
  ///
  /// In en, this message translates to:
  /// **'Steam is running. Click to restart'**
  String get captionSteamRunning;

  /// No description provided for @captionSteamStopped.
  ///
  /// In en, this message translates to:
  /// **'Steam is not running. Click to start'**
  String get captionSteamStopped;

  /// No description provided for @captionSteamBusy.
  ///
  /// In en, this message translates to:
  /// **'Working on Steam…'**
  String get captionSteamBusy;

  /// No description provided for @captionSteamStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read Steam process status'**
  String get captionSteamStatusFailed;

  /// No description provided for @achievementOfflineMode.
  ///
  /// In en, this message translates to:
  /// **'Offline editing'**
  String get achievementOfflineMode;

  /// No description provided for @achievementOnlineMode.
  ///
  /// In en, this message translates to:
  /// **'Online editing'**
  String get achievementOnlineMode;

  /// No description provided for @achievementOfflineSaved.
  ///
  /// In en, this message translates to:
  /// **'Local achievement files saved. Steam can read these changes after restarting.'**
  String get achievementOfflineSaved;

  /// No description provided for @achievementSaveLocal.
  ///
  /// In en, this message translates to:
  /// **'Save locally'**
  String get achievementSaveLocal;

  /// No description provided for @achievementOfflineSaveHint.
  ///
  /// In en, this message translates to:
  /// **'Updates the selected account\'s local achievement file, which Steam reads after restarting.'**
  String get achievementOfflineSaveHint;

  /// No description provided for @achievementUnknownState.
  ///
  /// In en, this message translates to:
  /// **'State unknown'**
  String get achievementUnknownState;

  /// No description provided for @achievementUnknownValue.
  ///
  /// In en, this message translates to:
  /// **'Value unknown'**
  String get achievementUnknownValue;

  /// No description provided for @achievementOfflineLoadHint.
  ///
  /// In en, this message translates to:
  /// **'Select a local Steam account. This game\'s achievement definitions are required; a missing state file is created only when you save.'**
  String get achievementOfflineLoadHint;

  /// No description provided for @achievementSwitchDiscardHint.
  ///
  /// In en, this message translates to:
  /// **'Switching games, edit modes or accounts discards unsaved achievement, time and statistic changes.'**
  String get achievementSwitchDiscardHint;

  /// No description provided for @achievementEditTime.
  ///
  /// In en, this message translates to:
  /// **'Edit unlock time'**
  String get achievementEditTime;

  /// No description provided for @achievementUnlockTime.
  ///
  /// In en, this message translates to:
  /// **'Unlock time'**
  String get achievementUnlockTime;

  /// No description provided for @achievementDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get achievementDate;

  /// No description provided for @achievementTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get achievementTime;

  /// No description provided for @achievementTimeFormatHint.
  ///
  /// In en, this message translates to:
  /// **'Enter local time as YYYY-MM-DD and HH:mm:ss.'**
  String get achievementTimeFormatHint;

  /// No description provided for @achievementInvalidTime.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid local date and time.'**
  String get achievementInvalidTime;

  /// No description provided for @achievementClearTime.
  ///
  /// In en, this message translates to:
  /// **'Clear time'**
  String get achievementClearTime;

  /// No description provided for @achievementNoTime.
  ///
  /// In en, this message translates to:
  /// **'Time not recorded'**
  String get achievementNoTime;

  /// No description provided for @achievementDateFormat.
  ///
  /// In en, this message translates to:
  /// **'YYYY-MM-DD'**
  String get achievementDateFormat;

  /// No description provided for @achievementTimeFormat.
  ///
  /// In en, this message translates to:
  /// **'HH:mm:ss'**
  String get achievementTimeFormat;

  /// No description provided for @customGroups.
  ///
  /// In en, this message translates to:
  /// **'Groups'**
  String get customGroups;

  /// No description provided for @createGroup.
  ///
  /// In en, this message translates to:
  /// **'New group'**
  String get createGroup;

  /// No description provided for @groupName.
  ///
  /// In en, this message translates to:
  /// **'Group name'**
  String get groupName;

  /// No description provided for @groupNameTaken.
  ///
  /// In en, this message translates to:
  /// **'This group name is already in use.'**
  String get groupNameTaken;

  /// No description provided for @addToGroup.
  ///
  /// In en, this message translates to:
  /// **'Add to group'**
  String get addToGroup;

  /// No description provided for @removeFromGroup.
  ///
  /// In en, this message translates to:
  /// **'Remove from group'**
  String get removeFromGroup;

  /// No description provided for @renameGroup.
  ///
  /// In en, this message translates to:
  /// **'Rename group'**
  String get renameGroup;

  /// No description provided for @deleteGroup.
  ///
  /// In en, this message translates to:
  /// **'Delete group'**
  String get deleteGroup;

  /// No description provided for @deleteGroupConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete the group “{name}”?'**
  String deleteGroupConfirm(String name);

  /// No description provided for @likedGroup.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get likedGroup;

  /// No description provided for @emptyGroup.
  ///
  /// In en, this message translates to:
  /// **'This group is empty'**
  String get emptyGroup;

  /// No description provided for @logFilterCount.
  ///
  /// In en, this message translates to:
  /// **'{label} {count}'**
  String logFilterCount(String label, int count);

  /// No description provided for @liveActivities.
  ///
  /// In en, this message translates to:
  /// **'Live Activities'**
  String get liveActivities;

  /// No description provided for @taskPanelStyle.
  ///
  /// In en, this message translates to:
  /// **'Task center style'**
  String get taskPanelStyle;

  /// No description provided for @modalBackdrop.
  ///
  /// In en, this message translates to:
  /// **'Modal backdrop'**
  String get modalBackdrop;

  /// No description provided for @modalBackdropBlurDescription.
  ///
  /// In en, this message translates to:
  /// **'Blur the content behind the task center, Live Activities and dialogs.'**
  String get modalBackdropBlurDescription;

  /// No description provided for @stackedCards.
  ///
  /// In en, this message translates to:
  /// **'Stacked cards'**
  String get stackedCards;

  /// No description provided for @taskSidebar.
  ///
  /// In en, this message translates to:
  /// **'Sidebar'**
  String get taskSidebar;

  /// No description provided for @expandedActivityCount.
  ///
  /// In en, this message translates to:
  /// **'Expanded in the title bar'**
  String get expandedActivityCount;

  /// No description provided for @liveActivityPosition.
  ///
  /// In en, this message translates to:
  /// **'{position} of {count}'**
  String liveActivityPosition(int position, int count);

  /// No description provided for @activityProgress.
  ///
  /// In en, this message translates to:
  /// **'{value}%'**
  String activityProgress(int value);

  /// No description provided for @steamActive.
  ///
  /// In en, this message translates to:
  /// **'Steam is running'**
  String get steamActive;

  /// No description provided for @steamInactive.
  ///
  /// In en, this message translates to:
  /// **'Steam is not running'**
  String get steamInactive;

  /// No description provided for @captionStatusChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking components'**
  String get captionStatusChecking;

  /// No description provided for @captionStatusReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Component check failed'**
  String get captionStatusReadFailed;

  /// No description provided for @captionKernelDetails.
  ///
  /// In en, this message translates to:
  /// **'Core: {status}'**
  String captionKernelDetails(String status);

  /// No description provided for @captionCloudDetails.
  ///
  /// In en, this message translates to:
  /// **'Cloud-save plugin: {status}'**
  String captionCloudDetails(String status);

  /// No description provided for @v38Configuration.
  ///
  /// In en, this message translates to:
  /// **'V38 configuration'**
  String get v38Configuration;

  /// No description provided for @v38SectionUserGeneral.
  ///
  /// In en, this message translates to:
  /// **'User settings'**
  String get v38SectionUserGeneral;

  /// No description provided for @v38SectionUserSaves.
  ///
  /// In en, this message translates to:
  /// **'Save settings'**
  String get v38SectionUserSaves;

  /// No description provided for @v38SectionAppGeneral.
  ///
  /// In en, this message translates to:
  /// **'Game settings'**
  String get v38SectionAppGeneral;

  /// No description provided for @v38SectionController.
  ///
  /// In en, this message translates to:
  /// **'Controller'**
  String get v38SectionController;

  /// No description provided for @onlineFixConfiguration.
  ///
  /// In en, this message translates to:
  /// **'OnlineFix configuration'**
  String get onlineFixConfiguration;

  /// No description provided for @onlineFixTranslateFields.
  ///
  /// In en, this message translates to:
  /// **'Show fields in the app language'**
  String get onlineFixTranslateFields;

  /// No description provided for @onlineFixShowRawFields.
  ///
  /// In en, this message translates to:
  /// **'Show original field names'**
  String get onlineFixShowRawFields;

  /// No description provided for @onlineFixSectionMain.
  ///
  /// In en, this message translates to:
  /// **'Main settings'**
  String get onlineFixSectionMain;

  /// No description provided for @onlineFixSectionMisc.
  ///
  /// In en, this message translates to:
  /// **'Other settings'**
  String get onlineFixSectionMisc;

  /// No description provided for @onlineFixSectionInterfaces.
  ///
  /// In en, this message translates to:
  /// **'Interfaces'**
  String get onlineFixSectionInterfaces;

  /// No description provided for @onlineFixSectionAchievements.
  ///
  /// In en, this message translates to:
  /// **'Achievements'**
  String get onlineFixSectionAchievements;

  /// No description provided for @onlineFixSectionDlc.
  ///
  /// In en, this message translates to:
  /// **'DLC'**
  String get onlineFixSectionDlc;

  /// No description provided for @onlineFixSectionHashes.
  ///
  /// In en, this message translates to:
  /// **'Hashes'**
  String get onlineFixSectionHashes;

  /// No description provided for @onlineFixFieldRealAppId.
  ///
  /// In en, this message translates to:
  /// **'Real AppID'**
  String get onlineFixFieldRealAppId;

  /// No description provided for @onlineFixFieldFakeAppId.
  ///
  /// In en, this message translates to:
  /// **'Override AppID'**
  String get onlineFixFieldFakeAppId;

  /// No description provided for @onlineFixFieldBuildId.
  ///
  /// In en, this message translates to:
  /// **'Build ID'**
  String get onlineFixFieldBuildId;

  /// No description provided for @onlineFixFieldInstallDir.
  ///
  /// In en, this message translates to:
  /// **'Installation directory'**
  String get onlineFixFieldInstallDir;

  /// No description provided for @onlineFixFieldUnlockAllDlc.
  ///
  /// In en, this message translates to:
  /// **'Unlock all DLC'**
  String get onlineFixFieldUnlockAllDlc;

  /// No description provided for @onlineFixFieldLanguage.
  ///
  /// In en, this message translates to:
  /// **'Game language'**
  String get onlineFixFieldLanguage;

  /// No description provided for @onlineFixFieldPurchaseUnixTime.
  ///
  /// In en, this message translates to:
  /// **'Purchase timestamp'**
  String get onlineFixFieldPurchaseUnixTime;

  /// No description provided for @onlineFixFieldEnableOverlay.
  ///
  /// In en, this message translates to:
  /// **'Enable in-game overlay'**
  String get onlineFixFieldEnableOverlay;

  /// No description provided for @onlineFixFieldExtraProtection.
  ///
  /// In en, this message translates to:
  /// **'Extra protection'**
  String get onlineFixFieldExtraProtection;

  /// No description provided for @onlineFixFieldPhotonIntegration.
  ///
  /// In en, this message translates to:
  /// **'Photon integration'**
  String get onlineFixFieldPhotonIntegration;

  /// No description provided for @onlineFixFieldEmulateTicket.
  ///
  /// In en, this message translates to:
  /// **'Emulate ticket'**
  String get onlineFixFieldEmulateTicket;

  /// No description provided for @onlineFixFieldSteamRemotePlay.
  ///
  /// In en, this message translates to:
  /// **'Steam Remote Play'**
  String get onlineFixFieldSteamRemotePlay;

  /// No description provided for @onlineFixInterfaceApps.
  ///
  /// In en, this message translates to:
  /// **'Apps'**
  String get onlineFixInterfaceApps;

  /// No description provided for @onlineFixInterfaceUser.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get onlineFixInterfaceUser;

  /// No description provided for @onlineFixInterfaceUtils.
  ///
  /// In en, this message translates to:
  /// **'Utilities'**
  String get onlineFixInterfaceUtils;

  /// No description provided for @onlineFixInterfaceStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get onlineFixInterfaceStorage;

  /// No description provided for @onlineFixInterfaceUserStats.
  ///
  /// In en, this message translates to:
  /// **'User statistics'**
  String get onlineFixInterfaceUserStats;

  /// No description provided for @onlineFixInterfaceFriends.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get onlineFixInterfaceFriends;

  /// No description provided for @onlineFixInterfaceUgc.
  ///
  /// In en, this message translates to:
  /// **'User-generated content'**
  String get onlineFixInterfaceUgc;

  /// No description provided for @onlineFixInterfaceInventory.
  ///
  /// In en, this message translates to:
  /// **'Inventory'**
  String get onlineFixInterfaceInventory;

  /// No description provided for @onlineFixInterfaceAppTicket.
  ///
  /// In en, this message translates to:
  /// **'App ticket'**
  String get onlineFixInterfaceAppTicket;

  /// No description provided for @onlineFixConfigurationSaved.
  ///
  /// In en, this message translates to:
  /// **'OnlineFix configuration saved'**
  String get onlineFixConfigurationSaved;

  /// No description provided for @onlineFixNoConfiguration.
  ///
  /// In en, this message translates to:
  /// **'No OnlineFix configuration found'**
  String get onlineFixNoConfiguration;

  /// No description provided for @onlineFixNoConfigurationHint.
  ///
  /// In en, this message translates to:
  /// **'This installation does not include OnlineFix.ini.'**
  String get onlineFixNoConfigurationHint;

  /// No description provided for @patchLanguagePresets.
  ///
  /// In en, this message translates to:
  /// **'Common languages'**
  String get patchLanguagePresets;

  /// No description provided for @onlineFixLanguageOverride.
  ///
  /// In en, this message translates to:
  /// **'Override game language'**
  String get onlineFixLanguageOverride;

  /// No description provided for @patchDropArchives.
  ///
  /// In en, this message translates to:
  /// **'Drop patch archives here'**
  String get patchDropArchives;

  /// No description provided for @patchLanguageManual.
  ///
  /// In en, this message translates to:
  /// **'Enter language code'**
  String get patchLanguageManual;

  /// No description provided for @patchLanguageSimplifiedChinese.
  ///
  /// In en, this message translates to:
  /// **'Simplified Chinese'**
  String get patchLanguageSimplifiedChinese;

  /// No description provided for @patchLanguageTraditionalChinese.
  ///
  /// In en, this message translates to:
  /// **'Traditional Chinese'**
  String get patchLanguageTraditionalChinese;

  /// No description provided for @patchLanguageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get patchLanguageEnglish;

  /// No description provided for @patchLanguageJapanese.
  ///
  /// In en, this message translates to:
  /// **'Japanese'**
  String get patchLanguageJapanese;

  /// No description provided for @patchLanguageKorean.
  ///
  /// In en, this message translates to:
  /// **'Korean'**
  String get patchLanguageKorean;

  /// No description provided for @patchLanguageFrench.
  ///
  /// In en, this message translates to:
  /// **'French'**
  String get patchLanguageFrench;

  /// No description provided for @patchLanguageGerman.
  ///
  /// In en, this message translates to:
  /// **'German'**
  String get patchLanguageGerman;

  /// No description provided for @patchLanguageSpanish.
  ///
  /// In en, this message translates to:
  /// **'Spanish'**
  String get patchLanguageSpanish;

  /// No description provided for @patchLanguageRussian.
  ///
  /// In en, this message translates to:
  /// **'Russian'**
  String get patchLanguageRussian;

  /// No description provided for @patchLanguagePortuguese.
  ///
  /// In en, this message translates to:
  /// **'Portuguese'**
  String get patchLanguagePortuguese;

  /// No description provided for @patchLanguageBrazilian.
  ///
  /// In en, this message translates to:
  /// **'Portuguese (Brazil)'**
  String get patchLanguageBrazilian;

  /// No description provided for @v38ConfigurationFile.
  ///
  /// In en, this message translates to:
  /// **'Configuration file'**
  String get v38ConfigurationFile;

  /// No description provided for @v38UseCurrentAccount.
  ///
  /// In en, this message translates to:
  /// **'Write current Steam account'**
  String get v38UseCurrentAccount;

  /// No description provided for @v38WriteAccountOnInstall.
  ///
  /// In en, this message translates to:
  /// **'Write current Steam user information'**
  String get v38WriteAccountOnInstall;

  /// No description provided for @v38AccountWriteHint.
  ///
  /// In en, this message translates to:
  /// **'Writes the nickname to account_name and SteamID64 to account_steamid in configs.user.ini.'**
  String get v38AccountWriteHint;

  /// No description provided for @v38AccountWritten.
  ///
  /// In en, this message translates to:
  /// **'Current Steam user information written'**
  String get v38AccountWritten;

  /// No description provided for @v38ConfigurationSaved.
  ///
  /// In en, this message translates to:
  /// **'V38 configuration saved'**
  String get v38ConfigurationSaved;

  /// No description provided for @v38NoConfiguration.
  ///
  /// In en, this message translates to:
  /// **'No V38 configuration files found'**
  String get v38NoConfiguration;

  /// No description provided for @v38NoConfigurationHint.
  ///
  /// In en, this message translates to:
  /// **'This installation does not include configs.user.ini or configs.app.ini.'**
  String get v38NoConfigurationHint;

  /// No description provided for @v38NoUserConfiguration.
  ///
  /// In en, this message translates to:
  /// **'This installation plan has no writable configs.user.ini.'**
  String get v38NoUserConfiguration;

  /// No description provided for @cloudGameFiles.
  ///
  /// In en, this message translates to:
  /// **'{count} files · {size}'**
  String cloudGameFiles(int count, String size);

  /// No description provided for @cloudViewFiles.
  ///
  /// In en, this message translates to:
  /// **'View files'**
  String get cloudViewFiles;

  /// No description provided for @cloudCollapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse'**
  String get cloudCollapse;

  /// No description provided for @cloudCacheReset.
  ///
  /// In en, this message translates to:
  /// **'Reset local CloudRedirect cache'**
  String get cloudCacheReset;

  /// No description provided for @cloudCacheResetDescription.
  ///
  /// In en, this message translates to:
  /// **'Delete the plugin\'s local cache. The provider will synchronize again the next time Steam starts.'**
  String get cloudCacheResetDescription;

  /// No description provided for @cloudCacheResetConfirm.
  ///
  /// In en, this message translates to:
  /// **'The cache directories below will be cleared, including local changes that have not been uploaded. Plugin settings, provider repositories and cloud files are kept. Synchronization resumes the next time Steam starts.'**
  String get cloudCacheResetConfirm;

  /// No description provided for @cloudCacheResetComplete.
  ///
  /// In en, this message translates to:
  /// **'Local cache reset. Synchronization resumes the next time Steam starts.'**
  String get cloudCacheResetComplete;

  /// No description provided for @cloudCacheResetPathInvalid.
  ///
  /// In en, this message translates to:
  /// **'Configure a valid Steam or core directory first.'**
  String get cloudCacheResetPathInvalid;

  /// No description provided for @cloudCacheResetPathChanged.
  ///
  /// In en, this message translates to:
  /// **'The runtime directory changed. Review the cache reset again.'**
  String get cloudCacheResetPathChanged;

  /// No description provided for @cloudCacheResetLinkedPath.
  ///
  /// In en, this message translates to:
  /// **'The cache path contains a link and cannot be reset.'**
  String get cloudCacheResetLinkedPath;

  /// No description provided for @cloudCacheResetStorageOverlap.
  ///
  /// In en, this message translates to:
  /// **'The cache directory overlaps a storage folder and cannot be reset.'**
  String get cloudCacheResetStorageOverlap;

  /// The native name of this language, shown in the language picker.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageName;

  /// No description provided for @quickStartBrand.
  ///
  /// In en, this message translates to:
  /// **'FlSteamLua'**
  String get quickStartBrand;

  /// No description provided for @quickStart.
  ///
  /// In en, this message translates to:
  /// **'Quick start'**
  String get quickStart;

  /// No description provided for @quickStartBasics.
  ///
  /// In en, this message translates to:
  /// **'Language & theme'**
  String get quickStartBasics;

  /// No description provided for @quickStartConnection.
  ///
  /// In en, this message translates to:
  /// **'Steam & downloads'**
  String get quickStartConnection;

  /// No description provided for @quickStartComponents.
  ///
  /// In en, this message translates to:
  /// **'Install components'**
  String get quickStartComponents;

  /// No description provided for @quickStartContent.
  ///
  /// In en, this message translates to:
  /// **'Content & start'**
  String get quickStartContent;

  /// No description provided for @setupTitle.
  ///
  /// In en, this message translates to:
  /// **'Core & plugins'**
  String get setupTitle;

  /// No description provided for @setupAll.
  ///
  /// In en, this message translates to:
  /// **'Set up automatically'**
  String get setupAll;

  /// No description provided for @setupAllConfirm.
  ///
  /// In en, this message translates to:
  /// **'Install the latest OpenSteamTool core and CloudRedirect plugin and enable them? Steam Cloud 760 will be selected when supported; otherwise your current storage settings will be kept. Existing core files are backed up before replacement.'**
  String get setupAllConfirm;

  /// No description provided for @setupSteam760Skipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped: not supported by this plugin'**
  String get setupSteam760Skipped;

  /// No description provided for @setupProgress.
  ///
  /// In en, this message translates to:
  /// **'{completed} of {total} completed'**
  String setupProgress(int completed, int total);

  /// No description provided for @setupCloudEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable cloud saves'**
  String get setupCloudEnable;

  /// No description provided for @setupAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Core settings & maintenance'**
  String get setupAdvanced;

  /// No description provided for @setupSteam.
  ///
  /// In en, this message translates to:
  /// **'Steam'**
  String get setupSteam;

  /// No description provided for @setupStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get setupStorage;

  /// No description provided for @setupReady.
  ///
  /// In en, this message translates to:
  /// **'Configured'**
  String get setupReady;

  /// No description provided for @setupRunning.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get setupRunning;

  /// No description provided for @setupPending.
  ///
  /// In en, this message translates to:
  /// **'Not configured'**
  String get setupPending;

  /// Error shown when another kernel setup operation is active.
  ///
  /// In en, this message translates to:
  /// **'Setup is in progress.'**
  String get setupBusy;

  /// Error shown when a setup step's prerequisites are incomplete.
  ///
  /// In en, this message translates to:
  /// **'Complete the preceding setup steps first.'**
  String get setupPrerequisiteRequired;

  /// Error shown when verification finds a setup step incomplete.
  ///
  /// In en, this message translates to:
  /// **'This step could not be confirmed. Check its status and retry.'**
  String get setupStepIncomplete;

  /// Error shown when no kernel release can be found during setup.
  ///
  /// In en, this message translates to:
  /// **'No installable core release was found.'**
  String get setupNoKernelRelease;

  /// No description provided for @steamPurification.
  ///
  /// In en, this message translates to:
  /// **'Purify Steam'**
  String get steamPurification;

  /// No description provided for @steamPurificationDescription.
  ///
  /// In en, this message translates to:
  /// **'Clean client files and tool remnants while keeping games, saves and Lua scripts. Restore installed components and restart Steam to update.'**
  String get steamPurificationDescription;

  /// No description provided for @steamPurificationConfirm.
  ///
  /// In en, this message translates to:
  /// **'Steam will close. Client files, other tools and unprotected custom files in its installation folder will be deleted without a backup. Games, user data, account records, Lua scripts and configured cloud-save folders will be kept. Installed OpenSteamTool and CloudRedirect components will be restored, and Steam updates will be allowed before it restarts. Make sure Steam can connect to the network. Continue?'**
  String get steamPurificationConfirm;

  /// No description provided for @steamPurificationStart.
  ///
  /// In en, this message translates to:
  /// **'Purify'**
  String get steamPurificationStart;

  /// No description provided for @steamPurificationCleaning.
  ///
  /// In en, this message translates to:
  /// **'Cleaning Steam client files and tool remnants'**
  String get steamPurificationCleaning;

  /// No description provided for @steamPurificationRestoring.
  ///
  /// In en, this message translates to:
  /// **'Restoring the installed core and plugin'**
  String get steamPurificationRestoring;

  /// No description provided for @steamPurificationCompleted.
  ///
  /// In en, this message translates to:
  /// **'Purification finished: {deleted} removed, {skipped} skipped. Steam has been launched to update the client.'**
  String steamPurificationCompleted(int deleted, int skipped);

  /// No description provided for @steamPurificationInvalidDirectory.
  ///
  /// In en, this message translates to:
  /// **'Choose a regular Steam installation folder containing steam.exe. Linked folders and system roots cannot be purified.'**
  String get steamPurificationInvalidDirectory;

  /// No description provided for @steamPurificationRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not restore the installed core or plugin. Steam has not been restarted. Check the task log before reinstalling the affected component.'**
  String get steamPurificationRestoreFailed;

  /// GitHub mirror selection that probes available public download sources.
  ///
  /// In en, this message translates to:
  /// **'Smart (default)'**
  String get githubMirrorSmart;

  /// Explains automatic GitHub mirror selection.
  ///
  /// In en, this message translates to:
  /// **'Available only when the effective request does not use a proxy (Dart proxy is Direct, or System mode has no enabled Windows system proxy), no active VPN virtual adapter is detected, and the public IP is in China. It probes direct GitHub, preset mirrors, and the custom mirror concurrently, then uses the fastest source. Later downloads reuse the last best source until a failed or slow download clears it for a fresh probe. Other conditions connect to GitHub directly while still following the Dart proxy above.'**
  String get githubMirrorSmartDescription;

  /// No description provided for @quickStartSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip setup'**
  String get quickStartSkip;

  /// No description provided for @quickStartBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get quickStartBack;

  /// No description provided for @quickStartNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get quickStartNext;

  /// No description provided for @quickStartEnter.
  ///
  /// In en, this message translates to:
  /// **'Enter app'**
  String get quickStartEnter;

  /// No description provided for @quickStartSources.
  ///
  /// In en, this message translates to:
  /// **'{count} configured sources enabled'**
  String quickStartSources(int count);

  /// No description provided for @quickStartStep.
  ///
  /// In en, this message translates to:
  /// **'{current} / {total}'**
  String quickStartStep(int current, int total);

  /// No description provided for @updateKeySubscriptions.
  ///
  /// In en, this message translates to:
  /// **'Update key subscriptions'**
  String get updateKeySubscriptions;

  /// No description provided for @keyCacheUpdateDepotSummary.
  ///
  /// In en, this message translates to:
  /// **'Depot keys: {total} total, {added} added, {removed} removed, {changed} changed'**
  String keyCacheUpdateDepotSummary(
    int total,
    int added,
    int removed,
    int changed,
  );

  /// No description provided for @keyCacheUpdateTokenSummary.
  ///
  /// In en, this message translates to:
  /// **'App tokens: {total} total, {added} added, {removed} removed, {changed} changed'**
  String keyCacheUpdateTokenSummary(
    int total,
    int added,
    int removed,
    int changed,
  );

  /// No description provided for @keyCacheUpdateSkippedSummary.
  ///
  /// In en, this message translates to:
  /// **'Skipped invalid entries: {depots} depot keys, {tokens} app tokens'**
  String keyCacheUpdateSkippedSummary(int depots, int tokens);

  /// No description provided for @launch.
  ///
  /// In en, this message translates to:
  /// **'Launch {value1}'**
  String launch(String value1);

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop {value1}'**
  String stop(String value1);

  /// No description provided for @deleteLuaRecord.
  ///
  /// In en, this message translates to:
  /// **'Delete Lua?'**
  String get deleteLuaRecord;

  /// No description provided for @onlyThisLuaFileWillBeDeletedTheGameStaysInstalled.
  ///
  /// In en, this message translates to:
  /// **'Only this Lua file will be deleted. The game stays installed.'**
  String get onlyThisLuaFileWillBeDeletedTheGameStaysInstalled;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @deleteLuaRecord2.
  ///
  /// In en, this message translates to:
  /// **'Delete Lua'**
  String get deleteLuaRecord2;

  /// No description provided for @unfavorite.
  ///
  /// In en, this message translates to:
  /// **'Unfavorite'**
  String get unfavorite;

  /// No description provided for @favorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get favorite;

  /// No description provided for @manage.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get manage;

  /// No description provided for @manageSaves.
  ///
  /// In en, this message translates to:
  /// **'Manage saves'**
  String get manageSaves;

  /// No description provided for @manageAchievements.
  ///
  /// In en, this message translates to:
  /// **'Manage achievements'**
  String get manageAchievements;

  /// No description provided for @trainers.
  ///
  /// In en, this message translates to:
  /// **'Trainers'**
  String get trainers;

  /// No description provided for @onlineFixes.
  ///
  /// In en, this message translates to:
  /// **'Online fixes'**
  String get onlineFixes;

  /// No description provided for @dlcAnalysis.
  ///
  /// In en, this message translates to:
  /// **'DLC management'**
  String get dlcAnalysis;

  /// No description provided for @keySubscriptionsOfflineLua.
  ///
  /// In en, this message translates to:
  /// **'Get Lua / manifests'**
  String get keySubscriptionsOfflineLua;

  /// No description provided for @installOrRestorePatches.
  ///
  /// In en, this message translates to:
  /// **'Install or restore patches'**
  String get installOrRestorePatches;

  /// No description provided for @extractAccountGameData.
  ///
  /// In en, this message translates to:
  /// **'Extract account game data'**
  String get extractAccountGameData;

  /// No description provided for @running.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get running;

  /// No description provided for @installed.
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get installed;

  /// No description provided for @luaConfigured.
  ///
  /// In en, this message translates to:
  /// **'Lua configured'**
  String get luaConfigured;

  /// No description provided for @luaDisabled.
  ///
  /// In en, this message translates to:
  /// **'Lua disabled'**
  String get luaDisabled;

  /// No description provided for @accountOwnsThisGame.
  ///
  /// In en, this message translates to:
  /// **'Account owns this game'**
  String get accountOwnsThisGame;

  /// No description provided for @notOwnedByAccount.
  ///
  /// In en, this message translates to:
  /// **'Not owned by account'**
  String get notOwnedByAccount;

  /// No description provided for @ownershipUnknown.
  ///
  /// In en, this message translates to:
  /// **'Ownership unknown'**
  String get ownershipUnknown;

  /// No description provided for @stopGame.
  ///
  /// In en, this message translates to:
  /// **'Stop game'**
  String get stopGame;

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @onlineLaunch.
  ///
  /// In en, this message translates to:
  /// **'Launch online'**
  String get onlineLaunch;

  /// No description provided for @onlineLaunchOptions.
  ///
  /// In en, this message translates to:
  /// **'Online launch options'**
  String get onlineLaunchOptions;

  /// No description provided for @onlineFixOnly.
  ///
  /// In en, this message translates to:
  /// **'Online launch (-onlinefix)'**
  String get onlineFixOnly;

  /// No description provided for @onlineFixWithRealAppId.
  ///
  /// In en, this message translates to:
  /// **'Online launch (-onlinefix -realappid)'**
  String get onlineFixWithRealAppId;

  /// No description provided for @otherLaunchMethods.
  ///
  /// In en, this message translates to:
  /// **'Other launch methods'**
  String get otherLaunchMethods;

  /// No description provided for @gameLaunchModes.
  ///
  /// In en, this message translates to:
  /// **'Launch methods'**
  String get gameLaunchModes;

  /// No description provided for @defaultGameLaunchMethod.
  ///
  /// In en, this message translates to:
  /// **'Default game launch method'**
  String get defaultGameLaunchMethod;

  /// No description provided for @gameLaunchModeSteam.
  ///
  /// In en, this message translates to:
  /// **'Steam launch'**
  String get gameLaunchModeSteam;

  /// No description provided for @gameLaunchModeSteamReady.
  ///
  /// In en, this message translates to:
  /// **'Steam ready, then launch program'**
  String get gameLaunchModeSteamReady;

  /// No description provided for @gameLaunchModeExecutableOnly.
  ///
  /// In en, this message translates to:
  /// **'Program only'**
  String get gameLaunchModeExecutableOnly;

  /// No description provided for @gameLaunchModeGoldbergLan.
  ///
  /// In en, this message translates to:
  /// **'Goldberg LAN play'**
  String get gameLaunchModeGoldbergLan;

  /// No description provided for @gameLaunchModeGoldbergLanDescription.
  ///
  /// In en, this message translates to:
  /// **'Restores files on game exit'**
  String get gameLaunchModeGoldbergLanDescription;

  /// No description provided for @gameLaunchLanRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not restore the temporary Goldberg patch. Close the game and check the files before launching again.'**
  String get gameLaunchLanRestoreFailed;

  /// No description provided for @gameLaunchModeSteamDescription.
  ///
  /// In en, this message translates to:
  /// **'Let Steam queue the launch and pass its configured arguments.'**
  String get gameLaunchModeSteamDescription;

  /// No description provided for @gameLaunchModeSteamReadyDescription.
  ///
  /// In en, this message translates to:
  /// **'Start Steam, wait for the client to become ready, then run the game program directly.'**
  String get gameLaunchModeSteamReadyDescription;

  /// No description provided for @gameLaunchModeExecutableOnlyDescription.
  ///
  /// In en, this message translates to:
  /// **'Run the game program directly without starting or checking Steam.'**
  String get gameLaunchModeExecutableOnlyDescription;

  /// No description provided for @steamNotReady.
  ///
  /// In en, this message translates to:
  /// **'Steam did not finish starting or signing in within the time limit.'**
  String get steamNotReady;

  /// No description provided for @gameExecutableMissing.
  ///
  /// In en, this message translates to:
  /// **'The game executable could not be found for direct launch.'**
  String get gameExecutableMissing;

  /// No description provided for @gameLaunchInvalidExecutable.
  ///
  /// In en, this message translates to:
  /// **'The launch option contains an invalid executable path.'**
  String get gameLaunchInvalidExecutable;

  /// No description provided for @gameLaunchInvalidArguments.
  ///
  /// In en, this message translates to:
  /// **'The launch option contains invalid command-line arguments.'**
  String get gameLaunchInvalidArguments;

  /// No description provided for @installWithSteam.
  ///
  /// In en, this message translates to:
  /// **'Install with Steam'**
  String get installWithSteam;

  /// No description provided for @getLuaManifests.
  ///
  /// In en, this message translates to:
  /// **'Get Lua / manifests'**
  String get getLuaManifests;

  /// No description provided for @addToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Add to Lua library'**
  String get addToLibrary;

  /// No description provided for @openGameFolder.
  ///
  /// In en, this message translates to:
  /// **'Open game folder'**
  String get openGameFolder;

  /// No description provided for @playtime.
  ///
  /// In en, this message translates to:
  /// **'Playtime'**
  String get playtime;

  /// No description provided for @playtimeHours.
  ///
  /// In en, this message translates to:
  /// **'{hours} hours'**
  String playtimeHours(String hours);

  /// No description provided for @minutes.
  ///
  /// In en, this message translates to:
  /// **'{playtimeMinutes} minutes'**
  String minutes(String playtimeMinutes);

  /// No description provided for @lastPlayed.
  ///
  /// In en, this message translates to:
  /// **'Last played'**
  String get lastPlayed;

  /// No description provided for @notRecorded.
  ///
  /// In en, this message translates to:
  /// **'Not recorded'**
  String get notRecorded;

  /// No description provided for @diskSpace.
  ///
  /// In en, this message translates to:
  /// **'Disk space'**
  String get diskSpace;

  /// No description provided for @storePrice.
  ///
  /// In en, this message translates to:
  /// **'Store price'**
  String get storePrice;

  /// No description provided for @achievements.
  ///
  /// In en, this message translates to:
  /// **'Achievements'**
  String get achievements;

  /// No description provided for @viewAndManageGameAchievements.
  ///
  /// In en, this message translates to:
  /// **'View and manage game achievements'**
  String get viewAndManageGameAchievements;

  /// No description provided for @cloudSaves.
  ///
  /// In en, this message translates to:
  /// **'Cloud saves'**
  String get cloudSaves;

  /// No description provided for @backUpSyncAndRestoreProgress.
  ///
  /// In en, this message translates to:
  /// **'View save locations and backups'**
  String get backUpSyncAndRestoreProgress;

  /// No description provided for @luaRecord.
  ///
  /// In en, this message translates to:
  /// **'Lua record'**
  String get luaRecord;

  /// No description provided for @enabledTakesEffectAfterRestartingSteam.
  ///
  /// In en, this message translates to:
  /// **'Enabled; the core can reload this Lua automatically'**
  String get enabledTakesEffectAfterRestartingSteam;

  /// No description provided for @disabledFileIsPreserved.
  ///
  /// In en, this message translates to:
  /// **'Disabled; file is preserved'**
  String get disabledFileIsPreserved;

  /// No description provided for @changeLuaState.
  ///
  /// In en, this message translates to:
  /// **'Change Lua state'**
  String get changeLuaState;

  /// No description provided for @aboutThisGame.
  ///
  /// In en, this message translates to:
  /// **'About this game'**
  String get aboutThisGame;

  /// No description provided for @steamStore.
  ///
  /// In en, this message translates to:
  /// **'Steam store'**
  String get steamStore;

  /// No description provided for @gameArtwork.
  ///
  /// In en, this message translates to:
  /// **'Artwork'**
  String get gameArtwork;

  /// No description provided for @gameArtworkHero.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get gameArtworkHero;

  /// No description provided for @gameArtworkPortrait.
  ///
  /// In en, this message translates to:
  /// **'Portrait cover'**
  String get gameArtworkPortrait;

  /// No description provided for @gameArtworkHeader.
  ///
  /// In en, this message translates to:
  /// **'Landscape cover'**
  String get gameArtworkHeader;

  /// No description provided for @gameArtworkLogo.
  ///
  /// In en, this message translates to:
  /// **'Logo'**
  String get gameArtworkLogo;

  /// No description provided for @gameArtworkEmpty.
  ///
  /// In en, this message translates to:
  /// **'No library artwork is available'**
  String get gameArtworkEmpty;

  /// No description provided for @gameLocalOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get gameLocalOverview;

  /// No description provided for @gameLocalVersions.
  ///
  /// In en, this message translates to:
  /// **'Builds'**
  String get gameLocalVersions;

  /// No description provided for @gameLocalDepots.
  ///
  /// In en, this message translates to:
  /// **'Depots'**
  String get gameLocalDepots;

  /// No description provided for @gameLocalApplication.
  ///
  /// In en, this message translates to:
  /// **'App info'**
  String get gameLocalApplication;

  /// No description provided for @gameLocalLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest build'**
  String get gameLocalLatest;

  /// No description provided for @gameLocalInstalled.
  ///
  /// In en, this message translates to:
  /// **'Local build'**
  String get gameLocalInstalled;

  /// No description provided for @gameLocalBuild.
  ///
  /// In en, this message translates to:
  /// **'Build updated'**
  String get gameLocalBuild;

  /// No description provided for @gameLocalBranch.
  ///
  /// In en, this message translates to:
  /// **'Branch'**
  String get gameLocalBranch;

  /// No description provided for @gameLocalUpdated.
  ///
  /// In en, this message translates to:
  /// **'Branch updated'**
  String get gameLocalUpdated;

  /// No description provided for @gameLocalInstalledManifest.
  ///
  /// In en, this message translates to:
  /// **'Local manifest'**
  String get gameLocalInstalledManifest;

  /// No description provided for @gameLocalLatestManifest.
  ///
  /// In en, this message translates to:
  /// **'Branch manifest'**
  String get gameLocalLatestManifest;

  /// No description provided for @gameLocalVersionMatches.
  ///
  /// In en, this message translates to:
  /// **'Matches'**
  String get gameLocalVersionMatches;

  /// No description provided for @gameLocalVersionDiffers.
  ///
  /// In en, this message translates to:
  /// **'Different'**
  String get gameLocalVersionDiffers;

  /// No description provided for @gameLocalUpdateUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No build published for this branch'**
  String get gameLocalUpdateUnavailable;

  /// No description provided for @gameLocalSharedDepot.
  ///
  /// In en, this message translates to:
  /// **'Shared by AppID {id}'**
  String gameLocalSharedDepot(int id);

  /// No description provided for @gameLocalDlcDepot.
  ///
  /// In en, this message translates to:
  /// **'DLC {id}'**
  String gameLocalDlcDepot(int id);

  /// No description provided for @gameDepotId.
  ///
  /// In en, this message translates to:
  /// **'Depot {id}'**
  String gameDepotId(int id);

  /// No description provided for @gameLocalNoDepots.
  ///
  /// In en, this message translates to:
  /// **'No depot information available'**
  String get gameLocalNoDepots;

  /// No description provided for @gameLocalMetadataError.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh SteamCMD data'**
  String get gameLocalMetadataError;

  /// No description provided for @gameLocalDataUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No game information available'**
  String get gameLocalDataUnavailable;

  /// No description provided for @gameLocalManifestError.
  ///
  /// In en, this message translates to:
  /// **'Could not read the local installation manifest'**
  String get gameLocalManifestError;

  /// No description provided for @gameLocalCached.
  ///
  /// In en, this message translates to:
  /// **'Showing cached data'**
  String get gameLocalCached;

  /// No description provided for @gameLocalLocation.
  ///
  /// In en, this message translates to:
  /// **'Local files'**
  String get gameLocalLocation;

  /// No description provided for @gameLocalTargetBuild.
  ///
  /// In en, this message translates to:
  /// **'Target build'**
  String get gameLocalTargetBuild;

  /// No description provided for @gameLocalChangeNumber.
  ///
  /// In en, this message translates to:
  /// **'Change number'**
  String get gameLocalChangeNumber;

  /// No description provided for @gameLocalBranchPassword.
  ///
  /// In en, this message translates to:
  /// **'Password required'**
  String get gameLocalBranchPassword;

  /// No description provided for @gameLocalNoBranches.
  ///
  /// In en, this message translates to:
  /// **'No published branches'**
  String get gameLocalNoBranches;

  /// No description provided for @gameLocalComparison.
  ///
  /// In en, this message translates to:
  /// **'Build comparison'**
  String get gameLocalComparison;

  /// No description provided for @gameLocalBranchList.
  ///
  /// In en, this message translates to:
  /// **'Branches'**
  String get gameLocalBranchList;

  /// No description provided for @gameLocalBranchMatch.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get gameLocalBranchMatch;

  /// No description provided for @gameLocalBranchDifferent.
  ///
  /// In en, this message translates to:
  /// **'Builds differ'**
  String get gameLocalBranchDifferent;

  /// No description provided for @gameLocalSizeBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Installed content'**
  String get gameLocalSizeBreakdown;

  /// No description provided for @gameLocalMain.
  ///
  /// In en, this message translates to:
  /// **'Base game'**
  String get gameLocalMain;

  /// No description provided for @gameLocalOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get gameLocalOther;

  /// No description provided for @gameLocalInstalledCount.
  ///
  /// In en, this message translates to:
  /// **'{count} installed depots'**
  String gameLocalInstalledCount(int count);

  /// No description provided for @gameLocalManifestMatch.
  ///
  /// In en, this message translates to:
  /// **'{matched} of {count} comparable manifests match'**
  String gameLocalManifestMatch(int matched, int count);

  /// No description provided for @gameLocalPinnedManifest.
  ///
  /// In en, this message translates to:
  /// **'Lua pin'**
  String get gameLocalPinnedManifest;

  /// No description provided for @gameLocalPinsError.
  ///
  /// In en, this message translates to:
  /// **'Could not read pinned manifests'**
  String get gameLocalPinsError;

  /// No description provided for @gameLocalDownload.
  ///
  /// In en, this message translates to:
  /// **'Download size'**
  String get gameLocalDownload;

  /// No description provided for @gameLocalDepotSize.
  ///
  /// In en, this message translates to:
  /// **'Unpacked size'**
  String get gameLocalDepotSize;

  /// No description provided for @gameLocalCheckBranch.
  ///
  /// In en, this message translates to:
  /// **'View manifests'**
  String get gameLocalCheckBranch;

  /// No description provided for @gameLocalOnly.
  ///
  /// In en, this message translates to:
  /// **'Local only'**
  String get gameLocalOnly;

  /// No description provided for @gameLocalUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Not published'**
  String get gameLocalUnavailable;

  /// No description provided for @gameLocalNoDlc.
  ///
  /// In en, this message translates to:
  /// **'No DLC listed'**
  String get gameLocalNoDlc;

  /// No description provided for @gameLocalDlcCount.
  ///
  /// In en, this message translates to:
  /// **'{count} add-ons'**
  String gameLocalDlcCount(int count);

  /// No description provided for @gameLocalShared.
  ///
  /// In en, this message translates to:
  /// **'Shared'**
  String get gameLocalShared;

  /// No description provided for @gameSteamReviews.
  ///
  /// In en, this message translates to:
  /// **'Positive reviews'**
  String get gameSteamReviews;

  /// No description provided for @gameSteamDeck.
  ///
  /// In en, this message translates to:
  /// **'Steam Deck'**
  String get gameSteamDeck;

  /// No description provided for @gameDeckSupport.
  ///
  /// In en, this message translates to:
  /// **'{rating, select, verified{Verified} playable{Playable} unsupported{Unsupported} other{Unknown}}'**
  String gameDeckSupport(String rating);

  /// No description provided for @gameIdCopied.
  ///
  /// In en, this message translates to:
  /// **'AppID copied'**
  String get gameIdCopied;

  /// No description provided for @storeAddGame.
  ///
  /// In en, this message translates to:
  /// **'Add to library'**
  String get storeAddGame;

  /// No description provided for @storeMediaPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous media'**
  String get storeMediaPrevious;

  /// No description provided for @storeMediaNext.
  ///
  /// In en, this message translates to:
  /// **'Next media'**
  String get storeMediaNext;

  /// No description provided for @storePlayTrailer.
  ///
  /// In en, this message translates to:
  /// **'Play trailer'**
  String get storePlayTrailer;

  /// No description provided for @storePauseTrailer.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get storePauseTrailer;

  /// No description provided for @storeVideoFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not play this trailer'**
  String get storeVideoFailed;

  /// No description provided for @storeVideoVolume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get storeVideoVolume;

  /// No description provided for @storeMuteVideo.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get storeMuteVideo;

  /// No description provided for @storeUnmuteVideo.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get storeUnmuteVideo;

  /// No description provided for @storeVideoProgress.
  ///
  /// In en, this message translates to:
  /// **'Playback position'**
  String get storeVideoProgress;

  /// No description provided for @storeEdition.
  ///
  /// In en, this message translates to:
  /// **'Editions & DLC'**
  String get storeEdition;

  /// No description provided for @storeEditionsAndDemos.
  ///
  /// In en, this message translates to:
  /// **'Editions & demos'**
  String get storeEditionsAndDemos;

  /// No description provided for @storeSpecsAndLanguages.
  ///
  /// In en, this message translates to:
  /// **'Specs & languages'**
  String get storeSpecsAndLanguages;

  /// No description provided for @storeContentAndLegal.
  ///
  /// In en, this message translates to:
  /// **'Ratings & notices'**
  String get storeContentAndLegal;

  /// No description provided for @storeLanguageName.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get storeLanguageName;

  /// No description provided for @storeDetailsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Steam has no store details for this app right now.'**
  String get storeDetailsUnavailable;

  /// No description provided for @storePublisher.
  ///
  /// In en, this message translates to:
  /// **'Publisher'**
  String get storePublisher;

  /// No description provided for @storeDemo.
  ///
  /// In en, this message translates to:
  /// **'Demo'**
  String get storeDemo;

  /// No description provided for @storePackages.
  ///
  /// In en, this message translates to:
  /// **'Purchase options'**
  String get storePackages;

  /// No description provided for @storePackageId.
  ///
  /// In en, this message translates to:
  /// **'Package {id}'**
  String storePackageId(int id);

  /// No description provided for @storeDiscount.
  ///
  /// In en, this message translates to:
  /// **'-{percent}%'**
  String storeDiscount(int percent);

  /// No description provided for @storeDlcCount.
  ///
  /// In en, this message translates to:
  /// **'DLC ({count})'**
  String storeDlcCount(int count);

  /// No description provided for @storeDlcNamesUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not load DLC names. You can still open each AppID.'**
  String get storeDlcNamesUnavailable;

  /// No description provided for @storeFeatures.
  ///
  /// In en, this message translates to:
  /// **'Features'**
  String get storeFeatures;

  /// No description provided for @storeFullController.
  ///
  /// In en, this message translates to:
  /// **'Full controller support'**
  String get storeFullController;

  /// No description provided for @storePartialController.
  ///
  /// In en, this message translates to:
  /// **'Partial controller support'**
  String get storePartialController;

  /// No description provided for @storeSystemRequirements.
  ///
  /// In en, this message translates to:
  /// **'System requirements'**
  String get storeSystemRequirements;

  /// No description provided for @storeMinimum.
  ///
  /// In en, this message translates to:
  /// **'Minimum'**
  String get storeMinimum;

  /// No description provided for @storeRecommended.
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get storeRecommended;

  /// No description provided for @storeRecommendations.
  ///
  /// In en, this message translates to:
  /// **'Steam recommendations'**
  String get storeRecommendations;

  /// No description provided for @storeReviews.
  ///
  /// In en, this message translates to:
  /// **'Reviews'**
  String get storeReviews;

  /// No description provided for @storeMetacritic.
  ///
  /// In en, this message translates to:
  /// **'Metacritic'**
  String get storeMetacritic;

  /// No description provided for @storeAchievementCount.
  ///
  /// In en, this message translates to:
  /// **'Achievements ({count})'**
  String storeAchievementCount(int count);

  /// No description provided for @storeContentNotes.
  ///
  /// In en, this message translates to:
  /// **'Content description'**
  String get storeContentNotes;

  /// No description provided for @storeRatings.
  ///
  /// In en, this message translates to:
  /// **'Age ratings'**
  String get storeRatings;

  /// No description provided for @storeRequiredAge.
  ///
  /// In en, this message translates to:
  /// **'Ages {age}+'**
  String storeRequiredAge(int age);

  /// No description provided for @storeDrm.
  ///
  /// In en, this message translates to:
  /// **'Third-party DRM'**
  String get storeDrm;

  /// No description provided for @storeThirdPartyAccount.
  ///
  /// In en, this message translates to:
  /// **'Third-party account'**
  String get storeThirdPartyAccount;

  /// No description provided for @storeLegalNotice.
  ///
  /// In en, this message translates to:
  /// **'Legal notices'**
  String get storeLegalNotice;

  /// No description provided for @storeWebsite.
  ///
  /// In en, this message translates to:
  /// **'Official website'**
  String get storeWebsite;

  /// No description provided for @storeSupportWebsite.
  ///
  /// In en, this message translates to:
  /// **'Support website'**
  String get storeSupportWebsite;

  /// No description provided for @storeSupportEmail.
  ///
  /// In en, this message translates to:
  /// **'Support email'**
  String get storeSupportEmail;

  /// No description provided for @storeTrailer.
  ///
  /// In en, this message translates to:
  /// **'Trailer'**
  String get storeTrailer;

  /// No description provided for @libraryLocalizedNames.
  ///
  /// In en, this message translates to:
  /// **'Localized names'**
  String get libraryLocalizedNames;

  /// No description provided for @libraryInterface.
  ///
  /// In en, this message translates to:
  /// **'Interface'**
  String get libraryInterface;

  /// No description provided for @libraryFullAudio.
  ///
  /// In en, this message translates to:
  /// **'Full audio'**
  String get libraryFullAudio;

  /// No description provided for @librarySubtitles.
  ///
  /// In en, this message translates to:
  /// **'Subtitles'**
  String get librarySubtitles;

  /// No description provided for @libraryLaunchOptions.
  ///
  /// In en, this message translates to:
  /// **'Launch options'**
  String get libraryLaunchOptions;

  /// No description provided for @libraryCloudSettings.
  ///
  /// In en, this message translates to:
  /// **'Steam Cloud (UFS)'**
  String get libraryCloudSettings;

  /// No description provided for @libraryCloudQuota.
  ///
  /// In en, this message translates to:
  /// **'Storage limit'**
  String get libraryCloudQuota;

  /// No description provided for @libraryCloudMaxFiles.
  ///
  /// In en, this message translates to:
  /// **'File limit'**
  String get libraryCloudMaxFiles;

  /// No description provided for @libraryCloudRecursive.
  ///
  /// In en, this message translates to:
  /// **'Includes subfolders'**
  String get libraryCloudRecursive;

  /// No description provided for @libraryCloudFlat.
  ///
  /// In en, this message translates to:
  /// **'This folder only'**
  String get libraryCloudFlat;

  /// No description provided for @libraryCloudRoot.
  ///
  /// In en, this message translates to:
  /// **'Root folder · {root}'**
  String libraryCloudRoot(String root);

  /// No description provided for @libraryReleaseState.
  ///
  /// In en, this message translates to:
  /// **'{state, select, released{Released} prerelease{Pre-release} unavailable{Unavailable} other{{state}}}'**
  String libraryReleaseState(String state);

  /// No description provided for @librarySteamLanguage.
  ///
  /// In en, this message translates to:
  /// **'{code, select, arabic{Arabic} brazilian{Portuguese (Brazil)} bulgarian{Bulgarian} czech{Czech} danish{Danish} dutch{Dutch} english{English} finnish{Finnish} french{French} german{German} greek{Greek} hungarian{Hungarian} indonesian{Indonesian} italian{Italian} japanese{Japanese} koreana{Korean} latam{Spanish (Latin America)} norwegian{Norwegian} polish{Polish} portuguese{Portuguese (Portugal)} romanian{Romanian} russian{Russian} schinese{Simplified Chinese} spanish{Spanish (Spain)} swedish{Swedish} tchinese{Traditional Chinese} thai{Thai} turkish{Turkish} ukrainian{Ukrainian} vietnamese{Vietnamese} other{{code}}}'**
  String librarySteamLanguage(String code);

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @developer.
  ///
  /// In en, this message translates to:
  /// **'Developer'**
  String get developer;

  /// No description provided for @released.
  ///
  /// In en, this message translates to:
  /// **'Released'**
  String get released;

  /// No description provided for @selectDlcManifestsToRetrieveThisDoesNotPurchaseOrInstallDlc.
  ///
  /// In en, this message translates to:
  /// **'Select DLC manifests to retrieve. This does not purchase or install DLC.'**
  String get selectDlcManifestsToRetrieveThisDoesNotPurchaseOrInstallDlc;

  /// No description provided for @loadDlcNames.
  ///
  /// In en, this message translates to:
  /// **'Load DLC names'**
  String get loadDlcNames;

  /// No description provided for @clearSelection.
  ///
  /// In en, this message translates to:
  /// **'Clear selection'**
  String get clearSelection;

  /// No description provided for @getSelected.
  ///
  /// In en, this message translates to:
  /// **'Get selected ({selectedDlcCount})'**
  String getSelected(String selectedDlcCount);

  /// No description provided for @importLuaAndManifests.
  ///
  /// In en, this message translates to:
  /// **'Import Lua and manifests'**
  String get importLuaAndManifests;

  /// No description provided for @importResults.
  ///
  /// In en, this message translates to:
  /// **'Import results'**
  String get importResults;

  /// No description provided for @completedSkippedFailed.
  ///
  /// In en, this message translates to:
  /// **'Completed {writtenCount} · Skipped {skippedCount} · Failed {errorsCount}'**
  String completedSkippedFailed(
    String writtenCount,
    String skippedCount,
    String errorsCount,
  );

  /// No description provided for @completed.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completed;

  /// No description provided for @existingFilesLeftUnchanged.
  ///
  /// In en, this message translates to:
  /// **'Existing files, left unchanged'**
  String get existingFilesLeftUnchanged;

  /// No description provided for @errors.
  ///
  /// In en, this message translates to:
  /// **'Errors'**
  String get errors;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @backUpAndReimportWithOverwrite.
  ///
  /// In en, this message translates to:
  /// **'Back up and reimport with overwrite'**
  String get backUpAndReimportWithOverwrite;

  /// No description provided for @fetchGameNamesAndCovers.
  ///
  /// In en, this message translates to:
  /// **'Fetch game names and covers'**
  String get fetchGameNamesAndCovers;

  /// No description provided for @chooseALuaAndManifestFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose a Lua and manifest folder'**
  String get chooseALuaAndManifestFolder;

  /// No description provided for @exportLuaToFolder.
  ///
  /// In en, this message translates to:
  /// **'Export Lua to folder'**
  String get exportLuaToFolder;

  /// No description provided for @exportLua.
  ///
  /// In en, this message translates to:
  /// **'Export Lua'**
  String get exportLua;

  /// No description provided for @exportResults.
  ///
  /// In en, this message translates to:
  /// **'Export results'**
  String get exportResults;

  /// No description provided for @enableSelectedLua.
  ///
  /// In en, this message translates to:
  /// **'Enable selected Lua'**
  String get enableSelectedLua;

  /// No description provided for @disableSelectedLua.
  ///
  /// In en, this message translates to:
  /// **'Disable selected Lua'**
  String get disableSelectedLua;

  /// No description provided for @deleteLua.
  ///
  /// In en, this message translates to:
  /// **'Delete Lua'**
  String get deleteLua;

  /// No description provided for @deleteLuaFiles.
  ///
  /// In en, this message translates to:
  /// **'Delete {targetsCount} Lua files?'**
  String deleteLuaFiles(String targetsCount);

  /// No description provided for @onlySelectedLuaFilesWillBeDeletedSteamGamesAndSavesAreKept.
  ///
  /// In en, this message translates to:
  /// **'Only the selected Lua files will be deleted. Steam games and saves are not affected.\n\n{value1}'**
  String onlySelectedLuaFilesWillBeDeletedSteamGamesAndSavesAreKept(
    String value1,
  );

  /// No description provided for @gameDetails.
  ///
  /// In en, this message translates to:
  /// **'Game details'**
  String get gameDetails;

  /// No description provided for @editLua.
  ///
  /// In en, this message translates to:
  /// **'Edit Lua'**
  String get editLua;

  /// No description provided for @disableLua.
  ///
  /// In en, this message translates to:
  /// **'Disable Lua'**
  String get disableLua;

  /// No description provided for @enableLua.
  ///
  /// In en, this message translates to:
  /// **'Enable Lua'**
  String get enableLua;

  /// No description provided for @openLuaFolder.
  ///
  /// In en, this message translates to:
  /// **'Open Lua folder'**
  String get openLuaFolder;

  /// No description provided for @pinLatestPublicVersion.
  ///
  /// In en, this message translates to:
  /// **'Pin latest public version'**
  String get pinLatestPublicVersion;

  /// No description provided for @pinInstalledVersion.
  ///
  /// In en, this message translates to:
  /// **'Pin installed version'**
  String get pinInstalledVersion;

  /// No description provided for @unpinVersion.
  ///
  /// In en, this message translates to:
  /// **'Unpin version'**
  String get unpinVersion;

  /// No description provided for @dlcManagementAndAnalysis.
  ///
  /// In en, this message translates to:
  /// **'DLC management and analysis'**
  String get dlcManagementAndAnalysis;

  /// No description provided for @manageGameSaves.
  ///
  /// In en, this message translates to:
  /// **'Manage game saves'**
  String get manageGameSaves;

  /// No description provided for @editAchievements.
  ///
  /// In en, this message translates to:
  /// **'Edit achievements'**
  String get editAchievements;

  /// No description provided for @manageGamePatches.
  ///
  /// In en, this message translates to:
  /// **'Manage game patches'**
  String get manageGamePatches;

  /// No description provided for @copyAppid.
  ///
  /// In en, this message translates to:
  /// **'Copy AppID'**
  String get copyAppid;

  /// No description provided for @updateManifestPins.
  ///
  /// In en, this message translates to:
  /// **'Update manifest pins'**
  String get updateManifestPins;

  /// No description provided for @launchGame.
  ///
  /// In en, this message translates to:
  /// **'Launch game'**
  String get launchGame;

  /// No description provided for @manage2.
  ///
  /// In en, this message translates to:
  /// **'Manage {value1}'**
  String manage2(String value1);

  /// No description provided for @min.
  ///
  /// In en, this message translates to:
  /// **'{playtimeMinutes} min'**
  String min(String playtimeMinutes);

  /// No description provided for @luaEnabled.
  ///
  /// In en, this message translates to:
  /// **'Lua enabled'**
  String get luaEnabled;

  /// No description provided for @luaDisabled2.
  ///
  /// In en, this message translates to:
  /// **'Lua disabled'**
  String get luaDisabled2;

  /// No description provided for @game.
  ///
  /// In en, this message translates to:
  /// **'Game'**
  String get game;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @luaFile.
  ///
  /// In en, this message translates to:
  /// **'Lua file'**
  String get luaFile;

  /// No description provided for @selected.
  ///
  /// In en, this message translates to:
  /// **'Selected {selectedCount} / {gamesCount}'**
  String selected(String selectedCount, String gamesCount);

  /// No description provided for @selectAllFiltered.
  ///
  /// In en, this message translates to:
  /// **'Select all filtered'**
  String get selectAllFiltered;

  /// No description provided for @clearSelection2.
  ///
  /// In en, this message translates to:
  /// **'Clear selection'**
  String get clearSelection2;

  /// No description provided for @enableSelected.
  ///
  /// In en, this message translates to:
  /// **'Enable selected'**
  String get enableSelected;

  /// No description provided for @disableSelected.
  ///
  /// In en, this message translates to:
  /// **'Disable selected'**
  String get disableSelected;

  /// No description provided for @export.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get export;

  /// No description provided for @library.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get library;

  /// No description provided for @manageLuaConfigurationsAndInstalledGames.
  ///
  /// In en, this message translates to:
  /// **'Manage Lua configurations and installed games.'**
  String get manageLuaConfigurationsAndInstalledGames;

  /// No description provided for @import.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get import;

  /// No description provided for @importFilesOrArchives.
  ///
  /// In en, this message translates to:
  /// **'Import files or archives'**
  String get importFilesOrArchives;

  /// No description provided for @importFolder.
  ///
  /// In en, this message translates to:
  /// **'Import folder'**
  String get importFolder;

  /// No description provided for @luaLibrary.
  ///
  /// In en, this message translates to:
  /// **'Lua library'**
  String get luaLibrary;

  /// No description provided for @gameLibraries.
  ///
  /// In en, this message translates to:
  /// **'Game libraries'**
  String get gameLibraries;

  /// No description provided for @lua.
  ///
  /// In en, this message translates to:
  /// **'Lua'**
  String get lua;

  /// No description provided for @manifests.
  ///
  /// In en, this message translates to:
  /// **'Manifests'**
  String get manifests;

  /// No description provided for @steamGames.
  ///
  /// In en, this message translates to:
  /// **'Steam games'**
  String get steamGames;

  /// No description provided for @searchGameNamesOrAppid.
  ///
  /// In en, this message translates to:
  /// **'Search game names or AppID'**
  String get searchGameNamesOrAppid;

  /// No description provided for @gameNameOrAppId.
  ///
  /// In en, this message translates to:
  /// **'Game name or AppID'**
  String get gameNameOrAppId;

  /// No description provided for @directContentEntry.
  ///
  /// In en, this message translates to:
  /// **'Direct content access'**
  String get directContentEntry;

  /// No description provided for @appIdOrStoreLink.
  ///
  /// In en, this message translates to:
  /// **'AppID or Steam store link'**
  String get appIdOrStoreLink;

  /// No description provided for @invalidDirectAppId.
  ///
  /// In en, this message translates to:
  /// **'Enter a numeric AppID or a store.steampowered.com/app link.'**
  String get invalidDirectAppId;

  /// No description provided for @appIdFallback.
  ///
  /// In en, this message translates to:
  /// **'AppID {appId}'**
  String appIdFallback(String appId);

  /// No description provided for @rescan.
  ///
  /// In en, this message translates to:
  /// **'Rescan'**
  String get rescan;

  /// No description provided for @view.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get view;

  /// No description provided for @style.
  ///
  /// In en, this message translates to:
  /// **'Style'**
  String get style;

  /// No description provided for @gridView.
  ///
  /// In en, this message translates to:
  /// **'Grid view'**
  String get gridView;

  /// No description provided for @coverView.
  ///
  /// In en, this message translates to:
  /// **'Cover view'**
  String get coverView;

  /// No description provided for @listView.
  ///
  /// In en, this message translates to:
  /// **'List view'**
  String get listView;

  /// No description provided for @tableView.
  ///
  /// In en, this message translates to:
  /// **'Table view'**
  String get tableView;

  /// No description provided for @libraryItemSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get libraryItemSize;

  /// No description provided for @small.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get small;

  /// No description provided for @medium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get medium;

  /// No description provided for @large.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get large;

  /// No description provided for @sort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sort;

  /// No description provided for @filter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filter;

  /// No description provided for @nameAscending.
  ///
  /// In en, this message translates to:
  /// **'Name ascending'**
  String get nameAscending;

  /// No description provided for @nameDescending.
  ///
  /// In en, this message translates to:
  /// **'Name descending'**
  String get nameDescending;

  /// No description provided for @recentlyPlayed.
  ///
  /// In en, this message translates to:
  /// **'Recently played'**
  String get recentlyPlayed;

  /// No description provided for @libraryActions.
  ///
  /// In en, this message translates to:
  /// **'Library actions'**
  String get libraryActions;

  /// No description provided for @refreshGameInformation.
  ///
  /// In en, this message translates to:
  /// **'Refresh game information'**
  String get refreshGameInformation;

  /// No description provided for @disableSteamOfflineMode.
  ///
  /// In en, this message translates to:
  /// **'Disable Steam offline mode'**
  String get disableSteamOfflineMode;

  /// No description provided for @enableSteamOfflineMode.
  ///
  /// In en, this message translates to:
  /// **'Enable Steam offline mode'**
  String get enableSteamOfflineMode;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @enabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get enabled;

  /// No description provided for @disabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get disabled;

  /// No description provided for @favorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favorites;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @select.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get select;

  /// No description provided for @informationCouldNotBeLoadedForGamesLocalRecordsAreKept.
  ///
  /// In en, this message translates to:
  /// **'Information could not be loaded for {metadataErrorsCount} games. Local records are kept.'**
  String informationCouldNotBeLoadedForGamesLocalRecordsAreKept(
    String metadataErrorsCount,
  );

  /// No description provided for @libraryDetails.
  ///
  /// In en, this message translates to:
  /// **'Library details'**
  String get libraryDetails;

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @descriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get descriptionLabel;

  /// No description provided for @connectYourSteamLibrary.
  ///
  /// In en, this message translates to:
  /// **'Connect your Steam library'**
  String get connectYourSteamLibrary;

  /// No description provided for @chooseYourSteamInstallationToReadLuaConfigurationsAndInstalledGames.
  ///
  /// In en, this message translates to:
  /// **'Choose your Steam installation to read Lua configurations and installed games.'**
  String
  get chooseYourSteamInstallationToReadLuaConfigurationsAndInstalledGames;

  /// No description provided for @chooseSteamFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose Steam folder'**
  String get chooseSteamFolder;

  /// No description provided for @noMatchingLuaConfigurations.
  ///
  /// In en, this message translates to:
  /// **'No matching Lua configurations'**
  String get noMatchingLuaConfigurations;

  /// No description provided for @noMatchingInstalledGames.
  ///
  /// In en, this message translates to:
  /// **'No matching installed games'**
  String get noMatchingInstalledGames;

  /// No description provided for @noSearchResults.
  ///
  /// In en, this message translates to:
  /// **'No matching results'**
  String get noSearchResults;

  /// No description provided for @dropLuaFilesManifestsOrArchivesHereOrChangeTheFilter.
  ///
  /// In en, this message translates to:
  /// **'Drop Lua files, manifests or archives here, or change the filter.'**
  String get dropLuaFilesManifestsOrArchivesHereOrChangeTheFilter;

  /// No description provided for @installedGamesAreReadFromSteamAppmanifestFilesLuaConfigurationsAreInTheFirstTab.
  ///
  /// In en, this message translates to:
  /// **'Installed games are read from Steam appmanifest files. Lua configurations are in the first tab.'**
  String
  get installedGamesAreReadFromSteamAppmanifestFilesLuaConfigurationsAreInTheFirstTab;

  /// No description provided for @importLua.
  ///
  /// In en, this message translates to:
  /// **'Import Lua'**
  String get importLua;

  /// No description provided for @chooseASteamFolderFirst.
  ///
  /// In en, this message translates to:
  /// **'Choose a Steam folder first'**
  String get chooseASteamFolderFirst;

  /// No description provided for @dropToImportLuaManifestsOrArchives.
  ///
  /// In en, this message translates to:
  /// **'Drop to import Lua, manifests, archives or authorization files'**
  String get dropToImportLuaManifestsOrArchives;

  /// No description provided for @owned.
  ///
  /// In en, this message translates to:
  /// **'Owned'**
  String get owned;

  /// No description provided for @tasks.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get tasks;

  /// No description provided for @clearCompleted.
  ///
  /// In en, this message translates to:
  /// **'Clear finished tasks'**
  String get clearCompleted;

  /// No description provided for @allClear.
  ///
  /// In en, this message translates to:
  /// **'All clear'**
  String get allClear;

  /// No description provided for @downloadsImportsAndBackupsWillAppearHere.
  ///
  /// In en, this message translates to:
  /// **'Downloads, imports and backups will appear here.'**
  String get downloadsImportsAndBackupsWillAppearHere;

  /// No description provided for @cancelling.
  ///
  /// In en, this message translates to:
  /// **'Cancelling…'**
  String get cancelling;

  /// No description provided for @showLogs.
  ///
  /// In en, this message translates to:
  /// **'Show logs'**
  String get showLogs;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @stop2.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop2;

  /// No description provided for @linkedTrainer.
  ///
  /// In en, this message translates to:
  /// **'{Stop} linked trainer · {appId}'**
  String linkedTrainer(String Stop, String appId);

  /// No description provided for @discardPendingChanges.
  ///
  /// In en, this message translates to:
  /// **'Discard pending changes?'**
  String get discardPendingChanges;

  /// No description provided for @reloadingOrSwitchingGamesDiscardsUnsavedAchievementAndStatisticChanges.
  ///
  /// In en, this message translates to:
  /// **'Reloading or switching games discards unsaved achievement and statistic changes.'**
  String
  get reloadingOrSwitchingGamesDiscardsUnsavedAchievementAndStatisticChanges;

  /// No description provided for @keepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get keepEditing;

  /// No description provided for @discardAndContinue.
  ///
  /// In en, this message translates to:
  /// **'Discard and continue'**
  String get discardAndContinue;

  /// No description provided for @chooseAGameToManageAchievementsAndStatisticsGames.
  ///
  /// In en, this message translates to:
  /// **'Choose a game to manage achievements and statistics. {allGamesCount} games'**
  String chooseAGameToManageAchievementsAndStatisticsGames(
    String allGamesCount,
  );

  /// No description provided for @searchGamesOrAppid.
  ///
  /// In en, this message translates to:
  /// **'Search games or AppID'**
  String get searchGamesOrAppid;

  /// No description provided for @appidAscending.
  ///
  /// In en, this message translates to:
  /// **'AppID ascending'**
  String get appidAscending;

  /// No description provided for @appidDescending.
  ///
  /// In en, this message translates to:
  /// **'AppID descending'**
  String get appidDescending;

  /// No description provided for @continueEditing.
  ///
  /// In en, this message translates to:
  /// **'Continue editing {value1}'**
  String continueEditing(String value1);

  /// No description provided for @pendingChanges.
  ///
  /// In en, this message translates to:
  /// **'pending changes'**
  String get pendingChanges;

  /// No description provided for @yourLibraryHasNoGamesYet.
  ///
  /// In en, this message translates to:
  /// **'Your library has no games yet'**
  String get yourLibraryHasNoGamesYet;

  /// No description provided for @noMatchingGames.
  ///
  /// In en, this message translates to:
  /// **'No matching games'**
  String get noMatchingGames;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save {count} changes'**
  String saveChanges(String count);

  /// No description provided for @unlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get unlock;

  /// No description provided for @lock.
  ///
  /// In en, this message translates to:
  /// **'Lock'**
  String get lock;

  /// No description provided for @saveToSteam.
  ///
  /// In en, this message translates to:
  /// **'Save to Steam'**
  String get saveToSteam;

  /// No description provided for @savedAndConfirmedByReadingBackFromSteam.
  ///
  /// In en, this message translates to:
  /// **'Saved and confirmed by reading back from Steam.'**
  String get savedAndConfirmedByReadingBackFromSteam;

  /// No description provided for @integerValue.
  ///
  /// In en, this message translates to:
  /// **'Integer value'**
  String get integerValue;

  /// No description provided for @value.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get value;

  /// No description provided for @enterAValidValueInRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid value in range'**
  String get enterAValidValueInRange;

  /// No description provided for @stageChange.
  ///
  /// In en, this message translates to:
  /// **'Stage change'**
  String get stageChange;

  /// No description provided for @chooseAGame.
  ///
  /// In en, this message translates to:
  /// **'Choose a game'**
  String get chooseAGame;

  /// No description provided for @reload.
  ///
  /// In en, this message translates to:
  /// **'Reload'**
  String get reload;

  /// No description provided for @unlocked.
  ///
  /// In en, this message translates to:
  /// **'unlocked'**
  String get unlocked;

  /// No description provided for @couldNotLoadAchievements.
  ///
  /// In en, this message translates to:
  /// **'Could not load achievements'**
  String get couldNotLoadAchievements;

  /// No description provided for @startSteamSignInThenSelectReload.
  ///
  /// In en, this message translates to:
  /// **'Start Steam, sign in, then select Reload.'**
  String get startSteamSignInThenSelectReload;

  /// No description provided for @statistics.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get statistics;

  /// No description provided for @searchAchievements.
  ///
  /// In en, this message translates to:
  /// **'Search achievements'**
  String get searchAchievements;

  /// No description provided for @unlocked2.
  ///
  /// In en, this message translates to:
  /// **'Unlocked'**
  String get unlocked2;

  /// No description provided for @locked.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get locked;

  /// No description provided for @pending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get pending;

  /// No description provided for @unlockAll.
  ///
  /// In en, this message translates to:
  /// **'Unlock all'**
  String get unlockAll;

  /// No description provided for @lockAll.
  ///
  /// In en, this message translates to:
  /// **'Lock all'**
  String get lockAll;

  /// No description provided for @invert.
  ///
  /// In en, this message translates to:
  /// **'Invert'**
  String get invert;

  /// No description provided for @noMatchingAchievements.
  ///
  /// In en, this message translates to:
  /// **'No matching achievements'**
  String get noMatchingAchievements;

  /// No description provided for @thisAchievementIsManagedByTheGameServer.
  ///
  /// In en, this message translates to:
  /// **'This achievement is managed by the game server'**
  String get thisAchievementIsManagedByTheGameServer;

  /// No description provided for @hiddenAchievement.
  ///
  /// In en, this message translates to:
  /// **'Hidden achievement'**
  String get hiddenAchievement;

  /// No description provided for @searchStatisticNameOrId.
  ///
  /// In en, this message translates to:
  /// **'Search statistic name or ID'**
  String get searchStatisticNameOrId;

  /// No description provided for @noReadableLocalStatisticsForThisGame.
  ///
  /// In en, this message translates to:
  /// **'No readable local statistics for this game'**
  String get noReadableLocalStatisticsForThisGame;

  /// No description provided for @noMatchingStatistics.
  ///
  /// In en, this message translates to:
  /// **'No matching statistics'**
  String get noMatchingStatistics;

  /// No description provided for @editStatistic.
  ///
  /// In en, this message translates to:
  /// **'Edit statistic'**
  String get editStatistic;

  /// No description provided for @changesPending.
  ///
  /// In en, this message translates to:
  /// **'{value1} changes pending'**
  String changesPending(String value1);

  /// No description provided for @changesAreSubmittedToSteamWhenSaved.
  ///
  /// In en, this message translates to:
  /// **'Changes are submitted to Steam when saved'**
  String get changesAreSubmittedToSteamWhenSaved;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @saveChanges2.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get saveChanges2;

  /// No description provided for @loadCloudSaves.
  ///
  /// In en, this message translates to:
  /// **'Load cloud saves'**
  String get loadCloudSaves;

  /// No description provided for @completed2.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completed2;

  /// No description provided for @localFolder.
  ///
  /// In en, this message translates to:
  /// **'Local folder'**
  String get localFolder;

  /// No description provided for @configureLocalRedirectionAndRemoteStorageSeparately.
  ///
  /// In en, this message translates to:
  /// **'Configure local redirection and remote storage separately.'**
  String get configureLocalRedirectionAndRemoteStorageSeparately;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @refreshCloudSaves.
  ///
  /// In en, this message translates to:
  /// **'Refresh cloud saves'**
  String get refreshCloudSaves;

  /// No description provided for @localSaveRedirection.
  ///
  /// In en, this message translates to:
  /// **'Save redirection'**
  String get localSaveRedirection;

  /// No description provided for @enabledRestartSteamAfterChanges.
  ///
  /// In en, this message translates to:
  /// **'Enabled in configuration; restart Steam after changes'**
  String get enabledRestartSteamAfterChanges;

  /// No description provided for @disabledEnablingDownloadsAndVerifiesTheCloudredirectDll.
  ///
  /// In en, this message translates to:
  /// **'Disabled; enabling downloads and verifies the CloudRedirect DLL'**
  String get disabledEnablingDownloadsAndVerifiesTheCloudredirectDll;

  /// No description provided for @enableSaveRedirection.
  ///
  /// In en, this message translates to:
  /// **'Enable save redirection'**
  String get enableSaveRedirection;

  /// No description provided for @downloadCloudredirectAndUpdateSteamFilesAndKernelConfigurationRestartSteamAfterwards.
  ///
  /// In en, this message translates to:
  /// **'Download CloudRedirect and update Steam files and kernel configuration. Restart Steam afterwards.'**
  String
  get downloadCloudredirectAndUpdateSteamFilesAndKernelConfigurationRestartSteamAfterwards;

  /// No description provided for @configureRedirection.
  ///
  /// In en, this message translates to:
  /// **'Configure redirection'**
  String get configureRedirection;

  /// No description provided for @localSaveFolder.
  ///
  /// In en, this message translates to:
  /// **'Folder-provider directory'**
  String get localSaveFolder;

  /// No description provided for @remoteStorage.
  ///
  /// In en, this message translates to:
  /// **'Remote storage'**
  String get remoteStorage;

  /// No description provided for @configured.
  ///
  /// In en, this message translates to:
  /// **'Configured'**
  String get configured;

  /// No description provided for @remoteSyncIsNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Remote storage is not configured'**
  String get remoteSyncIsNotConfigured;

  /// No description provided for @configure.
  ///
  /// In en, this message translates to:
  /// **'Configure'**
  String get configure;

  /// No description provided for @testCloudConnection.
  ///
  /// In en, this message translates to:
  /// **'Test cloud connection'**
  String get testCloudConnection;

  /// No description provided for @testConnection.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get testConnection;

  /// No description provided for @connectCloudAccount.
  ///
  /// In en, this message translates to:
  /// **'Connect cloud account'**
  String get connectCloudAccount;

  /// No description provided for @authorize.
  ///
  /// In en, this message translates to:
  /// **'Authorize'**
  String get authorize;

  /// No description provided for @disconnectAccount.
  ///
  /// In en, this message translates to:
  /// **'Disconnect account'**
  String get disconnectAccount;

  /// No description provided for @removeLocalCredentialsRemoteSavesRemain.
  ///
  /// In en, this message translates to:
  /// **'Remove local credentials. Remote saves remain.'**
  String get removeLocalCredentialsRemoteSavesRemain;

  /// No description provided for @disconnectAccount2.
  ///
  /// In en, this message translates to:
  /// **'Disconnect account'**
  String get disconnectAccount2;

  /// No description provided for @disconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get disconnect;

  /// No description provided for @gameSaves.
  ///
  /// In en, this message translates to:
  /// **'Game saves'**
  String get gameSaves;

  /// No description provided for @backups.
  ///
  /// In en, this message translates to:
  /// **'Backups'**
  String get backups;

  /// No description provided for @dataManagement.
  ///
  /// In en, this message translates to:
  /// **'Data management'**
  String get dataManagement;

  /// No description provided for @storageUsage.
  ///
  /// In en, this message translates to:
  /// **'Storage usage'**
  String get storageUsage;

  /// No description provided for @storageLocations.
  ///
  /// In en, this message translates to:
  /// **'Storage locations'**
  String get storageLocations;

  /// No description provided for @storageLocationsDescription.
  ///
  /// In en, this message translates to:
  /// **'Open a location to browse its files. Lua stays managed by Steam and game files.'**
  String get storageLocationsDescription;

  /// No description provided for @storageBasePath.
  ///
  /// In en, this message translates to:
  /// **'Base path'**
  String get storageBasePath;

  /// No description provided for @storageBasePathDescription.
  ///
  /// In en, this message translates to:
  /// **'App data, cache, downloads, backups, and logs share one base path. Changing it creates a data migration task.'**
  String get storageBasePathDescription;

  /// No description provided for @storageMigrationCleanupFailed.
  ///
  /// In en, this message translates to:
  /// **'The base path was updated, but migration cleanup did not finish. Check the task log.'**
  String get storageMigrationCleanupFailed;

  /// No description provided for @storageMigrationProgress.
  ///
  /// In en, this message translates to:
  /// **'{file} · {current}/{total}'**
  String storageMigrationProgress(String file, String current, String total);

  /// No description provided for @appCache.
  ///
  /// In en, this message translates to:
  /// **'Cache'**
  String get appCache;

  /// No description provided for @logs.
  ///
  /// In en, this message translates to:
  /// **'Logs'**
  String get logs;

  /// No description provided for @appData.
  ///
  /// In en, this message translates to:
  /// **'App data'**
  String get appData;

  /// No description provided for @lanTransferCache.
  ///
  /// In en, this message translates to:
  /// **'Transfer staging'**
  String get lanTransferCache;

  /// No description provided for @cleanup.
  ///
  /// In en, this message translates to:
  /// **'Cleanup'**
  String get cleanup;

  /// No description provided for @clearCache.
  ///
  /// In en, this message translates to:
  /// **'Clear cache'**
  String get clearCache;

  /// No description provided for @clearCacheDescription.
  ///
  /// In en, this message translates to:
  /// **'Remove covers, cached metadata, key caches, and LAN transfer chunks.'**
  String get clearCacheDescription;

  /// No description provided for @clearCacheConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Clear all cached files? Backups, downloads, settings, and save data are not removed.'**
  String get clearCacheConfirmation;

  /// No description provided for @clearingCache.
  ///
  /// In en, this message translates to:
  /// **'Clearing cached files'**
  String get clearingCache;

  /// No description provided for @cacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Cache cleared'**
  String get cacheCleared;

  /// No description provided for @scanningStorage.
  ///
  /// In en, this message translates to:
  /// **'Calculating storage usage'**
  String get scanningStorage;

  /// No description provided for @changeStorageFolder.
  ///
  /// In en, this message translates to:
  /// **'Change folder'**
  String get changeStorageFolder;

  /// No description provided for @chooseStorageFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose storage folder'**
  String get chooseStorageFolder;

  /// No description provided for @storageChangeBlockedByTasks.
  ///
  /// In en, this message translates to:
  /// **'Wait for running tasks to finish before continuing.'**
  String get storageChangeBlockedByTasks;

  /// No description provided for @chooseSeparateStorageFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose a folder that does not overlap any storage location.'**
  String get chooseSeparateStorageFolder;

  /// No description provided for @chooseEmptyStorageFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose an empty destination folder.'**
  String get chooseEmptyStorageFolder;

  /// No description provided for @moveStorageData.
  ///
  /// In en, this message translates to:
  /// **'Move {name}'**
  String moveStorageData(String name);

  /// No description provided for @moveStorageDataDescription.
  ///
  /// In en, this message translates to:
  /// **'Existing files will be copied to the new folder, then removed from the old folder.'**
  String get moveStorageDataDescription;

  /// No description provided for @preparingStorageFolder.
  ///
  /// In en, this message translates to:
  /// **'Preparing storage folder'**
  String get preparingStorageFolder;

  /// No description provided for @storageFolderUpdated.
  ///
  /// In en, this message translates to:
  /// **'Storage folder updated'**
  String get storageFolderUpdated;

  /// No description provided for @restoreDefault.
  ///
  /// In en, this message translates to:
  /// **'Use default folder'**
  String get restoreDefault;

  /// No description provided for @noRedirectedSavesFound.
  ///
  /// In en, this message translates to:
  /// **'No redirected saves found'**
  String get noRedirectedSavesFound;

  /// No description provided for @chooseAFolderOrConnectRemoteStoragePlayAGameWithRedirectionEnabledToCreateSaves.
  ///
  /// In en, this message translates to:
  /// **'Choose a folder or connect remote storage. Play a game with redirection enabled to create saves.'**
  String
  get chooseAFolderOrConnectRemoteStoragePlayAGameWithRedirectionEnabledToCreateSaves;

  /// No description provided for @remote.
  ///
  /// In en, this message translates to:
  /// **'Remote'**
  String get remote;

  /// No description provided for @local.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get local;

  /// No description provided for @files.
  ///
  /// In en, this message translates to:
  /// **'files'**
  String get files;

  /// No description provided for @openFolder.
  ///
  /// In en, this message translates to:
  /// **'Open folder'**
  String get openFolder;

  /// No description provided for @backUpThisGame.
  ///
  /// In en, this message translates to:
  /// **'Back up selected save location'**
  String get backUpThisGame;

  /// No description provided for @downloadToFolder.
  ///
  /// In en, this message translates to:
  /// **'Export raw repository'**
  String get downloadToFolder;

  /// No description provided for @uploadToRemote.
  ///
  /// In en, this message translates to:
  /// **'Copy folder repository to remote'**
  String get uploadToRemote;

  /// No description provided for @previewDeletion.
  ///
  /// In en, this message translates to:
  /// **'Preview deletion'**
  String get previewDeletion;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @chooseSaveFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose save folder'**
  String get chooseSaveFolder;

  /// No description provided for @changeSaveFolder.
  ///
  /// In en, this message translates to:
  /// **'Change save folder'**
  String get changeSaveFolder;

  /// No description provided for @closeSteamAndAllGamesThenChooseAnEmptyFolderCurrentSavesWillBeCopiedToTheNewFolderAnd.
  ///
  /// In en, this message translates to:
  /// **'Close Steam and all games, then choose an empty folder. Current saves will be copied to the new folder and the originals retained. Existing destination files will not be overwritten. Restart Steam when finished.'**
  String
  get closeSteamAndAllGamesThenChooseAnEmptyFolderCurrentSavesWillBeCopiedToTheNewFolderAnd;

  /// No description provided for @setSaveFolder.
  ///
  /// In en, this message translates to:
  /// **'Set save folder'**
  String get setSaveFolder;

  /// No description provided for @backUpSaves.
  ///
  /// In en, this message translates to:
  /// **'Back up saves'**
  String get backUpSaves;

  /// No description provided for @downloadSaves.
  ///
  /// In en, this message translates to:
  /// **'Export save repository'**
  String get downloadSaves;

  /// No description provided for @uploadSaves.
  ///
  /// In en, this message translates to:
  /// **'Copy save repository'**
  String get uploadSaves;

  /// No description provided for @remoteFilesWithTheSameNamesWillBeReplacedCloseTheGameFirst.
  ///
  /// In en, this message translates to:
  /// **'Remote files with the same names will be replaced. Close the game first.'**
  String get remoteFilesWithTheSameNamesWillBeReplacedCloseTheGameFirst;

  /// No description provided for @prepareDeletionPreview.
  ///
  /// In en, this message translates to:
  /// **'Prepare deletion preview'**
  String get prepareDeletionPreview;

  /// No description provided for @deleteThisGameSSaves.
  ///
  /// In en, this message translates to:
  /// **'Delete saves at the selected account and location'**
  String get deleteThisGameSSaves;

  /// No description provided for @aCompleteBackupIsCreatedBeforeDeleting.
  ///
  /// In en, this message translates to:
  /// **'Back up and then delete the selected locations:'**
  String get aCompleteBackupIsCreatedBeforeDeleting;

  /// No description provided for @backupLocation.
  ///
  /// In en, this message translates to:
  /// **'Backup location'**
  String get backupLocation;

  /// No description provided for @saveBackups.
  ///
  /// In en, this message translates to:
  /// **'Save backups'**
  String get saveBackups;

  /// No description provided for @noBackupsYet.
  ///
  /// In en, this message translates to:
  /// **'No backups yet'**
  String get noBackupsYet;

  /// No description provided for @restoreBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore backup'**
  String get restoreBackup;

  /// No description provided for @restoreToTheCurrentConfiguredLocationsExistingLocalSavesArePreservedInAPreRestoreBack.
  ///
  /// In en, this message translates to:
  /// **'Restore to the current configured locations. Existing local saves are preserved in a pre-restore backup; remote files with the same names are replaced. Close the game first.'**
  String
  get restoreToTheCurrentConfiguredLocationsExistingLocalSavesArePreservedInAPreRestoreBack;

  /// No description provided for @restoreSaves.
  ///
  /// In en, this message translates to:
  /// **'Restore saves'**
  String get restoreSaves;

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// No description provided for @configureStorage.
  ///
  /// In en, this message translates to:
  /// **'Configure storage'**
  String get configureStorage;

  /// No description provided for @provider.
  ///
  /// In en, this message translates to:
  /// **'Provider'**
  String get provider;

  /// No description provided for @saveThenChooseAuthorizeToSignInUsingYourBrowser.
  ///
  /// In en, this message translates to:
  /// **'Save, then choose Authorize to sign in using your browser.'**
  String get saveThenChooseAuthorizeToSignInUsingYourBrowser;

  /// No description provided for @authentication.
  ///
  /// In en, this message translates to:
  /// **'Authentication'**
  String get authentication;

  /// No description provided for @usesTheWindowsCredentialsEnteredBelowDomainUsernameOrUsernameDomain.
  ///
  /// In en, this message translates to:
  /// **'Uses the Windows credentials entered below: DOMAIN\\username or username@domain.'**
  String
  get usesTheWindowsCredentialsEnteredBelowDomainUsernameOrUsernameDomain;

  /// No description provided for @allowHttpCredentialsAndSavesAreSentWithoutEncryption.
  ///
  /// In en, this message translates to:
  /// **'Allow HTTP (credentials and saves are sent without encryption)'**
  String get allowHttpCredentialsAndSavesAreSentWithoutEncryption;

  /// No description provided for @skipTlsCertificateValidationUnsafeTrustedSelfHostedServersOnly.
  ///
  /// In en, this message translates to:
  /// **'Skip TLS certificate validation (unsafe; trusted self-hosted servers only)'**
  String get skipTlsCertificateValidationUnsafeTrustedSelfHostedServersOnly;

  /// No description provided for @signRequestPayload.
  ///
  /// In en, this message translates to:
  /// **'Sign request payload'**
  String get signRequestPayload;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saveCloudConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Save cloud configuration'**
  String get saveCloudConfiguration;

  /// No description provided for @operationCompleted.
  ///
  /// In en, this message translates to:
  /// **'Operation completed'**
  String get operationCompleted;

  /// No description provided for @operationCancelled.
  ///
  /// In en, this message translates to:
  /// **'Operation cancelled'**
  String get operationCancelled;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @importKernelPackage.
  ///
  /// In en, this message translates to:
  /// **'Import kernel package'**
  String get importKernelPackage;

  /// No description provided for @switchKernel.
  ///
  /// In en, this message translates to:
  /// **'Switch kernel'**
  String get switchKernel;

  /// No description provided for @currentKernelFilesWillBeBackedUpBeforeInstallingCloseSteamFirst.
  ///
  /// In en, this message translates to:
  /// **'FlSteamLua will prepare the Steam signatures, back up and replace old kernel entries, and remove known incompatible injection files before installing {displayName}. Close Steam first.'**
  String currentKernelFilesWillBeBackedUpBeforeInstallingCloseSteamFirst(
    String displayName,
  );

  /// No description provided for @kernelSignaturesUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare Steam signatures for build {build}. Missing: {files}. {error}. The kernel was not installed.'**
  String kernelSignaturesUnavailable(String build, String files, String error);

  /// No description provided for @kernelSignatureFallbackUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Local signature generation did not produce all required files'**
  String get kernelSignatureFallbackUnavailable;

  /// No description provided for @noInstalledKernelFilesFound.
  ///
  /// In en, this message translates to:
  /// **'No installed kernel files found.'**
  String get noInstalledKernelFilesFound;

  /// No description provided for @uninstallKernel.
  ///
  /// In en, this message translates to:
  /// **'Uninstall kernel'**
  String get uninstallKernel;

  /// No description provided for @onlyTheseFilesWillBeRemovedAfterSavingABackupCloseSteamFirst.
  ///
  /// In en, this message translates to:
  /// **'Only these files will be removed, after saving a backup. Close Steam first.'**
  String get onlyTheseFilesWillBeRemovedAfterSavingABackupCloseSteamFirst;

  /// No description provided for @noOtherKernelFilesFound.
  ///
  /// In en, this message translates to:
  /// **'No other kernel files found.'**
  String get noOtherKernelFilesFound;

  /// No description provided for @cleanOtherKernels.
  ///
  /// In en, this message translates to:
  /// **'Clean other kernels'**
  String get cleanOtherKernels;

  /// No description provided for @selectFilesToRemoveTheyWillBeBackedUpLuaFoldersAndSteamCfgArePreserved.
  ///
  /// In en, this message translates to:
  /// **'Select files to remove. They will be backed up; Lua folders and steam.cfg are preserved.'**
  String
  get selectFilesToRemoveTheyWillBeBackedUpLuaFoldersAndSteamCfgArePreserved;

  /// No description provided for @backUpAndRemove.
  ///
  /// In en, this message translates to:
  /// **'Back up and remove'**
  String get backUpAndRemove;

  /// No description provided for @kernelManagement.
  ///
  /// In en, this message translates to:
  /// **'Kernel management'**
  String get kernelManagement;

  /// No description provided for @coreAndPlugins.
  ///
  /// In en, this message translates to:
  /// **'Core and plugins'**
  String get coreAndPlugins;

  /// No description provided for @installationMode.
  ///
  /// In en, this message translates to:
  /// **'Installation mode'**
  String get installationMode;

  /// No description provided for @installationLocation.
  ///
  /// In en, this message translates to:
  /// **'Installation location'**
  String get installationLocation;

  /// No description provided for @kernelInstallationDirectory.
  ///
  /// In en, this message translates to:
  /// **'Kernel installation directory'**
  String get kernelInstallationDirectory;

  /// No description provided for @steamDirectoryInstallation.
  ///
  /// In en, this message translates to:
  /// **'Steam directory'**
  String get steamDirectoryInstallation;

  /// No description provided for @steamDirectoryInstallationDescription.
  ///
  /// In en, this message translates to:
  /// **'Write the kernel, configuration and plugins inside the Steam directory and keep the current launch flow.'**
  String get steamDirectoryInstallationDescription;

  /// No description provided for @flSteamLuaDirectoryInstallation.
  ///
  /// In en, this message translates to:
  /// **'FlSteamLua directory'**
  String get flSteamLuaDirectoryInstallation;

  /// No description provided for @flSteamLuaDirectoryInstallationDescription.
  ///
  /// In en, this message translates to:
  /// **'Move the kernel, configuration and plugins into the ost directory inside FlSteamLua\'s local application data folder.'**
  String get flSteamLuaDirectoryInstallationDescription;

  /// No description provided for @dedicatedLaunch.
  ///
  /// In en, this message translates to:
  /// **'Dedicated launch'**
  String get dedicatedLaunch;

  /// No description provided for @dedicatedLaunchRequired.
  ///
  /// In en, this message translates to:
  /// **'Dedicated-directory mode requires Steam to be started by FlSteamLua or its dedicated shortcut. Starting steam.exe directly does not load the kernel or plugins.'**
  String get dedicatedLaunchRequired;

  /// No description provided for @createKernelLaunchShortcut.
  ///
  /// In en, this message translates to:
  /// **'Create Steam launch shortcut'**
  String get createKernelLaunchShortcut;

  /// No description provided for @createKernelLaunchShortcutDescription.
  ///
  /// In en, this message translates to:
  /// **'Create a desktop shortcut that starts Steam in dedicated-directory mode.'**
  String get createKernelLaunchShortcutDescription;

  /// No description provided for @kernelLaunchShortcutCreated.
  ///
  /// In en, this message translates to:
  /// **'Launch shortcut created: {path}'**
  String kernelLaunchShortcutCreated(String path);

  /// No description provided for @kernelInstallationChanged.
  ///
  /// In en, this message translates to:
  /// **'Installation mode changed'**
  String get kernelInstallationChanged;

  /// No description provided for @flSteamLuaDedicatedLaunch.
  ///
  /// In en, this message translates to:
  /// **'FlSteamLua dedicated launch'**
  String get flSteamLuaDedicatedLaunch;

  /// No description provided for @flSteamLuaDedicatedLaunchDescription.
  ///
  /// In en, this message translates to:
  /// **'FlSteamLua starts Steam suspended and injects OpenSteamTool from the dedicated directory without using dwmapi.dll or version.dll as a loader.'**
  String get flSteamLuaDedicatedLaunchDescription;

  /// No description provided for @downloadsAndNetwork.
  ///
  /// In en, this message translates to:
  /// **'Downloads and network'**
  String get downloadsAndNetwork;

  /// No description provided for @cloudRedirectPlugin.
  ///
  /// In en, this message translates to:
  /// **'CloudRedirect save plugin'**
  String get cloudRedirectPlugin;

  /// No description provided for @cloudRedirectUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'CloudRedirect update available'**
  String get cloudRedirectUpdateAvailable;

  /// No description provided for @cloudRedirectVersion.
  ///
  /// In en, this message translates to:
  /// **'Latest version: {version}'**
  String cloudRedirectVersion(String version);

  /// No description provided for @pluginManagement.
  ///
  /// In en, this message translates to:
  /// **'Plugin management'**
  String get pluginManagement;

  /// No description provided for @cloudPluginOverview.
  ///
  /// In en, this message translates to:
  /// **'Plugin overview'**
  String get cloudPluginOverview;

  /// No description provided for @installOrUpdatePlugin.
  ///
  /// In en, this message translates to:
  /// **'Install or update plugin'**
  String get installOrUpdatePlugin;

  /// No description provided for @cloudRedirectPluginDescription.
  ///
  /// In en, this message translates to:
  /// **'Loaded by OpenSteamTool inside Steam to redirect cloud saves for added games.'**
  String get cloudRedirectPluginDescription;

  /// No description provided for @openSteamtoolCore.
  ///
  /// In en, this message translates to:
  /// **'OpenSteamTool core'**
  String get openSteamtoolCore;

  /// No description provided for @actions.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get actions;

  /// No description provided for @path.
  ///
  /// In en, this message translates to:
  /// **'Path'**
  String get path;

  /// No description provided for @removeCloudRedirectPlugin.
  ///
  /// In en, this message translates to:
  /// **'Remove CloudRedirect plugin'**
  String get removeCloudRedirectPlugin;

  /// No description provided for @removeCloudRedirectPluginDescription.
  ///
  /// In en, this message translates to:
  /// **'Disable kernel integration, back up and remove the CloudRedirect DLL from the Steam folder.'**
  String get removeCloudRedirectPluginDescription;

  /// No description provided for @officialAndLocalKernelPackagesAreCachedForOfflineSwitchingCloseSteamBeforeChangingIts.
  ///
  /// In en, this message translates to:
  /// **'Repository and local kernel packages are cached for offline switching. Close Steam before changing its files.'**
  String
  get officialAndLocalKernelPackagesAreCachedForOfflineSwitchingCloseSteamBeforeChangingIts;

  /// No description provided for @currentKernel.
  ///
  /// In en, this message translates to:
  /// **'Current kernel'**
  String get currentKernel;

  /// No description provided for @unknownVersion.
  ///
  /// In en, this message translates to:
  /// **'Unknown version'**
  String get unknownVersion;

  /// No description provided for @noKernelInstalled.
  ///
  /// In en, this message translates to:
  /// **'No kernel installed'**
  String get noKernelInstalled;

  /// No description provided for @disabled2.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get disabled2;

  /// No description provided for @selectYourSteamFolderInSettingsFirst.
  ///
  /// In en, this message translates to:
  /// **'Select your Steam folder in settings first.'**
  String get selectYourSteamFolderInSettingsFirst;

  /// No description provided for @bothInjectionEntriesAreActiveSelectOneEntry.
  ///
  /// In en, this message translates to:
  /// **'Both injection entries are active. Select one entry.'**
  String get bothInjectionEntriesAreActiveSelectOneEntry;

  /// No description provided for @enableKernel.
  ///
  /// In en, this message translates to:
  /// **'Enable kernel'**
  String get enableKernel;

  /// No description provided for @disableKernel.
  ///
  /// In en, this message translates to:
  /// **'Disable kernel'**
  String get disableKernel;

  /// No description provided for @kernelFilesWillBeRenamedAfterSavingABackupCloseSteamFirst.
  ///
  /// In en, this message translates to:
  /// **'Kernel files will be renamed after saving a backup. Close Steam first.'**
  String get kernelFilesWillBeRenamedAfterSavingABackupCloseSteamFirst;

  /// No description provided for @disable.
  ///
  /// In en, this message translates to:
  /// **'Disable'**
  String get disable;

  /// No description provided for @enable.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get enable;

  /// No description provided for @entryDwmapi.
  ///
  /// In en, this message translates to:
  /// **'Entry: dwmapi'**
  String get entryDwmapi;

  /// No description provided for @entryVersion.
  ///
  /// In en, this message translates to:
  /// **'Entry: version'**
  String get entryVersion;

  /// No description provided for @changeInjectionEntry.
  ///
  /// In en, this message translates to:
  /// **'Change injection entry'**
  String get changeInjectionEntry;

  /// No description provided for @onlyTheSelectedEntryWillRemainActiveCloseSteamFirst.
  ///
  /// In en, this message translates to:
  /// **'The selected primary entry will be enabled and other primary entries disabled; the backup entry keeps its current state. Close Steam first.'**
  String get onlyTheSelectedEntryWillRemainActiveCloseSteamFirst;

  /// No description provided for @fetchSteamSignatures.
  ///
  /// In en, this message translates to:
  /// **'Download compatibility data'**
  String get fetchSteamSignatures;

  /// No description provided for @uninstall.
  ///
  /// In en, this message translates to:
  /// **'Uninstall'**
  String get uninstall;

  /// No description provided for @availablePackages.
  ///
  /// In en, this message translates to:
  /// **'Available packages'**
  String get availablePackages;

  /// No description provided for @importZip.
  ///
  /// In en, this message translates to:
  /// **'Import ZIP'**
  String get importZip;

  /// No description provided for @refreshKernelReleases.
  ///
  /// In en, this message translates to:
  /// **'Refresh kernel releases'**
  String get refreshKernelReleases;

  /// No description provided for @refreshToLoadOfficialReleasesOrImportALocalKernelZip.
  ///
  /// In en, this message translates to:
  /// **'Refresh to load releases from the selected repository, or import a local kernel ZIP.'**
  String get refreshToLoadOfficialReleasesOrImportALocalKernelZip;

  /// No description provided for @active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// No description provided for @local2.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get local2;

  /// No description provided for @official.
  ///
  /// In en, this message translates to:
  /// **'Official'**
  String get official;

  /// No description provided for @cached.
  ///
  /// In en, this message translates to:
  /// **'Cached'**
  String get cached;

  /// No description provided for @notDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Not downloaded'**
  String get notDownloaded;

  /// No description provided for @downloadOnly.
  ///
  /// In en, this message translates to:
  /// **'Download only'**
  String get downloadOnly;

  /// No description provided for @downloadKernel.
  ///
  /// In en, this message translates to:
  /// **'Download kernel'**
  String get downloadKernel;

  /// No description provided for @switchLabel.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get switchLabel;

  /// No description provided for @deleteCache.
  ///
  /// In en, this message translates to:
  /// **'Delete cache'**
  String get deleteCache;

  /// No description provided for @deleteTheCachedPackageBackupsArePreserved.
  ///
  /// In en, this message translates to:
  /// **'Delete the cached {displayName} package? Backups are preserved.'**
  String deleteTheCachedPackageBackupsArePreserved(String displayName);

  /// No description provided for @switchAndRecoveryBackups.
  ///
  /// In en, this message translates to:
  /// **'Switch and recovery backups'**
  String get switchAndRecoveryBackups;

  /// No description provided for @kernelOperationBackups.
  ///
  /// In en, this message translates to:
  /// **'Kernel operation backups'**
  String get kernelOperationBackups;

  /// No description provided for @operationBackupRecovery.
  ///
  /// In en, this message translates to:
  /// **'Restore operation backups'**
  String get operationBackupRecovery;

  /// No description provided for @recoverLuaAndImports.
  ///
  /// In en, this message translates to:
  /// **'Lua edits and imported files'**
  String get recoverLuaAndImports;

  /// No description provided for @recoverKernelCleanupAndMigration.
  ///
  /// In en, this message translates to:
  /// **'Kernel cleanup and installation migration'**
  String get recoverKernelCleanupAndMigration;

  /// No description provided for @recoverCloudPluginAndMigration.
  ///
  /// In en, this message translates to:
  /// **'Cloud plugin and save migration'**
  String get recoverCloudPluginAndMigration;

  /// No description provided for @kernelBackupRetention.
  ///
  /// In en, this message translates to:
  /// **'Backup retention'**
  String get kernelBackupRetention;

  /// No description provided for @kernelBackupKeepCount.
  ///
  /// In en, this message translates to:
  /// **'Keep the latest {count} backups'**
  String kernelBackupKeepCount(int count);

  /// No description provided for @kernelBackupRetentionDescription.
  ///
  /// In en, this message translates to:
  /// **'Old backups are removed after a successful kernel operation. Backups from failed or interrupted operations are kept separately until you delete them.'**
  String get kernelBackupRetentionDescription;

  /// No description provided for @kernelBackupRetentionSaved.
  ///
  /// In en, this message translates to:
  /// **'Retention saved. Excess backups will be removed after the next successful kernel operation.'**
  String get kernelBackupRetentionSaved;

  /// No description provided for @kernelBackupPrune.
  ///
  /// In en, this message translates to:
  /// **'Remove excess backups'**
  String get kernelBackupPrune;

  /// No description provided for @kernelBackupPruneConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Keep the latest {count} ordinary backups and delete older ones? Protected backups will be kept.'**
  String kernelBackupPruneConfirmation(int count);

  /// No description provided for @kernelBackupPruned.
  ///
  /// In en, this message translates to:
  /// **'Removed {count} excess backups.'**
  String kernelBackupPruned(int count);

  /// No description provided for @kernelBackupDeleteConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Delete this backup permanently? It will no longer be available for recovery.'**
  String get kernelBackupDeleteConfirmation;

  /// No description provided for @kernelBackupProtected.
  ///
  /// In en, this message translates to:
  /// **'Protected recovery backup'**
  String get kernelBackupProtected;

  /// No description provided for @kernelBackupCleanupFailed.
  ///
  /// In en, this message translates to:
  /// **'The kernel operation completed, but old backups could not be cleaned up: {error}'**
  String kernelBackupCleanupFailed(String error);

  /// No description provided for @aRecoverableSnapshotIsSavedBeforeSwitchingOrUninstalling.
  ///
  /// In en, this message translates to:
  /// **'A recoverable snapshot is saved before switching or uninstalling.'**
  String get aRecoverableSnapshotIsSavedBeforeSwitchingOrUninstalling;

  /// No description provided for @restoreKernelBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore kernel backup'**
  String get restoreKernelBackup;

  /// No description provided for @restoreTheseFilesAndRemoveKernelFilesAbsentFromThisSnapshotCloseSteamFirst.
  ///
  /// In en, this message translates to:
  /// **'Restore these files and remove kernel files absent from this snapshot. Close Steam first.'**
  String
  get restoreTheseFilesAndRemoveKernelFilesAbsentFromThisSnapshotCloseSteamFirst;

  /// No description provided for @repository.
  ///
  /// In en, this message translates to:
  /// **'Repository'**
  String get repository;

  /// No description provided for @luaSavedTheOriginalWasBackedUp.
  ///
  /// In en, this message translates to:
  /// **'Lua saved. The original was backed up.'**
  String get luaSavedTheOriginalWasBackedUp;

  /// No description provided for @discardUnsavedChanges.
  ///
  /// In en, this message translates to:
  /// **'Discard unsaved changes?'**
  String get discardUnsavedChanges;

  /// No description provided for @theseChangesHaveNotBeenSavedToTheLuaFile.
  ///
  /// In en, this message translates to:
  /// **'These changes have not been saved to the Lua file.'**
  String get theseChangesHaveNotBeenSavedToTheLuaFile;

  /// No description provided for @enabled2.
  ///
  /// In en, this message translates to:
  /// **'enabled'**
  String get enabled2;

  /// No description provided for @commented.
  ///
  /// In en, this message translates to:
  /// **'commented'**
  String get commented;

  /// No description provided for @manifestPinsSaveToApply.
  ///
  /// In en, this message translates to:
  /// **'{changed} manifest pins {commented}. Save to apply.'**
  String manifestPinsSaveToApply(String changed, String commented);

  /// No description provided for @enablePins.
  ///
  /// In en, this message translates to:
  /// **'Enable pins'**
  String get enablePins;

  /// No description provided for @disablePins.
  ///
  /// In en, this message translates to:
  /// **'Disable pins'**
  String get disablePins;

  /// No description provided for @ctrlSToSaveOriginalBackedUpBeforeSavingLines.
  ///
  /// In en, this message translates to:
  /// **'Ctrl+S to save · Original backed up before saving · {value1} lines'**
  String ctrlSToSaveOriginalBackedUpBeforeSavingLines(String value1);

  /// No description provided for @directGithub.
  ///
  /// In en, this message translates to:
  /// **'Direct GitHub'**
  String get directGithub;

  /// No description provided for @testCoverSources.
  ///
  /// In en, this message translates to:
  /// **'Test scraping sources'**
  String get testCoverSources;

  /// No description provided for @testGithubDownloadSources.
  ///
  /// In en, this message translates to:
  /// **'Test GitHub download sources'**
  String get testGithubDownloadSources;

  /// No description provided for @testCancelled.
  ///
  /// In en, this message translates to:
  /// **'Test cancelled'**
  String get testCancelled;

  /// No description provided for @networkAndDownloadSources.
  ///
  /// In en, this message translates to:
  /// **'Network and download sources'**
  String get networkAndDownloadSources;

  /// No description provided for @proxySettings.
  ///
  /// In en, this message translates to:
  /// **'Proxy'**
  String get proxySettings;

  /// No description provided for @dartHttpProxy.
  ///
  /// In en, this message translates to:
  /// **'Dart HTTP proxy'**
  String get dartHttpProxy;

  /// No description provided for @followWindowsProxy.
  ///
  /// In en, this message translates to:
  /// **'Follow Windows system proxy'**
  String get followWindowsProxy;

  /// No description provided for @manualProxy.
  ///
  /// In en, this message translates to:
  /// **'Manual proxy'**
  String get manualProxy;

  /// No description provided for @directConnection.
  ///
  /// In en, this message translates to:
  /// **'No proxy (direct)'**
  String get directConnection;

  /// No description provided for @proxyUrl.
  ///
  /// In en, this message translates to:
  /// **'Proxy URL'**
  String get proxyUrl;

  /// No description provided for @proxyUrlHint.
  ///
  /// In en, this message translates to:
  /// **'Use an http:// or https:// proxy, for example http://127.0.0.1:7890.'**
  String get proxyUrlHint;

  /// No description provided for @proxySettingsDescription.
  ///
  /// In en, this message translates to:
  /// **'Applies only to network requests initiated by Dart HttpClient inside this app; browsers, Steam, and other processes use their own proxy settings. System mode reads the current Windows proxy configuration, manual mode specifies an HTTP proxy, and direct mode bypasses proxies.'**
  String get proxySettingsDescription;

  /// No description provided for @chooseCoverAndPublicDownloadSourcesForYourConnectionTestsShowCurrentResultsWithoutCha.
  ///
  /// In en, this message translates to:
  /// **'Choose cover and public download sources for your connection. Tests show current results without changing your preferences.'**
  String
  get chooseCoverAndPublicDownloadSourcesForYourConnectionTestsShowCurrentResultsWithoutCha;

  /// No description provided for @scrapeSource.
  ///
  /// In en, this message translates to:
  /// **'Scraping source'**
  String get scrapeSource;

  /// No description provided for @preferredSource.
  ///
  /// In en, this message translates to:
  /// **'Preferred source'**
  String get preferredSource;

  /// No description provided for @scrapeSourceDescription.
  ///
  /// In en, this message translates to:
  /// **'Used for library names and images. Image-only sources use Steam for names; automatic mode follows the selected provider\'s capabilities.'**
  String get scrapeSourceDescription;

  /// No description provided for @scrapeNamesAndImages.
  ///
  /// In en, this message translates to:
  /// **'Names and images'**
  String get scrapeNamesAndImages;

  /// No description provided for @scrapeImagesOnly.
  ///
  /// In en, this message translates to:
  /// **'Images only'**
  String get scrapeImagesOnly;

  /// No description provided for @scrapeSourceCapabilities.
  ///
  /// In en, this message translates to:
  /// **'{source} · {capabilities}'**
  String scrapeSourceCapabilities(String source, String capabilities);

  /// No description provided for @scrapeNameUnavailable.
  ///
  /// In en, this message translates to:
  /// **'{source} returned no game name'**
  String scrapeNameUnavailable(String source);

  /// No description provided for @githubDownloads.
  ///
  /// In en, this message translates to:
  /// **'GitHub downloads'**
  String get githubDownloads;

  /// No description provided for @preferredPublicDownloadSource.
  ///
  /// In en, this message translates to:
  /// **'Preferred public download source'**
  String get preferredPublicDownloadSource;

  /// No description provided for @customGithubMirror.
  ///
  /// In en, this message translates to:
  /// **'Custom GitHub mirror'**
  String get customGithubMirror;

  /// No description provided for @githubMirrorHint.
  ///
  /// In en, this message translates to:
  /// **'https://mirror.example.com'**
  String get githubMirrorHint;

  /// No description provided for @directDefault.
  ///
  /// In en, this message translates to:
  /// **'Direct (default)'**
  String get directDefault;

  /// No description provided for @mirrorsApplyOnlyToAnonymousPublicGithubFileDownloadsSignInApiTokenAndCredentialBearin.
  ///
  /// In en, this message translates to:
  /// **'Mirrors apply only to anonymous public GitHub file downloads. Sign-in, API, token and credential-bearing requests do not use mirrors, while still following the Dart proxy above. The selected mirror processes those public download requests.'**
  String
  get mirrorsApplyOnlyToAnonymousPublicGithubFileDownloadsSignInApiTokenAndCredentialBearin;

  /// No description provided for @testPublicDownloadSources.
  ///
  /// In en, this message translates to:
  /// **'Test public download sources'**
  String get testPublicDownloadSources;

  /// No description provided for @testingSourcesViewOrCancelTheOperationInGlobalTasksNavigationKeepsItRunning.
  ///
  /// In en, this message translates to:
  /// **'Testing sources. View or cancel the operation in global tasks; navigation keeps it running.'**
  String
  get testingSourcesViewOrCancelTheOperationInGlobalTasksNavigationKeepsItRunning;

  /// No description provided for @failed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get failed;

  /// No description provided for @gameManagement2.
  ///
  /// In en, this message translates to:
  /// **'Game management'**
  String get gameManagement2;

  /// No description provided for @patchSettings.
  ///
  /// In en, this message translates to:
  /// **'Patch tools'**
  String get patchSettings;

  /// No description provided for @patchSettingsDescription.
  ///
  /// In en, this message translates to:
  /// **'Verify game files, manage Goldberg and download network patches.'**
  String get patchSettingsDescription;

  /// No description provided for @patchTools.
  ///
  /// In en, this message translates to:
  /// **'Patch tools'**
  String get patchTools;

  /// No description provided for @patchToolsDescription.
  ///
  /// In en, this message translates to:
  /// **'Inspect game files, download network patches, and manage their installation from a game-bound patch inventory.'**
  String get patchToolsDescription;

  /// No description provided for @gamePatchDownload.
  ///
  /// In en, this message translates to:
  /// **'Game patch download'**
  String get gamePatchDownload;

  /// No description provided for @gamePatchDownloadDescription.
  ///
  /// In en, this message translates to:
  /// **'Download network patch archives, then install or uninstall them from the patch manager.'**
  String get gamePatchDownloadDescription;

  /// No description provided for @goldbergEmulator.
  ///
  /// In en, this message translates to:
  /// **'Goldberg emulator'**
  String get goldbergEmulator;

  /// No description provided for @goldbergSettings.
  ///
  /// In en, this message translates to:
  /// **'Goldberg settings'**
  String get goldbergSettings;

  /// No description provided for @goldbergDescription.
  ///
  /// In en, this message translates to:
  /// **'Download, deploy and configure the Goldberg emulator for this game.'**
  String get goldbergDescription;

  /// No description provided for @goldbergSettingsFooter.
  ///
  /// In en, this message translates to:
  /// **'Only the standardized Goldberg deployment is automated. Generic patch archives remain manual.'**
  String get goldbergSettingsFooter;

  /// No description provided for @authorizationTicketDescription.
  ///
  /// In en, this message translates to:
  /// **'Import and verify TXT or CW ticket files'**
  String get authorizationTicketDescription;

  /// No description provided for @matchingLua.
  ///
  /// In en, this message translates to:
  /// **'Matching Lua'**
  String get matchingLua;

  /// No description provided for @matchingLuaFound.
  ///
  /// In en, this message translates to:
  /// **'A matching Lua file was found for this game.'**
  String get matchingLuaFound;

  /// No description provided for @matchingLuaMissing.
  ///
  /// In en, this message translates to:
  /// **'No matching Lua file was found. The ticket can still be applied.'**
  String get matchingLuaMissing;

  /// No description provided for @networkSource.
  ///
  /// In en, this message translates to:
  /// **'Network source'**
  String get networkSource;

  /// No description provided for @selectedPatch.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get selectedPatch;

  /// No description provided for @loadPatches.
  ///
  /// In en, this message translates to:
  /// **'Load patches'**
  String get loadPatches;

  /// No description provided for @patchSourceLoaded.
  ///
  /// In en, this message translates to:
  /// **'Loaded {count} patch options.'**
  String patchSourceLoaded(String count);

  /// No description provided for @choosePatchType.
  ///
  /// In en, this message translates to:
  /// **'Choose a patch type first.'**
  String get choosePatchType;

  /// No description provided for @patchType.
  ///
  /// In en, this message translates to:
  /// **'Patch type'**
  String get patchType;

  /// No description provided for @noPatchesAvailable.
  ///
  /// In en, this message translates to:
  /// **'No patches available'**
  String get noPatchesAvailable;

  /// No description provided for @noPatchesAvailableDescription.
  ///
  /// In en, this message translates to:
  /// **'This game has no entry in the configured network patch table.'**
  String get noPatchesAvailableDescription;

  /// No description provided for @downloadingPatch.
  ///
  /// In en, this message translates to:
  /// **'Downloading {label}'**
  String downloadingPatch(String label);

  /// No description provided for @downloadPatch.
  ///
  /// In en, this message translates to:
  /// **'Download patch'**
  String get downloadPatch;

  /// No description provided for @patchDownloadComplete.
  ///
  /// In en, this message translates to:
  /// **'Downloaded {files} files ({size}) to {path}.'**
  String patchDownloadComplete(String files, String size, String path);

  /// No description provided for @patchDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Patch download failed: {error}'**
  String patchDownloadFailed(String error);

  /// No description provided for @patchExtracted.
  ///
  /// In en, this message translates to:
  /// **'Patch extracted'**
  String get patchExtracted;

  /// No description provided for @virtualMachinePatch.
  ///
  /// In en, this message translates to:
  /// **'Virtual machine (BuildID: {buildId})'**
  String virtualMachinePatch(String buildId);

  /// No description provided for @v38Patch.
  ///
  /// In en, this message translates to:
  /// **'V38 patch'**
  String get v38Patch;

  /// No description provided for @onlinePatch.
  ///
  /// In en, this message translates to:
  /// **'Online patch (fix)'**
  String get onlinePatch;

  /// No description provided for @offlinePatch.
  ///
  /// In en, this message translates to:
  /// **'Local file patch'**
  String get offlinePatch;

  /// No description provided for @vbsPatch.
  ///
  /// In en, this message translates to:
  /// **'VBS patch'**
  String get vbsPatch;

  /// No description provided for @vnsScript.
  ///
  /// In en, this message translates to:
  /// **'VNS script'**
  String get vnsScript;

  /// No description provided for @configurationScripts.
  ///
  /// In en, this message translates to:
  /// **'Configuration scripts'**
  String get configurationScripts;

  /// No description provided for @configurationScriptLabel.
  ///
  /// In en, this message translates to:
  /// **'{label} · configuration script'**
  String configurationScriptLabel(String label);

  /// No description provided for @vbsConfigurationScript.
  ///
  /// In en, this message translates to:
  /// **'VBS'**
  String get vbsConfigurationScript;

  /// No description provided for @vnsConfigurationScript.
  ///
  /// In en, this message translates to:
  /// **'VNS'**
  String get vnsConfigurationScript;

  /// No description provided for @virtualMachinePrerequisite.
  ///
  /// In en, this message translates to:
  /// **'Required before using a virtual-machine patch.'**
  String get virtualMachinePrerequisite;

  /// No description provided for @configurationScriptDescription.
  ///
  /// In en, this message translates to:
  /// **'A pre-run configuration script. It is not installed as a game patch.'**
  String get configurationScriptDescription;

  /// No description provided for @patchManifestVersion.
  ///
  /// In en, this message translates to:
  /// **'{count} manifest versions from the patch source'**
  String patchManifestVersion(String count);

  /// No description provided for @lockPatchVersion.
  ///
  /// In en, this message translates to:
  /// **'Lock patch version'**
  String get lockPatchVersion;

  /// No description provided for @patchManifestLockConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Lock this patch\'s manifest versions in {gameName}\'s Lua configuration? This will modify the game\'s Lua file.\n\n{changes}'**
  String patchManifestLockConfirmation(String gameName, String changes);

  /// No description provided for @patchManifestLockChange.
  ///
  /// In en, this message translates to:
  /// **'Depot {depotId}: currently locked to {currentVersion} → will lock to {targetVersion}'**
  String patchManifestLockChange(
    String depotId,
    String currentVersion,
    String targetVersion,
  );

  /// No description provided for @manifestVersionNotLocked.
  ///
  /// In en, this message translates to:
  /// **'Not locked'**
  String get manifestVersionNotLocked;

  /// No description provided for @patchManifestLockUnavailable.
  ///
  /// In en, this message translates to:
  /// **'A matching Lua file is required to lock manifest versions.'**
  String get patchManifestLockUnavailable;

  /// No description provided for @lockVersion.
  ///
  /// In en, this message translates to:
  /// **'Lock version'**
  String get lockVersion;

  /// No description provided for @lockingPatchVersion.
  ///
  /// In en, this message translates to:
  /// **'Locking the manifest versions from the patch source'**
  String get lockingPatchVersion;

  /// No description provided for @patchVersionLocked.
  ///
  /// In en, this message translates to:
  /// **'The patch manifest versions were written to the Lua file.'**
  String get patchVersionLocked;

  /// No description provided for @downloadedPatches.
  ///
  /// In en, this message translates to:
  /// **'Downloaded patches'**
  String get downloadedPatches;

  /// No description provided for @downloadedPatchesDescription.
  ///
  /// In en, this message translates to:
  /// **'Install or uninstall downloaded patch archives for a bound game.'**
  String get downloadedPatchesDescription;

  /// No description provided for @install.
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get install;

  /// No description provided for @installPatch.
  ///
  /// In en, this message translates to:
  /// **'Install patch'**
  String get installPatch;

  /// No description provided for @patchInstallComplete.
  ///
  /// In en, this message translates to:
  /// **'The patch was installed and the original files were backed up.'**
  String get patchInstallComplete;

  /// No description provided for @patchPackage.
  ///
  /// In en, this message translates to:
  /// **'Patch package'**
  String get patchPackage;

  /// No description provided for @patchFileCount.
  ///
  /// In en, this message translates to:
  /// **'{count} files'**
  String patchFileCount(String count);

  /// No description provided for @installedPatchState.
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get installedPatchState;

  /// No description provided for @patchConflictTitle.
  ///
  /// In en, this message translates to:
  /// **'Possible conflict'**
  String get patchConflictTitle;

  /// No description provided for @patchConflictWarning.
  ///
  /// In en, this message translates to:
  /// **'{count} files were already touched by an installed patch. Installing this archive may override its files.'**
  String patchConflictWarning(String count);

  /// No description provided for @patchWillReplaceFiles.
  ///
  /// In en, this message translates to:
  /// **'Files to back up and replace'**
  String get patchWillReplaceFiles;

  /// No description provided for @noFilesWillBeReplaced.
  ///
  /// In en, this message translates to:
  /// **'No existing game files will be replaced.'**
  String get noFilesWillBeReplaced;

  /// No description provided for @patchWillAddFiles.
  ///
  /// In en, this message translates to:
  /// **'Files to add'**
  String get patchWillAddFiles;

  /// No description provided for @noFilesWillBeAdded.
  ///
  /// In en, this message translates to:
  /// **'This patch adds no new files.'**
  String get noFilesWillBeAdded;

  /// No description provided for @andMoreFiles.
  ///
  /// In en, this message translates to:
  /// **'and {count} more files'**
  String andMoreFiles(String count);

  /// No description provided for @uninstallPatch.
  ///
  /// In en, this message translates to:
  /// **'Uninstall patch'**
  String get uninstallPatch;

  /// No description provided for @uninstallPatchConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Restore the original files recorded by the patch manifest and remove files added by this patch?'**
  String get uninstallPatchConfirmation;

  /// No description provided for @patchUninstallComplete.
  ///
  /// In en, this message translates to:
  /// **'The patch was uninstalled and the recorded files were restored.'**
  String get patchUninstallComplete;

  /// No description provided for @patchArchiveUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The downloaded patch archive is no longer available.'**
  String get patchArchiveUnavailable;

  /// No description provided for @gameVersionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The Steam build ID could not be read from appmanifest. Patch files cannot be changed safely without it.'**
  String get gameVersionUnavailable;

  /// No description provided for @gameBuildVersion.
  ///
  /// In en, this message translates to:
  /// **'Steam build {version}'**
  String gameBuildVersion(String version);

  /// No description provided for @gameVersionMismatchShort.
  ///
  /// In en, this message translates to:
  /// **'backup invalid for the current game version'**
  String get gameVersionMismatchShort;

  /// No description provided for @patchVersionChangedBeforeInstall.
  ///
  /// In en, this message translates to:
  /// **'The game version changed after the existing patch was installed. Uninstall the existing patch and validate the game files in Steam before installing another patch.'**
  String get patchVersionChangedBeforeInstall;

  /// No description provided for @patchBackupInvalidatedTitle.
  ///
  /// In en, this message translates to:
  /// **'Game version changed'**
  String get patchBackupInvalidatedTitle;

  /// No description provided for @patchBackupInvalidatedMessage.
  ///
  /// In en, this message translates to:
  /// **'The patch was installed for build {installed}, but the current build is {current}. FlSteamLua removed files added by this patch and kept existing game files unchanged because the old-version backup is no longer safe. Validate the game files in Steam to restore updated originals.'**
  String patchBackupInvalidatedMessage(String installed, String current);

  /// No description provided for @bindGame.
  ///
  /// In en, this message translates to:
  /// **'Bind game'**
  String get bindGame;

  /// No description provided for @boundGame.
  ///
  /// In en, this message translates to:
  /// **'{game} · AppID {appId}'**
  String boundGame(String game, String appId);

  /// No description provided for @bindGameToManagePatches.
  ///
  /// In en, this message translates to:
  /// **'Bind a game to manage patches'**
  String get bindGameToManagePatches;

  /// No description provided for @bindGameToManagePatchesDescription.
  ///
  /// In en, this message translates to:
  /// **'Patch installation, conflict checks, backups, and uninstall records belong to one installed game.'**
  String get bindGameToManagePatchesDescription;

  /// No description provided for @gameDirectoryRequiredForPatchManager.
  ///
  /// In en, this message translates to:
  /// **'Game directory required'**
  String get gameDirectoryRequiredForPatchManager;

  /// No description provided for @gameDirectoryRequiredForPatchManagerDescription.
  ///
  /// In en, this message translates to:
  /// **'The patch manager cannot install or uninstall files until this game has a local installation directory.'**
  String get gameDirectoryRequiredForPatchManagerDescription;

  /// No description provided for @installedPatches.
  ///
  /// In en, this message translates to:
  /// **'Installed patches'**
  String get installedPatches;

  /// No description provided for @noInstalledPatches.
  ///
  /// In en, this message translates to:
  /// **'No patch from this manager is currently installed.'**
  String get noInstalledPatches;

  /// No description provided for @installedAtLabel.
  ///
  /// In en, this message translates to:
  /// **'Installed {date}'**
  String installedAtLabel(String date);

  /// No description provided for @patchArchives.
  ///
  /// In en, this message translates to:
  /// **'Downloaded archives'**
  String get patchArchives;

  /// No description provided for @noDownloadedPatches.
  ///
  /// In en, this message translates to:
  /// **'No downloaded patches'**
  String get noDownloadedPatches;

  /// No description provided for @noDownloadedPatchesDescription.
  ///
  /// In en, this message translates to:
  /// **'Drop patch archives here or import files.'**
  String get noDownloadedPatchesDescription;

  /// No description provided for @gameDirectoryUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The game directory is unavailable.'**
  String get gameDirectoryUnavailable;

  /// No description provided for @emulatorNotDownloaded.
  ///
  /// In en, this message translates to:
  /// **'No Goldberg release is cached.'**
  String get emulatorNotDownloaded;

  /// No description provided for @currentEmulatorVersion.
  ///
  /// In en, this message translates to:
  /// **'Cached version: {version}'**
  String currentEmulatorVersion(String version);

  /// No description provided for @goldbergDeployDescription.
  ///
  /// In en, this message translates to:
  /// **'Replace the Steam API DLLs found in this game with the cached Goldberg build.'**
  String get goldbergDeployDescription;

  /// No description provided for @connectionAndIdentity.
  ///
  /// In en, this message translates to:
  /// **'Connection and identity'**
  String get connectionAndIdentity;

  /// No description provided for @steamId.
  ///
  /// In en, this message translates to:
  /// **'SteamID'**
  String get steamId;

  /// No description provided for @dlcIds.
  ///
  /// In en, this message translates to:
  /// **'DLC IDs'**
  String get dlcIds;

  /// No description provided for @depotIds.
  ///
  /// In en, this message translates to:
  /// **'Depot IDs'**
  String get depotIds;

  /// No description provided for @steamInterfaces.
  ///
  /// In en, this message translates to:
  /// **'Steam interfaces'**
  String get steamInterfaces;

  /// No description provided for @steamInput.
  ///
  /// In en, this message translates to:
  /// **'Steam Input'**
  String get steamInput;

  /// No description provided for @contentConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Content configuration'**
  String get contentConfiguration;

  /// No description provided for @behavior.
  ///
  /// In en, this message translates to:
  /// **'Behavior'**
  String get behavior;

  /// No description provided for @configurationActions.
  ///
  /// In en, this message translates to:
  /// **'Configuration actions'**
  String get configurationActions;

  /// No description provided for @jsonDefinitions.
  ///
  /// In en, this message translates to:
  /// **'JSON definitions'**
  String get jsonDefinitions;

  /// No description provided for @luaExtraction.
  ///
  /// In en, this message translates to:
  /// **'Lua extraction'**
  String get luaExtraction;

  /// No description provided for @extractionStageWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting to extract'**
  String get extractionStageWaiting;

  /// No description provided for @extractionStageConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to Steam'**
  String get extractionStageConnecting;

  /// No description provided for @extractionStageReading.
  ///
  /// In en, this message translates to:
  /// **'Reading Steam data'**
  String get extractionStageReading;

  /// No description provided for @extractionStageExtracting.
  ///
  /// In en, this message translates to:
  /// **'Collecting extracted files'**
  String get extractionStageExtracting;

  /// No description provided for @extractionStageWriting.
  ///
  /// In en, this message translates to:
  /// **'Writing to the folder'**
  String get extractionStageWriting;

  /// No description provided for @extractionOutputFolder.
  ///
  /// In en, this message translates to:
  /// **'Output folder'**
  String get extractionOutputFolder;

  /// No description provided for @luaExtractionAppIdsHint.
  ///
  /// In en, this message translates to:
  /// **'Enter one or more AppIDs…'**
  String get luaExtractionAppIdsHint;

  /// No description provided for @luaExtractionDescription.
  ///
  /// In en, this message translates to:
  /// **'Extract game Lua files and manifests'**
  String get luaExtractionDescription;

  /// No description provided for @luaExtractionBatchHint.
  ///
  /// In en, this message translates to:
  /// **'Enter one or more AppIDs, separated by spaces, commas or new lines. Picking a local game adds it to the list.'**
  String get luaExtractionBatchHint;

  /// No description provided for @luaExtractionManagedOutput.
  ///
  /// In en, this message translates to:
  /// **'The app manages extraction files. Tasks show live progress and logs; completed files are available from extraction history.'**
  String get luaExtractionManagedOutput;

  /// No description provided for @luaExtractionAccountHint.
  ///
  /// In en, this message translates to:
  /// **'The selected account connects independently of the Steam client. Current is the default; you can select a remembered account or sign in to another account.'**
  String get luaExtractionAccountHint;

  /// No description provided for @luaExtractionDefaultAccount.
  ///
  /// In en, this message translates to:
  /// **'Current · {accountName}'**
  String luaExtractionDefaultAccount(String accountName);

  /// No description provided for @luaExtractionCredentialsRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your account name and password.'**
  String get luaExtractionCredentialsRequired;

  /// No description provided for @luaExtractionSignInRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to {accountName} from the extraction page, then retry the task.'**
  String luaExtractionSignInRequired(String accountName);

  /// No description provided for @luaExtractionQueued.
  ///
  /// In en, this message translates to:
  /// **'{count} extraction tasks added. You can continue adding games.'**
  String luaExtractionQueued(int count);

  /// No description provided for @luaExtractionWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting to extract AppID {appId}'**
  String luaExtractionWaiting(String appId);

  /// No description provided for @luaExtractionUsingAccount.
  ///
  /// In en, this message translates to:
  /// **'Connecting extraction account {accountName}'**
  String luaExtractionUsingAccount(String accountName);

  /// No description provided for @luaExtractionQueryingApp.
  ///
  /// In en, this message translates to:
  /// **'Querying Steam app {appId}'**
  String luaExtractionQueryingApp(String appId);

  /// No description provided for @luaExtractionRequestingKey.
  ///
  /// In en, this message translates to:
  /// **'Requesting depot key {id}'**
  String luaExtractionRequestingKey(String id);

  /// No description provided for @luaExtractionDownloadingManifest.
  ///
  /// In en, this message translates to:
  /// **'Downloading manifest for depot {id}'**
  String luaExtractionDownloadingManifest(String id);

  /// No description provided for @luaExtractionManifestCode.
  ///
  /// In en, this message translates to:
  /// **'Requesting manifest code for depot {id}'**
  String luaExtractionManifestCode(String id);

  /// No description provided for @luaExtractionContentServer.
  ///
  /// In en, this message translates to:
  /// **'Selecting a Steam content server'**
  String get luaExtractionContentServer;

  /// No description provided for @luaExtractionCdnAuthorization.
  ///
  /// In en, this message translates to:
  /// **'Requesting CDN authorization for depot {id}'**
  String luaExtractionCdnAuthorization(String id);

  /// No description provided for @luaExtractionDlcWarning.
  ///
  /// In en, this message translates to:
  /// **'DLC {id}: {error}'**
  String luaExtractionDlcWarning(String id, String error);

  /// No description provided for @luaExtractionDepotWarning.
  ///
  /// In en, this message translates to:
  /// **'Depot {id}: {error}'**
  String luaExtractionDepotWarning(String id, String error);

  /// No description provided for @luaExtractionManifestWarning.
  ///
  /// In en, this message translates to:
  /// **'Manifest {id}: {error}'**
  String luaExtractionManifestWarning(String id, String error);

  /// No description provided for @luaExtractionNoKeys.
  ///
  /// In en, this message translates to:
  /// **'No authorized depot keys were returned. Check that this account owns the game.'**
  String get luaExtractionNoKeys;

  /// No description provided for @luaExtractionCompletedWithWarnings.
  ///
  /// In en, this message translates to:
  /// **'{keys} depot keys · {manifests} manifests · {count} items incomplete'**
  String luaExtractionCompletedWithWarnings(
    String keys,
    String manifests,
    int count,
  );

  /// No description provided for @luaExtractionHistory.
  ///
  /// In en, this message translates to:
  /// **'Extraction history'**
  String get luaExtractionHistory;

  /// No description provided for @luaExtractionHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No extraction history'**
  String get luaExtractionHistoryEmpty;

  /// No description provided for @luaExtractionHistoryEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Completed extractions appear here. Share Lua files or the complete ZIP, extract again, or delete files.'**
  String get luaExtractionHistoryEmptyHint;

  /// No description provided for @luaExtractionShareLua.
  ///
  /// In en, this message translates to:
  /// **'Share Lua'**
  String get luaExtractionShareLua;

  /// No description provided for @luaExtractionShareZip.
  ///
  /// In en, this message translates to:
  /// **'Share complete ZIP'**
  String get luaExtractionShareZip;

  /// No description provided for @luaExtractionShared.
  ///
  /// In en, this message translates to:
  /// **'Extraction files shared'**
  String get luaExtractionShared;

  /// No description provided for @luaExtractionShareUnavailable.
  ///
  /// In en, this message translates to:
  /// **'File sharing is unavailable. Open the extraction folder to access the files.'**
  String get luaExtractionShareUnavailable;

  /// No description provided for @luaExtractionDeleteConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} extraction records and their saved files?'**
  String luaExtractionDeleteConfirmation(int count);

  /// No description provided for @luaExtractionDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted {count} extraction records'**
  String luaExtractionDeleted(int count);

  /// No description provided for @denuvoExtractionTask.
  ///
  /// In en, this message translates to:
  /// **'Extract tickets · {name}'**
  String denuvoExtractionTask(String name);

  /// No description provided for @denuvoExtractionWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting to extract tickets for {name}'**
  String denuvoExtractionWaiting(String name);

  /// No description provided for @denuvoExtractionReading.
  ///
  /// In en, this message translates to:
  /// **'Reading tickets for {name} from local Steam'**
  String denuvoExtractionReading(String name);

  /// No description provided for @denuvoExtractionSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving tickets and extraction history'**
  String get denuvoExtractionSaving;

  /// No description provided for @denuvoExtractionSaved.
  ///
  /// In en, this message translates to:
  /// **'Tickets for {name} saved to extraction history'**
  String denuvoExtractionSaved(String name);

  /// No description provided for @denuvoExtractionValidityNotice.
  ///
  /// In en, this message translates to:
  /// **'Obtaining ETicket starts a 30-minute validity window immediately. Exporting again does not fetch new Steam credentials or reset the timer.'**
  String get denuvoExtractionValidityNotice;

  /// No description provided for @denuvoExtractionQueued.
  ///
  /// In en, this message translates to:
  /// **'Ticket extraction added to tasks. You can continue extracting other games.'**
  String get denuvoExtractionQueued;

  /// No description provided for @denuvoExtractionManagedOutput.
  ///
  /// In en, this message translates to:
  /// **'The app manages ticket files. View progress and logs in Tasks, and manage completed files from extraction history in the toolbar.'**
  String get denuvoExtractionManagedOutput;

  /// No description provided for @denuvoExtractionHistory.
  ///
  /// In en, this message translates to:
  /// **'Ticket extraction history'**
  String get denuvoExtractionHistory;

  /// No description provided for @denuvoExtractionHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No ticket extraction history'**
  String get denuvoExtractionHistoryEmpty;

  /// No description provided for @denuvoExtractionShared.
  ///
  /// In en, this message translates to:
  /// **'Ticket file shared'**
  String get denuvoExtractionShared;

  /// No description provided for @denuvoExtractionExported.
  ///
  /// In en, this message translates to:
  /// **'Ticket file exported'**
  String get denuvoExtractionExported;

  /// No description provided for @denuvoExtractionDeleteConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} ticket extraction records and their saved files?'**
  String denuvoExtractionDeleteConfirmation(int count);

  /// No description provided for @denuvoShareTxt.
  ///
  /// In en, this message translates to:
  /// **'Share TXT tickets'**
  String get denuvoShareTxt;

  /// No description provided for @denuvoShareCw.
  ///
  /// In en, this message translates to:
  /// **'Share CW tickets'**
  String get denuvoShareCw;

  /// No description provided for @denuvoExtractionRecordedAt.
  ///
  /// In en, this message translates to:
  /// **'Extracted · {time}'**
  String denuvoExtractionRecordedAt(String time);

  /// No description provided for @denuvoCwExportedAt.
  ///
  /// In en, this message translates to:
  /// **'Latest CW export · {time}'**
  String denuvoCwExportedAt(String time);

  /// No description provided for @denuvoDeleteExpiredRecords.
  ///
  /// In en, this message translates to:
  /// **'Delete records with expired ETickets'**
  String get denuvoDeleteExpiredRecords;

  /// No description provided for @denuvoTicketExtraction.
  ///
  /// In en, this message translates to:
  /// **'Denuvo ticket extraction'**
  String get denuvoTicketExtraction;

  /// No description provided for @denuvoTicketExtractionDescription.
  ///
  /// In en, this message translates to:
  /// **'Extract AppTicket and ETicket from the signed-in local Steam user. The account must own the game.'**
  String get denuvoTicketExtractionDescription;

  /// No description provided for @denuvoTicketExtractionSummary.
  ///
  /// In en, this message translates to:
  /// **'Extract game authorization tickets from Steam'**
  String get denuvoTicketExtractionSummary;

  /// No description provided for @steamLoginRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Steam before extracting Lua content.'**
  String get steamLoginRequired;

  /// No description provided for @useLocalSteamLogin.
  ///
  /// In en, this message translates to:
  /// **'Use local Steam login'**
  String get useLocalSteamLogin;

  /// No description provided for @useLocalSteamLoginDescription.
  ///
  /// In en, this message translates to:
  /// **'Read the signed-in Steam account from local.vdf without entering a password.'**
  String get useLocalSteamLoginDescription;

  /// No description provided for @localSteamLoginUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No usable local Steam login was found. Start Steam and sign in, or use the manual login below.'**
  String get localSteamLoginUnavailable;

  /// No description provided for @realOwnershipRequiredNotice.
  ///
  /// In en, this message translates to:
  /// **'Real ownership is required: only use extraction for games you personally own. This app does not verify purchases.'**
  String get realOwnershipRequiredNotice;

  /// No description provided for @notSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Not signed in'**
  String get notSignedIn;

  /// No description provided for @luaLoginDescription.
  ///
  /// In en, this message translates to:
  /// **'Extraction will try the local Steam session. You can also sign in from the account page.'**
  String get luaLoginDescription;

  /// No description provided for @appIdForExtraction.
  ///
  /// In en, this message translates to:
  /// **'Game AppID'**
  String get appIdForExtraction;

  /// No description provided for @outputDirectory.
  ///
  /// In en, this message translates to:
  /// **'Output directory'**
  String get outputDirectory;

  /// No description provided for @useDefaultOutputDirectory.
  ///
  /// In en, this message translates to:
  /// **'Use the application downloads directory'**
  String get useDefaultOutputDirectory;

  /// No description provided for @extractionTarget.
  ///
  /// In en, this message translates to:
  /// **'Extraction target'**
  String get extractionTarget;

  /// No description provided for @extractionOptions.
  ///
  /// In en, this message translates to:
  /// **'Extraction options'**
  String get extractionOptions;

  /// No description provided for @copyAchievements.
  ///
  /// In en, this message translates to:
  /// **'Include local achievement cache'**
  String get copyAchievements;

  /// No description provided for @extractionResult.
  ///
  /// In en, this message translates to:
  /// **'Extraction result'**
  String get extractionResult;

  /// No description provided for @extractingLua.
  ///
  /// In en, this message translates to:
  /// **'Extracting Lua for AppID {appId}'**
  String extractingLua(String appId);

  /// No description provided for @extractLua.
  ///
  /// In en, this message translates to:
  /// **'Extract Lua'**
  String get extractLua;

  /// No description provided for @luaExtractionComplete.
  ///
  /// In en, this message translates to:
  /// **'{keys} depot keys · {manifests} manifests'**
  String luaExtractionComplete(String keys, String manifests);

  /// No description provided for @ownershipRequired.
  ///
  /// In en, this message translates to:
  /// **'This Steam account does not truly own this game.'**
  String get ownershipRequired;

  /// No description provided for @steamMustBeRunningAndSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Start Steam and sign in to the account that owns this game first.'**
  String get steamMustBeRunningAndSignedIn;

  /// No description provided for @outputDirectoryDoesNotExist.
  ///
  /// In en, this message translates to:
  /// **'The output directory does not exist.'**
  String get outputDirectoryDoesNotExist;

  /// No description provided for @ticketExtractionFileHeader.
  ///
  /// In en, this message translates to:
  /// **'Extracted by FlSteamLua. Use the ticket before it expires.'**
  String get ticketExtractionFileHeader;

  /// No description provided for @ticketExtractionComplete.
  ///
  /// In en, this message translates to:
  /// **'Ticket written to {path}'**
  String ticketExtractionComplete(String path);

  /// No description provided for @ticketExtractionOptions.
  ///
  /// In en, this message translates to:
  /// **'Ticket options'**
  String get ticketExtractionOptions;

  /// No description provided for @extractDenuvoTicket.
  ///
  /// In en, this message translates to:
  /// **'Extract tickets'**
  String get extractDenuvoTicket;

  /// No description provided for @openAuthorizationPage.
  ///
  /// In en, this message translates to:
  /// **'Open authorization page'**
  String get openAuthorizationPage;

  /// No description provided for @patchesRestore.
  ///
  /// In en, this message translates to:
  /// **'Patches & restore'**
  String get patchesRestore;

  /// No description provided for @tickets.
  ///
  /// In en, this message translates to:
  /// **'Tickets'**
  String get tickets;

  /// No description provided for @gameDirectory.
  ///
  /// In en, this message translates to:
  /// **'Game directory'**
  String get gameDirectory;

  /// No description provided for @selectGameDirectory.
  ///
  /// In en, this message translates to:
  /// **'Select game directory'**
  String get selectGameDirectory;

  /// No description provided for @choose.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get choose;

  /// No description provided for @patchInstallation.
  ///
  /// In en, this message translates to:
  /// **'Patch installation'**
  String get patchInstallation;

  /// No description provided for @previewFilesBeforeInstallationOriginalsAreBackedUpAndLaterChangesAreCheckedBeforeRest.
  ///
  /// In en, this message translates to:
  /// **'Preview files before installation. Originals are backed up, and later changes are checked before restoration.'**
  String
  get previewFilesBeforeInstallationOriginalsAreBackedUpAndLaterChangesAreCheckedBeforeRest;

  /// No description provided for @choosePatchArchive.
  ///
  /// In en, this message translates to:
  /// **'Choose patch archive'**
  String get choosePatchArchive;

  /// No description provided for @inspectExecutable.
  ///
  /// In en, this message translates to:
  /// **'Inspect executable'**
  String get inspectExecutable;

  /// No description provided for @downloadTheUpstreamWindowsReleaseOnDemandDeploymentReplacesExistingSteamApiDllsAndCre.
  ///
  /// In en, this message translates to:
  /// **'Download the upstream Windows release on demand. Deployment replaces existing Steam API DLLs and creates a restorable backup; edit configuration in the next tab.'**
  String
  get downloadTheUpstreamWindowsReleaseOnDemandDeploymentReplacesExistingSteamApiDllsAndCre;

  /// No description provided for @downloadUpdateEmulator.
  ///
  /// In en, this message translates to:
  /// **'Download/update emulator'**
  String get downloadUpdateEmulator;

  /// No description provided for @deployGoldberg.
  ///
  /// In en, this message translates to:
  /// **'Deploy Goldberg'**
  String get deployGoldberg;

  /// No description provided for @replaceSteamApiDllsInThisGameDirectoryOriginalFilesWillBeSavedInApplicationBackups.
  ///
  /// In en, this message translates to:
  /// **'Replace Steam API DLLs in this game directory? Original files will be saved in application backups.'**
  String
  get replaceSteamApiDllsInThisGameDirectoryOriginalFilesWillBeSavedInApplicationBackups;

  /// No description provided for @deployToThisGame.
  ///
  /// In en, this message translates to:
  /// **'Deploy to this game'**
  String get deployToThisGame;

  /// No description provided for @patchBackups.
  ///
  /// In en, this message translates to:
  /// **'Patch backups'**
  String get patchBackups;

  /// No description provided for @noPatchBackupsForThisGame.
  ///
  /// In en, this message translates to:
  /// **'No patch backups for this game.'**
  String get noPatchBackupsForThisGame;

  /// No description provided for @restored.
  ///
  /// In en, this message translates to:
  /// **'Restored'**
  String get restored;

  /// No description provided for @available.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get available;

  /// No description provided for @restore2.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore2;

  /// No description provided for @inspectPatchArchive.
  ///
  /// In en, this message translates to:
  /// **'Inspect patch archive'**
  String get inspectPatchArchive;

  /// No description provided for @thisArchiveContainsManifestsOnlyImportItFromTheLibrary.
  ///
  /// In en, this message translates to:
  /// **'This archive contains manifests only. Import it from the library.'**
  String get thisArchiveContainsManifestsOnlyImportItFromTheLibrary;

  /// No description provided for @restorePatchBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore patch backup'**
  String get restorePatchBackup;

  /// No description provided for @restorePatch.
  ///
  /// In en, this message translates to:
  /// **'Restore patch'**
  String get restorePatch;

  /// No description provided for @fileHasChanged.
  ///
  /// In en, this message translates to:
  /// **'File has changed'**
  String get fileHasChanged;

  /// No description provided for @theseFilesWereModifiedAfterPatchInstallationReplaceThemWithTheOriginalBackupsAnyway.
  ///
  /// In en, this message translates to:
  /// **'These files were modified after patch installation. Replace them with the original backups anyway?'**
  String
  get theseFilesWereModifiedAfterPatchInstallationReplaceThemWithTheOriginalBackupsAnyway;

  /// No description provided for @inspectPeExecutable.
  ///
  /// In en, this message translates to:
  /// **'Inspect PE executable'**
  String get inspectPeExecutable;

  /// No description provided for @aBindSectionWasFoundAutomaticUnpackingIsNotIncludedTheOriginalSteamlessCodeDeclaresCc.
  ///
  /// In en, this message translates to:
  /// **'A .bind section was found. Automatic unpacking is not included: the original Steamless code declares CC BY-NC-ND 4.0 and cannot be ported into this GPL distribution. This file was not modified.'**
  String
  get aBindSectionWasFoundAutomaticUnpackingIsNotIncludedTheOriginalSteamlessCodeDeclaresCc;

  /// No description provided for @noBindSectionFoundThisDoesNotIdentifyOtherProtectionTypes.
  ///
  /// In en, this message translates to:
  /// **'No .bind section found; this does not identify other protection types.'**
  String get noBindSectionFoundThisDoesNotIdentifyOtherProtectionTypes;

  /// No description provided for @downloadGoldberg.
  ///
  /// In en, this message translates to:
  /// **'Download Goldberg'**
  String get downloadGoldberg;

  /// No description provided for @downloadEmulator.
  ///
  /// In en, this message translates to:
  /// **'Download emulator'**
  String get downloadEmulator;

  /// No description provided for @emulatorConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Emulator configuration'**
  String get emulatorConfiguration;

  /// No description provided for @unknownIniKeysArePreservedInputIsValidatedAndConfigurationFilesAreBackedUpBeforeSavin.
  ///
  /// In en, this message translates to:
  /// **'Unknown INI keys are preserved. Input is validated and configuration files are backed up before saving.'**
  String
  get unknownIniKeysArePreservedInputIsValidatedAndConfigurationFilesAreBackedUpBeforeSavin;

  /// No description provided for @accountName.
  ///
  /// In en, this message translates to:
  /// **'Account name'**
  String get accountName;

  /// No description provided for @applicationTicketBase64.
  ///
  /// In en, this message translates to:
  /// **'Application ticket (Base64)'**
  String get applicationTicketBase64;

  /// No description provided for @languageCode.
  ///
  /// In en, this message translates to:
  /// **'Language code'**
  String get languageCode;

  /// No description provided for @listenPort.
  ///
  /// In en, this message translates to:
  /// **'Listen port'**
  String get listenPort;

  /// No description provided for @localSavePath.
  ///
  /// In en, this message translates to:
  /// **'Local save path'**
  String get localSavePath;

  /// No description provided for @supportedLanguages.
  ///
  /// In en, this message translates to:
  /// **'Supported languages'**
  String get supportedLanguages;

  /// No description provided for @customBroadcasts.
  ///
  /// In en, this message translates to:
  /// **'Custom broadcasts'**
  String get customBroadcasts;

  /// No description provided for @disableNetworking.
  ///
  /// In en, this message translates to:
  /// **'Disable networking'**
  String get disableNetworking;

  /// No description provided for @offlineMode.
  ///
  /// In en, this message translates to:
  /// **'Offline mode'**
  String get offlineMode;

  /// No description provided for @allDlc.
  ///
  /// In en, this message translates to:
  /// **'All DLC'**
  String get allDlc;

  /// No description provided for @emulatedCloudSaves.
  ///
  /// In en, this message translates to:
  /// **'Emulated cloud saves'**
  String get emulatedCloudSaves;

  /// No description provided for @createCloudDirectory.
  ///
  /// In en, this message translates to:
  /// **'Create cloud directory'**
  String get createCloudDirectory;

  /// No description provided for @experimentalOverlay.
  ///
  /// In en, this message translates to:
  /// **'Experimental overlay'**
  String get experimentalOverlay;

  /// No description provided for @saveGoldbergConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Save Goldberg configuration'**
  String get saveGoldbergConfiguration;

  /// No description provided for @saveConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Save configuration'**
  String get saveConfiguration;

  /// No description provided for @achievementsStatsItemsJson.
  ///
  /// In en, this message translates to:
  /// **'Achievements/stats/items JSON'**
  String get achievementsStatsItemsJson;

  /// No description provided for @exportZip.
  ///
  /// In en, this message translates to:
  /// **'Export ZIP'**
  String get exportZip;

  /// No description provided for @importConfigurationZip.
  ///
  /// In en, this message translates to:
  /// **'Import configuration ZIP'**
  String get importConfigurationZip;

  /// No description provided for @reload2.
  ///
  /// In en, this message translates to:
  /// **'Reload'**
  String get reload2;

  /// No description provided for @editJsonDefinitions.
  ///
  /// In en, this message translates to:
  /// **'Edit JSON definitions'**
  String get editJsonDefinitions;

  /// No description provided for @applyToDraft.
  ///
  /// In en, this message translates to:
  /// **'Apply to draft'**
  String get applyToDraft;

  /// No description provided for @exportConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Export configuration'**
  String get exportConfiguration;

  /// No description provided for @exportGoldbergConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Export Goldberg configuration'**
  String get exportGoldbergConfiguration;

  /// No description provided for @importConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Import configuration'**
  String get importConfiguration;

  /// No description provided for @existingConfigurationWillBeBackedUpBeforeReplacementContinue.
  ///
  /// In en, this message translates to:
  /// **'Existing configuration will be backed up before replacement. Continue?'**
  String get existingConfigurationWillBeBackedUpBeforeReplacementContinue;

  /// No description provided for @importGoldbergConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Import Goldberg configuration'**
  String get importGoldbergConfiguration;

  /// No description provided for @authorizationTickets.
  ///
  /// In en, this message translates to:
  /// **'Authorization'**
  String get authorizationTickets;

  /// No description provided for @authorizationInformation.
  ///
  /// In en, this message translates to:
  /// **'Authorization details'**
  String get authorizationInformation;

  /// No description provided for @noActiveAuthorization.
  ///
  /// In en, this message translates to:
  /// **'No authorization file is loaded.'**
  String get noActiveAuthorization;

  /// No description provided for @ticketWarnings.
  ///
  /// In en, this message translates to:
  /// **'Attention'**
  String get ticketWarnings;

  /// No description provided for @ticketTools.
  ///
  /// In en, this message translates to:
  /// **'Ticket tools'**
  String get ticketTools;

  /// No description provided for @ticketExport.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get ticketExport;

  /// No description provided for @ticketRecovery.
  ///
  /// In en, this message translates to:
  /// **'Credential rollback'**
  String get ticketRecovery;

  /// No description provided for @useAuthorization.
  ///
  /// In en, this message translates to:
  /// **'Use authorization'**
  String get useAuthorization;

  /// No description provided for @ticketRecords.
  ///
  /// In en, this message translates to:
  /// **'Records'**
  String get ticketRecords;

  /// No description provided for @ticketRecordApplied.
  ///
  /// In en, this message translates to:
  /// **'Applied'**
  String get ticketRecordApplied;

  /// No description provided for @ticketRecordSummary.
  ///
  /// In en, this message translates to:
  /// **'{time} · {source} · AppID {appId}'**
  String ticketRecordSummary(String time, String source, String appId);

  /// No description provided for @ticketRecordOwner.
  ///
  /// In en, this message translates to:
  /// **'Authorization account {steamId}'**
  String ticketRecordOwner(String steamId);

  /// No description provided for @ticketRecordWriteFailed.
  ///
  /// In en, this message translates to:
  /// **'Authorization was applied, but the usage record could not be saved.'**
  String get ticketRecordWriteFailed;

  /// No description provided for @ticketRecordLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Authorization records could not be read. The record file may be damaged.'**
  String get ticketRecordLoadFailed;

  /// No description provided for @ticketSourceText.
  ///
  /// In en, this message translates to:
  /// **'FlSteamLua TXT'**
  String get ticketSourceText;

  /// No description provided for @denuvoAuthorization.
  ///
  /// In en, this message translates to:
  /// **'Denuvo authorization'**
  String get denuvoAuthorization;

  /// No description provided for @denuvoAuthorizationDescription.
  ///
  /// In en, this message translates to:
  /// **'Extract, import and manage AppTicket, ETicket and usage records in TXT or CW ticket files. Changing authorization identity requires an explicit selection.'**
  String get denuvoAuthorizationDescription;

  /// No description provided for @importedTicketsTxtFilesAreCheckedForAppidAndPayloadLengthsLocalBackupsUseCurrentUserW.
  ///
  /// In en, this message translates to:
  /// **'Imported TXT or CW ticket files are checked for AppID, identity and payload lengths. Applying a ticket automatically creates an encrypted backup of the credentials being replaced; the Steam registry changes only on apply.'**
  String
  get importedTicketsTxtFilesAreCheckedForAppidAndPayloadLengthsLocalBackupsUseCurrentUserW;

  /// No description provided for @importTicketFile.
  ///
  /// In en, this message translates to:
  /// **'Import ticket file'**
  String get importTicketFile;

  /// No description provided for @importOneTicketFileAtATime.
  ///
  /// In en, this message translates to:
  /// **'Import one ticket file at a time.'**
  String get importOneTicketFileAtATime;

  /// No description provided for @dropAuthorizationTicketFile.
  ///
  /// In en, this message translates to:
  /// **'Drop to import an authorization file'**
  String get dropAuthorizationTicketFile;

  /// No description provided for @ticketFileTypeUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Only TXT or CW ticket files are supported.'**
  String get ticketFileTypeUnsupported;

  /// No description provided for @applyToSteam.
  ///
  /// In en, this message translates to:
  /// **'Apply to Steam'**
  String get applyToSteam;

  /// No description provided for @exportPlaintextFile.
  ///
  /// In en, this message translates to:
  /// **'Export plaintext file'**
  String get exportPlaintextFile;

  /// No description provided for @validateTicketFile.
  ///
  /// In en, this message translates to:
  /// **'Validate ticket file'**
  String get validateTicketFile;

  /// No description provided for @applySteamTicket.
  ///
  /// In en, this message translates to:
  /// **'Apply tickets'**
  String get applySteamTicket;

  /// No description provided for @applyTicket.
  ///
  /// In en, this message translates to:
  /// **'Write tickets'**
  String get applyTicket;

  /// No description provided for @exportPlaintextTicket.
  ///
  /// In en, this message translates to:
  /// **'Export plaintext ticket'**
  String get exportPlaintextTicket;

  /// No description provided for @exportTicket.
  ///
  /// In en, this message translates to:
  /// **'Export ticket'**
  String get exportTicket;

  /// No description provided for @configureTheReleaseRepositoryForThisFlutterApplicationFirst.
  ///
  /// In en, this message translates to:
  /// **'Configure the release repository for this Flutter application first.'**
  String get configureTheReleaseRepositoryForThisFlutterApplicationFirst;

  /// No description provided for @checkApplicationUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check application updates'**
  String get checkApplicationUpdates;

  /// No description provided for @setStartupRegistration.
  ///
  /// In en, this message translates to:
  /// **'Set startup registration'**
  String get setStartupRegistration;

  /// No description provided for @setSteamOfflineMode.
  ///
  /// In en, this message translates to:
  /// **'Set Steam offline mode'**
  String get setSteamOfflineMode;

  /// No description provided for @selectTheSteamFolderFirst.
  ///
  /// In en, this message translates to:
  /// **'Select the Steam folder first.'**
  String get selectTheSteamFolderFirst;

  /// No description provided for @setFriendPresence.
  ///
  /// In en, this message translates to:
  /// **'Set friend presence'**
  String get setFriendPresence;

  /// No description provided for @backgroundAndStartupPreferences.
  ///
  /// In en, this message translates to:
  /// **'Background and startup'**
  String get backgroundAndStartupPreferences;

  /// No description provided for @refreshStartupState.
  ///
  /// In en, this message translates to:
  /// **'Refresh startup state'**
  String get refreshStartupState;

  /// No description provided for @refreshSteamState.
  ///
  /// In en, this message translates to:
  /// **'Refresh Steam state'**
  String get refreshSteamState;

  /// No description provided for @automaticTasks.
  ///
  /// In en, this message translates to:
  /// **'Automatic tasks'**
  String get automaticTasks;

  /// No description provided for @refreshTheLibraryAutomatically.
  ///
  /// In en, this message translates to:
  /// **'Refresh the library automatically'**
  String get refreshTheLibraryAutomatically;

  /// No description provided for @watchManifestsAndLuaFilesAndScanAtTheSelectedIntervalRefreshManuallyFromTheLibraryWhe.
  ///
  /// In en, this message translates to:
  /// **'Watch manifests and Lua files and scan at the selected interval. Refresh manually from the library when disabled.'**
  String
  get watchManifestsAndLuaFilesAndScanAtTheSelectedIntervalRefreshManuallyFromTheLibraryWhe;

  /// No description provided for @refreshInterval.
  ///
  /// In en, this message translates to:
  /// **'Refresh interval'**
  String get refreshInterval;

  /// No description provided for @seconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds} seconds'**
  String seconds(String seconds);

  /// No description provided for @checkForApplicationUpdatesAutomatically.
  ///
  /// In en, this message translates to:
  /// **'Check for application updates automatically'**
  String get checkForApplicationUpdatesAutomatically;

  /// No description provided for @checkAtStartupAndEvery24HoursUsingTheConfiguredFlutterApplicationReleaseRepository.
  ///
  /// In en, this message translates to:
  /// **'Check when the selected interval has elapsed using the configured Flutter application release repository.'**
  String
  get checkAtStartupAndEvery24HoursUsingTheConfiguredFlutterApplicationReleaseRepository;

  /// No description provided for @applicationUpdateCheckInterval.
  ///
  /// In en, this message translates to:
  /// **'Application update interval'**
  String get applicationUpdateCheckInterval;

  /// No description provided for @checkForKernelUpdatesAutomatically.
  ///
  /// In en, this message translates to:
  /// **'Check for kernel updates automatically'**
  String get checkForKernelUpdatesAutomatically;

  /// No description provided for @kernelUpdateCheckInterval.
  ///
  /// In en, this message translates to:
  /// **'Kernel update interval'**
  String get kernelUpdateCheckInterval;

  /// No description provided for @checkForCloudPluginUpdatesAutomatically.
  ///
  /// In en, this message translates to:
  /// **'Check for cloud save plugin updates automatically'**
  String get checkForCloudPluginUpdatesAutomatically;

  /// No description provided for @cloudPluginUpdateCheckInterval.
  ///
  /// In en, this message translates to:
  /// **'Cloud save plugin update interval'**
  String get cloudPluginUpdateCheckInterval;

  /// No description provided for @checkCloudPluginUpdate.
  ///
  /// In en, this message translates to:
  /// **'Check cloud save plugin updates'**
  String get checkCloudPluginUpdate;

  /// No description provided for @cloudPluginUpdateNotification.
  ///
  /// In en, this message translates to:
  /// **'Cloud save plugin {version} is available'**
  String cloudPluginUpdateNotification(String version);

  /// No description provided for @everyHour.
  ///
  /// In en, this message translates to:
  /// **'Every hour'**
  String get everyHour;

  /// No description provided for @everyDay.
  ///
  /// In en, this message translates to:
  /// **'Every day'**
  String get everyDay;

  /// No description provided for @everyHours.
  ///
  /// In en, this message translates to:
  /// **'Every {hours} hours'**
  String everyHours(String hours);

  /// No description provided for @everyDays.
  ///
  /// In en, this message translates to:
  /// **'Every {days} days'**
  String everyDays(String days);

  /// No description provided for @updateKeySubscriptionsAutomatically.
  ///
  /// In en, this message translates to:
  /// **'Update database sources automatically'**
  String get updateKeySubscriptionsAutomatically;

  /// No description provided for @whenEnabledCheckEnabledSubscriptionsHourlyAndDownloadUpdatesWhenTheirSourceIntervalIs.
  ///
  /// In en, this message translates to:
  /// **'When enabled, check enabled subscriptions hourly and download updates when their source interval is due.'**
  String
  get whenEnabledCheckEnabledSubscriptionsHourlyAndDownloadUpdatesWhenTheirSourceIntervalIs;

  /// No description provided for @newVersion.
  ///
  /// In en, this message translates to:
  /// **'New version {version}'**
  String newVersion(String version);

  /// No description provided for @viewReleaseNotesAndDownloadsInSettings.
  ///
  /// In en, this message translates to:
  /// **'View release notes and downloads in Settings.'**
  String get viewReleaseNotesAndDownloadsInSettings;

  /// No description provided for @startup.
  ///
  /// In en, this message translates to:
  /// **'Startup'**
  String get startup;

  /// No description provided for @steamState.
  ///
  /// In en, this message translates to:
  /// **'Steam state'**
  String get steamState;

  /// No description provided for @launchFlsteamluaAtSignIn.
  ///
  /// In en, this message translates to:
  /// **'Launch FlSteamLua at sign-in'**
  String get launchFlsteamluaAtSignIn;

  /// No description provided for @rememberLastTab.
  ///
  /// In en, this message translates to:
  /// **'Reopen the last tab on startup'**
  String get rememberLastTab;

  /// No description provided for @readTheCurrentStateWithTheRefreshButton.
  ///
  /// In en, this message translates to:
  /// **'Read the current state with the refresh button.'**
  String get readTheCurrentStateWithTheRefreshButton;

  /// No description provided for @startWhenTheCurrentUserSignsInToWindows.
  ///
  /// In en, this message translates to:
  /// **'Start when the current user signs in to Windows.'**
  String get startWhenTheCurrentUserSignsInToWindows;

  /// No description provided for @broadcastPlayStatusToFriends.
  ///
  /// In en, this message translates to:
  /// **'Friend presence for Lua games'**
  String get broadcastPlayStatusToFriends;

  /// No description provided for @allowTheKernelToShowPlayStatusToSteamFriendsThroughSpacewarDisableToHideTheseBroadcas.
  ///
  /// In en, this message translates to:
  /// **'Allow the kernel to show play status to Steam friends through Spacewar. Disable to hide these broadcasts.'**
  String
  get allowTheKernelToShowPlayStatusToSteamFriendsThroughSpacewarDisableToHideTheseBroadcas;

  /// No description provided for @broadcastStateHasNotBeenReadYet.
  ///
  /// In en, this message translates to:
  /// **'Broadcast state has not been read yet.'**
  String get broadcastStateHasNotBeenReadYet;

  /// No description provided for @steamOfflineMode.
  ///
  /// In en, this message translates to:
  /// **'Steam offline mode'**
  String get steamOfflineMode;

  /// No description provided for @setOfflineOptionsForTheMostRecentAccountAppliesOnTheNextSteamLaunchWithoutRestartingS.
  ///
  /// In en, this message translates to:
  /// **'Set offline options for the most recent account. Applies on the next Steam launch without restarting Steam automatically.'**
  String
  get setOfflineOptionsForTheMostRecentAccountAppliesOnTheNextSteamLaunchWithoutRestartingS;

  /// No description provided for @noRecentSteamAccountWasReadSignInToSteamThenRefreshTheState.
  ///
  /// In en, this message translates to:
  /// **'No recent Steam account was read. Sign in to Steam, then refresh the state.'**
  String get noRecentSteamAccountWasReadSignInToSteamThenRefreshTheState;

  /// No description provided for @lastBackgroundTaskFailure.
  ///
  /// In en, this message translates to:
  /// **'Last background task failure: {backgroundError}'**
  String lastBackgroundTaskFailure(String backgroundError);

  /// No description provided for @steamGuardVerification.
  ///
  /// In en, this message translates to:
  /// **'Steam Guard verification'**
  String get steamGuardVerification;

  /// No description provided for @enterTheCodeFromYourEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter the code from your email.'**
  String get enterTheCodeFromYourEmail;

  /// No description provided for @enterYourSteamMobileAuthenticatorCode.
  ///
  /// In en, this message translates to:
  /// **'Enter your Steam mobile authenticator code.'**
  String get enterYourSteamMobileAuthenticatorCode;

  /// No description provided for @approveThisSignInInTheSteamMobileAppThenContinue.
  ///
  /// In en, this message translates to:
  /// **'Approve this sign-in in the Steam mobile app, then continue.'**
  String get approveThisSignInInTheSteamMobileAppThenContinue;

  /// No description provided for @code.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get code;

  /// No description provided for @signInToSteam.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Steam'**
  String get signInToSteam;

  /// No description provided for @enterAValidAppid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid AppID'**
  String get enterAValidAppid;

  /// No description provided for @selectTheExportFolder.
  ///
  /// In en, this message translates to:
  /// **'Select the export folder'**
  String get selectTheExportFolder;

  /// No description provided for @extractGame.
  ///
  /// In en, this message translates to:
  /// **'Extract game {id}'**
  String extractGame(String id);

  /// No description provided for @depotKeys.
  ///
  /// In en, this message translates to:
  /// **'Depot keys'**
  String get depotKeys;

  /// No description provided for @savedManifests.
  ///
  /// In en, this message translates to:
  /// **'Saved manifests'**
  String get savedManifests;

  /// No description provided for @itemsNotCompleted.
  ///
  /// In en, this message translates to:
  /// **'Items not completed'**
  String get itemsNotCompleted;

  /// No description provided for @filesSaved.
  ///
  /// In en, this message translates to:
  /// **'Files saved'**
  String get filesSaved;

  /// No description provided for @steamAccountExtraction.
  ///
  /// In en, this message translates to:
  /// **'Steam account & extraction'**
  String get steamAccountExtraction;

  /// No description provided for @connectToSteamToExportManifestsAccessibleToThisAccountYourPasswordIsUsedOnlyForSignIn.
  ///
  /// In en, this message translates to:
  /// **'Connect to Steam to export manifests accessible to this account. Your password is used only for sign-in.'**
  String
  get connectToSteamToExportManifestsAccessibleToThisAccountYourPasswordIsUsedOnlyForSignIn;

  /// No description provided for @connectedToSteam.
  ///
  /// In en, this message translates to:
  /// **'Connected to Steam'**
  String get connectedToSteam;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @signOutAndForgetSession.
  ///
  /// In en, this message translates to:
  /// **'Sign out and forget session'**
  String get signOutAndForgetSession;

  /// No description provided for @accountName2.
  ///
  /// In en, this message translates to:
  /// **'Account name'**
  String get accountName2;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @restoreSteamSession.
  ///
  /// In en, this message translates to:
  /// **'Restore Steam session'**
  String get restoreSteamSession;

  /// No description provided for @useSavedSession.
  ///
  /// In en, this message translates to:
  /// **'Use saved session'**
  String get useSavedSession;

  /// No description provided for @exportLuaManifests.
  ///
  /// In en, this message translates to:
  /// **'Export Lua & manifests'**
  String get exportLuaManifests;

  /// No description provided for @includeAccessibleDlc.
  ///
  /// In en, this message translates to:
  /// **'Include accessible DLC'**
  String get includeAccessibleDlc;

  /// No description provided for @downloadManifestFiles.
  ///
  /// In en, this message translates to:
  /// **'Download manifest files'**
  String get downloadManifestFiles;

  /// No description provided for @pinCurrentPublicManifestVersions.
  ///
  /// In en, this message translates to:
  /// **'Pin current public manifest versions'**
  String get pinCurrentPublicManifestVersions;

  /// No description provided for @chooseFolderExport.
  ///
  /// In en, this message translates to:
  /// **'Choose folder & export'**
  String get chooseFolderExport;

  /// No description provided for @store.
  ///
  /// In en, this message translates to:
  /// **'Store'**
  String get store;

  /// No description provided for @storeDlcLabel.
  ///
  /// In en, this message translates to:
  /// **'DLC'**
  String get storeDlcLabel;

  /// No description provided for @viewBaseGame.
  ///
  /// In en, this message translates to:
  /// **'View base game'**
  String get viewBaseGame;

  /// No description provided for @baseGameUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Steam did not provide the base game for this DLC.'**
  String get baseGameUnavailable;

  /// No description provided for @dlcAddRedirectedToBaseGame.
  ///
  /// In en, this message translates to:
  /// **'Add this DLC through its base game. The base game page has been opened.'**
  String get dlcAddRedirectedToBaseGame;

  /// No description provided for @discoverGamesPurchaseAndInstallThroughSteam.
  ///
  /// In en, this message translates to:
  /// **'Discover games. Purchase and install through Steam.'**
  String get discoverGamesPurchaseAndInstallThroughSteam;

  /// No description provided for @searchGameTitles.
  ///
  /// In en, this message translates to:
  /// **'Search game titles'**
  String get searchGameTitles;

  /// No description provided for @showAdultContent.
  ///
  /// In en, this message translates to:
  /// **'Show adult content'**
  String get showAdultContent;

  /// No description provided for @hideAdultContent.
  ///
  /// In en, this message translates to:
  /// **'Hide adult content'**
  String get hideAdultContent;

  /// No description provided for @storeRegion.
  ///
  /// In en, this message translates to:
  /// **'Store region'**
  String get storeRegion;

  /// No description provided for @regionChinaMainland.
  ///
  /// In en, this message translates to:
  /// **'Mainland China'**
  String get regionChinaMainland;

  /// No description provided for @regionHongKong.
  ///
  /// In en, this message translates to:
  /// **'Hong Kong, China'**
  String get regionHongKong;

  /// No description provided for @regionTaiwan.
  ///
  /// In en, this message translates to:
  /// **'Taiwan, China'**
  String get regionTaiwan;

  /// No description provided for @regionUnitedStates.
  ///
  /// In en, this message translates to:
  /// **'United States'**
  String get regionUnitedStates;

  /// No description provided for @regionJapan.
  ///
  /// In en, this message translates to:
  /// **'Japan'**
  String get regionJapan;

  /// No description provided for @regionSouthKorea.
  ///
  /// In en, this message translates to:
  /// **'South Korea'**
  String get regionSouthKorea;

  /// No description provided for @regionSingapore.
  ///
  /// In en, this message translates to:
  /// **'Singapore'**
  String get regionSingapore;

  /// No description provided for @regionUnitedKingdom.
  ///
  /// In en, this message translates to:
  /// **'United Kingdom'**
  String get regionUnitedKingdom;

  /// No description provided for @regionGermany.
  ///
  /// In en, this message translates to:
  /// **'Germany'**
  String get regionGermany;

  /// No description provided for @regionFrance.
  ///
  /// In en, this message translates to:
  /// **'France'**
  String get regionFrance;

  /// No description provided for @regionCanada.
  ///
  /// In en, this message translates to:
  /// **'Canada'**
  String get regionCanada;

  /// No description provided for @regionAustralia.
  ///
  /// In en, this message translates to:
  /// **'Australia'**
  String get regionAustralia;

  /// No description provided for @regionBrazil.
  ///
  /// In en, this message translates to:
  /// **'Brazil'**
  String get regionBrazil;

  /// No description provided for @regionRussia.
  ///
  /// In en, this message translates to:
  /// **'Russia'**
  String get regionRussia;

  /// No description provided for @regionArgentina.
  ///
  /// In en, this message translates to:
  /// **'Argentina'**
  String get regionArgentina;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @popular.
  ///
  /// In en, this message translates to:
  /// **'Popular'**
  String get popular;

  /// No description provided for @newReleases.
  ///
  /// In en, this message translates to:
  /// **'New releases'**
  String get newReleases;

  /// No description provided for @specials.
  ///
  /// In en, this message translates to:
  /// **'Specials'**
  String get specials;

  /// No description provided for @comingSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get comingSoon;

  /// No description provided for @noMatchingGames2.
  ///
  /// In en, this message translates to:
  /// **'No matching games'**
  String get noMatchingGames2;

  /// No description provided for @storeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Store unavailable'**
  String get storeUnavailable;

  /// No description provided for @reload3.
  ///
  /// In en, this message translates to:
  /// **'Reload'**
  String get reload3;

  /// No description provided for @ofGames.
  ///
  /// In en, this message translates to:
  /// **'{itemsCount} of {total} games'**
  String ofGames(String itemsCount, String total);

  /// No description provided for @loadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get loadMore;

  /// No description provided for @allResultsLoaded.
  ///
  /// In en, this message translates to:
  /// **'All results loaded'**
  String get allResultsLoaded;

  /// No description provided for @viewStorePrice.
  ///
  /// In en, this message translates to:
  /// **'View store price'**
  String get viewStorePrice;

  /// No description provided for @viewFixFiles.
  ///
  /// In en, this message translates to:
  /// **'View fix files'**
  String get viewFixFiles;

  /// No description provided for @fixFiles.
  ///
  /// In en, this message translates to:
  /// **'Fix files'**
  String get fixFiles;

  /// No description provided for @downloadOnlineFix.
  ///
  /// In en, this message translates to:
  /// **'Download online fix'**
  String get downloadOnlineFix;

  /// No description provided for @downloaded.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get downloaded;

  /// No description provided for @archivePasswordOnlineFixMe.
  ///
  /// In en, this message translates to:
  /// **'Archive password: online-fix.me'**
  String get archivePasswordOnlineFixMe;

  /// No description provided for @copyPassword.
  ///
  /// In en, this message translates to:
  /// **'Copy password'**
  String get copyPassword;

  /// No description provided for @instructionsOriginalText.
  ///
  /// In en, this message translates to:
  /// **'Instructions (original text)'**
  String get instructionsOriginalText;

  /// No description provided for @showMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get showMore;

  /// No description provided for @showLess.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get showLess;

  /// No description provided for @filesAndInstructionsAreSavedInASeparateFolderForEachGame.
  ///
  /// In en, this message translates to:
  /// **'Files and instructions are saved in a separate folder for each game.'**
  String get filesAndInstructionsAreSavedInASeparateFolderForEachGame;

  /// No description provided for @sourcePage.
  ///
  /// In en, this message translates to:
  /// **'Source page'**
  String get sourcePage;

  /// No description provided for @parentFolder.
  ///
  /// In en, this message translates to:
  /// **'Parent folder'**
  String get parentFolder;

  /// No description provided for @cancelDownload.
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get cancelDownload;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @noFixFilesAreAvailableInThisDirectory.
  ///
  /// In en, this message translates to:
  /// **'No fix files are available in this directory.'**
  String get noFixFilesAreAvailableInThisDirectory;

  /// No description provided for @noMatchingOnlineFixes.
  ///
  /// In en, this message translates to:
  /// **'No matching online fixes'**
  String get noMatchingOnlineFixes;

  /// No description provided for @noOnlineFixesAvailable.
  ///
  /// In en, this message translates to:
  /// **'No online fixes are available right now'**
  String get noOnlineFixesAvailable;

  /// No description provided for @searchAGameForFixFilesAndInstructions.
  ///
  /// In en, this message translates to:
  /// **'Search a game for fix files and instructions'**
  String get searchAGameForFixFilesAndInstructions;

  /// No description provided for @sourceOnlineFixMe.
  ///
  /// In en, this message translates to:
  /// **'Source: online-fix.me'**
  String get sourceOnlineFixMe;

  /// No description provided for @onlineFixPatchSource.
  ///
  /// In en, this message translates to:
  /// **'Online patches (OnlineFix)'**
  String get onlineFixPatchSource;

  /// No description provided for @fixActions.
  ///
  /// In en, this message translates to:
  /// **'Fix actions'**
  String get fixActions;

  /// No description provided for @backToResults.
  ///
  /// In en, this message translates to:
  /// **'Back to results'**
  String get backToResults;

  /// No description provided for @searchOnlineFixes.
  ///
  /// In en, this message translates to:
  /// **'Search online fixes'**
  String get searchOnlineFixes;

  /// No description provided for @patchDownloadAndInstall.
  ///
  /// In en, this message translates to:
  /// **'Download and install'**
  String get patchDownloadAndInstall;

  /// No description provided for @spacewar480Multiplayer.
  ///
  /// In en, this message translates to:
  /// **'Spacewar (480) multiplayer'**
  String get spacewar480Multiplayer;

  /// No description provided for @withAKernelThatSupportsOst480MultiplayerLaunchOptionsMapTheGameToSpacewarBothPlayersM.
  ///
  /// In en, this message translates to:
  /// **'With a kernel that supports OST 480 multiplayer, launch options map the game to Spacewar. Both players must use the same multiplayer method.'**
  String
  get withAKernelThatSupportsOst480MultiplayerLaunchOptionsMapTheGameToSpacewarBothPlayersM;

  /// No description provided for @setup.
  ///
  /// In en, this message translates to:
  /// **'Setup'**
  String get setup;

  /// No description provided for @message1RightClickTheGameInSteamAndOpenProperties2AddTheOptionBelowToLaunchOptions3St.
  ///
  /// In en, this message translates to:
  /// **'1. Right-click the game in Steam and open Properties.\n2. Add the option below to Launch Options.\n3. Start the game. Remove the option to restore the default.'**
  String
  get message1RightClickTheGameInSteamAndOpenProperties2AddTheOptionBelowToLaunchOptions3St;

  /// No description provided for @copyLaunchOption.
  ///
  /// In en, this message translates to:
  /// **'Copy launch option'**
  String get copyLaunchOption;

  /// No description provided for @requiresACompatibleKernelAndLobbyBasedGameOnlyOneSuchGameCanRunAtATime.
  ///
  /// In en, this message translates to:
  /// **'Requires a compatible kernel and lobby-based game; only one such game can run at a time.'**
  String
  get requiresACompatibleKernelAndLobbyBasedGameOnlyOneSuchGameCanRunAtATime;

  /// No description provided for @downloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get downloads;

  /// No description provided for @spacewar480.
  ///
  /// In en, this message translates to:
  /// **'Spacewar (480)'**
  String get spacewar480;

  /// No description provided for @previousPage.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get previousPage;

  /// No description provided for @nextPage.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get nextPage;

  /// No description provided for @goToPage.
  ///
  /// In en, this message translates to:
  /// **'Go to page'**
  String get goToPage;

  /// No description provided for @pageNumber.
  ///
  /// In en, this message translates to:
  /// **'Page'**
  String get pageNumber;

  /// No description provided for @pageOutOfRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a page between 1 and {totalPages}'**
  String pageOutOfRange(int totalPages);

  /// No description provided for @downloadTrainer.
  ///
  /// In en, this message translates to:
  /// **'Download trainer'**
  String get downloadTrainer;

  /// No description provided for @thisArchiveIsAvailableForDirectDownload.
  ///
  /// In en, this message translates to:
  /// **'This archive is available for direct download.'**
  String get thisArchiveIsAvailableForDirectDownload;

  /// No description provided for @addGameBinding.
  ///
  /// In en, this message translates to:
  /// **'Add game binding'**
  String get addGameBinding;

  /// No description provided for @editGameBinding.
  ///
  /// In en, this message translates to:
  /// **'Edit game binding'**
  String get editGameBinding;

  /// No description provided for @chooseFromLibrary.
  ///
  /// In en, this message translates to:
  /// **'Choose from library'**
  String get chooseFromLibrary;

  /// No description provided for @enterAValidAppid2.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid AppID'**
  String get enterAValidAppid2;

  /// No description provided for @gameName.
  ///
  /// In en, this message translates to:
  /// **'Game name'**
  String get gameName;

  /// No description provided for @enterTheGameName.
  ///
  /// In en, this message translates to:
  /// **'Enter the game name'**
  String get enterTheGameName;

  /// No description provided for @gameExecutable.
  ///
  /// In en, this message translates to:
  /// **'Game executable'**
  String get gameExecutable;

  /// No description provided for @chooseGameExecutable.
  ///
  /// In en, this message translates to:
  /// **'Choose game executable'**
  String get chooseGameExecutable;

  /// No description provided for @trainerExecutable.
  ///
  /// In en, this message translates to:
  /// **'Trainer executable'**
  String get trainerExecutable;

  /// No description provided for @chooseTrainerExecutable.
  ///
  /// In en, this message translates to:
  /// **'Choose trainer executable'**
  String get chooseTrainerExecutable;

  /// No description provided for @useADownloadedTrainer.
  ///
  /// In en, this message translates to:
  /// **'Use a downloaded trainer'**
  String get useADownloadedTrainer;

  /// No description provided for @startAndStopWithTheGame.
  ///
  /// In en, this message translates to:
  /// **'Start and stop with the game'**
  String get startAndStopWithTheGame;

  /// No description provided for @deleteTrainer.
  ///
  /// In en, this message translates to:
  /// **'Delete trainer'**
  String get deleteTrainer;

  /// No description provided for @associatedGameBindingsWillAlsoBeRemoved.
  ///
  /// In en, this message translates to:
  /// **'Associated game bindings will also be removed.'**
  String get associatedGameBindingsWillAlsoBeRemoved;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @searchGameNames.
  ///
  /// In en, this message translates to:
  /// **'Search game names'**
  String get searchGameNames;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @recentUpdates.
  ///
  /// In en, this message translates to:
  /// **'Recent updates'**
  String get recentUpdates;

  /// No description provided for @allTrainers.
  ///
  /// In en, this message translates to:
  /// **'All trainers'**
  String get allTrainers;

  /// No description provided for @archive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archive;

  /// No description provided for @trainers2.
  ///
  /// In en, this message translates to:
  /// **'trainers'**
  String get trainers2;

  /// No description provided for @loadingFling.
  ///
  /// In en, this message translates to:
  /// **'Loading FLiNG…'**
  String get loadingFling;

  /// No description provided for @noMatchingTrainers.
  ///
  /// In en, this message translates to:
  /// **'No matching trainers'**
  String get noMatchingTrainers;

  /// No description provided for @downloadAgain.
  ///
  /// In en, this message translates to:
  /// **'Download again'**
  String get downloadAgain;

  /// No description provided for @myTrainers.
  ///
  /// In en, this message translates to:
  /// **'My trainers'**
  String get myTrainers;

  /// No description provided for @downloadFolder.
  ///
  /// In en, this message translates to:
  /// **'Download folder'**
  String get downloadFolder;

  /// No description provided for @noDownloadedTrainers.
  ///
  /// In en, this message translates to:
  /// **'No downloaded trainers'**
  String get noDownloadedTrainers;

  /// No description provided for @downloadFromBrowseThenOpenArchivesToExtractAndBindAnExecutable.
  ///
  /// In en, this message translates to:
  /// **'Download from Browse, then open archives to extract and bind an executable.'**
  String get downloadFromBrowseThenOpenArchivesToExtractAndBindAnExecutable;

  /// No description provided for @stop3.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop3;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @manageTrainer.
  ///
  /// In en, this message translates to:
  /// **'Manage trainer'**
  String get manageTrainer;

  /// No description provided for @bindToGame.
  ///
  /// In en, this message translates to:
  /// **'Bind to game'**
  String get bindToGame;

  /// No description provided for @openContainingFolder.
  ///
  /// In en, this message translates to:
  /// **'Open containing folder'**
  String get openContainingFolder;

  /// No description provided for @createDesktopShortcut.
  ///
  /// In en, this message translates to:
  /// **'Create desktop shortcut'**
  String get createDesktopShortcut;

  /// No description provided for @gameAndTrainerBindings.
  ///
  /// In en, this message translates to:
  /// **'Game and trainer bindings'**
  String get gameAndTrainerBindings;

  /// No description provided for @addBinding.
  ///
  /// In en, this message translates to:
  /// **'Add binding'**
  String get addBinding;

  /// No description provided for @bindALocalTrainerToAGame.
  ///
  /// In en, this message translates to:
  /// **'Bind a local trainer to a game'**
  String get bindALocalTrainerToAGame;

  /// No description provided for @enabledTrainersStartAndStopWithTheDetectedGameProcess.
  ///
  /// In en, this message translates to:
  /// **'Enabled trainers start and stop with the detected game process.'**
  String get enabledTrainersStartAndStopWithTheDetectedGameProcess;

  /// No description provided for @launch2.
  ///
  /// In en, this message translates to:
  /// **'Launch'**
  String get launch2;

  /// No description provided for @editBinding.
  ///
  /// In en, this message translates to:
  /// **'Edit binding'**
  String get editBinding;

  /// No description provided for @removeBinding.
  ///
  /// In en, this message translates to:
  /// **'Remove binding'**
  String get removeBinding;

  /// No description provided for @browse.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get browse;

  /// No description provided for @gameBindings.
  ///
  /// In en, this message translates to:
  /// **'Game bindings'**
  String get gameBindings;

  /// No description provided for @operationFailed.
  ///
  /// In en, this message translates to:
  /// **'Operation failed'**
  String get operationFailed;

  /// No description provided for @startupConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Startup configuration'**
  String get startupConfiguration;

  /// No description provided for @databaseSourceConfigurationIncompatible.
  ///
  /// In en, this message translates to:
  /// **'Incompatible database source configuration'**
  String get databaseSourceConfigurationIncompatible;

  /// No description provided for @databaseSourceConfigurationIncompatibleDescription.
  ///
  /// In en, this message translates to:
  /// **'The database source configuration is incompatible with this version, so database sources could not load. Removing key-cache-subscriptions.json will restore the bundled sources. Custom sources and parameters will need to be configured again.'**
  String get databaseSourceConfigurationIncompatibleDescription;

  /// No description provided for @databaseSourceConfigurationKeep.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get databaseSourceConfigurationKeep;

  /// No description provided for @databaseSourceConfigurationRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove old configuration'**
  String get databaseSourceConfigurationRemove;

  /// No description provided for @databaseSourceConfigurationRemoved.
  ///
  /// In en, this message translates to:
  /// **'The old configuration was removed and the bundled database sources were restored.'**
  String get databaseSourceConfigurationRemoved;

  /// No description provided for @appStarting.
  ///
  /// In en, this message translates to:
  /// **'Starting FlSteamLua…'**
  String get appStarting;

  /// No description provided for @startupFailed.
  ///
  /// In en, this message translates to:
  /// **'FlSteamLua could not start'**
  String get startupFailed;

  /// No description provided for @startupConfigurationIncomplete.
  ///
  /// In en, this message translates to:
  /// **'{count} startup configuration steps did not finish. Open Details for the cause.'**
  String startupConfigurationIncomplete(String count);

  /// No description provided for @chooseOutputFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose output folder'**
  String get chooseOutputFolder;

  /// No description provided for @luaVdfConversion.
  ///
  /// In en, this message translates to:
  /// **'Lua / VDF conversion'**
  String get luaVdfConversion;

  /// No description provided for @writesNewFilesWithoutOverwritingLuaToVdfRequiresAnAppid.
  ///
  /// In en, this message translates to:
  /// **'Writes new files without overwriting. Lua to VDF requires an AppID.'**
  String get writesNewFilesWithoutOverwritingLuaToVdfRequiresAnAppid;

  /// No description provided for @appidOptional.
  ///
  /// In en, this message translates to:
  /// **'AppID (optional)'**
  String get appidOptional;

  /// No description provided for @includeManifestPinsWhenConvertingVdf.
  ///
  /// In en, this message translates to:
  /// **'Include manifest pins when converting VDF'**
  String get includeManifestPinsWhenConvertingVdf;

  /// No description provided for @convert.
  ///
  /// In en, this message translates to:
  /// **'Convert'**
  String get convert;

  /// No description provided for @convertFiles.
  ///
  /// In en, this message translates to:
  /// **'Convert files'**
  String get convertFiles;

  /// No description provided for @chooseSourceFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose source folder'**
  String get chooseSourceFolder;

  /// No description provided for @batchConversion.
  ///
  /// In en, this message translates to:
  /// **'Batch conversion'**
  String get batchConversion;

  /// No description provided for @pinGameVersion.
  ///
  /// In en, this message translates to:
  /// **'Pin game version'**
  String get pinGameVersion;

  /// No description provided for @addDlcAppids.
  ///
  /// In en, this message translates to:
  /// **'Add DLC AppIDs'**
  String get addDlcAppids;

  /// No description provided for @dlcAppidsSeparatedBySpacesCommasOrNewlines.
  ///
  /// In en, this message translates to:
  /// **'DLC AppIDs separated by spaces, commas or newlines'**
  String get dlcAppidsSeparatedBySpacesCommasOrNewlines;

  /// No description provided for @addToLua.
  ///
  /// In en, this message translates to:
  /// **'Add to Lua'**
  String get addToLua;

  /// No description provided for @addDlc.
  ///
  /// In en, this message translates to:
  /// **'Add DLC'**
  String get addDlc;

  /// No description provided for @environmentDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Environment diagnostics'**
  String get environmentDiagnostics;

  /// No description provided for @manifestMonitorAndDownloadRepair.
  ///
  /// In en, this message translates to:
  /// **'Manifest monitor and download repair'**
  String get manifestMonitorAndDownloadRepair;

  /// No description provided for @watchNewSteamContentLogRequestsAndDownloadManifestsFromCodeProvidersAndSteamCdnIntoDe.
  ///
  /// In en, this message translates to:
  /// **'Watch new Steam content_log requests and download manifests through request codes and Steam CDN or the selected manifest file source into depotcache. Tasks continue across pages.'**
  String
  get watchNewSteamContentLogRequestsAndDownloadManifestsFromCodeProvidersAndSteamCdnIntoDe;

  /// No description provided for @noLogEntriesYet.
  ///
  /// In en, this message translates to:
  /// **'No log entries yet'**
  String get noLogEntriesYet;

  /// No description provided for @stopMonitoring.
  ///
  /// In en, this message translates to:
  /// **'Stop monitoring'**
  String get stopMonitoring;

  /// No description provided for @startMonitoring.
  ///
  /// In en, this message translates to:
  /// **'Start monitoring'**
  String get startMonitoring;

  /// No description provided for @tools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get tools;

  /// No description provided for @convertLuaVdfAndAcfFilesToASeparateOutputFolder.
  ///
  /// In en, this message translates to:
  /// **'Convert Lua, VDF and ACF files or folders'**
  String get convertLuaVdfAndAcfFilesToASeparateOutputFolder;

  /// No description provided for @convertAFolder.
  ///
  /// In en, this message translates to:
  /// **'Convert a folder'**
  String get convertAFolder;

  /// No description provided for @processAllSupportedFilesInAFolder.
  ///
  /// In en, this message translates to:
  /// **'Process all supported files in a folder'**
  String get processAllSupportedFilesInAFolder;

  /// No description provided for @manifestMonitoring.
  ///
  /// In en, this message translates to:
  /// **'Manifest request monitoring'**
  String get manifestMonitoring;

  /// No description provided for @fetchMissingManifestsRequestedBySteam.
  ///
  /// In en, this message translates to:
  /// **'Fetch missing manifests for Steam downloads'**
  String get fetchMissingManifestsRequestedBySteam;

  /// No description provided for @appendDlcEntriesWithoutDuplicatingExistingRecords.
  ///
  /// In en, this message translates to:
  /// **'Append DLC entries without duplicating existing records'**
  String get appendDlcEntriesWithoutDuplicatingExistingRecords;

  /// No description provided for @gameTools.
  ///
  /// In en, this message translates to:
  /// **'Game tools'**
  String get gameTools;

  /// No description provided for @gamePatchesToolDescription.
  ///
  /// In en, this message translates to:
  /// **'Get and manage online and offline patches'**
  String get gamePatchesToolDescription;

  /// No description provided for @searchDownloadAndBindTrainers.
  ///
  /// In en, this message translates to:
  /// **'Find, download and bind game trainers'**
  String get searchDownloadAndBindTrainers;

  /// No description provided for @findOnlineFixesAndDownloadFiles.
  ///
  /// In en, this message translates to:
  /// **'Find online fixes and download files'**
  String get findOnlineFixesAndDownloadFiles;

  /// No description provided for @openTool.
  ///
  /// In en, this message translates to:
  /// **'Open tool'**
  String get openTool;

  /// No description provided for @maintenance.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get maintenance;

  /// No description provided for @diagnostics.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get diagnostics;

  /// No description provided for @steamPathClientAndDataDirectories.
  ///
  /// In en, this message translates to:
  /// **'Steam path, client and data directories'**
  String get steamPathClientAndDataDirectories;

  /// No description provided for @openLogFolder.
  ///
  /// In en, this message translates to:
  /// **'Open log folder'**
  String get openLogFolder;

  /// No description provided for @logFolder.
  ///
  /// In en, this message translates to:
  /// **'Log folder'**
  String get logFolder;

  /// No description provided for @openBackupFolder.
  ///
  /// In en, this message translates to:
  /// **'Open backup folder'**
  String get openBackupFolder;

  /// No description provided for @backupFolder.
  ///
  /// In en, this message translates to:
  /// **'Backup folder'**
  String get backupFolder;

  /// No description provided for @openFlsteamlua.
  ///
  /// In en, this message translates to:
  /// **'Open FlSteamLua'**
  String get openFlsteamlua;

  /// No description provided for @quit.
  ///
  /// In en, this message translates to:
  /// **'Quit'**
  String get quit;

  /// No description provided for @collapseSidebar.
  ///
  /// In en, this message translates to:
  /// **'Collapse sidebar'**
  String get collapseSidebar;

  /// No description provided for @expandSidebar.
  ///
  /// In en, this message translates to:
  /// **'Expand sidebar'**
  String get expandSidebar;

  /// No description provided for @contentSources.
  ///
  /// In en, this message translates to:
  /// **'Content sources'**
  String get contentSources;

  /// No description provided for @allSources.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allSources;

  /// No description provided for @luaSources.
  ///
  /// In en, this message translates to:
  /// **'Lua'**
  String get luaSources;

  /// No description provided for @manifestSources.
  ///
  /// In en, this message translates to:
  /// **'Manifests'**
  String get manifestSources;

  /// No description provided for @enabledSources.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get enabledSources;

  /// No description provided for @failedSources.
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get failedSources;

  /// No description provided for @databaseSource.
  ///
  /// In en, this message translates to:
  /// **'Database source'**
  String get databaseSource;

  /// No description provided for @databaseDetails.
  ///
  /// In en, this message translates to:
  /// **'Database details'**
  String get databaseDetails;

  /// No description provided for @databaseRecordCount.
  ///
  /// In en, this message translates to:
  /// **'Total records'**
  String get databaseRecordCount;

  /// No description provided for @databaseRecordUnit.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{record} other{records}}'**
  String databaseRecordUnit(int count);

  /// No description provided for @databaseCollectionCount.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get databaseCollectionCount;

  /// No description provided for @databaseValueDataSize.
  ///
  /// In en, this message translates to:
  /// **'Value data size'**
  String get databaseValueDataSize;

  /// No description provided for @databaseCollections.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get databaseCollections;

  /// No description provided for @databaseCollectionSummary.
  ///
  /// In en, this message translates to:
  /// **'{recordCount} records · Value data {valueSize}'**
  String databaseCollectionSummary(int recordCount, String valueSize);

  /// No description provided for @databaseRecentUpdate.
  ///
  /// In en, this message translates to:
  /// **'Last update'**
  String get databaseRecentUpdate;

  /// No description provided for @databaseAddedRecords.
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get databaseAddedRecords;

  /// No description provided for @databaseRemovedRecords.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get databaseRemovedRecords;

  /// No description provided for @databaseChangedRecords.
  ///
  /// In en, this message translates to:
  /// **'Changed'**
  String get databaseChangedRecords;

  /// No description provided for @databaseSkippedRecords.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get databaseSkippedRecords;

  /// No description provided for @databaseUpdateStatisticsScope.
  ///
  /// In en, this message translates to:
  /// **'Changes in Depot keys and App tokens from the last update.'**
  String get databaseUpdateStatisticsScope;

  /// No description provided for @databaseNoUpdateStatistics.
  ///
  /// In en, this message translates to:
  /// **'No update statistics yet'**
  String get databaseNoUpdateStatistics;

  /// No description provided for @databaseNoCollections.
  ///
  /// In en, this message translates to:
  /// **'No collection records yet'**
  String get databaseNoCollections;

  /// No description provided for @databaseNotUpdatedDescription.
  ///
  /// In en, this message translates to:
  /// **'This source has no saved database records yet. Update the source, then refresh to view them.'**
  String get databaseNotUpdatedDescription;

  /// No description provided for @databaseLastUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated at'**
  String get databaseLastUpdated;

  /// No description provided for @databaseRevision.
  ///
  /// In en, this message translates to:
  /// **'Database revision'**
  String get databaseRevision;

  /// No description provided for @databaseManualUpdates.
  ///
  /// In en, this message translates to:
  /// **'Manual updates only'**
  String get databaseManualUpdates;

  /// No description provided for @databaseStatus.
  ///
  /// In en, this message translates to:
  /// **'Database status'**
  String get databaseStatus;

  /// No description provided for @sourceType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get sourceType;

  /// No description provided for @sourceOrigin.
  ///
  /// In en, this message translates to:
  /// **'Script origin'**
  String get sourceOrigin;

  /// No description provided for @builtInSource.
  ///
  /// In en, this message translates to:
  /// **'Built-in'**
  String get builtInSource;

  /// No description provided for @databaseSharedFile.
  ///
  /// In en, this message translates to:
  /// **'Shared database file'**
  String get databaseSharedFile;

  /// No description provided for @databaseSharedFileSize.
  ///
  /// In en, this message translates to:
  /// **'Shared file size'**
  String get databaseSharedFileSize;

  /// No description provided for @databaseEncryption.
  ///
  /// In en, this message translates to:
  /// **'Database encryption'**
  String get databaseEncryption;

  /// No description provided for @databaseSqlCipher.
  ///
  /// In en, this message translates to:
  /// **'SQLCipher'**
  String get databaseSqlCipher;

  /// No description provided for @databaseSharedFileDescription.
  ///
  /// In en, this message translates to:
  /// **'File size is for the main database shared by all sources and excludes WAL files. Value data sizes cover only this source\'s JSON values, excluding record keys and database overhead.'**
  String get databaseSharedFileDescription;

  /// No description provided for @databaseDepotKeys.
  ///
  /// In en, this message translates to:
  /// **'Depot keys'**
  String get databaseDepotKeys;

  /// No description provided for @databaseAppTokens.
  ///
  /// In en, this message translates to:
  /// **'App tokens'**
  String get databaseAppTokens;

  /// No description provided for @querySource.
  ///
  /// In en, this message translates to:
  /// **'Online query source'**
  String get querySource;

  /// No description provided for @manifestIds.
  ///
  /// In en, this message translates to:
  /// **'Manifest IDs'**
  String get manifestIds;

  /// No description provided for @manifestFiles.
  ///
  /// In en, this message translates to:
  /// **'Manifest files'**
  String get manifestFiles;

  /// No description provided for @addContentSource.
  ///
  /// In en, this message translates to:
  /// **'Add content source'**
  String get addContentSource;

  /// No description provided for @newContentSource.
  ///
  /// In en, this message translates to:
  /// **'New content source'**
  String get newContentSource;

  /// No description provided for @newDatabaseSource.
  ///
  /// In en, this message translates to:
  /// **'Blank database source'**
  String get newDatabaseSource;

  /// No description provided for @newQuerySource.
  ///
  /// In en, this message translates to:
  /// **'Blank online query source'**
  String get newQuerySource;

  /// No description provided for @createSourceFromTemplate.
  ///
  /// In en, this message translates to:
  /// **'Create from template'**
  String get createSourceFromTemplate;

  /// No description provided for @databaseTemplate.
  ///
  /// In en, this message translates to:
  /// **'Database template'**
  String get databaseTemplate;

  /// No description provided for @repositoryContentSource.
  ///
  /// In en, this message translates to:
  /// **'GitHub repository query'**
  String get repositoryContentSource;

  /// No description provided for @importScriptSource.
  ///
  /// In en, this message translates to:
  /// **'Import from local JS file'**
  String get importScriptSource;

  /// No description provided for @importScriptFromUrl.
  ///
  /// In en, this message translates to:
  /// **'Import from URL'**
  String get importScriptFromUrl;

  /// No description provided for @importLocalContent.
  ///
  /// In en, this message translates to:
  /// **'Import local content'**
  String get importLocalContent;

  /// No description provided for @editSource.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get editSource;

  /// No description provided for @editScript.
  ///
  /// In en, this message translates to:
  /// **'Edit script'**
  String get editScript;

  /// No description provided for @configureSource.
  ///
  /// In en, this message translates to:
  /// **'Configure source'**
  String get configureSource;

  /// No description provided for @validateScript.
  ///
  /// In en, this message translates to:
  /// **'Validate script'**
  String get validateScript;

  /// No description provided for @restoreBuiltInScript.
  ///
  /// In en, this message translates to:
  /// **'Restore built-in script'**
  String get restoreBuiltInScript;

  /// No description provided for @openScriptFolder.
  ///
  /// In en, this message translates to:
  /// **'Open script folder'**
  String get openScriptFolder;

  /// No description provided for @scriptSaved.
  ///
  /// In en, this message translates to:
  /// **'Script saved'**
  String get scriptSaved;

  /// No description provided for @scriptIsValid.
  ///
  /// In en, this message translates to:
  /// **'Script syntax and metadata are valid'**
  String get scriptIsValid;

  /// No description provided for @theseScriptChangesHaveNotBeenSaved.
  ///
  /// In en, this message translates to:
  /// **'These script changes have not been saved.'**
  String get theseScriptChangesHaveNotBeenSaved;

  /// No description provided for @testSource.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get testSource;

  /// No description provided for @updateSource.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get updateSource;

  /// No description provided for @enableSource.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get enableSource;

  /// No description provided for @disableSource.
  ///
  /// In en, this message translates to:
  /// **'Disable'**
  String get disableSource;

  /// No description provided for @deleteSource.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteSource;

  /// No description provided for @deleteSourceConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this content source and its local configuration?'**
  String get deleteSourceConfirm;

  /// No description provided for @sourceConfigurationRequired.
  ///
  /// In en, this message translates to:
  /// **'Setup required'**
  String get sourceConfigurationRequired;

  /// No description provided for @sourceConfigured.
  ///
  /// In en, this message translates to:
  /// **'Configured'**
  String get sourceConfigured;

  /// No description provided for @sourceNotTested.
  ///
  /// In en, this message translates to:
  /// **'Configured; not tested yet'**
  String get sourceNotTested;

  /// No description provided for @sourceNeverUpdated.
  ///
  /// In en, this message translates to:
  /// **'Not updated'**
  String get sourceNeverUpdated;

  /// No description provided for @noContentSources.
  ///
  /// In en, this message translates to:
  /// **'No content sources yet'**
  String get noContentSources;

  /// No description provided for @contentImport.
  ///
  /// In en, this message translates to:
  /// **'Add to Lua library'**
  String get contentImport;

  /// No description provided for @contentImportDlcSelection.
  ///
  /// In en, this message translates to:
  /// **'Choose DLC to include'**
  String get contentImportDlcSelection;

  /// No description provided for @contentImportDlcValidationFailed.
  ///
  /// In en, this message translates to:
  /// **'Selected DLC content is incomplete.'**
  String get contentImportDlcValidationFailed;

  /// No description provided for @contentImportDlcInvalidAppIds.
  ///
  /// In en, this message translates to:
  /// **'DLCs that cannot be attached or are missing content: {ids}'**
  String contentImportDlcInvalidAppIds(String ids);

  /// No description provided for @contentImportDlcInvalidDepotIds.
  ///
  /// In en, this message translates to:
  /// **'Depots with missing or mismatched keys: {ids}'**
  String contentImportDlcInvalidDepotIds(String ids);

  /// No description provided for @contentImportDlcReconfirm.
  ///
  /// In en, this message translates to:
  /// **'Invalid selections were cleared. Confirm the DLC selection again before previewing.'**
  String get contentImportDlcReconfirm;

  /// No description provided for @contentImportDlcSelectionSummary.
  ///
  /// In en, this message translates to:
  /// **'{selected}/{total} selected'**
  String contentImportDlcSelectionSummary(int selected, int total);

  /// No description provided for @contentImportLuaStructure.
  ///
  /// In en, this message translates to:
  /// **'Lua structure'**
  String get contentImportLuaStructure;

  /// No description provided for @contentImportRawLua.
  ///
  /// In en, this message translates to:
  /// **'View raw Lua'**
  String get contentImportRawLua;

  /// No description provided for @contentImportAppRecords.
  ///
  /// In en, this message translates to:
  /// **'App records'**
  String get contentImportAppRecords;

  /// No description provided for @contentImportFiles.
  ///
  /// In en, this message translates to:
  /// **'Files to import'**
  String get contentImportFiles;

  /// No description provided for @contentImportLuaFile.
  ///
  /// In en, this message translates to:
  /// **'Lua file'**
  String get contentImportLuaFile;

  /// No description provided for @contentImportFilesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} files'**
  String contentImportFilesCount(int count);

  /// No description provided for @contentImportAppIdLabel.
  ///
  /// In en, this message translates to:
  /// **'AppID {appId}'**
  String contentImportAppIdLabel(int appId);

  /// No description provided for @contentImportTargetApp.
  ///
  /// In en, this message translates to:
  /// **'Target game'**
  String get contentImportTargetApp;

  /// No description provided for @contentImportDlcRecords.
  ///
  /// In en, this message translates to:
  /// **'DLC'**
  String get contentImportDlcRecords;

  /// No description provided for @contentImportOtherAppRecords.
  ///
  /// In en, this message translates to:
  /// **'Other or unclassified AppIDs'**
  String get contentImportOtherAppRecords;

  /// No description provided for @contentImportKeyPresent.
  ///
  /// In en, this message translates to:
  /// **'Key configured'**
  String get contentImportKeyPresent;

  /// No description provided for @contentImportKeyAbsent.
  ///
  /// In en, this message translates to:
  /// **'No key detected'**
  String get contentImportKeyAbsent;

  /// No description provided for @contentImportNoKeyValue.
  ///
  /// In en, this message translates to:
  /// **'No literal depot key provided'**
  String get contentImportNoKeyValue;

  /// No description provided for @contentImportTokenRecordInfo.
  ///
  /// In en, this message translates to:
  /// **'AppID {appId} · token value hidden'**
  String contentImportTokenRecordInfo(int appId);

  /// No description provided for @contentImportTokenRecords.
  ///
  /// In en, this message translates to:
  /// **'Access-token records'**
  String get contentImportTokenRecords;

  /// No description provided for @contentImportManifestPins.
  ///
  /// In en, this message translates to:
  /// **'Manifest versions in Lua'**
  String get contentImportManifestPins;

  /// No description provided for @contentImportStoreComparison.
  ///
  /// In en, this message translates to:
  /// **'Steam Store DLC comparison'**
  String get contentImportStoreComparison;

  /// No description provided for @contentImportStoreMissingDlc.
  ///
  /// In en, this message translates to:
  /// **'Listed in the Store, absent from Lua'**
  String get contentImportStoreMissingDlc;

  /// No description provided for @contentImportStoreDlcUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Steam Store DLC list was unavailable; other AppIDs cannot be classified yet'**
  String get contentImportStoreDlcUnavailable;

  /// No description provided for @contentImportNoStoreMissingDlc.
  ///
  /// In en, this message translates to:
  /// **'All Store-listed DLCs are present in Lua'**
  String get contentImportNoStoreMissingDlc;

  /// No description provided for @contentImportManifestCache.
  ///
  /// In en, this message translates to:
  /// **'Manifest cache'**
  String get contentImportManifestCache;

  /// No description provided for @contentImportManifestBuildId.
  ///
  /// In en, this message translates to:
  /// **'Build ID {buildId}'**
  String contentImportManifestBuildId(int buildId);

  /// No description provided for @contentImportManifestCacheNote.
  ///
  /// In en, this message translates to:
  /// **'Steam\'s depotcache is shared by the client. An existing filename only means that cache path already has a file; the cache does not record which game originally produced it.'**
  String get contentImportManifestCacheNote;

  /// No description provided for @contentImportCacheMatches.
  ///
  /// In en, this message translates to:
  /// **'The target already has identical content'**
  String get contentImportCacheMatches;

  /// No description provided for @contentImportCacheConflict.
  ///
  /// In en, this message translates to:
  /// **'The target already has different content'**
  String get contentImportCacheConflict;

  /// No description provided for @contentImportCacheWillWrite.
  ///
  /// In en, this message translates to:
  /// **'This cache file will be written'**
  String get contentImportCacheWillWrite;

  /// No description provided for @contentImportManifestIdentity.
  ///
  /// In en, this message translates to:
  /// **'Depot {depotId} · Manifest {manifestId}'**
  String contentImportManifestIdentity(int depotId, String manifestId);

  /// No description provided for @contentImportLuaCommandCount.
  ///
  /// In en, this message translates to:
  /// **'{count} supported Lua commands parsed'**
  String contentImportLuaCommandCount(int count);

  /// No description provided for @luaContentSource.
  ///
  /// In en, this message translates to:
  /// **'Lua content source'**
  String get luaContentSource;

  /// No description provided for @manifestContentSource.
  ///
  /// In en, this message translates to:
  /// **'Manifest source (optional)'**
  String get manifestContentSource;

  /// No description provided for @noManifestSource.
  ///
  /// In en, this message translates to:
  /// **'None; let Steam or the kernel retrieve manifests'**
  String get noManifestSource;

  /// No description provided for @previewContent.
  ///
  /// In en, this message translates to:
  /// **'Preview content'**
  String get previewContent;

  /// No description provided for @importContent.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get importContent;

  /// No description provided for @contentImportComplete.
  ///
  /// In en, this message translates to:
  /// **'Import complete'**
  String get contentImportComplete;

  /// No description provided for @contentImportReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace existing files and back up'**
  String get contentImportReplace;

  /// No description provided for @configureContentSources.
  ///
  /// In en, this message translates to:
  /// **'Manage content sources'**
  String get configureContentSources;

  /// No description provided for @sourceName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get sourceName;

  /// No description provided for @depotKeysUrl.
  ///
  /// In en, this message translates to:
  /// **'Depot keys JSON URL'**
  String get depotKeysUrl;

  /// No description provided for @appTokensUrl.
  ///
  /// In en, this message translates to:
  /// **'App tokens JSON URL'**
  String get appTokensUrl;

  /// No description provided for @dynamicSubscriptionSource.
  ///
  /// In en, this message translates to:
  /// **'Database script'**
  String get dynamicSubscriptionSource;

  /// No description provided for @dynamicSubscriptionScriptNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Not configured'**
  String get dynamicSubscriptionScriptNotConfigured;

  /// No description provided for @dynamicSubscriptionScriptDescription.
  ///
  /// In en, this message translates to:
  /// **'The settings below come from the script\'s @param metadata.'**
  String get dynamicSubscriptionScriptDescription;

  /// No description provided for @invalidSubscriptionScript.
  ///
  /// In en, this message translates to:
  /// **'The script needs valid metadata with @type database and update(ctx), query(ctx) and download(ctx) entry points.'**
  String get invalidSubscriptionScript;

  /// No description provided for @sourceUpdateInterval.
  ///
  /// In en, this message translates to:
  /// **'Update interval (hours)'**
  String get sourceUpdateInterval;

  /// No description provided for @sourceEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable this content source'**
  String get sourceEnabled;

  /// No description provided for @requiredField.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get requiredField;

  /// No description provided for @invalidUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter an HTTP or HTTPS URL'**
  String get invalidUrl;

  /// No description provided for @invalidUpdateInterval.
  ///
  /// In en, this message translates to:
  /// **'Enter a whole number from 0 to 8760.'**
  String get invalidUpdateInterval;

  /// No description provided for @sourceTestSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Test succeeded'**
  String get sourceTestSucceeded;

  /// No description provided for @sourceTestFailed.
  ///
  /// In en, this message translates to:
  /// **'Test failed'**
  String get sourceTestFailed;

  /// No description provided for @sourceUpdateComplete.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get sourceUpdateComplete;

  /// No description provided for @includeDlc.
  ///
  /// In en, this message translates to:
  /// **'Include DLC'**
  String get includeDlc;

  /// No description provided for @pinManifestVersions.
  ///
  /// In en, this message translates to:
  /// **'Pin manifest versions'**
  String get pinManifestVersions;

  /// No description provided for @refreshContentMetadata.
  ///
  /// In en, this message translates to:
  /// **'Refresh depot metadata online'**
  String get refreshContentMetadata;

  /// No description provided for @contentImportNoLuaSource.
  ///
  /// In en, this message translates to:
  /// **'Add or enable a content source that provides Lua first'**
  String get contentImportNoLuaSource;

  /// No description provided for @originalCoverUrl.
  ///
  /// In en, this message translates to:
  /// **'Original cover URL'**
  String get originalCoverUrl;

  /// No description provided for @steamStoreApi.
  ///
  /// In en, this message translates to:
  /// **'Steam Store API'**
  String get steamStoreApi;

  /// No description provided for @heyboxApi.
  ///
  /// In en, this message translates to:
  /// **'Heybox API'**
  String get heyboxApi;

  /// No description provided for @akamaiMain.
  ///
  /// In en, this message translates to:
  /// **'Akamai main'**
  String get akamaiMain;

  /// No description provided for @akamaiBackup.
  ///
  /// In en, this message translates to:
  /// **'Akamai backup'**
  String get akamaiBackup;

  /// No description provided for @cloudflareCdn.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare CDN'**
  String get cloudflareCdn;

  /// No description provided for @akamaiPortrait.
  ///
  /// In en, this message translates to:
  /// **'Akamai portrait'**
  String get akamaiPortrait;

  /// No description provided for @contentImportNoLocalLua.
  ///
  /// In en, this message translates to:
  /// **'No Lua configuration with a valid addappid was found. Manifest files alone cannot add a game.'**
  String get contentImportNoLocalLua;

  /// No description provided for @contentImportPerGame.
  ///
  /// In en, this message translates to:
  /// **'Each game is imported independently. Failed games are listed without undoing successfully imported games.'**
  String get contentImportPerGame;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @tools2.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get tools2;

  /// No description provided for @downloadManageTrainers.
  ///
  /// In en, this message translates to:
  /// **'Download & manage trainers'**
  String get downloadManageTrainers;

  /// No description provided for @addLuaFromAContentSource.
  ///
  /// In en, this message translates to:
  /// **'Add Lua from a content source'**
  String get addLuaFromAContentSource;

  /// No description provided for @accountExtraction.
  ///
  /// In en, this message translates to:
  /// **'Account & extraction'**
  String get accountExtraction;

  /// No description provided for @patchesLicenses.
  ///
  /// In en, this message translates to:
  /// **'Patches & licenses'**
  String get patchesLicenses;

  /// No description provided for @manageAchievements2.
  ///
  /// In en, this message translates to:
  /// **'Manage achievements'**
  String get manageAchievements2;

  /// No description provided for @dashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboard;

  /// No description provided for @showPanel.
  ///
  /// In en, this message translates to:
  /// **'Show panel'**
  String get showPanel;

  /// No description provided for @hidePanel.
  ///
  /// In en, this message translates to:
  /// **'Hide panel'**
  String get hidePanel;

  /// No description provided for @accountExtraction2.
  ///
  /// In en, this message translates to:
  /// **'Account & extraction'**
  String get accountExtraction2;

  /// No description provided for @steamAccount.
  ///
  /// In en, this message translates to:
  /// **'Steam account'**
  String get steamAccount;

  /// No description provided for @accountManagement.
  ///
  /// In en, this message translates to:
  /// **'Account management'**
  String get accountManagement;

  /// No description provided for @steamAccounts.
  ///
  /// In en, this message translates to:
  /// **'Steam accounts'**
  String get steamAccounts;

  /// No description provided for @addSteamAccount.
  ///
  /// In en, this message translates to:
  /// **'Add Steam account'**
  String get addSteamAccount;

  /// No description provided for @addSteamAccountDescription.
  ///
  /// In en, this message translates to:
  /// **'Open Steam\'s own sign-in flow. FlSteamLua never asks for your Steam password.'**
  String get addSteamAccountDescription;

  /// No description provided for @currentSteamAccount.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get currentSteamAccount;

  /// No description provided for @switchSteamAccount.
  ///
  /// In en, this message translates to:
  /// **'Switch account'**
  String get switchSteamAccount;

  /// No description provided for @steamWillRestartToSwitchAccount.
  ///
  /// In en, this message translates to:
  /// **'Steam will restart and switch to this account.'**
  String get steamWillRestartToSwitchAccount;

  /// No description provided for @steamWillOpenItsOwnLogin.
  ///
  /// In en, this message translates to:
  /// **'Steam will open its own sign-in flow. Sign in there, then return and refresh the account list.'**
  String get steamWillOpenItsOwnLogin;

  /// No description provided for @noSteamAccounts.
  ///
  /// In en, this message translates to:
  /// **'No Steam accounts found'**
  String get noSteamAccounts;

  /// No description provided for @noSteamAccountsDescription.
  ///
  /// In en, this message translates to:
  /// **'Start Steam and sign in, then refresh this page.'**
  String get noSteamAccountsDescription;

  /// No description provided for @searchSteamAccounts.
  ///
  /// In en, this message translates to:
  /// **'Search names, accounts or Steam IDs'**
  String get searchSteamAccounts;

  /// No description provided for @launchSteamOnline.
  ///
  /// In en, this message translates to:
  /// **'Launch Steam online'**
  String get launchSteamOnline;

  /// No description provided for @launchSteamOffline.
  ///
  /// In en, this message translates to:
  /// **'Launch Steam offline'**
  String get launchSteamOffline;

  /// No description provided for @openSteamAccountUserdata.
  ///
  /// In en, this message translates to:
  /// **'Open userdata folder'**
  String get openSteamAccountUserdata;

  /// No description provided for @copySteamId64.
  ///
  /// In en, this message translates to:
  /// **'Copy SteamID64'**
  String get copySteamId64;

  /// No description provided for @copySteamId3.
  ///
  /// In en, this message translates to:
  /// **'Copy SteamID3 (numeric)'**
  String get copySteamId3;

  /// No description provided for @steamAccountIdCopied.
  ///
  /// In en, this message translates to:
  /// **'Steam account ID copied'**
  String get steamAccountIdCopied;

  /// No description provided for @removeSteamAccount.
  ///
  /// In en, this message translates to:
  /// **'Remove account'**
  String get removeSteamAccount;

  /// No description provided for @removeSteamAccountConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove the saved account record for “{name}”? Userdata files and game saves will be kept.'**
  String removeSteamAccountConfirm(String name);

  /// No description provided for @steamAccountRemoved.
  ///
  /// In en, this message translates to:
  /// **'Account removed'**
  String get steamAccountRemoved;

  /// No description provided for @chooseAFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose a folder'**
  String get chooseAFolder;

  /// No description provided for @chooseTheSteamInstallationFolderContainingSteamExe.
  ///
  /// In en, this message translates to:
  /// **'Choose the Steam installation folder containing steam.exe.'**
  String get chooseTheSteamInstallationFolderContainingSteamExe;

  /// No description provided for @theLuaFolderDoesNotExistChooseAnExistingFolder.
  ///
  /// In en, this message translates to:
  /// **'The Lua folder does not exist. Choose an existing folder.'**
  String get theLuaFolderDoesNotExistChooseAnExistingFolder;

  /// No description provided for @refreshGameLibrary.
  ///
  /// In en, this message translates to:
  /// **'Refresh game library'**
  String get refreshGameLibrary;

  /// No description provided for @pathsSavedAndGameLibraryRefreshed.
  ///
  /// In en, this message translates to:
  /// **'Paths saved and game library refreshed.'**
  String get pathsSavedAndGameLibraryRefreshed;

  /// No description provided for @useOwnerRepositoryForExampleYournameFlsteamlua.
  ///
  /// In en, this message translates to:
  /// **'Use owner/repository, for example yourname/FlSteamLua.'**
  String get useOwnerRepositoryForExampleYournameFlsteamlua;

  /// No description provided for @theFlsteamluaReleaseRepositoryIsNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'The FlSteamLua release repository is not configured.'**
  String get theFlsteamluaReleaseRepositoryIsNotConfigured;

  /// No description provided for @youAreUsingTheLatestPublishedVersion.
  ///
  /// In en, this message translates to:
  /// **'You are using the latest published version.'**
  String get youAreUsingTheLatestPublishedVersion;

  /// No description provided for @noReleaseNotesWereProvided.
  ///
  /// In en, this message translates to:
  /// **'No release notes were provided.'**
  String get noReleaseNotesWereProvided;

  /// No description provided for @later.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get later;

  /// No description provided for @releasePage.
  ///
  /// In en, this message translates to:
  /// **'Release page'**
  String get releasePage;

  /// No description provided for @downloadUpdate.
  ///
  /// In en, this message translates to:
  /// **'Download update'**
  String get downloadUpdate;

  /// No description provided for @updateLatestInstalled.
  ///
  /// In en, this message translates to:
  /// **'Latest version installed'**
  String get updateLatestInstalled;

  /// No description provided for @updateReinstall.
  ///
  /// In en, this message translates to:
  /// **'Download and reinstall'**
  String get updateReinstall;

  /// No description provided for @updateLatestVersion.
  ///
  /// In en, this message translates to:
  /// **'Latest version: {version}'**
  String updateLatestVersion(String version);

  /// No description provided for @updateCurrentVersion.
  ///
  /// In en, this message translates to:
  /// **'Installed version: {version}'**
  String updateCurrentVersion(String version);

  /// No description provided for @downloadApplicationUpdate.
  ///
  /// In en, this message translates to:
  /// **'Download application update'**
  String get downloadApplicationUpdate;

  /// No description provided for @updateDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Update downloaded: {path}'**
  String updateDownloaded(String path);

  /// No description provided for @updateReadyTitle.
  ///
  /// In en, this message translates to:
  /// **'Update ready'**
  String get updateReadyTitle;

  /// No description provided for @updateReadyDescription.
  ///
  /// In en, this message translates to:
  /// **'The download was verified. Close FlSteamLua on the next step and run the installer now?'**
  String get updateReadyDescription;

  /// No description provided for @installUpdateNow.
  ///
  /// In en, this message translates to:
  /// **'Install now'**
  String get installUpdateNow;

  /// No description provided for @openFolder2.
  ///
  /// In en, this message translates to:
  /// **'Open folder'**
  String get openFolder2;

  /// No description provided for @makeYourGameCompanionFeelAtHome.
  ///
  /// In en, this message translates to:
  /// **'Make your game companion feel at home.'**
  String get makeYourGameCompanionFeelAtHome;

  /// No description provided for @steamClientSettings.
  ///
  /// In en, this message translates to:
  /// **'Steam client'**
  String get steamClientSettings;

  /// No description provided for @steamInstallationFolder.
  ///
  /// In en, this message translates to:
  /// **'Steam installation folder'**
  String get steamInstallationFolder;

  /// No description provided for @theFolderContainingSteamExe.
  ///
  /// In en, this message translates to:
  /// **'The folder containing steam.exe'**
  String get theFolderContainingSteamExe;

  /// No description provided for @luaFolder.
  ///
  /// In en, this message translates to:
  /// **'Lua folder'**
  String get luaFolder;

  /// No description provided for @saveAndRefreshLibrary.
  ///
  /// In en, this message translates to:
  /// **'Save and refresh library'**
  String get saveAndRefreshLibrary;

  /// No description provided for @appearanceAndInteraction.
  ///
  /// In en, this message translates to:
  /// **'Appearance and interaction'**
  String get appearanceAndInteraction;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @followTheSystemOrChooseALightOrDarkAppearance.
  ///
  /// In en, this message translates to:
  /// **'Follow the system or choose a light or dark appearance.'**
  String get followTheSystemOrChooseALightOrDarkAppearance;

  /// No description provided for @system.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get system;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @switchToLightTheme.
  ///
  /// In en, this message translates to:
  /// **'Switch to light theme'**
  String get switchToLightTheme;

  /// No description provided for @switchToDarkTheme.
  ///
  /// In en, this message translates to:
  /// **'Switch to dark theme'**
  String get switchToDarkTheme;

  /// No description provided for @displayLanguage.
  ///
  /// In en, this message translates to:
  /// **'Display language'**
  String get displayLanguage;

  /// No description provided for @appliesImmediatelyWithoutRestarting.
  ///
  /// In en, this message translates to:
  /// **'Applies immediately without restarting.'**
  String get appliesImmediatelyWithoutRestarting;

  /// No description provided for @expandedSidebar.
  ///
  /// In en, this message translates to:
  /// **'Expanded sidebar'**
  String get expandedSidebar;

  /// No description provided for @showDestinationLabelsAlongsideIcons.
  ///
  /// In en, this message translates to:
  /// **'Show destination labels alongside icons.'**
  String get showDestinationLabelsAlongsideIcons;

  /// No description provided for @keepRunningInTheTray.
  ///
  /// In en, this message translates to:
  /// **'Keep running in the tray'**
  String get keepRunningInTheTray;

  /// No description provided for @keepBackgroundTasksRunningQuitFromTheTrayMenu.
  ///
  /// In en, this message translates to:
  /// **'Keep background tasks running; quit from the tray menu.'**
  String get keepBackgroundTasksRunningQuitFromTheTrayMenu;

  /// No description provided for @closeSteamToContinue.
  ///
  /// In en, this message translates to:
  /// **'Close Steam to continue'**
  String get closeSteamToContinue;

  /// No description provided for @closeSteamToContinueDescription.
  ///
  /// In en, this message translates to:
  /// **'This change updates Steam files. Steam and its game processes must be closed before the change can continue.'**
  String get closeSteamToContinueDescription;

  /// No description provided for @closeAndContinue.
  ///
  /// In en, this message translates to:
  /// **'Close and continue'**
  String get closeAndContinue;

  /// No description provided for @steamClient.
  ///
  /// In en, this message translates to:
  /// **'Steam client'**
  String get steamClient;

  /// No description provided for @steamClientRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get steamClientRunning;

  /// No description provided for @steamClientNotRunning.
  ///
  /// In en, this message translates to:
  /// **'Not running'**
  String get steamClientNotRunning;

  /// No description provided for @steamClientChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking...'**
  String get steamClientChecking;

  /// No description provided for @steamUpdateControl.
  ///
  /// In en, this message translates to:
  /// **'Steam update control'**
  String get steamUpdateControl;

  /// No description provided for @steamUpdateControlDescription.
  ///
  /// In en, this message translates to:
  /// **'Manage Steam client update behavior globally.'**
  String get steamUpdateControlDescription;

  /// No description provided for @disableSteamUpdateCheck.
  ///
  /// In en, this message translates to:
  /// **'Disable Steam update checks'**
  String get disableSteamUpdateCheck;

  /// No description provided for @disableSteamForcedUpdate.
  ///
  /// In en, this message translates to:
  /// **'Disable forced Steam updates'**
  String get disableSteamForcedUpdate;

  /// No description provided for @notEnabled.
  ///
  /// In en, this message translates to:
  /// **'Not enabled'**
  String get notEnabled;

  /// No description provided for @startSteam.
  ///
  /// In en, this message translates to:
  /// **'Start Steam'**
  String get startSteam;

  /// No description provided for @stopSteam.
  ///
  /// In en, this message translates to:
  /// **'Close Steam'**
  String get stopSteam;

  /// No description provided for @restartSteam.
  ///
  /// In en, this message translates to:
  /// **'Restart Steam'**
  String get restartSteam;

  /// No description provided for @downloadsKernelAndAccount.
  ///
  /// In en, this message translates to:
  /// **'Downloads, kernel and account'**
  String get downloadsKernelAndAccount;

  /// No description provided for @kernelManager.
  ///
  /// In en, this message translates to:
  /// **'Kernel manager'**
  String get kernelManager;

  /// No description provided for @downloadImportOrSwitchKernelsAndRestoreBackups.
  ///
  /// In en, this message translates to:
  /// **'Download, import or switch kernels and restore backups.'**
  String get downloadImportOrSwitchKernelsAndRestoreBackups;

  /// No description provided for @steamAccountAndExtraction.
  ///
  /// In en, this message translates to:
  /// **'Steam account and extraction'**
  String get steamAccountAndExtraction;

  /// No description provided for @signInVerifySteamGuardAndExtractLicensedContent.
  ///
  /// In en, this message translates to:
  /// **'Sign in, verify Steam Guard and extract licensed content.'**
  String get signInVerifySteamGuardAndExtractLicensedContent;

  /// No description provided for @chooseCoverAndGithubDownloadSourcesAndTestTheirLatency.
  ///
  /// In en, this message translates to:
  /// **'Choose cover and GitHub download sources and test their latency.'**
  String get chooseCoverAndGithubDownloadSourcesAndTestTheirLatency;

  /// No description provided for @applicationUpdates.
  ///
  /// In en, this message translates to:
  /// **'Application updates'**
  String get applicationUpdates;

  /// No description provided for @flsteamluaReleaseRepository.
  ///
  /// In en, this message translates to:
  /// **'FlSteamLua release repository'**
  String get flsteamluaReleaseRepository;

  /// No description provided for @useTheReleaseRepositoryForThisFlutterApplication.
  ///
  /// In en, this message translates to:
  /// **'Use the release repository for this Flutter application.'**
  String get useTheReleaseRepositoryForThisFlutterApplication;

  /// No description provided for @saveRepository.
  ///
  /// In en, this message translates to:
  /// **'Save repository'**
  String get saveRepository;

  /// No description provided for @checkForUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get checkForUpdates;

  /// No description provided for @viewNewVersion.
  ///
  /// In en, this message translates to:
  /// **'View new version {value1}'**
  String viewNewVersion(String value1);

  /// No description provided for @aboutFlsteamlua.
  ///
  /// In en, this message translates to:
  /// **'About FlSteamLua'**
  String get aboutFlsteamlua;

  /// No description provided for @anOpenSourceDesktopCompanionForYourLibraryAchievementsAndSaves.
  ///
  /// In en, this message translates to:
  /// **'An open-source desktop companion for your library, achievements and saves.'**
  String get anOpenSourceDesktopCompanionForYourLibraryAchievementsAndSaves;

  /// No description provided for @projectThanks.
  ///
  /// In en, this message translates to:
  /// **'Project thanks'**
  String get projectThanks;

  /// No description provided for @uiComponentsAndMotionAreAdaptedFromFlclashFeaturesAreBasedOnFluentSteamLuaAndReimplem.
  ///
  /// In en, this message translates to:
  /// **'UI components and motion are adapted from FlClash. Features are based on Fluent-Steam-Lua and reimplemented in Flutter and Dart.'**
  String
  get uiComponentsAndMotionAreAdaptedFromFlclashFeaturesAreBasedOnFluentSteamLuaAndReimplem;

  /// No description provided for @openSourceLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get openSourceLicenses;

  /// No description provided for @searchLicenseComponents.
  ///
  /// In en, this message translates to:
  /// **'Search components'**
  String get searchLicenseComponents;

  /// No description provided for @licenseNoticeCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 license notice} other{{count} license notices}}'**
  String licenseNoticeCount(int count);

  /// No description provided for @noLicenseComponents.
  ///
  /// In en, this message translates to:
  /// **'No licensed components found'**
  String get noLicenseComponents;

  /// No description provided for @browseFolders.
  ///
  /// In en, this message translates to:
  /// **'Browse folders'**
  String get browseFolders;

  /// No description provided for @stopGame2.
  ///
  /// In en, this message translates to:
  /// **'Stop game'**
  String get stopGame2;

  /// No description provided for @updateSubscriptionCaches.
  ///
  /// In en, this message translates to:
  /// **'Update subscription caches'**
  String get updateSubscriptionCaches;

  /// No description provided for @refreshLibrary.
  ///
  /// In en, this message translates to:
  /// **'Refresh library'**
  String get refreshLibrary;

  /// No description provided for @enabled3.
  ///
  /// In en, this message translates to:
  /// **'{enabledLua} enabled'**
  String enabled3(String enabledLua);

  /// No description provided for @manageLua.
  ///
  /// In en, this message translates to:
  /// **'Manage Lua'**
  String get manageLua;

  /// No description provided for @steamLibrary.
  ///
  /// In en, this message translates to:
  /// **'Steam library'**
  String get steamLibrary;

  /// No description provided for @running2.
  ///
  /// In en, this message translates to:
  /// **'{runningCount} running'**
  String running2(String runningCount);

  /// No description provided for @steamIsNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Steam is not connected'**
  String get steamIsNotConnected;

  /// No description provided for @openLibrary.
  ///
  /// In en, this message translates to:
  /// **'Open library'**
  String get openLibrary;

  /// No description provided for @kernel.
  ///
  /// In en, this message translates to:
  /// **'Kernel'**
  String get kernel;

  /// No description provided for @couldNotReadKernel.
  ///
  /// In en, this message translates to:
  /// **'Could not read kernel'**
  String get couldNotReadKernel;

  /// No description provided for @detectingKernel.
  ///
  /// In en, this message translates to:
  /// **'Detecting kernel'**
  String get detectingKernel;

  /// No description provided for @notInstalled.
  ///
  /// In en, this message translates to:
  /// **'Not installed'**
  String get notInstalled;

  /// No description provided for @manageKernel.
  ///
  /// In en, this message translates to:
  /// **'Manage kernel'**
  String get manageKernel;

  /// No description provided for @enabled4.
  ///
  /// In en, this message translates to:
  /// **'{enabledSources} enabled'**
  String enabled4(String enabledSources);

  /// No description provided for @someSourcesNeedConfigurationOrTesting.
  ///
  /// In en, this message translates to:
  /// **'Some sources need configuration or testing'**
  String get someSourcesNeedConfigurationOrTesting;

  /// No description provided for @manageSources.
  ///
  /// In en, this message translates to:
  /// **'Manage sources'**
  String get manageSources;

  /// No description provided for @updateCaches.
  ///
  /// In en, this message translates to:
  /// **'Update caches'**
  String get updateCaches;

  /// No description provided for @running3.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get running3;

  /// No description provided for @viewTasks.
  ///
  /// In en, this message translates to:
  /// **'View tasks'**
  String get viewTasks;

  /// No description provided for @activeTasks.
  ///
  /// In en, this message translates to:
  /// **'Active tasks'**
  String get activeTasks;

  /// No description provided for @continuePlaying.
  ///
  /// In en, this message translates to:
  /// **'Continue playing'**
  String get continuePlaying;

  /// No description provided for @allGames.
  ///
  /// In en, this message translates to:
  /// **'All games'**
  String get allGames;

  /// No description provided for @cancelling2.
  ///
  /// In en, this message translates to:
  /// **'Cancelling'**
  String get cancelling2;

  /// No description provided for @cancelTask.
  ///
  /// In en, this message translates to:
  /// **'Cancel task'**
  String get cancelTask;

  /// No description provided for @enterAValidAppid3.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid AppID.'**
  String get enterAValidAppid3;

  /// No description provided for @dlcAnalysis2.
  ///
  /// In en, this message translates to:
  /// **'DLC management: {appId}'**
  String dlcAnalysis2(String appId);

  /// No description provided for @dlcDepotStructure.
  ///
  /// In en, this message translates to:
  /// **'DLC depot structure'**
  String get dlcDepotStructure;

  /// No description provided for @allDlcStructures.
  ///
  /// In en, this message translates to:
  /// **'All structures'**
  String get allDlcStructures;

  /// No description provided for @confirmDlcAdditions.
  ///
  /// In en, this message translates to:
  /// **'Confirm DLC additions'**
  String get confirmDlcAdditions;

  /// No description provided for @theExistingLuaWillBeBackedUpOnlyTheSelectedLinesBelowAreAppendedExistingScriptsKeysAn.
  ///
  /// In en, this message translates to:
  /// **'The existing Lua will be backed up. Only the selected lines below are appended; existing scripts, keys and manifest pins are preserved.'**
  String
  get theExistingLuaWillBeBackedUpOnlyTheSelectedLinesBelowAreAppendedExistingScriptsKeysAn;

  /// No description provided for @backUpAndAppend.
  ///
  /// In en, this message translates to:
  /// **'Back up and append'**
  String get backUpAndAppend;

  /// No description provided for @saveDlcSuggestions.
  ///
  /// In en, this message translates to:
  /// **'Save DLC suggestions: {appId}'**
  String saveDlcSuggestions(String appId);

  /// No description provided for @appendedLinesAnalyzeAgainToVerifyTheCurrentConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Appended {count} lines. Analyze again to verify the current configuration.'**
  String appendedLinesAnalyzeAgainToVerifyTheCurrentConfiguration(String count);

  /// No description provided for @queryFailedUnknown.
  ///
  /// In en, this message translates to:
  /// **'Query failed / unknown'**
  String get queryFailedUnknown;

  /// No description provided for @noIndependentDepot.
  ///
  /// In en, this message translates to:
  /// **'No independent depot'**
  String get noIndependentDepot;

  /// No description provided for @singleDepot.
  ///
  /// In en, this message translates to:
  /// **'Single depot'**
  String get singleDepot;

  /// No description provided for @multipleDepots.
  ///
  /// In en, this message translates to:
  /// **'Multiple depots'**
  String get multipleDepots;

  /// No description provided for @inTheMainGame.
  ///
  /// In en, this message translates to:
  /// **'In the main game'**
  String get inTheMainGame;

  /// No description provided for @compareSteamDepotMetadataWithTheCurrentLuaAndTheContentSourceSelectedForThisAnalysisP.
  ///
  /// In en, this message translates to:
  /// **'Compare Steam depot metadata with the current Lua and the content source selected for this analysis. Preview the DLC configuration before appending.'**
  String
  get compareSteamDepotMetadataWithTheCurrentLuaAndTheContentSourceSelectedForThisAnalysisP;

  /// No description provided for @contentSourceOptional.
  ///
  /// In en, this message translates to:
  /// **'Content source (optional)'**
  String get contentSourceOptional;

  /// No description provided for @doNotUseAContentSourceCache.
  ///
  /// In en, this message translates to:
  /// **'Do not use a content source cache'**
  String get doNotUseAContentSourceCache;

  /// No description provided for @contentSourceSubscriptionOptional.
  ///
  /// In en, this message translates to:
  /// **'Content-source subscription (optional)'**
  String get contentSourceSubscriptionOptional;

  /// No description provided for @doNotUseASubscriptionCache.
  ///
  /// In en, this message translates to:
  /// **'Do not use a subscription cache'**
  String get doNotUseASubscriptionCache;

  /// No description provided for @existingLuaFile.
  ///
  /// In en, this message translates to:
  /// **'Existing Lua file'**
  String get existingLuaFile;

  /// No description provided for @leaveEmptyToSearchTheConfiguredLuaFolderOrSelectADisabledLuaFile.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to search the configured Lua folder, or select a disabled Lua file.'**
  String get leaveEmptyToSearchTheConfiguredLuaFolderOrSelectADisabledLuaFile;

  /// No description provided for @chooseLua.
  ///
  /// In en, this message translates to:
  /// **'Choose Lua'**
  String get chooseLua;

  /// No description provided for @analyzeDlc.
  ///
  /// In en, this message translates to:
  /// **'Refresh DLC'**
  String get analyzeDlc;

  /// No description provided for @previewDlcChanges.
  ///
  /// In en, this message translates to:
  /// **'Preview Lua changes'**
  String get previewDlcChanges;

  /// No description provided for @mainDepotsDlcReferencedByLua.
  ///
  /// In en, this message translates to:
  /// **'{mainDepotCount} main depots · {value2} DLC referenced by Lua.'**
  String mainDepotsDlcReferencedByLua(String mainDepotCount, String value2);

  /// No description provided for @allLayouts.
  ///
  /// In en, this message translates to:
  /// **'All layouts'**
  String get allLayouts;

  /// No description provided for @steamReturnedNoDlcForThisGame.
  ///
  /// In en, this message translates to:
  /// **'Steam returned no DLC for this game.'**
  String get steamReturnedNoDlcForThisGame;

  /// No description provided for @referenced.
  ///
  /// In en, this message translates to:
  /// **'referenced'**
  String get referenced;

  /// No description provided for @notConfigured.
  ///
  /// In en, this message translates to:
  /// **'not configured'**
  String get notConfigured;

  /// No description provided for @luaSuggestedLines.
  ///
  /// In en, this message translates to:
  /// **'Lua {value1} · {suggestionsCount} suggested lines'**
  String luaSuggestedLines(String value1, String suggestionsCount);

  /// No description provided for @missingKeysSkipped.
  ///
  /// In en, this message translates to:
  /// **'Missing keys, skipped: {join}'**
  String missingKeysSkipped(String join);

  /// No description provided for @selectedAdditions.
  ///
  /// In en, this message translates to:
  /// **'Selected additions'**
  String get selectedAdditions;

  /// No description provided for @noLinesSelected.
  ///
  /// In en, this message translates to:
  /// **'No lines selected.'**
  String get noLinesSelected;

  /// No description provided for @copySuggestions.
  ///
  /// In en, this message translates to:
  /// **'Copy suggestions'**
  String get copySuggestions;

  /// No description provided for @previewAndAppendToLua.
  ///
  /// In en, this message translates to:
  /// **'Preview and append to Lua'**
  String get previewAndAppendToLua;

  /// No description provided for @free.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get free;

  /// No description provided for @pinWindow.
  ///
  /// In en, this message translates to:
  /// **'Pin window'**
  String get pinWindow;

  /// No description provided for @unpinWindow.
  ///
  /// In en, this message translates to:
  /// **'Unpin window'**
  String get unpinWindow;

  /// No description provided for @minimizeWindow.
  ///
  /// In en, this message translates to:
  /// **'Minimize'**
  String get minimizeWindow;

  /// No description provided for @maximizeWindow.
  ///
  /// In en, this message translates to:
  /// **'Maximize'**
  String get maximizeWindow;

  /// No description provided for @restoreWindow.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restoreWindow;

  /// No description provided for @closeWindow.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get closeWindow;

  /// No description provided for @layout.
  ///
  /// In en, this message translates to:
  /// **'Layout'**
  String get layout;

  /// No description provided for @comfortable.
  ///
  /// In en, this message translates to:
  /// **'Comfortable'**
  String get comfortable;

  /// No description provided for @standard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get standard;

  /// No description provided for @compact.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get compact;

  /// No description provided for @themeMode.
  ///
  /// In en, this message translates to:
  /// **'Theme mode'**
  String get themeMode;

  /// No description provided for @themeColor.
  ///
  /// In en, this message translates to:
  /// **'Theme color'**
  String get themeColor;

  /// No description provided for @pureBlackMode.
  ///
  /// In en, this message translates to:
  /// **'Pure black mode'**
  String get pureBlackMode;

  /// No description provided for @pureBlack.
  ///
  /// In en, this message translates to:
  /// **'Pure black'**
  String get pureBlack;

  /// No description provided for @colorStyle.
  ///
  /// In en, this message translates to:
  /// **'Palette style'**
  String get colorStyle;

  /// No description provided for @vivid.
  ///
  /// In en, this message translates to:
  /// **'Vivid'**
  String get vivid;

  /// No description provided for @tinted.
  ///
  /// In en, this message translates to:
  /// **'Tinted'**
  String get tinted;

  /// No description provided for @soft.
  ///
  /// In en, this message translates to:
  /// **'Soft'**
  String get soft;

  /// No description provided for @monochrome.
  ///
  /// In en, this message translates to:
  /// **'Monochrome'**
  String get monochrome;

  /// No description provided for @navigationBarStyle.
  ///
  /// In en, this message translates to:
  /// **'Sidebar style'**
  String get navigationBarStyle;

  /// No description provided for @floating.
  ///
  /// In en, this message translates to:
  /// **'Floating'**
  String get floating;

  /// No description provided for @docked.
  ///
  /// In en, this message translates to:
  /// **'Docked'**
  String get docked;

  /// No description provided for @tabAnimation.
  ///
  /// In en, this message translates to:
  /// **'Page transition'**
  String get tabAnimation;

  /// No description provided for @slide.
  ///
  /// In en, this message translates to:
  /// **'Slide'**
  String get slide;

  /// No description provided for @fade.
  ///
  /// In en, this message translates to:
  /// **'Fade'**
  String get fade;

  /// No description provided for @liquidGlass.
  ///
  /// In en, this message translates to:
  /// **'Liquid glass'**
  String get liquidGlass;

  /// No description provided for @none.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get none;

  /// No description provided for @ultra.
  ///
  /// In en, this message translates to:
  /// **'Ultra'**
  String get ultra;

  /// No description provided for @sidebar.
  ///
  /// In en, this message translates to:
  /// **'Sidebar'**
  String get sidebar;

  /// No description provided for @backgroundBlur.
  ///
  /// In en, this message translates to:
  /// **'Background blur'**
  String get backgroundBlur;

  /// No description provided for @sidebarBlurDesc.
  ///
  /// In en, this message translates to:
  /// **'Blur the desktop behind a floating sidebar.'**
  String get sidebarBlurDesc;

  /// No description provided for @fontFamily.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get fontFamily;

  /// No description provided for @defaultText.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get defaultText;

  /// No description provided for @textScale.
  ///
  /// In en, this message translates to:
  /// **'Text scale'**
  String get textScale;

  /// No description provided for @followSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow system'**
  String get followSystem;

  /// No description provided for @custom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get custom;

  /// No description provided for @textScalePreview.
  ///
  /// In en, this message translates to:
  /// **'Text in the app will use this size.'**
  String get textScalePreview;

  /// No description provided for @customColor.
  ///
  /// In en, this message translates to:
  /// **'Custom color'**
  String get customColor;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @resetTip.
  ///
  /// In en, this message translates to:
  /// **'Restore the default FlClash-style appearance?'**
  String get resetTip;

  /// No description provided for @backgroundStyle.
  ///
  /// In en, this message translates to:
  /// **'Background style'**
  String get backgroundStyle;

  /// No description provided for @grid.
  ///
  /// In en, this message translates to:
  /// **'Grid'**
  String get grid;

  /// No description provided for @spectrum.
  ///
  /// In en, this message translates to:
  /// **'Spectrum'**
  String get spectrum;

  /// No description provided for @sliders.
  ///
  /// In en, this message translates to:
  /// **'Sliders'**
  String get sliders;

  /// No description provided for @hue.
  ///
  /// In en, this message translates to:
  /// **'Hue'**
  String get hue;

  /// No description provided for @saturation.
  ///
  /// In en, this message translates to:
  /// **'Saturation'**
  String get saturation;

  /// No description provided for @brightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get brightness;

  /// No description provided for @hex.
  ///
  /// In en, this message translates to:
  /// **'Hex'**
  String get hex;

  /// No description provided for @color.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get color;

  /// No description provided for @opacity.
  ///
  /// In en, this message translates to:
  /// **'Opacity'**
  String get opacity;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @installedFonts.
  ///
  /// In en, this message translates to:
  /// **'Installed fonts'**
  String get installedFonts;

  /// No description provided for @deleteColorTip.
  ///
  /// In en, this message translates to:
  /// **'Delete this custom color?'**
  String get deleteColorTip;

  /// No description provided for @generalGroup.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get generalGroup;

  /// No description provided for @general.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get general;

  /// No description provided for @other.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get other;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @auto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get auto;

  /// No description provided for @tip.
  ///
  /// In en, this message translates to:
  /// **'Tip'**
  String get tip;

  /// No description provided for @basicInfo.
  ///
  /// In en, this message translates to:
  /// **'Basic information'**
  String get basicInfo;

  /// No description provided for @cloudConnection.
  ///
  /// In en, this message translates to:
  /// **'Connection'**
  String get cloudConnection;

  /// No description provided for @credentials.
  ///
  /// In en, this message translates to:
  /// **'Credentials'**
  String get credentials;

  /// No description provided for @advanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get advanced;

  /// No description provided for @url.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get url;

  /// No description provided for @endpoint.
  ///
  /// In en, this message translates to:
  /// **'Endpoint'**
  String get endpoint;

  /// No description provided for @region.
  ///
  /// In en, this message translates to:
  /// **'Region'**
  String get region;

  /// No description provided for @bucket.
  ///
  /// In en, this message translates to:
  /// **'Bucket'**
  String get bucket;

  /// No description provided for @accountId.
  ///
  /// In en, this message translates to:
  /// **'Account ID'**
  String get accountId;

  /// No description provided for @accessKeyId.
  ///
  /// In en, this message translates to:
  /// **'Access key ID'**
  String get accessKeyId;

  /// No description provided for @secretAccessKey.
  ///
  /// In en, this message translates to:
  /// **'Secret access key'**
  String get secretAccessKey;

  /// No description provided for @keyPrefix.
  ///
  /// In en, this message translates to:
  /// **'Key prefix'**
  String get keyPrefix;

  /// No description provided for @extraHeaders.
  ///
  /// In en, this message translates to:
  /// **'Extra headers'**
  String get extraHeaders;

  /// No description provided for @timeoutSeconds.
  ///
  /// In en, this message translates to:
  /// **'Timeout (seconds)'**
  String get timeoutSeconds;

  /// No description provided for @optional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get optional;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @sourceDefinitionNotFound.
  ///
  /// In en, this message translates to:
  /// **'Source definition not found: {sourceId}'**
  String sourceDefinitionNotFound(Object sourceId);

  /// No description provided for @kernelOverview.
  ///
  /// In en, this message translates to:
  /// **'Kernel overview'**
  String get kernelOverview;

  /// No description provided for @kernelStateHealthy.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get kernelStateHealthy;

  /// No description provided for @kernelStateDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get kernelStateDisabled;

  /// No description provided for @kernelStateMissingEntry.
  ///
  /// In en, this message translates to:
  /// **'Injection entry missing'**
  String get kernelStateMissingEntry;

  /// No description provided for @kernelStateConflict.
  ///
  /// In en, this message translates to:
  /// **'Injection entry conflict'**
  String get kernelStateConflict;

  /// No description provided for @kernelStateNotInstalled.
  ///
  /// In en, this message translates to:
  /// **'Not installed'**
  String get kernelStateNotInstalled;

  /// No description provided for @kernelVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get kernelVersion;

  /// No description provided for @kernelUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Version {version} is available'**
  String kernelUpdateAvailable(Object version);

  /// No description provided for @kernelUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get kernelUpToDate;

  /// No description provided for @checkKernelUpdate.
  ///
  /// In en, this message translates to:
  /// **'Check for kernel updates'**
  String get checkKernelUpdate;

  /// No description provided for @installOrUpdateKernel.
  ///
  /// In en, this message translates to:
  /// **'Install, update or repair kernel'**
  String get installOrUpdateKernel;

  /// No description provided for @installAndRuntime.
  ///
  /// In en, this message translates to:
  /// **'Install and runtime'**
  String get installAndRuntime;

  /// No description provided for @repositorySubscription.
  ///
  /// In en, this message translates to:
  /// **'Repository subscription'**
  String get repositorySubscription;

  /// No description provided for @localKernelPackage.
  ///
  /// In en, this message translates to:
  /// **'Local kernel package'**
  String get localKernelPackage;

  /// No description provided for @kernelRepository.
  ///
  /// In en, this message translates to:
  /// **'Kernel repository'**
  String get kernelRepository;

  /// No description provided for @kernelRepositoryHint.
  ///
  /// In en, this message translates to:
  /// **'GitHub owner/repository or a GitHub / Gitee repository URL'**
  String get kernelRepositoryHint;

  /// No description provided for @appUpdateSource.
  ///
  /// In en, this message translates to:
  /// **'Application update source'**
  String get appUpdateSource;

  /// No description provided for @giteeSource.
  ///
  /// In en, this message translates to:
  /// **'Gitee'**
  String get giteeSource;

  /// No description provided for @githubSource.
  ///
  /// In en, this message translates to:
  /// **'GitHub'**
  String get githubSource;

  /// No description provided for @repositoryPackage.
  ///
  /// In en, this message translates to:
  /// **'Repository'**
  String get repositoryPackage;

  /// No description provided for @repositoryShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Repository shortcuts'**
  String get repositoryShortcuts;

  /// No description provided for @repositoryShortcutsDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose a shortcut to fill the field above, then save to switch the kernel source.'**
  String get repositoryShortcutsDescription;

  /// No description provided for @repositorySelfMaintained.
  ///
  /// In en, this message translates to:
  /// **'FlSteamLua maintained · Gitee'**
  String get repositorySelfMaintained;

  /// No description provided for @repositoryCommunityActive.
  ///
  /// In en, this message translates to:
  /// **'Actively maintained community fork'**
  String get repositoryCommunityActive;

  /// No description provided for @repositoryOfficialArchived.
  ///
  /// In en, this message translates to:
  /// **'Official repository · No longer maintained'**
  String get repositoryOfficialArchived;

  /// No description provided for @fillRepository.
  ///
  /// In en, this message translates to:
  /// **'Fill'**
  String get fillRepository;

  /// No description provided for @repositoryMainline.
  ///
  /// In en, this message translates to:
  /// **'Mainline repository'**
  String get repositoryMainline;

  /// No description provided for @repositoryFork.
  ///
  /// In en, this message translates to:
  /// **'Fork'**
  String get repositoryFork;

  /// No description provided for @repositoryArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived repository'**
  String get repositoryArchived;

  /// No description provided for @defaultBranch.
  ///
  /// In en, this message translates to:
  /// **'Default branch'**
  String get defaultBranch;

  /// No description provided for @lastPush.
  ///
  /// In en, this message translates to:
  /// **'Last push'**
  String get lastPush;

  /// No description provided for @kernelLocalNoUpdates.
  ///
  /// In en, this message translates to:
  /// **'Local kernel packages do not check for updates'**
  String get kernelLocalNoUpdates;

  /// No description provided for @releaseAnnouncement.
  ///
  /// In en, this message translates to:
  /// **'Release notes'**
  String get releaseAnnouncement;

  /// No description provided for @manifestSettings.
  ///
  /// In en, this message translates to:
  /// **'Manifest request codes'**
  String get manifestSettings;

  /// No description provided for @manifestProvider.
  ///
  /// In en, this message translates to:
  /// **'Manifest provider'**
  String get manifestProvider;

  /// No description provided for @manifestModeBuiltIn.
  ///
  /// In en, this message translates to:
  /// **'Built-in provider'**
  String get manifestModeBuiltIn;

  /// No description provided for @manifestModeCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom server (through this app)'**
  String get manifestModeCustom;

  /// No description provided for @manifestModeLocalProxy.
  ///
  /// In en, this message translates to:
  /// **'Local proxy'**
  String get manifestModeLocalProxy;

  /// No description provided for @manifestUrlTemplate.
  ///
  /// In en, this message translates to:
  /// **'Manifest URL template'**
  String get manifestUrlTemplate;

  /// No description provided for @manifestHeader.
  ///
  /// In en, this message translates to:
  /// **'Request header'**
  String get manifestHeader;

  /// No description provided for @manifestFormat.
  ///
  /// In en, this message translates to:
  /// **'Response format'**
  String get manifestFormat;

  /// No description provided for @manifestFailover.
  ///
  /// In en, this message translates to:
  /// **'Fail over between providers'**
  String get manifestFailover;

  /// No description provided for @manifestRequestCodes.
  ///
  /// In en, this message translates to:
  /// **'Manifest request codes'**
  String get manifestRequestCodes;

  /// No description provided for @noManifestCodeSources.
  ///
  /// In en, this message translates to:
  /// **'No enabled content source can provide manifest request codes'**
  String get noManifestCodeSources;

  /// No description provided for @selectAtLeastOneManifestCodeSource.
  ///
  /// In en, this message translates to:
  /// **'Select at least one manifest request-code source'**
  String get selectAtLeastOneManifestCodeSource;

  /// No description provided for @manifestLocalProxyDescription.
  ///
  /// In en, this message translates to:
  /// **'Resolve the current depot/GID through the selected scripts while this app stays running. The core may still use a built-in source if scripts fail.'**
  String get manifestLocalProxyDescription;

  /// No description provided for @manifestCustomHint.
  ///
  /// In en, this message translates to:
  /// **'Include a gid or manifestId placeholder; appId and depotId are optional. Keep this app running; the core can fall back to a built-in source.'**
  String get manifestCustomHint;

  /// No description provided for @steamClientDataChannel.
  ///
  /// In en, this message translates to:
  /// **'Steam compatibility'**
  String get steamClientDataChannel;

  /// No description provided for @steamCompatibilityDataSource.
  ///
  /// In en, this message translates to:
  /// **'Data source'**
  String get steamCompatibilityDataSource;

  /// No description provided for @steamCompatibilityActions.
  ///
  /// In en, this message translates to:
  /// **'Compatibility data'**
  String get steamCompatibilityActions;

  /// No description provided for @steamCompatibilityDetectVersion.
  ///
  /// In en, this message translates to:
  /// **'Detect Steam version'**
  String get steamCompatibilityDetectVersion;

  /// No description provided for @steamCompatibilityDownloadDescription.
  ///
  /// In en, this message translates to:
  /// **'Download configuration for the current Steam version from the saved data source.'**
  String get steamCompatibilityDownloadDescription;

  /// No description provided for @channelRepository.
  ///
  /// In en, this message translates to:
  /// **'Data repository'**
  String get channelRepository;

  /// No description provided for @channelName.
  ///
  /// In en, this message translates to:
  /// **'Git branch'**
  String get channelName;

  /// No description provided for @channelFormat.
  ///
  /// In en, this message translates to:
  /// **'Repository format'**
  String get channelFormat;

  /// No description provided for @channelFormatBranch.
  ///
  /// In en, this message translates to:
  /// **'Separate pattern / ipc branches'**
  String get channelFormatBranch;

  /// No description provided for @channelFormatDirectory.
  ///
  /// In en, this message translates to:
  /// **'Pattern / ipc directories in one branch'**
  String get channelFormatDirectory;

  /// No description provided for @defaultRepository.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get defaultRepository;

  /// No description provided for @customRepository.
  ///
  /// In en, this message translates to:
  /// **'Custom repository'**
  String get customRepository;

  /// No description provided for @localTemporaryBuild.
  ///
  /// In en, this message translates to:
  /// **'Generate compatibility data locally'**
  String get localTemporaryBuild;

  /// No description provided for @localTemporaryBuildDescription.
  ///
  /// In en, this message translates to:
  /// **'When online data is unavailable, scan local Steam files to generate compatibility configuration. Unknown versions may not match completely.'**
  String get localTemporaryBuildDescription;

  /// No description provided for @localBuildTitle.
  ///
  /// In en, this message translates to:
  /// **'Generate compatibility data locally'**
  String get localBuildTitle;

  /// No description provided for @localBuildIdleDescription.
  ///
  /// In en, this message translates to:
  /// **'Read local Steam files and generate compatibility data for the current version.'**
  String get localBuildIdleDescription;

  /// No description provided for @localBuildSteamDlls.
  ///
  /// In en, this message translates to:
  /// **'Steam DLLs'**
  String get localBuildSteamDlls;

  /// No description provided for @localBuildDllLocated.
  ///
  /// In en, this message translates to:
  /// **'{name} · {size} · {path}'**
  String localBuildDllLocated(String name, String size, String path);

  /// No description provided for @localBuildHashComputed.
  ///
  /// In en, this message translates to:
  /// **'{name} SHA256 · {sha}'**
  String localBuildHashComputed(String name, String sha);

  /// No description provided for @localBuildPatternScan.
  ///
  /// In en, this message translates to:
  /// **'Resolving {component} hooks'**
  String localBuildPatternScan(String component);

  /// No description provided for @localBuildHookResolved.
  ///
  /// In en, this message translates to:
  /// **'{name} → {rva} · {bytes} byte signature'**
  String localBuildHookResolved(String name, String rva, String bytes);

  /// No description provided for @localBuildHookMissing.
  ///
  /// In en, this message translates to:
  /// **'{name} · no unique match'**
  String localBuildHookMissing(String name);

  /// No description provided for @localBuildComponentWritten.
  ///
  /// In en, this message translates to:
  /// **'{component} · {resolved}/{total} written'**
  String localBuildComponentWritten(
    String component,
    String resolved,
    String total,
  );

  /// No description provided for @localBuildComponentRejected.
  ///
  /// In en, this message translates to:
  /// **'{component} · {resolved}/{total}; existing file was not overwritten'**
  String localBuildComponentRejected(
    String component,
    String resolved,
    String total,
  );

  /// No description provided for @localBuildIpcWrapper.
  ///
  /// In en, this message translates to:
  /// **'{name} · wrapper {rva}'**
  String localBuildIpcWrapper(String name, String rva);

  /// No description provided for @localBuildIpcVtable.
  ///
  /// In en, this message translates to:
  /// **'{name} · vtable {rva}'**
  String localBuildIpcVtable(String name, String rva);

  /// No description provided for @localBuildCompleted.
  ///
  /// In en, this message translates to:
  /// **'{written}/{total} files written'**
  String localBuildCompleted(String written, String total);

  /// No description provided for @localBuildStart.
  ///
  /// In en, this message translates to:
  /// **'Start generating'**
  String get localBuildStart;

  /// No description provided for @localBuildRestart.
  ///
  /// In en, this message translates to:
  /// **'Generate again'**
  String get localBuildRestart;

  /// No description provided for @localBuildLog.
  ///
  /// In en, this message translates to:
  /// **'Build log'**
  String get localBuildLog;

  /// No description provided for @localBuildCloseSteam.
  ///
  /// In en, this message translates to:
  /// **'Close Steam before starting the local build.'**
  String get localBuildCloseSteam;

  /// No description provided for @kernelEntryDwmapiDescription.
  ///
  /// In en, this message translates to:
  /// **'Best compatibility and the recommended daily entry'**
  String get kernelEntryDwmapiDescription;

  /// No description provided for @kernelEntryVersionDescription.
  ///
  /// In en, this message translates to:
  /// **'Useful when a first-load isolation entry is required'**
  String get kernelEntryVersionDescription;

  /// No description provided for @kernelActions.
  ///
  /// In en, this message translates to:
  /// **'Kernel actions'**
  String get kernelActions;

  /// No description provided for @kernelResidualScan.
  ///
  /// In en, this message translates to:
  /// **'Scan kernel residuals'**
  String get kernelResidualScan;

  /// No description provided for @kernelResidualScanDescription.
  ///
  /// In en, this message translates to:
  /// **'Read-only scan of known kernel files and folders; clean only after confirmation'**
  String get kernelResidualScanDescription;

  /// No description provided for @kernelUpdateCheckOnStartup.
  ///
  /// In en, this message translates to:
  /// **'Check for kernel updates at startup'**
  String get kernelUpdateCheckOnStartup;

  /// No description provided for @kernelUpdateCheckOnStartupDescription.
  ///
  /// In en, this message translates to:
  /// **'Show when the installed kernel has a newer release in the selected repository'**
  String get kernelUpdateCheckOnStartupDescription;

  /// No description provided for @kernelLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest'**
  String get kernelLatest;

  /// No description provided for @kernelScanTitle.
  ///
  /// In en, this message translates to:
  /// **'Kernel residuals'**
  String get kernelScanTitle;

  /// No description provided for @kernelScanSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} items found, {cleanable} cleanable, {size}'**
  String kernelScanSummary(Object cleanable, Object count, Object size);

  /// No description provided for @kernelResidualOpenSteamTool.
  ///
  /// In en, this message translates to:
  /// **'OpenSteamTool'**
  String get kernelResidualOpenSteamTool;

  /// No description provided for @kernelResidualOpenSteamToolDescription.
  ///
  /// In en, this message translates to:
  /// **'OpenSteamTool core files, configuration, or cached data'**
  String get kernelResidualOpenSteamToolDescription;

  /// No description provided for @kernelResidualSteamTools.
  ///
  /// In en, this message translates to:
  /// **'SteamTools'**
  String get kernelResidualSteamTools;

  /// No description provided for @kernelResidualSteamToolsDescription.
  ///
  /// In en, this message translates to:
  /// **'SteamTools injection DLLs or plugin data'**
  String get kernelResidualSteamToolsDescription;

  /// No description provided for @kernelResidualTbBiao.
  ///
  /// In en, this message translates to:
  /// **'TB / BIAO'**
  String get kernelResidualTbBiao;

  /// No description provided for @kernelResidualTbBiaoDescription.
  ///
  /// In en, this message translates to:
  /// **'TB/BIAO or GreenLuma injection files'**
  String get kernelResidualTbBiaoDescription;

  /// No description provided for @kernelResidualSteamConfig.
  ///
  /// In en, this message translates to:
  /// **'Steam configuration'**
  String get kernelResidualSteamConfig;

  /// No description provided for @kernelResidualSteamConfigDescription.
  ///
  /// In en, this message translates to:
  /// **'Steam settings that may disable updates or change startup behavior'**
  String get kernelResidualSteamConfigDescription;

  /// No description provided for @kernelResidualInfo.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get kernelResidualInfo;

  /// No description provided for @kernelResidualWarning.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get kernelResidualWarning;

  /// No description provided for @kernelResidualHigh.
  ///
  /// In en, this message translates to:
  /// **'High risk'**
  String get kernelResidualHigh;

  /// No description provided for @kernelResidualCanClean.
  ///
  /// In en, this message translates to:
  /// **'Cleanable'**
  String get kernelResidualCanClean;

  /// No description provided for @kernelResidualReportOnly.
  ///
  /// In en, this message translates to:
  /// **'Report only'**
  String get kernelResidualReportOnly;

  /// No description provided for @kernelResidualDirectory.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get kernelResidualDirectory;

  /// No description provided for @kernelResidualFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get kernelResidualFile;

  /// No description provided for @kernelResidualBackupAndClean.
  ///
  /// In en, this message translates to:
  /// **'Back up and clean'**
  String get kernelResidualBackupAndClean;

  /// No description provided for @kernelResidualRescan.
  ///
  /// In en, this message translates to:
  /// **'Rescan'**
  String get kernelResidualRescan;

  /// No description provided for @kernelResidualNoResults.
  ///
  /// In en, this message translates to:
  /// **'No known kernel residuals were found'**
  String get kernelResidualNoResults;

  /// No description provided for @kernelResidualSelectCleanable.
  ///
  /// In en, this message translates to:
  /// **'Select cleanable items'**
  String get kernelResidualSelectCleanable;

  /// No description provided for @kernelResidualCleanupCompleted.
  ///
  /// In en, this message translates to:
  /// **'Backed up and removed {count} residual items'**
  String kernelResidualCleanupCompleted(Object count);

  /// No description provided for @kernelResidualCleanupPartial.
  ///
  /// In en, this message translates to:
  /// **'Removed {deleted}; {failed} failed'**
  String kernelResidualCleanupPartial(Object deleted, Object failed);

  /// No description provided for @kernelTomlPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Download compatibility data'**
  String get kernelTomlPreviewTitle;

  /// No description provided for @kernelBuildId.
  ///
  /// In en, this message translates to:
  /// **'Build ID'**
  String get kernelBuildId;

  /// No description provided for @kernelClientSha.
  ///
  /// In en, this message translates to:
  /// **'steamclient64 SHA256'**
  String get kernelClientSha;

  /// No description provided for @kernelUiSha.
  ///
  /// In en, this message translates to:
  /// **'steamui SHA256'**
  String get kernelUiSha;

  /// No description provided for @kernelTomlFiles.
  ///
  /// In en, this message translates to:
  /// **'Compatibility files to download'**
  String get kernelTomlFiles;

  /// No description provided for @kernelStartFetch.
  ///
  /// In en, this message translates to:
  /// **'Start download'**
  String get kernelStartFetch;

  /// No description provided for @kernelTomlResults.
  ///
  /// In en, this message translates to:
  /// **'Compatibility download results'**
  String get kernelTomlResults;

  /// No description provided for @kernelTomlReady.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get kernelTomlReady;

  /// No description provided for @kernelTomlNoUpstream.
  ///
  /// In en, this message translates to:
  /// **'Not published upstream'**
  String get kernelTomlNoUpstream;

  /// No description provided for @kernelTomlFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get kernelTomlFailed;

  /// No description provided for @kernelNoUpdate.
  ///
  /// In en, this message translates to:
  /// **'No update is available'**
  String get kernelNoUpdate;

  /// No description provided for @injectionEntry.
  ///
  /// In en, this message translates to:
  /// **'Injection entry'**
  String get injectionEntry;

  /// No description provided for @primaryInjectionEntry.
  ///
  /// In en, this message translates to:
  /// **'Primary injection entry'**
  String get primaryInjectionEntry;

  /// No description provided for @backupInjectionEntry.
  ///
  /// In en, this message translates to:
  /// **'xinput1_4.dll backup entry'**
  String get backupInjectionEntry;

  /// No description provided for @selectAnOutputFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose an output folder.'**
  String get selectAnOutputFolder;

  /// No description provided for @chooseFilesToConvert.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one file to convert.'**
  String get chooseFilesToConvert;

  /// No description provided for @noSupportedFilesFound.
  ///
  /// In en, this message translates to:
  /// **'No supported Lua, VDF or ACF files were found.'**
  String get noSupportedFilesFound;

  /// No description provided for @convertedFileCount.
  ///
  /// In en, this message translates to:
  /// **'Converted {count} files.'**
  String convertedFileCount(String count);

  /// No description provided for @conversionOptions.
  ///
  /// In en, this message translates to:
  /// **'Conversion options'**
  String get conversionOptions;

  /// No description provided for @fileCount.
  ///
  /// In en, this message translates to:
  /// **'{count} files selected'**
  String fileCount(String count);

  /// No description provided for @noFilesSelected.
  ///
  /// In en, this message translates to:
  /// **'No files selected'**
  String get noFilesSelected;

  /// No description provided for @chooseLuaVdfOrAcfFiles.
  ///
  /// In en, this message translates to:
  /// **'Choose Lua, VDF or ACF files. Existing output files are never overwritten.'**
  String get chooseLuaVdfOrAcfFiles;

  /// No description provided for @chooseFiles.
  ///
  /// In en, this message translates to:
  /// **'Choose files'**
  String get chooseFiles;

  /// No description provided for @notSelected.
  ///
  /// In en, this message translates to:
  /// **'Not selected'**
  String get notSelected;

  /// No description provided for @monitorRunning.
  ///
  /// In en, this message translates to:
  /// **'Monitoring Steam content requests'**
  String get monitorRunning;

  /// No description provided for @monitorStopped.
  ///
  /// In en, this message translates to:
  /// **'Manifest monitor is stopped'**
  String get monitorStopped;

  /// No description provided for @activityLog.
  ///
  /// In en, this message translates to:
  /// **'Activity log'**
  String get activityLog;

  /// No description provided for @enterValidDlcAppIds.
  ///
  /// In en, this message translates to:
  /// **'Enter one or more valid DLC AppIDs.'**
  String get enterValidDlcAppIds;

  /// No description provided for @addedDlcCount.
  ///
  /// In en, this message translates to:
  /// **'Added {count} DLC entries.'**
  String addedDlcCount(String count);

  /// No description provided for @removeDlc.
  ///
  /// In en, this message translates to:
  /// **'Remove DLC entry'**
  String get removeDlc;

  /// No description provided for @removedDlcEntry.
  ///
  /// In en, this message translates to:
  /// **'Removed AppID {appId}.'**
  String removedDlcEntry(String appId);

  /// No description provided for @luaEntries.
  ///
  /// In en, this message translates to:
  /// **'Lua entries'**
  String get luaEntries;

  /// No description provided for @diagnosticsSummary.
  ///
  /// In en, this message translates to:
  /// **'{passed} of {total} checks passed'**
  String diagnosticsSummary(String passed, String total);

  /// No description provided for @missing.
  ///
  /// In en, this message translates to:
  /// **'Missing'**
  String get missing;

  /// No description provided for @noDiagnosticsFound.
  ///
  /// In en, this message translates to:
  /// **'No diagnostic checks are available.'**
  String get noDiagnosticsFound;

  /// No description provided for @diagnosticsFooter.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics only read the configured paths and do not modify Steam files.'**
  String get diagnosticsFooter;

  /// No description provided for @applicationFolders.
  ///
  /// In en, this message translates to:
  /// **'Application folders'**
  String get applicationFolders;

  /// No description provided for @applicationFoldersFooter.
  ///
  /// In en, this message translates to:
  /// **'Logs and backups stay inside the application data directory. Opening a folder does not modify its contents.'**
  String get applicationFoldersFooter;

  /// No description provided for @openLogsAndBackups.
  ///
  /// In en, this message translates to:
  /// **'Open log and backup folders'**
  String get openLogsAndBackups;

  /// No description provided for @luaDlcCurrentTitle.
  ///
  /// In en, this message translates to:
  /// **'Current Lua'**
  String get luaDlcCurrentTitle;

  /// No description provided for @luaDlcSteamCmdSource.
  ///
  /// In en, this message translates to:
  /// **'SteamCMD'**
  String get luaDlcSteamCmdSource;

  /// No description provided for @luaDlcSharedDepot.
  ///
  /// In en, this message translates to:
  /// **'Base-game content'**
  String get luaDlcSharedDepot;

  /// No description provided for @luaDlcUnusedSeparateDepots.
  ///
  /// In en, this message translates to:
  /// **'Unused separate depots: {ids}'**
  String luaDlcUnusedSeparateDepots(String ids);

  /// No description provided for @luaDlcSeparateDepotUnused.
  ///
  /// In en, this message translates to:
  /// **'Separate depot unused'**
  String get luaDlcSeparateDepotUnused;

  /// No description provided for @luaDlcDepotUnknown.
  ///
  /// In en, this message translates to:
  /// **'Depot not confirmed'**
  String get luaDlcDepotUnknown;

  /// No description provided for @luaDlcSeparateDepots.
  ///
  /// In en, this message translates to:
  /// **'Separate depots: {ids}'**
  String luaDlcSeparateDepots(String ids);

  /// No description provided for @luaDlcSeparateNeedsKeySource.
  ///
  /// In en, this message translates to:
  /// **'Separate depot: select a content source with matching keys'**
  String get luaDlcSeparateNeedsKeySource;

  /// No description provided for @luaDlcMissingDepotKeys.
  ///
  /// In en, this message translates to:
  /// **'Missing keys: {ids}'**
  String luaDlcMissingDepotKeys(String ids);

  /// No description provided for @luaDlcMissingKeyCount.
  ///
  /// In en, this message translates to:
  /// **'Missing keys: {count}'**
  String luaDlcMissingKeyCount(int count);

  /// No description provided for @contentImportDepotRecords.
  ///
  /// In en, this message translates to:
  /// **'Depot records'**
  String get contentImportDepotRecords;

  /// No description provided for @contentImportSteamCmdComparison.
  ///
  /// In en, this message translates to:
  /// **'SteamCMD DLC comparison'**
  String get contentImportSteamCmdComparison;

  /// No description provided for @contentImportSteamCmdMissingDlc.
  ///
  /// In en, this message translates to:
  /// **'Listed by SteamCMD, absent from Lua'**
  String get contentImportSteamCmdMissingDlc;

  /// No description provided for @contentImportSteamCmdDlcUnavailable.
  ///
  /// In en, this message translates to:
  /// **'SteamCMD metadata is unavailable; DLC and depot classification is incomplete'**
  String get contentImportSteamCmdDlcUnavailable;

  /// No description provided for @contentImportNoSteamCmdMissingDlc.
  ///
  /// In en, this message translates to:
  /// **'All SteamCMD-listed DLCs are present in Lua'**
  String get contentImportNoSteamCmdMissingDlc;

  /// No description provided for @luaDlcSourceLabel.
  ///
  /// In en, this message translates to:
  /// **'DLC source: {source}'**
  String luaDlcSourceLabel(String source);

  /// No description provided for @luaDlcNoFile.
  ///
  /// In en, this message translates to:
  /// **'This game does not have a Lua file in the library.'**
  String get luaDlcNoFile;

  /// No description provided for @luaDlcCurrentEmpty.
  ///
  /// In en, this message translates to:
  /// **'No DLC AppIDs are configured in this Lua file.'**
  String get luaDlcCurrentEmpty;

  /// No description provided for @luaDlcSourceEmpty.
  ///
  /// In en, this message translates to:
  /// **'The selected source has no DLC entries.'**
  String get luaDlcSourceEmpty;

  /// No description provided for @luaDlcSourceChanged.
  ///
  /// In en, this message translates to:
  /// **'The Lua file changed. Reload it before editing DLC.'**
  String get luaDlcSourceChanged;

  /// No description provided for @luaDlcHasKey.
  ///
  /// In en, this message translates to:
  /// **'Key included'**
  String get luaDlcHasKey;

  /// No description provided for @luaDlcAppIdOnly.
  ///
  /// In en, this message translates to:
  /// **'AppID only'**
  String get luaDlcAppIdOnly;

  /// No description provided for @luaDlcApplySourceAgain.
  ///
  /// In en, this message translates to:
  /// **'Already in Lua. Apply this source again'**
  String get luaDlcApplySourceAgain;

  /// No description provided for @luaDlcAddAll.
  ///
  /// In en, this message translates to:
  /// **'Add all'**
  String get luaDlcAddAll;

  /// No description provided for @luaDlcSupplementKeys.
  ///
  /// In en, this message translates to:
  /// **'Find DLC keys'**
  String get luaDlcSupplementKeys;

  /// No description provided for @luaDlcKeyLookupComplete.
  ///
  /// In en, this message translates to:
  /// **'Lookup complete. Available keys are matched to DLC.'**
  String get luaDlcKeyLookupComplete;

  /// No description provided for @luaDlcNoChanges.
  ///
  /// In en, this message translates to:
  /// **'There are no DLC changes to save.'**
  String get luaDlcNoChanges;

  /// No description provided for @luaDlcDraftUpdated.
  ///
  /// In en, this message translates to:
  /// **'DLC changes are pending. Select Save to write the Lua file.'**
  String get luaDlcDraftUpdated;

  /// No description provided for @luaDlcUnsavedTitle.
  ///
  /// In en, this message translates to:
  /// **'Save DLC changes?'**
  String get luaDlcUnsavedTitle;

  /// No description provided for @luaDlcSaveAndLeave.
  ///
  /// In en, this message translates to:
  /// **'Save and leave'**
  String get luaDlcSaveAndLeave;

  /// No description provided for @luaDlcSaveAndReload.
  ///
  /// In en, this message translates to:
  /// **'Save and reload'**
  String get luaDlcSaveAndReload;

  /// No description provided for @managePatchesAndLicenses.
  ///
  /// In en, this message translates to:
  /// **'Apply patches and manage license configuration.'**
  String get managePatchesAndLicenses;

  /// No description provided for @kernelDownloadsAndNetwork.
  ///
  /// In en, this message translates to:
  /// **'Kernel, downloads and network'**
  String get kernelDownloadsAndNetwork;

  /// No description provided for @conversionResults.
  ///
  /// In en, this message translates to:
  /// **'Conversion results'**
  String get conversionResults;

  /// No description provided for @versionLabel.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get versionLabel;

  /// No description provided for @platformLabel.
  ///
  /// In en, this message translates to:
  /// **'Platform'**
  String get platformLabel;

  /// No description provided for @updatedLabel.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get updatedLabel;

  /// No description provided for @fileSizeLabel.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get fileSizeLabel;

  /// No description provided for @sourceLabel.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get sourceLabel;

  /// No description provided for @destinationLabel.
  ///
  /// In en, this message translates to:
  /// **'Destination'**
  String get destinationLabel;

  /// No description provided for @actionsLabel.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get actionsLabel;

  /// No description provided for @lanTransfer.
  ///
  /// In en, this message translates to:
  /// **'LAN transfer'**
  String get lanTransfer;

  /// No description provided for @lanTransferDescription.
  ///
  /// In en, this message translates to:
  /// **'Transfer games and related files over LAN'**
  String get lanTransferDescription;

  /// No description provided for @allowLanTransfers.
  ///
  /// In en, this message translates to:
  /// **'Allow transfers to this device'**
  String get allowLanTransfers;

  /// No description provided for @allowLanTransfersDescription.
  ///
  /// In en, this message translates to:
  /// **'Run the encrypted receiver while FlSteamLua stays open or in the tray.'**
  String get allowLanTransfersDescription;

  /// No description provided for @lanTransferTask.
  ///
  /// In en, this message translates to:
  /// **'Transfer {game}'**
  String lanTransferTask(String game);

  /// No description provided for @lanNearbyDevices.
  ///
  /// In en, this message translates to:
  /// **'Nearby devices'**
  String get lanNearbyDevices;

  /// No description provided for @lanNearbyDevicesDescription.
  ///
  /// In en, this message translates to:
  /// **'Devices appear automatically on the same private network. Unknown devices still need approval before sending files.'**
  String get lanNearbyDevicesDescription;

  /// No description provided for @lanNoDevices.
  ///
  /// In en, this message translates to:
  /// **'No receiving device found'**
  String get lanNoDevices;

  /// No description provided for @lanNoDevicesDescription.
  ///
  /// In en, this message translates to:
  /// **'Enable receiving on the other PC, or add its IP address manually.'**
  String get lanNoDevicesDescription;

  /// No description provided for @lanAddDevice.
  ///
  /// In en, this message translates to:
  /// **'Add device'**
  String get lanAddDevice;

  /// No description provided for @lanDeviceAddress.
  ///
  /// In en, this message translates to:
  /// **'Device address'**
  String get lanDeviceAddress;

  /// No description provided for @lanDeviceAddressHint.
  ///
  /// In en, this message translates to:
  /// **'192.168.1.20'**
  String get lanDeviceAddressHint;

  /// No description provided for @lanConnectDevice.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get lanConnectDevice;

  /// No description provided for @lanManualDevice.
  ///
  /// In en, this message translates to:
  /// **'Manual address'**
  String get lanManualDevice;

  /// No description provided for @lanTrusted.
  ///
  /// In en, this message translates to:
  /// **'Trusted'**
  String get lanTrusted;

  /// No description provided for @lanUntrusted.
  ///
  /// In en, this message translates to:
  /// **'Needs approval'**
  String get lanUntrusted;

  /// No description provided for @lanSendGame.
  ///
  /// In en, this message translates to:
  /// **'Send game'**
  String get lanSendGame;

  /// No description provided for @lanChooseDevice.
  ///
  /// In en, this message translates to:
  /// **'Receiver'**
  String get lanChooseDevice;

  /// No description provided for @lanSendToLan.
  ///
  /// In en, this message translates to:
  /// **'Send over LAN'**
  String get lanSendToLan;

  /// No description provided for @lanReceiveTransfer.
  ///
  /// In en, this message translates to:
  /// **'Receive transfer'**
  String get lanReceiveTransfer;

  /// No description provided for @lanIncomingTransferTitle.
  ///
  /// In en, this message translates to:
  /// **'Receive {game}'**
  String lanIncomingTransferTitle(String game);

  /// No description provided for @lanTransferFromDevice.
  ///
  /// In en, this message translates to:
  /// **'From {device}'**
  String lanTransferFromDevice(String device);

  /// No description provided for @lanAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get lanAccept;

  /// No description provided for @lanReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get lanReject;

  /// No description provided for @lanRememberDevice.
  ///
  /// In en, this message translates to:
  /// **'Trust this device'**
  String get lanRememberDevice;

  /// No description provided for @lanAcceptAndRemember.
  ///
  /// In en, this message translates to:
  /// **'Accept and trust'**
  String get lanAcceptAndRemember;

  /// No description provided for @lanContentToTransfer.
  ///
  /// In en, this message translates to:
  /// **'Content to transfer'**
  String get lanContentToTransfer;

  /// No description provided for @lanOfficialFiles.
  ///
  /// In en, this message translates to:
  /// **'Official game files'**
  String get lanOfficialFiles;

  /// No description provided for @lanModifiedFiles.
  ///
  /// In en, this message translates to:
  /// **'Modified game files'**
  String get lanModifiedFiles;

  /// No description provided for @lanExtraFiles.
  ///
  /// In en, this message translates to:
  /// **'Additional files and mods'**
  String get lanExtraFiles;

  /// No description provided for @lanLuaAndManifests.
  ///
  /// In en, this message translates to:
  /// **'Lua and manifests'**
  String get lanLuaAndManifests;

  /// No description provided for @lanDepotManifests.
  ///
  /// In en, this message translates to:
  /// **'Depot manifests'**
  String get lanDepotManifests;

  /// No description provided for @lanExtrasWarning.
  ///
  /// In en, this message translates to:
  /// **'Additional files may include mods, patches or saves stored inside the game folder. Select only what the receiver needs.'**
  String get lanExtrasWarning;

  /// No description provided for @lanNoManifestWarning.
  ///
  /// In en, this message translates to:
  /// **'No local depot manifest was found. Official files cannot be identified automatically, so every game file requires manual selection.'**
  String get lanNoManifestWarning;

  /// No description provided for @lanNetworkSpeed.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get lanNetworkSpeed;

  /// No description provided for @lanDiskWriteSpeed.
  ///
  /// In en, this message translates to:
  /// **'Disk writes'**
  String get lanDiskWriteSpeed;

  /// No description provided for @lanDownloadProgress.
  ///
  /// In en, this message translates to:
  /// **'Downloading data'**
  String get lanDownloadProgress;

  /// No description provided for @lanUploadProgress.
  ///
  /// In en, this message translates to:
  /// **'Sending data'**
  String get lanUploadProgress;

  /// No description provided for @lanInstallProgress.
  ///
  /// In en, this message translates to:
  /// **'Writing files'**
  String get lanInstallProgress;

  /// No description provided for @lanNetworkTransferred.
  ///
  /// In en, this message translates to:
  /// **'Transferred over the network: {bytes}'**
  String lanNetworkTransferred(String bytes);

  /// No description provided for @lanPeakSpeed.
  ///
  /// In en, this message translates to:
  /// **'Peak'**
  String get lanPeakSpeed;

  /// No description provided for @lanProgress.
  ///
  /// In en, this message translates to:
  /// **'Transferring game data'**
  String get lanProgress;

  /// No description provided for @lanRemainingTime.
  ///
  /// In en, this message translates to:
  /// **'Time remaining'**
  String get lanRemainingTime;

  /// No description provided for @lanPause.
  ///
  /// In en, this message translates to:
  /// **'Pause transfer'**
  String get lanPause;

  /// No description provided for @lanPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get lanPaused;

  /// No description provided for @lanResume.
  ///
  /// In en, this message translates to:
  /// **'Resume transfer'**
  String get lanResume;

  /// No description provided for @lanRetryTransfer.
  ///
  /// In en, this message translates to:
  /// **'Retry transfer'**
  String get lanRetryTransfer;

  /// No description provided for @lanCancelTransfer.
  ///
  /// In en, this message translates to:
  /// **'Cancel transfer'**
  String get lanCancelTransfer;

  /// No description provided for @lanWaitingApproval.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the receiver to approve'**
  String get lanWaitingApproval;

  /// No description provided for @lanWaitingSteam.
  ///
  /// In en, this message translates to:
  /// **'Waiting for Steam to close before installation'**
  String get lanWaitingSteam;

  /// No description provided for @lanWaitingSteamNotice.
  ///
  /// In en, this message translates to:
  /// **'Files have been received and verified. Exit Steam on this PC, including its tray icon; installation will continue automatically. The sender has finished and can leave.'**
  String get lanWaitingSteamNotice;

  /// No description provided for @lanSendCompleted.
  ///
  /// In en, this message translates to:
  /// **'Sending completed'**
  String get lanSendCompleted;

  /// No description provided for @lanSendCompletedNotice.
  ///
  /// In en, this message translates to:
  /// **'The receiver has all files and has verified them. Installation continues independently on that PC. You can exit FlSteamLua.'**
  String get lanSendCompletedNotice;

  /// No description provided for @lanCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get lanCompleted;

  /// No description provided for @lanFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get lanFailed;

  /// No description provided for @lanActiveTransfer.
  ///
  /// In en, this message translates to:
  /// **'Active transfer'**
  String get lanActiveTransfer;

  /// No description provided for @lanRecentTransfers.
  ///
  /// In en, this message translates to:
  /// **'Recent transfers'**
  String get lanRecentTransfers;

  /// No description provided for @lanHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Completed transfers will appear here.'**
  String get lanHistoryEmpty;

  /// No description provided for @lanClearHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get lanClearHistory;

  /// No description provided for @lanRemoveHistoryRecord.
  ///
  /// In en, this message translates to:
  /// **'Remove this record'**
  String get lanRemoveHistoryRecord;

  /// No description provided for @lanDestinationLibrary.
  ///
  /// In en, this message translates to:
  /// **'Destination Steam library'**
  String get lanDestinationLibrary;

  /// No description provided for @lanSteamRestartNotice.
  ///
  /// In en, this message translates to:
  /// **'FlSteamLua sees the game immediately. Restart Steam after installation to refresh its installed-game list.'**
  String get lanSteamRestartNotice;

  /// No description provided for @lanForgetDevice.
  ///
  /// In en, this message translates to:
  /// **'Forget device'**
  String get lanForgetDevice;

  /// No description provided for @lanDeviceFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Device fingerprint'**
  String get lanDeviceFingerprint;

  /// No description provided for @lanReceiveDisabled.
  ///
  /// In en, this message translates to:
  /// **'Receiving is off'**
  String get lanReceiveDisabled;

  /// No description provided for @lanReceiveEnabled.
  ///
  /// In en, this message translates to:
  /// **'Ready to receive'**
  String get lanReceiveEnabled;

  /// No description provided for @lanTransferSettings.
  ///
  /// In en, this message translates to:
  /// **'This PC'**
  String get lanTransferSettings;

  /// No description provided for @lanConnectionSettings.
  ///
  /// In en, this message translates to:
  /// **'Transfer settings'**
  String get lanConnectionSettings;

  /// No description provided for @lanDeviceName.
  ///
  /// In en, this message translates to:
  /// **'Device name'**
  String get lanDeviceName;

  /// No description provided for @lanDeviceNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a device name.'**
  String get lanDeviceNameRequired;

  /// No description provided for @lanNetworkSettings.
  ///
  /// In en, this message translates to:
  /// **'Network settings'**
  String get lanNetworkSettings;

  /// No description provided for @lanListenPort.
  ///
  /// In en, this message translates to:
  /// **'Listen port (TCP)'**
  String get lanListenPort;

  /// No description provided for @lanDiscoveryPort.
  ///
  /// In en, this message translates to:
  /// **'Discovery port (UDP)'**
  String get lanDiscoveryPort;

  /// No description provided for @lanMulticastAddress.
  ///
  /// In en, this message translates to:
  /// **'Multicast address'**
  String get lanMulticastAddress;

  /// No description provided for @lanPortInvalid.
  ///
  /// In en, this message translates to:
  /// **'Ports must be whole numbers between 1 and 65535.'**
  String get lanPortInvalid;

  /// No description provided for @lanMulticastInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter an IPv4 multicast address from 224.0.0.0 to 239.255.255.255.'**
  String get lanMulticastInvalid;

  /// No description provided for @lanNetworkSettingsDescription.
  ///
  /// In en, this message translates to:
  /// **'Devices on the LAN need the same discovery port and multicast address. Finish all transfers before changing network settings.'**
  String get lanNetworkSettingsDescription;

  /// No description provided for @lanNetworkSettingsBusy.
  ///
  /// In en, this message translates to:
  /// **'Network settings cannot change while a transfer is unfinished. Complete or cancel these transfers first.'**
  String get lanNetworkSettingsBusy;

  /// No description provided for @lanTransferOptions.
  ///
  /// In en, this message translates to:
  /// **'Transfer options'**
  String get lanTransferOptions;

  /// No description provided for @lanParallelStreams.
  ///
  /// In en, this message translates to:
  /// **'Parallel transfers'**
  String get lanParallelStreams;

  /// No description provided for @lanParallelStreamsDescription.
  ///
  /// In en, this message translates to:
  /// **'More parallel transfers can improve throughput and may increase disk pressure. Changes apply to new tasks.'**
  String get lanParallelStreamsDescription;

  /// No description provided for @lanAutoAcceptTrusted.
  ///
  /// In en, this message translates to:
  /// **'Automatically accept trusted devices'**
  String get lanAutoAcceptTrusted;

  /// No description provided for @lanAutoAcceptTrustedDescription.
  ///
  /// In en, this message translates to:
  /// **'Automatically accept new transfers from remembered devices. Other devices still require confirmation. Changes apply to new tasks.'**
  String get lanAutoAcceptTrustedDescription;

  /// No description provided for @lanReportEnabled.
  ///
  /// In en, this message translates to:
  /// **'Output transfer reports'**
  String get lanReportEnabled;

  /// No description provided for @lanReportEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Immediately control additional transfer timings and performance probes. Stage and periodic reports appear only in task logs; no report files are created. Disabling stops extra diagnostic sampling immediately.'**
  String get lanReportEnabledDescription;

  /// No description provided for @lanNoLibrary.
  ///
  /// In en, this message translates to:
  /// **'No writable Steam library was found.'**
  String get lanNoLibrary;

  /// No description provided for @lanDiskUsage.
  ///
  /// In en, this message translates to:
  /// **'Disk activity'**
  String get lanDiskUsage;

  /// No description provided for @lanGameFiles.
  ///
  /// In en, this message translates to:
  /// **'Game files'**
  String get lanGameFiles;

  /// No description provided for @lanPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing files'**
  String get lanPreparing;

  /// No description provided for @lanCalculatingFileDifferences.
  ///
  /// In en, this message translates to:
  /// **'Calculating file differences: {file}'**
  String lanCalculatingFileDifferences(Object file);

  /// No description provided for @lanPatchedCandidateHint.
  ///
  /// In en, this message translates to:
  /// **'Preparation only marks obvious size differences; actual hashes are calculated when transfer starts.'**
  String get lanPatchedCandidateHint;

  /// No description provided for @lanFileSizeDiffers.
  ///
  /// In en, this message translates to:
  /// **'File size differs'**
  String get lanFileSizeDiffers;

  /// No description provided for @lanContentDiffers.
  ///
  /// In en, this message translates to:
  /// **'Content may differ'**
  String get lanContentDiffers;

  /// No description provided for @lanPatchedFiles.
  ///
  /// In en, this message translates to:
  /// **'Patched game files'**
  String get lanPatchedFiles;

  /// No description provided for @lanVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying files'**
  String get lanVerifying;

  /// No description provided for @lanCommitting.
  ///
  /// In en, this message translates to:
  /// **'Installing game'**
  String get lanCommitting;

  /// No description provided for @lanCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get lanCancelled;

  /// No description provided for @lanSelectDestinationDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose a registered Steam library with enough free space.'**
  String get lanSelectDestinationDescription;

  /// No description provided for @lanNoSelectedFiles.
  ///
  /// In en, this message translates to:
  /// **'No files selected'**
  String get lanNoSelectedFiles;

  /// No description provided for @lanRefreshDevices.
  ///
  /// In en, this message translates to:
  /// **'Refresh devices'**
  String get lanRefreshDevices;

  /// No description provided for @lanChunkProgress.
  ///
  /// In en, this message translates to:
  /// **'Chunk progress'**
  String get lanChunkProgress;

  /// No description provided for @lanCachedChunks.
  ///
  /// In en, this message translates to:
  /// **'Cached chunks'**
  String get lanCachedChunks;

  /// No description provided for @lanChunkCache.
  ///
  /// In en, this message translates to:
  /// **'Transfer staging'**
  String get lanChunkCache;

  /// No description provided for @lanChunkCacheDescription.
  ///
  /// In en, this message translates to:
  /// **'Unfinished game data kept for resuming transfers.'**
  String get lanChunkCacheDescription;

  /// No description provided for @lanClearChunkCache.
  ///
  /// In en, this message translates to:
  /// **'Clear transfer staging'**
  String get lanClearChunkCache;

  /// No description provided for @lanClearChunkCacheConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Clear unfinished transfer data? Resuming these transfers will require retransmission.'**
  String get lanClearChunkCacheConfirmation;

  /// No description provided for @lanChunkCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Transfer staging cleared.'**
  String get lanChunkCacheCleared;

  /// No description provided for @lanManualAddressInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid IPv4 address or host name.'**
  String get lanManualAddressInvalid;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @screenshots.
  ///
  /// In en, this message translates to:
  /// **'Screenshots'**
  String get screenshots;

  /// No description provided for @previewImage.
  ///
  /// In en, this message translates to:
  /// **'Preview image'**
  String get previewImage;

  /// No description provided for @previousImage.
  ///
  /// In en, this message translates to:
  /// **'Previous image'**
  String get previousImage;

  /// No description provided for @nextImage.
  ///
  /// In en, this message translates to:
  /// **'Next image'**
  String get nextImage;

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @contentPreview.
  ///
  /// In en, this message translates to:
  /// **'Content preview'**
  String get contentPreview;

  /// No description provided for @updateChangelog.
  ///
  /// In en, this message translates to:
  /// **'Changelog'**
  String get updateChangelog;

  /// No description provided for @versionPinned.
  ///
  /// In en, this message translates to:
  /// **'Version pinned'**
  String get versionPinned;

  /// No description provided for @clearDownloadedManifests.
  ///
  /// In en, this message translates to:
  /// **'Clear Steam manifest cache'**
  String get clearDownloadedManifests;

  /// No description provided for @clearDownloadedManifestsDescription.
  ///
  /// In en, this message translates to:
  /// **'Clear every manifest file for \"{game}\" from all Steam depotcache locations? Lua files are not changed.'**
  String clearDownloadedManifestsDescription(String game);

  /// No description provided for @downloadedManifestsCleared.
  ///
  /// In en, this message translates to:
  /// **'Cleared {count} Steam manifest file(s).'**
  String downloadedManifestsCleared(String count);

  /// No description provided for @noDownloadedManifests.
  ///
  /// In en, this message translates to:
  /// **'No manifest files were found for this game in Steam depotcache.'**
  String get noDownloadedManifests;

  /// No description provided for @luaDirectories.
  ///
  /// In en, this message translates to:
  /// **'Lua directories'**
  String get luaDirectories;

  /// No description provided for @addLuaDirectory.
  ///
  /// In en, this message translates to:
  /// **'Add Lua directory'**
  String get addLuaDirectory;

  /// No description provided for @luaDirectoryAlreadyAdded.
  ///
  /// In en, this message translates to:
  /// **'This directory is already listed.'**
  String get luaDirectoryAlreadyAdded;

  /// No description provided for @defaultLuaWriteDirectory.
  ///
  /// In en, this message translates to:
  /// **'Default write directory'**
  String get defaultLuaWriteDirectory;

  /// No description provided for @luaDirectoriesSaved.
  ///
  /// In en, this message translates to:
  /// **'Lua directories saved to the core configuration and library refreshed.'**
  String get luaDirectoriesSaved;

  /// No description provided for @coreLuaDirectory.
  ///
  /// In en, this message translates to:
  /// **'Fixed directory'**
  String get coreLuaDirectory;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @configurationEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled in configuration'**
  String get configurationEnabled;

  /// No description provided for @cloudPluginCache.
  ///
  /// In en, this message translates to:
  /// **'Plugin relay cache'**
  String get cloudPluginCache;

  /// No description provided for @cloudFolderRepository.
  ///
  /// In en, this message translates to:
  /// **'Folder repository'**
  String get cloudFolderRepository;

  /// No description provided for @cloudRepositoryGroup.
  ///
  /// In en, this message translates to:
  /// **'Repositories'**
  String get cloudRepositoryGroup;

  /// No description provided for @cloudLastSaved.
  ///
  /// In en, this message translates to:
  /// **'Last saved'**
  String get cloudLastSaved;

  /// No description provided for @cloudConfigurationSavedRestart.
  ///
  /// In en, this message translates to:
  /// **'Configuration saved. It will take effect the next time Steam starts.'**
  String get cloudConfigurationSavedRestart;

  /// No description provided for @cloudConfigurationRestartDescription.
  ///
  /// In en, this message translates to:
  /// **'Steam loads this configuration at startup.'**
  String get cloudConfigurationRestartDescription;

  /// No description provided for @cloudMetadataSync.
  ///
  /// In en, this message translates to:
  /// **'Achievement and playtime sync'**
  String get cloudMetadataSync;

  /// No description provided for @cloudSyncAchievements.
  ///
  /// In en, this message translates to:
  /// **'Sync achievements and statistics'**
  String get cloudSyncAchievements;

  /// No description provided for @cloudAchievementSyncMode.
  ///
  /// In en, this message translates to:
  /// **'Achievement upload format'**
  String get cloudAchievementSyncMode;

  /// No description provided for @cloudAchievementSyncJson.
  ///
  /// In en, this message translates to:
  /// **'JSON (default)'**
  String get cloudAchievementSyncJson;

  /// No description provided for @cloudAchievementSyncBinary.
  ///
  /// In en, this message translates to:
  /// **'Binary (stats.bin)'**
  String get cloudAchievementSyncBinary;

  /// No description provided for @cloudAchievementSyncJsonDescription.
  ///
  /// In en, this message translates to:
  /// **'JSON stores achievements and statistics in an account summary. It does not include complete achievement definitions.'**
  String get cloudAchievementSyncJsonDescription;

  /// No description provided for @cloudAchievementSyncBinaryDescription.
  ///
  /// In en, this message translates to:
  /// **'Binary stores each game\'s achievements and statistics with its existing definitions in stats.bin. It cannot supply definitions missing on the source computer.'**
  String get cloudAchievementSyncBinaryDescription;

  /// No description provided for @cloudAchievementSyncModeDescription.
  ///
  /// In en, this message translates to:
  /// **'Applies to future uploads after restarting Steam. Downloads follow each game\'s recorded cloud format. Both formats merge unlocked achievements; playtime stays in the account JSON and merges by device. Games not uploaded again remain unchanged. A successful binary upload replaces that game\'s JSON achievement records.'**
  String get cloudAchievementSyncModeDescription;

  /// No description provided for @cloudAchievementSyncModeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid achievement sync format. Expected json or binary.'**
  String get cloudAchievementSyncModeInvalid;

  /// No description provided for @cloudSyncPlaytime.
  ///
  /// In en, this message translates to:
  /// **'Sync playtime'**
  String get cloudSyncPlaytime;

  /// No description provided for @cloudRepositoryDescription.
  ///
  /// In en, this message translates to:
  /// **'Manage CloudRedirect repositories and caches here. Exports preserve hashed objects and metadata; the plugin inside Steam restores saves through synchronization.'**
  String get cloudRepositoryDescription;

  /// No description provided for @manifestConfigurationSaved.
  ///
  /// In en, this message translates to:
  /// **'Request-code configuration saved. Restart Steam to apply script changes; custom and local proxy modes require this app to stay running.'**
  String get manifestConfigurationSaved;

  /// No description provided for @kernelChannelDescription.
  ///
  /// In en, this message translates to:
  /// **'After saving, both automatic core retrieval and manual downloads use this data source. Existing cached files remain in use.'**
  String get kernelChannelDescription;

  /// No description provided for @onlineFixRealAppIdDescription.
  ///
  /// In en, this message translates to:
  /// **'On the maintained fork, try keeping the real AppID for black-screen or loading issues. Games requiring the Spacewar AppID should use the option above.'**
  String get onlineFixRealAppIdDescription;

  /// No description provided for @luaPresenceDescription.
  ///
  /// In en, this message translates to:
  /// **'Controls friend presence for Lua games, without changing Steam-wide privacy. Requires a fork with presence support; the discontinued mainline does not support it.'**
  String get luaPresenceDescription;

  /// No description provided for @customLuaDirectories.
  ///
  /// In en, this message translates to:
  /// **'Custom directories'**
  String get customLuaDirectories;

  /// No description provided for @noCustomLuaDirectories.
  ///
  /// In en, this message translates to:
  /// **'No custom directories'**
  String get noCustomLuaDirectories;

  /// No description provided for @luaDirectoriesSort.
  ///
  /// In en, this message translates to:
  /// **'Directory order'**
  String get luaDirectoriesSort;

  /// No description provided for @currentSteamLoginAccount.
  ///
  /// In en, this message translates to:
  /// **'Current Steam account'**
  String get currentSteamLoginAccount;

  /// No description provided for @ticketOwnerAccount.
  ///
  /// In en, this message translates to:
  /// **'Ticket owner'**
  String get ticketOwnerAccount;

  /// No description provided for @cachedAuthorizationIdentity.
  ///
  /// In en, this message translates to:
  /// **'Cached authorization identity for this game'**
  String get cachedAuthorizationIdentity;

  /// No description provided for @ticketCwMetadata.
  ///
  /// In en, this message translates to:
  /// **'CW format'**
  String get ticketCwMetadata;

  /// No description provided for @ticketSourceFormat.
  ///
  /// In en, this message translates to:
  /// **'Authorization file format'**
  String get ticketSourceFormat;

  /// No description provided for @ticketSourceCw.
  ///
  /// In en, this message translates to:
  /// **'CloudRedirect CW {version}'**
  String ticketSourceCw(String version);

  /// No description provided for @ticketValidity.
  ///
  /// In en, this message translates to:
  /// **'ETicket validity'**
  String get ticketValidity;

  /// No description provided for @ticketTimeRange.
  ///
  /// In en, this message translates to:
  /// **'Valid from {created} · expires {expires}'**
  String ticketTimeRange(String created, String expires);

  /// No description provided for @ticketRemaining.
  ///
  /// In en, this message translates to:
  /// **'ETicket expires in {time}'**
  String ticketRemaining(String time);

  /// No description provided for @ticketRemainingLabel.
  ///
  /// In en, this message translates to:
  /// **'ETicket time remaining'**
  String get ticketRemainingLabel;

  /// No description provided for @ticketExpiredLabel.
  ///
  /// In en, this message translates to:
  /// **'ETicket expired'**
  String get ticketExpiredLabel;

  /// No description provided for @ticketExpired.
  ///
  /// In en, this message translates to:
  /// **'This ETicket expired on {expires}. The tickets can still be imported, but only starting the game can confirm whether authorization succeeds.'**
  String ticketExpired(String expires);

  /// No description provided for @ticketCwDecryptFailed.
  ///
  /// In en, this message translates to:
  /// **'The CW file could not be decrypted. It may be damaged or use an incompatible encryption format.'**
  String get ticketCwDecryptFailed;

  /// No description provided for @ticketCwUnsupportedVersion.
  ///
  /// In en, this message translates to:
  /// **'This CW file version is not supported.'**
  String get ticketCwUnsupportedVersion;

  /// No description provided for @ticketCwInvalidFile.
  ///
  /// In en, this message translates to:
  /// **'The CW file is invalid or its AppID, SteamID and ticket data could not be verified.'**
  String get ticketCwInvalidFile;

  /// No description provided for @exportCwTicket.
  ///
  /// In en, this message translates to:
  /// **'Export as CW file'**
  String get exportCwTicket;

  /// No description provided for @ticketExportFormat.
  ///
  /// In en, this message translates to:
  /// **'Extracted file format'**
  String get ticketExportFormat;

  /// No description provided for @ticketFormatTxt.
  ///
  /// In en, this message translates to:
  /// **'TXT plaintext'**
  String get ticketFormatTxt;

  /// No description provided for @ticketFormatCw.
  ///
  /// In en, this message translates to:
  /// **'CW encrypted'**
  String get ticketFormatCw;

  /// No description provided for @ticketExtractionFormatDescription.
  ///
  /// In en, this message translates to:
  /// **'TXT is easy to inspect. CW uses AES-256 encryption for compatible tools. Obtaining ETicket starts a 30-minute validity window immediately.'**
  String get ticketExtractionFormatDescription;

  /// No description provided for @ticketIdentityNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get ticketIdentityNotSet;

  /// No description provided for @ticketAccountUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Not signed in or unavailable'**
  String get ticketAccountUnavailable;

  /// No description provided for @applyTicketPreserveIdentity.
  ///
  /// In en, this message translates to:
  /// **'Apply tickets, preserve identity'**
  String get applyTicketPreserveIdentity;

  /// No description provided for @ticketIdentityAction.
  ///
  /// In en, this message translates to:
  /// **'Authorization identity'**
  String get ticketIdentityAction;

  /// No description provided for @ticketIdentityPreserve.
  ///
  /// In en, this message translates to:
  /// **'Preserve cached identity'**
  String get ticketIdentityPreserve;

  /// No description provided for @ticketIdentityPreserveDescription.
  ///
  /// In en, this message translates to:
  /// **'Replace only the two tickets without changing the registry SteamID.'**
  String get ticketIdentityPreserveDescription;

  /// No description provided for @syncAuthorizationIdentity.
  ///
  /// In en, this message translates to:
  /// **'Also set authorization identity to {steamId}'**
  String syncAuthorizationIdentity(String steamId);

  /// No description provided for @ticketIdentityClear.
  ///
  /// In en, this message translates to:
  /// **'Clear cached authorization identity'**
  String get ticketIdentityClear;

  /// No description provided for @ticketIdentityClearDescription.
  ///
  /// In en, this message translates to:
  /// **'Delete the registry SteamID so the core derives identity from this ticket. This may affect saves stored in SteamID-specific directories.'**
  String get ticketIdentityClearDescription;

  /// No description provided for @ticketIdentitySaveWarning.
  ///
  /// In en, this message translates to:
  /// **'Changing the authorization identity may affect game saves stored in SteamID-specific directories.'**
  String get ticketIdentitySaveWarning;

  /// No description provided for @ticketCachedIdentityWarning.
  ///
  /// In en, this message translates to:
  /// **'The cached authorization identity differs from the ticket owner. Preserving it may affect authorization; only starting the game can confirm authorization.'**
  String get ticketCachedIdentityWarning;

  /// No description provided for @ticketIdentityWarningLabel.
  ///
  /// In en, this message translates to:
  /// **'Identity mismatch'**
  String get ticketIdentityWarningLabel;

  /// No description provided for @ticketApplyBackupDescription.
  ///
  /// In en, this message translates to:
  /// **'Back up the previous AppTicket, ETicket and SteamID with encryption before applying. By default, only the two tickets are replaced.'**
  String get ticketApplyBackupDescription;

  /// No description provided for @ticketWrittenVerified.
  ///
  /// In en, this message translates to:
  /// **'Tickets written and verified'**
  String get ticketWrittenVerified;

  /// No description provided for @restorePreApplyCredentials.
  ///
  /// In en, this message translates to:
  /// **'Restore previous credentials'**
  String get restorePreApplyCredentials;

  /// No description provided for @ticketRestoreCompleteSet.
  ///
  /// In en, this message translates to:
  /// **'Restore both tickets and SteamID from this backup, deleting values that were originally absent. Restore associated Lua files too and save the current credentials in an encrypted backup.'**
  String get ticketRestoreCompleteSet;

  /// No description provided for @ticketCredentialsRestored.
  ///
  /// In en, this message translates to:
  /// **'Previous credential set restored and verified'**
  String get ticketCredentialsRestored;

  /// No description provided for @ticketLuaCleanup.
  ///
  /// In en, this message translates to:
  /// **'Ticket statements to remove from Lua'**
  String get ticketLuaCleanup;

  /// No description provided for @ticketLuaRemovalCount.
  ///
  /// In en, this message translates to:
  /// **'Found {count} old ticket statements'**
  String ticketLuaRemovalCount(String count);

  /// No description provided for @ticketLuaCleanupDescription.
  ///
  /// In en, this message translates to:
  /// **'Confirming backs up the Lua files and removes these statements before applying, preventing the core from reloading old tickets.'**
  String get ticketLuaCleanupDescription;

  /// No description provided for @ticketStopSteamForLua.
  ///
  /// In en, this message translates to:
  /// **'Steam will close after confirmation to prevent Lua hot reload from overwriting credentials. Restart it manually afterwards.'**
  String get ticketStopSteamForLua;

  /// No description provided for @ticketPreviewChanged.
  ///
  /// In en, this message translates to:
  /// **'Credentials changed after the preview. Review them again.'**
  String get ticketPreviewChanged;

  /// No description provided for @ticketLuaChanged.
  ///
  /// In en, this message translates to:
  /// **'Lua changed after the preview or backup. The current file was not overwritten; review it again.'**
  String get ticketLuaChanged;

  /// No description provided for @ticketInvalidBackup.
  ///
  /// In en, this message translates to:
  /// **'Invalid credential backup.'**
  String get ticketInvalidBackup;

  /// No description provided for @ticketWriteNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Credential read-back verification failed; restoration of the previous values was attempted.'**
  String get ticketWriteNotVerified;

  /// No description provided for @ticketRollbackIncomplete.
  ///
  /// In en, this message translates to:
  /// **'The operation failed and rollback was incomplete. Restore the full credential set and Lua files from the encrypted backup.'**
  String get ticketRollbackIncomplete;

  /// No description provided for @ticketOperationBusy.
  ///
  /// In en, this message translates to:
  /// **'Another credential operation is still running.'**
  String get ticketOperationBusy;

  /// No description provided for @ticketLuaManualCleanup.
  ///
  /// In en, this message translates to:
  /// **'The Lua ticket call is not a removable stand-alone statement. Edit it in the Lua editor before applying.'**
  String get ticketLuaManualCleanup;

  /// No description provided for @copyAchievementsHint.
  ///
  /// In en, this message translates to:
  /// **'Copies local cache files only; unlocked achievements are not transferred.'**
  String get copyAchievementsHint;

  /// No description provided for @lanRememberDeviceHint.
  ///
  /// In en, this message translates to:
  /// **'Remember this device. Confirm the installation location before each transfer.'**
  String get lanRememberDeviceHint;

  /// No description provided for @noInstalledGamesToTransfer.
  ///
  /// In en, this message translates to:
  /// **'No installed games to transfer'**
  String get noInstalledGamesToTransfer;

  /// No description provided for @installGameBeforeTransfer.
  ///
  /// In en, this message translates to:
  /// **'Install a game, then refresh the library.'**
  String get installGameBeforeTransfer;

  /// No description provided for @noAdditionalFiles.
  ///
  /// In en, this message translates to:
  /// **'No additional files'**
  String get noAdditionalFiles;

  /// No description provided for @sourceNeedsConfiguration.
  ///
  /// In en, this message translates to:
  /// **'{name} · Needs configuration'**
  String sourceNeedsConfiguration(String name);

  /// No description provided for @configureManifestSource.
  ///
  /// In en, this message translates to:
  /// **'Configure selected manifest source'**
  String get configureManifestSource;

  /// No description provided for @sourceTestPassed.
  ///
  /// In en, this message translates to:
  /// **'{name} passed the test.'**
  String sourceTestPassed(String name);

  /// No description provided for @fileWillBeBackedUpAndReplaced.
  ///
  /// In en, this message translates to:
  /// **'Will be backed up and replaced'**
  String get fileWillBeBackedUpAndReplaced;

  /// No description provided for @fileExistsChooseReplace.
  ///
  /// In en, this message translates to:
  /// **'File exists; confirm backup and replacement'**
  String get fileExistsChooseReplace;

  /// No description provided for @luaImportReady.
  ///
  /// In en, this message translates to:
  /// **'Lua configuration for “{game}” is saved. You can now open Steam to install it.'**
  String luaImportReady(String game);

  /// No description provided for @httpsUrlRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid HTTPS URL.'**
  String get httpsUrlRequired;

  /// No description provided for @subscriptionAutoUpdateScope.
  ///
  /// In en, this message translates to:
  /// **'Applies to all database sources, each using its own update interval.'**
  String get subscriptionAutoUpdateScope;

  /// No description provided for @subscriptionIntervalDescription.
  ///
  /// In en, this message translates to:
  /// **'An interval of 0 means manual updates only. Enable automatic updates above to use the interval.'**
  String get subscriptionIntervalDescription;

  /// No description provided for @sourceOutputType.
  ///
  /// In en, this message translates to:
  /// **'Content to retrieve'**
  String get sourceOutputType;

  /// No description provided for @sourceArchiveOutput.
  ///
  /// In en, this message translates to:
  /// **'Manifest archive'**
  String get sourceArchiveOutput;

  /// No description provided for @sourceCredentialHint.
  ///
  /// In en, this message translates to:
  /// **'Sign in on the source website and obtain this credential from account settings.'**
  String get sourceCredentialHint;

  /// No description provided for @sourceOutputHint.
  ///
  /// In en, this message translates to:
  /// **'Lua retrieves configuration text; the archive option retrieves the source’s manifest package.'**
  String get sourceOutputHint;

  /// No description provided for @sourceProviderHint.
  ///
  /// In en, this message translates to:
  /// **'Choose the manifest provider used by this service.'**
  String get sourceProviderHint;

  /// No description provided for @sourceGameNameHint.
  ///
  /// In en, this message translates to:
  /// **'Used only by the source service; leave blank if unnecessary.'**
  String get sourceGameNameHint;

  /// No description provided for @sourceDepotManifestHint.
  ///
  /// In en, this message translates to:
  /// **'Enter Depot ID and Manifest ID together, or leave both blank to request the game package.'**
  String get sourceDepotManifestHint;

  /// No description provided for @openSourceWebsite.
  ///
  /// In en, this message translates to:
  /// **'Open source website'**
  String get openSourceWebsite;

  /// No description provided for @luaDirectoryRemoved.
  ///
  /// In en, this message translates to:
  /// **'Directory removed from configuration. Its files are kept.'**
  String get luaDirectoryRemoved;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @bearerToken.
  ///
  /// In en, this message translates to:
  /// **'Bearer token'**
  String get bearerToken;

  /// No description provided for @fillRequiredFields.
  ///
  /// In en, this message translates to:
  /// **'Complete these required fields: {fields}.'**
  String fillRequiredFields(String fields);

  /// No description provided for @cloudAddressInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a complete HTTPS URL, or enable Allow HTTP to use an HTTP URL.'**
  String get cloudAddressInvalid;

  /// No description provided for @cloudTimeoutInvalid.
  ///
  /// In en, this message translates to:
  /// **'Timeout must be from 0 to 300 seconds.'**
  String get cloudTimeoutInvalid;

  /// No description provided for @connectionFailedRetry.
  ///
  /// In en, this message translates to:
  /// **'Could not connect. Check your network and try again.'**
  String get connectionFailedRetry;

  /// No description provided for @repositoryRequestRateLimited.
  ///
  /// In en, this message translates to:
  /// **'The repository request limit has been reached. Try again later.'**
  String get repositoryRequestRateLimited;

  /// No description provided for @fileOperationFailedHint.
  ///
  /// In en, this message translates to:
  /// **'Could not access the files. Check folder permissions, disk space, and whether a file is in use.'**
  String get fileOperationFailedHint;

  /// No description provided for @remoteCredentialsRejected.
  ///
  /// In en, this message translates to:
  /// **'Remote access was denied. Check your credentials and folder permissions.'**
  String get remoteCredentialsRejected;

  /// No description provided for @remoteLocationMissing.
  ///
  /// In en, this message translates to:
  /// **'The remote location was not found. Check the configured address or folder.'**
  String get remoteLocationMissing;

  /// No description provided for @remoteOperationFailedHint.
  ///
  /// In en, this message translates to:
  /// **'The remote operation could not finish. Check the connection or open Details.'**
  String get remoteOperationFailedHint;

  /// No description provided for @invalidInputHint.
  ///
  /// In en, this message translates to:
  /// **'The content format is invalid. Check the form or imported file.'**
  String get invalidInputHint;

  /// No description provided for @operationFailedDetails.
  ///
  /// In en, this message translates to:
  /// **'The operation could not finish. Open Details for the cause.'**
  String get operationFailedDetails;

  /// No description provided for @steamLocalSave.
  ///
  /// In en, this message translates to:
  /// **'Steam local saves'**
  String get steamLocalSave;

  /// No description provided for @selectBackupProvider.
  ///
  /// In en, this message translates to:
  /// **'This backup includes remote data from {provider}. Select that storage provider before restoring.'**
  String selectBackupProvider(String provider);

  /// No description provided for @steamUpdateChecks.
  ///
  /// In en, this message translates to:
  /// **'Steam update checks'**
  String get steamUpdateChecks;

  /// No description provided for @steamForcedUpdates.
  ///
  /// In en, this message translates to:
  /// **'Steam forced updates'**
  String get steamForcedUpdates;

  /// No description provided for @blockedSetting.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get blockedSetting;

  /// No description provided for @allowedSetting.
  ///
  /// In en, this message translates to:
  /// **'Allowed'**
  String get allowedSetting;

  /// No description provided for @confirmApplyTickets.
  ///
  /// In en, this message translates to:
  /// **'Confirm ticket application'**
  String get confirmApplyTickets;

  /// No description provided for @reviewExtractedTickets.
  ///
  /// In en, this message translates to:
  /// **'Review and apply these tickets'**
  String get reviewExtractedTickets;

  /// No description provided for @extractTrainerBeforeBinding.
  ///
  /// In en, this message translates to:
  /// **'Extract this archive first, then select the trainer executable to bind it to a game.'**
  String get extractTrainerBeforeBinding;

  /// No description provided for @testAndUpdateSubscription.
  ///
  /// In en, this message translates to:
  /// **'Test and update key subscription'**
  String get testAndUpdateSubscription;

  /// No description provided for @cloudOperationBusy.
  ///
  /// In en, this message translates to:
  /// **'Wait for the current save operation to finish.'**
  String get cloudOperationBusy;

  /// No description provided for @cloudInvalidBackup.
  ///
  /// In en, this message translates to:
  /// **'Invalid backup record.'**
  String get cloudInvalidBackup;

  /// No description provided for @cloudBackupChecksumFailed.
  ///
  /// In en, this message translates to:
  /// **'Backup checksum failed. Saves were not overwritten.'**
  String get cloudBackupChecksumFailed;

  /// No description provided for @cloudPinnedBackup.
  ///
  /// In en, this message translates to:
  /// **'Unpin the backup before deleting it.'**
  String get cloudPinnedBackup;

  /// No description provided for @cloudInvalidRetention.
  ///
  /// In en, this message translates to:
  /// **'Retention count and size must be nonnegative integers.'**
  String get cloudInvalidRetention;

  /// No description provided for @cloudBackupTargetUnknown.
  ///
  /// In en, this message translates to:
  /// **'This backup has no storage identity and cannot be restored remotely.'**
  String get cloudBackupTargetUnknown;

  /// No description provided for @cloudBackupTargetChanged.
  ///
  /// In en, this message translates to:
  /// **'Storage location or account has changed. Review the destination.'**
  String get cloudBackupTargetChanged;

  /// No description provided for @cloudSyncActiveOnly.
  ///
  /// In en, this message translates to:
  /// **'Activate this storage before pulling to the plugin cache.'**
  String get cloudSyncActiveOnly;

  /// No description provided for @cloudSteamMustStop.
  ///
  /// In en, this message translates to:
  /// **'Close Steam and games before continuing.'**
  String get cloudSteamMustStop;

  /// No description provided for @cloudInstallPluginFirst.
  ///
  /// In en, this message translates to:
  /// **'Install the CloudRedirect plugin first.'**
  String get cloudInstallPluginFirst;

  /// No description provided for @cloudSyncMetadataMissing.
  ///
  /// In en, this message translates to:
  /// **'Repository sync metadata is missing or invalid.'**
  String get cloudSyncMetadataMissing;

  /// No description provided for @cloudSyncNotVerified.
  ///
  /// In en, this message translates to:
  /// **'The core did not confirm synchronization. The pre-operation backup is retained; check the task log.'**
  String get cloudSyncNotVerified;

  /// No description provided for @cloudCurrentStorage.
  ///
  /// In en, this message translates to:
  /// **'Current core configuration'**
  String get cloudCurrentStorage;

  /// No description provided for @cloudFolderAbsolute.
  ///
  /// In en, this message translates to:
  /// **'Choose an absolute save-folder path.'**
  String get cloudFolderAbsolute;

  /// No description provided for @cloudCredentialsRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter credentials for the selected authentication method.'**
  String get cloudCredentialsRequired;

  /// No description provided for @cloudUnknownStorage.
  ///
  /// In en, this message translates to:
  /// **'Invalid storage type.'**
  String get cloudUnknownStorage;

  /// No description provided for @cloudProviderUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get cloudProviderUnavailable;

  /// No description provided for @cloudSwitchProviderHint.
  ///
  /// In en, this message translates to:
  /// **'This provider is unavailable. Select an available provider before enabling save redirection.'**
  String get cloudSwitchProviderHint;

  /// No description provided for @cloudSwitchProviderHintShort.
  ///
  /// In en, this message translates to:
  /// **'This provider is unavailable. Switch storage.'**
  String get cloudSwitchProviderHintShort;

  /// No description provided for @cloudStorageUnavailableHint.
  ///
  /// In en, this message translates to:
  /// **'Invalid storage type. Select another storage.'**
  String get cloudStorageUnavailableHint;

  /// No description provided for @cloud760UnavailableHint.
  ///
  /// In en, this message translates to:
  /// **'This plugin cannot use Steam 760. Update it or switch storage.'**
  String get cloud760UnavailableHint;

  /// No description provided for @cloudAuthorizeFirst.
  ///
  /// In en, this message translates to:
  /// **'Authorize an account in this form first.'**
  String get cloudAuthorizeFirst;

  /// No description provided for @cloudAccountLookupFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read the authorized account identity.'**
  String get cloudAccountLookupFailed;

  /// No description provided for @cloudWriteProbeFailed.
  ///
  /// In en, this message translates to:
  /// **'Test-file readback verification failed.'**
  String get cloudWriteProbeFailed;

  /// No description provided for @cloudStorageNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a storage name.'**
  String get cloudStorageNameRequired;

  /// No description provided for @cloudActiveStorageDelete.
  ///
  /// In en, this message translates to:
  /// **'Switch the active sync target before removing it.'**
  String get cloudActiveStorageDelete;

  /// No description provided for @cloudDisableBeforeDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disable redirection before disconnecting the active target.'**
  String get cloudDisableBeforeDisconnect;

  /// No description provided for @cloudStorages.
  ///
  /// In en, this message translates to:
  /// **'Storage management'**
  String get cloudStorages;

  /// No description provided for @cloudAddStorage.
  ///
  /// In en, this message translates to:
  /// **'Add storage'**
  String get cloudAddStorage;

  /// No description provided for @cloudStorageName.
  ///
  /// In en, this message translates to:
  /// **'Storage name'**
  String get cloudStorageName;

  /// No description provided for @cloudActivate.
  ///
  /// In en, this message translates to:
  /// **'Use for synchronization'**
  String get cloudActivate;

  /// No description provided for @cloudActivateConfirm.
  ///
  /// In en, this message translates to:
  /// **'Use “{name}” for synchronization? This takes effect the next time Steam starts.'**
  String cloudActivateConfirm(String name);

  /// No description provided for @cloudActiveTarget.
  ///
  /// In en, this message translates to:
  /// **'Sync target'**
  String get cloudActiveTarget;

  /// No description provided for @cloudBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse saves'**
  String get cloudBrowse;

  /// No description provided for @cloudBrowsing.
  ///
  /// In en, this message translates to:
  /// **'Browsing'**
  String get cloudBrowsing;

  /// No description provided for @cloudDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate configuration'**
  String get cloudDuplicate;

  /// No description provided for @cloudSortStorages.
  ///
  /// In en, this message translates to:
  /// **'Storage order'**
  String get cloudSortStorages;

  /// No description provided for @cloudStorageSaved.
  ///
  /// In en, this message translates to:
  /// **'Storage saved'**
  String get cloudStorageSaved;

  /// No description provided for @cloudStorageRemoved.
  ///
  /// In en, this message translates to:
  /// **'Remove local configuration and credentials. Remote files are retained.'**
  String get cloudStorageRemoved;

  /// No description provided for @cloudStorageActivated.
  ///
  /// In en, this message translates to:
  /// **'Sync target updated; it takes effect on the next Steam launch.'**
  String get cloudStorageActivated;

  /// No description provided for @cloudTestRead.
  ///
  /// In en, this message translates to:
  /// **'Test reading'**
  String get cloudTestRead;

  /// No description provided for @cloudTestWrite.
  ///
  /// In en, this message translates to:
  /// **'Test writing and cleanup'**
  String get cloudTestWrite;

  /// No description provided for @cloudTestWriteHint.
  ///
  /// In en, this message translates to:
  /// **'Creates a temporary test file, verifies it, then deletes it.'**
  String get cloudTestWriteHint;

  /// No description provided for @cloudReadVerified.
  ///
  /// In en, this message translates to:
  /// **'Reading verified'**
  String get cloudReadVerified;

  /// No description provided for @cloudWriteVerified.
  ///
  /// In en, this message translates to:
  /// **'Reading and writing verified'**
  String get cloudWriteVerified;

  /// No description provided for @cloudNotTested.
  ///
  /// In en, this message translates to:
  /// **'Not tested'**
  String get cloudNotTested;

  /// No description provided for @cloudDiscardDraft.
  ///
  /// In en, this message translates to:
  /// **'Discard unsaved changes?'**
  String get cloudDiscardDraft;

  /// No description provided for @cloudPendingRestart.
  ///
  /// In en, this message translates to:
  /// **'Pending Steam restart'**
  String get cloudPendingRestart;

  /// No description provided for @cloudCoreMissing.
  ///
  /// In en, this message translates to:
  /// **'Core or loader not ready'**
  String get cloudCoreMissing;

  /// No description provided for @cloudNotRuntimeVerified.
  ///
  /// In en, this message translates to:
  /// **'Runtime not verified'**
  String get cloudNotRuntimeVerified;

  /// No description provided for @cloudLastChecked.
  ///
  /// In en, this message translates to:
  /// **'Last checked'**
  String get cloudLastChecked;

  /// No description provided for @cloudAllAccounts.
  ///
  /// In en, this message translates to:
  /// **'All accounts'**
  String get cloudAllAccounts;

  /// No description provided for @cloudAccountFilter.
  ///
  /// In en, this message translates to:
  /// **'Account filter'**
  String get cloudAccountFilter;

  /// No description provided for @cloudLocationFilter.
  ///
  /// In en, this message translates to:
  /// **'Location filter'**
  String get cloudLocationFilter;

  /// No description provided for @cloudAllLocations.
  ///
  /// In en, this message translates to:
  /// **'All locations'**
  String get cloudAllLocations;

  /// No description provided for @cloudDetails.
  ///
  /// In en, this message translates to:
  /// **'Save details'**
  String get cloudDetails;

  /// No description provided for @cloudLoadFiles.
  ///
  /// In en, this message translates to:
  /// **'View files'**
  String get cloudLoadFiles;

  /// No description provided for @cloudPull.
  ///
  /// In en, this message translates to:
  /// **'Pull to plugin cache'**
  String get cloudPull;

  /// No description provided for @cloudPullHint.
  ///
  /// In en, this message translates to:
  /// **'CloudRedirect pulls this game after backing up its cache. Launch the game afterward to verify save loading.'**
  String get cloudPullHint;

  /// No description provided for @cloudSyncVerified.
  ///
  /// In en, this message translates to:
  /// **'Core sync completed; cache metadata verified'**
  String get cloudSyncVerified;

  /// No description provided for @cloudCompare.
  ///
  /// In en, this message translates to:
  /// **'Compare local and remote inventories'**
  String get cloudCompare;

  /// No description provided for @cloudLocalOnly.
  ///
  /// In en, this message translates to:
  /// **'Local only'**
  String get cloudLocalOnly;

  /// No description provided for @cloudRemoteOnly.
  ///
  /// In en, this message translates to:
  /// **'Remote only'**
  String get cloudRemoteOnly;

  /// No description provided for @cloudChangedFiles.
  ///
  /// In en, this message translates to:
  /// **'Different content'**
  String get cloudChangedFiles;

  /// No description provided for @cloudManifestEqual.
  ///
  /// In en, this message translates to:
  /// **'File contents match'**
  String get cloudManifestEqual;

  /// No description provided for @cloudCompareHint.
  ///
  /// In en, this message translates to:
  /// **'Compares file contents and sizes, ignoring modification time differences.'**
  String get cloudCompareHint;

  /// No description provided for @cloudExportRepository.
  ///
  /// In en, this message translates to:
  /// **'Export repository copy'**
  String get cloudExportRepository;

  /// No description provided for @cloudExportHint.
  ///
  /// In en, this message translates to:
  /// **'Exports hashed objects and metadata. The destination must be empty.'**
  String get cloudExportHint;

  /// No description provided for @cloudPreOperationBackup.
  ///
  /// In en, this message translates to:
  /// **'Automatic pre-operation backup'**
  String get cloudPreOperationBackup;

  /// No description provided for @cloudConfirmOperation.
  ///
  /// In en, this message translates to:
  /// **'Confirm save operation'**
  String get cloudConfirmOperation;

  /// No description provided for @cloudStopAndContinue.
  ///
  /// In en, this message translates to:
  /// **'Close Steam and continue'**
  String get cloudStopAndContinue;

  /// No description provided for @cloudBackupDetails.
  ///
  /// In en, this message translates to:
  /// **'Backup details'**
  String get cloudBackupDetails;

  /// No description provided for @cloudBackupNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get cloudBackupNote;

  /// No description provided for @cloudBackupPinned.
  ///
  /// In en, this message translates to:
  /// **'Keep pinned'**
  String get cloudBackupPinned;

  /// No description provided for @cloudVerifyBackup.
  ///
  /// In en, this message translates to:
  /// **'Verify backup'**
  String get cloudVerifyBackup;

  /// No description provided for @cloudBackupVerified.
  ///
  /// In en, this message translates to:
  /// **'Backup verified'**
  String get cloudBackupVerified;

  /// No description provided for @cloudRetention.
  ///
  /// In en, this message translates to:
  /// **'Clean up backups'**
  String get cloudRetention;

  /// No description provided for @cloudRetentionCount.
  ///
  /// In en, this message translates to:
  /// **'Backups to keep per game'**
  String get cloudRetentionCount;

  /// No description provided for @cloudRetentionSize.
  ///
  /// In en, this message translates to:
  /// **'Size limit per game (MiB)'**
  String get cloudRetentionSize;

  /// No description provided for @cloudRetentionHint.
  ///
  /// In en, this message translates to:
  /// **'0 means unlimited. Pinned backups are excluded. Files are deleted only after reviewing the list.'**
  String get cloudRetentionHint;

  /// No description provided for @cloudNothingToClean.
  ///
  /// In en, this message translates to:
  /// **'No backups to clean up'**
  String get cloudNothingToClean;

  /// No description provided for @cloudBackupManual.
  ///
  /// In en, this message translates to:
  /// **'Manual backup'**
  String get cloudBackupManual;

  /// No description provided for @cloudBackupBeforeDelete.
  ///
  /// In en, this message translates to:
  /// **'Before deletion'**
  String get cloudBackupBeforeDelete;

  /// No description provided for @cloudBackupBeforeRestore.
  ///
  /// In en, this message translates to:
  /// **'Before restore'**
  String get cloudBackupBeforeRestore;

  /// No description provided for @cloudBackupBeforeUpload.
  ///
  /// In en, this message translates to:
  /// **'Before upload'**
  String get cloudBackupBeforeUpload;

  /// No description provided for @cloudBackupBeforeSync.
  ///
  /// In en, this message translates to:
  /// **'Before pull'**
  String get cloudBackupBeforeSync;

  /// No description provided for @cloudDestination.
  ///
  /// In en, this message translates to:
  /// **'Destination'**
  String get cloudDestination;

  /// No description provided for @cloudRepositoryCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy to sync target'**
  String get cloudRepositoryCopy;

  /// No description provided for @cloudGameAccount.
  ///
  /// In en, this message translates to:
  /// **'Game / account'**
  String get cloudGameAccount;

  /// No description provided for @cloudTargetChangedDuringOperation.
  ///
  /// In en, this message translates to:
  /// **'The destination changed during the operation. Stopped.'**
  String get cloudTargetChangedDuringOperation;

  /// No description provided for @cloudExportNotEmpty.
  ///
  /// In en, this message translates to:
  /// **'Choose an empty directory. Existing files were not overwritten.'**
  String get cloudExportNotEmpty;

  /// No description provided for @cloudNoRestoreTargets.
  ///
  /// In en, this message translates to:
  /// **'The backup has no restore locations.'**
  String get cloudNoRestoreTargets;

  /// No description provided for @cloudRestartForSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings saved. Verify runtime behavior after restarting Steam.'**
  String get cloudRestartForSettings;

  /// No description provided for @cloudLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load cloud saves'**
  String get cloudLoadFailed;

  /// No description provided for @cloudDisconnectConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove this storage’s local credentials. Remote files are retained.'**
  String get cloudDisconnectConfirm;

  /// No description provided for @cloudNoFiles.
  ///
  /// In en, this message translates to:
  /// **'No files'**
  String get cloudNoFiles;

  /// No description provided for @steamVersionTitle.
  ///
  /// In en, this message translates to:
  /// **'Steam client versions'**
  String get steamVersionTitle;

  /// No description provided for @steamVersionDescription.
  ///
  /// In en, this message translates to:
  /// **'Download, install and restore Steam client versions'**
  String get steamVersionDescription;

  /// No description provided for @steamVersionBusy.
  ///
  /// In en, this message translates to:
  /// **'Wait for the current version operation to finish.'**
  String get steamVersionBusy;

  /// No description provided for @steamVersionInvalidCatalog.
  ///
  /// In en, this message translates to:
  /// **'The version catalogue is invalid or incomplete.'**
  String get steamVersionInvalidCatalog;

  /// No description provided for @steamVersionManifestMismatch.
  ///
  /// In en, this message translates to:
  /// **'The manifest architecture or build does not match the request.'**
  String get steamVersionManifestMismatch;

  /// No description provided for @steamVersionInvalidFilter.
  ///
  /// In en, this message translates to:
  /// **'Use YYYYMMDD dates; the start date must not exceed the end date.'**
  String get steamVersionInvalidFilter;

  /// No description provided for @steamVersionDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading and verifying {file}'**
  String steamVersionDownloading(String file);

  /// No description provided for @steamVersionDownloadProgress.
  ///
  /// In en, this message translates to:
  /// **'{file} · {received}/{total} bytes'**
  String steamVersionDownloadProgress(
    String file,
    String received,
    String total,
  );

  /// No description provided for @steamVersionRangeInvalid.
  ///
  /// In en, this message translates to:
  /// **'The server returned an incorrect resume range.'**
  String get steamVersionRangeInvalid;

  /// No description provided for @steamVersionChecksumFailed.
  ///
  /// In en, this message translates to:
  /// **'File size or SHA-256 verification failed.'**
  String get steamVersionChecksumFailed;

  /// No description provided for @steamVersionPackageInvalid.
  ///
  /// In en, this message translates to:
  /// **'Missing or invalid package: {file}'**
  String steamVersionPackageInvalid(String file);

  /// No description provided for @steamVersionSameImport.
  ///
  /// In en, this message translates to:
  /// **'This directory is already in the version library.'**
  String get steamVersionSameImport;

  /// No description provided for @steamVersionStaging.
  ///
  /// In en, this message translates to:
  /// **'Installing and verifying the version in a temporary directory'**
  String get steamVersionStaging;

  /// No description provided for @steamVersionInstallUnverified.
  ///
  /// In en, this message translates to:
  /// **'The target installation could not be verified; it was not applied to Steam.'**
  String get steamVersionInstallUnverified;

  /// No description provided for @steamVersionLinkedPath.
  ///
  /// In en, this message translates to:
  /// **'Version files contain an unsupported link.'**
  String get steamVersionLinkedPath;

  /// No description provided for @steamVersionApplying.
  ///
  /// In en, this message translates to:
  /// **'Applying client file {current}/{total}'**
  String steamVersionApplying(String current, String total);

  /// No description provided for @steamVersionTargetRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose a Steam directory containing steam.exe, or an empty directory for a new installation.'**
  String get steamVersionTargetRequired;

  /// No description provided for @steamVersionInvalidBackup.
  ///
  /// In en, this message translates to:
  /// **'Invalid client backup.'**
  String get steamVersionInvalidBackup;

  /// No description provided for @steamVersionBackupTargetChanged.
  ///
  /// In en, this message translates to:
  /// **'This backup belongs to a different Steam directory.'**
  String get steamVersionBackupTargetChanged;

  /// No description provided for @steamVersionLatest.
  ///
  /// In en, this message translates to:
  /// **'Sync official releases'**
  String get steamVersionLatest;

  /// No description provided for @steamVersionHistory.
  ///
  /// In en, this message translates to:
  /// **'Update history index'**
  String get steamVersionHistory;

  /// No description provided for @steamVersionImport.
  ///
  /// In en, this message translates to:
  /// **'Import downloaded version'**
  String get steamVersionImport;

  /// No description provided for @steamVersionCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current client'**
  String get steamVersionCurrent;

  /// No description provided for @steamVersionUnknown.
  ///
  /// In en, this message translates to:
  /// **'Version not identified'**
  String get steamVersionUnknown;

  /// No description provided for @steamVersionTarget.
  ///
  /// In en, this message translates to:
  /// **'Installation directory'**
  String get steamVersionTarget;

  /// No description provided for @steamVersionEmpty.
  ///
  /// In en, this message translates to:
  /// **'No cached versions'**
  String get steamVersionEmpty;

  /// No description provided for @steamVersionOfficial.
  ///
  /// In en, this message translates to:
  /// **'Official CDN'**
  String get steamVersionOfficial;

  /// No description provided for @steamVersionArchive.
  ///
  /// In en, this message translates to:
  /// **'Wayback archive'**
  String get steamVersionArchive;

  /// No description provided for @steamVersionLocal.
  ///
  /// In en, this message translates to:
  /// **'Local import'**
  String get steamVersionLocal;

  /// No description provided for @steamVersionPackages.
  ///
  /// In en, this message translates to:
  /// **'Client packages'**
  String get steamVersionPackages;

  /// No description provided for @steamVersionReady.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get steamVersionReady;

  /// No description provided for @steamVersionPartial.
  ///
  /// In en, this message translates to:
  /// **'{current}/{total} packages downloaded'**
  String steamVersionPartial(String current, String total);

  /// No description provided for @steamVersionDownload.
  ///
  /// In en, this message translates to:
  /// **'Download and verify'**
  String get steamVersionDownload;

  /// No description provided for @steamVersionVerify.
  ///
  /// In en, this message translates to:
  /// **'Verify downloads'**
  String get steamVersionVerify;

  /// No description provided for @steamVersionInstall.
  ///
  /// In en, this message translates to:
  /// **'Install this version'**
  String get steamVersionInstall;

  /// No description provided for @steamVersionInstallHint.
  ///
  /// In en, this message translates to:
  /// **'Installs offline in a temporary directory, then backs up and replaces client files with rollback on failure. Games, account settings, Lua and plugins are retained. Update behavior follows Settings → Steam update control.'**
  String get steamVersionInstallHint;

  /// No description provided for @steamVersionInstalled.
  ///
  /// In en, this message translates to:
  /// **'Client files applied and version checked. Start Steam to verify runtime behavior.'**
  String get steamVersionInstalled;

  /// No description provided for @steamVersionDeleteDownload.
  ///
  /// In en, this message translates to:
  /// **'Delete local download packages while retaining the catalogue entry and client backups.'**
  String get steamVersionDeleteDownload;

  /// No description provided for @steamVersionBackups.
  ///
  /// In en, this message translates to:
  /// **'Client backups'**
  String get steamVersionBackups;

  /// No description provided for @steamVersionRestoreHint.
  ///
  /// In en, this message translates to:
  /// **'Restore client files from before this operation, after backing up the current state.'**
  String get steamVersionRestoreHint;

  /// No description provided for @steamVersionArchitecture.
  ///
  /// In en, this message translates to:
  /// **'Client architecture'**
  String get steamVersionArchitecture;

  /// No description provided for @steamVersionStartDate.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get steamVersionStartDate;

  /// No description provided for @steamVersionEndDate.
  ///
  /// In en, this message translates to:
  /// **'End date'**
  String get steamVersionEndDate;

  /// No description provided for @steamVersionHistoryLimit.
  ///
  /// In en, this message translates to:
  /// **'Manifest limit'**
  String get steamVersionHistoryLimit;

  /// No description provided for @steamVersionHistoryHint.
  ///
  /// In en, this message translates to:
  /// **'Historical files may be incomplete. Installation requires every package to pass verification.'**
  String get steamVersionHistoryHint;

  /// No description provided for @steamVersionRefreshLocal.
  ///
  /// In en, this message translates to:
  /// **'Refresh local status'**
  String get steamVersionRefreshLocal;

  /// No description provided for @steamVersionStartSteam.
  ///
  /// In en, this message translates to:
  /// **'Start Steam'**
  String get steamVersionStartSteam;

  /// No description provided for @steamVersionDetails.
  ///
  /// In en, this message translates to:
  /// **'Version details'**
  String get steamVersionDetails;

  /// No description provided for @steamVersionDownloadedVerified.
  ///
  /// In en, this message translates to:
  /// **'All client packages passed verification'**
  String get steamVersionDownloadedVerified;

  /// No description provided for @steamVersionStopSteam.
  ///
  /// In en, this message translates to:
  /// **'Close Steam before installation'**
  String get steamVersionStopSteam;

  /// No description provided for @steamVersionBackupBefore.
  ///
  /// In en, this message translates to:
  /// **'Back up client files before applying'**
  String get steamVersionBackupBefore;

  /// No description provided for @steamVersionWaybackSettings.
  ///
  /// In en, this message translates to:
  /// **'Wayback and cache'**
  String get steamVersionWaybackSettings;

  /// No description provided for @steamVersionWaybackAddress.
  ///
  /// In en, this message translates to:
  /// **'Wayback address'**
  String get steamVersionWaybackAddress;

  /// No description provided for @steamVersionWaybackHint.
  ///
  /// In en, this message translates to:
  /// **'Defaults to web.archive.org. You can enter a custom Wayback address.'**
  String get steamVersionWaybackHint;

  /// No description provided for @steamVersionWaybackInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a complete HTTPS address without credentials or query parameters.'**
  String get steamVersionWaybackInvalid;

  /// No description provided for @steamVersionCacheHit.
  ///
  /// In en, this message translates to:
  /// **'Reusing cached historical manifest: {stamp}'**
  String steamVersionCacheHit(String stamp);

  /// No description provided for @steamVersionCacheSaved.
  ///
  /// In en, this message translates to:
  /// **'Historical manifest cached: {stamp}'**
  String steamVersionCacheSaved(String stamp);

  /// No description provided for @steamVersionCacheHint.
  ///
  /// In en, this message translates to:
  /// **'The built-in catalogue provides initial choices. Refresh the version library to discover new releases. History indexes are cached for 24 hours; selected manifests are fetched on demand and saved.'**
  String get steamVersionCacheHint;

  /// No description provided for @steamVersionForceHistory.
  ///
  /// In en, this message translates to:
  /// **'Force refresh history index'**
  String get steamVersionForceHistory;

  /// No description provided for @steamVersionWaybackDefault.
  ///
  /// In en, this message translates to:
  /// **'Restore default address'**
  String get steamVersionWaybackDefault;

  /// No description provided for @steamVersionRefreshCatalog.
  ///
  /// In en, this message translates to:
  /// **'Refresh version library'**
  String get steamVersionRefreshCatalog;

  /// No description provided for @steamVersionBuiltin.
  ///
  /// In en, this message translates to:
  /// **'Built-in catalogue'**
  String get steamVersionBuiltin;

  /// No description provided for @steamVersionManifestPending.
  ///
  /// In en, this message translates to:
  /// **'Manifest not loaded'**
  String get steamVersionManifestPending;

  /// No description provided for @steamVersionLoadManifest.
  ///
  /// In en, this message translates to:
  /// **'Load version manifest'**
  String get steamVersionLoadManifest;

  /// No description provided for @steamVersionSnapshot.
  ///
  /// In en, this message translates to:
  /// **'Historical snapshot {date}'**
  String steamVersionSnapshot(String date);

  /// No description provided for @supportAuthor.
  ///
  /// In en, this message translates to:
  /// **'Support the author'**
  String get supportAuthor;

  /// No description provided for @supportAuthorThanks.
  ///
  /// In en, this message translates to:
  /// **'Buy me a coffee. Thank you for supporting FlSteamLua.'**
  String get supportAuthorThanks;

  /// No description provided for @feedbackGroup.
  ///
  /// In en, this message translates to:
  /// **'Join the feedback group'**
  String get feedbackGroup;

  /// No description provided for @feedbackGroupHint.
  ///
  /// In en, this message translates to:
  /// **'Search for this group number in QQ to join and share feedback.'**
  String get feedbackGroupHint;

  /// No description provided for @copyGroupNumber.
  ///
  /// In en, this message translates to:
  /// **'Copy group number'**
  String get copyGroupNumber;

  /// No description provided for @groupNumberCopied.
  ///
  /// In en, this message translates to:
  /// **'Group number copied'**
  String get groupNumberCopied;

  /// No description provided for @wechatPay.
  ///
  /// In en, this message translates to:
  /// **'WeChat Pay'**
  String get wechatPay;

  /// No description provided for @alipay.
  ///
  /// In en, this message translates to:
  /// **'Alipay'**
  String get alipay;

  /// No description provided for @availableUpdates.
  ///
  /// In en, this message translates to:
  /// **'Available updates'**
  String get availableUpdates;

  /// No description provided for @applicationUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'FlSteamLua {version} is available'**
  String applicationUpdateAvailable(String version);

  /// No description provided for @kernelUpdateNotification.
  ///
  /// In en, this message translates to:
  /// **'Kernel {version} is available'**
  String kernelUpdateNotification(String version);

  /// No description provided for @viewChangelogHistory.
  ///
  /// In en, this message translates to:
  /// **'View changelog history'**
  String get viewChangelogHistory;

  /// No description provided for @gamePatches.
  ///
  /// In en, this message translates to:
  /// **'Game patches'**
  String get gamePatches;

  /// No description provided for @acquirePatches.
  ///
  /// In en, this message translates to:
  /// **'Get patches'**
  String get acquirePatches;

  /// No description provided for @localPatches.
  ///
  /// In en, this message translates to:
  /// **'Local patches'**
  String get localPatches;

  /// No description provided for @launchPatches.
  ///
  /// In en, this message translates to:
  /// **'Launch patches'**
  String get launchPatches;

  /// No description provided for @patchCatalogSource.
  ///
  /// In en, this message translates to:
  /// **'Patch catalog'**
  String get patchCatalogSource;

  /// No description provided for @patchSource.
  ///
  /// In en, this message translates to:
  /// **'Patch source'**
  String get patchSource;

  /// No description provided for @patchRelatedTools.
  ///
  /// In en, this message translates to:
  /// **'Related tools'**
  String get patchRelatedTools;

  /// No description provided for @patchUnbound.
  ///
  /// In en, this message translates to:
  /// **'Unbound'**
  String get patchUnbound;

  /// No description provided for @patchBindConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Bind “{patch}” to {game} (AppID {appId})? Verify the source instructions before choosing a game.'**
  String patchBindConfirmation(String patch, String game, String appId);

  /// No description provided for @patchImport.
  ///
  /// In en, this message translates to:
  /// **'Import package'**
  String get patchImport;

  /// No description provided for @patchRemoveDownload.
  ///
  /// In en, this message translates to:
  /// **'Remove download'**
  String get patchRemoveDownload;

  /// No description provided for @patchRemoveDownloadConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Remove this managed download? Installed files and their restore snapshots are kept.'**
  String get patchRemoveDownloadConfirmation;

  /// No description provided for @patchNotDirectlyInstallable.
  ///
  /// In en, this message translates to:
  /// **'This file can be downloaded and managed, but cannot be installed directly.'**
  String get patchNotDirectlyInstallable;

  /// No description provided for @patchNoGameDownloads.
  ///
  /// In en, this message translates to:
  /// **'Choose a game to browse its catalog. Local and unbound downloads remain available in Local patches.'**
  String get patchNoGameDownloads;

  /// No description provided for @patchCatalogFailed.
  ///
  /// In en, this message translates to:
  /// **'The patch catalog could not be loaded.'**
  String get patchCatalogFailed;

  /// No description provided for @patchTargetBuild.
  ///
  /// In en, this message translates to:
  /// **'Patch target build'**
  String get patchTargetBuild;

  /// No description provided for @patchUnknownCompatibility.
  ///
  /// In en, this message translates to:
  /// **'Compatibility unknown — confirm the package is suitable for this game.'**
  String get patchUnknownCompatibility;

  /// No description provided for @patchArchiveRoot.
  ///
  /// In en, this message translates to:
  /// **'Package root'**
  String get patchArchiveRoot;

  /// No description provided for @patchArchiveRootHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to preserve package paths. Online fixes match the installation folder using existing game files.'**
  String get patchArchiveRootHint;

  /// No description provided for @patchInstallOptions.
  ///
  /// In en, this message translates to:
  /// **'Installation options'**
  String get patchInstallOptions;

  /// No description provided for @patchPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview file changes'**
  String get patchPreview;

  /// No description provided for @patchPathMapping.
  ///
  /// In en, this message translates to:
  /// **'{source} → {target}'**
  String patchPathMapping(String source, String target);

  /// No description provided for @patchPackageRoot.
  ///
  /// In en, this message translates to:
  /// **'Package root'**
  String get patchPackageRoot;

  /// No description provided for @patchWillRemoveFiles.
  ///
  /// In en, this message translates to:
  /// **'Files to remove'**
  String get patchWillRemoveFiles;

  /// No description provided for @patchWillRestoreFiles.
  ///
  /// In en, this message translates to:
  /// **'Files to restore'**
  String get patchWillRestoreFiles;

  /// No description provided for @patchWillReapplyFiles.
  ///
  /// In en, this message translates to:
  /// **'Files restored from other patches'**
  String get patchWillReapplyFiles;

  /// No description provided for @patchWillPreserveFiles.
  ///
  /// In en, this message translates to:
  /// **'Modified files to keep'**
  String get patchWillPreserveFiles;

  /// No description provided for @patchAffectedInstallations.
  ///
  /// In en, this message translates to:
  /// **'Affected installed patches'**
  String get patchAffectedInstallations;

  /// No description provided for @patchRestoreIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Some files were kept because their original backups are missing, they were modified, or the game build changed. Verify game files if originals still need to be restored.'**
  String get patchRestoreIncomplete;

  /// No description provided for @patchRecoveryRequired.
  ///
  /// In en, this message translates to:
  /// **'Patch recovery needs attention'**
  String get patchRecoveryRequired;

  /// No description provided for @patchRecoveryRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry recovery'**
  String get patchRecoveryRetry;

  /// No description provided for @patchAlreadyInstalled.
  ///
  /// In en, this message translates to:
  /// **'This package version is already installed.'**
  String get patchAlreadyInstalled;

  /// No description provided for @patchTargetChanged.
  ///
  /// In en, this message translates to:
  /// **'The target game changed. Create a new preview before installing.'**
  String get patchTargetChanged;

  /// No description provided for @patchDownloadedForGame.
  ///
  /// In en, this message translates to:
  /// **'{game} · AppID {appId}'**
  String patchDownloadedForGame(String game, String appId);

  /// No description provided for @patchOnlineFixBindingNotice.
  ///
  /// In en, this message translates to:
  /// **'Confirm the selected game name, AppID and patch version before installation.'**
  String get patchOnlineFixBindingNotice;

  /// No description provided for @goldbergDeploymentTargets.
  ///
  /// In en, this message translates to:
  /// **'Goldberg deployment targets'**
  String get goldbergDeploymentTargets;

  /// No description provided for @goldbergConfigurationLocation.
  ///
  /// In en, this message translates to:
  /// **'Configuration location'**
  String get goldbergConfigurationLocation;

  /// No description provided for @goldbergRestoreConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Restore configuration'**
  String get goldbergRestoreConfiguration;

  /// No description provided for @goldbergRestoreConfigurationConfirm.
  ///
  /// In en, this message translates to:
  /// **'Restore the configuration files to their state before editing with FlSteamLua?'**
  String get goldbergRestoreConfigurationConfirm;

  /// No description provided for @goldbergDeployedVersion.
  ///
  /// In en, this message translates to:
  /// **'Deployed: {version}'**
  String goldbergDeployedVersion(String version);

  /// No description provided for @goldbergCachedVersion.
  ///
  /// In en, this message translates to:
  /// **'Downloaded: {version}'**
  String goldbergCachedVersion(String version);

  /// No description provided for @goldbergSelectTarget.
  ///
  /// In en, this message translates to:
  /// **'Choose the Steam API directory to configure.'**
  String get goldbergSelectTarget;

  /// No description provided for @goldbergNoDeployment.
  ///
  /// In en, this message translates to:
  /// **'Not deployed to this game'**
  String get goldbergNoDeployment;

  /// No description provided for @goldbergPreviewDeployment.
  ///
  /// In en, this message translates to:
  /// **'Preview deployment'**
  String get goldbergPreviewDeployment;

  /// No description provided for @goldbergNoApiFiles.
  ///
  /// In en, this message translates to:
  /// **'No Steam API DLLs found in this game directory.'**
  String get goldbergNoApiFiles;

  /// No description provided for @goldbergInvalidIds.
  ///
  /// In en, this message translates to:
  /// **'Enter positive DLC and depot IDs separated by commas or spaces.'**
  String get goldbergInvalidIds;

  /// No description provided for @goldbergInvalidJsonDefinitions.
  ///
  /// In en, this message translates to:
  /// **'Achievements and stats must be arrays; items and default_items must be JSON objects.'**
  String get goldbergInvalidJsonDefinitions;

  /// No description provided for @patchOnlineFixSource.
  ///
  /// In en, this message translates to:
  /// **'OnlineFix'**
  String get patchOnlineFixSource;

  /// No description provided for @cloudPluginRepository.
  ///
  /// In en, this message translates to:
  /// **'Update repository'**
  String get cloudPluginRepository;

  /// No description provided for @cloudPluginUpstream.
  ///
  /// In en, this message translates to:
  /// **'Upstream'**
  String get cloudPluginUpstream;

  /// No description provided for @cloudPluginCommunity.
  ///
  /// In en, this message translates to:
  /// **'760 enabled fork'**
  String get cloudPluginCommunity;

  /// No description provided for @cloudPluginRepositoryHint.
  ///
  /// In en, this message translates to:
  /// **'GitHub owner/repository or GitHub/Gitee HTTPS URL'**
  String get cloudPluginRepositoryHint;

  /// No description provided for @cloudPluginSource.
  ///
  /// In en, this message translates to:
  /// **'Installed from'**
  String get cloudPluginSource;

  /// No description provided for @cloudPluginHash.
  ///
  /// In en, this message translates to:
  /// **'SHA256'**
  String get cloudPluginHash;

  /// No description provided for @cloudPluginReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace the installed plugin?'**
  String get cloudPluginReplace;

  /// No description provided for @cloudGameLabel.
  ///
  /// In en, this message translates to:
  /// **'App {appId}'**
  String cloudGameLabel(int appId);

  /// No description provided for @cloudStatsSummary.
  ///
  /// In en, this message translates to:
  /// **'{playtime} · {unlocked}/{total} achievements'**
  String cloudStatsSummary(String playtime, int unlocked, int total);

  /// No description provided for @cloudStatsRecentPlaytime.
  ///
  /// In en, this message translates to:
  /// **'Last two weeks: {playtime}'**
  String cloudStatsRecentPlaytime(String playtime);

  /// No description provided for @cloudStatsAchievementsCount.
  ///
  /// In en, this message translates to:
  /// **'Achievements ({count})'**
  String cloudStatsAchievementsCount(int count);

  /// No description provided for @cloudStatsValuesCount.
  ///
  /// In en, this message translates to:
  /// **'Statistics ({count})'**
  String cloudStatsValuesCount(int count);

  /// No description provided for @cloudStatsEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'This storage has no playtime, achievement or statistics records uploaded by CloudRedirect yet.'**
  String get cloudStatsEmptyHint;

  /// No description provided for @cloudStatsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load cloud statistics'**
  String get cloudStatsLoadFailed;

  /// No description provided for @cloudStatsNoAchievements.
  ///
  /// In en, this message translates to:
  /// **'No cloud achievement records for this game'**
  String get cloudStatsNoAchievements;

  /// No description provided for @cloudStatsNoValues.
  ///
  /// In en, this message translates to:
  /// **'No cloud statistic values for this game'**
  String get cloudStatsNoValues;

  /// No description provided for @cloudRemoteStats.
  ///
  /// In en, this message translates to:
  /// **'Cloud stats'**
  String get cloudRemoteStats;

  /// No description provided for @cloudRemoteMigration.
  ///
  /// In en, this message translates to:
  /// **'Storage migration'**
  String get cloudRemoteMigration;

  /// No description provided for @cloudMigrationScanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning source games'**
  String get cloudMigrationScanning;

  /// No description provided for @cloudMigrationPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing migration preview'**
  String get cloudMigrationPreparing;

  /// No description provided for @cloudMigrationChooseStorage.
  ///
  /// In en, this message translates to:
  /// **'Choose storage'**
  String get cloudMigrationChooseStorage;

  /// No description provided for @cloudMigrationSwap.
  ///
  /// In en, this message translates to:
  /// **'Swap source and destination'**
  String get cloudMigrationSwap;

  /// No description provided for @cloudMigrationStart.
  ///
  /// In en, this message translates to:
  /// **'Start migration'**
  String get cloudMigrationStart;

  /// No description provided for @cloudMigrationComplete.
  ///
  /// In en, this message translates to:
  /// **'Migration complete'**
  String get cloudMigrationComplete;

  /// No description provided for @cloudMigrationPartial.
  ///
  /// In en, this message translates to:
  /// **'Migration finished with errors'**
  String get cloudMigrationPartial;

  /// No description provided for @cloudMigrationPreserveSource.
  ///
  /// In en, this message translates to:
  /// **'Source data stays in place. Enable the destination explicitly after migration.'**
  String get cloudMigrationPreserveSource;

  /// No description provided for @cloudMigrationBack.
  ///
  /// In en, this message translates to:
  /// **'Back to game selection'**
  String get cloudMigrationBack;

  /// No description provided for @cloudMigrationNeedStorages.
  ///
  /// In en, this message translates to:
  /// **'Configure at least two storages to migrate'**
  String get cloudMigrationNeedStorages;

  /// No description provided for @cloudMigrationNoSourceData.
  ///
  /// In en, this message translates to:
  /// **'No game data found in the source storage'**
  String get cloudMigrationNoSourceData;

  /// No description provided for @cloudMigrationScanFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not scan source games'**
  String get cloudMigrationScanFailed;

  /// No description provided for @cloudMigrationProgressCount.
  ///
  /// In en, this message translates to:
  /// **'{done} / {total} files processed'**
  String cloudMigrationProgressCount(int done, int total);

  /// No description provided for @cloudMigrationTransfer.
  ///
  /// In en, this message translates to:
  /// **'Transferred {size} · {speed}/s'**
  String cloudMigrationTransfer(String size, String speed);

  /// No description provided for @cloudMigrationEta.
  ///
  /// In en, this message translates to:
  /// **'About {seconds} seconds remaining'**
  String cloudMigrationEta(int seconds);

  /// No description provided for @cloudMigrationPreviewSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} files · {size}'**
  String cloudMigrationPreviewSummary(int count, String size);

  /// No description provided for @cloudRemoteAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get cloudRemoteAccount;

  /// No description provided for @cloudRemoteUnlockTime.
  ///
  /// In en, this message translates to:
  /// **'Unlock time'**
  String get cloudRemoteUnlockTime;

  /// No description provided for @cloudRemoteFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get cloudRemoteFailed;

  /// No description provided for @cloudRemoteSource.
  ///
  /// In en, this message translates to:
  /// **'Source storage'**
  String get cloudRemoteSource;

  /// No description provided for @cloudRemoteDestination.
  ///
  /// In en, this message translates to:
  /// **'Destination storage'**
  String get cloudRemoteDestination;

  /// No description provided for @cloudRemotePreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get cloudRemotePreview;

  /// No description provided for @cloudRemoteConflicts.
  ///
  /// In en, this message translates to:
  /// **'Conflicts'**
  String get cloudRemoteConflicts;

  /// No description provided for @cloudRemoteSameContent.
  ///
  /// In en, this message translates to:
  /// **'Identical'**
  String get cloudRemoteSameContent;

  /// No description provided for @cloudRemoteCopying.
  ///
  /// In en, this message translates to:
  /// **'Copying'**
  String get cloudRemoteCopying;

  /// No description provided for @cloudRemoteActivateDestination.
  ///
  /// In en, this message translates to:
  /// **'Activate destination storage'**
  String get cloudRemoteActivateDestination;

  /// No description provided for @cloudRemoteRetryFailed.
  ///
  /// In en, this message translates to:
  /// **'Retry failed items'**
  String get cloudRemoteRetryFailed;

  /// No description provided for @cloudRemoteBackup.
  ///
  /// In en, this message translates to:
  /// **'Conflict backup'**
  String get cloudRemoteBackup;

  /// No description provided for @cloudRemoteStatsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No cloud statistics found'**
  String get cloudRemoteStatsEmpty;

  /// No description provided for @cloudRemoteFilesToCopy.
  ///
  /// In en, this message translates to:
  /// **'Files to copy'**
  String get cloudRemoteFilesToCopy;

  /// No description provided for @cloudRemoteConflictsNeedReview.
  ///
  /// In en, this message translates to:
  /// **'Conflicting files will be backed up before replacement'**
  String get cloudRemoteConflictsNeedReview;

  /// No description provided for @cloudRemoteProgress.
  ///
  /// In en, this message translates to:
  /// **'Migration progress'**
  String get cloudRemoteProgress;

  /// No description provided for @cloud760Mode.
  ///
  /// In en, this message translates to:
  /// **'Steam Cloud 760'**
  String get cloud760Mode;

  /// No description provided for @cloud760StorageDescription.
  ///
  /// In en, this message translates to:
  /// **'Managed AppID 760 files use the signed-in Steam account.'**
  String get cloud760StorageDescription;

  /// No description provided for @cloud760OAuthUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Steam 760 uses the signed-in Steam account.'**
  String get cloud760OAuthUnavailable;

  /// No description provided for @cloud760DirectManagement.
  ///
  /// In en, this message translates to:
  /// **'Use the Steam 760 file manager for this storage.'**
  String get cloud760DirectManagement;

  /// No description provided for @cloud760AccountChanged.
  ///
  /// In en, this message translates to:
  /// **'The signed-in Steam account changed. Refresh the save list before continuing.'**
  String get cloud760AccountChanged;

  /// No description provided for @cloud760Title.
  ///
  /// In en, this message translates to:
  /// **'Steam Cloud 760 files'**
  String get cloud760Title;

  /// No description provided for @cloud760Connect.
  ///
  /// In en, this message translates to:
  /// **'Connect / refresh'**
  String get cloud760Connect;

  /// No description provided for @cloud760Search.
  ///
  /// In en, this message translates to:
  /// **'Search games, AppIDs or file paths'**
  String get cloud760Search;

  /// No description provided for @cloud760OtherFiles.
  ///
  /// In en, this message translates to:
  /// **'Other files'**
  String get cloud760OtherFiles;

  /// No description provided for @cloud760GameFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter by game'**
  String get cloud760GameFilter;

  /// No description provided for @cloud760AllGames.
  ///
  /// In en, this message translates to:
  /// **'All files'**
  String get cloud760AllGames;

  /// No description provided for @cloud760Game.
  ///
  /// In en, this message translates to:
  /// **'AppID {appId}'**
  String cloud760Game(int appId);

  /// No description provided for @cloud760ClearGame.
  ///
  /// In en, this message translates to:
  /// **'Clear one game'**
  String get cloud760ClearGame;

  /// No description provided for @cloud760ClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all 760 files'**
  String get cloud760ClearAll;

  /// No description provided for @cloud760DeleteSelected.
  ///
  /// In en, this message translates to:
  /// **'Delete selected files'**
  String get cloud760DeleteSelected;

  /// No description provided for @cloud760Target.
  ///
  /// In en, this message translates to:
  /// **'Steam Cloud AppID'**
  String get cloud760Target;

  /// No description provided for @cloud760FileDetails.
  ///
  /// In en, this message translates to:
  /// **'File details'**
  String get cloud760FileDetails;

  /// No description provided for @cloud760Persisted.
  ///
  /// In en, this message translates to:
  /// **'Saved to the cloud'**
  String get cloud760Persisted;

  /// No description provided for @cloud760Yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get cloud760Yes;

  /// No description provided for @cloud760No.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get cloud760No;

  /// No description provided for @cloud760SharedQuota.
  ///
  /// In en, this message translates to:
  /// **'Shared AppID 760 quota'**
  String get cloud760SharedQuota;

  /// No description provided for @cloud760QuotaUsage.
  ///
  /// In en, this message translates to:
  /// **'{used} used / {total}'**
  String cloud760QuotaUsage(String used, String total);

  /// No description provided for @cloud760Selection.
  ///
  /// In en, this message translates to:
  /// **'{selected} selected / {total} visible files'**
  String cloud760Selection(int selected, int total);

  /// No description provided for @cloud760InventoryHint.
  ///
  /// In en, this message translates to:
  /// **'Files and quota come from Steam Cloud. All game namespaces share the AppID 760 quota.'**
  String get cloud760InventoryHint;

  /// No description provided for @cloud760DeleteWarning.
  ///
  /// In en, this message translates to:
  /// **'These files will be deleted from Steam Cloud. Check the selected files before continuing. This action cannot be undone.'**
  String get cloud760DeleteWarning;

  /// No description provided for @cloud760ClearAllWarning.
  ///
  /// In en, this message translates to:
  /// **'Delete every AppID 760 file from Steam Cloud, including screenshots, legacy files and files outside st/<AppID>/. This action cannot be undone.'**
  String get cloud760ClearAllWarning;

  /// No description provided for @cloud760Accepted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get cloud760Accepted;

  /// No description provided for @cloud760AcceptedHint.
  ///
  /// In en, this message translates to:
  /// **'Steam Cloud has confirmed deletion of successful entries. Refresh the list to see the latest files.'**
  String get cloud760AcceptedHint;

  /// No description provided for @cloud760DeleteResult.
  ///
  /// In en, this message translates to:
  /// **'{accepted} deleted · {failed} failed'**
  String cloud760DeleteResult(int accepted, int failed);

  /// No description provided for @cloud760DeletionResults.
  ///
  /// In en, this message translates to:
  /// **'Deletion results'**
  String get cloud760DeletionResults;

  /// No description provided for @cloud760OpenConsole.
  ///
  /// In en, this message translates to:
  /// **'Open Steam console'**
  String get cloud760OpenConsole;

  /// No description provided for @cloud760CopyCommand.
  ///
  /// In en, this message translates to:
  /// **'Copy cloud_sync_up 760'**
  String get cloud760CopyCommand;

  /// No description provided for @cloud760CommandCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied cloud_sync_up 760'**
  String get cloud760CommandCopied;

  /// No description provided for @cloud760ConsoleFailed.
  ///
  /// In en, this message translates to:
  /// **'Steam console could not be opened.'**
  String get cloud760ConsoleFailed;

  /// No description provided for @cloud760SteamRequired.
  ///
  /// In en, this message translates to:
  /// **'Start Steam and sign in before connecting to AppID 760.'**
  String get cloud760SteamRequired;

  /// No description provided for @cloud760Unsupported.
  ///
  /// In en, this message translates to:
  /// **'The installed CloudRedirect plugin does not support Steam 760 synchronization.'**
  String get cloud760Unsupported;

  /// No description provided for @cloud760Connecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to Steam Cloud 760'**
  String get cloud760Connecting;

  /// No description provided for @cloud760OperationFailed.
  ///
  /// In en, this message translates to:
  /// **'Steam Cloud 760 operation failed: {error}'**
  String cloud760OperationFailed(String error);

  /// No description provided for @cloudParentalSettings.
  ///
  /// In en, this message translates to:
  /// **'Family settings'**
  String get cloudParentalSettings;

  /// No description provided for @cloudUploadBuffer.
  ///
  /// In en, this message translates to:
  /// **'Google Drive upload buffer (MiB)'**
  String get cloudUploadBuffer;

  /// No description provided for @cloudUploadBufferHint.
  ///
  /// In en, this message translates to:
  /// **'Saved with this Google Drive storage, from 24 to 64 MiB. Applies after enabling this storage and restarting Steam. Increasing it can cause large save uploads to fail.'**
  String get cloudUploadBufferHint;

  /// No description provided for @cloudParentalBypass.
  ///
  /// In en, this message translates to:
  /// **'Override family playtime limits'**
  String get cloudParentalBypass;

  /// No description provided for @cloudParentalIgnore.
  ///
  /// In en, this message translates to:
  /// **'Ignore family playtime accounting'**
  String get cloudParentalIgnore;

  /// No description provided for @cloudUploadBufferInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a Google Drive upload buffer from 24 to 64 MiB.'**
  String get cloudUploadBufferInvalid;

  /// No description provided for @cloudChangeNumber.
  ///
  /// In en, this message translates to:
  /// **'Change number'**
  String get cloudChangeNumber;

  /// No description provided for @cloudRootTokens.
  ///
  /// In en, this message translates to:
  /// **'Root tokens'**
  String get cloudRootTokens;

  /// No description provided for @cloudFileTokens.
  ///
  /// In en, this message translates to:
  /// **'File tokens'**
  String get cloudFileTokens;

  /// No description provided for @cloudRecoveryTitle.
  ///
  /// In en, this message translates to:
  /// **'Cloud and plugin recovery'**
  String get cloudRecoveryTitle;

  /// No description provided for @cloudMigrationBackups.
  ///
  /// In en, this message translates to:
  /// **'Migration replacement backups'**
  String get cloudMigrationBackups;

  /// No description provided for @cloudPluginBackups.
  ///
  /// In en, this message translates to:
  /// **'Plugin recovery backups'**
  String get cloudPluginBackups;

  /// No description provided for @cloudRecoveryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No recovery backups'**
  String get cloudRecoveryEmpty;

  /// No description provided for @cloudRecoveryRemoveFile.
  ///
  /// In en, this message translates to:
  /// **'Restore absence (delete the current file)'**
  String get cloudRecoveryRemoveFile;

  /// No description provided for @cloudMigrationRecoveryScope.
  ///
  /// In en, this message translates to:
  /// **'Restore only the listed files to the recorded storage target. Other migrated files are kept. Current contents are backed up first so this recovery can be undone from this list.'**
  String get cloudMigrationRecoveryScope;

  /// No description provided for @cloudPluginRecoveryScope.
  ///
  /// In en, this message translates to:
  /// **'Restore the plugin file, its installation record and enabled state. Current storage selection and credentials are preserved. The current plugin state is backed up first.'**
  String get cloudPluginRecoveryScope;

  /// No description provided for @cloudRecoveryLegacyPlugin.
  ///
  /// In en, this message translates to:
  /// **'This older DLL backup has no recorded installation path or version. Restore it to the current plugin path below? The installation record will be cleared and the plugin kept disabled until you review and enable it.'**
  String get cloudRecoveryLegacyPlugin;

  /// No description provided for @kernelRecoveryHistory.
  ///
  /// In en, this message translates to:
  /// **'Kernel data recovery'**
  String get kernelRecoveryHistory;

  /// No description provided for @kernelRecoveryResidual.
  ///
  /// In en, this message translates to:
  /// **'Residual cleanup backup'**
  String get kernelRecoveryResidual;

  /// No description provided for @kernelRecoveryInstallation.
  ///
  /// In en, this message translates to:
  /// **'Installation target backup'**
  String get kernelRecoveryInstallation;

  /// No description provided for @kernelRecoveryBeforeRestore.
  ///
  /// In en, this message translates to:
  /// **'Before recovery'**
  String get kernelRecoveryBeforeRestore;

  /// No description provided for @kernelRecoveryRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore kernel data'**
  String get kernelRecoveryRestore;

  /// No description provided for @kernelRecoveryChooseTarget.
  ///
  /// In en, this message translates to:
  /// **'Select recovery target'**
  String get kernelRecoveryChooseTarget;

  /// No description provided for @kernelRecoveryOldBackup.
  ///
  /// In en, this message translates to:
  /// **'This older backup does not record its original directory. Select the target and review the affected files.'**
  String get kernelRecoveryOldBackup;

  /// No description provided for @kernelRecoveryConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Recovery replaces the files or directories listed below and saves their current contents first. Steam must be stopped. Installation backups restore only the listed data without changing the installation mode.'**
  String get kernelRecoveryConfirmation;

  /// No description provided for @kernelRecoveryAffectedFiles.
  ///
  /// In en, this message translates to:
  /// **'Paths to restore or replace'**
  String get kernelRecoveryAffectedFiles;

  /// No description provided for @kernelRecoveryInvalidBackup.
  ///
  /// In en, this message translates to:
  /// **'The backup contents or paths are invalid and cannot be restored.'**
  String get kernelRecoveryInvalidBackup;

  /// No description provided for @kernelRecoveryTargetMismatch.
  ///
  /// In en, this message translates to:
  /// **'The backup target does not match the configured Steam or kernel directory. Check the installation directory first.'**
  String get kernelRecoveryTargetMismatch;

  /// No description provided for @kernelRecoveryTargetChanged.
  ///
  /// In en, this message translates to:
  /// **'The backup or target files changed after the preview. Preview the recovery again.'**
  String get kernelRecoveryTargetChanged;

  /// No description provided for @kernelRecoveryEmpty.
  ///
  /// In en, this message translates to:
  /// **'This backup contains no files to restore.'**
  String get kernelRecoveryEmpty;

  /// No description provided for @fileRecoveryTitle.
  ///
  /// In en, this message translates to:
  /// **'Lua and imported-file backups'**
  String get fileRecoveryTitle;

  /// No description provided for @fileRecoveryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No content backups'**
  String get fileRecoveryEmpty;

  /// No description provided for @fileRecoveryChooseTarget.
  ///
  /// In en, this message translates to:
  /// **'Choose recovery destination'**
  String get fileRecoveryChooseTarget;

  /// No description provided for @fileRecoveryMissingTarget.
  ///
  /// In en, this message translates to:
  /// **'Choose the original destination before restoring'**
  String get fileRecoveryMissingTarget;

  /// No description provided for @fileRecoverySource.
  ///
  /// In en, this message translates to:
  /// **'Backup file'**
  String get fileRecoverySource;

  /// No description provided for @fileRecoveryTarget.
  ///
  /// In en, this message translates to:
  /// **'Recovery destination'**
  String get fileRecoveryTarget;

  /// No description provided for @fileRecoveryRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore file backup'**
  String get fileRecoveryRestore;

  /// No description provided for @fileRecoveryRestored.
  ///
  /// In en, this message translates to:
  /// **'File restored and library refreshed.'**
  String get fileRecoveryRestored;

  /// No description provided for @fileRecoveryRestoreConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Restore this file to the destination below? The current file will be backed up before replacement. Steam must be closed.'**
  String get fileRecoveryRestoreConfirmation;

  /// No description provided for @fileRecoveryLuaEdit.
  ///
  /// In en, this message translates to:
  /// **'Before editing Lua'**
  String get fileRecoveryLuaEdit;

  /// No description provided for @fileRecoveryContentImport.
  ///
  /// In en, this message translates to:
  /// **'Before importing content'**
  String get fileRecoveryContentImport;

  /// No description provided for @fileRecoveryBeforeRestore.
  ///
  /// In en, this message translates to:
  /// **'Before recovery'**
  String get fileRecoveryBeforeRestore;

  /// No description provided for @fileRecoveryLuaTools.
  ///
  /// In en, this message translates to:
  /// **'Before changing Lua content'**
  String get fileRecoveryLuaTools;

  /// No description provided for @fileRecoveryDlcAnalysis.
  ///
  /// In en, this message translates to:
  /// **'Before adding DLC'**
  String get fileRecoveryDlcAnalysis;

  /// No description provided for @fileRecoveryLegacy.
  ///
  /// In en, this message translates to:
  /// **'Destination not recorded'**
  String get fileRecoveryLegacy;

  /// No description provided for @openSteamConsole.
  ///
  /// In en, this message translates to:
  /// **'Open Steam console'**
  String get openSteamConsole;

  /// No description provided for @copyLuaDownloadCommands.
  ///
  /// In en, this message translates to:
  /// **'Copy download commands'**
  String get copyLuaDownloadCommands;

  /// No description provided for @luaDownloadCommandsCopied.
  ///
  /// In en, this message translates to:
  /// **'Download commands copied. Paste them into the Steam console to run.'**
  String get luaDownloadCommandsCopied;

  /// No description provided for @luaDownloadCommandsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This Lua has no valid manifest versions to generate download commands.'**
  String get luaDownloadCommandsUnavailable;

  /// No description provided for @validateGameFiles.
  ///
  /// In en, this message translates to:
  /// **'Verify game files'**
  String get validateGameFiles;

  /// No description provided for @gameValidationConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Ask Steam to verify the game files for {gameName}. Steam will check files against the currently active manifests and download the required content, including shared runtimes when needed. View verification and download progress in Steam.'**
  String gameValidationConfirmation(String gameName);

  /// No description provided for @gameValidationRequested.
  ///
  /// In en, this message translates to:
  /// **'Game file verification requested for {gameName}. View progress in Steam.'**
  String gameValidationRequested(String gameName);

  /// No description provided for @gameValidationExitFirst.
  ///
  /// In en, this message translates to:
  /// **'{gameName} is running. Exit the game before verifying its files.'**
  String gameValidationExitFirst(String gameName);

  /// No description provided for @gameValidationNotInstalled.
  ///
  /// In en, this message translates to:
  /// **'No local installation was found for {gameName}. Its game files cannot be verified.'**
  String gameValidationNotInstalled(String gameName);

  /// No description provided for @luaValidationRequested.
  ///
  /// In en, this message translates to:
  /// **'Lua saved for {gameName}. Steam has been asked to verify game files against the current manifests. View progress in Steam.'**
  String luaValidationRequested(String gameName);

  /// No description provided for @luaValidationSkippedRunning.
  ///
  /// In en, this message translates to:
  /// **'Lua saved for {gameName}. The game is running. After exiting, select Verify game files from its context menu.'**
  String luaValidationSkippedRunning(String gameName);

  /// No description provided for @luaValidationSkippedKernelUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Lua saved for {gameName}. Automatic verification was skipped because the kernel is not enabled. Enable the kernel, then select Verify game files from the game\'s context menu.'**
  String luaValidationSkippedKernelUnavailable(String gameName);

  /// No description provided for @luaValidationFailed.
  ///
  /// In en, this message translates to:
  /// **'Lua saved for {gameName}, but the Steam verification request failed. Retry with Verify game files in its context menu.'**
  String luaValidationFailed(String gameName);

  /// No description provided for @patchExecutableFiles.
  ///
  /// In en, this message translates to:
  /// **'Executable files'**
  String get patchExecutableFiles;

  /// No description provided for @patchExecutableSelectionHint.
  ///
  /// In en, this message translates to:
  /// **'Select an EXE to use the patch version; clear it to keep the current file.'**
  String get patchExecutableSelectionHint;

  /// No description provided for @patchExecutableSizes.
  ///
  /// In en, this message translates to:
  /// **'Current: {currentSize} · Patch: {patchSize}'**
  String patchExecutableSizes(String currentSize, String patchSize);

  /// No description provided for @patchExecutableMissing.
  ///
  /// In en, this message translates to:
  /// **'No local file'**
  String get patchExecutableMissing;

  /// No description provided for @patchExecutablePreserved.
  ///
  /// In en, this message translates to:
  /// **'Keep current file'**
  String get patchExecutablePreserved;

  /// No description provided for @patchExecutableDeploy.
  ///
  /// In en, this message translates to:
  /// **'Use patch file'**
  String get patchExecutableDeploy;

  /// No description provided for @patchExecutableSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skip this file'**
  String get patchExecutableSkipped;

  /// No description provided for @patchOtherFilesSummary.
  ///
  /// In en, this message translates to:
  /// **'Other files'**
  String get patchOtherFilesSummary;

  /// No description provided for @patchManageFiles.
  ///
  /// In en, this message translates to:
  /// **'Manage files'**
  String get patchManageFiles;

  /// No description provided for @patchRepairInstall.
  ///
  /// In en, this message translates to:
  /// **'Repair installation'**
  String get patchRepairInstall;

  /// No description provided for @patchInstallSummary.
  ///
  /// In en, this message translates to:
  /// **'Wrote {written} files; kept {preserved} files.'**
  String patchInstallSummary(String written, String preserved);

  /// No description provided for @patchFileStatePatched.
  ///
  /// In en, this message translates to:
  /// **'Matches patch'**
  String get patchFileStatePatched;

  /// No description provided for @patchFileStateOriginal.
  ///
  /// In en, this message translates to:
  /// **'Matches pre-install file'**
  String get patchFileStateOriginal;

  /// No description provided for @patchFileStateModified.
  ///
  /// In en, this message translates to:
  /// **'Modified externally'**
  String get patchFileStateModified;

  /// No description provided for @patchFileStateMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing file'**
  String get patchFileStateMissing;

  /// No description provided for @patchFileStatePreserved.
  ///
  /// In en, this message translates to:
  /// **'Kept by your choice'**
  String get patchFileStatePreserved;

  /// No description provided for @patchFileStateOverridden.
  ///
  /// In en, this message translates to:
  /// **'Managed by another patch'**
  String get patchFileStateOverridden;

  /// No description provided for @patchRestoreFile.
  ///
  /// In en, this message translates to:
  /// **'Restore pre-install state'**
  String get patchRestoreFile;

  /// No description provided for @patchReapplyFile.
  ///
  /// In en, this message translates to:
  /// **'Reapply patch file'**
  String get patchReapplyFile;

  /// No description provided for @patchRestoreFileConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Restore the pre-install contents of “{path}”. A patch-added file will be removed; an underlying patch will be restored if present. Reinstallation will keep this choice.'**
  String patchRestoreFileConfirmation(String path);

  /// No description provided for @patchReapplyFileConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Replace the current contents of “{path}” with the saved patch file and stop keeping this file unchanged.'**
  String patchReapplyFileConfirmation(String path);

  /// No description provided for @patchFileChanged.
  ///
  /// In en, this message translates to:
  /// **'The file and installation record were updated.'**
  String get patchFileChanged;

  /// No description provided for @patchNoManagedFiles.
  ///
  /// In en, this message translates to:
  /// **'No managed files'**
  String get patchNoManagedFiles;

  /// No description provided for @patchFilesInspectFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not inspect patch files'**
  String get patchFilesInspectFailed;

  /// No description provided for @sourceEnterVerificationCode.
  ///
  /// In en, this message translates to:
  /// **'Enter the verification code first.'**
  String get sourceEnterVerificationCode;

  /// No description provided for @sourceAuthorizationSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Content source authorized.'**
  String get sourceAuthorizationSucceeded;

  /// No description provided for @sourceRefreshVerification.
  ///
  /// In en, this message translates to:
  /// **'Refresh verification code link'**
  String get sourceRefreshVerification;

  /// No description provided for @sourceAuthorized.
  ///
  /// In en, this message translates to:
  /// **'Authorized'**
  String get sourceAuthorized;

  /// No description provided for @sourceAuthorizationRequired.
  ///
  /// In en, this message translates to:
  /// **'Authorization required'**
  String get sourceAuthorizationRequired;

  /// No description provided for @sourceAuthorizationExpiresAt.
  ///
  /// In en, this message translates to:
  /// **'Expires at {time}'**
  String sourceAuthorizationExpiresAt(String time);

  /// No description provided for @sourceVerificationHint.
  ///
  /// In en, this message translates to:
  /// **'Scan the code to get a verification code, then enter it below. If it expires, refresh the link and get a new code.'**
  String get sourceVerificationHint;

  /// No description provided for @sourceOpenVerification.
  ///
  /// In en, this message translates to:
  /// **'Open verification link'**
  String get sourceOpenVerification;

  /// No description provided for @sourceVerificationCode.
  ///
  /// In en, this message translates to:
  /// **'Verification code'**
  String get sourceVerificationCode;

  /// No description provided for @sourceVerificationCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Enter or paste the code'**
  String get sourceVerificationCodeHint;

  /// No description provided for @sourceVerificationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not load the verification link'**
  String get sourceVerificationUnavailable;

  /// No description provided for @sourceApiKey.
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get sourceApiKey;

  /// No description provided for @sourceApiKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Enter or paste the API key'**
  String get sourceApiKeyHint;

  /// No description provided for @sourceCookieLabel.
  ///
  /// In en, this message translates to:
  /// **'Cookie'**
  String get sourceCookieLabel;

  /// No description provided for @sourceCookieHint.
  ///
  /// In en, this message translates to:
  /// **'Enter or paste the website\'s complete Cookie header'**
  String get sourceCookieHint;

  /// No description provided for @sourceOpenAuthorizationWebsite.
  ///
  /// In en, this message translates to:
  /// **'Open authorization website'**
  String get sourceOpenAuthorizationWebsite;

  /// No description provided for @sourceBrowserAuthorize.
  ///
  /// In en, this message translates to:
  /// **'Authorize in browser'**
  String get sourceBrowserAuthorize;

  /// No description provided for @sourceBrowserAuthorizationHint.
  ///
  /// In en, this message translates to:
  /// **'Sign in and authorize this content source in your browser. Return here when finished; the result will be received automatically.'**
  String get sourceBrowserAuthorizationHint;

  /// No description provided for @sourceBrowserAuthorizationWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for browser authorization…'**
  String get sourceBrowserAuthorizationWaiting;

  /// No description provided for @sourceBrowserPortUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Local authorization port {port} is unavailable. Close the app using this port, then try again.'**
  String sourceBrowserPortUnavailable(int port);

  /// No description provided for @sourceBrowserOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the browser. Check your default browser and try again.'**
  String get sourceBrowserOpenFailed;

  /// No description provided for @sourceBrowserAuthorizationTimedOut.
  ///
  /// In en, this message translates to:
  /// **'Browser authorization timed out. Try again and complete sign-in in the browser.'**
  String get sourceBrowserAuthorizationTimedOut;

  /// No description provided for @chooseLocalGame.
  ///
  /// In en, this message translates to:
  /// **'Choose a local game'**
  String get chooseLocalGame;

  /// No description provided for @noLocalGamesForPicker.
  ///
  /// In en, this message translates to:
  /// **'No Lua library or installed games'**
  String get noLocalGamesForPicker;

  /// No description provided for @dashboardEditPanels.
  ///
  /// In en, this message translates to:
  /// **'Customize dashboard'**
  String get dashboardEditPanels;

  /// No description provided for @dashboardChooseGame.
  ///
  /// In en, this message translates to:
  /// **'Choose a game from your library'**
  String get dashboardChooseGame;

  /// No description provided for @dashboardNoActiveTasks.
  ///
  /// In en, this message translates to:
  /// **'No tasks running'**
  String get dashboardNoActiveTasks;

  /// No description provided for @dashboardAppId.
  ///
  /// In en, this message translates to:
  /// **'AppID {id}'**
  String dashboardAppId(String id);

  /// No description provided for @dashboardSourceErrors.
  ///
  /// In en, this message translates to:
  /// **'{count} failed'**
  String dashboardSourceErrors(int count);

  /// No description provided for @dashboardSourcesPending.
  ///
  /// In en, this message translates to:
  /// **'{count} need setup'**
  String dashboardSourcesPending(int count);

  /// No description provided for @dashboardEnableCloud.
  ///
  /// In en, this message translates to:
  /// **'Enable cloud saves'**
  String get dashboardEnableCloud;

  /// No description provided for @dashboardDisableCloud.
  ///
  /// In en, this message translates to:
  /// **'Disable cloud saves'**
  String get dashboardDisableCloud;

  /// No description provided for @openSteamDb.
  ///
  /// In en, this message translates to:
  /// **'Open SteamDB'**
  String get openSteamDb;

  /// No description provided for @openTicketRegistry.
  ///
  /// In en, this message translates to:
  /// **'Open ticket registry'**
  String get openTicketRegistry;

  /// No description provided for @openSteamStore.
  ///
  /// In en, this message translates to:
  /// **'Open Steam Store'**
  String get openSteamStore;

  /// No description provided for @clearTicketAuthorization.
  ///
  /// In en, this message translates to:
  /// **'Clear tickets'**
  String get clearTicketAuthorization;

  /// No description provided for @ticketClearDescription.
  ///
  /// In en, this message translates to:
  /// **'Clear this game\'s listed ticket values and old Lua ticket statements. An encrypted backup is saved first; restore it from Authorization tickets → Tools → Restore previous credentials.'**
  String get ticketClearDescription;

  /// No description provided for @ticketNothingToClear.
  ///
  /// In en, this message translates to:
  /// **'No tickets or cached identity to clear for this game.'**
  String get ticketNothingToClear;

  /// No description provided for @ticketCleared.
  ///
  /// In en, this message translates to:
  /// **'Tickets cleared. The previous credentials can be restored from the authorization page.'**
  String get ticketCleared;

  /// No description provided for @logsTitle.
  ///
  /// In en, this message translates to:
  /// **'Logs'**
  String get logsTitle;

  /// No description provided for @logsDescription.
  ///
  /// In en, this message translates to:
  /// **'Application, core and cloud-save plugin logs'**
  String get logsDescription;

  /// No description provided for @logsApplication.
  ///
  /// In en, this message translates to:
  /// **'Application'**
  String get logsApplication;

  /// No description provided for @logsTrace.
  ///
  /// In en, this message translates to:
  /// **'Trace'**
  String get logsTrace;

  /// No description provided for @logsDebug.
  ///
  /// In en, this message translates to:
  /// **'Debug'**
  String get logsDebug;

  /// No description provided for @logsInfo.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get logsInfo;

  /// No description provided for @logsWarning.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get logsWarning;

  /// No description provided for @logsError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get logsError;

  /// No description provided for @logsUnspecified.
  ///
  /// In en, this message translates to:
  /// **'Unspecified'**
  String get logsUnspecified;

  /// No description provided for @logsCopied.
  ///
  /// In en, this message translates to:
  /// **'Logs copied'**
  String get logsCopied;

  /// No description provided for @logsExportShare.
  ///
  /// In en, this message translates to:
  /// **'Export or share logs'**
  String get logsExportShare;

  /// No description provided for @logsExport.
  ///
  /// In en, this message translates to:
  /// **'Export logs'**
  String get logsExport;

  /// No description provided for @logsShare.
  ///
  /// In en, this message translates to:
  /// **'Share logs'**
  String get logsShare;

  /// No description provided for @logsExported.
  ///
  /// In en, this message translates to:
  /// **'Logs exported'**
  String get logsExported;

  /// No description provided for @logsShared.
  ///
  /// In en, this message translates to:
  /// **'Logs shared'**
  String get logsShared;

  /// No description provided for @logsShareText.
  ///
  /// In en, this message translates to:
  /// **'FlSteamLua logs'**
  String get logsShareText;

  /// No description provided for @logsDetail.
  ///
  /// In en, this message translates to:
  /// **'Log details'**
  String get logsDetail;

  /// No description provided for @logsTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get logsTime;

  /// No description provided for @logsSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get logsSource;

  /// No description provided for @logsLevel.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get logsLevel;

  /// No description provided for @logsModule.
  ///
  /// In en, this message translates to:
  /// **'Module'**
  String get logsModule;

  /// No description provided for @logsMessage.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get logsMessage;

  /// No description provided for @logsFile.
  ///
  /// In en, this message translates to:
  /// **'Log file'**
  String get logsFile;

  /// No description provided for @logsFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter sources and levels'**
  String get logsFilter;

  /// No description provided for @logsPause.
  ///
  /// In en, this message translates to:
  /// **'Pause follow'**
  String get logsPause;

  /// No description provided for @logsFollow.
  ///
  /// In en, this message translates to:
  /// **'Follow latest'**
  String get logsFollow;

  /// No description provided for @logsCopyVisible.
  ///
  /// In en, this message translates to:
  /// **'Copy filtered logs'**
  String get logsCopyVisible;

  /// No description provided for @logsClearView.
  ///
  /// In en, this message translates to:
  /// **'Clear view'**
  String get logsClearView;

  /// No description provided for @logsCapture.
  ///
  /// In en, this message translates to:
  /// **'Capture application logs'**
  String get logsCapture;

  /// No description provided for @logsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search log content or module'**
  String get logsSearch;

  /// No description provided for @logsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No logs yet'**
  String get logsEmpty;

  /// No description provided for @logsEmptyDescription.
  ///
  /// In en, this message translates to:
  /// **'New application events and available core or cloud-save logs appear here.'**
  String get logsEmptyDescription;

  /// No description provided for @logsNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching logs'**
  String get logsNoMatches;

  /// No description provided for @manifestMonitorDefaultInterface.
  ///
  /// In en, this message translates to:
  /// **'Request code + Steam CDN'**
  String get manifestMonitorDefaultInterface;

  /// No description provided for @manifestMonitorDownloadInterface.
  ///
  /// In en, this message translates to:
  /// **'Download interface'**
  String get manifestMonitorDownloadInterface;

  /// No description provided for @manifestMonitorSourceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The selected content source is unavailable. Select another source.'**
  String get manifestMonitorSourceUnavailable;

  /// No description provided for @manifestMonitorTargetMissing.
  ///
  /// In en, this message translates to:
  /// **'The source did not return manifest {manifestId} for depot {depotId}.'**
  String manifestMonitorTargetMissing(int depotId, String manifestId);

  /// No description provided for @luaStructureMissingDlc.
  ///
  /// In en, this message translates to:
  /// **'Unconfigured DLC'**
  String get luaStructureMissingDlc;

  /// No description provided for @luaStructureNoRecords.
  ///
  /// In en, this message translates to:
  /// **'No records'**
  String get luaStructureNoRecords;

  /// No description provided for @editorDevelopmentGuide.
  ///
  /// In en, this message translates to:
  /// **'Development guide'**
  String get editorDevelopmentGuide;

  /// No description provided for @editorRedo.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get editorRedo;

  /// No description provided for @editorFontSize.
  ///
  /// In en, this message translates to:
  /// **'Font size'**
  String get editorFontSize;

  /// No description provided for @editorFontLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get editorFontLarge;

  /// No description provided for @editorFontExtraLarge.
  ///
  /// In en, this message translates to:
  /// **'Extra large'**
  String get editorFontExtraLarge;

  /// No description provided for @editorLineWrap.
  ///
  /// In en, this message translates to:
  /// **'Line wrap'**
  String get editorLineWrap;

  /// No description provided for @editorReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get editorReplace;

  /// No description provided for @editorReplaceAll.
  ///
  /// In en, this message translates to:
  /// **'Replace all'**
  String get editorReplaceAll;

  /// No description provided for @editorPreviousMatch.
  ///
  /// In en, this message translates to:
  /// **'Previous match'**
  String get editorPreviousMatch;

  /// No description provided for @editorNextMatch.
  ///
  /// In en, this message translates to:
  /// **'Next match'**
  String get editorNextMatch;

  /// No description provided for @editorMatchCase.
  ///
  /// In en, this message translates to:
  /// **'Match case'**
  String get editorMatchCase;

  /// No description provided for @editorRegex.
  ///
  /// In en, this message translates to:
  /// **'Regular expression'**
  String get editorRegex;

  /// No description provided for @editorStatus.
  ///
  /// In en, this message translates to:
  /// **'Line {line}, column {column} · {lines} lines'**
  String editorStatus(int line, int column, int lines);

  /// No description provided for @ksLuaConversion.
  ///
  /// In en, this message translates to:
  /// **'KS to Lua'**
  String get ksLuaConversion;

  /// No description provided for @ksLuaConversionDescription.
  ///
  /// In en, this message translates to:
  /// **'Convert KS files to Lua'**
  String get ksLuaConversionDescription;

  /// No description provided for @conversionInput.
  ///
  /// In en, this message translates to:
  /// **'Input files'**
  String get conversionInput;

  /// No description provided for @conversionAddFiles.
  ///
  /// In en, this message translates to:
  /// **'Add files'**
  String get conversionAddFiles;

  /// No description provided for @conversionAddFolder.
  ///
  /// In en, this message translates to:
  /// **'Add folder'**
  String get conversionAddFolder;

  /// No description provided for @conversionDropFiles.
  ///
  /// In en, this message translates to:
  /// **'Drop files or folders here'**
  String get conversionDropFiles;

  /// No description provided for @conversionKsHint.
  ///
  /// In en, this message translates to:
  /// **'Accepts only .ks files, including subfolders.'**
  String get conversionKsHint;

  /// No description provided for @conversionLuaVdfHint.
  ///
  /// In en, this message translates to:
  /// **'Accepts .lua, .vdf and .acf. Conversion follows each file’s type.'**
  String get conversionLuaVdfHint;

  /// No description provided for @conversionOpenOutput.
  ///
  /// In en, this message translates to:
  /// **'Open output folder'**
  String get conversionOpenOutput;

  /// No description provided for @conversionAutoAppId.
  ///
  /// In en, this message translates to:
  /// **'Detect automatically'**
  String get conversionAutoAppId;

  /// No description provided for @conversionKeepManifests.
  ///
  /// In en, this message translates to:
  /// **'Keep manifest versions when converting VDF to Lua'**
  String get conversionKeepManifests;

  /// No description provided for @conversionPreserveSources.
  ///
  /// In en, this message translates to:
  /// **'Source files are kept. Existing output files are not overwritten.'**
  String get conversionPreserveSources;

  /// No description provided for @conversionOutputExists.
  ///
  /// In en, this message translates to:
  /// **'The output file already exists. Choose another folder or move that file.'**
  String get conversionOutputExists;

  /// No description provided for @conversionSourceEqualsOutput.
  ///
  /// In en, this message translates to:
  /// **'The output would replace the source. Choose another folder.'**
  String get conversionSourceEqualsOutput;

  /// No description provided for @conversionInvalidContent.
  ///
  /// In en, this message translates to:
  /// **'This file’s content cannot be converted.'**
  String get conversionInvalidContent;

  /// No description provided for @conversionDecryptFailed.
  ///
  /// In en, this message translates to:
  /// **'Decryption or validation failed. No output file was created.'**
  String get conversionDecryptFailed;

  /// No description provided for @conversionSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved · {path}'**
  String conversionSaved(String path);

  /// No description provided for @conversionSummary.
  ///
  /// In en, this message translates to:
  /// **'{succeeded} succeeded · {failed} failed'**
  String conversionSummary(String succeeded, String failed);

  /// No description provided for @conversionChooseFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose folder'**
  String get conversionChooseFolder;

  /// No description provided for @conversionDeleteKs.
  ///
  /// In en, this message translates to:
  /// **'Delete original KS files'**
  String get conversionDeleteKs;

  /// No description provided for @conversionForceOverwrite.
  ///
  /// In en, this message translates to:
  /// **'Force overwrite'**
  String get conversionForceOverwrite;

  /// No description provided for @conversionSourceDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Lua was saved, but the original KS file could not be deleted.'**
  String get conversionSourceDeleteFailed;

  /// No description provided for @libraryExternalLinks.
  ///
  /// In en, this message translates to:
  /// **'External links'**
  String get libraryExternalLinks;

  /// No description provided for @steamStoreIntegration.
  ///
  /// In en, this message translates to:
  /// **'Steam extension'**
  String get steamStoreIntegration;

  /// No description provided for @storeIntegrationEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable Windows flsteamlua:// links'**
  String get storeIntegrationEnable;

  /// No description provided for @storeIntegrationEnableDescription.
  ///
  /// In en, this message translates to:
  /// **'Register this app to handle flsteamlua:// links from browsers.'**
  String get storeIntegrationEnableDescription;

  /// No description provided for @storeIntegrationExtensionFiles.
  ///
  /// In en, this message translates to:
  /// **'Extension files'**
  String get storeIntegrationExtensionFiles;

  /// No description provided for @storeIntegrationFilesReady.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get storeIntegrationFilesReady;

  /// No description provided for @storeIntegrationFilesMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing'**
  String get storeIntegrationFilesMissing;

  /// No description provided for @storeIntegrationMissingHint.
  ///
  /// In en, this message translates to:
  /// **'Reinstall the latest FlSteamLua package.'**
  String get storeIntegrationMissingHint;

  /// No description provided for @storeIntegrationSetup.
  ///
  /// In en, this message translates to:
  /// **'Install in Steam'**
  String get storeIntegrationSetup;

  /// No description provided for @storeIntegrationOpenSteam.
  ///
  /// In en, this message translates to:
  /// **'Open the Steam store'**
  String get storeIntegrationOpenSteam;

  /// No description provided for @storeIntegrationNewTabHint.
  ///
  /// In en, this message translates to:
  /// **'In the Steam store, right-click a game cover or link and choose Open link in new tab.'**
  String get storeIntegrationNewTabHint;

  /// No description provided for @storeIntegrationNewTabSummary.
  ///
  /// In en, this message translates to:
  /// **'Right-click a game and open it in a new tab.'**
  String get storeIntegrationNewTabSummary;

  /// No description provided for @storeIntegrationCopyAddress.
  ///
  /// In en, this message translates to:
  /// **'Copy the extensions page address'**
  String get storeIntegrationCopyAddress;

  /// No description provided for @storeIntegrationAddressHint.
  ///
  /// In en, this message translates to:
  /// **'Paste chrome://extensions/ into a Steam tab to enable or inspect the FlSteamLua extension.'**
  String get storeIntegrationAddressHint;

  /// No description provided for @storeIntegrationAddressSummary.
  ///
  /// In en, this message translates to:
  /// **'Copy this into a Steam tab\'s address bar.'**
  String get storeIntegrationAddressSummary;

  /// No description provided for @storeIntegrationOpenFolder.
  ///
  /// In en, this message translates to:
  /// **'Open the extension folder'**
  String get storeIntegrationOpenFolder;

  /// No description provided for @storeIntegrationLoadHint.
  ///
  /// In en, this message translates to:
  /// **'Enable Developer mode, then drag the steam-store folder into the extensions page or select Load unpacked.'**
  String get storeIntegrationLoadHint;

  /// No description provided for @storeIntegrationRefreshHint.
  ///
  /// In en, this message translates to:
  /// **'After enabling the Steam extension, refresh the game page. Add to FlSteamLua appears above the purchase area and opens the import preview through the local host.'**
  String get storeIntegrationRefreshHint;

  /// No description provided for @storeIntegrationTest.
  ///
  /// In en, this message translates to:
  /// **'Test native opening of FlSteamLua'**
  String get storeIntegrationTest;

  /// No description provided for @storeIntegrationTestHint.
  ///
  /// In en, this message translates to:
  /// **'Check whether the local host opens the Portal 2 import preview.'**
  String get storeIntegrationTestHint;

  /// No description provided for @storeIntegrationTestDetail.
  ///
  /// In en, this message translates to:
  /// **'This checks the local host and FlSteamLua only. Verify Steam Native Messaging by clicking the extension button on a Steam store page.'**
  String get storeIntegrationTestDetail;

  /// No description provided for @storeIntegrationTestPassed.
  ///
  /// In en, this message translates to:
  /// **'The native host opened FlSteamLua successfully'**
  String get storeIntegrationTestPassed;

  /// No description provided for @storeIntegrationAddressCopied.
  ///
  /// In en, this message translates to:
  /// **'Extensions page address copied'**
  String get storeIntegrationAddressCopied;

  /// No description provided for @storeIntegrationOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the requested application or folder.'**
  String get storeIntegrationOpenFailed;

  /// No description provided for @storeIntegrationInstallSteam.
  ///
  /// In en, this message translates to:
  /// **'Install to Steam'**
  String get storeIntegrationInstallSteam;

  /// No description provided for @storeIntegrationUpdateSteam.
  ///
  /// In en, this message translates to:
  /// **'Reinstall / update Steam extension'**
  String get storeIntegrationUpdateSteam;

  /// No description provided for @storeIntegrationSteamInstallHint.
  ///
  /// In en, this message translates to:
  /// **'Install the signed extension and register the local host, then enable the extension in Steam.'**
  String get storeIntegrationSteamInstallHint;

  /// No description provided for @storeIntegrationSteamInstallSummary.
  ///
  /// In en, this message translates to:
  /// **'Register the extension and local host.'**
  String get storeIntegrationSteamInstallSummary;

  /// No description provided for @storeIntegrationSteamRegistered.
  ///
  /// In en, this message translates to:
  /// **'Registered'**
  String get storeIntegrationSteamRegistered;

  /// No description provided for @storeIntegrationNotRegistered.
  ///
  /// In en, this message translates to:
  /// **'Not registered'**
  String get storeIntegrationNotRegistered;

  /// No description provided for @storeIntegrationSteamEnableHint.
  ///
  /// In en, this message translates to:
  /// **'In the Steam store, right-click a game and open its link in a new tab. Enter chrome://extensions/ in the address bar and enable FlSteamLua, then refresh the game page. Add to FlSteamLua opens the import preview through the local host. Fully exit and restart Steam if the extension list has not refreshed. Updates to an installed extension do not need to be enabled again.'**
  String get storeIntegrationSteamEnableHint;

  /// No description provided for @storeIntegrationGuide.
  ///
  /// In en, this message translates to:
  /// **'Steam extension setup guide'**
  String get storeIntegrationGuide;

  /// No description provided for @storeIntegrationGuideStep1.
  ///
  /// In en, this message translates to:
  /// **'1. Open a game in a new tab'**
  String get storeIntegrationGuideStep1;

  /// No description provided for @storeIntegrationGuideStep2.
  ///
  /// In en, this message translates to:
  /// **'2. Open the extensions page'**
  String get storeIntegrationGuideStep2;

  /// No description provided for @storeIntegrationGuideStep3.
  ///
  /// In en, this message translates to:
  /// **'3. Enable the FlSteamLua extension'**
  String get storeIntegrationGuideStep3;

  /// No description provided for @storeIntegrationUpdateDoesNotNeedReenable.
  ///
  /// In en, this message translates to:
  /// **'Updates to an installed extension do not need to be enabled again.'**
  String get storeIntegrationUpdateDoesNotNeedReenable;

  /// No description provided for @storeIntegrationBrowserSetup.
  ///
  /// In en, this message translates to:
  /// **'Install to a browser'**
  String get storeIntegrationBrowserSetup;

  /// No description provided for @storeIntegrationBrowser.
  ///
  /// In en, this message translates to:
  /// **'Target browser'**
  String get storeIntegrationBrowser;

  /// No description provided for @storeIntegrationEdge.
  ///
  /// In en, this message translates to:
  /// **'Microsoft Edge'**
  String get storeIntegrationEdge;

  /// No description provided for @storeIntegrationChrome.
  ///
  /// In en, this message translates to:
  /// **'Google Chrome'**
  String get storeIntegrationChrome;

  /// No description provided for @storeIntegrationInstallBrowser.
  ///
  /// In en, this message translates to:
  /// **'Prepare and open browser installation'**
  String get storeIntegrationInstallBrowser;

  /// No description provided for @storeIntegrationBrowserInstallHint.
  ///
  /// In en, this message translates to:
  /// **'Turn on Developer mode, choose Load unpacked, paste the copied folder path and load it. Then refresh the Steam game page.'**
  String get storeIntegrationBrowserInstallHint;

  /// No description provided for @storeIntegrationBrowserInstallSummary.
  ///
  /// In en, this message translates to:
  /// **'Prepare the files and open the extension manager.'**
  String get storeIntegrationBrowserInstallSummary;

  /// No description provided for @storeIntegrationBrowserPrepared.
  ///
  /// In en, this message translates to:
  /// **'Files prepared'**
  String get storeIntegrationBrowserPrepared;

  /// No description provided for @storeIntegrationNotPrepared.
  ///
  /// In en, this message translates to:
  /// **'Not prepared'**
  String get storeIntegrationNotPrepared;

  /// No description provided for @storeIntegrationBrowserMissing.
  ///
  /// In en, this message translates to:
  /// **'The selected browser was not found. Install it first.'**
  String get storeIntegrationBrowserMissing;

  /// No description provided for @storeIntegrationUninstall.
  ///
  /// In en, this message translates to:
  /// **'Uninstall management'**
  String get storeIntegrationUninstall;

  /// No description provided for @storeIntegrationUninstallSteam.
  ///
  /// In en, this message translates to:
  /// **'Uninstall Steam extension'**
  String get storeIntegrationUninstallSteam;

  /// No description provided for @storeIntegrationUninstallSteamHint.
  ///
  /// In en, this message translates to:
  /// **'Remove the Steam extension registration, local host and deployed files. Remove any manually loaded browser copy in its extension manager.'**
  String get storeIntegrationUninstallSteamHint;

  /// No description provided for @storeIntegrationUninstallBrowser.
  ///
  /// In en, this message translates to:
  /// **'Uninstall in browser'**
  String get storeIntegrationUninstallBrowser;

  /// No description provided for @storeIntegrationUninstallBrowserHint.
  ///
  /// In en, this message translates to:
  /// **'Open the selected browser\'s extension manager and remove FlSteamLua. Repeat for each profile.'**
  String get storeIntegrationUninstallBrowserHint;

  /// No description provided for @storeIntegrationRemoveBrowserFiles.
  ///
  /// In en, this message translates to:
  /// **'Clean up selected browser\'s extension files'**
  String get storeIntegrationRemoveBrowserFiles;

  /// No description provided for @storeIntegrationRemoveBrowserFilesHint.
  ///
  /// In en, this message translates to:
  /// **'Remove the extension in the browser first, then clean up its local files. Profiles still loading this folder will show an extension error.'**
  String get storeIntegrationRemoveBrowserFilesHint;

  /// No description provided for @familySharing.
  ///
  /// In en, this message translates to:
  /// **'Family sharing'**
  String get familySharing;

  /// No description provided for @familyShareDescription.
  ///
  /// In en, this message translates to:
  /// **'Simultaneous family play keeps the listed shared games from occupying the lender\'s running slot. Friends will not see you playing these games, and multiplayer, join links and playtime tracking may be affected. This applies only to shared games already in Lua that your current account can access; games you own are unaffected. An empty list has no effect. Turning the switch off keeps the list. The kernel reloads saved changes automatically; running games reflect them on the next status report.'**
  String get familyShareDescription;

  /// No description provided for @familyShareEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable simultaneous family play'**
  String get familyShareEnabled;

  /// No description provided for @familyShareAllowlist.
  ///
  /// In en, this message translates to:
  /// **'Enabled games'**
  String get familyShareAllowlist;

  /// No description provided for @familyShareEmpty.
  ///
  /// In en, this message translates to:
  /// **'No games in the list'**
  String get familyShareEmpty;

  /// No description provided for @familyShareEmptyDescription.
  ///
  /// In en, this message translates to:
  /// **'Add shared games you want to play simultaneously, then enable simultaneous family play.'**
  String get familyShareEmptyDescription;

  /// No description provided for @familyShareAdd.
  ///
  /// In en, this message translates to:
  /// **'Add game'**
  String get familyShareAdd;

  /// No description provided for @familyShareAddByAppId.
  ///
  /// In en, this message translates to:
  /// **'Add by AppID'**
  String get familyShareAddByAppId;

  /// No description provided for @familyShareInvalidAppId.
  ///
  /// In en, this message translates to:
  /// **'Enter an AppID from 1 to 16777215. AppID 480 is not supported.'**
  String get familyShareInvalidAppId;

  /// No description provided for @familyShareAlreadyAdded.
  ///
  /// In en, this message translates to:
  /// **'This game is already in the list.'**
  String get familyShareAlreadyAdded;

  /// No description provided for @familyShareKernelRequired.
  ///
  /// In en, this message translates to:
  /// **'Kernel {version} or later is required. The list is read-only.'**
  String familyShareKernelRequired(String version);

  /// No description provided for @familyShareRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from the list'**
  String familyShareRemove(String name);

  /// No description provided for @familySharingRequiresKernel.
  ///
  /// In en, this message translates to:
  /// **'Install or update to OpenSteamTool {version} or later first.'**
  String familySharingRequiresKernel(String version);

  /// No description provided for @familySharingInvalidConfig.
  ///
  /// In en, this message translates to:
  /// **'The family sharing configuration is invalid. Check family_share in opensteamtool.toml.'**
  String get familySharingInvalidConfig;

  /// No description provided for @scrapeProviderFailed.
  ///
  /// In en, this message translates to:
  /// **'{source} could not load game information: {error}'**
  String scrapeProviderFailed(String source, String error);

  /// No description provided for @scrapeInvalidResponse.
  ///
  /// In en, this message translates to:
  /// **'{source} returned invalid game information.'**
  String scrapeInvalidResponse(String source);

  /// No description provided for @lanQueued.
  ///
  /// In en, this message translates to:
  /// **'Waiting for a transfer slot'**
  String get lanQueued;

  /// No description provided for @lanChooseDevices.
  ///
  /// In en, this message translates to:
  /// **'Receivers'**
  String get lanChooseDevices;

  /// No description provided for @lanSelectedDevices.
  ///
  /// In en, this message translates to:
  /// **'Selected {count} devices'**
  String lanSelectedDevices(int count);

  /// No description provided for @lanBatchTitle.
  ///
  /// In en, this message translates to:
  /// **'{game} · {count} devices'**
  String lanBatchTitle(String game, int count);

  /// No description provided for @lanBatchSummary.
  ///
  /// In en, this message translates to:
  /// **'{completed} completed · {active} active · {failed} failed · {rejected} rejected · {cancelled} cancelled'**
  String lanBatchSummary(
    int completed,
    int active,
    int failed,
    int rejected,
    int cancelled,
  );

  /// No description provided for @lanBatchDevices.
  ///
  /// In en, this message translates to:
  /// **'Device transfers'**
  String get lanBatchDevices;

  /// No description provided for @lanBatchTotalSpeed.
  ///
  /// In en, this message translates to:
  /// **'Total network speed'**
  String get lanBatchTotalSpeed;

  /// No description provided for @lanPauseBatch.
  ///
  /// In en, this message translates to:
  /// **'Pause all'**
  String get lanPauseBatch;

  /// No description provided for @lanResumeBatch.
  ///
  /// In en, this message translates to:
  /// **'Resume paused devices'**
  String get lanResumeBatch;

  /// No description provided for @lanCancelBatch.
  ///
  /// In en, this message translates to:
  /// **'Cancel unfinished transfers'**
  String get lanCancelBatch;

  /// No description provided for @lanRetryFailedDevices.
  ///
  /// In en, this message translates to:
  /// **'Retry failed or rejected devices'**
  String get lanRetryFailedDevices;

  /// No description provided for @lanBatchDetails.
  ///
  /// In en, this message translates to:
  /// **'View all devices'**
  String get lanBatchDetails;

  /// No description provided for @lanDeviceDetails.
  ///
  /// In en, this message translates to:
  /// **'View device transfer'**
  String get lanDeviceDetails;

  /// No description provided for @lanBatchActionError.
  ///
  /// In en, this message translates to:
  /// **'{device}: {error}'**
  String lanBatchActionError(String device, String error);

  /// No description provided for @lanCompressionEnabled.
  ///
  /// In en, this message translates to:
  /// **'Compress compressible data'**
  String get lanCompressionEnabled;

  /// No description provided for @lanCompressionDescription.
  ///
  /// In en, this message translates to:
  /// **'Optional. May reduce network traffic for compressible files; uses more CPU.'**
  String get lanCompressionDescription;

  /// No description provided for @lanRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get lanRejected;

  /// Progress message shown while a task is running.
  ///
  /// In en, this message translates to:
  /// **'Migrating kernel files'**
  String get kernelProgressMigratingFiles;

  /// Progress message shown while a task is running.
  ///
  /// In en, this message translates to:
  /// **'Backing up inactive installation data'**
  String get kernelProgressBackingUpInactiveData;

  /// Progress message shown while a task is running.
  ///
  /// In en, this message translates to:
  /// **'Fetching kernel repository {repository}'**
  String kernelProgressFetchingRepository(String repository);

  /// Progress message shown while a task is running.
  ///
  /// In en, this message translates to:
  /// **'Downloading {version}'**
  String kernelProgressDownloading(String version);

  /// Progress message shown while a task is running.
  ///
  /// In en, this message translates to:
  /// **'Installing {packageName}'**
  String kernelProgressInstalling(String packageName);

  /// Progress message shown while a task is running.
  ///
  /// In en, this message translates to:
  /// **'Backing up {name}'**
  String kernelProgressBackingUpItem(String name);

  /// Progress message shown while a task is running.
  ///
  /// In en, this message translates to:
  /// **'Removing {name}'**
  String kernelProgressRemovingItem(String name);

  /// Progress message shown while a task is running.
  ///
  /// In en, this message translates to:
  /// **'Fetching {path}'**
  String kernelProgressFetchingFile(String path);

  /// Progress message shown while a task is running.
  ///
  /// In en, this message translates to:
  /// **'Downloading Steam signatures'**
  String get kernelProgressDownloadingSignatures;

  /// Progress message shown while a task is running.
  ///
  /// In en, this message translates to:
  /// **'Building missing Steam signatures'**
  String get kernelProgressBuildingSignatures;

  /// Progress message shown while a task is running.
  ///
  /// In en, this message translates to:
  /// **'Removing conflicting {name}'**
  String kernelProgressRemovingConflict(String name);

  /// Task title shown in the task panel.
  ///
  /// In en, this message translates to:
  /// **'Manifest {depotId}'**
  String manifestMonitorTaskTitle(int depotId);

  /// Progress message shown while a task is running.
  ///
  /// In en, this message translates to:
  /// **'Resolving manifest request code'**
  String get manifestProgressResolvingCode;

  /// Progress message shown while a task is running.
  ///
  /// In en, this message translates to:
  /// **'Downloading manifest from {host}'**
  String manifestProgressDownloading(String host);

  /// No description provided for @onlineFix666PatchSource.
  ///
  /// In en, this message translates to:
  /// **'OnlineFix666'**
  String get onlineFix666PatchSource;

  /// No description provided for @cloudDriveLinks.
  ///
  /// In en, this message translates to:
  /// **'Cloud drive links'**
  String get cloudDriveLinks;

  /// No description provided for @onlineFix666CloudDriveHint.
  ///
  /// In en, this message translates to:
  /// **'Opens the source\'s cloud drive link in your browser.'**
  String get onlineFix666CloudDriveHint;

  /// No description provided for @openCloudDrive.
  ///
  /// In en, this message translates to:
  /// **'Open cloud drive'**
  String get openCloudDrive;

  /// No description provided for @cloudDriveAccessCode.
  ///
  /// In en, this message translates to:
  /// **'Access code: {code}'**
  String cloudDriveAccessCode(String code);

  /// No description provided for @copyCloudDriveAccessCode.
  ///
  /// In en, this message translates to:
  /// **'Copy access code'**
  String get copyCloudDriveAccessCode;

  /// No description provided for @noCloudDriveLinks.
  ///
  /// In en, this message translates to:
  /// **'No cloud drive links available'**
  String get noCloudDriveLinks;

  /// No description provided for @offlinePatchTitle.
  ///
  /// In en, this message translates to:
  /// **'Offline patch'**
  String get offlinePatchTitle;

  /// No description provided for @offlinePatchDescription.
  ///
  /// In en, this message translates to:
  /// **'Deploy Goldberg and edit the game configuration'**
  String get offlinePatchDescription;

  /// No description provided for @offlinePatchToolMissing.
  ///
  /// In en, this message translates to:
  /// **'Goldberg has not been downloaded'**
  String get offlinePatchToolMissing;

  /// No description provided for @offlinePatchToolMissingDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose a GitHub release to install and configure the tool.'**
  String get offlinePatchToolMissingDescription;

  /// No description provided for @offlinePatchNoReleases.
  ///
  /// In en, this message translates to:
  /// **'No installable Windows packages'**
  String get offlinePatchNoReleases;

  /// No description provided for @offlinePatchPrerelease.
  ///
  /// In en, this message translates to:
  /// **'Pre-release'**
  String get offlinePatchPrerelease;

  /// No description provided for @offlinePatchInstalled.
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get offlinePatchInstalled;

  /// No description provided for @offlinePatchReleaseNotes.
  ///
  /// In en, this message translates to:
  /// **'Release notes'**
  String get offlinePatchReleaseNotes;

  /// No description provided for @offlinePatchTarget.
  ///
  /// In en, this message translates to:
  /// **'Target game'**
  String get offlinePatchTarget;

  /// No description provided for @offlinePatchAppId.
  ///
  /// In en, this message translates to:
  /// **'Steam AppID'**
  String get offlinePatchAppId;

  /// No description provided for @offlinePatchRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore original files'**
  String get offlinePatchRestore;

  /// No description provided for @offlinePatchRestoreConfirm.
  ///
  /// In en, this message translates to:
  /// **'Restore original files from .bak backups and remove patch files deployed by this app?'**
  String get offlinePatchRestoreConfirm;

  /// No description provided for @offlinePatchGameLanguage.
  ///
  /// In en, this message translates to:
  /// **'Game language'**
  String get offlinePatchGameLanguage;

  /// No description provided for @offlinePatchComplete.
  ///
  /// In en, this message translates to:
  /// **'Operation completed'**
  String get offlinePatchComplete;

  /// No description provided for @offlinePatchInvalidConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Check the configuration values.'**
  String get offlinePatchInvalidConfiguration;

  /// No description provided for @offlinePatchPackageSize.
  ///
  /// In en, this message translates to:
  /// **'{size} MiB'**
  String offlinePatchPackageSize(String size);

  /// No description provided for @offlinePatchBusy.
  ///
  /// In en, this message translates to:
  /// **'Wait for the current tool operation to finish.'**
  String get offlinePatchBusy;

  /// No description provided for @offlinePatchInvalidRelease.
  ///
  /// In en, this message translates to:
  /// **'The release information is invalid. Refresh and try again.'**
  String get offlinePatchInvalidRelease;

  /// No description provided for @offlinePatchInvalidArchive.
  ///
  /// In en, this message translates to:
  /// **'The release package is missing required files or contains invalid binaries.'**
  String get offlinePatchInvalidArchive;

  /// No description provided for @offlinePatchUnsupportedRelease.
  ///
  /// In en, this message translates to:
  /// **'This release has no supported Windows package.'**
  String get offlinePatchUnsupportedRelease;

  /// No description provided for @offlinePatchDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not retrieve the GitHub release. Check the connection and try again.'**
  String get offlinePatchDownloadFailed;

  /// No description provided for @offlinePatchToolFailed.
  ///
  /// In en, this message translates to:
  /// **'The tool failed. Check the task log.'**
  String get offlinePatchToolFailed;

  /// No description provided for @offlinePatchInstallationInvalid.
  ///
  /// In en, this message translates to:
  /// **'The tool installation is incomplete. Install the selected release again.'**
  String get offlinePatchInstallationInvalid;

  /// No description provided for @offlinePatchOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the folder.'**
  String get offlinePatchOpenFailed;

  /// No description provided for @offlinePatchInvalidDirectory.
  ///
  /// In en, this message translates to:
  /// **'Select an existing game folder.'**
  String get offlinePatchInvalidDirectory;

  /// No description provided for @spacewarLanguage.
  ///
  /// In en, this message translates to:
  /// **'Multiplayer language'**
  String get spacewarLanguage;

  /// No description provided for @spacewarLanguageHint.
  ///
  /// In en, this message translates to:
  /// **'Applies to games using AppID 480 for multiplayer. Close Steam before changing this setting, then start Steam again to apply it.'**
  String get spacewarLanguageHint;

  /// No description provided for @spacewarLanguageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Install Spacewar to change the multiplayer language.'**
  String get spacewarLanguageUnavailable;

  /// No description provided for @spacewarLanguageSaved.
  ///
  /// In en, this message translates to:
  /// **'Language saved. Start Steam again to apply it.'**
  String get spacewarLanguageSaved;

  /// No description provided for @installSpacewar.
  ///
  /// In en, this message translates to:
  /// **'Install Spacewar'**
  String get installSpacewar;

  /// No description provided for @goldbergCategoryMain.
  ///
  /// In en, this message translates to:
  /// **'Main configuration'**
  String get goldbergCategoryMain;

  /// No description provided for @goldbergCategoryUser.
  ///
  /// In en, this message translates to:
  /// **'Player and saves'**
  String get goldbergCategoryUser;

  /// No description provided for @goldbergCategoryApp.
  ///
  /// In en, this message translates to:
  /// **'Game and DLCs'**
  String get goldbergCategoryApp;

  /// No description provided for @goldbergCategoryOverlay.
  ///
  /// In en, this message translates to:
  /// **'In-game overlay'**
  String get goldbergCategoryOverlay;

  /// No description provided for @goldbergCategoryAchievements.
  ///
  /// In en, this message translates to:
  /// **'Achievements'**
  String get goldbergCategoryAchievements;

  /// No description provided for @goldbergCategoryStats.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get goldbergCategoryStats;

  /// No description provided for @goldbergCategoryItems.
  ///
  /// In en, this message translates to:
  /// **'Inventory'**
  String get goldbergCategoryItems;

  /// No description provided for @goldbergCategoryMods.
  ///
  /// In en, this message translates to:
  /// **'Workshop'**
  String get goldbergCategoryMods;

  /// No description provided for @goldbergCategoryLeaderboards.
  ///
  /// In en, this message translates to:
  /// **'Leaderboards'**
  String get goldbergCategoryLeaderboards;

  /// No description provided for @goldbergCategoryController.
  ///
  /// In en, this message translates to:
  /// **'Controller'**
  String get goldbergCategoryController;

  /// No description provided for @goldbergCategoryNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network and multiplayer'**
  String get goldbergCategoryNetwork;

  /// No description provided for @goldbergCategoryMetadata.
  ///
  /// In en, this message translates to:
  /// **'Other settings'**
  String get goldbergCategoryMetadata;

  /// No description provided for @goldbergSectionMainGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get goldbergSectionMainGeneral;

  /// No description provided for @goldbergSectionMainStats.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get goldbergSectionMainStats;

  /// No description provided for @goldbergSectionMainConnectivity.
  ///
  /// In en, this message translates to:
  /// **'Connectivity'**
  String get goldbergSectionMainConnectivity;

  /// No description provided for @goldbergSectionMainMisc.
  ///
  /// In en, this message translates to:
  /// **'Miscellaneous'**
  String get goldbergSectionMainMisc;

  /// No description provided for @goldbergSectionAppPaths.
  ///
  /// In en, this message translates to:
  /// **'Application paths'**
  String get goldbergSectionAppPaths;

  /// No description provided for @goldbergSectionCloudGeneral.
  ///
  /// In en, this message translates to:
  /// **'Cloud save settings'**
  String get goldbergSectionCloudGeneral;

  /// No description provided for @goldbergSectionCloudWindows.
  ///
  /// In en, this message translates to:
  /// **'Windows cloud paths'**
  String get goldbergSectionCloudWindows;

  /// No description provided for @goldbergSectionCloudLinux.
  ///
  /// In en, this message translates to:
  /// **'Linux cloud paths'**
  String get goldbergSectionCloudLinux;

  /// No description provided for @goldbergSectionOverlayGeneral.
  ///
  /// In en, this message translates to:
  /// **'Overlay behavior'**
  String get goldbergSectionOverlayGeneral;

  /// No description provided for @goldbergSectionOverlayHotkeys.
  ///
  /// In en, this message translates to:
  /// **'Overlay hotkeys'**
  String get goldbergSectionOverlayHotkeys;

  /// No description provided for @goldbergSectionOverlayAppearance.
  ///
  /// In en, this message translates to:
  /// **'Overlay appearance'**
  String get goldbergSectionOverlayAppearance;

  /// No description provided for @goldbergNamedSection.
  ///
  /// In en, this message translates to:
  /// **'{name}'**
  String goldbergNamedSection(String name);

  /// No description provided for @goldbergNamedSetting.
  ///
  /// In en, this message translates to:
  /// **'{name}'**
  String goldbergNamedSetting(String name);

  /// No description provided for @goldbergFieldIpCountry.
  ///
  /// In en, this message translates to:
  /// **'Reported country code'**
  String get goldbergFieldIpCountry;

  /// No description provided for @goldbergFieldAltSteamId.
  ///
  /// In en, this message translates to:
  /// **'Alternate SteamID'**
  String get goldbergFieldAltSteamId;

  /// No description provided for @goldbergFieldAltSteamIdCount.
  ///
  /// In en, this message translates to:
  /// **'Calls before switching SteamID'**
  String get goldbergFieldAltSteamIdCount;

  /// No description provided for @goldbergFieldSavesFolderName.
  ///
  /// In en, this message translates to:
  /// **'Save folder name'**
  String get goldbergFieldSavesFolderName;

  /// No description provided for @goldbergFieldEnableAccountAvatar.
  ///
  /// In en, this message translates to:
  /// **'Enable account avatar'**
  String get goldbergFieldEnableAccountAvatar;

  /// No description provided for @goldbergChooseAccountAvatar.
  ///
  /// In en, this message translates to:
  /// **'Choose account avatar'**
  String get goldbergChooseAccountAvatar;

  /// No description provided for @goldbergAvatarUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No local avatar is available for this Steam account. Sign in to Steam and let it load the avatar first.'**
  String get goldbergAvatarUnavailable;

  /// No description provided for @goldbergAvatarInvalidImage.
  ///
  /// In en, this message translates to:
  /// **'The account avatar is not a supported PNG or JPEG image, or is too large.'**
  String get goldbergAvatarInvalidImage;

  /// No description provided for @goldbergFieldSteamDeck.
  ///
  /// In en, this message translates to:
  /// **'Pretend to run on Steam Deck'**
  String get goldbergFieldSteamDeck;

  /// No description provided for @goldbergFieldSteamHardwareType.
  ///
  /// In en, this message translates to:
  /// **'Steam hardware type'**
  String get goldbergFieldSteamHardwareType;

  /// No description provided for @goldbergFieldSteamHardwareDefaultConfig.
  ///
  /// In en, this message translates to:
  /// **'Hardware default profile'**
  String get goldbergFieldSteamHardwareDefaultConfig;

  /// No description provided for @goldbergFieldIsUnderProton.
  ///
  /// In en, this message translates to:
  /// **'Pretend to run under Proton'**
  String get goldbergFieldIsUnderProton;

  /// No description provided for @goldbergFieldBranchName.
  ///
  /// In en, this message translates to:
  /// **'Current branch'**
  String get goldbergFieldBranchName;

  /// No description provided for @goldbergFieldIsBetaBranch.
  ///
  /// In en, this message translates to:
  /// **'Report beta branch'**
  String get goldbergFieldIsBetaBranch;

  /// No description provided for @goldbergFieldControllerType.
  ///
  /// In en, this message translates to:
  /// **'Controller type'**
  String get goldbergFieldControllerType;

  /// No description provided for @goldbergFieldCreateSpecificCloudDirs.
  ///
  /// In en, this message translates to:
  /// **'Create configured cloud directories'**
  String get goldbergFieldCreateSpecificCloudDirs;

  /// No description provided for @goldbergFieldOverlayHotkey.
  ///
  /// In en, this message translates to:
  /// **'Show or hide overlay'**
  String get goldbergFieldOverlayHotkey;

  /// No description provided for @goldbergManagerSearchFiles.
  ///
  /// In en, this message translates to:
  /// **'Search files'**
  String get goldbergManagerSearchFiles;

  /// No description provided for @goldbergManagerVisualMode.
  ///
  /// In en, this message translates to:
  /// **'Visual'**
  String get goldbergManagerVisualMode;

  /// No description provided for @goldbergManagerTextMode.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get goldbergManagerTextMode;

  /// No description provided for @goldbergManagerSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get goldbergManagerSave;

  /// No description provided for @goldbergManagerClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get goldbergManagerClose;

  /// No description provided for @goldbergManagerUnsaved.
  ///
  /// In en, this message translates to:
  /// **'Unsaved'**
  String get goldbergManagerUnsaved;

  /// No description provided for @goldbergManagerLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading settings…'**
  String get goldbergManagerLoading;

  /// No description provided for @goldbergManagerNoFiles.
  ///
  /// In en, this message translates to:
  /// **'No settings files'**
  String get goldbergManagerNoFiles;

  /// No description provided for @goldbergManagerNoSearchResults.
  ///
  /// In en, this message translates to:
  /// **'No matching settings files'**
  String get goldbergManagerNoSearchResults;

  /// No description provided for @goldbergManagerAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get goldbergManagerAdd;

  /// No description provided for @goldbergManagerDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get goldbergManagerDelete;

  /// No description provided for @goldbergManagerAddEntry.
  ///
  /// In en, this message translates to:
  /// **'Add entry'**
  String get goldbergManagerAddEntry;

  /// No description provided for @goldbergManagerInvalidText.
  ///
  /// In en, this message translates to:
  /// **'The text is not valid for this setting.'**
  String get goldbergManagerInvalidText;

  /// No description provided for @goldbergManagerKey.
  ///
  /// In en, this message translates to:
  /// **'Key'**
  String get goldbergManagerKey;

  /// No description provided for @goldbergManagerValue.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get goldbergManagerValue;

  /// No description provided for @goldbergManagerId.
  ///
  /// In en, this message translates to:
  /// **'ID'**
  String get goldbergManagerId;

  /// No description provided for @goldbergManagerSection.
  ///
  /// In en, this message translates to:
  /// **'Section'**
  String get goldbergManagerSection;

  /// No description provided for @goldbergManagerLineEditor.
  ///
  /// In en, this message translates to:
  /// **'Line editor'**
  String get goldbergManagerLineEditor;

  /// No description provided for @goldbergManagerSaved.
  ///
  /// In en, this message translates to:
  /// **'Configuration saved'**
  String get goldbergManagerSaved;

  /// No description provided for @goldbergManagerDiscardMessage.
  ///
  /// In en, this message translates to:
  /// **'There are unsaved changes. Discard them before closing?'**
  String get goldbergManagerDiscardMessage;

  /// No description provided for @goldbergManagerLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load configuration'**
  String get goldbergManagerLoadFailed;

  /// No description provided for @goldbergManagerEntries.
  ///
  /// In en, this message translates to:
  /// **'Entries'**
  String get goldbergManagerEntries;

  /// No description provided for @goldbergManagerEntry.
  ///
  /// In en, this message translates to:
  /// **'Entry {index}'**
  String goldbergManagerEntry(int index);

  /// No description provided for @goldbergManagerKeyRequired.
  ///
  /// In en, this message translates to:
  /// **'This key cannot be empty.'**
  String get goldbergManagerKeyRequired;

  /// No description provided for @goldbergManagerInvalidJsonValue.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid JSON value.'**
  String get goldbergManagerInvalidJsonValue;

  /// No description provided for @goldbergManagerSelectLocalAccount.
  ///
  /// In en, this message translates to:
  /// **'Select local Steam account'**
  String get goldbergManagerSelectLocalAccount;

  /// No description provided for @goldbergGetTicket.
  ///
  /// In en, this message translates to:
  /// **'Get encrypted app ticket'**
  String get goldbergGetTicket;

  /// No description provided for @goldbergTicketFromRegistry.
  ///
  /// In en, this message translates to:
  /// **'Find in registry'**
  String get goldbergTicketFromRegistry;

  /// No description provided for @goldbergFillTicket.
  ///
  /// In en, this message translates to:
  /// **'Fill ticket'**
  String get goldbergFillTicket;

  /// No description provided for @goldbergTicketNotFound.
  ///
  /// In en, this message translates to:
  /// **'No encrypted app ticket was found for AppID {appId} in the registry.'**
  String goldbergTicketNotFound(int appId);

  /// No description provided for @goldbergTicketAppIdMismatch.
  ///
  /// In en, this message translates to:
  /// **'The authorization file is for AppID {actual}. The current game is AppID {expected}.'**
  String goldbergTicketAppIdMismatch(int expected, int actual);

  /// No description provided for @goldbergManagerFillCurrentAppId.
  ///
  /// In en, this message translates to:
  /// **'Fill current game\'s AppID'**
  String get goldbergManagerFillCurrentAppId;

  /// No description provided for @goldbergManagerUseConfiguredToolLanguage.
  ///
  /// In en, this message translates to:
  /// **'Use the language selected in the patch tool'**
  String get goldbergManagerUseConfiguredToolLanguage;

  /// No description provided for @goldbergManagerUseGameLanguage.
  ///
  /// In en, this message translates to:
  /// **'Use the language selected for this Steam game'**
  String get goldbergManagerUseGameLanguage;

  /// No description provided for @goldbergConfigField.
  ///
  /// In en, this message translates to:
  /// **'{field, select, new_app_ticket{Generate modern application tickets} gc_token{Include Game Coordinator token} block_unknown_clients{Block unknown clients} steam_deck{Report Steam Deck hardware} steam_hardware_type{Steam hardware type} steam_hardware_default_config{Hardware default profile} is_under_proton{Report running under Proton} enable_account_avatar{Enable account avatars} enable_voice_chat{Enable voice chat} immediate_gameserver_stats{Immediately synchronize server statistics} matchmaking_server_list_actual_type{Return actual server list types} matchmaking_server_details_via_source_query{Query server details using Source} crash_printer_location{Crash report location} disable_leaderboards_create_unknown{Prevent unknown leaderboard creation} allow_unknown_stats{Allow unknown statistics} stat_achievement_progress_functionality{Track statistics linked to achievements} save_only_higher_stat_achievement_progress{Save only higher achievement progress} paginated_achievements_icons{Achievement icons per batch} record_playtime{Record playtime} pause_total_when_unfocused{Pause total playtime when unfocused} pause_session_when_unfocused{Pause session playtime when unfocused} disable_lan_only{Allow external network requests} disable_networking{Disable Steam networking} listen_port{Listening port} offline{Report Steam offline mode} disable_sharing_stats_with_gameserver{Prevent sharing statistics with servers} disable_source_query{Disable Source server queries} share_leaderboards_over_network{Share leaderboards over the network} disable_lobby_creation{Prevent lobby creation} download_steamhttp_requests{Download Steam HTTP responses} achievements_bypass{Always accept achievement updates} force_steamhttp_success{Force Steam HTTP requests to succeed} disable_steamoverlaygameid_env_var{Omit SteamOverlayGameId environment variable} enable_steam_preowned_ids{Enable predefined owned AppIDs} steam_game_stats_reports_dir{Game statistics report directory} free_weekend{Report a free weekend account} use_32bit_inventory_item_ids{Use 32-bit inventory item IDs} account_name{Account name} account_steamid{Account SteamID64} language{Game language} ip_country{Reported country code} ticket{Encrypted application ticket} alt_steamid{Alternate SteamID} alt_steamid_count{Calls before switching SteamID} local_save_path{Local save path} saves_folder_name{Save folder name} is_beta_branch{Report beta branch} branch_name{Current branch} unlock_all{Unlock all DLCs} steam_input{Enable Steam Input} type{Type} create_default_dir{Create the default cloud directory} create_specific_dirs{Create configured cloud directories} enable_experimental_overlay{Enable experimental overlay} hook_delay_sec{Renderer hook delay in seconds} renderer_detector_timeout_sec{Renderer detection timeout in seconds} disable_achievement_notification{Disable achievement notifications} disable_friend_notification{Disable friend notifications} disable_achievement_progress{Disable achievement progress notifications} disable_warning_any{Disable all overlay warnings} disable_warning_bad_appid{Disable invalid AppID warnings} disable_warning_local_save{Disable local save warnings} upload_achievements_icons_to_gpu{Upload achievement icons to the GPU} fps_averaging_window{Frames averaged for FPS} overlay_always_show_user_info{Always show user information} overlay_always_show_fps{Always show FPS} overlay_always_show_frametime{Always show frame time} overlay_always_show_playtime{Always show playtime} enable_screenshot{Enable screenshots} show_button_user_info{Show user information button} show_button_achievements{Show achievements button} show_button_test_achievement{Show test achievement button} show_button_copy_id{Show copy ID button} show_button_screenshots{Show screenshots button} show_button_history{Show notification history button} show_button_settings{Show settings button} show_checkbox_fps{Show FPS checkbox} show_checkbox_frametime{Show frame time checkbox} show_checkbox_playtime{Show playtime checkbox} key_combo{Overlay hotkey} screenshot_combo{Screenshot hotkey} Font_Override{Custom font file} Font_Override_Achievement_Title{Achievement title font} Font_Override_Achievement_Description{Achievement description font} Font_Size{Font size} Font_Size_FPS{FPS font size} Font_Size_Achievement_Title{Achievement title font size} Font_Size_Achievement_Description{Achievement description font size} Font_Achievement_Title_Bold{Bold achievement titles} Icon_Size{Icon size} Font_Glyph_Extra_Spacing_x{Horizontal character spacing} Font_Glyph_Extra_Spacing_y{Vertical character spacing} Notification_R{Notification background red} Notification_G{Notification background green} Notification_B{Notification background blue} Notification_A{Notification background alpha} Notification_Rounding{Notification corner radius} Notification_Margin_x{Notification horizontal margin} Notification_Margin_y{Notification vertical margin} Notification_Animation{Notification animation duration} Notification_Duration_Progress{Progress notification duration} Notification_Duration_Achievement{Achievement notification duration} Notification_Duration_Invitation{Invitation notification duration} Notification_Duration_Chat{Chat notification duration} Notification_Duration_Screenshot{Screenshot notification duration} Achievement_Notification_Delay{Achievement notification delay} Achievement_Unlock_Datetime_Format{Achievement unlock date format} Screenshot_Datetime_Format{Screenshot date format} Show_Notification_History{Show notification history} Show_Achievement_List{Show achievement list} Unlocked_Expanded{Expand unlocked achievements by default} Locked_Expanded{Expand locked achievements by default} Show_Playtime_In_User_Info{Show playtime in user information} Background_R{Overlay background red} Background_G{Overlay background green} Background_B{Overlay background blue} Background_A{Overlay background alpha} Element_R{Element red} Element_G{Element green} Element_B{Element blue} Element_A{Element alpha} ElementHovered_R{Hovered element red} ElementHovered_G{Hovered element green} ElementHovered_B{Hovered element blue} ElementHovered_A{Hovered element alpha} ElementActive_R{Active element red} ElementActive_G{Active element green} ElementActive_B{Active element blue} ElementActive_A{Active element alpha} PosAchievement{Achievement notification position} PosInvitation{Invitation notification position} PosChatMsg{Chat notification position} Stats_Background_R{Statistics background red} Stats_Background_G{Statistics background green} Stats_Background_B{Statistics background blue} Stats_Background_A{Statistics background alpha} Stats_Text_R{Statistics text red} Stats_Text_G{Statistics text green} Stats_Text_B{Statistics text blue} Stats_Text_A{Statistics text alpha} Stats_Pos_x{Statistics horizontal position} Stats_Pos_y{Statistics vertical position} name{Name} displayName{Display name} description{Description} hidden{Hidden} icon{Icon path} icongray{Locked icon path} unlock_percentage{Global unlock percentage} default{Default value} global{Global value} build_id{Build ID} protected{Password protected branch} time_updated{Last updated time} quantity{Quantity} definition{Item definition} title{Title} primary_filename{Primary filename} preview_filename{Preview filename} gc_profile{Game Coordinator profile} gc_version{Game Coordinator version} other{{field}}}'**
  String goldbergConfigField(String field);

  /// No description provided for @jsonEditorKey.
  ///
  /// In en, this message translates to:
  /// **'Key'**
  String get jsonEditorKey;

  /// No description provided for @jsonEditorType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get jsonEditorType;

  /// No description provided for @jsonEditorObject.
  ///
  /// In en, this message translates to:
  /// **'Object'**
  String get jsonEditorObject;

  /// No description provided for @jsonEditorArray.
  ///
  /// In en, this message translates to:
  /// **'Array'**
  String get jsonEditorArray;

  /// No description provided for @jsonEditorString.
  ///
  /// In en, this message translates to:
  /// **'String'**
  String get jsonEditorString;

  /// No description provided for @jsonEditorNumber.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get jsonEditorNumber;

  /// No description provided for @jsonEditorBoolean.
  ///
  /// In en, this message translates to:
  /// **'Boolean'**
  String get jsonEditorBoolean;

  /// No description provided for @jsonEditorNull.
  ///
  /// In en, this message translates to:
  /// **'Null'**
  String get jsonEditorNull;

  /// No description provided for @jsonEditorDuplicateKey.
  ///
  /// In en, this message translates to:
  /// **'This key already exists.'**
  String get jsonEditorDuplicateKey;

  /// No description provided for @goldbergLeaderboardSortMethod.
  ///
  /// In en, this message translates to:
  /// **'Sort method'**
  String get goldbergLeaderboardSortMethod;

  /// No description provided for @goldbergLeaderboardDisplayType.
  ///
  /// In en, this message translates to:
  /// **'Display type'**
  String get goldbergLeaderboardDisplayType;

  /// No description provided for @goldbergClanTag.
  ///
  /// In en, this message translates to:
  /// **'Clan tag'**
  String get goldbergClanTag;

  /// No description provided for @goldbergDocumentName.
  ///
  /// In en, this message translates to:
  /// **'{document, select, main{Main configuration} user{Player identity and saves} app{Application and DLCs} overlay{Overlay and notifications} achievements{Achievement definitions} stats{Statistics} items{Item definitions} default_items{Initial inventory} leaderboards{Leaderboards} mods{Workshop mods} branches{Game branches} gc{Game Coordinator} broadcasts{Broadcast destinations} invites{Automatic invitations} depots{Installed depots} installed_apps{Installed applications} keys{Product keys} groups{Joined Steam groups} clans{Group names and clan tags} languages{Supported languages} appid{Game AppID} interfaces{Steam interface versions} game_controls{Gameplay controls} menu_controls{Menu controls} controller{Controller action mappings} other{Additional configuration}}'**
  String goldbergDocumentName(String document);

  /// No description provided for @goldbergDocumentSummary.
  ///
  /// In en, this message translates to:
  /// **'{document, select, main{Configure authentication tickets, networking, statistics and game compatibility.} user{Set the player name, SteamID64, language and save location reported to the game.} app{Configure the active branch, DLCs, Steam Input and cloud save directories.} overlay{Configure the experimental in-game overlay, notifications, hotkeys and appearance.} achievements{Define internal achievement names, display text and achievement icons.} stats{Define the statistics the game can read or update, their types, initial values and global values.} items{Configure names, types and other game-specific properties by item definition ID.} default_items{Assign an item definition and initial quantity to each inventory instance.} leaderboards{Define leaderboard names, sort methods and score display types.} mods{Provide mod titles, files and previews by Workshop file ID.} branches{List branches and build information that the game can query.} gc{Specify a Game Coordinator profile and version.} broadcasts{Specify additional IP addresses or domains for network discovery broadcasts.} invites{Specify SteamID64 values whose game or lobby invitations are accepted automatically.} depots{Report installed depot IDs; some games use these to identify DLCs.} installed_apps{Report the listed AppIDs as installed; this does not install any games.} keys{Provide CD keys or proof-of-purchase keys requested by the game.} groups{Report the Steam group IDs the player has joined.} clans{Configure group IDs, names and the clan tags shown in games.} languages{List supported Steam API language codes; the first entry is also the fallback language.} appid{Specify the Steam AppID used by this game.} interfaces{Record the interface version names used by the original Steam API.} game_controls{Bind buttons, sticks and triggers to the gameplay action set.} menu_controls{Bind navigation, select, back and other actions in the menu action set.} controller{Configure another controller action set for this game.} other{Edit additional configuration for this game.}}'**
  String goldbergDocumentSummary(String document);

  /// No description provided for @goldbergDocumentFormat.
  ///
  /// In en, this message translates to:
  /// **'{format, select, ini{INI: use [section] headers and key=value entries. Booleans use 1 for enabled and 0 for disabled. Enter numbers directly and keep only the options you need to override. Lines beginning with # or ; are comments.} achievements{JSON array: each entry is an achievement object, and name is its internal game identifier. icon and icongray paths are relative to steam_settings; unlock_percentage is 0–100. Keep the original value types.} stats{JSON array: each entry contains name, type, default and global. Use int, float or avgrate for type, with matching default and global values.} items{JSON object: each key is an item definition ID and each value is its property object. Use IDs and properties belonging to the game, and retain unknown properties.} default_items{JSON object: each key is an inventory instance ID. definition refers to an item definition ID, and quantity is its initial amount. This is separate from item definitions.} mods{JSON object keyed by Workshop file ID. primary_filename names a file under steam_settings/mods/the-ID; preview_filename names an image under steam_settings/mod_images/the-ID.} branches{JSON array: entries describe branches and may contain name, description, protected, build_id and time_updated. The application setting branch_name must match a name here.} gc{JSON object: gc_profile is a profile name and gc_version is a version number. Use values appropriate for the game.} leaderboards{One NAME=sort=display entry per line. sort: 0=none, 1=ascending, 2=descending. display: 0=none, 1=numeric, 2=seconds, 3=milliseconds. Use the internal leaderboard names queried by the game.} broadcasts{Enter one IP address or domain per line, without key=value syntax. These are destinations for discovery broadcast packets.} invites{Enter one SteamID64 per line. An existing empty file accepts invitations from anyone. When IDs are listed, only their invitations are accepted automatically; other invitations remain in the overlay.} depots{Enter one decimal depot ID per line. Do not substitute an AppID or a depot manifest ID.} installed_apps{Enter one decimal AppID per line. 4294967295 is not allowed. Removing the file differs from saving an empty file, which represents an empty list.} keys{Enter AppID=product-key on each line. Lines beginning with # are comments, and blank lines are ignored. Account passwords do not belong here.} groups{Enter one 64-bit Steam group ID per line, rather than a player SteamID64, group URL, name or tag.} clans{Each line contains a group ID, name and tag separated by tabs; visual editing inserts the separators. Use a valid 64-bit group ID.} languages{Enter one Steam API language code per line, such as english, schinese or japanese. The player language should be listed here; otherwise the emulator uses the first entry.} appid{The file contains one decimal AppID, optionally followed by a newline. Do not enter a game name or store URL.} interfaces{Enter one interface version identifier from the original DLL per line, such as SteamClient015. Generate these from the original game DLL instead of guessing version numbers.} controller{Use action=button on each line, separating multiple buttons with commas. Sticks and triggers may use action=analog-input=input-mode. Action names and action-set filenames must match the game; controller support is for XInput.} text{Plain text configuration: enter one line at a time according to the game or tool version, preserving the meaning of existing entries.} json{Use a valid JSON object or array, double-quoted strings, no comments and no trailing commas. Preserve existing properties and value types.} other{Plain text configuration: enter one line at a time according to the game or tool version, preserving the meaning of existing entries.}}'**
  String goldbergDocumentFormat(String format);

  /// No description provided for @goldbergFieldDescription.
  ///
  /// In en, this message translates to:
  /// **'{field, select, new_app_ticket{Generate a modern authentication ticket; very old games may need this disabled.} gc_token{Include a Game Coordinator token in the modern authentication ticket.} block_unknown_clients{Make the game server accept connections only from legitimate Steam clients and known emulators.} steam_deck{Legacy Steam Deck switch. This option is deprecated; use the Steam hardware type instead.} steam_hardware_type{0=ordinary device, 1=Steam Deck, 2=Steam Machine, 3=Steam Frame. This changes the hardware type reported to the game.} steam_hardware_default_config{0=automatic or unspecified; 1/2/3/4=low/medium/high/maximum; 5/6/7=Deck/Machine/Frame. When unspecified, the emulator can derive a profile from the hardware type.} is_under_proton{Report to the game that it is running under Proton.} enable_account_avatar{Enable account avatars; an avatar image must also be provided.} enable_voice_chat{Enable experimental voice chat. The package notes that it can increase resource usage, reduce performance or cause crashes.} immediate_gameserver_stats{Synchronize user statistics and achievements immediately instead of waiting for the next callback. The package recommends leaving this disabled.} matchmaking_server_list_actual_type{Return the requested server-list type instead of always reporting LAN servers. The package notes that this can break some games.} matchmaking_server_details_via_source_query{Retrieve matchmaking server details with a real Source query instead of local broadcast data. The package notes that this can break some games.} crash_printer_location{Output file for basic crash logging. Relative paths start at the emulator DLL directory; leave empty to keep it unspecified.} disable_leaderboards_create_unknown{Disable the default behavior that creates unknown leaderboards and reports successful lookups.} allow_unknown_stats{Allow updates to statistics missing from the definitions; otherwise those requests are rejected.} stat_achievement_progress_functionality{Write progress and show overlay notifications for statistics tied to achievements. Disable this to reduce disk writes and notifications from frequent updates.} save_only_higher_stat_achievement_progress{Save linked achievement progress only when it increases, avoiding repeated lower-value writes. The statistic itself is unchanged.} paginated_achievements_icons{Achievements whose icons are loaded per callback; each has locked and unlocked icons. -1 disables loading and 0 loads on demand. Large batches can delay startup.} record_playtime{Record playtime.txt in the game GSE save directory, updating every minute and continuing across launches.} pause_total_when_unfocused{Pause total playtime recording while the game window is unfocused.} pause_session_when_unfocused{Pause session playtime recording while the game window is unfocused.} disable_lan_only{Windows experimental builds only: stop hooking system networking APIs and allow external requests.} disable_networking{Disable Steam networking interfaces and related features such as lobbies. Direct system-network requests remain possible.} listen_port{UDP/TCP listening port, 0–65535, default 47584. Players connecting together should use the same port.} offline{Report Steam offline mode, mainly changing BLoggedOn. This does not disconnect system networking.} disable_sharing_stats_with_gameserver{Do not share statistics or achievements with game servers; also disable ISteamGameServerStats.} disable_source_query{Do not send game-server details to the server browser. Applies only to game servers.} share_leaderboards_over_network{Share leaderboard scores with players on the same network and game. Synchronization may be incomplete.} disable_lobby_creation{Prevent the game from creating lobbies through Steam matchmaking.} download_steamhttp_requests{Download Steam HTTP responses into steam_settings/http. External requests must be allowed and Steam networking enabled; native system HTTP calls are not covered.} achievements_bypass{Make the achievement-setting API always return success as a compatibility workaround.} force_steamhttp_success{Make Steam HTTP sends always return success as a compatibility workaround.} disable_steamoverlaygameid_env_var{Omit SteamOverlayGameId to help Steam Input work when the game is added as a non-Steam title.} enable_steam_preowned_ids{Include the emulator preset list of owned application and DLC IDs, used by some Source games.} steam_game_stats_reports_dir{Write ISteamGameStats reports here. Empty disables output and the directory must be writable. Relative paths start at the DLL directory.} free_weekend{Report the player as a free-weekend participant, which can affect game-specific rewards or achievements.} use_32bit_inventory_item_ids{Generate only 32-bit inventory instance IDs for older games that mishandle 64-bit IDs.} account_name{The player name reported to the game; it can be selected from a local Steam account.} account_steamid{SteamID64 reported to the game. Enter decimal digits or select a local account. The emulator ignores invalid IDs and generates another one.} ticket{A Base64-encoded encrypted application ticket. Paste the encoded value without quotes or line breaks.} alt_steamid{An alternate SteamID for encrypted saves; set this only when an existing save requires that identity.} alt_steamid_count{Number of API calls before the emulator switches to the alternate SteamID.} language{Use a Steam API language code listed in supported languages, such as english or schinese.} ip_country{The two-letter ISO country code returned to the game, such as US or CN.} local_save_path{Override global save and settings storage with an absolute path or a path relative to the emulator DLL. Setting this makes the emulator ignore the global settings directory.} saves_folder_name{Base folder name for global saves. Used only when no local save path is set.} is_beta_branch{Report a beta branch instead of the default non-beta branch.} branch_name{The active branch name must exist in the branch definitions; otherwise the emulator uses public.} unlock_all{1 reports all DLCs as unlocked; 0 reports only the listed DLCs. Some games check hidden or nonexistent DLCs, so choose according to the game.} steam_input{Enable Steam Input. Action sets in the controller directory also enable it automatically; controller support is for XInput.} controller_type{Controller type reported to Steam Input; choose an Xbox, PlayStation or Switch identifier.} create_default_dir{Create the default cloud-save directory for the current account and AppID under Steam userdata at startup.} create_specific_dirs{Create the cloud-save directories listed for the current OS at startup, for games that require them to exist.} dlc_entry{Use a decimal DLC AppID as the key and the DLC name as its value, with one entry per DLC. Replace example IDs with game-specific ones.} app_path{Use an application or DLC AppID as the key and its install directory as the value. Relative paths start at the Steam API DLL directory; an empty value explicitly reports no path.} cloud_path{Use keys such as dir1 and dir2 for directories to create at startup. The example shows the double-colon syntax for cloud directory variables.} enable_experimental_overlay{Enable the experimental in-game overlay; a supporting emulator build is required, and crashes are possible.} hook_delay_sec{Seconds to wait before attempting to detect and hook a renderer such as DirectX or OpenGL.} renderer_detector_timeout_sec{Renderer detection timeout, in seconds.} disable_achievement_notification{Hide achievement-unlock notifications without changing achievement state.} disable_friend_notification{Hide notifications for friend invitations and chat messages.} disable_achievement_progress{Hide achievement-progress notifications without changing achievement or statistic progress.} disable_warning_any{Hide all warnings in the overlay.} disable_warning_bad_appid{Hide invalid-AppID warnings in the overlay.} disable_warning_local_save{Hide local-save configuration warnings in the overlay.} upload_achievements_icons_to_gpu{Upload achievement icons to the GPU for display. Disabling avoids frame drops from repeated failed uploads, but the overlay will not show the icons.} fps_averaging_window{Frames used to average FPS and frame time, minimum 1. Larger values smooth the display but hide short-term changes.} overlay_always_show_user_info{Keep user information visible when the main overlay is closed.} overlay_always_show_fps{Keep FPS visible without opening the main overlay.} overlay_always_show_frametime{Keep frame time visible without opening the main overlay.} overlay_always_show_playtime{Keep playtime visible without opening the main overlay.} enable_screenshot{Enable the screenshot hotkey. Disabling it leaves the screenshot gallery and pinned images available.} overlay_button{Show or hide the corresponding overlay button or checkbox: 1=show, 0=hide.} key_combo{Hotkey to show or hide the overlay; join keys with +, for example shift + tab.} screenshot_combo{Screenshot hotkey, using the same syntax as the overlay hotkey, for example f12.} font_file{Custom TrueType font. Absolute paths are allowed; relative paths are searched in this game steam_settings/fonts first, then the global fonts directory. Empty uses the default font.} font_size{Global overlay font size. Multiples of 16 are recommended for the built-in font.} independent_font_size{Independent font size; values at or below 0 use the global overlay font size.} font_achievement_title_bold{Use bold text for achievement titles without changing their descriptions.} icon_size{Size used when loading achievement icons, affecting both overlay icons and images returned by related APIs.} glyph_spacing{Extra horizontal or vertical spacing between font characters.} color{Red, green, blue or alpha component of the color, normally 0–1. Alpha 0 is transparent and 1 is opaque.} active_color{Color component for active interface elements. The package default -1 keeps the default configuration; otherwise use 0–1.} notification_rounding{Corner rounding for notification backgrounds.} notification_margin{Horizontal or vertical margin around notifications.} notification_animation{Notification animation duration in seconds; 0 disables animation.} notification_duration{How long this notification type stays visible, in seconds.} achievement_notification_delay{Minimum seconds between achievement notifications; 0 displays all notifications immediately.} datetime_format{Use strftime date/time syntax. Output is limited to 79 characters; longer output uses the built-in format.} show_notification_history{Show notification history by default when the overlay opens.} show_achievement_list{Show the achievement-list window by default when the overlay opens.} unlocked_expanded{Expand unlocked achievements by default when the achievement list opens.} locked_expanded{Expand locked achievements by default when the achievement list opens.} show_playtime_in_user_info{Show playtime in user information; playtime recording must also be enabled in the main configuration.} notification_position{Notification position: top/bot means top/bottom, and left/center/right selects its horizontal alignment.} stats_pos_x{Horizontal FPS-panel position, 0–1: 0=left and 1=right.} stats_pos_y{Vertical FPS-panel position, 0–1: 0=top and 1=bottom.} other{}}'**
  String goldbergFieldDescription(String field);

  /// No description provided for @goldbergFormatHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Format and editing guide'**
  String get goldbergFormatHelpTitle;

  /// No description provided for @goldbergFormatHelpAction.
  ///
  /// In en, this message translates to:
  /// **'Format and editing guide'**
  String get goldbergFormatHelpAction;

  /// No description provided for @goldbergExampleTitle.
  ///
  /// In en, this message translates to:
  /// **'Format example'**
  String get goldbergExampleTitle;

  /// No description provided for @goldbergFieldKeyLabel.
  ///
  /// In en, this message translates to:
  /// **'Configuration key'**
  String get goldbergFieldKeyLabel;

  /// No description provided for @goldbergFormatHelpExampleNote.
  ///
  /// In en, this message translates to:
  /// **'Examples explain the format only. Replace IDs, names and paths with values for this game; examples are not written automatically.'**
  String get goldbergFormatHelpExampleNote;

  /// No description provided for @offlinePatchInstallTitle.
  ///
  /// In en, this message translates to:
  /// **'Install offline patch'**
  String get offlinePatchInstallTitle;

  /// No description provided for @offlinePatchDeploy.
  ///
  /// In en, this message translates to:
  /// **'Deploy'**
  String get offlinePatchDeploy;

  /// No description provided for @offlinePatchBasicSettings.
  ///
  /// In en, this message translates to:
  /// **'Basic settings'**
  String get offlinePatchBasicSettings;

  /// No description provided for @offlinePatchBuildMode.
  ///
  /// In en, this message translates to:
  /// **'Deployment mode'**
  String get offlinePatchBuildMode;

  /// No description provided for @offlinePatchBuildSingle.
  ///
  /// In en, this message translates to:
  /// **'Single player · Standard Steam API'**
  String get offlinePatchBuildSingle;

  /// No description provided for @offlinePatchBuildLan.
  ///
  /// In en, this message translates to:
  /// **'LAN multiplayer · Steam API'**
  String get offlinePatchBuildLan;

  /// No description provided for @offlinePatchBuildOnlineFix.
  ///
  /// In en, this message translates to:
  /// **'LAN multiplayer · OnlineFix compatible'**
  String get offlinePatchBuildOnlineFix;

  /// No description provided for @offlinePatchBuildOnlineFixHelp.
  ///
  /// In en, this message translates to:
  /// **'Allows multiplayer patches to reach external sign-in services and enables GBE LAN networking and the overlay for friend invitations in games supporting Steam invitation APIs.'**
  String get offlinePatchBuildOnlineFixHelp;

  /// No description provided for @offlinePatchBuildClient.
  ///
  /// In en, this message translates to:
  /// **'LAN multiplayer · SteamClient injection'**
  String get offlinePatchBuildClient;

  /// No description provided for @offlinePatchGameExecutable.
  ///
  /// In en, this message translates to:
  /// **'Game executable'**
  String get offlinePatchGameExecutable;

  /// No description provided for @offlinePatchSteamSavePath.
  ///
  /// In en, this message translates to:
  /// **'Use Steam save location'**
  String get offlinePatchSteamSavePath;

  /// No description provided for @offlinePatchSteamSaveUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Available after selecting a local Steam account and game.'**
  String get offlinePatchSteamSaveUnavailable;

  /// No description provided for @offlinePatchSteamless.
  ///
  /// In en, this message translates to:
  /// **'Steamless unpacking'**
  String get offlinePatchSteamless;

  /// No description provided for @offlinePatchUnpackAction.
  ///
  /// In en, this message translates to:
  /// **'Unpack manually'**
  String get offlinePatchUnpackAction;

  /// No description provided for @offlinePatchUtilities.
  ///
  /// In en, this message translates to:
  /// **'Patch tools'**
  String get offlinePatchUtilities;

  /// No description provided for @offlinePatchGoldbergPackages.
  ///
  /// In en, this message translates to:
  /// **'Goldberg versions'**
  String get offlinePatchGoldbergPackages;

  /// No description provided for @offlinePatchSteamlessPackages.
  ///
  /// In en, this message translates to:
  /// **'Steamless versions'**
  String get offlinePatchSteamlessPackages;

  /// No description provided for @offlinePatchRedeploy.
  ///
  /// In en, this message translates to:
  /// **'Redeploy'**
  String get offlinePatchRedeploy;

  /// No description provided for @offlinePatchUnsupportedFeature.
  ///
  /// In en, this message translates to:
  /// **'This option is unavailable with the installed single-player patch.'**
  String get offlinePatchUnsupportedFeature;

  /// No description provided for @offlinePatchSteamApiMissing.
  ///
  /// In en, this message translates to:
  /// **'No Steam API DLL was found in the selected directory.'**
  String get offlinePatchSteamApiMissing;

  /// No description provided for @offlinePatchExecutableRequired.
  ///
  /// In en, this message translates to:
  /// **'Select the game executable first.'**
  String get offlinePatchExecutableRequired;

  /// No description provided for @offlinePatchInvalidExecutable.
  ///
  /// In en, this message translates to:
  /// **'Select a valid Windows executable inside the game directory.'**
  String get offlinePatchInvalidExecutable;

  /// No description provided for @offlinePatchInvalidPe.
  ///
  /// In en, this message translates to:
  /// **'The file is not a supported Windows x86 or x64 executable.'**
  String get offlinePatchInvalidPe;

  /// No description provided for @offlinePatchInvalidBackup.
  ///
  /// In en, this message translates to:
  /// **'The backup record could not be read. See details.'**
  String get offlinePatchInvalidBackup;

  /// No description provided for @offlinePatchInvalidUnpackedOutput.
  ///
  /// In en, this message translates to:
  /// **'Steamless did not produce a valid unpacked executable. The original file was preserved.'**
  String get offlinePatchInvalidUnpackedOutput;

  /// No description provided for @offlinePatchSourceChanged.
  ///
  /// In en, this message translates to:
  /// **'The original executable changed during unpacking. Select it again and retry.'**
  String get offlinePatchSourceChanged;

  /// No description provided for @goldbergGenerateInfo.
  ///
  /// In en, this message translates to:
  /// **'Generate game configuration'**
  String get goldbergGenerateInfo;

  /// No description provided for @goldbergGeneratingInfo.
  ///
  /// In en, this message translates to:
  /// **'Generating…'**
  String get goldbergGeneratingInfo;

  /// No description provided for @goldbergGenerationLeavePageWarning.
  ///
  /// In en, this message translates to:
  /// **'Leaving this page will interrupt generation.'**
  String get goldbergGenerationLeavePageWarning;

  /// No description provided for @goldbergGenerateHint.
  ///
  /// In en, this message translates to:
  /// **'Fetch available definitions for this AppID; some data may be unavailable. Existing configuration takes priority. Generated content is staged in the draft and written to the current location only when saved.'**
  String get goldbergGenerateHint;

  /// No description provided for @goldbergGenerateApplication.
  ///
  /// In en, this message translates to:
  /// **'Languages, depots and branches'**
  String get goldbergGenerateApplication;

  /// No description provided for @goldbergGenerateLocalConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Local game configuration'**
  String get goldbergGenerateLocalConfiguration;

  /// No description provided for @goldbergGenerateInterfaces.
  ///
  /// In en, this message translates to:
  /// **'Steam interface versions'**
  String get goldbergGenerateInterfaces;

  /// No description provided for @goldbergGenerateTaskTitle.
  ///
  /// In en, this message translates to:
  /// **'Generate configuration · {game}'**
  String goldbergGenerateTaskTitle(String game);

  /// No description provided for @goldbergGenerateProgress.
  ///
  /// In en, this message translates to:
  /// **'{phase} · {completed}/{total}'**
  String goldbergGenerateProgress(String phase, int completed, int total);

  /// No description provided for @goldbergGenerateDlc.
  ///
  /// In en, this message translates to:
  /// **'DLC definitions'**
  String get goldbergGenerateDlc;

  /// No description provided for @goldbergGenerateSchema.
  ///
  /// In en, this message translates to:
  /// **'Achievement and stat definitions'**
  String get goldbergGenerateSchema;

  /// No description provided for @goldbergGenerateInventory.
  ///
  /// In en, this message translates to:
  /// **'Item definitions'**
  String get goldbergGenerateInventory;

  /// No description provided for @goldbergGenerateControllers.
  ///
  /// In en, this message translates to:
  /// **'Controller configuration'**
  String get goldbergGenerateControllers;

  /// No description provided for @goldbergGenerateImages.
  ///
  /// In en, this message translates to:
  /// **'Achievement icons'**
  String get goldbergGenerateImages;

  /// No description provided for @goldbergGenerateComplete.
  ///
  /// In en, this message translates to:
  /// **'Definition retrieval completed'**
  String get goldbergGenerateComplete;

  /// No description provided for @goldbergGeneratePartial.
  ///
  /// In en, this message translates to:
  /// **'Some definitions were retrieved'**
  String get goldbergGeneratePartial;

  /// No description provided for @goldbergGenerateStaged.
  ///
  /// In en, this message translates to:
  /// **'{count} files pending save'**
  String goldbergGenerateStaged(int count);

  /// No description provided for @goldbergGenerateCount.
  ///
  /// In en, this message translates to:
  /// **'{count} entries'**
  String goldbergGenerateCount(int count);

  /// No description provided for @goldbergGenerateCached.
  ///
  /// In en, this message translates to:
  /// **'Using game definitions from the local cache.'**
  String get goldbergGenerateCached;

  /// No description provided for @goldbergGenerateInvalidData.
  ///
  /// In en, this message translates to:
  /// **'The returned definitions could not be parsed. Existing configuration was preserved.'**
  String get goldbergGenerateInvalidData;

  /// No description provided for @goldbergGenerateUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable. Steam account access may be required, or the game may not publish these definitions.'**
  String get goldbergGenerateUnavailable;

  /// No description provided for @goldbergGenerateStatusComplete.
  ///
  /// In en, this message translates to:
  /// **'Retrieved'**
  String get goldbergGenerateStatusComplete;

  /// No description provided for @goldbergGenerateStatusPartial.
  ///
  /// In en, this message translates to:
  /// **'Partial'**
  String get goldbergGenerateStatusPartial;

  /// No description provided for @goldbergGenerateStatusUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get goldbergGenerateStatusUnavailable;

  /// No description provided for @goldbergGenerateStatusEmpty.
  ///
  /// In en, this message translates to:
  /// **'No data'**
  String get goldbergGenerateStatusEmpty;

  /// No description provided for @steamlessConfigurationTitle.
  ///
  /// In en, this message translates to:
  /// **'Steamless options'**
  String get steamlessConfigurationTitle;

  /// No description provided for @steamlessKeepBind.
  ///
  /// In en, this message translates to:
  /// **'Keep .bind section'**
  String get steamlessKeepBind;

  /// No description provided for @steamlessKeepBindHelp.
  ///
  /// In en, this message translates to:
  /// **'Preserve the executable\'s .bind section. Enabled by default.'**
  String get steamlessKeepBindHelp;

  /// No description provided for @steamlessKeepStub.
  ///
  /// In en, this message translates to:
  /// **'Keep DOS stub'**
  String get steamlessKeepStub;

  /// No description provided for @steamlessKeepStubHelp.
  ///
  /// In en, this message translates to:
  /// **'Preserve the original DOS stub data.'**
  String get steamlessKeepStubHelp;

  /// No description provided for @steamlessRealign.
  ///
  /// In en, this message translates to:
  /// **'Realign sections'**
  String get steamlessRealign;

  /// No description provided for @steamlessRealignHelp.
  ///
  /// In en, this message translates to:
  /// **'Realign the sections in the unpacked executable.'**
  String get steamlessRealignHelp;

  /// No description provided for @steamlessRecalculateChecksum.
  ///
  /// In en, this message translates to:
  /// **'Recalculate checksum'**
  String get steamlessRecalculateChecksum;

  /// No description provided for @steamlessRecalculateChecksumHelp.
  ///
  /// In en, this message translates to:
  /// **'Recalculate the unpacked executable\'s PE checksum.'**
  String get steamlessRecalculateChecksumHelp;

  /// No description provided for @steamlessExperimental.
  ///
  /// In en, this message translates to:
  /// **'Experimental features'**
  String get steamlessExperimental;

  /// No description provided for @steamlessExperimentalHelp.
  ///
  /// In en, this message translates to:
  /// **'Enable experimental processing provided by the installed Steamless version.'**
  String get steamlessExperimentalHelp;

  /// No description provided for @steamlessStartUnpack.
  ///
  /// In en, this message translates to:
  /// **'Start unpacking'**
  String get steamlessStartUnpack;

  /// No description provided for @uiCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get uiCopy;

  /// No description provided for @uiCut.
  ///
  /// In en, this message translates to:
  /// **'Cut'**
  String get uiCut;

  /// No description provided for @uiPaste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get uiPaste;

  /// No description provided for @steamExitRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not ask Steam to exit normally.'**
  String get steamExitRequestFailed;

  /// No description provided for @steamExitTimedOut.
  ///
  /// In en, this message translates to:
  /// **'Steam did not exit within the timeout.'**
  String get steamExitTimedOut;

  /// No description provided for @steamUpdateCheckBlocked.
  ///
  /// In en, this message translates to:
  /// **'Allow Steam update checks and forced updates above before triggering an update.'**
  String get steamUpdateCheckBlocked;

  /// No description provided for @triggerSteamUpdate.
  ///
  /// In en, this message translates to:
  /// **'Trigger Steam update check'**
  String get triggerSteamUpdate;

  /// No description provided for @triggerSteamUpdateHint.
  ///
  /// In en, this message translates to:
  /// **'Exit Steam normally, request a client update check, then restart Steam.'**
  String get triggerSteamUpdateHint;

  /// No description provided for @triggerSteamUpdateDescription.
  ///
  /// In en, this message translates to:
  /// **'Steam will exit normally and restart to check for client updates. Allow both Steam update options before continuing.'**
  String get triggerSteamUpdateDescription;

  /// No description provided for @steamUpdateTriggered.
  ///
  /// In en, this message translates to:
  /// **'Steam has restarted with an update check requested.'**
  String get steamUpdateTriggered;

  /// No description provided for @checkSteamSignaturesAtStartup.
  ///
  /// In en, this message translates to:
  /// **'Check Steam signature updates at startup'**
  String get checkSteamSignaturesAtStartup;

  /// No description provided for @checkSteamSignatureUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check Steam signature updates'**
  String get checkSteamSignatureUpdates;

  /// No description provided for @updateSteamSignatures.
  ///
  /// In en, this message translates to:
  /// **'Update Steam signatures'**
  String get updateSteamSignatures;

  /// No description provided for @steamSignatureUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Steam signature update available · {build}'**
  String steamSignatureUpdateAvailable(String build);

  /// No description provided for @steamSignatureUpdateFiles.
  ///
  /// In en, this message translates to:
  /// **'{count} signature files to update'**
  String steamSignatureUpdateFiles(int count);

  /// No description provided for @steamSignaturesUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated {count} Steam signature files. Restart Steam to apply them.'**
  String steamSignaturesUpdated(int count);

  /// No description provided for @steamSignatureUpdateChanged.
  ///
  /// In en, this message translates to:
  /// **'The Steam version or signature source changed. Check for signature updates again.'**
  String get steamSignatureUpdateChanged;

  /// No description provided for @deleteSteamSignatures.
  ///
  /// In en, this message translates to:
  /// **'Delete Steam signatures'**
  String get deleteSteamSignatures;

  /// No description provided for @deleteSteamSignaturesDescription.
  ///
  /// In en, this message translates to:
  /// **'Clear cached signatures so the kernel can fetch them from the saved source the next time Steam starts.'**
  String get deleteSteamSignaturesDescription;

  /// No description provided for @deleteSteamSignaturesConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Steam will exit before its signature files are deleted from the current kernel installation. The kernel will fetch signatures from the saved source the next time Steam starts.'**
  String get deleteSteamSignaturesConfirmation;

  /// No description provided for @steamSignaturesDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted {count} Steam signature files. The kernel will fetch them when Steam next starts.'**
  String steamSignaturesDeleted(int count);

  /// No description provided for @mpPickPorts.
  ///
  /// In en, this message translates to:
  /// **'Choose ports'**
  String get mpPickPorts;

  /// No description provided for @mpPickSinglePort.
  ///
  /// In en, this message translates to:
  /// **'Choose a port'**
  String get mpPickSinglePort;

  /// No description provided for @mpPickerManual.
  ///
  /// In en, this message translates to:
  /// **'Add manually'**
  String get mpPickerManual;

  /// No description provided for @mpPickerProtocol.
  ///
  /// In en, this message translates to:
  /// **'Protocol'**
  String get mpPickerProtocol;

  /// No description provided for @mpPickerAddress.
  ///
  /// In en, this message translates to:
  /// **'Local or LAN address'**
  String get mpPickerAddress;

  /// No description provided for @mpPickerAddressInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a local or LAN IPv4 address or a hostname that resolves to one.'**
  String get mpPickerAddressInvalid;

  /// No description provided for @mpPickerMap.
  ///
  /// In en, this message translates to:
  /// **'Map to a different port'**
  String get mpPickerMap;

  /// No description provided for @mpPickerExposed.
  ///
  /// In en, this message translates to:
  /// **'Mapped port'**
  String get mpPickerExposed;

  /// No description provided for @mpPickerConflict.
  ///
  /// In en, this message translates to:
  /// **'This protocol already uses that mapped port. Remove the conflicting entry or choose another port.'**
  String get mpPickerConflict;

  /// No description provided for @mpPickerLimit.
  ///
  /// In en, this message translates to:
  /// **'You can track up to 32 applications.'**
  String get mpPickerLimit;

  /// No description provided for @mpPickerOnePort.
  ///
  /// In en, this message translates to:
  /// **'Only one port can be shared. Choosing a port or tracking an app replaces your current selection.'**
  String get mpPickerOnePort;

  /// No description provided for @mpPickerUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Open Selected and remove ports that use unsupported protocols.'**
  String get mpPickerUnsupported;

  /// No description provided for @mpPickerInvalid.
  ///
  /// In en, this message translates to:
  /// **'The saved port settings are invalid. Choose ports again.'**
  String get mpPickerInvalid;

  /// No description provided for @mpPickerProcesses.
  ///
  /// In en, this message translates to:
  /// **'Local processes'**
  String get mpPickerProcesses;

  /// No description provided for @mpPickerSearch.
  ///
  /// In en, this message translates to:
  /// **'Search by process name or port'**
  String get mpPickerSearch;

  /// No description provided for @mpPickerHideTemporary.
  ///
  /// In en, this message translates to:
  /// **'Hide ephemeral ports'**
  String get mpPickerHideTemporary;

  /// No description provided for @mpPickerBackground.
  ///
  /// In en, this message translates to:
  /// **'Show background services ({count})'**
  String mpPickerBackground(int count);

  /// No description provided for @mpPickerAddAll.
  ///
  /// In en, this message translates to:
  /// **'Add all visible ports for this process'**
  String get mpPickerAddAll;

  /// No description provided for @mpPickerTrack.
  ///
  /// In en, this message translates to:
  /// **'Track'**
  String get mpPickerTrack;

  /// No description provided for @mpPickerTrackHelp.
  ///
  /// In en, this message translates to:
  /// **'Tracking uses the full executable path to find listening ports. Filters only affect this list.'**
  String get mpPickerTrackHelp;

  /// No description provided for @mpPickerExclude.
  ///
  /// In en, this message translates to:
  /// **'Exclude from tracking'**
  String get mpPickerExclude;

  /// No description provided for @mpPickerExcludeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Separate ports or ranges with commas, for example 80,443,9000-9010.'**
  String get mpPickerExcludeInvalid;

  /// No description provided for @mpPickerNoPorts.
  ///
  /// In en, this message translates to:
  /// **'No matching listening ports'**
  String get mpPickerNoPorts;

  /// No description provided for @mpPickerScanFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read local listening ports. Refresh to try again.'**
  String get mpPickerScanFailed;

  /// No description provided for @mpTitle.
  ///
  /// In en, this message translates to:
  /// **'Multiplayer'**
  String get mpTitle;

  /// No description provided for @mpSummary.
  ///
  /// In en, this message translates to:
  /// **'Host or join a room using shared game ports or a virtual LAN.'**
  String get mpSummary;

  /// No description provided for @mpMethod.
  ///
  /// In en, this message translates to:
  /// **'Connection method'**
  String get mpMethod;

  /// No description provided for @mpHost.
  ///
  /// In en, this message translates to:
  /// **'Host a room'**
  String get mpHost;

  /// No description provided for @mpJoin.
  ///
  /// In en, this message translates to:
  /// **'Join a room'**
  String get mpJoin;

  /// No description provided for @mpLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave room'**
  String get mpLeave;

  /// No description provided for @mpEnd.
  ///
  /// In en, this message translates to:
  /// **'Close room'**
  String get mpEnd;

  /// No description provided for @mpOpening.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get mpOpening;

  /// No description provided for @mpHosting.
  ///
  /// In en, this message translates to:
  /// **'Hosting'**
  String get mpHosting;

  /// No description provided for @mpJoined.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get mpJoined;

  /// No description provided for @mpStopping.
  ///
  /// In en, this message translates to:
  /// **'Stopping…'**
  String get mpStopping;

  /// No description provided for @mpAddress.
  ///
  /// In en, this message translates to:
  /// **'Game address'**
  String get mpAddress;

  /// No description provided for @mpLanLocal.
  ///
  /// In en, this message translates to:
  /// **'Your virtual IP'**
  String get mpLanLocal;

  /// No description provided for @mpLanDevices.
  ///
  /// In en, this message translates to:
  /// **'LAN devices'**
  String get mpLanDevices;

  /// No description provided for @mpCode.
  ///
  /// In en, this message translates to:
  /// **'Invite code'**
  String get mpCode;

  /// No description provided for @mpCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get mpCopy;

  /// No description provided for @mpCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get mpCopied;

  /// No description provided for @mpPeers.
  ///
  /// In en, this message translates to:
  /// **'Connected players: {count}'**
  String mpPeers(int count);

  /// No description provided for @mpSettings.
  ///
  /// In en, this message translates to:
  /// **'Connection settings'**
  String get mpSettings;

  /// No description provided for @mpPickPng.
  ///
  /// In en, this message translates to:
  /// **'Choose a PNG image'**
  String get mpPickPng;

  /// No description provided for @mpImagePathInvalid.
  ///
  /// In en, this message translates to:
  /// **'Choose a PNG image with a file path of at most 4,096 bytes.'**
  String get mpImagePathInvalid;

  /// No description provided for @mpPorts.
  ///
  /// In en, this message translates to:
  /// **'Game ports'**
  String get mpPorts;

  /// No description provided for @mpPortsRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one port to share.'**
  String get mpPortsRequired;

  /// No description provided for @mpPortsLimit.
  ///
  /// In en, this message translates to:
  /// **'This plugin can share up to {count, plural, =1{1 port} other{{count} ports}}. Choose ports manually or adjust tracking.'**
  String mpPortsLimit(int count);

  /// No description provided for @mpPortsFixed.
  ///
  /// In en, this message translates to:
  /// **'Shared ports are locked when you create the room.'**
  String get mpPortsFixed;

  /// No description provided for @mpPrimaryConflict.
  ///
  /// In en, this message translates to:
  /// **'The primary port already uses this service or mapped port. Choose another port.'**
  String get mpPrimaryConflict;

  /// No description provided for @mpPrimaryFixed.
  ///
  /// In en, this message translates to:
  /// **'The primary port locks when you create the room. You can add extra ports from the lobby.'**
  String get mpPrimaryFixed;

  /// No description provided for @mpWaitingForPort.
  ///
  /// In en, this message translates to:
  /// **'Wait for the game to open a port or choose one manually.'**
  String get mpWaitingForPort;

  /// No description provided for @mpResolvedPorts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 matching port} other{{count} matching ports}}'**
  String mpResolvedPorts(int count);

  /// No description provided for @mpPortCount.
  ///
  /// In en, this message translates to:
  /// **'{ports} manual ports, {apps} tracked apps'**
  String mpPortCount(int ports, int apps);

  /// No description provided for @mpShared.
  ///
  /// In en, this message translates to:
  /// **'Shared ports'**
  String get mpShared;

  /// No description provided for @mpSharedFixed.
  ///
  /// In en, this message translates to:
  /// **'Locked shared ports'**
  String get mpSharedFixed;

  /// No description provided for @mpWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the game to open ports'**
  String get mpWaiting;

  /// No description provided for @mpNoSharedPorts.
  ///
  /// In en, this message translates to:
  /// **'No ports shared yet'**
  String get mpNoSharedPorts;

  /// No description provided for @mpWaitingForHost.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the host to share ports'**
  String get mpWaitingForHost;

  /// No description provided for @mpLocal.
  ///
  /// In en, this message translates to:
  /// **'Local ports'**
  String get mpLocal;

  /// No description provided for @mpPluginFolder.
  ///
  /// In en, this message translates to:
  /// **'Open multiplayer plugin folder'**
  String get mpPluginFolder;

  /// No description provided for @mpMissing.
  ///
  /// In en, this message translates to:
  /// **'No multiplayer plugins found'**
  String get mpMissing;

  /// No description provided for @mpInvalid.
  ///
  /// In en, this message translates to:
  /// **'Check the manifests, executables and duplicate IDs for these plugins.'**
  String get mpInvalid;

  /// No description provided for @mpConfigError.
  ///
  /// In en, this message translates to:
  /// **'Check the required fields and settings.'**
  String get mpConfigError;

  /// No description provided for @mpRuntimeError.
  ///
  /// In en, this message translates to:
  /// **'The multiplayer engine could not start. Check the installation.'**
  String get mpRuntimeError;

  /// No description provided for @mpProtocolError.
  ///
  /// In en, this message translates to:
  /// **'The plugin returned invalid data.'**
  String get mpProtocolError;

  /// No description provided for @mpLaunchError.
  ///
  /// In en, this message translates to:
  /// **'The multiplayer plugin failed to start or exited unexpectedly.'**
  String get mpLaunchError;

  /// No description provided for @mpDisconnected.
  ///
  /// In en, this message translates to:
  /// **'The room connection was lost.'**
  String get mpDisconnected;

  /// No description provided for @mpTimeout.
  ///
  /// In en, this message translates to:
  /// **'Connection timed out. Try again.'**
  String get mpTimeout;

  /// No description provided for @mpBindError.
  ///
  /// In en, this message translates to:
  /// **'Could not bind the local game port. Check if it is in use.'**
  String get mpBindError;

  /// No description provided for @mpInviteError.
  ///
  /// In en, this message translates to:
  /// **'Invalid invite code for this connection method.'**
  String get mpInviteError;

  /// No description provided for @mpPortError.
  ///
  /// In en, this message translates to:
  /// **'Check your port rules. Valid ports range from 1 to 65535.'**
  String get mpPortError;

  /// No description provided for @mpClearHistoryMessage.
  ///
  /// In en, this message translates to:
  /// **'Remove all session history? Saved room presets will still be available.'**
  String get mpClearHistoryMessage;

  /// No description provided for @mpError.
  ///
  /// In en, this message translates to:
  /// **'Multiplayer operation failed ({code})'**
  String mpError(String code);

  /// No description provided for @mpFriends.
  ///
  /// In en, this message translates to:
  /// **'Invite friends'**
  String get mpFriends;

  /// No description provided for @mpNoFriends.
  ///
  /// In en, this message translates to:
  /// **'No friends yet'**
  String get mpNoFriends;

  /// No description provided for @mpNoOnlineFriends.
  ///
  /// In en, this message translates to:
  /// **'No friends online'**
  String get mpNoOnlineFriends;

  /// No description provided for @mpFriendOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get mpFriendOnline;

  /// No description provided for @mpFriendOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get mpFriendOffline;

  /// No description provided for @mpHideOffline.
  ///
  /// In en, this message translates to:
  /// **'Hide offline friends'**
  String get mpHideOffline;

  /// No description provided for @mpShowOffline.
  ///
  /// In en, this message translates to:
  /// **'Show offline friends'**
  String get mpShowOffline;

  /// No description provided for @mpSendInvite.
  ///
  /// In en, this message translates to:
  /// **'Send invite code'**
  String get mpSendInvite;

  /// No description provided for @mpSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get mpSent;

  /// No description provided for @mpSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not send the invitation. Try again.'**
  String get mpSendFailed;

  /// No description provided for @mpAccount.
  ///
  /// In en, this message translates to:
  /// **'Multiplayer account'**
  String get mpAccount;

  /// No description provided for @mpPlayerProfile.
  ///
  /// In en, this message translates to:
  /// **'Player profile'**
  String get mpPlayerProfile;

  /// No description provided for @mpSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Signed in'**
  String get mpSignedIn;

  /// No description provided for @mpCheckingAccount.
  ///
  /// In en, this message translates to:
  /// **'Checking sign-in status'**
  String get mpCheckingAccount;

  /// No description provided for @mpAccountUnknown.
  ///
  /// In en, this message translates to:
  /// **'Sign-in status unknown'**
  String get mpAccountUnknown;

  /// No description provided for @mpPlayerNameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid nickname of up to 256 bytes.'**
  String get mpPlayerNameInvalid;

  /// No description provided for @mpCheck.
  ///
  /// In en, this message translates to:
  /// **'Check sign-in status'**
  String get mpCheck;

  /// No description provided for @mpSignedOut.
  ///
  /// In en, this message translates to:
  /// **'Signed out'**
  String get mpSignedOut;

  /// No description provided for @mpLoginWait.
  ///
  /// In en, this message translates to:
  /// **'Complete authorization in your browser'**
  String get mpLoginWait;

  /// No description provided for @mpLoginOpen.
  ///
  /// In en, this message translates to:
  /// **'Open authorization page'**
  String get mpLoginOpen;

  /// No description provided for @mpLoginError.
  ///
  /// In en, this message translates to:
  /// **'Could not open the authorization page.'**
  String get mpLoginError;

  /// No description provided for @mpSaved.
  ///
  /// In en, this message translates to:
  /// **'Multiplayer settings saved'**
  String get mpSaved;

  /// No description provided for @mpSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save multiplayer settings.'**
  String get mpSaveError;

  /// No description provided for @mpRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh plugins'**
  String get mpRefresh;

  /// No description provided for @mpTrackExecutable.
  ///
  /// In en, this message translates to:
  /// **'Choose a game executable to track'**
  String get mpTrackExecutable;

  /// No description provided for @mpPluginHint.
  ///
  /// In en, this message translates to:
  /// **'Put the plugin folder in the multiplayer plugin directory, then refresh. Run only trusted plugins.'**
  String get mpPluginHint;

  /// No description provided for @mpTracking.
  ///
  /// In en, this message translates to:
  /// **'Tracked apps'**
  String get mpTracking;

  /// No description provided for @mpRefreshAccount.
  ///
  /// In en, this message translates to:
  /// **'Refresh account'**
  String get mpRefreshAccount;

  /// No description provided for @mpPickerSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected ({count})'**
  String mpPickerSelected(int count);

  /// No description provided for @mpPickerProcessInfo.
  ///
  /// In en, this message translates to:
  /// **'PID {pid} · {memory}'**
  String mpPickerProcessInfo(int pid, String memory);

  /// No description provided for @mpPickerMappedTo.
  ///
  /// In en, this message translates to:
  /// **'Mapped to port {port}'**
  String mpPickerMappedTo(int port);

  /// No description provided for @mpPickerTracking.
  ///
  /// In en, this message translates to:
  /// **'Tracking · {name}'**
  String mpPickerTracking(String name);

  /// No description provided for @mpShowCode.
  ///
  /// In en, this message translates to:
  /// **'Show invite code'**
  String get mpShowCode;

  /// No description provided for @mpHideCode.
  ///
  /// In en, this message translates to:
  /// **'Hide invite code'**
  String get mpHideCode;

  /// No description provided for @mpPluginManager.
  ///
  /// In en, this message translates to:
  /// **'Manage multiplayer plugins'**
  String get mpPluginManager;

  /// No description provided for @mpBuiltinPlugins.
  ///
  /// In en, this message translates to:
  /// **'Built-in plugins'**
  String get mpBuiltinPlugins;

  /// No description provided for @mpExternalPlugins.
  ///
  /// In en, this message translates to:
  /// **'External plugins'**
  String get mpExternalPlugins;

  /// No description provided for @mpNoExternalPlugins.
  ///
  /// In en, this message translates to:
  /// **'No external plugins installed'**
  String get mpNoExternalPlugins;

  /// No description provided for @mpInstallPlugin.
  ///
  /// In en, this message translates to:
  /// **'Install plugin'**
  String get mpInstallPlugin;

  /// No description provided for @mpDropPlugin.
  ///
  /// In en, this message translates to:
  /// **'Drop a plugin ZIP or folder here to install it.'**
  String get mpDropPlugin;

  /// No description provided for @mpPluginId.
  ///
  /// In en, this message translates to:
  /// **'Plugin ID'**
  String get mpPluginId;

  /// No description provided for @mpPluginEntry.
  ///
  /// In en, this message translates to:
  /// **'Entry point'**
  String get mpPluginEntry;

  /// No description provided for @mpReleaseTag.
  ///
  /// In en, this message translates to:
  /// **'Release tag'**
  String get mpReleaseTag;

  /// No description provided for @mpInstallGithub.
  ///
  /// In en, this message translates to:
  /// **'Install from GitHub'**
  String get mpInstallGithub;

  /// No description provided for @mpInstallGithubHint.
  ///
  /// In en, this message translates to:
  /// **'Enter a repository URL to download the Windows x64 plugin package from the latest stable release.'**
  String get mpInstallGithubHint;

  /// No description provided for @mpInstallZip.
  ///
  /// In en, this message translates to:
  /// **'Choose a ZIP archive'**
  String get mpInstallZip;

  /// No description provided for @mpInstallDirectory.
  ///
  /// In en, this message translates to:
  /// **'Choose a plugin folder'**
  String get mpInstallDirectory;

  /// No description provided for @mpInstallDirectoryHint.
  ///
  /// In en, this message translates to:
  /// **'Select the folder containing plugin.toml.'**
  String get mpInstallDirectoryHint;

  /// No description provided for @mpInstallTrust.
  ///
  /// In en, this message translates to:
  /// **'Plugins can run programs on your computer. Check the source and install only plugins you trust.'**
  String get mpInstallTrust;

  /// No description provided for @mpUpdatePlugin.
  ///
  /// In en, this message translates to:
  /// **'Update plugin'**
  String get mpUpdatePlugin;

  /// No description provided for @mpUpdateWarning.
  ///
  /// In en, this message translates to:
  /// **'This will replace all files in the plugin folder.'**
  String get mpUpdateWarning;

  /// No description provided for @mpUninstallPlugin.
  ///
  /// In en, this message translates to:
  /// **'Uninstall plugin'**
  String get mpUninstallPlugin;

  /// No description provided for @mpUninstallWarning.
  ///
  /// In en, this message translates to:
  /// **'The plugin folder below and all its files will be deleted.'**
  String get mpUninstallWarning;

  /// No description provided for @mpInstalled.
  ///
  /// In en, this message translates to:
  /// **'Multiplayer plugin installed'**
  String get mpInstalled;

  /// No description provided for @mpUpdated.
  ///
  /// In en, this message translates to:
  /// **'Multiplayer plugin updated'**
  String get mpUpdated;

  /// No description provided for @mpUninstalled.
  ///
  /// In en, this message translates to:
  /// **'Multiplayer plugin uninstalled'**
  String get mpUninstalled;

  /// No description provided for @mpPluginCurrent.
  ///
  /// In en, this message translates to:
  /// **'This plugin is up to date'**
  String get mpPluginCurrent;

  /// No description provided for @mpInvalidRepo.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid GitHub repository URL.'**
  String get mpInvalidRepo;

  /// No description provided for @mpReleaseMissing.
  ///
  /// In en, this message translates to:
  /// **'The latest stable release has no unique Windows x64 ZIP package. Download the package manually and install it locally.'**
  String get mpReleaseMissing;

  /// No description provided for @mpDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not fetch the release or download the plugin. Check the repository URL and your connection.'**
  String get mpDownloadFailed;

  /// No description provided for @mpGithubRateLimited.
  ///
  /// In en, this message translates to:
  /// **'GitHub’s request limit has been reached. Try again later or download the Windows x64 ZIP from Releases and drop it onto the plugin manager.'**
  String get mpGithubRateLimited;

  /// No description provided for @mpPackageInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid package. Check plugin.toml, the language files, and the plugin entry point.'**
  String get mpPackageInvalid;

  /// No description provided for @mpPluginConflict.
  ///
  /// In en, this message translates to:
  /// **'The plugin ID or folder conflicts with an existing installation. Check the source and installation folder.'**
  String get mpPluginConflict;

  /// No description provided for @mpPluginLocked.
  ///
  /// In en, this message translates to:
  /// **'Finish the current multiplayer task to manage plugins.'**
  String get mpPluginLocked;

  /// No description provided for @mpEmptyRoom.
  ///
  /// In en, this message translates to:
  /// **'Start now and share ports from the lobby.'**
  String get mpEmptyRoom;

  /// No description provided for @mpBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse rooms'**
  String get mpBrowse;

  /// No description provided for @mpRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent sessions'**
  String get mpRecent;

  /// No description provided for @mpAllHistory.
  ///
  /// In en, this message translates to:
  /// **'Session history'**
  String get mpAllHistory;

  /// No description provided for @mpNoHistory.
  ///
  /// In en, this message translates to:
  /// **'No recent sessions'**
  String get mpNoHistory;

  /// No description provided for @mpNoHistoryHint.
  ///
  /// In en, this message translates to:
  /// **'Rooms appear here after you host or join.'**
  String get mpNoHistoryHint;

  /// No description provided for @mpRejoin.
  ///
  /// In en, this message translates to:
  /// **'Join again'**
  String get mpRejoin;

  /// No description provided for @mpRehost.
  ///
  /// In en, this message translates to:
  /// **'Host again'**
  String get mpRehost;

  /// No description provided for @mpRemember.
  ///
  /// In en, this message translates to:
  /// **'Save session history'**
  String get mpRemember;

  /// No description provided for @mpPreferences.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get mpPreferences;

  /// No description provided for @mpConnection.
  ///
  /// In en, this message translates to:
  /// **'Connection settings'**
  String get mpConnection;

  /// No description provided for @mpLobbySettings.
  ///
  /// In en, this message translates to:
  /// **'Room settings'**
  String get mpLobbySettings;

  /// No description provided for @mpMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get mpMembers;

  /// No description provided for @mpOwner.
  ///
  /// In en, this message translates to:
  /// **'Host'**
  String get mpOwner;

  /// No description provided for @mpMemberDetails.
  ///
  /// In en, this message translates to:
  /// **'Member details'**
  String get mpMemberDetails;

  /// No description provided for @mpMemberCanChat.
  ///
  /// In en, this message translates to:
  /// **'Supports room chat'**
  String get mpMemberCanChat;

  /// No description provided for @mpMemberNoChat.
  ///
  /// In en, this message translates to:
  /// **'Room chat unavailable'**
  String get mpMemberNoChat;

  /// No description provided for @mpGuest.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get mpGuest;

  /// No description provided for @mpSelf.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get mpSelf;

  /// No description provided for @mpMemberGone.
  ///
  /// In en, this message translates to:
  /// **'This player has left the room.'**
  String get mpMemberGone;

  /// No description provided for @mpMemberId.
  ///
  /// In en, this message translates to:
  /// **'Member ID'**
  String get mpMemberId;

  /// No description provided for @mpOpenProfile.
  ///
  /// In en, this message translates to:
  /// **'Open profile'**
  String get mpOpenProfile;

  /// No description provided for @mpPluginVersion.
  ///
  /// In en, this message translates to:
  /// **'Plugin version'**
  String get mpPluginVersion;

  /// No description provided for @mpKick.
  ///
  /// In en, this message translates to:
  /// **'Kick'**
  String get mpKick;

  /// No description provided for @mpBan.
  ///
  /// In en, this message translates to:
  /// **'Ban'**
  String get mpBan;

  /// No description provided for @mpUnban.
  ///
  /// In en, this message translates to:
  /// **'Unban'**
  String get mpUnban;

  /// No description provided for @mpBanList.
  ///
  /// In en, this message translates to:
  /// **'Banned players'**
  String get mpBanList;

  /// No description provided for @mpBanListEmpty.
  ///
  /// In en, this message translates to:
  /// **'No one is banned from this room'**
  String get mpBanListEmpty;

  /// No description provided for @mpConfirmKick.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from this room? They can rejoin.'**
  String mpConfirmKick(String name);

  /// No description provided for @mpConfirmBan.
  ///
  /// In en, this message translates to:
  /// **'Ban {name} from this room? They will be removed and cannot rejoin with this identity until you lift the ban or close the room.'**
  String mpConfirmBan(String name);

  /// No description provided for @mpKicked.
  ///
  /// In en, this message translates to:
  /// **'The host removed you from the room.'**
  String get mpKicked;

  /// No description provided for @mpBanned.
  ///
  /// In en, this message translates to:
  /// **'The host has banned you from this room.'**
  String get mpBanned;

  /// No description provided for @mpLinkRoute.
  ///
  /// In en, this message translates to:
  /// **'Connection type'**
  String get mpLinkRoute;

  /// No description provided for @mpLinkDirect.
  ///
  /// In en, this message translates to:
  /// **'Direct P2P'**
  String get mpLinkDirect;

  /// No description provided for @mpLinkRelay.
  ///
  /// In en, this message translates to:
  /// **'Relay'**
  String get mpLinkRelay;

  /// No description provided for @mpLinkViaHost.
  ///
  /// In en, this message translates to:
  /// **'Via host'**
  String get mpLinkViaHost;

  /// No description provided for @mpLinkUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown route'**
  String get mpLinkUnknown;

  /// No description provided for @mpLinkPing.
  ///
  /// In en, this message translates to:
  /// **'Transport ping'**
  String get mpLinkPing;

  /// No description provided for @mpEndToEnd.
  ///
  /// In en, this message translates to:
  /// **'End-to-end RTT'**
  String get mpEndToEnd;

  /// No description provided for @mpProbeAll.
  ///
  /// In en, this message translates to:
  /// **'Test latency to all members'**
  String get mpProbeAll;

  /// No description provided for @mpProbe.
  ///
  /// In en, this message translates to:
  /// **'Test latency'**
  String get mpProbe;

  /// No description provided for @mpProbing.
  ///
  /// In en, this message translates to:
  /// **'Testing…'**
  String get mpProbing;

  /// No description provided for @mpProbeTimeout.
  ///
  /// In en, this message translates to:
  /// **'Test timed out'**
  String get mpProbeTimeout;

  /// No description provided for @mpPingMs.
  ///
  /// In en, this message translates to:
  /// **'Ping {ms} ms'**
  String mpPingMs(int ms);

  /// No description provided for @mpProbeMs.
  ///
  /// In en, this message translates to:
  /// **'End-to-end {ms} ms'**
  String mpProbeMs(int ms);

  /// No description provided for @mpLinkLocal.
  ///
  /// In en, this message translates to:
  /// **'Incoming quality'**
  String get mpLinkLocal;

  /// No description provided for @mpLinkRemote.
  ///
  /// In en, this message translates to:
  /// **'Outgoing quality'**
  String get mpLinkRemote;

  /// No description provided for @mpLinkMs.
  ///
  /// In en, this message translates to:
  /// **'{ms} ms'**
  String mpLinkMs(int ms);

  /// No description provided for @mpLinkQuality.
  ///
  /// In en, this message translates to:
  /// **'{value}%'**
  String mpLinkQuality(int value);

  /// No description provided for @mpChat.
  ///
  /// In en, this message translates to:
  /// **'Room chat'**
  String get mpChat;

  /// No description provided for @mpMessage.
  ///
  /// In en, this message translates to:
  /// **'Type a message'**
  String get mpMessage;

  /// No description provided for @mpSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get mpSend;

  /// No description provided for @mpChatStart.
  ///
  /// In en, this message translates to:
  /// **'Say hello to the room'**
  String get mpChatStart;

  /// No description provided for @mpLongMessage.
  ///
  /// In en, this message translates to:
  /// **'The message is too long. Shorten it and try again.'**
  String get mpLongMessage;

  /// No description provided for @mpEmptyLobby.
  ///
  /// In en, this message translates to:
  /// **'No rooms available'**
  String get mpEmptyLobby;

  /// No description provided for @mpFriendsRooms.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get mpFriendsRooms;

  /// No description provided for @mpPublicRooms.
  ///
  /// In en, this message translates to:
  /// **'All rooms'**
  String get mpPublicRooms;

  /// No description provided for @mpRoomSearch.
  ///
  /// In en, this message translates to:
  /// **'Search rooms or hosts'**
  String get mpRoomSearch;

  /// No description provided for @mpLocked.
  ///
  /// In en, this message translates to:
  /// **'Password required'**
  String get mpLocked;

  /// No description provided for @mpFull.
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get mpFull;

  /// No description provided for @mpPickGame.
  ///
  /// In en, this message translates to:
  /// **'Choose game'**
  String get mpPickGame;

  /// No description provided for @mpNoGame.
  ///
  /// In en, this message translates to:
  /// **'No game selected'**
  String get mpNoGame;

  /// No description provided for @mpRoomUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This plugin is disabled or missing.'**
  String get mpRoomUnavailable;

  /// No description provided for @mpJoinHint.
  ///
  /// In en, this message translates to:
  /// **'Enter invite code'**
  String get mpJoinHint;

  /// No description provided for @mpEditPorts.
  ///
  /// In en, this message translates to:
  /// **'Configure ports'**
  String get mpEditPorts;

  /// No description provided for @mpExtraPorts.
  ///
  /// In en, this message translates to:
  /// **'Extra ports'**
  String get mpExtraPorts;

  /// No description provided for @mpEditExtraPorts.
  ///
  /// In en, this message translates to:
  /// **'Configure extra ports'**
  String get mpEditExtraPorts;

  /// No description provided for @mpHistoryDisabled.
  ///
  /// In en, this message translates to:
  /// **'History is off'**
  String get mpHistoryDisabled;

  /// No description provided for @mpClearHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear session history'**
  String get mpClearHistory;

  /// No description provided for @mpPreset.
  ///
  /// In en, this message translates to:
  /// **'Room presets'**
  String get mpPreset;

  /// No description provided for @mpPresetName.
  ///
  /// In en, this message translates to:
  /// **'Preset name'**
  String get mpPresetName;

  /// No description provided for @mpNoneEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable a plugin to get started'**
  String get mpNoneEnabled;

  /// No description provided for @mpInviteNeeded.
  ///
  /// In en, this message translates to:
  /// **'Enter an invite code for this session.'**
  String get mpInviteNeeded;

  /// No description provided for @mpStatusBar.
  ///
  /// In en, this message translates to:
  /// **'Show multiplayer status in the title bar'**
  String get mpStatusBar;

  /// No description provided for @mpReturnRoom.
  ///
  /// In en, this message translates to:
  /// **'Return to room'**
  String get mpReturnRoom;

  /// No description provided for @mpCoreSettings.
  ///
  /// In en, this message translates to:
  /// **'Core settings'**
  String get mpCoreSettings;

  /// No description provided for @mpVirtualLan.
  ///
  /// In en, this message translates to:
  /// **'Virtual LAN'**
  String get mpVirtualLan;

  /// No description provided for @mpAdapter.
  ///
  /// In en, this message translates to:
  /// **'Virtual adapter'**
  String get mpAdapter;

  /// No description provided for @mpAdapterHint.
  ///
  /// In en, this message translates to:
  /// **'MTU, subnet, game discovery and firewall'**
  String get mpAdapterHint;

  /// No description provided for @mpAdapterShared.
  ///
  /// In en, this message translates to:
  /// **'These settings apply to all plugins that use this adapter, starting with the next session.'**
  String get mpAdapterShared;

  /// No description provided for @mpAdapterMtu.
  ///
  /// In en, this message translates to:
  /// **'This plugin recommends an MTU of {mtu} bytes.'**
  String mpAdapterMtu(int mtu);

  /// No description provided for @mpAdapterPorts.
  ///
  /// In en, this message translates to:
  /// **'Separate ports or ranges from 1 to 65535 with commas. The tcp: and udp: prefixes are optional.'**
  String get mpAdapterPorts;

  /// No description provided for @mpNoRelays.
  ///
  /// In en, this message translates to:
  /// **'No relay locations available'**
  String get mpNoRelays;

  /// No description provided for @mpPluginSettings.
  ///
  /// In en, this message translates to:
  /// **'Plugin settings'**
  String get mpPluginSettings;

  /// No description provided for @mpJoinCode.
  ///
  /// In en, this message translates to:
  /// **'Join by code'**
  String get mpJoinCode;

  /// No description provided for @mpRoomSettings.
  ///
  /// In en, this message translates to:
  /// **'Room settings'**
  String get mpRoomSettings;

  /// No description provided for @mpRememberRoom.
  ///
  /// In en, this message translates to:
  /// **'Remember room settings'**
  String get mpRememberRoom;

  /// No description provided for @mpRememberPorts.
  ///
  /// In en, this message translates to:
  /// **'Remember ports'**
  String get mpRememberPorts;

  /// No description provided for @mpRememberAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get mpRememberAll;

  /// No description provided for @mpRememberManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get mpRememberManual;

  /// No description provided for @mpRememberTracked.
  ///
  /// In en, this message translates to:
  /// **'Tracked'**
  String get mpRememberTracked;

  /// No description provided for @mpRememberNone.
  ///
  /// In en, this message translates to:
  /// **'Start empty'**
  String get mpRememberNone;

  /// No description provided for @mpLibraryTrack.
  ///
  /// In en, this message translates to:
  /// **'Auto-track the selected game'**
  String get mpLibraryTrack;

  /// No description provided for @mpTrackMissing.
  ///
  /// In en, this message translates to:
  /// **'Game executable not found yet. Select it manually in the port picker.'**
  String get mpTrackMissing;

  /// No description provided for @mpCheckingRelease.
  ///
  /// In en, this message translates to:
  /// **'Checking the plugin release'**
  String get mpCheckingRelease;

  /// No description provided for @mpCheckingPackage.
  ///
  /// In en, this message translates to:
  /// **'Checking the plugin package'**
  String get mpCheckingPackage;

  /// No description provided for @mpConfirmInstall.
  ///
  /// In en, this message translates to:
  /// **'Waiting for installation confirmation'**
  String get mpConfirmInstall;

  /// No description provided for @mpSessionEnded.
  ///
  /// In en, this message translates to:
  /// **'Session ended'**
  String get mpSessionEnded;

  /// No description provided for @mpEndBeforeMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Leave the multiplayer room before continuing.'**
  String get mpEndBeforeMaintenance;

  /// No description provided for @mpCopyInvite.
  ///
  /// In en, this message translates to:
  /// **'Copy invite code'**
  String get mpCopyInvite;

  /// No description provided for @mpPortChanges.
  ///
  /// In en, this message translates to:
  /// **'Sharing {count} ports'**
  String mpPortChanges(int count);

  /// No description provided for @mpTrackSeconds.
  ///
  /// In en, this message translates to:
  /// **'Tracking interval (s)'**
  String get mpTrackSeconds;

  /// No description provided for @mpExcludeTCP.
  ///
  /// In en, this message translates to:
  /// **'Exclude TCP ports'**
  String get mpExcludeTCP;

  /// No description provided for @mpExcludeUDP.
  ///
  /// In en, this message translates to:
  /// **'Exclude UDP ports'**
  String get mpExcludeUDP;

  /// No description provided for @mpTrackNote.
  ///
  /// In en, this message translates to:
  /// **'Global exclusions apply to tracked programs. Manual ports are still shared.'**
  String get mpTrackNote;

  /// No description provided for @mpTrackSettings.
  ///
  /// In en, this message translates to:
  /// **'Port tracking'**
  String get mpTrackSettings;

  /// No description provided for @mpAvatars.
  ///
  /// In en, this message translates to:
  /// **'Show player avatars from plugins'**
  String get mpAvatars;

  /// No description provided for @mpInterface.
  ///
  /// In en, this message translates to:
  /// **'Interface and history'**
  String get mpInterface;

  /// No description provided for @mpAppearance.
  ///
  /// In en, this message translates to:
  /// **'Room appearance'**
  String get mpAppearance;

  /// No description provided for @mpRoomBackground.
  ///
  /// In en, this message translates to:
  /// **'Room background'**
  String get mpRoomBackground;

  /// No description provided for @mpGameArt.
  ///
  /// In en, this message translates to:
  /// **'Game artwork'**
  String get mpGameArt;

  /// No description provided for @mpGameArtHint.
  ///
  /// In en, this message translates to:
  /// **'Use the selected game’s artwork or Orbit when unavailable.'**
  String get mpGameArtHint;

  /// No description provided for @mpOrbit.
  ///
  /// In en, this message translates to:
  /// **'Orbit'**
  String get mpOrbit;

  /// No description provided for @mpSunset.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get mpSunset;

  /// No description provided for @mpPeaks.
  ///
  /// In en, this message translates to:
  /// **'Peaks'**
  String get mpPeaks;

  /// No description provided for @mpNameplate.
  ///
  /// In en, this message translates to:
  /// **'My nameplate'**
  String get mpNameplate;

  /// No description provided for @mpFrame.
  ///
  /// In en, this message translates to:
  /// **'Avatar frame'**
  String get mpFrame;

  /// No description provided for @mpRing.
  ///
  /// In en, this message translates to:
  /// **'Halo'**
  String get mpRing;

  /// No description provided for @mpStarlight.
  ///
  /// In en, this message translates to:
  /// **'Starlight'**
  String get mpStarlight;

  /// No description provided for @mpNameColor.
  ///
  /// In en, this message translates to:
  /// **'Name and frame color'**
  String get mpNameColor;

  /// No description provided for @mpLocalAppearance.
  ///
  /// In en, this message translates to:
  /// **'Only visible on this device.'**
  String get mpLocalAppearance;

  /// No description provided for @mpNextRoom.
  ///
  /// In en, this message translates to:
  /// **'Tracking and memory settings apply to the next room.'**
  String get mpNextRoom;

  /// No description provided for @mpHideLocked.
  ///
  /// In en, this message translates to:
  /// **'Hide password-protected rooms'**
  String get mpHideLocked;

  /// No description provided for @mpHideFull.
  ///
  /// In en, this message translates to:
  /// **'Hide full rooms'**
  String get mpHideFull;

  /// No description provided for @mpNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching rooms'**
  String get mpNoMatches;

  /// No description provided for @mpNoPing.
  ///
  /// In en, this message translates to:
  /// **'Unmeasured'**
  String get mpNoPing;

  /// No description provided for @mpMeasure.
  ///
  /// In en, this message translates to:
  /// **'Measure relay latency'**
  String get mpMeasure;

  /// No description provided for @mpWaitingApproval.
  ///
  /// In en, this message translates to:
  /// **'Awaiting approval'**
  String get mpWaitingApproval;

  /// No description provided for @mpApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get mpApprove;

  /// No description provided for @mpRemap.
  ///
  /// In en, this message translates to:
  /// **'Change local port'**
  String get mpRemap;

  /// No description provided for @mpRevoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get mpRevoke;

  /// No description provided for @mpLocalPort.
  ///
  /// In en, this message translates to:
  /// **'Local port'**
  String get mpLocalPort;

  /// No description provided for @mpRangeError.
  ///
  /// In en, this message translates to:
  /// **'Check the numeric range.'**
  String get mpRangeError;

  /// No description provided for @mpRoomPluginInfo.
  ///
  /// In en, this message translates to:
  /// **'Connection settings apply to the next session.'**
  String get mpRoomPluginInfo;

  /// No description provided for @mpRoomPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter room password'**
  String get mpRoomPassword;

  /// No description provided for @mpAnonymous.
  ///
  /// In en, this message translates to:
  /// **'Anonymous mode'**
  String get mpAnonymous;

  /// No description provided for @mpMemberDivider.
  ///
  /// In en, this message translates to:
  /// **'Resize member list'**
  String get mpMemberDivider;

  /// No description provided for @mpPortsDivider.
  ///
  /// In en, this message translates to:
  /// **'Resize port panel'**
  String get mpPortsDivider;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
