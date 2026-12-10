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
/// import 'generated/app_localizations.dart';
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

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// Application title
  ///
  /// In en, this message translates to:
  /// **'Trail'**
  String get appTitle;

  /// Generic cancel action
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Generic close action
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// Generic retry action
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// Generic save action
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// Generic delete action
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// Generic continue action
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueAction;

  /// Username field label
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username;

  /// Password field label
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// Generic import action
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get importAction;

  /// Generic preview label
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get preview;

  /// Accessibility label for a dialog
  ///
  /// In en, this message translates to:
  /// **'{title} dialog'**
  String dialogSemantics(String title);

  /// Tooltip for closing a dialog
  ///
  /// In en, this message translates to:
  /// **'Close dialog'**
  String get closeDialog;

  /// Accessibility label shown while the application starts
  ///
  /// In en, this message translates to:
  /// **'Starting Trail, attempt {attempt}'**
  String startingAppAttempt(int attempt);

  /// Status shown while the terminal runtime is initialized
  ///
  /// In en, this message translates to:
  /// **'Preparing terminal runtime…'**
  String get preparingTerminalRuntime;

  /// Status shown in a new terminal tab while its first renderable frame loads
  ///
  /// In en, this message translates to:
  /// **'Loading {profile}…'**
  String loadingTerminalSession(String profile);

  /// Startup failure stage label
  ///
  /// In en, this message translates to:
  /// **'Stage: {stage}'**
  String startupStage(String stage);

  /// Action that retries application startup
  ///
  /// In en, this message translates to:
  /// **'Retry startup'**
  String get retryStartup;

  /// Title or action for data service settings
  ///
  /// In en, this message translates to:
  /// **'Data service settings'**
  String get dataServiceSettings;

  /// Action that connects to the configured data service
  ///
  /// In en, this message translates to:
  /// **'Connect and continue'**
  String get connectAndContinue;

  /// Confirmation title for disabling the data service
  ///
  /// In en, this message translates to:
  /// **'Disable the data service?'**
  String get disableDataServiceQuestion;

  /// Explanation shown before disabling the data service
  ///
  /// In en, this message translates to:
  /// **'This explicitly switches to local-terminal-only mode on the next startup attempt. No API process will start; existing remote data is not deleted.'**
  String get disableDataServiceExplanation;

  /// Action that switches to local-terminal-only mode
  ///
  /// In en, this message translates to:
  /// **'Use local terminal'**
  String get useLocalTerminal;

  /// Data service recovery dialog title
  ///
  /// In en, this message translates to:
  /// **'Data service recovery'**
  String get dataServiceRecovery;

  /// Message shown when the data service configuration cannot be read
  ///
  /// In en, this message translates to:
  /// **'The current configuration could not be read. You can still explicitly select Disabled.'**
  String get configurationReadFailed;

  /// Recovery instructions for reconnecting to the data service
  ///
  /// In en, this message translates to:
  /// **'Reconnect to the configured remote origin before startup retries. The origin cannot be changed here.'**
  String get reconnectConfiguredOrigin;

  /// Optional imported master-key field label
  ///
  /// In en, this message translates to:
  /// **'Master key from another device (optional)'**
  String get masterKeyFromAnotherDeviceOptional;

  /// Help text for importing a master key
  ///
  /// In en, this message translates to:
  /// **'Paste an exported ianvs-key-v1 key when this device does not already have it.'**
  String get masterKeyImportHelp;

  /// Recovery message when the local data service failed to start
  ///
  /// In en, this message translates to:
  /// **'The local data service could not start. Select local terminal mode to continue without an API. Local API data is retained.'**
  String get localDataServiceStartFailed;

  /// Recovery message when the app already uses local terminal mode
  ///
  /// In en, this message translates to:
  /// **'The app is already in local terminal mode. Retry startup or save that mode again to clear its recovery lock.'**
  String get alreadyUsingLocalTerminal;

  /// Action that reconnects the data service and retries startup
  ///
  /// In en, this message translates to:
  /// **'Reconnect and retry'**
  String get reconnectAndRetry;

  /// Explanation of automatic Apple master-key synchronization
  ///
  /// In en, this message translates to:
  /// **'The master key is stored and synchronized automatically through iCloud Keychain. No key entry is required.'**
  String get appleMasterKeySynchronized;

  /// Error shown when master-key import is unavailable
  ///
  /// In en, this message translates to:
  /// **'Master-key import is unavailable.'**
  String get masterKeyImportUnavailable;

  /// HTTP data API URL field label
  ///
  /// In en, this message translates to:
  /// **'HTTP API URL'**
  String get httpApiUrl;

  /// Initial data-mode setup heading
  ///
  /// In en, this message translates to:
  /// **'Choose your data mode'**
  String get chooseDataMode;

  /// Data-mode choices when the bundled API is available
  ///
  /// In en, this message translates to:
  /// **'Your data stays on this device. You can optionally connect a remote API to sync it across devices.'**
  String get dataModeLocalBundledOrRemote;

  /// Data-mode choices when the bundled API is unavailable
  ///
  /// In en, this message translates to:
  /// **'Your data stays available locally. You can optionally connect a remote API to sync it across devices.'**
  String get dataModeLocalOrRemote;

  /// Explanation that iOS requires a remote HTTP API
  ///
  /// In en, this message translates to:
  /// **'A remote HTTP API connection is required before Trail can be used on iOS.'**
  String get remoteApiRequiredOnIos;

  /// Help text for opening existing encrypted data with a master key
  ///
  /// In en, this message translates to:
  /// **'Paste an exported ianvs-key-v1 key to open existing encrypted data.'**
  String get masterKeyOpenExistingHelp;

  /// Action that continues without a data service
  ///
  /// In en, this message translates to:
  /// **'Continue without data service'**
  String get continueWithoutDataService;

  /// Action that connects a remote data API
  ///
  /// In en, this message translates to:
  /// **'Connect remote API'**
  String get connectRemoteApi;

  /// Action that starts the bundled local data API
  ///
  /// In en, this message translates to:
  /// **'Use bundled local API'**
  String get useBundledLocalApi;

  /// Action that uses only local terminal features
  ///
  /// In en, this message translates to:
  /// **'Use local terminal only'**
  String get useLocalTerminalOnly;

  /// Startup failure heading
  ///
  /// In en, this message translates to:
  /// **'Trail could not start'**
  String get appCouldNotStart;

  /// Localized name of an application startup stage
  ///
  /// In en, this message translates to:
  /// **'{stage, select, paths{File paths} secureRecovery{Secure recovery} configuration{Configuration} dataBootstrap{Data service startup} platform{Platform initialization} pty{Terminal runtime} configurationValidation{Configuration validation} runtimeComposition{Runtime composition} runtimeShutdown{Runtime shutdown} other{{stage}}}'**
  String startupStageName(String stage);

  /// Tooltip for opening the command palette
  ///
  /// In en, this message translates to:
  /// **'Open command palette'**
  String get openCommandPalette;

  /// Command palette title
  ///
  /// In en, this message translates to:
  /// **'Command palette'**
  String get commandPalette;

  /// Tooltip for closing the command palette
  ///
  /// In en, this message translates to:
  /// **'Close command palette'**
  String get closeCommandPalette;

  /// Command palette search field label
  ///
  /// In en, this message translates to:
  /// **'Search actions'**
  String get searchActions;

  /// Command palette search field hint
  ///
  /// In en, this message translates to:
  /// **'Type an action and press Enter'**
  String get typeActionAndPressEnter;

  /// Message shown when command search has no match
  ///
  /// In en, this message translates to:
  /// **'No action matches \"{query}\".'**
  String noActionMatches(String query);

  /// Command palette quick-actions section
  ///
  /// In en, this message translates to:
  /// **'Quick actions'**
  String get quickActions;

  /// Command palette application-actions section
  ///
  /// In en, this message translates to:
  /// **'App actions'**
  String get appActions;

  /// Command palette session-actions section
  ///
  /// In en, this message translates to:
  /// **'Session actions'**
  String get sessionActions;

  /// Replay feature label
  ///
  /// In en, this message translates to:
  /// **'Replay'**
  String get replay;

  /// Command palette shell-tools section
  ///
  /// In en, this message translates to:
  /// **'Shell tools'**
  String get shellTools;

  /// Disabled reason when an action needs an active terminal
  ///
  /// In en, this message translates to:
  /// **'Open a terminal tab first.'**
  String get openTerminalTabFirst;

  /// Disabled reason when no default profile exists
  ///
  /// In en, this message translates to:
  /// **'No default profile is configured.'**
  String get noDefaultProfileConfigured;

  /// Disabled reason when there is no tab to reopen
  ///
  /// In en, this message translates to:
  /// **'No recently closed tab is available.'**
  String get noRecentlyClosedTab;

  /// Command palette action title
  ///
  /// In en, this message translates to:
  /// **'Search terminal output'**
  String get searchTerminalOutput;

  /// Command palette action description
  ///
  /// In en, this message translates to:
  /// **'Top action • Open in-terminal search for the active pane.'**
  String get searchTerminalOutputDescription;

  /// Action that opens a new terminal tab
  ///
  /// In en, this message translates to:
  /// **'New tab'**
  String get newTab;

  /// No description provided for @newTabTitleCase.
  ///
  /// In en, this message translates to:
  /// **'New Tab'**
  String get newTabTitleCase;

  /// Command palette new-tab description
  ///
  /// In en, this message translates to:
  /// **'Top action • Open the default profile.'**
  String get newTabDescription;

  /// Terminal toolbelt title
  ///
  /// In en, this message translates to:
  /// **'Toolbelt'**
  String get toolbelt;

  /// Defaults and appearance settings title
  ///
  /// In en, this message translates to:
  /// **'Defaults & appearance'**
  String get defaultsAppearance;

  /// Command palette defaults description
  ///
  /// In en, this message translates to:
  /// **'App action • Pick the default profile and theme.'**
  String get defaultsAppearanceDescription;

  /// Action that reopens the latest closed terminal tab
  ///
  /// In en, this message translates to:
  /// **'Reopen closed tab'**
  String get reopenClosedTab;

  /// Command palette reopen-tab description
  ///
  /// In en, this message translates to:
  /// **'App action • Recreate the most recently closed tab.'**
  String get reopenClosedTabDescription;

  /// Command-finished notification toggle description
  ///
  /// In en, this message translates to:
  /// **'App action • Toggle shell hook completion alerts.'**
  String get commandFinishedNotificationsDescription;

  /// Command-finished notification toggle description when system access is blocked
  ///
  /// In en, this message translates to:
  /// **'App action • Toggle shell hook completion alerts. macOS notifications are currently blocked in System Settings.'**
  String get commandFinishedNotificationsBlockedDescription;

  /// Action that opens profile management
  ///
  /// In en, this message translates to:
  /// **'Profiles…'**
  String get profilesEllipsis;

  /// Command palette profiles description
  ///
  /// In en, this message translates to:
  /// **'App action • Open or edit shell profiles.'**
  String get profilesDescription;

  /// Message shown when no active shell session exists
  ///
  /// In en, this message translates to:
  /// **'Requires an active shell session.'**
  String get requiresActiveShellSession;

  /// Toggle title for terminal read-only mode
  ///
  /// In en, this message translates to:
  /// **'{enabled, select, true{Disable read-only mode} other{Enable read-only mode}}'**
  String readOnlyMode(String enabled);

  /// Read-only mode action description
  ///
  /// In en, this message translates to:
  /// **'Session action • Block terminal input for this pane.'**
  String get readOnlyModeDescription;

  /// Action that clears terminal output and history
  ///
  /// In en, this message translates to:
  /// **'Clear buffer'**
  String get clearBuffer;

  /// Clear-buffer action description
  ///
  /// In en, this message translates to:
  /// **'Session action • Clear visible output and history; keep the current command line.'**
  String get clearBufferDescription;

  /// Action that opens the SFTP file panel
  ///
  /// In en, this message translates to:
  /// **'Open SFTP panel'**
  String get openSftpPanel;

  /// Open-SFTP-panel action description
  ///
  /// In en, this message translates to:
  /// **'Session action • Browse files for the active SSH connection in a right-side panel.'**
  String get openSftpPanelDescription;

  /// Disabled reason when an action needs an SSH session
  ///
  /// In en, this message translates to:
  /// **'Requires an active SSH session.'**
  String get requiresActiveSshSession;

  /// Action that exports terminal scrollback
  ///
  /// In en, this message translates to:
  /// **'Export terminal history'**
  String get exportTerminalHistory;

  /// Export-terminal-history action description
  ///
  /// In en, this message translates to:
  /// **'Session action • Save retained text as a .txt file for sharing or later review.'**
  String get exportTerminalHistoryDescription;

  /// Action that exports diagnostics
  ///
  /// In en, this message translates to:
  /// **'Export diagnostics'**
  String get exportDiagnostics;

  /// Export-diagnostics action description
  ///
  /// In en, this message translates to:
  /// **'Session action • Save a local resource evidence bundle.'**
  String get exportDiagnosticsDescription;

  /// Action that opens recent terminal activity replay
  ///
  /// In en, this message translates to:
  /// **'Replay recent activity'**
  String get replayRecentActivity;

  /// Recent-activity replay action description
  ///
  /// In en, this message translates to:
  /// **'Replay • Review the current pane’s rolling frame history.'**
  String get replayRecentActivityDescription;

  /// Action that stops and saves an active recording
  ///
  /// In en, this message translates to:
  /// **'Stop & save recording'**
  String get stopAndSaveRecording;

  /// Action that retries saving a recording
  ///
  /// In en, this message translates to:
  /// **'Retry saving recording'**
  String get retrySavingRecording;

  /// Action that starts terminal recording
  ///
  /// In en, this message translates to:
  /// **'Start recording for Replay'**
  String get startRecordingForReplay;

  /// Terminal recording action description
  ///
  /// In en, this message translates to:
  /// **'Replay • Capture this session as a durable recording. Keystrokes are redacted; shell command metadata is included when available.'**
  String get recordingDescription;

  /// Disabled reason while recording work is in progress
  ///
  /// In en, this message translates to:
  /// **'A recording operation is already in progress.'**
  String get recordingOperationInProgress;

  /// Action that opens a saved recording
  ///
  /// In en, this message translates to:
  /// **'Open recording in Replay…'**
  String get openRecordingInReplay;

  /// Open-recording action description
  ///
  /// In en, this message translates to:
  /// **'Replay • Open one saved terminal recording without importing it.'**
  String get openRecordingInReplayDescription;

  /// Action that searches all terminal tabs
  ///
  /// In en, this message translates to:
  /// **'Global search'**
  String get globalSearch;

  /// Command palette keyboard shortcut hint
  ///
  /// In en, this message translates to:
  /// **'Open command palette with {shortcut}'**
  String openCommandPaletteWith(String shortcut);

  /// Summary shown when terminal profile values were repaired
  ///
  /// In en, this message translates to:
  /// **'Some terminal profile values were ignored and reset to safe defaults.'**
  String get configurationWarningsSummary;

  /// Tooltip that dismisses profile configuration warnings
  ///
  /// In en, this message translates to:
  /// **'Dismiss configuration warnings'**
  String get dismissConfigurationWarnings;

  /// Action that opens profiles after a configuration warning
  ///
  /// In en, this message translates to:
  /// **'Review Profiles'**
  String get reviewProfiles;

  /// Generic dismiss action
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get dismiss;

  /// Accessibility label for a terminal runtime error
  ///
  /// In en, this message translates to:
  /// **'Terminal runtime error.'**
  String get terminalRuntimeError;

  /// Tooltip that dismisses a runtime error
  ///
  /// In en, this message translates to:
  /// **'Dismiss runtime error'**
  String get dismissRuntimeError;

  /// Brief transient notice shown when terminal input fails
  ///
  /// In en, this message translates to:
  /// **'Input could not be sent. The terminal may be disconnected.'**
  String get terminalInputCouldNotBeSent;

  /// Brief transient notice shown for a session-scoped terminal backend failure
  ///
  /// In en, this message translates to:
  /// **'A terminal operation failed. Check the tab error for details.'**
  String get terminalOperationFailed;

  /// Tooltip and accessibility label for a terminal tab error
  ///
  /// In en, this message translates to:
  /// **'Terminal error: {message}'**
  String terminalTabError(String message);

  /// Terminal startup error title inside the main shell
  ///
  /// In en, this message translates to:
  /// **'Terminal could not start'**
  String get terminalCouldNotStart;

  /// Terminal startup error recovery guidance
  ///
  /// In en, this message translates to:
  /// **'Review the startup error, then try loading the layout again.'**
  String get terminalCouldNotStartHelp;

  /// Action that manually falls back to the bundled local API using the last successfully mirrored remote data
  ///
  /// In en, this message translates to:
  /// **'Use local snapshot'**
  String get useLastRemoteSnapshot;

  /// Progress label while committing a manual remote-to-local fallback
  ///
  /// In en, this message translates to:
  /// **'Switching to local…'**
  String get switchingToLocalSnapshot;

  /// Confirmation title for offline remote-to-local fallback
  ///
  /// In en, this message translates to:
  /// **'Use the last remote snapshot?'**
  String get remoteFallbackTitle;

  /// Confirmation details for offline remote-to-local fallback
  ///
  /// In en, this message translates to:
  /// **'The remote service is unavailable. Trail can switch to the bundled local API using {resourceCount} resources last synchronized at {capturedAt}. Remote data is not deleted, and the change takes effect after restart.'**
  String remoteFallbackDescription(String capturedAt, int resourceCount);

  /// Confirmation action for offline remote-to-local fallback
  ///
  /// In en, this message translates to:
  /// **'Switch to local API'**
  String get switchToLocalApi;

  /// Title shown after the local fallback configuration is committed
  ///
  /// In en, this message translates to:
  /// **'Local fallback is ready'**
  String get remoteFallbackCompleteTitle;

  /// Completion details for offline remote-to-local fallback
  ///
  /// In en, this message translates to:
  /// **'The bundled local API will use the remote data synchronized at {capturedAt}. Restart Trail to apply the change.'**
  String remoteFallbackCompleteDescription(String capturedAt);

  /// Error shown when offline remote-to-local fallback fails
  ///
  /// In en, this message translates to:
  /// **'Could not switch to the local snapshot: {error}'**
  String remoteFallbackFailed(String error);

  /// Action that offers to repair a noncanonical terminal settings document
  ///
  /// In en, this message translates to:
  /// **'Repair settings'**
  String get repairTerminalSettings;

  /// Confirmation title for repairing a noncanonical terminal settings document
  ///
  /// In en, this message translates to:
  /// **'Repair terminal settings?'**
  String get repairTerminalSettingsTitle;

  /// Explanation shown before repairing a noncanonical terminal settings document
  ///
  /// In en, this message translates to:
  /// **'Trail will preserve the original remote document as a recovery copy, fill in the required current-format fields, and retry startup. Profiles and session data are not changed.'**
  String get repairTerminalSettingsDescription;

  /// Confirmation action that repairs terminal settings and retries startup
  ///
  /// In en, this message translates to:
  /// **'Repair and retry'**
  String get repairAndRetry;

  /// Message shown when terminal settings recovery fails
  ///
  /// In en, this message translates to:
  /// **'Could not repair terminal settings: {error}'**
  String terminalSettingsRepairFailed(String error);

  /// Empty-state title after the final shell session closes
  ///
  /// In en, this message translates to:
  /// **'Shell layout is idle'**
  String get shellLayoutIdle;

  /// Empty-state title before opening a shell session
  ///
  /// In en, this message translates to:
  /// **'Start a shell layout'**
  String get startShellLayout;

  /// Empty-state guidance after the final shell session closes
  ///
  /// In en, this message translates to:
  /// **'The last session has closed. Open a new tab to keep working in the shell layout.'**
  String get lastSessionClosedHelp;

  /// Empty-state guidance before opening a shell session
  ///
  /// In en, this message translates to:
  /// **'Open a new tab to start working in the shell layout.'**
  String get openNewTabToStart;

  /// Summary of the effective profile used for new tabs
  ///
  /// In en, this message translates to:
  /// **'Current new-tab profile • {profile}'**
  String currentNewTabProfile(String profile);

  /// Summary of the configured default profile
  ///
  /// In en, this message translates to:
  /// **'Configured default • {profile}'**
  String configuredDefaultProfile(String profile);

  /// Fallback when no terminal profile exists
  ///
  /// In en, this message translates to:
  /// **'No profile available'**
  String get noProfileAvailable;

  /// SSH-only empty-state title
  ///
  /// In en, this message translates to:
  /// **'Connect with SSH'**
  String get connectWithSsh;

  /// SSH-only empty-state guidance without saved profiles
  ///
  /// In en, this message translates to:
  /// **'Create an SSH connection to open your first tab.'**
  String get createSshConnectionFirstTab;

  /// SSH-only empty-state guidance with saved profiles
  ///
  /// In en, this message translates to:
  /// **'Choose a saved profile to open a terminal tab.'**
  String get chooseSavedProfileForTab;

  /// Explanation of the iPhone SSH-only limitation
  ///
  /// In en, this message translates to:
  /// **'Local terminal sessions are unavailable on iPhone.'**
  String get localSessionsUnavailableOnIphone;

  /// Empty state for the SSH profile list
  ///
  /// In en, this message translates to:
  /// **'No SSH profiles yet'**
  String get noSshProfilesYet;

  /// Action that creates a new SSH connection
  ///
  /// In en, this message translates to:
  /// **'New SSH Connection'**
  String get newSshConnection;

  /// New-session launcher title when local sessions are available
  ///
  /// In en, this message translates to:
  /// **'New terminal tab'**
  String get newTerminalTab;

  /// New-session launcher title in SSH-only mode
  ///
  /// In en, this message translates to:
  /// **'New SSH tab'**
  String get newSshTab;

  /// New-session launcher guidance with local sessions
  ///
  /// In en, this message translates to:
  /// **'Choose a local shell or connect to an SSH host.'**
  String get chooseLocalShellOrSsh;

  /// New-session launcher guidance in SSH-only mode
  ///
  /// In en, this message translates to:
  /// **'Choose a saved SSH profile or create a new one.'**
  String get chooseSavedSshOrCreate;

  /// Local shell connection type
  ///
  /// In en, this message translates to:
  /// **'Local shell'**
  String get localShell;

  /// SSH session connection type
  ///
  /// In en, this message translates to:
  /// **'SSH session'**
  String get sshSession;

  /// Action that creates a saved SSH connection
  ///
  /// In en, this message translates to:
  /// **'New SSH connection'**
  String get newSshConnectionLower;

  /// Action that creates a one-time SSH connection
  ///
  /// In en, this message translates to:
  /// **'New one-time SSH connection'**
  String get newOneTimeSshConnection;

  /// Warning title for a one-time SSH connection
  ///
  /// In en, this message translates to:
  /// **'This connection will not be saved'**
  String get connectionWillNotBeSaved;

  /// Explanation of why an SSH connection cannot be saved
  ///
  /// In en, this message translates to:
  /// **'Connect a remote data service to save reusable SSH profiles. You can still connect once without an Ianvs account or data service.'**
  String get remoteDataRequiredToSaveSsh;

  /// Accessibility label for SSH profile search
  ///
  /// In en, this message translates to:
  /// **'Search SSH profiles'**
  String get searchSshProfiles;

  /// SSH profile search hint
  ///
  /// In en, this message translates to:
  /// **'Search by name, host, or user'**
  String get searchByNameHostUser;

  /// Action that clears a search query
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// Saved SSH profile section title
  ///
  /// In en, this message translates to:
  /// **'Saved SSH profiles'**
  String get savedSshProfiles;

  /// Imported OpenSSH configuration section title
  ///
  /// In en, this message translates to:
  /// **'From ~/.ssh/config'**
  String get fromOpenSshConfig;

  /// Error title when OpenSSH profiles cannot be imported
  ///
  /// In en, this message translates to:
  /// **'OpenSSH profiles unavailable'**
  String get openSshProfilesUnavailable;

  /// Empty state for imported OpenSSH hosts
  ///
  /// In en, this message translates to:
  /// **'No concrete SSH hosts found'**
  String get noConcreteSshHosts;

  /// Empty state for filtered SSH profiles
  ///
  /// In en, this message translates to:
  /// **'No matching SSH profiles'**
  String get noMatchingSshProfiles;

  /// Guidance after SSH profile search has no matches
  ///
  /// In en, this message translates to:
  /// **'Try a different name, host, or user.'**
  String get tryDifferentNameHostUser;

  /// Tooltip for opening item actions
  ///
  /// In en, this message translates to:
  /// **'More actions for {name}'**
  String moreActionsFor(String name);

  /// Generic connect action
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get connect;

  /// Terminal profile management title
  ///
  /// In en, this message translates to:
  /// **'Profiles'**
  String get profiles;

  /// Profile sheet description when saved SSH profiles are unavailable
  ///
  /// In en, this message translates to:
  /// **'Saved SSH profiles require a remote data service on iPhone.'**
  String get savedSshProfilesRequireRemote;

  /// Profile sheet description in SSH-only mode
  ///
  /// In en, this message translates to:
  /// **'Open a saved SSH profile or edit its terminal settings.'**
  String get openSavedSshOrEdit;

  /// Profile sheet description
  ///
  /// In en, this message translates to:
  /// **'Open a tab with any saved profile or edit its terminal settings.'**
  String get openSavedProfileOrEdit;

  /// Empty state for filtered profiles
  ///
  /// In en, this message translates to:
  /// **'No matching profiles'**
  String get noMatchingProfiles;

  /// Empty state when saved profiles are unavailable
  ///
  /// In en, this message translates to:
  /// **'No saved profiles'**
  String get noSavedProfiles;

  /// Empty state when no terminal profiles exist
  ///
  /// In en, this message translates to:
  /// **'No profiles yet'**
  String get noProfilesYet;

  /// Guidance after profile search has no matches
  ///
  /// In en, this message translates to:
  /// **'Try a different profile name, shell, or tag.'**
  String get tryDifferentProfileSearch;

  /// Guidance when SSH profiles require a remote data service
  ///
  /// In en, this message translates to:
  /// **'Connect a remote data service to create and sync SSH profiles.'**
  String get connectRemoteToCreateSyncSsh;

  /// Guidance when no SSH profiles exist
  ///
  /// In en, this message translates to:
  /// **'Create an SSH profile to connect to a remote host.'**
  String get createSshProfileToConnect;

  /// Guidance when no terminal profiles exist
  ///
  /// In en, this message translates to:
  /// **'Create a profile to customize a terminal session.'**
  String get createProfileToCustomize;

  /// Action that creates a terminal profile
  ///
  /// In en, this message translates to:
  /// **'Create profile'**
  String get createProfile;

  /// Disabled reason for creating saved SSH profiles
  ///
  /// In en, this message translates to:
  /// **'Connect a remote data service to create saved SSH profiles'**
  String get connectRemoteToCreateSavedSsh;

  /// Generic new-item action
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get newAction;

  /// Tooltip for closing profile management
  ///
  /// In en, this message translates to:
  /// **'Close profiles'**
  String get closeProfiles;

  /// Profile search field label
  ///
  /// In en, this message translates to:
  /// **'Search profiles or tags'**
  String get searchProfilesOrTags;

  /// Tooltip for editing a named item
  ///
  /// In en, this message translates to:
  /// **'Edit {name}'**
  String editNamedItem(String name);

  /// Tooltip for deleting a named item
  ///
  /// In en, this message translates to:
  /// **'Delete {name}'**
  String deleteNamedItem(String name);

  /// New profile dialog title
  ///
  /// In en, this message translates to:
  /// **'New profile'**
  String get newProfile;

  /// Local shell profile description
  ///
  /// In en, this message translates to:
  /// **'Run a shell on this device.'**
  String get runShellOnDevice;

  /// SSH profile description
  ///
  /// In en, this message translates to:
  /// **'Connect to a remote host.'**
  String get connectRemoteHost;

  /// Terminal scrollback line count
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 line} other{{count} lines}}'**
  String scrollbackLineCount(int count);

  /// Label for the default terminal profile
  ///
  /// In en, this message translates to:
  /// **'Default profile'**
  String get defaultProfile;

  /// Defaults and appearance dialog subtitle
  ///
  /// In en, this message translates to:
  /// **'Pick the default profile for new tabs and choose how the shell follows the app theme.'**
  String get defaultsAppearanceSubtitle;

  /// Tooltip for closing defaults and appearance
  ///
  /// In en, this message translates to:
  /// **'Close defaults'**
  String get closeDefaults;

  /// Option to automatically choose a default profile
  ///
  /// In en, this message translates to:
  /// **'Use automatic fallback'**
  String get useAutomaticFallback;

  /// Message when no profile can be used for new tabs
  ///
  /// In en, this message translates to:
  /// **'No profile is available for new tabs.'**
  String get noProfileForNewTabs;

  /// Automatic default profile explanation
  ///
  /// In en, this message translates to:
  /// **'New tabs use {profile} automatically until you choose a fixed default.'**
  String newTabsUseProfileAutomatically(String profile);

  /// Automatic profile fallback summary
  ///
  /// In en, this message translates to:
  /// **'Automatic fallback • {profile}'**
  String automaticFallbackProfile(String profile);

  /// Fallback for a missing configured profile
  ///
  /// In en, this message translates to:
  /// **'Unknown profile'**
  String get unknownProfile;

  /// Terminal color preset section title
  ///
  /// In en, this message translates to:
  /// **'Terminal preset'**
  String get terminalPreset;

  /// Guidance when terminal colors cannot be selected
  ///
  /// In en, this message translates to:
  /// **'Create a profile before choosing terminal colors.'**
  String get createProfileBeforeColors;

  /// Terminal color preset section guidance
  ///
  /// In en, this message translates to:
  /// **'Apply a curated terminal color palette to {profile}.'**
  String applyPaletteToProfile(String profile);

  /// Terminal preset filter field label
  ///
  /// In en, this message translates to:
  /// **'Filter terminal presets'**
  String get filterTerminalPresets;

  /// Option that keeps current terminal colors
  ///
  /// In en, this message translates to:
  /// **'Keep current'**
  String get keepCurrent;

  /// Label for custom terminal colors
  ///
  /// In en, this message translates to:
  /// **'Custom colors'**
  String get customColors;

  /// Current terminal preset summary
  ///
  /// In en, this message translates to:
  /// **'Currently {preset}'**
  String currentlyPreset(String preset);

  /// No description provided for @selectedTerminalPreset.
  ///
  /// In en, this message translates to:
  /// **'{preset}, selected'**
  String selectedTerminalPreset(String preset);

  /// Empty state for terminal preset search
  ///
  /// In en, this message translates to:
  /// **'No terminal presets match “{query}”.'**
  String noTerminalPresetsMatch(String query);

  /// Startup settings section title
  ///
  /// In en, this message translates to:
  /// **'Startup'**
  String get startup;

  /// Startup layout settings description
  ///
  /// In en, this message translates to:
  /// **'Choose whether the terminal should rebuild your last tab and pane arrangement.'**
  String get startupLayoutDescription;

  /// Startup layout restoration toggle title
  ///
  /// In en, this message translates to:
  /// **'Restore tabs and panes on launch'**
  String get restoreTabsAndPanes;

  /// Startup layout restoration explanation
  ///
  /// In en, this message translates to:
  /// **'Starts new shell processes and restores their folders. Running processes are not resumed.'**
  String get restoreTabsAndPanesDescription;

  /// Application language settings section title
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// Application language settings description
  ///
  /// In en, this message translates to:
  /// **'Choose the language used by the application interface.'**
  String get languageDescription;

  /// Application language mode name
  ///
  /// In en, this message translates to:
  /// **'{mode, select, system{Follow system} english{English} simplifiedChinese{简体中文} other{{mode}}}'**
  String languageModeName(String mode);

  /// Application language mode description
  ///
  /// In en, this message translates to:
  /// **'{mode, select, system{Use the preferred language from this device.} english{Always display the app in English.} simplifiedChinese{始终使用简体中文显示应用。} other{{mode}}}'**
  String languageModeDescription(String mode);

  /// No description provided for @generalSettingsDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose the default profile for new tabs and the language used by the app.'**
  String get generalSettingsDescription;

  /// No description provided for @appearanceSettingsDescription.
  ///
  /// In en, this message translates to:
  /// **'Customize terminal colors, startup behavior, and the app theme.'**
  String get appearanceSettingsDescription;

  /// Appearance settings section title
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// Application theme mode name
  ///
  /// In en, this message translates to:
  /// **'{mode, select, system{System} light{Light} dark{Dark} other{{mode}}}'**
  String themeModeName(String mode);

  /// Application theme mode description
  ///
  /// In en, this message translates to:
  /// **'{mode, select, system{Follow the current device appearance.} light{Keep the shell app in light mode.} dark{Keep the shell app in dark mode.} other{{mode}}}'**
  String themeModeDescription(String mode);

  /// Terminal canvas inset section title
  ///
  /// In en, this message translates to:
  /// **'Terminal canvas inset'**
  String get terminalCanvasInset;

  /// Terminal canvas inset explanation
  ///
  /// In en, this message translates to:
  /// **'Adjust the empty space between the shell frame and terminal text.'**
  String get terminalCanvasInsetDescription;

  /// Terminal viewport padding setting label
  ///
  /// In en, this message translates to:
  /// **'Viewport padding'**
  String get viewportPadding;

  /// Accessibility value for a pixel measurement
  ///
  /// In en, this message translates to:
  /// **'{count} pixels'**
  String pixelCount(int count);

  /// Action that decreases terminal viewport padding
  ///
  /// In en, this message translates to:
  /// **'Decrease viewport padding'**
  String get decreaseViewportPadding;

  /// Action that increases terminal viewport padding
  ///
  /// In en, this message translates to:
  /// **'Increase viewport padding'**
  String get increaseViewportPadding;

  /// Terminal viewport padding range
  ///
  /// In en, this message translates to:
  /// **'Range {minimum}–{maximum} px'**
  String viewportPaddingRange(int minimum, int maximum);

  /// Terminal viewport padding explanation
  ///
  /// In en, this message translates to:
  /// **'Lower values keep the prompt close to the edges; higher values create a larger terminal gutter.'**
  String get viewportPaddingDescription;

  /// Action that resets the default profile
  ///
  /// In en, this message translates to:
  /// **'Reset default'**
  String get resetDefault;

  /// Action that resets appearance settings
  ///
  /// In en, this message translates to:
  /// **'Reset theme'**
  String get resetTheme;

  /// Action that migrates local data to a remote API
  ///
  /// In en, this message translates to:
  /// **'Migrate to remote API'**
  String get migrateToRemoteApi;

  /// Action that migrates remote data to a local API
  ///
  /// In en, this message translates to:
  /// **'Migrate to local API'**
  String get migrateToLocalApi;

  /// Action that saves settings changes
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get saveChanges;

  /// Profile settings notice title
  ///
  /// In en, this message translates to:
  /// **'Detailed terminal settings live in Profiles.'**
  String get detailedSettingsInProfiles;

  /// Profile settings notice explanation
  ///
  /// In en, this message translates to:
  /// **'Edit font, colors, cursor, scrollback, and startup arguments from the Profiles editor.'**
  String get editTerminalDetailsInProfiles;

  /// Action that opens a profile in profile management
  ///
  /// In en, this message translates to:
  /// **'Edit {profile} in Profiles'**
  String editProfileInProfiles(String profile);

  /// Keyboard shortcut settings title
  ///
  /// In en, this message translates to:
  /// **'Keyboard shortcuts'**
  String get keyboardShortcuts;

  /// Keyboard shortcut settings explanation
  ///
  /// In en, this message translates to:
  /// **'Select a shortcut to record a new key combination. Changes apply immediately after saving.'**
  String get keyboardShortcutsDescription;

  /// Description for the navigation entry that opens keyboard shortcut settings
  ///
  /// In en, this message translates to:
  /// **'Customize key combinations for terminal actions.'**
  String get keyboardShortcutsNavigationDescription;

  /// Action that opens keyboard shortcut management
  ///
  /// In en, this message translates to:
  /// **'Manage shortcuts'**
  String get manageShortcuts;

  /// Tooltip for returning from shortcut management to Defaults and appearance
  ///
  /// In en, this message translates to:
  /// **'Back to Defaults & appearance'**
  String get backToDefaultsAppearance;

  /// Tooltip for the compact shortcut management overflow menu
  ///
  /// In en, this message translates to:
  /// **'More shortcut actions'**
  String get moreShortcutActions;

  /// Action that finishes a nested settings task
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// Accessibility label for shortcut action filtering
  ///
  /// In en, this message translates to:
  /// **'Filter shortcut actions'**
  String get filterShortcutActions;

  /// Shortcut action filter field label
  ///
  /// In en, this message translates to:
  /// **'Filter actions'**
  String get filterActions;

  /// Shortcut category field label
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// Option showing all shortcut actions
  ///
  /// In en, this message translates to:
  /// **'All actions'**
  String get allActions;

  /// Action that restores all default shortcuts
  ///
  /// In en, this message translates to:
  /// **'Restore all defaults'**
  String get restoreAllDefaults;

  /// Empty state for shortcut action search
  ///
  /// In en, this message translates to:
  /// **'No matching actions'**
  String get noMatchingActions;

  /// Guidance after shortcut action search has no matches
  ///
  /// In en, this message translates to:
  /// **'Try another action name or category.'**
  String get tryAnotherActionOrCategory;

  /// Accessibility summary of shortcut conflicts
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 shortcut conflict. Resolve conflicts before saving.} other{{count} shortcut conflicts. Resolve conflicts before saving.}}'**
  String shortcutConflictSummary(int count);

  /// Shortcut conflict error title
  ///
  /// In en, this message translates to:
  /// **'Resolve shortcut conflicts before saving'**
  String get resolveShortcutConflicts;

  /// Action that adds a shortcut
  ///
  /// In en, this message translates to:
  /// **'Add shortcut'**
  String get addShortcut;

  /// Tooltip for editing an action shortcut
  ///
  /// In en, this message translates to:
  /// **'Edit shortcut for {action}'**
  String editShortcutFor(String action);

  /// Tooltip for disabling an action shortcut
  ///
  /// In en, this message translates to:
  /// **'Disable shortcut for {action}'**
  String disableShortcutFor(String action);

  /// Tooltip for restoring an action shortcut
  ///
  /// In en, this message translates to:
  /// **'Restore default shortcut for {action}'**
  String restoreShortcutFor(String action);

  /// Shortcut capture dialog title
  ///
  /// In en, this message translates to:
  /// **'Record shortcut'**
  String get recordShortcut;

  /// Shortcut scope field label
  ///
  /// In en, this message translates to:
  /// **'Active when'**
  String get activeWhen;

  /// Accessibility status while waiting for shortcut input
  ///
  /// In en, this message translates to:
  /// **'Waiting for shortcut'**
  String get waitingForShortcut;

  /// Accessibility status after recording a shortcut
  ///
  /// In en, this message translates to:
  /// **'Recorded {shortcut}'**
  String recordedShortcut(String shortcut);

  /// Shortcut capture prompt
  ///
  /// In en, this message translates to:
  /// **'Press a shortcut'**
  String get pressShortcut;

  /// Shortcut capture keyboard guidance
  ///
  /// In en, this message translates to:
  /// **'Press Escape to cancel, or Delete to disable this shortcut.'**
  String get shortcutCaptureHelp;

  /// Action that disables a shortcut
  ///
  /// In en, this message translates to:
  /// **'Disable shortcut'**
  String get disableShortcut;

  /// Generic apply action
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// Master key copy confirmation title
  ///
  /// In en, this message translates to:
  /// **'Copy the master key?'**
  String get copyMasterKeyQuestion;

  /// Security warning before copying the master key
  ///
  /// In en, this message translates to:
  /// **'Anyone with this key can decrypt your Ianvs data. The key will be placed on the system clipboard; paste it into the destination app and then clear the clipboard.'**
  String get copyMasterKeyWarning;

  /// Action that copies a master key
  ///
  /// In en, this message translates to:
  /// **'Copy key'**
  String get copyKey;

  /// Master key import dialog title
  ///
  /// In en, this message translates to:
  /// **'Import master key'**
  String get importMasterKey;

  /// Master key input field label
  ///
  /// In en, this message translates to:
  /// **'Ianvs master key'**
  String get ianvsMasterKey;

  /// Master key input help text
  ///
  /// In en, this message translates to:
  /// **'Paste the complete value beginning with ianvs-key-v1.'**
  String get masterKeyPasteHelp;

  /// Master key management title
  ///
  /// In en, this message translates to:
  /// **'Master key'**
  String get masterKey;

  /// Apple master key management summary
  ///
  /// In en, this message translates to:
  /// **'Encryption is managed automatically on this Apple device.'**
  String get appleEncryptionManagedAutomatically;

  /// Portable master key summary
  ///
  /// In en, this message translates to:
  /// **'One portable key unlocks local, remote, and SSH profile encryption across supported platforms.'**
  String get portableMasterKeyDescription;

  /// Apple master key storage explanation
  ///
  /// In en, this message translates to:
  /// **'Trail stores the master key in iCloud Keychain and requests synchronization automatically. No manual key entry is required.'**
  String get appleMasterKeyStorageDescription;

  /// Action that copies the master key for transfer
  ///
  /// In en, this message translates to:
  /// **'Copy for another device'**
  String get copyForAnotherDevice;

  /// Action that imports a master key from another device
  ///
  /// In en, this message translates to:
  /// **'Paste from another device'**
  String get pasteFromAnotherDevice;

  /// Tooltip for closing the SFTP panel
  ///
  /// In en, this message translates to:
  /// **'Close SFTP panel'**
  String get closeSftpPanel;

  /// SFTP action that copies a remote path
  ///
  /// In en, this message translates to:
  /// **'Copy full path'**
  String get copyFullPath;

  /// SFTP action that edits a remote file locally
  ///
  /// In en, this message translates to:
  /// **'Edit locally'**
  String get editLocally;

  /// SFTP action that creates a directory
  ///
  /// In en, this message translates to:
  /// **'Create directory'**
  String get createDirectory;

  /// Confirmation after copying a remote path
  ///
  /// In en, this message translates to:
  /// **'Copied {path}'**
  String copiedPath(String path);

  /// Confirmation after creating a named item
  ///
  /// In en, this message translates to:
  /// **'Created {name}'**
  String createdNamedItem(String name);

  /// Error after failing to create a named item
  ///
  /// In en, this message translates to:
  /// **'Could not create {name}.'**
  String couldNotCreateNamedItem(String name);

  /// Generic name field label
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// Generic create action
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// Confirmation title for deleting a named item
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String deleteNamedItemQuestion(String name);

  /// SFTP directory deletion explanation
  ///
  /// In en, this message translates to:
  /// **'The directory must be empty before it can be deleted.'**
  String get directoryMustBeEmpty;

  /// SFTP file deletion warning
  ///
  /// In en, this message translates to:
  /// **'This remote file will be deleted permanently.'**
  String get remoteFileDeletedPermanently;

  /// Confirmation after deleting a named item
  ///
  /// In en, this message translates to:
  /// **'Deleted {name}'**
  String deletedNamedItem(String name);

  /// Error after failing to delete a named item
  ///
  /// In en, this message translates to:
  /// **'Could not delete {name}.'**
  String couldNotDeleteNamedItem(String name);

  /// Accessibility label for an SFTP panel
  ///
  /// In en, this message translates to:
  /// **'SFTP panel for {address}'**
  String sftpPanelFor(String address);

  /// SFTP action that navigates to the remote root
  ///
  /// In en, this message translates to:
  /// **'Remote root'**
  String get remoteRoot;

  /// SFTP action that navigates to the parent directory
  ///
  /// In en, this message translates to:
  /// **'Parent directory'**
  String get parentDirectory;

  /// SFTP action that reloads a remote directory
  ///
  /// In en, this message translates to:
  /// **'Refresh remote directory'**
  String get refreshRemoteDirectory;

  /// Accessibility status while loading SFTP content
  ///
  /// In en, this message translates to:
  /// **'Loading remote directory'**
  String get loadingRemoteDirectory;

  /// Generic SFTP directory load error
  ///
  /// In en, this message translates to:
  /// **'Unable to load the remote directory.'**
  String get unableLoadRemoteDirectory;

  /// SFTP directory error title
  ///
  /// In en, this message translates to:
  /// **'Remote files unavailable'**
  String get remoteFilesUnavailable;

  /// SFTP directory empty state
  ///
  /// In en, this message translates to:
  /// **'This remote directory is empty.'**
  String get remoteDirectoryEmpty;

  /// Accessibility label for a remote file or folder
  ///
  /// In en, this message translates to:
  /// **'{type} {name}'**
  String remoteEntrySemantics(String type, String name);

  /// Folder item type
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get folder;

  /// File item type
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get file;

  /// SSH changed-host-key warning title
  ///
  /// In en, this message translates to:
  /// **'SSH host key changed'**
  String get sshHostKeyChanged;

  /// SSH unknown-host confirmation title
  ///
  /// In en, this message translates to:
  /// **'Trust this SSH host?'**
  String get trustThisSshHost;

  /// SSH changed-host-key security warning
  ///
  /// In en, this message translates to:
  /// **'The key saved for this server does not match the key it presented now. Only continue if you verified the new fingerprint; accepting replaces the saved key.'**
  String get sshHostKeyChangedWarning;

  /// SSH unknown-host security warning
  ///
  /// In en, this message translates to:
  /// **'Strict verification has no saved key for this server. Verify the fingerprint before trusting it.'**
  String get sshUnknownHostWarning;

  /// Server detail label
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get server;

  /// Cryptographic algorithm detail label
  ///
  /// In en, this message translates to:
  /// **'Algorithm'**
  String get algorithm;

  /// SSH host-key fingerprint label
  ///
  /// In en, this message translates to:
  /// **'SHA-256 fingerprint'**
  String get sha256Fingerprint;

  /// Action that rejects an SSH host key
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get reject;

  /// Action that replaces a changed SSH host key
  ///
  /// In en, this message translates to:
  /// **'Replace key and continue'**
  String get replaceKeyAndContinue;

  /// Action that trusts an SSH host key
  ///
  /// In en, this message translates to:
  /// **'Trust and continue'**
  String get trustAndContinue;

  /// Fallback SSH authentication prompt title
  ///
  /// In en, this message translates to:
  /// **'SSH authentication'**
  String get sshAuthentication;

  /// Fallback label for an SSH authentication response
  ///
  /// In en, this message translates to:
  /// **'Response {number}'**
  String responseNumber(int number);

  /// Explanation for an obscured SSH authentication response
  ///
  /// In en, this message translates to:
  /// **'Your response is hidden.'**
  String get responseHidden;

  /// Profile editor title
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get editProfile;

  /// Unsaved profile changes confirmation title
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get discardChangesQuestion;

  /// Unsaved profile changes confirmation message
  ///
  /// In en, this message translates to:
  /// **'You have unsaved profile changes. Close the editor and lose them?'**
  String get discardProfileChangesWarning;

  /// Action that returns to profile editing
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get keepEditing;

  /// Action that discards unsaved changes
  ///
  /// In en, this message translates to:
  /// **'Discard changes'**
  String get discardChanges;

  /// Accessibility label for profile setting search
  ///
  /// In en, this message translates to:
  /// **'Find profile setting'**
  String get findProfileSetting;

  /// Profile setting search hint
  ///
  /// In en, this message translates to:
  /// **'Find setting'**
  String get findSetting;

  /// Action that clears profile setting search
  ///
  /// In en, this message translates to:
  /// **'Clear settings search'**
  String get clearSettingsSearch;

  /// Empty profile setting search result
  ///
  /// In en, this message translates to:
  /// **'No settings found'**
  String get noSettingsFound;

  /// Profile setting search result count
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 section found} other{{count} sections found}}'**
  String sectionsFound(int count);

  /// Modified profile section count
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 modified section} other{{count} modified sections}}'**
  String modifiedSections(int count);

  /// Empty state for profile setting search
  ///
  /// In en, this message translates to:
  /// **'No profile settings match “{query}”.'**
  String noProfileSettingsMatch(String query);

  /// Accessibility label for profile editor navigation
  ///
  /// In en, this message translates to:
  /// **'Profile editor section navigation'**
  String get profileEditorSectionNavigation;

  /// Accessibility label for the profile editor dialog
  ///
  /// In en, this message translates to:
  /// **'Profile editor dialog'**
  String get profileEditorDialog;

  /// Profile editor change scope explanation
  ///
  /// In en, this message translates to:
  /// **'Changes apply to new sessions only. Existing tabs keep the profile snapshot they started with.'**
  String get profileChangesNewSessionsOnly;

  /// Tooltip for closing the profile editor
  ///
  /// In en, this message translates to:
  /// **'Close profile editor'**
  String get closeProfileEditor;

  /// Profile editor section name
  ///
  /// In en, this message translates to:
  /// **'{section, select, general{General} startup{Startup} terminal{Terminal} appearance{Appearance} keys{Keys} automation{Automation} advanced{Advanced} other{{section}}}'**
  String profileSectionName(String section);

  /// Action that resets one profile section
  ///
  /// In en, this message translates to:
  /// **'Reset {section}'**
  String resetProfileSection(String section);

  /// Accessibility label for a profile editor section
  ///
  /// In en, this message translates to:
  /// **'{section} profile section{modified, select, true{, modified} other{}}'**
  String profileSectionSemantics(String section, String modified);

  /// No description provided for @sshConnection.
  ///
  /// In en, this message translates to:
  /// **'SSH connection'**
  String get sshConnection;

  /// No description provided for @connectOnceOrSaveProfile.
  ///
  /// In en, this message translates to:
  /// **'Connect once or save a reusable session profile.'**
  String get connectOnceOrSaveProfile;

  /// No description provided for @connection.
  ///
  /// In en, this message translates to:
  /// **'Connection'**
  String get connection;

  /// No description provided for @connectionSectionDescription.
  ///
  /// In en, this message translates to:
  /// **'Name the session and enter the destination address.'**
  String get connectionSectionDescription;

  /// No description provided for @sessionName.
  ///
  /// In en, this message translates to:
  /// **'Session name'**
  String get sessionName;

  /// No description provided for @exampleProduction.
  ///
  /// In en, this message translates to:
  /// **'For example, Production'**
  String get exampleProduction;

  /// No description provided for @host.
  ///
  /// In en, this message translates to:
  /// **'Host'**
  String get host;

  /// No description provided for @hostnameOrIp.
  ///
  /// In en, this message translates to:
  /// **'hostname or IP address'**
  String get hostnameOrIp;

  /// No description provided for @user.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get user;

  /// No description provided for @remoteUser.
  ///
  /// In en, this message translates to:
  /// **'remote user'**
  String get remoteUser;

  /// No description provided for @port.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get port;

  /// No description provided for @authentication.
  ///
  /// In en, this message translates to:
  /// **'Authentication'**
  String get authentication;

  /// No description provided for @authenticationDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose how the server should verify your identity.'**
  String get authenticationDescription;

  /// No description provided for @method.
  ///
  /// In en, this message translates to:
  /// **'Method'**
  String get method;

  /// No description provided for @authenticationMethod.
  ///
  /// In en, this message translates to:
  /// **'Authentication method'**
  String get authenticationMethod;

  /// No description provided for @automaticKeysThenPassword.
  ///
  /// In en, this message translates to:
  /// **'Automatic (keys, then password)'**
  String get automaticKeysThenPassword;

  /// No description provided for @privateKey.
  ///
  /// In en, this message translates to:
  /// **'Private key'**
  String get privateKey;

  /// No description provided for @keyboardInteractiveOtp.
  ///
  /// In en, this message translates to:
  /// **'Keyboard interactive / OTP'**
  String get keyboardInteractiveOtp;

  /// No description provided for @passwordFallback.
  ///
  /// In en, this message translates to:
  /// **'Password fallback'**
  String get passwordFallback;

  /// No description provided for @passwordFallbackHelp.
  ///
  /// In en, this message translates to:
  /// **'Used only when key authentication is unavailable.'**
  String get passwordFallbackHelp;

  /// No description provided for @forgetSavedPassword.
  ///
  /// In en, this message translates to:
  /// **'Forget saved password'**
  String get forgetSavedPassword;

  /// No description provided for @privateKeyDescription.
  ///
  /// In en, this message translates to:
  /// **'The selected path is shown here. Only the encrypted key contents are saved.'**
  String get privateKeyDescription;

  /// No description provided for @privateKeyFile.
  ///
  /// In en, this message translates to:
  /// **'Private key file'**
  String get privateKeyFile;

  /// No description provided for @select.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get select;

  /// No description provided for @replace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get replace;

  /// No description provided for @forgetSavedPrivateKey.
  ///
  /// In en, this message translates to:
  /// **'Forget saved private key'**
  String get forgetSavedPrivateKey;

  /// No description provided for @privateKeyPassphrase.
  ///
  /// In en, this message translates to:
  /// **'Private key passphrase'**
  String get privateKeyPassphrase;

  /// No description provided for @privateKeyPassphraseHelp.
  ///
  /// In en, this message translates to:
  /// **'Leave blank for an unencrypted private key.'**
  String get privateKeyPassphraseHelp;

  /// No description provided for @forgetSavedKeyPassphrase.
  ///
  /// In en, this message translates to:
  /// **'Forget saved key passphrase'**
  String get forgetSavedKeyPassphrase;

  /// No description provided for @keyboardInteractiveHelp.
  ///
  /// In en, this message translates to:
  /// **'The server will ask for each required response after the connection starts, including multi-step OTP challenges.'**
  String get keyboardInteractiveHelp;

  /// No description provided for @hostVerificationAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Host verification and advanced options'**
  String get hostVerificationAdvanced;

  /// No description provided for @hostVerificationAdvancedDescription.
  ///
  /// In en, this message translates to:
  /// **'Host keys, jump hosts, tunnels, agent and X11 forwarding'**
  String get hostVerificationAdvancedDescription;

  /// No description provided for @hostKeyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Host key policy'**
  String get hostKeyPolicy;

  /// No description provided for @acceptNewHostsRecommended.
  ///
  /// In en, this message translates to:
  /// **'Accept new hosts (recommended)'**
  String get acceptNewHostsRecommended;

  /// No description provided for @askBeforeTrusting.
  ///
  /// In en, this message translates to:
  /// **'Ask before trusting'**
  String get askBeforeTrusting;

  /// No description provided for @doNotVerifyUnsafe.
  ///
  /// In en, this message translates to:
  /// **'Do not verify (unsafe)'**
  String get doNotVerifyUnsafe;

  /// No description provided for @knownHostsFileOptional.
  ///
  /// In en, this message translates to:
  /// **'Known hosts file (optional)'**
  String get knownHostsFileOptional;

  /// No description provided for @proxyCommandOptional.
  ///
  /// In en, this message translates to:
  /// **'ProxyCommand (optional)'**
  String get proxyCommandOptional;

  /// No description provided for @proxyJumpOptional.
  ///
  /// In en, this message translates to:
  /// **'ProxyJump (optional)'**
  String get proxyJumpOptional;

  /// No description provided for @proxyJumpHelp.
  ///
  /// In en, this message translates to:
  /// **'Comma-separated [user@]host[:port]; bracket IPv6 hosts. New hops use independent Auto authentication.'**
  String get proxyJumpHelp;

  /// No description provided for @portForwards.
  ///
  /// In en, this message translates to:
  /// **'Port forwards'**
  String get portForwards;

  /// No description provided for @portForwardsHelp.
  ///
  /// In en, this message translates to:
  /// **'One per line: L bind:port target:port, R bind:port target:port, or D bind:port.'**
  String get portForwardsHelp;

  /// No description provided for @forwardSshAgent.
  ///
  /// In en, this message translates to:
  /// **'Forward SSH agent'**
  String get forwardSshAgent;

  /// No description provided for @agentSocketHelp.
  ///
  /// In en, this message translates to:
  /// **'Blank socket path uses SSH_AUTH_SOCK.'**
  String get agentSocketHelp;

  /// No description provided for @agentSocketOptional.
  ///
  /// In en, this message translates to:
  /// **'Agent socket (optional)'**
  String get agentSocketOptional;

  /// No description provided for @forwardX11.
  ///
  /// In en, this message translates to:
  /// **'Forward X11'**
  String get forwardX11;

  /// No description provided for @x11ForwardingHelp.
  ///
  /// In en, this message translates to:
  /// **'Blank target uses DISPLAY; a 32-character MIT-MAGIC-COOKIE is required.'**
  String get x11ForwardingHelp;

  /// No description provided for @localX11Target.
  ///
  /// In en, this message translates to:
  /// **'Local X11 target host:port'**
  String get localX11Target;

  /// No description provided for @x11AuthenticationCookie.
  ///
  /// In en, this message translates to:
  /// **'X11 authentication cookie'**
  String get x11AuthenticationCookie;

  /// No description provided for @x11CookieRequired.
  ///
  /// In en, this message translates to:
  /// **'Required: exactly 32 hexadecimal characters.'**
  String get x11CookieRequired;

  /// No description provided for @forgetSavedX11Cookie.
  ///
  /// In en, this message translates to:
  /// **'Forget saved X11 cookie'**
  String get forgetSavedX11Cookie;

  /// No description provided for @saveThisSshSession.
  ///
  /// In en, this message translates to:
  /// **'Save this SSH session'**
  String get saveThisSshSession;

  /// No description provided for @secretsEncryptedDescription.
  ///
  /// In en, this message translates to:
  /// **'Secrets are encrypted; the key stays in platform safe storage.'**
  String get secretsEncryptedDescription;

  /// No description provided for @remoteServiceRequiredToSaveProfile.
  ///
  /// In en, this message translates to:
  /// **'A remote data service is required to save profiles. This connection is one-time only.'**
  String get remoteServiceRequiredToSaveProfile;

  /// No description provided for @requiredField.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get requiredField;

  /// Numeric field range validation message
  ///
  /// In en, this message translates to:
  /// **'Enter {minimum}–{maximum}'**
  String enterRange(int minimum, int maximum);

  /// No description provided for @connectTimeoutSeconds.
  ///
  /// In en, this message translates to:
  /// **'Connect timeout (seconds)'**
  String get connectTimeoutSeconds;

  /// No description provided for @keepaliveSeconds.
  ///
  /// In en, this message translates to:
  /// **'Keepalive (seconds)'**
  String get keepaliveSeconds;

  /// No description provided for @keepaliveRetries.
  ///
  /// In en, this message translates to:
  /// **'Keepalive retries'**
  String get keepaliveRetries;

  /// No description provided for @general.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get general;

  /// No description provided for @generalProfileDescription.
  ///
  /// In en, this message translates to:
  /// **'Name and tag the profile before configuring launch behavior.'**
  String get generalProfileDescription;

  /// No description provided for @tags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tags;

  /// No description provided for @tagsCommaHelp.
  ///
  /// In en, this message translates to:
  /// **'Separate tags with commas.'**
  String get tagsCommaHelp;

  /// No description provided for @profileStartupDescription.
  ///
  /// In en, this message translates to:
  /// **'Configure the command, working directory, and process environment.'**
  String get profileStartupDescription;

  /// No description provided for @command.
  ///
  /// In en, this message translates to:
  /// **'Command'**
  String get command;

  /// No description provided for @shellProgram.
  ///
  /// In en, this message translates to:
  /// **'Shell / Program'**
  String get shellProgram;

  /// No description provided for @workingDirectory.
  ///
  /// In en, this message translates to:
  /// **'Working directory'**
  String get workingDirectory;

  /// No description provided for @workingDirectoryHelp.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to use the default working directory.'**
  String get workingDirectoryHelp;

  /// No description provided for @argumentsAndEnvironment.
  ///
  /// In en, this message translates to:
  /// **'Arguments and environment'**
  String get argumentsAndEnvironment;

  /// No description provided for @arguments.
  ///
  /// In en, this message translates to:
  /// **'Arguments'**
  String get arguments;

  /// No description provided for @addArgument.
  ///
  /// In en, this message translates to:
  /// **'Add argument'**
  String get addArgument;

  /// No description provided for @noLaunchArguments.
  ///
  /// In en, this message translates to:
  /// **'No launch arguments'**
  String get noLaunchArguments;

  /// No description provided for @terminal.
  ///
  /// In en, this message translates to:
  /// **'Terminal'**
  String get terminal;

  /// No description provided for @terminalProfileDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose terminal emulation and retained scrollback for new sessions.'**
  String get terminalProfileDescription;

  /// No description provided for @emulation.
  ///
  /// In en, this message translates to:
  /// **'Emulation'**
  String get emulation;

  /// No description provided for @terminalEmulationHelp.
  ///
  /// In en, this message translates to:
  /// **'Select the terminal emulation reported to applications.'**
  String get terminalEmulationHelp;

  /// No description provided for @scrollbackLines.
  ///
  /// In en, this message translates to:
  /// **'Scrollback lines'**
  String get scrollbackLines;

  /// No description provided for @scrollbackLinesHelp.
  ///
  /// In en, this message translates to:
  /// **'Maximum number of lines retained in the scrollback buffer.'**
  String get scrollbackLinesHelp;

  /// No description provided for @linesUnit.
  ///
  /// In en, this message translates to:
  /// **'lines'**
  String get linesUnit;

  /// No description provided for @profileAppearanceDescription.
  ///
  /// In en, this message translates to:
  /// **'Control typography, colors, and cursor behavior.'**
  String get profileAppearanceDescription;

  /// No description provided for @typography.
  ///
  /// In en, this message translates to:
  /// **'Typography'**
  String get typography;

  /// No description provided for @fontFamily.
  ///
  /// In en, this message translates to:
  /// **'Font family'**
  String get fontFamily;

  /// No description provided for @fallbackFonts.
  ///
  /// In en, this message translates to:
  /// **'Fallback fonts'**
  String get fallbackFonts;

  /// No description provided for @addFallbackFont.
  ///
  /// In en, this message translates to:
  /// **'Add fallback'**
  String get addFallbackFont;

  /// No description provided for @noFallbackFonts.
  ///
  /// In en, this message translates to:
  /// **'No fallback fonts'**
  String get noFallbackFonts;

  /// No description provided for @fontSize.
  ///
  /// In en, this message translates to:
  /// **'Font size'**
  String get fontSize;

  /// No description provided for @lineHeight.
  ///
  /// In en, this message translates to:
  /// **'Line height'**
  String get lineHeight;

  /// No description provided for @colors.
  ///
  /// In en, this message translates to:
  /// **'Colors'**
  String get colors;

  /// No description provided for @specialColors.
  ///
  /// In en, this message translates to:
  /// **'Special'**
  String get specialColors;

  /// No description provided for @ansiNormal.
  ///
  /// In en, this message translates to:
  /// **'ANSI normal'**
  String get ansiNormal;

  /// No description provided for @ansiBright.
  ///
  /// In en, this message translates to:
  /// **'ANSI bright'**
  String get ansiBright;

  /// No description provided for @cursor.
  ///
  /// In en, this message translates to:
  /// **'Cursor'**
  String get cursor;

  /// No description provided for @cursorShape.
  ///
  /// In en, this message translates to:
  /// **'Cursor shape'**
  String get cursorShape;

  /// No description provided for @blinkCursor.
  ///
  /// In en, this message translates to:
  /// **'Blink cursor'**
  String get blinkCursor;

  /// No description provided for @keys.
  ///
  /// In en, this message translates to:
  /// **'Keys'**
  String get keys;

  /// No description provided for @keysProfileDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose selection defaults for newly opened sessions.'**
  String get keysProfileDescription;

  /// No description provided for @selection.
  ///
  /// In en, this message translates to:
  /// **'Selection'**
  String get selection;

  /// No description provided for @copyOnSelect.
  ///
  /// In en, this message translates to:
  /// **'Copy on select'**
  String get copyOnSelect;

  /// No description provided for @altClickMovesCursor.
  ///
  /// In en, this message translates to:
  /// **'Alt/Option-click moves cursor'**
  String get altClickMovesCursor;

  /// No description provided for @optionDragMode.
  ///
  /// In en, this message translates to:
  /// **'Option-drag mode'**
  String get optionDragMode;

  /// No description provided for @normalSelection.
  ///
  /// In en, this message translates to:
  /// **'Normal selection'**
  String get normalSelection;

  /// No description provided for @blockSelection.
  ///
  /// In en, this message translates to:
  /// **'Block selection'**
  String get blockSelection;

  /// No description provided for @automation.
  ///
  /// In en, this message translates to:
  /// **'Automation'**
  String get automation;

  /// No description provided for @automationProfileDescription.
  ///
  /// In en, this message translates to:
  /// **'Match terminal output, then notify you or type a fixed reply.'**
  String get automationProfileDescription;

  /// No description provided for @rules.
  ///
  /// In en, this message translates to:
  /// **'Rules'**
  String get rules;

  /// No description provided for @triggers.
  ///
  /// In en, this message translates to:
  /// **'Triggers'**
  String get triggers;

  /// No description provided for @triggerExamples.
  ///
  /// In en, this message translates to:
  /// **'One rule per line: case-sensitive regular expression => action. A pattern without => defaults to notify. notify shows a notification; send: writes text to this session without adding Enter. Use \\r for Enter, \\n for a newline, and \\\\ for a backslash. Text is stored in the Profile; do not put passwords here.\nExamples:\n^ERROR => notify\n^READY\$ => send: hello'**
  String get triggerExamples;

  /// No description provided for @automaticProfileSwitching.
  ///
  /// In en, this message translates to:
  /// **'Automatic profile switching'**
  String get automaticProfileSwitching;

  /// No description provided for @automaticProfileSwitchingHelp.
  ///
  /// In en, this message translates to:
  /// **'When Shell integration reports a host, user or directory change, any matching rule applies this Profile. If several Profiles match, the first in the Profile list wins. Leaving all matching rules restores the original Profile.'**
  String get automaticProfileSwitchingHelp;

  /// No description provided for @advanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get advanced;

  /// No description provided for @advancedProfileDescription.
  ///
  /// In en, this message translates to:
  /// **'Control shell-aware profile behavior for new sessions.'**
  String get advancedProfileDescription;

  /// No description provided for @integration.
  ///
  /// In en, this message translates to:
  /// **'Integration'**
  String get integration;

  /// No description provided for @shellIntegration.
  ///
  /// In en, this message translates to:
  /// **'Shell Integration'**
  String get shellIntegration;

  /// No description provided for @shellIntegrationDescription.
  ///
  /// In en, this message translates to:
  /// **'Enable prompt marks, badges, command navigation, and shell-aware actions.'**
  String get shellIntegrationDescription;

  /// No description provided for @enabledStatus.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get enabledStatus;

  /// No description provided for @disabledStatus.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get disabledStatus;

  /// No description provided for @promptMarks.
  ///
  /// In en, this message translates to:
  /// **'Prompt Marks'**
  String get promptMarks;

  /// No description provided for @tmuxIntegration.
  ///
  /// In en, this message translates to:
  /// **'tmux integration'**
  String get tmuxIntegration;

  /// No description provided for @coprocess.
  ///
  /// In en, this message translates to:
  /// **'Coprocess'**
  String get coprocess;

  /// No description provided for @annotations.
  ///
  /// In en, this message translates to:
  /// **'Annotations'**
  String get annotations;

  /// No description provided for @passwordManager.
  ///
  /// In en, this message translates to:
  /// **'Password manager'**
  String get passwordManager;

  /// No description provided for @commands.
  ///
  /// In en, this message translates to:
  /// **'Commands'**
  String get commands;

  /// No description provided for @output.
  ///
  /// In en, this message translates to:
  /// **'Output'**
  String get output;

  /// No description provided for @paste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get paste;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @recentDirectories.
  ///
  /// In en, this message translates to:
  /// **'Recent Directories'**
  String get recentDirectories;

  /// No description provided for @capturedOutput.
  ///
  /// In en, this message translates to:
  /// **'Captured output'**
  String get capturedOutput;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @pasteHistory.
  ///
  /// In en, this message translates to:
  /// **'Paste history'**
  String get pasteHistory;

  /// No description provided for @clipboardCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not copy. Please try again.'**
  String get clipboardCopyFailed;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @pasted.
  ///
  /// In en, this message translates to:
  /// **'Pasted'**
  String get pasted;

  /// No description provided for @advancedPaste.
  ///
  /// In en, this message translates to:
  /// **'Advanced Paste'**
  String get advancedPaste;

  /// No description provided for @pasteText.
  ///
  /// In en, this message translates to:
  /// **'Paste text'**
  String get pasteText;

  /// No description provided for @text.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get text;

  /// No description provided for @base64Encode.
  ///
  /// In en, this message translates to:
  /// **'Base64 encode'**
  String get base64Encode;

  /// No description provided for @byteCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 byte} other{{count} bytes}}'**
  String byteCount(int count);

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get note;

  /// No description provided for @annotationSelectionRequiredBody.
  ///
  /// In en, this message translates to:
  /// **'Annotations are created from selected terminal text in the active pane.'**
  String get annotationSelectionRequiredBody;

  /// No description provided for @label.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get label;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @commandLabel.
  ///
  /// In en, this message translates to:
  /// **'Command label'**
  String get commandLabel;

  /// No description provided for @run.
  ///
  /// In en, this message translates to:
  /// **'Run'**
  String get run;

  /// No description provided for @lineCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 line} other{{count} lines}}'**
  String lineCount(int count);

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @available.
  ///
  /// In en, this message translates to:
  /// **'available'**
  String get available;

  /// No description provided for @waiting.
  ///
  /// In en, this message translates to:
  /// **'waiting'**
  String get waiting;

  /// No description provided for @globalLine.
  ///
  /// In en, this message translates to:
  /// **'Global line {line}'**
  String globalLine(int line);

  /// No description provided for @scrollbackOffset.
  ///
  /// In en, this message translates to:
  /// **'Offset {offset}'**
  String scrollbackOffset(int offset);

  /// No description provided for @regexError.
  ///
  /// In en, this message translates to:
  /// **'Regex error'**
  String get regexError;

  /// No description provided for @invalidRegularExpression.
  ///
  /// In en, this message translates to:
  /// **'Invalid regular expression'**
  String get invalidRegularExpression;

  /// No description provided for @noMatches.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get noMatches;

  /// No description provided for @smartCaseSubstring.
  ///
  /// In en, this message translates to:
  /// **'Smart Case Substring'**
  String get smartCaseSubstring;

  /// No description provided for @caseSensitiveSubstring.
  ///
  /// In en, this message translates to:
  /// **'Case-Sensitive Substring'**
  String get caseSensitiveSubstring;

  /// No description provided for @caseInsensitiveSubstring.
  ///
  /// In en, this message translates to:
  /// **'Case-Insensitive Substring'**
  String get caseInsensitiveSubstring;

  /// No description provided for @caseSensitiveRegex.
  ///
  /// In en, this message translates to:
  /// **'Case-Sensitive Regex'**
  String get caseSensitiveRegex;

  /// No description provided for @caseInsensitiveRegex.
  ///
  /// In en, this message translates to:
  /// **'Case-Insensitive Regex'**
  String get caseInsensitiveRegex;

  /// No description provided for @searchFilterValue.
  ///
  /// In en, this message translates to:
  /// **'Search filter: {filter}'**
  String searchFilterValue(String filter);

  /// No description provided for @searchFilter.
  ///
  /// In en, this message translates to:
  /// **'Search filter'**
  String get searchFilter;

  /// No description provided for @filter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filter;

  /// No description provided for @currentTab.
  ///
  /// In en, this message translates to:
  /// **'Current tab'**
  String get currentTab;

  /// No description provided for @allTabs.
  ///
  /// In en, this message translates to:
  /// **'All tabs'**
  String get allTabs;

  /// No description provided for @paneShort.
  ///
  /// In en, this message translates to:
  /// **'Pane'**
  String get paneShort;

  /// No description provided for @tabShort.
  ///
  /// In en, this message translates to:
  /// **'Tab'**
  String get tabShort;

  /// No description provided for @scope.
  ///
  /// In en, this message translates to:
  /// **'Scope'**
  String get scope;

  /// No description provided for @searchScopeValue.
  ///
  /// In en, this message translates to:
  /// **'Search scope: {scope}'**
  String searchScopeValue(String scope);

  /// No description provided for @clearSearchText.
  ///
  /// In en, this message translates to:
  /// **'Clear search text'**
  String get clearSearchText;

  /// No description provided for @searchResultValue.
  ///
  /// In en, this message translates to:
  /// **'Search result: {result}'**
  String searchResultValue(String result);

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @previousMatch.
  ///
  /// In en, this message translates to:
  /// **'Previous match'**
  String get previousMatch;

  /// No description provided for @nextMatch.
  ///
  /// In en, this message translates to:
  /// **'Next match'**
  String get nextMatch;

  /// No description provided for @closeSearch.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get closeSearch;

  /// No description provided for @matchCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 match} other{{count} matches}}'**
  String matchCount(int count);

  /// No description provided for @noMatchesInReplayHistory.
  ///
  /// In en, this message translates to:
  /// **'No matches in replay history.'**
  String get noMatchesInReplayHistory;

  /// No description provided for @uniqueReplayMatchCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 unique match in replay} other{{count} unique matches in replay}}'**
  String uniqueReplayMatchCount(int count);

  /// No description provided for @idleGapValue.
  ///
  /// In en, this message translates to:
  /// **'Idle gap: {duration}'**
  String idleGapValue(String duration);

  /// No description provided for @noReplayFrames.
  ///
  /// In en, this message translates to:
  /// **'No replay frames'**
  String get noReplayFrames;

  /// No description provided for @recordedAtDimensions.
  ///
  /// In en, this message translates to:
  /// **'Recorded at {columns}x{rows}'**
  String recordedAtDimensions(int columns, int rows);

  /// No description provided for @noReplayFramesCapturedYet.
  ///
  /// In en, this message translates to:
  /// **'No replay frames captured yet.'**
  String get noReplayFramesCapturedYet;

  /// No description provided for @replayRecentActivityLayout.
  ///
  /// In en, this message translates to:
  /// **'Replay recent activity layout'**
  String get replayRecentActivityLayout;

  /// No description provided for @closeReplay.
  ///
  /// In en, this message translates to:
  /// **'Close replay'**
  String get closeReplay;

  /// No description provided for @terminalChanged.
  ///
  /// In en, this message translates to:
  /// **'Terminal changed'**
  String get terminalChanged;

  /// No description provided for @replayControlsRecentActivity.
  ///
  /// In en, this message translates to:
  /// **'Replay controls for recent activity'**
  String get replayControlsRecentActivity;

  /// No description provided for @retentionDisabled.
  ///
  /// In en, this message translates to:
  /// **'Retention disabled'**
  String get retentionDisabled;

  /// No description provided for @retainsLatestFrames.
  ///
  /// In en, this message translates to:
  /// **'Retains latest {count, plural, =1{1 frame} other{{count} frames}}'**
  String retainsLatestFrames(int count);

  /// No description provided for @recentActivity.
  ///
  /// In en, this message translates to:
  /// **'Recent activity'**
  String get recentActivity;

  /// No description provided for @stepBackInReplay.
  ///
  /// In en, this message translates to:
  /// **'Step back in replay'**
  String get stepBackInReplay;

  /// No description provided for @pauseReplay.
  ///
  /// In en, this message translates to:
  /// **'Pause replay'**
  String get pauseReplay;

  /// No description provided for @playReplay.
  ///
  /// In en, this message translates to:
  /// **'Play replay'**
  String get playReplay;

  /// No description provided for @stepForwardInReplay.
  ///
  /// In en, this message translates to:
  /// **'Step forward in replay'**
  String get stepForwardInReplay;

  /// No description provided for @playbackSpeedValue.
  ///
  /// In en, this message translates to:
  /// **'Playback speed {speed} times'**
  String playbackSpeedValue(String speed);

  /// No description provided for @playbackSpeed.
  ///
  /// In en, this message translates to:
  /// **'Playback speed'**
  String get playbackSpeed;

  /// No description provided for @realTimeShort.
  ///
  /// In en, this message translates to:
  /// **'Real'**
  String get realTimeShort;

  /// No description provided for @smartTimeShort.
  ///
  /// In en, this message translates to:
  /// **'Smart'**
  String get smartTimeShort;

  /// No description provided for @replayTimingValue.
  ///
  /// In en, this message translates to:
  /// **'{mode} replay timing'**
  String replayTimingValue(String mode);

  /// No description provided for @replayTiming.
  ///
  /// In en, this message translates to:
  /// **'Replay timing'**
  String get replayTiming;

  /// No description provided for @smartReplayTimingDescription.
  ///
  /// In en, this message translates to:
  /// **'Smart · skip long idle gaps'**
  String get smartReplayTimingDescription;

  /// No description provided for @realReplayTimingDescription.
  ///
  /// In en, this message translates to:
  /// **'Real time · preserve all gaps'**
  String get realReplayTimingDescription;

  /// No description provided for @fitRecordedSize.
  ///
  /// In en, this message translates to:
  /// **'Fit recorded size'**
  String get fitRecordedSize;

  /// No description provided for @copyVisible.
  ///
  /// In en, this message translates to:
  /// **'Copy visible'**
  String get copyVisible;

  /// No description provided for @copySelection.
  ///
  /// In en, this message translates to:
  /// **'Copy selection'**
  String get copySelection;

  /// No description provided for @clearHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get clearHistory;

  /// No description provided for @searchReplay.
  ///
  /// In en, this message translates to:
  /// **'Search replay'**
  String get searchReplay;

  /// No description provided for @previousSearchMatch.
  ///
  /// In en, this message translates to:
  /// **'Previous search match'**
  String get previousSearchMatch;

  /// No description provided for @nextSearchMatch.
  ///
  /// In en, this message translates to:
  /// **'Next search match'**
  String get nextSearchMatch;

  /// No description provided for @savedTerminalRecordings.
  ///
  /// In en, this message translates to:
  /// **'Saved terminal recordings'**
  String get savedTerminalRecordings;

  /// No description provided for @savedRecordings.
  ///
  /// In en, this message translates to:
  /// **'Saved Recordings'**
  String get savedRecordings;

  /// No description provided for @importEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Import…'**
  String get importEllipsis;

  /// No description provided for @refreshRecordings.
  ///
  /// In en, this message translates to:
  /// **'Refresh recordings'**
  String get refreshRecordings;

  /// No description provided for @closeSavedRecordings.
  ///
  /// In en, this message translates to:
  /// **'Close Saved Recordings'**
  String get closeSavedRecordings;

  /// No description provided for @searchRecordings.
  ///
  /// In en, this message translates to:
  /// **'Search recordings'**
  String get searchRecordings;

  /// No description provided for @filterPlayableOnly.
  ///
  /// In en, this message translates to:
  /// **'Filter: Playable only'**
  String get filterPlayableOnly;

  /// No description provided for @filterAllRecordings.
  ///
  /// In en, this message translates to:
  /// **'Filter: All recordings'**
  String get filterAllRecordings;

  /// No description provided for @filterRecordings.
  ///
  /// In en, this message translates to:
  /// **'Filter recordings'**
  String get filterRecordings;

  /// No description provided for @allRecordings.
  ///
  /// In en, this message translates to:
  /// **'All recordings'**
  String get allRecordings;

  /// No description provided for @playableOnly.
  ///
  /// In en, this message translates to:
  /// **'Playable only'**
  String get playableOnly;

  /// No description provided for @recordingSortValue.
  ///
  /// In en, this message translates to:
  /// **'Sort: {sort}'**
  String recordingSortValue(String sort);

  /// No description provided for @recordingSortOrder.
  ///
  /// In en, this message translates to:
  /// **'Recording sort order'**
  String get recordingSortOrder;

  /// No description provided for @newest.
  ///
  /// In en, this message translates to:
  /// **'Newest'**
  String get newest;

  /// No description provided for @oldest.
  ///
  /// In en, this message translates to:
  /// **'Oldest'**
  String get oldest;

  /// No description provided for @recordingsMayContainSensitiveOutput.
  ///
  /// In en, this message translates to:
  /// **'Recordings may contain sensitive terminal output.'**
  String get recordingsMayContainSensitiveOutput;

  /// No description provided for @recordingMayContainSensitiveOutput.
  ///
  /// In en, this message translates to:
  /// **'This recording may contain sensitive output.'**
  String get recordingMayContainSensitiveOutput;

  /// No description provided for @recordingCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 recording} other{{count} recordings}}'**
  String recordingCount(int count);

  /// No description provided for @noMatchingRecordings.
  ///
  /// In en, this message translates to:
  /// **'No matching recordings'**
  String get noMatchingRecordings;

  /// No description provided for @noSavedRecordings.
  ///
  /// In en, this message translates to:
  /// **'No saved recordings'**
  String get noSavedRecordings;

  /// No description provided for @actionsForNamedItem.
  ///
  /// In en, this message translates to:
  /// **'Actions for {name}'**
  String actionsForNamedItem(String name);

  /// No description provided for @recordingActions.
  ///
  /// In en, this message translates to:
  /// **'Recording actions'**
  String get recordingActions;

  /// No description provided for @renameEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Rename…'**
  String get renameEllipsis;

  /// No description provided for @revealInFinder.
  ///
  /// In en, this message translates to:
  /// **'Reveal in Finder'**
  String get revealInFinder;

  /// No description provided for @exportEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Export…'**
  String get exportEllipsis;

  /// No description provided for @moveToTrash.
  ///
  /// In en, this message translates to:
  /// **'Move to Trash'**
  String get moveToTrash;

  /// No description provided for @couldNotStartReplay.
  ///
  /// In en, this message translates to:
  /// **'Could not start replay: {error}'**
  String couldNotStartReplay(String error);

  /// No description provided for @couldNotSeekRecording.
  ///
  /// In en, this message translates to:
  /// **'Could not seek recording: {error}'**
  String couldNotSeekRecording(String error);

  /// No description provided for @inputIncluded.
  ///
  /// In en, this message translates to:
  /// **'Input included'**
  String get inputIncluded;

  /// No description provided for @keystrokesRedactedCommandMetadataIncluded.
  ///
  /// In en, this message translates to:
  /// **'Keystrokes redacted · command metadata included'**
  String get keystrokesRedactedCommandMetadataIncluded;

  /// No description provided for @keystrokesRedacted.
  ///
  /// In en, this message translates to:
  /// **'Keystrokes redacted'**
  String get keystrokesRedacted;

  /// No description provided for @recordedSession.
  ///
  /// In en, this message translates to:
  /// **'Recorded session'**
  String get recordedSession;

  /// No description provided for @recordingDetail.
  ///
  /// In en, this message translates to:
  /// **'{session} · {disclosure}'**
  String recordingDetail(String session, String disclosure);

  /// No description provided for @preparingReplay.
  ///
  /// In en, this message translates to:
  /// **'Preparing replay…'**
  String get preparingReplay;

  /// No description provided for @replayRecordingLayout.
  ///
  /// In en, this message translates to:
  /// **'Replay recording layout for {name}'**
  String replayRecordingLayout(String name);

  /// No description provided for @recording.
  ///
  /// In en, this message translates to:
  /// **'Recording'**
  String get recording;

  /// No description provided for @matchesAcrossReplay.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 match across replay} other{{count} matches across replay}}'**
  String matchesAcrossReplay(int count);

  /// No description provided for @replayControlsForRecording.
  ///
  /// In en, this message translates to:
  /// **'Replay controls for recording'**
  String get replayControlsForRecording;

  /// No description provided for @idleInterval.
  ///
  /// In en, this message translates to:
  /// **'Idle interval'**
  String get idleInterval;

  /// No description provided for @inputEvent.
  ///
  /// In en, this message translates to:
  /// **'Input event'**
  String get inputEvent;

  /// No description provided for @terminalResized.
  ///
  /// In en, this message translates to:
  /// **'Terminal resized'**
  String get terminalResized;

  /// No description provided for @sessionExited.
  ///
  /// In en, this message translates to:
  /// **'Session exited'**
  String get sessionExited;

  /// No description provided for @outputEvent.
  ///
  /// In en, this message translates to:
  /// **'Output event'**
  String get outputEvent;

  /// No description provided for @activity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get activity;

  /// No description provided for @remoteActivity.
  ///
  /// In en, this message translates to:
  /// **'Remote activity'**
  String get remoteActivity;

  /// No description provided for @commandNumber.
  ///
  /// In en, this message translates to:
  /// **'Command {number}'**
  String commandNumber(int number);

  /// No description provided for @replayTimelineSemantics.
  ///
  /// In en, this message translates to:
  /// **'{context}, {position} of {duration}'**
  String replayTimelineSemantics(
    String context,
    String position,
    String duration,
  );

  /// No description provided for @exitCode.
  ///
  /// In en, this message translates to:
  /// **'Exit code {code}'**
  String exitCode(int code);

  /// No description provided for @jumpToReplaySegment.
  ///
  /// In en, this message translates to:
  /// **'Jump to {segment} at {time}'**
  String jumpToReplaySegment(String segment, String time);

  /// No description provided for @remote.
  ///
  /// In en, this message translates to:
  /// **'Remote'**
  String get remote;

  /// No description provided for @idle.
  ///
  /// In en, this message translates to:
  /// **'Idle'**
  String get idle;

  /// No description provided for @remoteSession.
  ///
  /// In en, this message translates to:
  /// **'Remote session'**
  String get remoteSession;

  /// No description provided for @idleGap.
  ///
  /// In en, this message translates to:
  /// **'Idle gap'**
  String get idleGap;

  /// No description provided for @shellSemantics.
  ///
  /// In en, this message translates to:
  /// **'Shell semantics'**
  String get shellSemantics;

  /// No description provided for @activityFallbackNoShellHook.
  ///
  /// In en, this message translates to:
  /// **'Activity fallback · no shell hook'**
  String get activityFallbackNoShellHook;

  /// No description provided for @terminalActionName.
  ///
  /// In en, this message translates to:
  /// **'{action, select, new_tab{New tab} new_ssh_session{New SSH session} new_tab_at_folder{New tab at folder} open_recording_for_replay{Replay} duplicate_current_cwd{New terminal in current directory} reopen_closed_tab{Reopen closed tab} open_launcher{Open launcher} open_command_menu{Open command menu} open_sftp_panel{Open SFTP panel} split_right{Split right} split_down{Split down} focus_next_pane{Focus next pane} focus_previous_pane{Focus previous pane} resize_pane{Resize pane} swap_pane{Swap pane} zoom_pane{Zoom pane} close_pane{Close pane} reopen_closed_pane{Reopen closed pane} close_active_tab{Close active tab} open_defaults{Open defaults} activate_tab{Activate tab} copy{Copy} copy_command_output{Copy command output} paste{Paste} toggle_read_only{Toggle read-only} toggle_replay_recording{Toggle replay recording} clear_buffer{Clear buffer} replay_recent_activity{Replay recent activity} search_scrollback{Search scrollback} next_search_match{Next search match} previous_search_match{Previous search match} clear_search{Clear search} defaults{Defaults} profiles{Profiles} request_quit_confirmation{Request quit confirmation} previous_prompt{Previous prompt} next_prompt{Next prompt} export_scrollback{Export scrollback} shell_capabilities{Shell capabilities} export_diagnostics{Export diagnostics} other{{action}}}'**
  String terminalActionName(String action);

  /// No description provided for @appCategory.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get appCategory;

  /// No description provided for @sessionCategory.
  ///
  /// In en, this message translates to:
  /// **'Session'**
  String get sessionCategory;

  /// No description provided for @replayCategory.
  ///
  /// In en, this message translates to:
  /// **'Replay'**
  String get replayCategory;

  /// No description provided for @paneCategory.
  ///
  /// In en, this message translates to:
  /// **'Pane'**
  String get paneCategory;

  /// No description provided for @layoutCategory.
  ///
  /// In en, this message translates to:
  /// **'Layout'**
  String get layoutCategory;

  /// No description provided for @navigationCategory.
  ///
  /// In en, this message translates to:
  /// **'Navigation'**
  String get navigationCategory;

  /// No description provided for @integrationCategory.
  ///
  /// In en, this message translates to:
  /// **'Integration'**
  String get integrationCategory;

  /// No description provided for @appFocused.
  ///
  /// In en, this message translates to:
  /// **'App focused'**
  String get appFocused;

  /// No description provided for @terminalFocused.
  ///
  /// In en, this message translates to:
  /// **'Terminal focused'**
  String get terminalFocused;

  /// No description provided for @appWideFallback.
  ///
  /// In en, this message translates to:
  /// **'App-wide fallback'**
  String get appWideFallback;

  /// No description provided for @commandMenuOpen.
  ///
  /// In en, this message translates to:
  /// **'Command menu open'**
  String get commandMenuOpen;

  /// No description provided for @notAssigned.
  ///
  /// In en, this message translates to:
  /// **'Not assigned'**
  String get notAssigned;

  /// No description provided for @noShortcut.
  ///
  /// In en, this message translates to:
  /// **'no shortcut'**
  String get noShortcut;

  /// No description provided for @shortcutConflict.
  ///
  /// In en, this message translates to:
  /// **'Conflict'**
  String get shortcutConflict;

  /// No description provided for @shortcutDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get shortcutDisabled;

  /// No description provided for @shortcutCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get shortcutCustom;

  /// No description provided for @shortcutUnassigned.
  ///
  /// In en, this message translates to:
  /// **'Unassigned'**
  String get shortcutUnassigned;

  /// No description provided for @shortcutActionColumn.
  ///
  /// In en, this message translates to:
  /// **'Action'**
  String get shortcutActionColumn;

  /// No description provided for @shortcutValueColumn.
  ///
  /// In en, this message translates to:
  /// **'Shortcut'**
  String get shortcutValueColumn;

  /// No description provided for @shortcutDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get shortcutDefault;

  /// No description provided for @shortcutActionSemantics.
  ///
  /// In en, this message translates to:
  /// **'{action}, {state}, {shortcut}'**
  String shortcutActionSemantics(String action, String state, String shortcut);

  /// No description provided for @listAndSeparator.
  ///
  /// In en, this message translates to:
  /// **' and '**
  String get listAndSeparator;

  /// No description provided for @profileColorName.
  ///
  /// In en, this message translates to:
  /// **'{color, select, special_foreground{Foreground} special_background{Background} special_cursor{Cursor color} special_selection{Selection color} special_tab{Tab color} normal_black{Black} normal_red{Red} normal_green{Green} normal_yellow{Yellow} normal_blue{Blue} normal_magenta{Magenta} normal_cyan{Cyan} normal_white{White} bright_black{Bright black} bright_red{Bright red} bright_green{Bright green} bright_yellow{Bright yellow} bright_blue{Bright blue} bright_magenta{Bright magenta} bright_cyan{Bright cyan} bright_white{Bright white} other{{color}}}'**
  String profileColorName(String color);

  /// No description provided for @moveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get moveUp;

  /// No description provided for @moveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get moveDown;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @environmentVariables.
  ///
  /// In en, this message translates to:
  /// **'Environment variables'**
  String get environmentVariables;

  /// No description provided for @addVariable.
  ///
  /// In en, this message translates to:
  /// **'Add variable'**
  String get addVariable;

  /// No description provided for @noEnvironmentVariables.
  ///
  /// In en, this message translates to:
  /// **'No environment variables'**
  String get noEnvironmentVariables;

  /// No description provided for @key.
  ///
  /// In en, this message translates to:
  /// **'Key'**
  String get key;

  /// No description provided for @value.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get value;

  /// No description provided for @environmentVariableKey.
  ///
  /// In en, this message translates to:
  /// **'Environment variable key {number}'**
  String environmentVariableKey(int number);

  /// No description provided for @environmentVariableValue.
  ///
  /// In en, this message translates to:
  /// **'Environment variable value {number}'**
  String environmentVariableValue(int number);

  /// No description provided for @variableName.
  ///
  /// In en, this message translates to:
  /// **'Variable name'**
  String get variableName;

  /// No description provided for @removeVariable.
  ///
  /// In en, this message translates to:
  /// **'Remove variable'**
  String get removeVariable;

  /// No description provided for @themePresets.
  ///
  /// In en, this message translates to:
  /// **'Theme presets'**
  String get themePresets;

  /// No description provided for @themePresetsDescription.
  ///
  /// In en, this message translates to:
  /// **'Follow the app theme, apply a curated palette, or fine-tune individual colors.'**
  String get themePresetsDescription;

  /// No description provided for @followApplicationThemeColors.
  ///
  /// In en, this message translates to:
  /// **'Follow application theme colors'**
  String get followApplicationThemeColors;

  /// No description provided for @followAppTheme.
  ///
  /// In en, this message translates to:
  /// **'Follow app theme'**
  String get followAppTheme;

  /// No description provided for @followAppThemeDescription.
  ///
  /// In en, this message translates to:
  /// **'Terminal background and text update when the application theme changes.'**
  String get followAppThemeDescription;

  /// No description provided for @pickColor.
  ///
  /// In en, this message translates to:
  /// **'Pick color'**
  String get pickColor;

  /// No description provided for @inheritingDefaultTerminalColor.
  ///
  /// In en, this message translates to:
  /// **'Inheriting default terminal color'**
  String get inheritingDefaultTerminalColor;

  /// No description provided for @currentColorValue.
  ///
  /// In en, this message translates to:
  /// **'Current color {color}'**
  String currentColorValue(String color);

  /// No description provided for @hexColorOrEmpty.
  ///
  /// In en, this message translates to:
  /// **'#RRGGBB or empty'**
  String get hexColorOrEmpty;

  /// No description provided for @hex.
  ///
  /// In en, this message translates to:
  /// **'Hex'**
  String get hex;

  /// No description provided for @palette.
  ///
  /// In en, this message translates to:
  /// **'Palette'**
  String get palette;

  /// No description provided for @hue.
  ///
  /// In en, this message translates to:
  /// **'Hue'**
  String get hue;

  /// No description provided for @resetToDefault.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get resetToDefault;

  /// No description provided for @pick.
  ///
  /// In en, this message translates to:
  /// **'Pick'**
  String get pick;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @pickNamedColor.
  ///
  /// In en, this message translates to:
  /// **'Pick {name} color'**
  String pickNamedColor(String name);

  /// No description provided for @resetNamedColor.
  ///
  /// In en, this message translates to:
  /// **'Reset {name} color'**
  String resetNamedColor(String name);

  /// No description provided for @colorPalette.
  ///
  /// In en, this message translates to:
  /// **'Color palette'**
  String get colorPalette;

  /// No description provided for @hueSlider.
  ///
  /// In en, this message translates to:
  /// **'Hue slider'**
  String get hueSlider;

  /// No description provided for @hexColorValidation.
  ///
  /// In en, this message translates to:
  /// **'Use #RRGGBB or leave empty.'**
  String get hexColorValidation;

  /// No description provided for @dynamicProfiles.
  ///
  /// In en, this message translates to:
  /// **'Dynamic Profiles'**
  String get dynamicProfiles;

  /// No description provided for @import.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get import;

  /// No description provided for @osc52Clipboard.
  ///
  /// In en, this message translates to:
  /// **'OSC 52 clipboard'**
  String get osc52Clipboard;

  /// No description provided for @osc52ClipboardDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose how terminal escape sequences may access the system clipboard.'**
  String get osc52ClipboardDescription;

  /// No description provided for @securityPermissions.
  ///
  /// In en, this message translates to:
  /// **'Security & permissions'**
  String get securityPermissions;

  /// No description provided for @securityPermissionsDescription.
  ///
  /// In en, this message translates to:
  /// **'Control how terminal sessions interact with the app and remote system while balancing safety and convenience.'**
  String get securityPermissionsDescription;

  /// No description provided for @sessionInteractionsPermissions.
  ///
  /// In en, this message translates to:
  /// **'Session interactions & permissions'**
  String get sessionInteractionsPermissions;

  /// No description provided for @sessionInteractionsPermissionsDescription.
  ///
  /// In en, this message translates to:
  /// **'Manage requests initiated by terminal applications or remote systems and understand their security impact.'**
  String get sessionInteractionsPermissionsDescription;

  /// No description provided for @securityImpact.
  ///
  /// In en, this message translates to:
  /// **'Security impact'**
  String get securityImpact;

  /// No description provided for @currentPolicy.
  ///
  /// In en, this message translates to:
  /// **'Current policy'**
  String get currentPolicy;

  /// No description provided for @riskLevel.
  ///
  /// In en, this message translates to:
  /// **'Risk level'**
  String get riskLevel;

  /// No description provided for @riskLevelName.
  ///
  /// In en, this message translates to:
  /// **'{level, select, low{Low} medium{Medium} high{High} other{{level}}}'**
  String riskLevelName(String level);

  /// No description provided for @behaviorBoundary.
  ///
  /// In en, this message translates to:
  /// **'Behavior boundary'**
  String get behaviorBoundary;

  /// No description provided for @recommendation.
  ///
  /// In en, this message translates to:
  /// **'Why this is recommended'**
  String get recommendation;

  /// No description provided for @recommendedSetting.
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get recommendedSetting;

  /// No description provided for @permissionRecommendation.
  ///
  /// In en, this message translates to:
  /// **'{permission, select, osc52{Per-profile control balances clipboard convenience with protection for sensitive content.} openUrl{Per-request confirmation prevents remote content from opening external links without explicit consent.} attention{Deny nonessential alerts to avoid interruption; allow bounded attention only when needed.} other{Keeping an explicit user confirmation helps control interactions initiated by terminal content.}}'**
  String permissionRecommendation(String permission);

  /// No description provided for @manageDecisions.
  ///
  /// In en, this message translates to:
  /// **'Manage decisions'**
  String get manageDecisions;

  /// No description provided for @terminalUrlRequests.
  ///
  /// In en, this message translates to:
  /// **'Terminal URL requests'**
  String get terminalUrlRequests;

  /// No description provided for @terminalUrlRequestsDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose whether OSC 1337 OpenURL requests may ask for permission. URLs are never opened automatically.'**
  String get terminalUrlRequestsDescription;

  /// No description provided for @terminalAttentionRequests.
  ///
  /// In en, this message translates to:
  /// **'Terminal attention requests'**
  String get terminalAttentionRequests;

  /// No description provided for @terminalAttentionRequestsDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose whether OSC 1337 RequestAttention may use a bounded Dock alert or a cursor-local visual effect. Requests never activate or focus the app.'**
  String get terminalAttentionRequestsDescription;

  /// No description provided for @terminalVariableReports.
  ///
  /// In en, this message translates to:
  /// **'Terminal variable reports'**
  String get terminalVariableReports;

  /// No description provided for @terminalVariableReportsDescription.
  ///
  /// In en, this message translates to:
  /// **'OSC 1337 ReportVariable requests are denied the first time. Remembered decisions apply only to the named session.* or user.* variable.'**
  String get terminalVariableReportsDescription;

  /// No description provided for @noRememberedDecisions.
  ///
  /// In en, this message translates to:
  /// **'No remembered decisions'**
  String get noRememberedDecisions;

  /// No description provided for @rememberedDecisionSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} remembered · {allowed} allowed · {denied} denied'**
  String rememberedDecisionSummary(int count, int allowed, int denied);

  /// No description provided for @forgettingDecisionsHelp.
  ///
  /// In en, this message translates to:
  /// **'Forgetting decisions restores the safe first-request denial and lets the app ask again later.'**
  String get forgettingDecisionsHelp;

  /// No description provided for @allow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get allow;

  /// No description provided for @deny.
  ///
  /// In en, this message translates to:
  /// **'Deny'**
  String get deny;

  /// No description provided for @forgetDecisionFor.
  ///
  /// In en, this message translates to:
  /// **'Forget decision for {name}'**
  String forgetDecisionFor(String name);

  /// No description provided for @forgetAllDecisions.
  ///
  /// In en, this message translates to:
  /// **'Forget all decisions'**
  String get forgetAllDecisions;

  /// No description provided for @dataService.
  ///
  /// In en, this message translates to:
  /// **'Data sync'**
  String get dataService;

  /// No description provided for @dataServiceDescriptionLocalAvailable.
  ///
  /// In en, this message translates to:
  /// **'Data is always saved locally. Optionally connect an API to keep supported data in sync across devices.'**
  String get dataServiceDescriptionLocalAvailable;

  /// No description provided for @dataServiceDescriptionRemoteOnly.
  ///
  /// In en, this message translates to:
  /// **'Data is always saved locally. Optionally connect a remote API to keep supported data in sync across devices.'**
  String get dataServiceDescriptionRemoteOnly;

  /// No description provided for @activeDataService.
  ///
  /// In en, this message translates to:
  /// **'Active data mode: {service}'**
  String activeDataService(String service);

  /// No description provided for @activeNow.
  ///
  /// In en, this message translates to:
  /// **'Active mode: {service}'**
  String activeNow(String service);

  /// No description provided for @currentlyRunning.
  ///
  /// In en, this message translates to:
  /// **'Currently running: {service}'**
  String currentlyRunning(String service);

  /// No description provided for @running.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get running;

  /// No description provided for @selected.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get selected;

  /// Label for the active data mode when another mode is selected
  ///
  /// In en, this message translates to:
  /// **'Current mode'**
  String get currentMode;

  /// No description provided for @dataServiceMode.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get dataServiceMode;

  /// No description provided for @apiService.
  ///
  /// In en, this message translates to:
  /// **'API service'**
  String get apiService;

  /// No description provided for @configurationAndStorage.
  ///
  /// In en, this message translates to:
  /// **'Local data & sync'**
  String get configurationAndStorage;

  /// No description provided for @crossDeviceSync.
  ///
  /// In en, this message translates to:
  /// **'Cross-device sync'**
  String get crossDeviceSync;

  /// No description provided for @dataModeApiSummary.
  ///
  /// In en, this message translates to:
  /// **'{deployment, select, disabled{No API process} local{Start the local API service} remote{Connect to a remote API} other{{deployment}}}'**
  String dataModeApiSummary(String deployment);

  /// No description provided for @dataModeStorageSummary.
  ///
  /// In en, this message translates to:
  /// **'{deployment, select, disabled{Keep data on this device} local{Keep data on this device} remote{Keep data on this device} other{{deployment}}}'**
  String dataModeStorageSummary(String deployment);

  /// No description provided for @dataModeSyncSummary.
  ///
  /// In en, this message translates to:
  /// **'{deployment, select, disabled{Sync off} local{Sync off} remote{Sync with the API after sign-in} other{{deployment}}}'**
  String dataModeSyncSummary(String deployment);

  /// No description provided for @localTerminal.
  ///
  /// In en, this message translates to:
  /// **'Local terminal'**
  String get localTerminal;

  /// No description provided for @noDataService.
  ///
  /// In en, this message translates to:
  /// **'No data service'**
  String get noDataService;

  /// No description provided for @bundledLocalService.
  ///
  /// In en, this message translates to:
  /// **'Bundled local service'**
  String get bundledLocalService;

  /// No description provided for @remoteService.
  ///
  /// In en, this message translates to:
  /// **'Remote service'**
  String get remoteService;

  /// No description provided for @localTerminalNoApiDescription.
  ///
  /// In en, this message translates to:
  /// **'Keep using local data without API sync.'**
  String get localTerminalNoApiDescription;

  /// No description provided for @noDataServiceDescription.
  ///
  /// In en, this message translates to:
  /// **'Keep using local data without API sync.'**
  String get noDataServiceDescription;

  /// No description provided for @bundledLocalServiceDescription.
  ///
  /// In en, this message translates to:
  /// **'Keep data on this Mac without a remote sync target.'**
  String get bundledLocalServiceDescription;

  /// No description provided for @migrateRemoteApiData.
  ///
  /// In en, this message translates to:
  /// **'Migrate remote API data'**
  String get migrateRemoteApiData;

  /// No description provided for @migrateRemoteApiDataDescription.
  ///
  /// In en, this message translates to:
  /// **'The app starts a temporary bundled API and merges remote resources before switching. Remote data is retained if startup, export, or merge fails.'**
  String get migrateRemoteApiDataDescription;

  /// No description provided for @remoteServiceDescription.
  ///
  /// In en, this message translates to:
  /// **'Keep local data available and sync supported changes with the configured API.'**
  String get remoteServiceDescription;

  /// No description provided for @migrateLocalApiData.
  ///
  /// In en, this message translates to:
  /// **'Migrate local API data'**
  String get migrateLocalApiData;

  /// No description provided for @migrateLocalApiDataDescription.
  ///
  /// In en, this message translates to:
  /// **'The app exports and merges local resources before switching. Local data is retained if authentication, export, or merge fails.'**
  String get migrateLocalApiDataDescription;

  /// No description provided for @reconnectRequested.
  ///
  /// In en, this message translates to:
  /// **'Reconnect requested'**
  String get reconnectRequested;

  /// No description provided for @reconnectSignIn.
  ///
  /// In en, this message translates to:
  /// **'Reconnect / sign in'**
  String get reconnectSignIn;

  /// No description provided for @remoteApiBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'Remote API base URL'**
  String get remoteApiBaseUrl;

  /// No description provided for @loginPasswordHelp.
  ///
  /// In en, this message translates to:
  /// **'Used only for this login request.'**
  String get loginPasswordHelp;

  /// No description provided for @appleMasterKeyEncryptionDescription.
  ///
  /// In en, this message translates to:
  /// **'Encryption uses the one Ianvs master key managed automatically by iCloud Keychain.'**
  String get appleMasterKeyEncryptionDescription;

  /// No description provided for @deviceMasterKeyEncryptionDescription.
  ///
  /// In en, this message translates to:
  /// **'Encryption uses the one Ianvs master key stored on this device. Export or import it in Master key management when moving to another platform.'**
  String get deviceMasterKeyEncryptionDescription;

  /// No description provided for @dataServiceRestartNotice.
  ///
  /// In en, this message translates to:
  /// **'Local data remains available. Sync connection changes are applied when you save.'**
  String get dataServiceRestartNotice;

  /// No description provided for @enterRemoteApiBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter the remote API base URL.'**
  String get enterRemoteApiBaseUrl;

  /// No description provided for @invalidRemoteApiBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid remote API base URL.'**
  String get invalidRemoteApiBaseUrl;

  /// No description provided for @usernameValidation.
  ///
  /// In en, this message translates to:
  /// **'Use 3–64 lowercase letters, numbers, . _ or -.'**
  String get usernameValidation;

  /// No description provided for @passwordValidation.
  ///
  /// In en, this message translates to:
  /// **'Use 12–72 UTF-8 bytes.'**
  String get passwordValidation;

  /// No description provided for @osc52PolicyName.
  ///
  /// In en, this message translates to:
  /// **'{policy, select, disabled{Deny} profile{Profile} allow{Allow} ask{Ask} other{{policy}}}'**
  String osc52PolicyName(String policy);

  /// No description provided for @osc52PolicyDescription.
  ///
  /// In en, this message translates to:
  /// **'{policy, select, disabled{Block OSC 52 clipboard copy and paste-read requests.} profile{Allow clipboard writes and prompt before paste-read requests.} allow{Allow trusted terminal sessions to use OSC 52 without prompting.} ask{Prompt before each OSC 52 clipboard write or paste-read request.} other{{policy}}}'**
  String osc52PolicyDescription(String policy);

  /// No description provided for @openUrlPolicyName.
  ///
  /// In en, this message translates to:
  /// **'{policy, select, disabled{Deny} ask{Ask every time} other{{policy}}}'**
  String openUrlPolicyName(String policy);

  /// No description provided for @openUrlPolicyDescription.
  ///
  /// In en, this message translates to:
  /// **'{policy, select, disabled{Block every OSC 1337 OpenURL request without showing a dialog.} ask{Require confirmation for each accepted request from the active terminal.} other{{policy}}}'**
  String openUrlPolicyDescription(String policy);

  /// No description provided for @requestAttentionPolicyName.
  ///
  /// In en, this message translates to:
  /// **'{policy, select, disabled{Deny} allow{Allow with limits} other{{policy}}}'**
  String requestAttentionPolicyName(String policy);

  /// No description provided for @requestAttentionPolicyDescription.
  ///
  /// In en, this message translates to:
  /// **'{policy, select, disabled{Block OSC 1337 RequestAttention. Cancellation requests are still honored.} allow{Allow rate-limited Dock attention and a short cursor-local visual effect.} other{{policy}}}'**
  String requestAttentionPolicyDescription(String policy);

  /// No description provided for @osc5522PasteDeliveryFailed.
  ///
  /// In en, this message translates to:
  /// **'OSC 5522 paste event could not be delivered.'**
  String get osc5522PasteDeliveryFailed;

  /// No description provided for @confirmPaste.
  ///
  /// In en, this message translates to:
  /// **'Confirm paste'**
  String get confirmPaste;

  /// No description provided for @pasteCharacterLineCount.
  ///
  /// In en, this message translates to:
  /// **'Paste {characters, plural, =1{1 character} other{{characters} characters}} across {lines, plural, =1{1 line} other{{lines} lines}}?'**
  String pasteCharacterLineCount(int characters, int lines);

  /// No description provided for @clearRecentReplayHistoryQuestion.
  ///
  /// In en, this message translates to:
  /// **'Clear recent replay history?'**
  String get clearRecentReplayHistoryQuestion;

  /// No description provided for @clearRecentReplayHistoryWarning.
  ///
  /// In en, this message translates to:
  /// **'Recent activity frames for this pane will be removed from Replay. This action cannot be undone.'**
  String get clearRecentReplayHistoryWarning;

  /// No description provided for @recordingReplayStarted.
  ///
  /// In en, this message translates to:
  /// **'Recording for Replay started. Keystrokes are redacted; shell command metadata is included when available.'**
  String get recordingReplayStarted;

  /// No description provided for @recordingSavedNamed.
  ///
  /// In en, this message translates to:
  /// **'Recording saved · {name}'**
  String recordingSavedNamed(String name);

  /// No description provided for @reveal.
  ///
  /// In en, this message translates to:
  /// **'Reveal'**
  String get reveal;

  /// No description provided for @couldNotOpenRecording.
  ///
  /// In en, this message translates to:
  /// **'Could not open recording: {error}'**
  String couldNotOpenRecording(String error);

  /// No description provided for @couldNotLoadRecordings.
  ///
  /// In en, this message translates to:
  /// **'Could not load recordings: {error}'**
  String couldNotLoadRecordings(String error);

  /// No description provided for @recordingImported.
  ///
  /// In en, this message translates to:
  /// **'Recording imported'**
  String get recordingImported;

  /// No description provided for @couldNotImportRecording.
  ///
  /// In en, this message translates to:
  /// **'Could not import recording: {error}'**
  String couldNotImportRecording(String error);

  /// No description provided for @renameRecording.
  ///
  /// In en, this message translates to:
  /// **'Rename recording'**
  String get renameRecording;

  /// No description provided for @recordingName.
  ///
  /// In en, this message translates to:
  /// **'Recording name'**
  String get recordingName;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @couldNotRenameRecording.
  ///
  /// In en, this message translates to:
  /// **'Could not rename recording: {error}'**
  String couldNotRenameRecording(String error);

  /// No description provided for @couldNotRevealRecording.
  ///
  /// In en, this message translates to:
  /// **'Could not reveal recording: {error}'**
  String couldNotRevealRecording(String error);

  /// No description provided for @recordingExported.
  ///
  /// In en, this message translates to:
  /// **'Recording exported'**
  String get recordingExported;

  /// No description provided for @couldNotExportRecording.
  ///
  /// In en, this message translates to:
  /// **'Could not export recording: {error}'**
  String couldNotExportRecording(String error);

  /// No description provided for @moveRecordingToTrashQuestion.
  ///
  /// In en, this message translates to:
  /// **'Move recording to Trash?'**
  String get moveRecordingToTrashQuestion;

  /// No description provided for @recordingRemovedFromSaved.
  ///
  /// In en, this message translates to:
  /// **'“{name}” will be removed from Saved Recordings.'**
  String recordingRemovedFromSaved(String name);

  /// No description provided for @recordingMovedToTrash.
  ///
  /// In en, this message translates to:
  /// **'Recording moved to Trash'**
  String get recordingMovedToTrash;

  /// No description provided for @couldNotRemoveRecording.
  ///
  /// In en, this message translates to:
  /// **'Could not remove recording: {error}'**
  String couldNotRemoveRecording(String error);

  /// No description provided for @noTerminalSessionOptionAvailable.
  ///
  /// In en, this message translates to:
  /// **'No terminal session option is available.'**
  String get noTerminalSessionOptionAvailable;

  /// No description provided for @closeTabRequiresActiveSession.
  ///
  /// In en, this message translates to:
  /// **'Close tab requires an active session.'**
  String get closeTabRequiresActiveSession;

  /// No description provided for @closeTabRequiresActiveTab.
  ///
  /// In en, this message translates to:
  /// **'Close tab requires an active tab.'**
  String get closeTabRequiresActiveTab;

  /// No description provided for @duplicateCwdRequiresProfileSession.
  ///
  /// In en, this message translates to:
  /// **'New terminal in current directory requires a default profile and active session.'**
  String get duplicateCwdRequiresProfileSession;

  /// No description provided for @noCurrentDirectoryAvailable.
  ///
  /// In en, this message translates to:
  /// **'No current directory is available.'**
  String get noCurrentDirectoryAvailable;

  /// No description provided for @remoteDirectoryCannotDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Remote-reported current directories cannot be duplicated as local sessions.'**
  String get remoteDirectoryCannotDuplicate;

  /// No description provided for @noDuplicatedSessionCreated.
  ///
  /// In en, this message translates to:
  /// **'No duplicated session was created.'**
  String get noDuplicatedSessionCreated;

  /// No description provided for @noRecentlyClosedTabAvailable.
  ///
  /// In en, this message translates to:
  /// **'No recently closed tab is available.'**
  String get noRecentlyClosedTabAvailable;

  /// No description provided for @noRecentlyClosedPaneForTab.
  ///
  /// In en, this message translates to:
  /// **'No recently closed pane is available for this tab.'**
  String get noRecentlyClosedPaneForTab;

  /// No description provided for @noRecentlyClosedPaneReopened.
  ///
  /// In en, this message translates to:
  /// **'No recently closed pane could be reopened.'**
  String get noRecentlyClosedPaneReopened;

  /// No description provided for @closePaneRequiresActiveSession.
  ///
  /// In en, this message translates to:
  /// **'Close pane requires an active session.'**
  String get closePaneRequiresActiveSession;

  /// No description provided for @splitRightRequiresProfileSession.
  ///
  /// In en, this message translates to:
  /// **'Split right requires a default profile and active session.'**
  String get splitRightRequiresProfileSession;

  /// No description provided for @splitRightUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Split right is unavailable.'**
  String get splitRightUnavailable;

  /// No description provided for @splitDownRequiresProfileSession.
  ///
  /// In en, this message translates to:
  /// **'Split down requires a default profile and active session.'**
  String get splitDownRequiresProfileSession;

  /// No description provided for @splitDownUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Split down is unavailable.'**
  String get splitDownUnavailable;

  /// No description provided for @focusNextPaneRequiresSession.
  ///
  /// In en, this message translates to:
  /// **'Focus next pane requires an active session.'**
  String get focusNextPaneRequiresSession;

  /// No description provided for @noNextPaneAvailable.
  ///
  /// In en, this message translates to:
  /// **'No next pane is available.'**
  String get noNextPaneAvailable;

  /// No description provided for @focusPreviousPaneRequiresSession.
  ///
  /// In en, this message translates to:
  /// **'Focus previous pane requires an active session.'**
  String get focusPreviousPaneRequiresSession;

  /// No description provided for @noPreviousPaneAvailable.
  ///
  /// In en, this message translates to:
  /// **'No previous pane is available.'**
  String get noPreviousPaneAvailable;

  /// No description provided for @resizePaneRequiresSession.
  ///
  /// In en, this message translates to:
  /// **'Resize pane requires an active session.'**
  String get resizePaneRequiresSession;

  /// No description provided for @resizePaneRequiresTwoPanes.
  ///
  /// In en, this message translates to:
  /// **'Resize pane requires at least two panes.'**
  String get resizePaneRequiresTwoPanes;

  /// No description provided for @swapPaneRequiresSession.
  ///
  /// In en, this message translates to:
  /// **'Swap pane requires an active session.'**
  String get swapPaneRequiresSession;

  /// No description provided for @swapPaneRequiresTwoPanes.
  ///
  /// In en, this message translates to:
  /// **'Swap pane requires at least two panes.'**
  String get swapPaneRequiresTwoPanes;

  /// No description provided for @zoomPaneRequiresSession.
  ///
  /// In en, this message translates to:
  /// **'Zoom pane requires an active session.'**
  String get zoomPaneRequiresSession;

  /// No description provided for @zoomPaneRequiresTwoPanes.
  ///
  /// In en, this message translates to:
  /// **'Zoom pane requires at least two panes.'**
  String get zoomPaneRequiresTwoPanes;

  /// No description provided for @copyRequiresSession.
  ///
  /// In en, this message translates to:
  /// **'Copy requires an active session.'**
  String get copyRequiresSession;

  /// No description provided for @copyRequiresSelectionController.
  ///
  /// In en, this message translates to:
  /// **'Copy requires an active selection controller.'**
  String get copyRequiresSelectionController;

  /// No description provided for @copyCommandOutputRequiresSession.
  ///
  /// In en, this message translates to:
  /// **'Copy command output requires an active session.'**
  String get copyCommandOutputRequiresSession;

  /// No description provided for @noCommandOutputAvailable.
  ///
  /// In en, this message translates to:
  /// **'No command output is available to copy.'**
  String get noCommandOutputAvailable;

  /// No description provided for @pasteRequiresSession.
  ///
  /// In en, this message translates to:
  /// **'Paste requires an active session.'**
  String get pasteRequiresSession;

  /// No description provided for @replayRequiresSession.
  ///
  /// In en, this message translates to:
  /// **'Replay recent activity requires an active session.'**
  String get replayRequiresSession;

  /// No description provided for @readOnlyRequiresSession.
  ///
  /// In en, this message translates to:
  /// **'Read-only mode requires an active session.'**
  String get readOnlyRequiresSession;

  /// No description provided for @readOnlyEnabledNotice.
  ///
  /// In en, this message translates to:
  /// **'Read-only mode enabled. Input is blocked for this pane.'**
  String get readOnlyEnabledNotice;

  /// No description provided for @readOnlyDisabledNotice.
  ///
  /// In en, this message translates to:
  /// **'Read-only mode disabled. Input is active for this pane.'**
  String get readOnlyDisabledNotice;

  /// No description provided for @clearBufferRequiresSession.
  ///
  /// In en, this message translates to:
  /// **'Clear buffer requires an active session.'**
  String get clearBufferRequiresSession;

  /// No description provided for @bufferClearedCommandKept.
  ///
  /// In en, this message translates to:
  /// **'Buffer cleared. The current command line was kept.'**
  String get bufferClearedCommandKept;

  /// No description provided for @clearBufferRequiresNative.
  ///
  /// In en, this message translates to:
  /// **'Clear buffer requires native runtime support.'**
  String get clearBufferRequiresNative;

  /// No description provided for @bufferCleared.
  ///
  /// In en, this message translates to:
  /// **'Cleared buffer.'**
  String get bufferCleared;

  /// No description provided for @clearBufferUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Clear buffer is not supported by this runtime.'**
  String get clearBufferUnsupported;

  /// No description provided for @searchRequiresSession.
  ///
  /// In en, this message translates to:
  /// **'Search requires an active session.'**
  String get searchRequiresSession;

  /// No description provided for @previousPromptRequiresSession.
  ///
  /// In en, this message translates to:
  /// **'Previous prompt requires an active session.'**
  String get previousPromptRequiresSession;

  /// No description provided for @nextPromptRequiresSession.
  ///
  /// In en, this message translates to:
  /// **'Next prompt requires an active session.'**
  String get nextPromptRequiresSession;

  /// No description provided for @exportScrollbackRequiresSession.
  ///
  /// In en, this message translates to:
  /// **'Export scrollback requires an active session.'**
  String get exportScrollbackRequiresSession;

  /// No description provided for @noVisibleContentToExport.
  ///
  /// In en, this message translates to:
  /// **'No visible terminal content is available to export.'**
  String get noVisibleContentToExport;

  /// No description provided for @scrollbackExported.
  ///
  /// In en, this message translates to:
  /// **'Scrollback exported'**
  String get scrollbackExported;

  /// No description provided for @exportedTerminalScrollback.
  ///
  /// In en, this message translates to:
  /// **'Exported terminal scrollback.'**
  String get exportedTerminalScrollback;

  /// No description provided for @exportDiagnosticsRequiresSession.
  ///
  /// In en, this message translates to:
  /// **'Export diagnostics requires an active session.'**
  String get exportDiagnosticsRequiresSession;

  /// No description provided for @diagnosticsExportUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics export is unavailable for the active sessions.'**
  String get diagnosticsExportUnavailable;

  /// No description provided for @diagnosticsExported.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics exported'**
  String get diagnosticsExported;

  /// No description provided for @exportedTerminalDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Exported terminal diagnostics.'**
  String get exportedTerminalDiagnostics;

  /// No description provided for @noDefaultProfileAvailable.
  ///
  /// In en, this message translates to:
  /// **'No default profile is available.'**
  String get noDefaultProfileAvailable;

  /// No description provided for @addAnotherPaneForAction.
  ///
  /// In en, this message translates to:
  /// **'Add another pane to use this action.'**
  String get addAnotherPaneForAction;

  /// No description provided for @unavailableReason.
  ///
  /// In en, this message translates to:
  /// **'Unavailable: {reason}'**
  String unavailableReason(String reason);

  /// No description provided for @duplicateCurrentDirectory.
  ///
  /// In en, this message translates to:
  /// **'New terminal in current directory'**
  String get duplicateCurrentDirectory;

  /// No description provided for @growActivePane.
  ///
  /// In en, this message translates to:
  /// **'Grow active pane'**
  String get growActivePane;

  /// No description provided for @swapActivePane.
  ///
  /// In en, this message translates to:
  /// **'Swap active pane'**
  String get swapActivePane;

  /// No description provided for @closeActivePane.
  ///
  /// In en, this message translates to:
  /// **'Close active pane'**
  String get closeActivePane;

  /// No description provided for @movedToNewTab.
  ///
  /// In en, this message translates to:
  /// **'Moved to a new tab'**
  String get movedToNewTab;

  /// No description provided for @terminalPaneCount.
  ///
  /// In en, this message translates to:
  /// **'{count} panes'**
  String terminalPaneCount(int count);

  /// No description provided for @panePosition.
  ///
  /// In en, this message translates to:
  /// **'Pane {index}/{count}'**
  String panePosition(int index, int count);

  /// No description provided for @splitRight.
  ///
  /// In en, this message translates to:
  /// **'Split right'**
  String get splitRight;

  /// No description provided for @splitDown.
  ///
  /// In en, this message translates to:
  /// **'Split down'**
  String get splitDown;

  /// No description provided for @splitRightUnavailableReason.
  ///
  /// In en, this message translates to:
  /// **'Split right unavailable: {reason}'**
  String splitRightUnavailableReason(String reason);

  /// No description provided for @splitDownUnavailableReason.
  ///
  /// In en, this message translates to:
  /// **'Split down unavailable: {reason}'**
  String splitDownUnavailableReason(String reason);

  /// No description provided for @activePane.
  ///
  /// In en, this message translates to:
  /// **'Active pane'**
  String get activePane;

  /// No description provided for @inactivePane.
  ///
  /// In en, this message translates to:
  /// **'Inactive pane'**
  String get inactivePane;

  /// No description provided for @paneContextUntitled.
  ///
  /// In en, this message translates to:
  /// **'Pane: {id} · {state}'**
  String paneContextUntitled(String id, String state);

  /// No description provided for @paneContextTitled.
  ///
  /// In en, this message translates to:
  /// **'Pane: {title} ({id}) · {state}'**
  String paneContextTitled(String title, String id, String state);

  /// No description provided for @openLink.
  ///
  /// In en, this message translates to:
  /// **'Open link'**
  String get openLink;

  /// No description provided for @copyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get copyLink;

  /// No description provided for @copyLinkText.
  ///
  /// In en, this message translates to:
  /// **'Copy link text'**
  String get copyLinkText;

  /// No description provided for @showTarget.
  ///
  /// In en, this message translates to:
  /// **'Show target'**
  String get showTarget;

  /// No description provided for @copiedLinkTarget.
  ///
  /// In en, this message translates to:
  /// **'Copied link target'**
  String get copiedLinkTarget;

  /// No description provided for @copiedLinkText.
  ///
  /// In en, this message translates to:
  /// **'Copied link text'**
  String get copiedLinkText;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'unknown'**
  String get unknown;

  /// No description provided for @blockedLinkScheme.
  ///
  /// In en, this message translates to:
  /// **'Blocked link scheme: {scheme}'**
  String blockedLinkScheme(String scheme);

  /// No description provided for @blockedFileLink.
  ///
  /// In en, this message translates to:
  /// **'Blocked file link'**
  String get blockedFileLink;

  /// No description provided for @couldNotOpenLink.
  ///
  /// In en, this message translates to:
  /// **'Could not open link'**
  String get couldNotOpenLink;

  /// No description provided for @couldNotOpenLinkDetails.
  ///
  /// In en, this message translates to:
  /// **'Could not open link: {error}'**
  String couldNotOpenLinkDetails(String error);

  /// No description provided for @openLocalFileLinkQuestion.
  ///
  /// In en, this message translates to:
  /// **'Open local file link?'**
  String get openLocalFileLinkQuestion;

  /// No description provided for @terminalRequestsLocalFile.
  ///
  /// In en, this message translates to:
  /// **'The terminal is asking to open a local file URL.'**
  String get terminalRequestsLocalFile;

  /// No description provided for @sourceValue.
  ///
  /// In en, this message translates to:
  /// **'Source: {source}'**
  String sourceValue(String source);

  /// No description provided for @linkTextOpensTarget.
  ///
  /// In en, this message translates to:
  /// **'Link text “{text}” opens {target}'**
  String linkTextOpensTarget(String text, String target);

  /// No description provided for @linkTargetValue.
  ///
  /// In en, this message translates to:
  /// **'Link target: {target}'**
  String linkTargetValue(String target);

  /// No description provided for @clickToFocusPane.
  ///
  /// In en, this message translates to:
  /// **'Click to focus this pane.'**
  String get clickToFocusPane;

  /// No description provided for @remoteContextReported.
  ///
  /// In en, this message translates to:
  /// **'Remote context reported by shell integration.'**
  String get remoteContextReported;

  /// No description provided for @hostValue.
  ///
  /// In en, this message translates to:
  /// **'Host: {host}'**
  String hostValue(String host);

  /// No description provided for @userValue.
  ///
  /// In en, this message translates to:
  /// **'User: {user}'**
  String userValue(String user);

  /// No description provided for @localFileActionsDisabledRemote.
  ///
  /// In en, this message translates to:
  /// **'Local file actions stay disabled for remote paths.'**
  String get localFileActionsDisabledRemote;

  /// No description provided for @terminalProgressInPane.
  ///
  /// In en, this message translates to:
  /// **'Terminal progress in this pane.'**
  String get terminalProgressInPane;

  /// No description provided for @osc1337BadgeValue.
  ///
  /// In en, this message translates to:
  /// **'OSC 1337 badge: {badge}'**
  String osc1337BadgeValue(String badge);

  /// No description provided for @alternateScreenActive.
  ///
  /// In en, this message translates to:
  /// **'Alternate screen buffer is active.'**
  String get alternateScreenActive;

  /// No description provided for @mouseReportingActive.
  ///
  /// In en, this message translates to:
  /// **'Mouse reporting is active: {mode}, {encoding}.'**
  String mouseReportingActive(String mode, String encoding);

  /// No description provided for @mimePasteActive.
  ///
  /// In en, this message translates to:
  /// **'OSC 5522 paste events are active and take precedence over bracketed paste.'**
  String get mimePasteActive;

  /// No description provided for @bracketedPasteActive.
  ///
  /// In en, this message translates to:
  /// **'Bracketed paste mode is active.'**
  String get bracketedPasteActive;

  /// No description provided for @focusReportingActive.
  ///
  /// In en, this message translates to:
  /// **'Focus reporting is active. The application receives focus-in and focus-out events.'**
  String get focusReportingActive;

  /// No description provided for @synchronizedOutputActive.
  ///
  /// In en, this message translates to:
  /// **'Synchronized output mode is active. Intermediate updates are held until the application flushes.'**
  String get synchronizedOutputActive;

  /// No description provided for @readOnlyPaneActive.
  ///
  /// In en, this message translates to:
  /// **'Read-only mode is enabled for this pane. Input and paste sends are blocked.'**
  String get readOnlyPaneActive;

  /// No description provided for @terminalRequestedAttention.
  ///
  /// In en, this message translates to:
  /// **'Terminal requested attention'**
  String get terminalRequestedAttention;

  /// No description provided for @dragPaneToSplit.
  ///
  /// In en, this message translates to:
  /// **'Drag {title} to split or move it to the tab bar'**
  String dragPaneToSplit(String title);

  /// No description provided for @dropToTarget.
  ///
  /// In en, this message translates to:
  /// **'Drop to {target}'**
  String dropToTarget(String target);

  /// No description provided for @unzoomPane.
  ///
  /// In en, this message translates to:
  /// **'Unzoom pane'**
  String get unzoomPane;

  /// No description provided for @zoomPane.
  ///
  /// In en, this message translates to:
  /// **'Zoom pane'**
  String get zoomPane;

  /// No description provided for @localFile.
  ///
  /// In en, this message translates to:
  /// **'Local file'**
  String get localFile;

  /// No description provided for @protocolHost.
  ///
  /// In en, this message translates to:
  /// **'{protocol} host: {host}'**
  String protocolHost(String protocol, String host);

  /// No description provided for @openTerminalRequestedUrlQuestion.
  ///
  /// In en, this message translates to:
  /// **'Open terminal-requested URL?'**
  String get openTerminalRequestedUrlQuestion;

  /// No description provided for @terminalRequestedUrlWarning.
  ///
  /// In en, this message translates to:
  /// **'The active terminal requested permission to open this URL. Terminal output can be untrusted.'**
  String get terminalRequestedUrlWarning;

  /// No description provided for @destinationValue.
  ///
  /// In en, this message translates to:
  /// **'Destination: {destination}'**
  String destinationValue(String destination);

  /// No description provided for @osc1337OpenUrlBlocked.
  ///
  /// In en, this message translates to:
  /// **'OSC 1337 Open URL blocked'**
  String get osc1337OpenUrlBlocked;

  /// No description provided for @osc1337OpenUrlSourceInactive.
  ///
  /// In en, this message translates to:
  /// **'OSC 1337 Open URL blocked: source is no longer active'**
  String get osc1337OpenUrlSourceInactive;

  /// No description provided for @allowFutureVariableReportsQuestion.
  ///
  /// In en, this message translates to:
  /// **'Allow future variable reports?'**
  String get allowFutureVariableReportsQuestion;

  /// No description provided for @variableReportDeniedHelp.
  ///
  /// In en, this message translates to:
  /// **'The current request was denied and received an empty response. Choose whether future terminal programs may read this variable.'**
  String get variableReportDeniedHelp;

  /// No description provided for @variable.
  ///
  /// In en, this message translates to:
  /// **'Variable'**
  String get variable;

  /// No description provided for @variableReportPrivacyHelp.
  ///
  /// In en, this message translates to:
  /// **'Ianvs only reports session-owned title, dimensions, shell context, and user.* values. It never reads host environment variables or files for this request.'**
  String get variableReportPrivacyHelp;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not Now'**
  String get notNow;

  /// No description provided for @alwaysAllow.
  ///
  /// In en, this message translates to:
  /// **'Always Allow'**
  String get alwaysAllow;

  /// No description provided for @alwaysDeny.
  ///
  /// In en, this message translates to:
  /// **'Always Deny'**
  String get alwaysDeny;

  /// No description provided for @variableDecisionSourceInactive.
  ///
  /// In en, this message translates to:
  /// **'Variable-reporting decision not saved: source is no longer active'**
  String get variableDecisionSourceInactive;

  /// No description provided for @futureVariableReportsAllowed.
  ///
  /// In en, this message translates to:
  /// **'Future reports of {name} are allowed'**
  String futureVariableReportsAllowed(String name);

  /// No description provided for @futureVariableReportsDenied.
  ///
  /// In en, this message translates to:
  /// **'Future reports of {name} are denied'**
  String futureVariableReportsDenied(String name);

  /// No description provided for @receivedFile.
  ///
  /// In en, this message translates to:
  /// **'Received {name} ({size})'**
  String receivedFile(String name, String size);

  /// No description provided for @allowClipboardCopyQuestion.
  ///
  /// In en, this message translates to:
  /// **'Allow {protocol} clipboard copy?'**
  String allowClipboardCopyQuestion(String protocol);

  /// No description provided for @allowPasteReadQuestion.
  ///
  /// In en, this message translates to:
  /// **'Allow {protocol} paste read?'**
  String allowPasteReadQuestion(String protocol);

  /// No description provided for @allowClipboardWriteQuestion.
  ///
  /// In en, this message translates to:
  /// **'Allow {protocol} clipboard write?'**
  String allowClipboardWriteQuestion(String protocol);

  /// No description provided for @allowClipboardReadQuestion.
  ///
  /// In en, this message translates to:
  /// **'Allow {protocol} clipboard read?'**
  String allowClipboardReadQuestion(String protocol);

  /// No description provided for @alwaysAllowLower.
  ///
  /// In en, this message translates to:
  /// **'Always allow'**
  String get alwaysAllowLower;

  /// No description provided for @session.
  ///
  /// In en, this message translates to:
  /// **'Session'**
  String get session;

  /// No description provided for @mimeTypes.
  ///
  /// In en, this message translates to:
  /// **'MIME types'**
  String get mimeTypes;

  /// No description provided for @application.
  ///
  /// In en, this message translates to:
  /// **'Application'**
  String get application;

  /// No description provided for @size.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get size;

  /// No description provided for @characterCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 character} other{{count} characters}}'**
  String characterCount(int count);

  /// No description provided for @previewUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Preview unavailable'**
  String get previewUnavailable;

  /// No description provided for @clipboardEmpty.
  ///
  /// In en, this message translates to:
  /// **'Clipboard is empty'**
  String get clipboardEmpty;

  /// No description provided for @previewTruncated.
  ///
  /// In en, this message translates to:
  /// **'preview truncated'**
  String get previewTruncated;

  /// No description provided for @terminalRequestsClipboardRead.
  ///
  /// In en, this message translates to:
  /// **'The terminal is requesting clipboard contents and will send them back to the session if allowed.'**
  String get terminalRequestsClipboardRead;

  /// No description provided for @terminalRequestsClipboardWrite.
  ///
  /// In en, this message translates to:
  /// **'The terminal wants to write the following text to your clipboard.'**
  String get terminalRequestsClipboardWrite;

  /// No description provided for @alwaysAllowClipboardHelp.
  ///
  /// In en, this message translates to:
  /// **'“Always allow” permits future OSC 5522 clipboard reads and writes that use this exact application name and password, only for the current terminal session.'**
  String get alwaysAllowClipboardHelp;

  /// No description provided for @trustedSessionsOnly.
  ///
  /// In en, this message translates to:
  /// **'Only allow this for trusted sessions.'**
  String get trustedSessionsOnly;

  /// No description provided for @sessionEnded.
  ///
  /// In en, this message translates to:
  /// **'Session ended'**
  String get sessionEnded;

  /// No description provided for @sessionExitedBody.
  ///
  /// In en, this message translates to:
  /// **'{session} exited{code, select, none{} other{ with code {code}}}.'**
  String sessionExitedBody(String session, String code);

  /// No description provided for @sessionNamed.
  ///
  /// In en, this message translates to:
  /// **'Session {id}'**
  String sessionNamed(String id);

  /// No description provided for @paneNamed.
  ///
  /// In en, this message translates to:
  /// **'pane {number}'**
  String paneNamed(int number);

  /// No description provided for @newTerminalOutputAvailable.
  ///
  /// In en, this message translates to:
  /// **'New terminal output is available.'**
  String get newTerminalOutputAvailable;

  /// No description provided for @osc1337OpenUrlBlockedByPolicy.
  ///
  /// In en, this message translates to:
  /// **'OSC 1337 Open URL blocked by policy'**
  String get osc1337OpenUrlBlockedByPolicy;

  /// No description provided for @couldNotOpenSaveDialog.
  ///
  /// In en, this message translates to:
  /// **'Could not open the save dialog'**
  String get couldNotOpenSaveDialog;

  /// No description provided for @receivedFileDiscarded.
  ///
  /// In en, this message translates to:
  /// **'Received file discarded'**
  String get receivedFileDiscarded;

  /// No description provided for @receivedFileUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Received file is no longer available'**
  String get receivedFileUnavailable;

  /// No description provided for @couldNotSaveFile.
  ///
  /// In en, this message translates to:
  /// **'Could not save {name}'**
  String couldNotSaveFile(String name);

  /// No description provided for @savedFile.
  ///
  /// In en, this message translates to:
  /// **'Saved {name}'**
  String savedFile(String name);

  /// No description provided for @fileDownloadRejected.
  ///
  /// In en, this message translates to:
  /// **'File download rejected: {reason}'**
  String fileDownloadRejected(String reason);

  /// No description provided for @fileUploadRequestBlocked.
  ///
  /// In en, this message translates to:
  /// **'File upload request blocked'**
  String get fileUploadRequestBlocked;

  /// No description provided for @zmodemTransportFailed.
  ///
  /// In en, this message translates to:
  /// **'ZMODEM transport failed in session {session}: {bytes} bytes in {chunks} queued writes were not confirmed. The terminal connection was closed.'**
  String zmodemTransportFailed(String session, int bytes, int chunks);

  /// No description provided for @notificationInSession.
  ///
  /// In en, this message translates to:
  /// **'{title} in {session}'**
  String notificationInSession(String title, String session);

  /// No description provided for @zmodemFilePreserved.
  ///
  /// In en, this message translates to:
  /// **'ZMODEM file preserved'**
  String get zmodemFilePreserved;

  /// No description provided for @zmodemFilePreservedBody.
  ///
  /// In en, this message translates to:
  /// **'ZMODEM publish failed. A complete file was preserved; focus the pane to reveal or dismiss it.'**
  String get zmodemFilePreservedBody;

  /// No description provided for @zmodemReceiveCompleted.
  ///
  /// In en, this message translates to:
  /// **'ZMODEM receive completed'**
  String get zmodemReceiveCompleted;

  /// No description provided for @zmodemSendCompleted.
  ///
  /// In en, this message translates to:
  /// **'ZMODEM send completed'**
  String get zmodemSendCompleted;

  /// No description provided for @zmodemTransferCancelled.
  ///
  /// In en, this message translates to:
  /// **'ZMODEM transfer cancelled'**
  String get zmodemTransferCancelled;

  /// No description provided for @zmodemPreservedUnavailable.
  ///
  /// In en, this message translates to:
  /// **'ZMODEM publish failed; preserved file is unavailable to reveal'**
  String get zmodemPreservedUnavailable;

  /// No description provided for @zmodemTransferFailed.
  ///
  /// In en, this message translates to:
  /// **'ZMODEM transfer failed: {reason}'**
  String zmodemTransferFailed(String reason);

  /// No description provided for @protocolError.
  ///
  /// In en, this message translates to:
  /// **'protocol error'**
  String get protocolError;

  /// No description provided for @zmodemTransferUpdate.
  ///
  /// In en, this message translates to:
  /// **'ZMODEM transfer update'**
  String get zmodemTransferUpdate;

  /// No description provided for @zmodemTransferNeedsAttention.
  ///
  /// In en, this message translates to:
  /// **'ZMODEM transfer needs attention'**
  String get zmodemTransferNeedsAttention;

  /// No description provided for @zmodemStateLost.
  ///
  /// In en, this message translates to:
  /// **'Transfer state was lost after an event gap. Focus the pane to retry cancellation.'**
  String get zmodemStateLost;

  /// No description provided for @remoteSkippedZmodemFile.
  ///
  /// In en, this message translates to:
  /// **'Remote skipped a ZMODEM file; continuing the batch'**
  String get remoteSkippedZmodemFile;

  /// No description provided for @remoteSkippedNamedFile.
  ///
  /// In en, this message translates to:
  /// **'Remote skipped {name}; continuing the batch'**
  String remoteSkippedNamedFile(String name);

  /// No description provided for @zmodemDirectionUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This terminal runtime does not support this ZMODEM direction.'**
  String get zmodemDirectionUnsupported;

  /// No description provided for @zmodemFileSelectionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'ZMODEM file selection is unavailable on this platform.'**
  String get zmodemFileSelectionUnavailable;

  /// No description provided for @retryCancellation.
  ///
  /// In en, this message translates to:
  /// **'Retry cancellation.'**
  String get retryCancellation;

  /// No description provided for @transferWasCancelled.
  ///
  /// In en, this message translates to:
  /// **'The transfer was cancelled.'**
  String get transferWasCancelled;

  /// No description provided for @inactiveTransferWasCancelled.
  ///
  /// In en, this message translates to:
  /// **'The inactive transfer was cancelled.'**
  String get inactiveTransferWasCancelled;

  /// No description provided for @focusPaneRetryCancellation.
  ///
  /// In en, this message translates to:
  /// **'Focus the pane to retry cancellation.'**
  String get focusPaneRetryCancellation;

  /// No description provided for @zmodemRequestCancelled.
  ///
  /// In en, this message translates to:
  /// **'ZMODEM request cancelled'**
  String get zmodemRequestCancelled;

  /// No description provided for @zmodemRequestNeedsAttention.
  ///
  /// In en, this message translates to:
  /// **'ZMODEM request needs attention'**
  String get zmodemRequestNeedsAttention;

  /// No description provided for @couldNotCancelAfterSessionChanged.
  ///
  /// In en, this message translates to:
  /// **'Could not cancel after the session changed. Retry or cancel again.'**
  String get couldNotCancelAfterSessionChanged;

  /// No description provided for @remoteZmodemRequestCancelled.
  ///
  /// In en, this message translates to:
  /// **'A remote {direction, select, send{send} other{receive}} request was cancelled because its pane is inactive.'**
  String remoteZmodemRequestCancelled(String direction);

  /// No description provided for @remoteZmodemRequestCancelFailed.
  ///
  /// In en, this message translates to:
  /// **'A remote {direction, select, send{send} other{receive}} request could not be cancelled. Focus the pane to retry.'**
  String remoteZmodemRequestCancelFailed(String direction);

  /// No description provided for @zmodemPickerAlreadyOpen.
  ///
  /// In en, this message translates to:
  /// **'A previous ZMODEM file picker is still open. Close it, then retry this transfer.'**
  String get zmodemPickerAlreadyOpen;

  /// No description provided for @zmodemDestinationSelectionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'ZMODEM destination selection is unavailable on this platform.'**
  String get zmodemDestinationSelectionUnavailable;

  /// No description provided for @couldNotOpenDestinationPicker.
  ///
  /// In en, this message translates to:
  /// **'Could not open the destination picker. Retry or cancel the transfer.'**
  String get couldNotOpenDestinationPicker;

  /// No description provided for @sessionChangedCancellationFailed.
  ///
  /// In en, this message translates to:
  /// **'The session changed and cancellation failed. Retry cancellation.'**
  String get sessionChangedCancellationFailed;

  /// No description provided for @destinationSelectionCancelled.
  ///
  /// In en, this message translates to:
  /// **'Destination selection cancelled. Retry or cancel the transfer.'**
  String get destinationSelectionCancelled;

  /// No description provided for @couldNotAuthorizeDestination.
  ///
  /// In en, this message translates to:
  /// **'Could not authorize this destination. Retry or cancel the transfer.'**
  String get couldNotAuthorizeDestination;

  /// No description provided for @couldNotOpenFilePicker.
  ///
  /// In en, this message translates to:
  /// **'Could not open the file picker. Retry or cancel the transfer.'**
  String get couldNotOpenFilePicker;

  /// No description provided for @fileSelectionCancelled.
  ///
  /// In en, this message translates to:
  /// **'File selection cancelled. Retry or cancel the transfer.'**
  String get fileSelectionCancelled;

  /// No description provided for @zmodemFileLimit.
  ///
  /// In en, this message translates to:
  /// **'You can send at most 256 files. Select fewer files and retry.'**
  String get zmodemFileLimit;

  /// No description provided for @couldNotAuthorizeFiles.
  ///
  /// In en, this message translates to:
  /// **'Could not authorize these files. Retry or cancel the transfer.'**
  String get couldNotAuthorizeFiles;

  /// No description provided for @zmodemPickerResultIgnored.
  ///
  /// In en, this message translates to:
  /// **'ZMODEM transfer already ended; the picker result was not used.'**
  String get zmodemPickerResultIgnored;

  /// No description provided for @couldNotCancelZmodem.
  ///
  /// In en, this message translates to:
  /// **'Could not cancel the ZMODEM transfer. Retry cancellation.'**
  String get couldNotCancelZmodem;

  /// No description provided for @couldNotRevealExport.
  ///
  /// In en, this message translates to:
  /// **'Could not reveal export on this platform'**
  String get couldNotRevealExport;

  /// No description provided for @couldNotRevealExportDetails.
  ///
  /// In en, this message translates to:
  /// **'Could not reveal export: {error}'**
  String couldNotRevealExportDetails(String error);

  /// No description provided for @zmodemRecoveryUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Preserved ZMODEM file is no longer available'**
  String get zmodemRecoveryUnavailable;

  /// No description provided for @zmodemRecoveryResolveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not resolve the preserved ZMODEM file; try again'**
  String get zmodemRecoveryResolveFailed;

  /// No description provided for @couldNotRevealPreservedZmodem.
  ///
  /// In en, this message translates to:
  /// **'Could not reveal preserved ZMODEM file'**
  String get couldNotRevealPreservedZmodem;

  /// No description provided for @couldNotReleaseZmodemRecovery.
  ///
  /// In en, this message translates to:
  /// **'Could not release the ZMODEM recovery token'**
  String get couldNotReleaseZmodemRecovery;

  /// No description provided for @couldNotDismissZmodemRecovery.
  ///
  /// In en, this message translates to:
  /// **'Could not dismiss the ZMODEM recovery notice'**
  String get couldNotDismissZmodemRecovery;

  /// No description provided for @preservedZmodemFile.
  ///
  /// In en, this message translates to:
  /// **'the preserved ZMODEM file'**
  String get preservedZmodemFile;

  /// No description provided for @permanentlyDiscardFileQuestion.
  ///
  /// In en, this message translates to:
  /// **'Permanently discard file?'**
  String get permanentlyDiscardFileQuestion;

  /// No description provided for @zmodemDiscardWarning.
  ///
  /// In en, this message translates to:
  /// **'{filename} is the only recovery copy retained by Trail. Discarding it permanently deletes the file and cannot be undone.'**
  String zmodemDiscardWarning(String filename);

  /// No description provided for @discardFile.
  ///
  /// In en, this message translates to:
  /// **'Discard file'**
  String get discardFile;

  /// No description provided for @zmodemPreservedSemantics.
  ///
  /// In en, this message translates to:
  /// **'ZMODEM file preserved. {filename} from {source}.'**
  String zmodemPreservedSemantics(String filename, String source);

  /// No description provided for @zmodemPublishFailedPreserved.
  ///
  /// In en, this message translates to:
  /// **'ZMODEM publish failed. Complete file preserved as {filename} from {source}.'**
  String zmodemPublishFailedPreserved(String filename, String source);

  /// No description provided for @permanentlyDeletePreservedZmodem.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete preserved ZMODEM file'**
  String get permanentlyDeletePreservedZmodem;

  /// No description provided for @discardFileEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Discard file…'**
  String get discardFileEllipsis;

  /// No description provided for @zmodemProgress.
  ///
  /// In en, this message translates to:
  /// **'ZMODEM progress'**
  String get zmodemProgress;

  /// No description provided for @indeterminate.
  ///
  /// In en, this message translates to:
  /// **'indeterminate'**
  String get indeterminate;

  /// No description provided for @percentValue.
  ///
  /// In en, this message translates to:
  /// **'{percent} percent'**
  String percentValue(int percent);

  /// No description provided for @cancelling.
  ///
  /// In en, this message translates to:
  /// **'Cancelling…'**
  String get cancelling;

  /// No description provided for @notificationButton.
  ///
  /// In en, this message translates to:
  /// **'Button {number}'**
  String notificationButton(int number);

  /// No description provided for @notificationAction.
  ///
  /// In en, this message translates to:
  /// **'Notification action {number}'**
  String notificationAction(int number);

  /// No description provided for @closeAndReportToTerminal.
  ///
  /// In en, this message translates to:
  /// **'Close and report to the terminal process'**
  String get closeAndReportToTerminal;

  /// No description provided for @removeNotification.
  ///
  /// In en, this message translates to:
  /// **'Remove this notification'**
  String get removeNotification;

  /// Clears notifications from all panes in the tab whose notification menu is open.
  ///
  /// In en, this message translates to:
  /// **'Clear notifications in this tab'**
  String get clearTabNotifications;

  /// No description provided for @profileTabColor.
  ///
  /// In en, this message translates to:
  /// **'Profile tab color'**
  String get profileTabColor;

  /// No description provided for @osc21337StatusIndicator.
  ///
  /// In en, this message translates to:
  /// **'OSC 21337 session status indicator'**
  String get osc21337StatusIndicator;

  /// No description provided for @dataServiceWarning.
  ///
  /// In en, this message translates to:
  /// **'Data service warning.'**
  String get dataServiceWarning;

  /// No description provided for @dismissDataServiceWarning.
  ///
  /// In en, this message translates to:
  /// **'Dismiss data service warning'**
  String get dismissDataServiceWarning;

  /// No description provided for @replaySource.
  ///
  /// In en, this message translates to:
  /// **'Replay source: {source}'**
  String replaySource(String source);

  /// No description provided for @dragResizePanesHorizontally.
  ///
  /// In en, this message translates to:
  /// **'Drag to resize panes horizontally'**
  String get dragResizePanesHorizontally;

  /// No description provided for @dragResizePanesVertically.
  ///
  /// In en, this message translates to:
  /// **'Drag to resize panes vertically'**
  String get dragResizePanesVertically;

  /// No description provided for @terminalKeyboardShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Terminal keyboard shortcuts'**
  String get terminalKeyboardShortcuts;

  /// No description provided for @decreaseTerminalTextSize.
  ///
  /// In en, this message translates to:
  /// **'Decrease terminal text size'**
  String get decreaseTerminalTextSize;

  /// No description provided for @resetTerminalTextSize.
  ///
  /// In en, this message translates to:
  /// **'Reset terminal text size'**
  String get resetTerminalTextSize;

  /// No description provided for @increaseTerminalTextSize.
  ///
  /// In en, this message translates to:
  /// **'Increase terminal text size'**
  String get increaseTerminalTextSize;

  /// No description provided for @insertTerminalKey.
  ///
  /// In en, this message translates to:
  /// **'Insert {key}'**
  String insertTerminalKey(String key);

  /// No description provided for @dismissKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Dismiss keyboard'**
  String get dismissKeyboard;

  /// No description provided for @sshHostKeyPromptInactive.
  ///
  /// In en, this message translates to:
  /// **'The SSH host-key confirmation is no longer active.'**
  String get sshHostKeyPromptInactive;

  /// No description provided for @sshAuthenticationPromptInactive.
  ///
  /// In en, this message translates to:
  /// **'The SSH authentication challenge is no longer active.'**
  String get sshAuthenticationPromptInactive;

  /// No description provided for @dataServiceConfigurationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Data service configuration is unavailable in this build.'**
  String get dataServiceConfigurationUnavailable;

  /// No description provided for @remoteAuthenticationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Remote authentication is unavailable in this build.'**
  String get remoteAuthenticationUnavailable;

  /// No description provided for @localApiMigrationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The active bundled local API is unavailable for migration.'**
  String get localApiMigrationUnavailable;

  /// No description provided for @remoteToLocalMigrationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Remote-to-local migration is unavailable in this build.'**
  String get remoteToLocalMigrationUnavailable;

  /// No description provided for @migrationToRemoteSummary.
  ///
  /// In en, this message translates to:
  /// **'Migrated {resources} local resources: {created} created, {updated} updated, {skipped} already current. Restart the app to use the remote API.'**
  String migrationToRemoteSummary(
    int resources,
    int created,
    int updated,
    int skipped,
  );

  /// No description provided for @migrationToLocalSummary.
  ///
  /// In en, this message translates to:
  /// **'Migrated {resources} remote resources: {created} created, {updated} updated, {skipped} already current. Restart the app to use the bundled local API.'**
  String migrationToLocalSummary(
    int resources,
    int created,
    int updated,
    int skipped,
  );

  /// No description provided for @dataServiceConfigurationSaved.
  ///
  /// In en, this message translates to:
  /// **'Data service configuration saved. Restart the app to apply it.'**
  String get dataServiceConfigurationSaved;

  /// No description provided for @dataServiceConfigurationApplied.
  ///
  /// In en, this message translates to:
  /// **'Sync settings applied. Local data remains available.'**
  String get dataServiceConfigurationApplied;

  /// No description provided for @dataServiceConfigurationSavedSyncUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Sync settings saved, but the connection is unavailable. Local data remains available.'**
  String get dataServiceConfigurationSavedSyncUnavailable;

  /// No description provided for @dataServiceConfigurationSavedCleanupPending.
  ///
  /// In en, this message translates to:
  /// **'Sync settings were saved. Cleanup for the previous remote sign-in will retry the next time the app starts.'**
  String get dataServiceConfigurationSavedCleanupPending;

  /// No description provided for @dataServiceSyncDisabledCleanupPending.
  ///
  /// In en, this message translates to:
  /// **'Sync is off and local data remains available. Remote sign-out cleanup will retry the next time the app starts.'**
  String get dataServiceSyncDisabledCleanupPending;

  /// No description provided for @dataServiceRemoteCleanupPending.
  ///
  /// In en, this message translates to:
  /// **'Remote sign-out cleanup is pending and will retry the next time the app starts.'**
  String get dataServiceRemoteCleanupPending;

  /// No description provided for @unableToSaveDataServiceConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Unable to save the data service configuration: {error}'**
  String unableToSaveDataServiceConfiguration(String error);

  /// No description provided for @deleteProfileQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete profile?'**
  String get deleteProfileQuestion;

  /// No description provided for @deleteProfileWarning.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”? Open terminal tabs will keep their current session settings.'**
  String deleteProfileWarning(String name);

  /// No description provided for @deletedProfile.
  ///
  /// In en, this message translates to:
  /// **'Deleted profile “{name}”.'**
  String deletedProfile(String name);

  /// No description provided for @profileWasNotDeleted.
  ///
  /// In en, this message translates to:
  /// **'Profile was not deleted'**
  String get profileWasNotDeleted;

  /// No description provided for @profileStillStored.
  ///
  /// In en, this message translates to:
  /// **'“{name}” is still stored in {destination}.'**
  String profileStillStored(String name, String destination);

  /// No description provided for @localProfileStorageDestination.
  ///
  /// In en, this message translates to:
  /// **'this device'**
  String get localProfileStorageDestination;

  /// No description provided for @newSshProfile.
  ///
  /// In en, this message translates to:
  /// **'New SSH Profile'**
  String get newSshProfile;

  /// No description provided for @savedProfileTo.
  ///
  /// In en, this message translates to:
  /// **'Saved profile “{name}” to {destination}.'**
  String savedProfileTo(String name, String destination);

  /// No description provided for @profileStorageDestination.
  ///
  /// In en, this message translates to:
  /// **'{deployment, select, remote{Remote service} local{Bundled local service} other{profile storage}}'**
  String profileStorageDestination(String deployment);

  /// No description provided for @profileWasNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Profile was not saved'**
  String get profileWasNotSaved;

  /// No description provided for @profileNotWritten.
  ///
  /// In en, this message translates to:
  /// **'“{name}” was not written to {destination}. It will not appear on your other devices.'**
  String profileNotWritten(String name, String destination);

  /// No description provided for @profileSaveFailureConnectOnceHelp.
  ///
  /// In en, this message translates to:
  /// **'You can cancel and try saving again, or explicitly continue with a one-time connection.'**
  String get profileSaveFailureConnectOnceHelp;

  /// No description provided for @cancelConnection.
  ///
  /// In en, this message translates to:
  /// **'Cancel connection'**
  String get cancelConnection;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @connectOnceWithoutSaving.
  ///
  /// In en, this message translates to:
  /// **'Connect once without saving'**
  String get connectOnceWithoutSaving;

  /// No description provided for @profilesChangedElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Profiles changed on another device while this save was in progress. Reload the profiles and try again.'**
  String get profilesChangedElsewhere;

  /// No description provided for @remoteServiceAuthenticationExpired.
  ///
  /// In en, this message translates to:
  /// **'The Remote service session is no longer authenticated. Open Data service settings, sign in again, and retry the save.'**
  String get remoteServiceAuthenticationExpired;

  /// No description provided for @remoteServiceTimeout.
  ///
  /// In en, this message translates to:
  /// **'The Remote service did not respond in time. Check the network connection and try again.'**
  String get remoteServiceTimeout;

  /// No description provided for @remoteServiceRejectedSave.
  ///
  /// In en, this message translates to:
  /// **'Remote service rejected the save ({status}/{code}): {message}'**
  String remoteServiceRejectedSave(int status, String code, String message);

  /// No description provided for @remoteServiceInvalidResponse.
  ///
  /// In en, this message translates to:
  /// **'The Remote service returned an invalid response: {message}'**
  String remoteServiceInvalidResponse(String message);

  /// No description provided for @persistentSshProfilesRequireService.
  ///
  /// In en, this message translates to:
  /// **'Persistent SSH profiles require a connected bundled local or Remote service. Open Data service settings and connect one first.'**
  String get persistentSshProfilesRequireService;

  /// No description provided for @saveFailed.
  ///
  /// In en, this message translates to:
  /// **'Save failed: {error}'**
  String saveFailed(String error);

  /// No description provided for @sshProfileStored.
  ///
  /// In en, this message translates to:
  /// **'{action, select, saved{Saved} other{Imported}} SSH profile “{name}” to {destination}.'**
  String sshProfileStored(String action, String name, String destination);

  /// No description provided for @dragReplayControls.
  ///
  /// In en, this message translates to:
  /// **'Drag replay controls. Double tap to reset position.'**
  String get dragReplayControls;

  /// No description provided for @localTerminalObjectiveComplete.
  ///
  /// In en, this message translates to:
  /// **'Local terminal objective is complete'**
  String get localTerminalObjectiveComplete;

  /// No description provided for @localTerminalObjectiveBlocked.
  ///
  /// In en, this message translates to:
  /// **'Local terminal objective is blocked'**
  String get localTerminalObjectiveBlocked;

  /// No description provided for @milestones.
  ///
  /// In en, this message translates to:
  /// **'Milestones'**
  String get milestones;

  /// No description provided for @backlog.
  ///
  /// In en, this message translates to:
  /// **'Backlog'**
  String get backlog;

  /// No description provided for @verification.
  ///
  /// In en, this message translates to:
  /// **'Verification'**
  String get verification;

  /// No description provided for @blockedMilestones.
  ///
  /// In en, this message translates to:
  /// **'Blocked milestones'**
  String get blockedMilestones;

  /// No description provided for @missingProductionMilestones.
  ///
  /// In en, this message translates to:
  /// **'Missing production milestones'**
  String get missingProductionMilestones;

  /// No description provided for @blockedRealWiringBacklog.
  ///
  /// In en, this message translates to:
  /// **'Blocked real-wiring backlog'**
  String get blockedRealWiringBacklog;

  /// No description provided for @missingRealWiringBacklog.
  ///
  /// In en, this message translates to:
  /// **'Missing real-wiring backlog'**
  String get missingRealWiringBacklog;

  /// No description provided for @blockedVerificationGates.
  ///
  /// In en, this message translates to:
  /// **'Blocked verification gates'**
  String get blockedVerificationGates;

  /// No description provided for @missingVerificationGates.
  ///
  /// In en, this message translates to:
  /// **'Missing verification gates'**
  String get missingVerificationGates;

  /// No description provided for @completion.
  ///
  /// In en, this message translates to:
  /// **'Completion'**
  String get completion;

  /// No description provided for @unavailableInCurrentContext.
  ///
  /// In en, this message translates to:
  /// **'Unavailable in the current context.'**
  String get unavailableInCurrentContext;

  /// No description provided for @terminalModeAlt.
  ///
  /// In en, this message translates to:
  /// **'ALT'**
  String get terminalModeAlt;

  /// No description provided for @terminalModeMouse.
  ///
  /// In en, this message translates to:
  /// **'MOUSE'**
  String get terminalModeMouse;

  /// No description provided for @terminalModeMimePaste.
  ///
  /// In en, this message translates to:
  /// **'MIME PASTE'**
  String get terminalModeMimePaste;

  /// No description provided for @terminalModePaste.
  ///
  /// In en, this message translates to:
  /// **'PASTE'**
  String get terminalModePaste;

  /// No description provided for @terminalModeFocus.
  ///
  /// In en, this message translates to:
  /// **'FOCUS'**
  String get terminalModeFocus;

  /// No description provided for @terminalModeKeys.
  ///
  /// In en, this message translates to:
  /// **'KEYS'**
  String get terminalModeKeys;

  /// No description provided for @terminalModeSync.
  ///
  /// In en, this message translates to:
  /// **'SYNC'**
  String get terminalModeSync;

  /// No description provided for @terminalModeReadOnly.
  ///
  /// In en, this message translates to:
  /// **'READ ONLY'**
  String get terminalModeReadOnly;

  /// No description provided for @saveImageAs.
  ///
  /// In en, this message translates to:
  /// **'Save Image As…'**
  String get saveImageAs;

  /// No description provided for @copyImage.
  ///
  /// In en, this message translates to:
  /// **'Copy Image'**
  String get copyImage;

  /// No description provided for @openImage.
  ///
  /// In en, this message translates to:
  /// **'Open Image'**
  String get openImage;

  /// No description provided for @inspect.
  ///
  /// In en, this message translates to:
  /// **'Inspect'**
  String get inspect;

  /// No description provided for @imageInformation.
  ///
  /// In en, this message translates to:
  /// **'Image Information'**
  String get imageInformation;

  /// No description provided for @protocol.
  ///
  /// In en, this message translates to:
  /// **'Protocol'**
  String get protocol;

  /// No description provided for @sourceSize.
  ///
  /// In en, this message translates to:
  /// **'Source size'**
  String get sourceSize;

  /// No description provided for @displaySize.
  ///
  /// In en, this message translates to:
  /// **'Display size'**
  String get displaySize;

  /// No description provided for @visibleArea.
  ///
  /// In en, this message translates to:
  /// **'Visible area'**
  String get visibleArea;

  /// No description provided for @cellPosition.
  ///
  /// In en, this message translates to:
  /// **'Cell position'**
  String get cellPosition;

  /// No description provided for @renderId.
  ///
  /// In en, this message translates to:
  /// **'Render ID'**
  String get renderId;

  /// No description provided for @placementId.
  ///
  /// In en, this message translates to:
  /// **'Placement ID'**
  String get placementId;

  /// No description provided for @asset.
  ///
  /// In en, this message translates to:
  /// **'Asset'**
  String get asset;

  /// No description provided for @couldNotOpenImageSaveDialog.
  ///
  /// In en, this message translates to:
  /// **'Could not open the image save dialog'**
  String get couldNotOpenImageSaveDialog;

  /// No description provided for @couldNotSaveImage.
  ///
  /// In en, this message translates to:
  /// **'Could not save image'**
  String get couldNotSaveImage;

  /// No description provided for @savedImage.
  ///
  /// In en, this message translates to:
  /// **'Saved image'**
  String get savedImage;

  /// No description provided for @couldNotCopyImage.
  ///
  /// In en, this message translates to:
  /// **'Could not copy image'**
  String get couldNotCopyImage;

  /// No description provided for @copiedImage.
  ///
  /// In en, this message translates to:
  /// **'Copied image'**
  String get copiedImage;

  /// No description provided for @unfoldTerminalBlock.
  ///
  /// In en, this message translates to:
  /// **'Unfold terminal block'**
  String get unfoldTerminalBlock;

  /// No description provided for @foldTerminalBlock.
  ///
  /// In en, this message translates to:
  /// **'Fold terminal block'**
  String get foldTerminalBlock;

  /// No description provided for @unfoldBlock.
  ///
  /// In en, this message translates to:
  /// **'Unfold block'**
  String get unfoldBlock;

  /// No description provided for @foldBlock.
  ///
  /// In en, this message translates to:
  /// **'Fold block'**
  String get foldBlock;

  /// No description provided for @renderedTerminalDocument.
  ///
  /// In en, this message translates to:
  /// **'Rendered terminal document'**
  String get renderedTerminalDocument;

  /// No description provided for @closeRenderedDocument.
  ///
  /// In en, this message translates to:
  /// **'Close rendered document'**
  String get closeRenderedDocument;

  /// No description provided for @closeTerminalTextDocument.
  ///
  /// In en, this message translates to:
  /// **'Close terminal text document'**
  String get closeTerminalTextDocument;

  /// No description provided for @openTerminalImagePreview.
  ///
  /// In en, this message translates to:
  /// **'Open terminal image preview'**
  String get openTerminalImagePreview;

  /// No description provided for @terminalImagePreview.
  ///
  /// In en, this message translates to:
  /// **'Terminal image preview'**
  String get terminalImagePreview;

  /// No description provided for @closeImagePreview.
  ///
  /// In en, this message translates to:
  /// **'Close image preview'**
  String get closeImagePreview;

  /// No description provided for @current.
  ///
  /// In en, this message translates to:
  /// **'current'**
  String get current;

  /// No description provided for @oscClipboardCopied.
  ///
  /// In en, this message translates to:
  /// **'{protocol} copied {count} characters to the clipboard'**
  String oscClipboardCopied(String protocol, int count);

  /// No description provided for @oscClipboardCopyBlocked.
  ///
  /// In en, this message translates to:
  /// **'{protocol} clipboard copy blocked by policy'**
  String oscClipboardCopyBlocked(String protocol);

  /// No description provided for @oscClipboardCopyInvalid.
  ///
  /// In en, this message translates to:
  /// **'{protocol} clipboard copy ignored: invalid payload'**
  String oscClipboardCopyInvalid(String protocol);

  /// No description provided for @oscPasteReadReplied.
  ///
  /// In en, this message translates to:
  /// **'{protocol} paste read replied with {count} characters'**
  String oscPasteReadReplied(String protocol, int count);

  /// No description provided for @oscPasteReadBlocked.
  ///
  /// In en, this message translates to:
  /// **'{protocol} paste read blocked by policy'**
  String oscPasteReadBlocked(String protocol);

  /// No description provided for @oscPasteReadInvalid.
  ///
  /// In en, this message translates to:
  /// **'{protocol} paste read ignored: invalid payload'**
  String oscPasteReadInvalid(String protocol);

  /// No description provided for @oscMimeWriteSucceeded.
  ///
  /// In en, this message translates to:
  /// **'OSC 5522 wrote {types} MIME types ({bytes} bytes)'**
  String oscMimeWriteSucceeded(int types, int bytes);

  /// No description provided for @oscMimeWriteBlocked.
  ///
  /// In en, this message translates to:
  /// **'OSC 5522 MIME clipboard write blocked by policy'**
  String get oscMimeWriteBlocked;

  /// No description provided for @oscMimeWriteFailed.
  ///
  /// In en, this message translates to:
  /// **'OSC 5522 MIME clipboard write failed'**
  String get oscMimeWriteFailed;

  /// No description provided for @oscMimeReadSucceeded.
  ///
  /// In en, this message translates to:
  /// **'OSC 5522 replied with {types} MIME types ({bytes} bytes)'**
  String oscMimeReadSucceeded(int types, int bytes);

  /// No description provided for @oscMimeReadBlocked.
  ///
  /// In en, this message translates to:
  /// **'OSC 5522 MIME clipboard read blocked by policy'**
  String get oscMimeReadBlocked;

  /// No description provided for @oscMimeReadFailed.
  ///
  /// In en, this message translates to:
  /// **'OSC 5522 MIME clipboard read failed'**
  String get oscMimeReadFailed;

  /// No description provided for @terminalNotification.
  ///
  /// In en, this message translates to:
  /// **'Terminal notification'**
  String get terminalNotification;

  /// No description provided for @notificationOnRemoteInSession.
  ///
  /// In en, this message translates to:
  /// **'{title} on {remote} in {session}'**
  String notificationOnRemoteInSession(
    String title,
    String remote,
    String session,
  );

  /// No description provided for @bell.
  ///
  /// In en, this message translates to:
  /// **'Bell'**
  String get bell;

  /// No description provided for @terminalRequestedAttentionBody.
  ///
  /// In en, this message translates to:
  /// **'The terminal requested attention.'**
  String get terminalRequestedAttentionBody;

  /// No description provided for @commandFinished.
  ///
  /// In en, this message translates to:
  /// **'Command finished'**
  String get commandFinished;

  /// No description provided for @commandFinishedInSession.
  ///
  /// In en, this message translates to:
  /// **'Command finished in {session}'**
  String commandFinishedInSession(String session);

  /// No description provided for @commandFinishedOnRemoteInSession.
  ///
  /// In en, this message translates to:
  /// **'Command finished on {remote} in {session}'**
  String commandFinishedOnRemoteInSession(String remote, String session);

  /// No description provided for @terminalSettingsCouldNotLoad.
  ///
  /// In en, this message translates to:
  /// **'Terminal settings could not be loaded: {error}'**
  String terminalSettingsCouldNotLoad(String error);

  /// No description provided for @backInShell.
  ///
  /// In en, this message translates to:
  /// **'Back in shell'**
  String get backInShell;

  /// No description provided for @newOutput.
  ///
  /// In en, this message translates to:
  /// **'New output'**
  String get newOutput;

  /// No description provided for @clickFocusFirstPaneWithNewOutput.
  ///
  /// In en, this message translates to:
  /// **'Click to focus the first pane with new output.'**
  String get clickFocusFirstPaneWithNewOutput;

  /// No description provided for @newOutputInSplitPane.
  ///
  /// In en, this message translates to:
  /// **'New output in a split pane.'**
  String get newOutputInSplitPane;

  /// No description provided for @newOutputInSplitPanes.
  ///
  /// In en, this message translates to:
  /// **'New output in {count} split panes.'**
  String newOutputInSplitPanes(int count);

  /// No description provided for @hiddenTabsHaveNewOutput.
  ///
  /// In en, this message translates to:
  /// **'Hidden tabs have new output'**
  String get hiddenTabsHaveNewOutput;

  /// No description provided for @newOutputInHiddenTab.
  ///
  /// In en, this message translates to:
  /// **'New output in a hidden tab.'**
  String get newOutputInHiddenTab;

  /// No description provided for @tabSessionDetails.
  ///
  /// In en, this message translates to:
  /// **'Tab: {title} ({id})'**
  String tabSessionDetails(String title, String id);

  /// No description provided for @paneAlreadyFocused.
  ///
  /// In en, this message translates to:
  /// **'Pane already focused.'**
  String get paneAlreadyFocused;

  /// No description provided for @newOutputInHiddenPanes.
  ///
  /// In en, this message translates to:
  /// **'New output in {count} hidden panes.'**
  String newOutputInHiddenPanes(int count);

  /// No description provided for @noActivePaneAvailable.
  ///
  /// In en, this message translates to:
  /// **'No active pane is available.'**
  String get noActivePaneAvailable;

  /// No description provided for @paneTooNarrow.
  ///
  /// In en, this message translates to:
  /// **'Another pane would become narrower than {columns} columns.'**
  String paneTooNarrow(int columns);

  /// No description provided for @paneTooShort.
  ///
  /// In en, this message translates to:
  /// **'Another pane would become shorter than {rows} rows.'**
  String paneTooShort(int rows);

  /// No description provided for @unzoomActivePaneToManage.
  ///
  /// In en, this message translates to:
  /// **'Unzoom the active pane to manage other panes.'**
  String get unzoomActivePaneToManage;

  /// No description provided for @closeNamedTab.
  ///
  /// In en, this message translates to:
  /// **'Close {title} tab'**
  String closeNamedTab(String title);

  /// No description provided for @closeNamed.
  ///
  /// In en, this message translates to:
  /// **'Close {title}'**
  String closeNamed(String title);

  /// No description provided for @osc21337Status.
  ///
  /// In en, this message translates to:
  /// **'OSC 21337 status: {status}'**
  String osc21337Status(String status);

  /// No description provided for @remoteApiBaseUrlWithoutCredentials.
  ///
  /// In en, this message translates to:
  /// **'The remote data API URL must be an http(s) base URL without credentials, query, or fragment.'**
  String get remoteApiBaseUrlWithoutCredentials;

  /// No description provided for @remoteApiRequiresHttps.
  ///
  /// In en, this message translates to:
  /// **'Remote data API authentication requires HTTPS. HTTP is allowed only for a loopback development endpoint.'**
  String get remoteApiRequiresHttps;

  /// No description provided for @shell.
  ///
  /// In en, this message translates to:
  /// **'Shell'**
  String get shell;

  /// No description provided for @fieldIsRequired.
  ///
  /// In en, this message translates to:
  /// **'{field} is required'**
  String fieldIsRequired(String field);

  /// No description provided for @fieldMustBePositiveInteger.
  ///
  /// In en, this message translates to:
  /// **'{field} must be a positive integer'**
  String fieldMustBePositiveInteger(String field);

  /// No description provided for @fieldMustBeAtMost.
  ///
  /// In en, this message translates to:
  /// **'{field} must be {maximum} or less'**
  String fieldMustBeAtMost(String field, int maximum);

  /// No description provided for @fieldMustBeGreaterThanZero.
  ///
  /// In en, this message translates to:
  /// **'{field} must be greater than 0'**
  String fieldMustBeGreaterThanZero(String field);

  /// No description provided for @environmentKeyRequired.
  ///
  /// In en, this message translates to:
  /// **'Key is required'**
  String get environmentKeyRequired;

  /// No description provided for @environmentKeyUnique.
  ///
  /// In en, this message translates to:
  /// **'Key must be unique'**
  String get environmentKeyUnique;

  /// No description provided for @newProfileDefaultName.
  ///
  /// In en, this message translates to:
  /// **'New Profile'**
  String get newProfileDefaultName;

  /// No description provided for @terminalTabSemantics.
  ///
  /// In en, this message translates to:
  /// **'{title} tab'**
  String terminalTabSemantics(String title);

  /// No description provided for @terminalStatus.
  ///
  /// In en, this message translates to:
  /// **'status {status}'**
  String terminalStatus(String status);

  /// No description provided for @terminalStatusFromActivePane.
  ///
  /// In en, this message translates to:
  /// **'status {status} from active pane'**
  String terminalStatusFromActivePane(String status);

  /// No description provided for @statusIndicatorActive.
  ///
  /// In en, this message translates to:
  /// **'status indicator active'**
  String get statusIndicatorActive;

  /// No description provided for @statusIndicatorActiveOnActivePane.
  ///
  /// In en, this message translates to:
  /// **'status indicator active on active pane'**
  String get statusIndicatorActiveOnActivePane;

  /// No description provided for @terminalBadgeFromPane.
  ///
  /// In en, this message translates to:
  /// **'badge {badge} from {state}'**
  String terminalBadgeFromPane(String badge, String state);

  /// No description provided for @badgeSemanticsValue.
  ///
  /// In en, this message translates to:
  /// **'badge {badge}'**
  String badgeSemanticsValue(String badge);

  /// No description provided for @plusOtherPaneBadges.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{plus 1 other pane badge} other{plus {count} other pane badges}}'**
  String plusOtherPaneBadges(int count);

  /// No description provided for @signalFromPane.
  ///
  /// In en, this message translates to:
  /// **' from {state}'**
  String signalFromPane(String state);

  /// No description provided for @terminalSignalSummary.
  ///
  /// In en, this message translates to:
  /// **'{title}: {summary}{scope}'**
  String terminalSignalSummary(String title, String summary, String scope);

  /// No description provided for @plusOtherPaneSignals.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{plus 1 other pane signal} other{plus {count} other pane signals}}'**
  String plusOtherPaneSignals(int count);

  /// No description provided for @newOutputLower.
  ///
  /// In en, this message translates to:
  /// **'new output'**
  String get newOutputLower;

  /// No description provided for @newOutputInSplitPaneLower.
  ///
  /// In en, this message translates to:
  /// **'new output in split pane'**
  String get newOutputInSplitPaneLower;

  /// No description provided for @commandShortcut.
  ///
  /// In en, this message translates to:
  /// **'Command {index}'**
  String commandShortcut(int index);

  /// No description provided for @otherPaneBadges.
  ///
  /// In en, this message translates to:
  /// **'Other pane badges:'**
  String get otherPaneBadges;

  /// No description provided for @terminalBadgeValue.
  ///
  /// In en, this message translates to:
  /// **'Terminal badge: {badge}'**
  String terminalBadgeValue(String badge);

  /// No description provided for @otherPaneBadgeCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 other pane badge} other{{count} other pane badges}}'**
  String otherPaneBadgeCount(int count);

  /// No description provided for @additionalOsc1337Badge.
  ///
  /// In en, this message translates to:
  /// **'Additional OSC 1337 badge: {badge}'**
  String additionalOsc1337Badge(String badge);

  /// No description provided for @additionalOsc1337BadgesSplitTab.
  ///
  /// In en, this message translates to:
  /// **'Additional OSC 1337 badges in this split tab.'**
  String get additionalOsc1337BadgesSplitTab;

  /// No description provided for @clickFocusFirstRemainingBadgePane.
  ///
  /// In en, this message translates to:
  /// **'Click to focus the first remaining badge pane.'**
  String get clickFocusFirstRemainingBadgePane;

  /// No description provided for @firstRemainingBadgePaneFocused.
  ///
  /// In en, this message translates to:
  /// **'First remaining badge pane is already focused.'**
  String get firstRemainingBadgePaneFocused;

  /// No description provided for @terminalBadgesAdditional.
  ///
  /// In en, this message translates to:
  /// **'Terminal badges: {count} additional pane badges in {title}; {action}'**
  String terminalBadgesAdditional(int count, String title, String action);

  /// No description provided for @clickFocusPaneSemantics.
  ///
  /// In en, this message translates to:
  /// **'click to focus this pane'**
  String get clickFocusPaneSemantics;

  /// No description provided for @paneAlreadyFocusedSemantics.
  ///
  /// In en, this message translates to:
  /// **'pane already focused'**
  String get paneAlreadyFocusedSemantics;

  /// No description provided for @clickFocusFirstRemainingBadgePaneSemantics.
  ///
  /// In en, this message translates to:
  /// **'click to focus the first remaining badge pane'**
  String get clickFocusFirstRemainingBadgePaneSemantics;

  /// No description provided for @firstRemainingBadgePaneFocusedSemantics.
  ///
  /// In en, this message translates to:
  /// **'first remaining badge pane is already focused'**
  String get firstRemainingBadgePaneFocusedSemantics;

  /// No description provided for @terminalProgressAbbreviation.
  ///
  /// In en, this message translates to:
  /// **'PROG'**
  String get terminalProgressAbbreviation;

  /// No description provided for @terminalProgress.
  ///
  /// In en, this message translates to:
  /// **'Terminal progress'**
  String get terminalProgress;

  /// No description provided for @terminalNotificationAbbreviation.
  ///
  /// In en, this message translates to:
  /// **'NOTE'**
  String get terminalNotificationAbbreviation;

  /// No description provided for @paneSignalAbbreviation.
  ///
  /// In en, this message translates to:
  /// **'PANE'**
  String get paneSignalAbbreviation;

  /// No description provided for @otherPaneSignals.
  ///
  /// In en, this message translates to:
  /// **'Other pane signals:'**
  String get otherPaneSignals;

  /// No description provided for @signalInSplitPane.
  ///
  /// In en, this message translates to:
  /// **'{signal} in a split pane.'**
  String signalInSplitPane(String signal);

  /// No description provided for @clickInspectRecentNotifications.
  ///
  /// In en, this message translates to:
  /// **'Click to inspect recent notifications.'**
  String get clickInspectRecentNotifications;

  /// No description provided for @clickFocusFirstPaneWithSignal.
  ///
  /// In en, this message translates to:
  /// **'Click to focus the first pane with a signal.'**
  String get clickFocusFirstPaneWithSignal;

  /// No description provided for @clickInspectNotificationActionsSemantics.
  ///
  /// In en, this message translates to:
  /// **'click to inspect notification actions'**
  String get clickInspectNotificationActionsSemantics;

  /// No description provided for @otherPaneSignalCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 other pane signal} other{{count} other pane signals}}'**
  String otherPaneSignalCount(int count);

  /// No description provided for @terminalProgressReportedBy.
  ///
  /// In en, this message translates to:
  /// **'Terminal progress reported by {source}.'**
  String terminalProgressReportedBy(String source);

  /// No description provided for @labelValue.
  ///
  /// In en, this message translates to:
  /// **'Label: {value}'**
  String labelValue(String value);

  /// No description provided for @progressPercentValue.
  ///
  /// In en, this message translates to:
  /// **'Percent: {value}%'**
  String progressPercentValue(int value);

  /// No description provided for @stateValue.
  ///
  /// In en, this message translates to:
  /// **'State: {value}'**
  String stateValue(String value);

  /// No description provided for @idValue.
  ///
  /// In en, this message translates to:
  /// **'ID: {value}'**
  String idValue(String value);

  /// No description provided for @terminalNotificationReportedBy.
  ///
  /// In en, this message translates to:
  /// **'Terminal notification reported by {source}.'**
  String terminalNotificationReportedBy(String source);

  /// No description provided for @titleValue.
  ///
  /// In en, this message translates to:
  /// **'Title: {value}'**
  String titleValue(String value);

  /// No description provided for @messageValue.
  ///
  /// In en, this message translates to:
  /// **'Message: {value}'**
  String messageValue(String value);

  /// No description provided for @remoteHostValue.
  ///
  /// In en, this message translates to:
  /// **'Remote host: {value}'**
  String remoteHostValue(String value);

  /// No description provided for @remoteUserValue.
  ///
  /// In en, this message translates to:
  /// **'Remote user: {value}'**
  String remoteUserValue(String value);

  /// No description provided for @countValue.
  ///
  /// In en, this message translates to:
  /// **'Count: {value}'**
  String countValue(int value);

  /// No description provided for @osc1337BadgeInHiddenTab.
  ///
  /// In en, this message translates to:
  /// **'OSC 1337 badge in a hidden tab.'**
  String get osc1337BadgeInHiddenTab;

  /// No description provided for @osc1337BadgesInHiddenPanes.
  ///
  /// In en, this message translates to:
  /// **'OSC 1337 badges in {count} hidden panes.'**
  String osc1337BadgesInHiddenPanes(int count);

  /// No description provided for @clickFocusFirstBadgePane.
  ///
  /// In en, this message translates to:
  /// **'Click to focus the first badge pane.'**
  String get clickFocusFirstBadgePane;

  /// No description provided for @signalInHiddenTab.
  ///
  /// In en, this message translates to:
  /// **'{signal} in a hidden tab.'**
  String signalInHiddenTab(String signal);

  /// No description provided for @paneSignalsInHiddenPanes.
  ///
  /// In en, this message translates to:
  /// **'Pane signals in {count} hidden panes.'**
  String paneSignalsInHiddenPanes(int count);

  /// No description provided for @showHiddenTabs.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Show 1 hidden tab} other{Show {count} hidden tabs}}'**
  String showHiddenTabs(int count);

  /// No description provided for @hiddenOsc1337BadgePanesTooltip.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Hidden OSC 1337 badge: 1 pane} other{Hidden OSC 1337 badges: {count} panes}}'**
  String hiddenOsc1337BadgePanesTooltip(int count);

  /// No description provided for @hiddenPaneSignalsTooltip.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Hidden pane signal: 1 pane} other{Hidden pane signals: {count} panes}}'**
  String hiddenPaneSignalsTooltip(int count);

  /// No description provided for @hiddenNewOutputTabsTooltip.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Hidden new output: 1 tab} other{Hidden new output: {count} tabs}}'**
  String hiddenNewOutputTabsTooltip(int count);

  /// No description provided for @signalMarkersFocusSources.
  ///
  /// In en, this message translates to:
  /// **'Signal markers can focus their source panes.'**
  String get signalMarkersFocusSources;

  /// No description provided for @hiddenOsc1337BadgePanesSemantics.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hidden OSC 1337 badge pane} other{{count} hidden OSC 1337 badge panes}}'**
  String hiddenOsc1337BadgePanesSemantics(int count);

  /// No description provided for @hiddenPaneSignalsSemantics.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hidden pane signal} other{{count} hidden pane signals}}'**
  String hiddenPaneSignalsSemantics(int count);

  /// No description provided for @hiddenNewOutputTabsSemantics.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hidden tab with new output} other{{count} hidden tabs with new output}}'**
  String hiddenNewOutputTabsSemantics(int count);

  /// No description provided for @developmentMasterKeyStorageDescription.
  ///
  /// In en, this message translates to:
  /// **'The development master key is stored in a local file accessible only to your user account. It does not access Keychain, sync to iCloud, or share storage with the release app.'**
  String get developmentMasterKeyStorageDescription;

  /// No description provided for @syncLocalOnly.
  ///
  /// In en, this message translates to:
  /// **'Saved on this device. API sync is optional.'**
  String get syncLocalOnly;

  /// No description provided for @syncUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Sync is ready.'**
  String get syncUpToDate;

  /// No description provided for @syncInProgress.
  ///
  /// In en, this message translates to:
  /// **'Merging and syncing…'**
  String get syncInProgress;

  /// No description provided for @syncPending.
  ///
  /// In en, this message translates to:
  /// **'Saved locally. Waiting to sync.'**
  String get syncPending;

  /// No description provided for @syncConflicts.
  ///
  /// In en, this message translates to:
  /// **'Both devices changed the same fields. Choose which conflicting values to keep.'**
  String get syncConflicts;

  /// No description provided for @syncUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Sync failed. Local data is preserved.'**
  String get syncUnavailable;

  /// No description provided for @syncAuthenticationRequired.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Sign out and sign in again.'**
  String get syncAuthenticationRequired;

  /// No description provided for @syncLocalFirstDescription.
  ///
  /// In en, this message translates to:
  /// **'Changes save locally first. Independent changes merge automatically; conflicting values never overwrite either side without your choice.'**
  String get syncLocalFirstDescription;

  /// No description provided for @syncKeepLocal.
  ///
  /// In en, this message translates to:
  /// **'Keep local conflicting values'**
  String get syncKeepLocal;

  /// No description provided for @syncUseRemote.
  ///
  /// In en, this message translates to:
  /// **'Use API conflicting values'**
  String get syncUseRemote;

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// No description provided for @replayHubTitle.
  ///
  /// In en, this message translates to:
  /// **'Replay'**
  String get replayHubTitle;

  /// No description provided for @replayHubDescription.
  ///
  /// In en, this message translates to:
  /// **'Review recent screen history, saved recordings, or open a recording file.'**
  String get replayHubDescription;

  /// No description provided for @replayRecentTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent screen history'**
  String get replayRecentTitle;

  /// No description provided for @replayRecentExplanation.
  ///
  /// In en, this message translates to:
  /// **'Review recent output from the current session. This temporary history is cleared when the app exits.'**
  String get replayRecentExplanation;

  /// No description provided for @replayRecentNeedsSession.
  ///
  /// In en, this message translates to:
  /// **'Open a terminal session to review its recent screen history.'**
  String get replayRecentNeedsSession;

  /// No description provided for @replaySavedExplanation.
  ///
  /// In en, this message translates to:
  /// **'Start a recording to keep it on this device. After you stop and save, it stays available when you reopen the app.'**
  String get replaySavedExplanation;

  /// No description provided for @replayOpenFile.
  ///
  /// In en, this message translates to:
  /// **'Open recording file'**
  String get replayOpenFile;

  /// No description provided for @replayLibraryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No saved recordings yet. Start and stop a recording, or open a recording file.'**
  String get replayLibraryEmpty;

  /// No description provided for @replayRecordingUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This recording cannot be read.'**
  String get replayRecordingUnavailable;

  /// No description provided for @configurationNewSessions.
  ///
  /// In en, this message translates to:
  /// **'New sessions'**
  String get configurationNewSessions;

  /// No description provided for @configurationProfileDetails.
  ///
  /// In en, this message translates to:
  /// **'Fonts, colors and startup options are configured in the Profile.'**
  String get configurationProfileDetails;

  /// No description provided for @configurationLanguage.
  ///
  /// In en, this message translates to:
  /// **'Interface language'**
  String get configurationLanguage;

  /// No description provided for @configurationFontMetrics.
  ///
  /// In en, this message translates to:
  /// **'Font size and line height'**
  String get configurationFontMetrics;

  /// No description provided for @configurationNewSessionHint.
  ///
  /// In en, this message translates to:
  /// **'Changes apply to new sessions.'**
  String get configurationNewSessionHint;

  /// No description provided for @mobileConnections.
  ///
  /// In en, this message translates to:
  /// **'Connections'**
  String get mobileConnections;

  /// No description provided for @mobileSessions.
  ///
  /// In en, this message translates to:
  /// **'Active sessions'**
  String get mobileSessions;

  /// No description provided for @mobileSessionActions.
  ///
  /// In en, this message translates to:
  /// **'Session options'**
  String get mobileSessionActions;

  /// No description provided for @mobileManageConnections.
  ///
  /// In en, this message translates to:
  /// **'Manage connections'**
  String get mobileManageConnections;

  /// No description provided for @mobileFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get mobileFiles;

  /// No description provided for @mobileSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get mobileSettings;

  /// No description provided for @mobileKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Keyboard'**
  String get mobileKeyboard;

  /// No description provided for @mobileRecord.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get mobileRecord;

  /// No description provided for @mobileStopRecording.
  ///
  /// In en, this message translates to:
  /// **'Stop recording'**
  String get mobileStopRecording;

  /// No description provided for @mobileReplay.
  ///
  /// In en, this message translates to:
  /// **'Replay'**
  String get mobileReplay;

  /// No description provided for @mobileMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get mobileMore;

  /// No description provided for @mobilePlaybackOptions.
  ///
  /// In en, this message translates to:
  /// **'Playback options'**
  String get mobilePlaybackOptions;

  /// No description provided for @mobileSkipBack.
  ///
  /// In en, this message translates to:
  /// **'Back 10 seconds'**
  String get mobileSkipBack;

  /// No description provided for @mobileSkipForward.
  ///
  /// In en, this message translates to:
  /// **'Forward 10 seconds'**
  String get mobileSkipForward;

  /// No description provided for @mobileSkipIdle.
  ///
  /// In en, this message translates to:
  /// **'Skip idle time'**
  String get mobileSkipIdle;

  /// No description provided for @mobileSkipIdleHelp.
  ///
  /// In en, this message translates to:
  /// **'Shorten pauses between terminal activity.'**
  String get mobileSkipIdleHelp;

  /// No description provided for @mobileReplayDetails.
  ///
  /// In en, this message translates to:
  /// **'Recording details'**
  String get mobileReplayDetails;

  /// No description provided for @mobileFrameNavigation.
  ///
  /// In en, this message translates to:
  /// **'Frame navigation'**
  String get mobileFrameNavigation;

  /// No description provided for @mobilePlaybackSpeed.
  ///
  /// In en, this message translates to:
  /// **'Playback speed'**
  String get mobilePlaybackSpeed;

  /// No description provided for @mobileShowPlaybackControls.
  ///
  /// In en, this message translates to:
  /// **'Show playback controls'**
  String get mobileShowPlaybackControls;

  /// No description provided for @mobileHidePlaybackControls.
  ///
  /// In en, this message translates to:
  /// **'View content only'**
  String get mobileHidePlaybackControls;

  /// No description provided for @mobileResetZoom.
  ///
  /// In en, this message translates to:
  /// **'Reset zoom'**
  String get mobileResetZoom;

  /// No description provided for @mobileReplayZoomHint.
  ///
  /// In en, this message translates to:
  /// **'Pinch to zoom, then drag to explore the recording.'**
  String get mobileReplayZoomHint;

  /// No description provided for @mobileStartLocally.
  ///
  /// In en, this message translates to:
  /// **'Continue without signing in'**
  String get mobileStartLocally;

  /// No description provided for @mobileLocalWelcome.
  ///
  /// In en, this message translates to:
  /// **'Your terminals, with you'**
  String get mobileLocalWelcome;

  /// No description provided for @mobileLocalWelcomeDetail.
  ///
  /// In en, this message translates to:
  /// **'Connect to your SSH servers. Connections and preferences stay on this device. Sync is optional and can be set up later.'**
  String get mobileLocalWelcomeDetail;

  /// No description provided for @mobileSetUpSync.
  ///
  /// In en, this message translates to:
  /// **'Set up sync'**
  String get mobileSetUpSync;

  /// No description provided for @mobileSync.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get mobileSync;

  /// No description provided for @mobileThisDevice.
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get mobileThisDevice;

  /// No description provided for @mobileExternalKeyboard.
  ///
  /// In en, this message translates to:
  /// **'External keyboard'**
  String get mobileExternalKeyboard;

  /// No description provided for @mobileAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced options'**
  String get mobileAdvanced;

  /// No description provided for @mobileRestoreSessions.
  ///
  /// In en, this message translates to:
  /// **'Restore sessions'**
  String get mobileRestoreSessions;

  /// No description provided for @mobileRestoreSessionsHelp.
  ///
  /// In en, this message translates to:
  /// **'Reopen your previous connections when Trail starts.'**
  String get mobileRestoreSessionsHelp;

  /// No description provided for @mobileConnectionHelp.
  ///
  /// In en, this message translates to:
  /// **'Select a server to connect, or add a new connection.'**
  String get mobileConnectionHelp;

  /// No description provided for @mobileFontSize.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get mobileFontSize;

  /// No description provided for @mobileSavedEmpty.
  ///
  /// In en, this message translates to:
  /// **'No recordings yet. Start a recording from a terminal session, or open a recording from Files.'**
  String get mobileSavedEmpty;

  /// No description provided for @mobileBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get mobileBack;

  /// No description provided for @mobileSyncService.
  ///
  /// In en, this message translates to:
  /// **'Sync service'**
  String get mobileSyncService;

  /// No description provided for @mobileSyncDescription.
  ///
  /// In en, this message translates to:
  /// **'Keep your data on this device, or optionally sync with your service.'**
  String get mobileSyncDescription;

  /// No description provided for @mobileCopyHistory.
  ///
  /// In en, this message translates to:
  /// **'Copy terminal history'**
  String get mobileCopyHistory;

  /// No description provided for @mobileHistoryCopied.
  ///
  /// In en, this message translates to:
  /// **'Terminal history copied'**
  String get mobileHistoryCopied;

  /// No description provided for @mobileMoreConnectionSettings.
  ///
  /// In en, this message translates to:
  /// **'More connection settings'**
  String get mobileMoreConnectionSettings;

  /// No description provided for @mobileHostAsName.
  ///
  /// In en, this message translates to:
  /// **'The name defaults to the host address'**
  String get mobileHostAsName;

  /// No description provided for @settingsUnsavedChanges.
  ///
  /// In en, this message translates to:
  /// **'Unsaved changes'**
  String get settingsUnsavedChanges;

  /// No description provided for @settingsNoChanges.
  ///
  /// In en, this message translates to:
  /// **'No changes'**
  String get settingsNoChanges;

  /// No description provided for @shellCapabilities.
  ///
  /// In en, this message translates to:
  /// **'Shell capabilities'**
  String get shellCapabilities;

  /// No description provided for @shellCapabilitiesMenuDescription.
  ///
  /// In en, this message translates to:
  /// **'Inspect activation and evidence for this session.'**
  String get shellCapabilitiesMenuDescription;

  /// No description provided for @shellCapabilitiesSessionClosed.
  ///
  /// In en, this message translates to:
  /// **'Session closed'**
  String get shellCapabilitiesSessionClosed;

  /// No description provided for @shellCapabilitiesCount.
  ///
  /// In en, this message translates to:
  /// **'{active} of {total} capabilities active'**
  String shellCapabilitiesCount(int active, int total);

  /// No description provided for @shellCapabilitiesExplanation.
  ///
  /// In en, this message translates to:
  /// **'Capabilities are confirmed by initialization checks or runtime events. Active means ready to use; command history and prompt positions still require actual data.'**
  String get shellCapabilitiesExplanation;

  /// No description provided for @shellCapabilitiesBuiltIn.
  ///
  /// In en, this message translates to:
  /// **'Built-in hook capabilities'**
  String get shellCapabilitiesBuiltIn;

  /// No description provided for @shellCapabilitiesExtensions.
  ///
  /// In en, this message translates to:
  /// **'Protocol extensions'**
  String get shellCapabilitiesExtensions;

  /// No description provided for @shellCapabilityDirectory.
  ///
  /// In en, this message translates to:
  /// **'Current directory'**
  String get shellCapabilityDirectory;

  /// No description provided for @shellCapabilityDirectoryHelp.
  ///
  /// In en, this message translates to:
  /// **'Recent directories, reopening at the same directory, and directory-based profile rules.'**
  String get shellCapabilityDirectoryHelp;

  /// No description provided for @shellCapabilityPrompt.
  ///
  /// In en, this message translates to:
  /// **'Prompt lifecycle'**
  String get shellCapabilityPrompt;

  /// No description provided for @shellCapabilityPromptHelp.
  ///
  /// In en, this message translates to:
  /// **'Recognizes a new prompt; navigation also needs a valid screen position.'**
  String get shellCapabilityPromptHelp;

  /// No description provided for @shellCapabilityStart.
  ///
  /// In en, this message translates to:
  /// **'Command execution start'**
  String get shellCapabilityStart;

  /// No description provided for @shellCapabilityStartHelp.
  ///
  /// In en, this message translates to:
  /// **'Detects when execution starts, independently of command input.'**
  String get shellCapabilityStartHelp;

  /// No description provided for @shellCapabilityCommand.
  ///
  /// In en, this message translates to:
  /// **'Command text'**
  String get shellCapabilityCommand;

  /// No description provided for @shellCapabilityCommandHelp.
  ///
  /// In en, this message translates to:
  /// **'Recent commands, command context and recording metadata.'**
  String get shellCapabilityCommandHelp;

  /// No description provided for @shellCapabilityFinish.
  ///
  /// In en, this message translates to:
  /// **'Command completion'**
  String get shellCapabilityFinish;

  /// No description provided for @shellCapabilityFinishHelp.
  ///
  /// In en, this message translates to:
  /// **'Detects completion. An exit code is a separate capability.'**
  String get shellCapabilityFinishHelp;

  /// No description provided for @shellCapabilityExitCode.
  ///
  /// In en, this message translates to:
  /// **'Exit code'**
  String get shellCapabilityExitCode;

  /// No description provided for @shellCapabilityExitCodeHelp.
  ///
  /// In en, this message translates to:
  /// **'Reports success or failure of completed commands.'**
  String get shellCapabilityExitCodeHelp;

  /// No description provided for @shellCapabilityShell.
  ///
  /// In en, this message translates to:
  /// **'Shell identity'**
  String get shellCapabilityShell;

  /// No description provided for @shellCapabilityShellHelp.
  ///
  /// In en, this message translates to:
  /// **'Identifies the shell from received metadata, not its configured launch path.'**
  String get shellCapabilityShellHelp;

  /// No description provided for @shellCapabilityHost.
  ///
  /// In en, this message translates to:
  /// **'Hostname'**
  String get shellCapabilityHost;

  /// No description provided for @shellCapabilityHostHelp.
  ///
  /// In en, this message translates to:
  /// **'Host context and hostname-based profile rules.'**
  String get shellCapabilityHostHelp;

  /// No description provided for @shellCapabilityUser.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get shellCapabilityUser;

  /// No description provided for @shellCapabilityUserHelp.
  ///
  /// In en, this message translates to:
  /// **'User context and username-based profile rules.'**
  String get shellCapabilityUserHelp;

  /// No description provided for @shellCapabilityVersion.
  ///
  /// In en, this message translates to:
  /// **'Integration version'**
  String get shellCapabilityVersion;

  /// No description provided for @shellCapabilityVersionHelp.
  ///
  /// In en, this message translates to:
  /// **'Reports integration metadata; a version does not prove other capabilities.'**
  String get shellCapabilityVersionHelp;

  /// No description provided for @shellCapabilityNavigation.
  ///
  /// In en, this message translates to:
  /// **'Prompt navigation'**
  String get shellCapabilityNavigation;

  /// No description provided for @shellCapabilityNavigationHelp.
  ///
  /// In en, this message translates to:
  /// **'Previous/next prompt navigation using retained screen positions.'**
  String get shellCapabilityNavigationHelp;

  /// No description provided for @shellCapabilityOutput.
  ///
  /// In en, this message translates to:
  /// **'Command output ranges'**
  String get shellCapabilityOutput;

  /// No description provided for @shellCapabilityOutputHelp.
  ///
  /// In en, this message translates to:
  /// **'Reports explicit output boundaries. Current output copying uses adjacent prompt positions.'**
  String get shellCapabilityOutputHelp;

  /// No description provided for @shellCapabilityVariables.
  ///
  /// In en, this message translates to:
  /// **'Custom shell variables (optional)'**
  String get shellCapabilityVariables;

  /// No description provided for @shellCapabilityVariablesHelp.
  ///
  /// In en, this message translates to:
  /// **'Lets scripts store session information such as a project name and read it through permitted variable queries. IANVS_ is the name prefix; terminal and AI features work without these variables.'**
  String get shellCapabilityVariablesHelp;

  /// No description provided for @shellCapabilityPending.
  ///
  /// In en, this message translates to:
  /// **'Pending confirmation'**
  String get shellCapabilityPending;

  /// No description provided for @shellCapabilityActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get shellCapabilityActive;

  /// No description provided for @shellCapabilityDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get shellCapabilityDisabled;

  /// No description provided for @shellCapabilityUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get shellCapabilityUnavailable;

  /// No description provided for @shellCapabilityAwaitingEvidence.
  ///
  /// In en, this message translates to:
  /// **'No initialization check or runtime event has confirmed this capability yet.'**
  String get shellCapabilityAwaitingEvidence;

  /// No description provided for @shellCapabilityInitializationChecked.
  ///
  /// In en, this message translates to:
  /// **'Initialization checks passed; ready to use, with no runtime event observed yet.'**
  String get shellCapabilityInitializationChecked;

  /// No description provided for @shellCapabilityInitializationFailed.
  ///
  /// In en, this message translates to:
  /// **'Initialization found that the required hooks were not fully registered.'**
  String get shellCapabilityInitializationFailed;

  /// No description provided for @shellCapabilityObserved.
  ///
  /// In en, this message translates to:
  /// **'Confirmed by a matching event in this session.'**
  String get shellCapabilityObserved;

  /// No description provided for @shellCapabilityDisabledReason.
  ///
  /// In en, this message translates to:
  /// **'Shell integration is disabled for this session.'**
  String get shellCapabilityDisabledReason;

  /// No description provided for @shellCapabilityEmulationReason.
  ///
  /// In en, this message translates to:
  /// **'The selected terminal emulation does not support shell integration.'**
  String get shellCapabilityEmulationReason;

  /// No description provided for @shellCapabilityExitedReason.
  ///
  /// In en, this message translates to:
  /// **'The session has ended. A new session must confirm its capabilities again.'**
  String get shellCapabilityExitedReason;

  /// No description provided for @sshWrapper.
  ///
  /// In en, this message translates to:
  /// **'Wrap local ssh commands'**
  String get sshWrapper;

  /// No description provided for @sshWrapperDescription.
  ///
  /// In en, this message translates to:
  /// **'Enable shell integration when entering SSH from new local sessions.'**
  String get sshWrapperDescription;

  /// No description provided for @sshAutoInject.
  ///
  /// In en, this message translates to:
  /// **'Automatically inject SSH shell hooks'**
  String get sshAutoInject;

  /// No description provided for @sshAutoInjectDescription.
  ///
  /// In en, this message translates to:
  /// **'Check and enable shell capabilities for new SSH connections. Each connection can override this setting.'**
  String get sshAutoInjectDescription;

  /// No description provided for @sshInjectionInherit.
  ///
  /// In en, this message translates to:
  /// **'Use global setting'**
  String get sshInjectionInherit;

  /// No description provided for @sshInjectionOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get sshInjectionOn;

  /// No description provided for @sshInjectionOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get sshInjectionOff;

  /// No description provided for @shellBootstrapStatus.
  ///
  /// In en, this message translates to:
  /// **'Initialization check'**
  String get shellBootstrapStatus;

  /// No description provided for @shellBootstrapChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking shell integration…'**
  String get shellBootstrapChecking;

  /// No description provided for @shellBootstrapReady.
  ///
  /// In en, this message translates to:
  /// **'Shell integration is ready'**
  String get shellBootstrapReady;

  /// No description provided for @shellBootstrapDegraded.
  ///
  /// In en, this message translates to:
  /// **'Basic terminal mode'**
  String get shellBootstrapDegraded;

  /// No description provided for @shellBootstrapChecked.
  ///
  /// In en, this message translates to:
  /// **'Local hook checks completed'**
  String get shellBootstrapChecked;

  /// No description provided for @shellBootstrapInstalled.
  ///
  /// In en, this message translates to:
  /// **'Injected for this session'**
  String get shellBootstrapInstalled;

  /// No description provided for @shellBootstrapReused.
  ///
  /// In en, this message translates to:
  /// **'Reused hooks already loaded in this shell'**
  String get shellBootstrapReused;

  /// No description provided for @shellBootstrapTimeout.
  ///
  /// In en, this message translates to:
  /// **'Check timed out; no further injection will be sent'**
  String get shellBootstrapTimeout;

  /// No description provided for @shellBootstrapUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This shell does not support automatic injection'**
  String get shellBootstrapUnsupported;

  /// No description provided for @shellBootstrapConflict.
  ///
  /// In en, this message translates to:
  /// **'Existing shell hooks could not be safely combined'**
  String get shellBootstrapConflict;

  /// No description provided for @shellBootstrapMissingHelpers.
  ///
  /// In en, this message translates to:
  /// **'Required shell helpers are unavailable'**
  String get shellBootstrapMissingHelpers;

  /// No description provided for @shellCapabilityRegistered.
  ///
  /// In en, this message translates to:
  /// **'Hook registration checked'**
  String get shellCapabilityRegistered;

  /// No description provided for @shellCapabilityNotRegistered.
  ///
  /// In en, this message translates to:
  /// **'Registration was not confirmed'**
  String get shellCapabilityNotRegistered;

  /// No description provided for @shellCapabilityUnchecked.
  ///
  /// In en, this message translates to:
  /// **'No registration check for this capability'**
  String get shellCapabilityUnchecked;

  /// No description provided for @shellConnectionChain.
  ///
  /// In en, this message translates to:
  /// **'Connection chain'**
  String get shellConnectionChain;

  /// No description provided for @shellChainJumpCount.
  ///
  /// In en, this message translates to:
  /// **'{count} SSH hops'**
  String shellChainJumpCount(int count);

  /// No description provided for @shellChainScope.
  ///
  /// In en, this message translates to:
  /// **'Capabilities below apply to the current shell.'**
  String get shellChainScope;

  /// No description provided for @shellChainIntermediate.
  ///
  /// In en, this message translates to:
  /// **'Intermediate shell'**
  String get shellChainIntermediate;

  /// No description provided for @shellConnectionChainHelp.
  ///
  /// In en, this message translates to:
  /// **'Shows detected shell layers and configured jump hosts. Capabilities below belong to the current shell; forwarding hops do not run its hooks.'**
  String get shellConnectionChainHelp;

  /// No description provided for @shellChainLocalClient.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get shellChainLocalClient;

  /// No description provided for @shellChainLocalShell.
  ///
  /// In en, this message translates to:
  /// **'Local shell'**
  String get shellChainLocalShell;

  /// No description provided for @shellChainCurrentShell.
  ///
  /// In en, this message translates to:
  /// **'Current shell'**
  String get shellChainCurrentShell;

  /// No description provided for @shellChainLastShell.
  ///
  /// In en, this message translates to:
  /// **'Last shell · session ended'**
  String get shellChainLastShell;

  /// No description provided for @shellChainParentShell.
  ///
  /// In en, this message translates to:
  /// **'Parent shell'**
  String get shellChainParentShell;

  /// No description provided for @shellChainJump.
  ///
  /// In en, this message translates to:
  /// **'ProxyJump · forwarding only'**
  String get shellChainJump;

  /// No description provided for @shellChainOrigin.
  ///
  /// In en, this message translates to:
  /// **'Connection origin'**
  String get shellChainOrigin;

  /// No description provided for @shellChainProxy.
  ///
  /// In en, this message translates to:
  /// **'Proxy channel'**
  String get shellChainProxy;

  /// No description provided for @shellChainProxyUnknown.
  ///
  /// In en, this message translates to:
  /// **'Route managed by the proxy command'**
  String get shellChainProxyUnknown;

  /// No description provided for @shellChainUnknownHost.
  ///
  /// In en, this message translates to:
  /// **'Unidentified SSH host'**
  String get shellChainUnknownHost;

  /// No description provided for @terminalMoreKeys.
  ///
  /// In en, this message translates to:
  /// **'More terminal keys'**
  String get terminalMoreKeys;

  /// No description provided for @terminalFewerKeys.
  ///
  /// In en, this message translates to:
  /// **'Collapse extra keys'**
  String get terminalFewerKeys;

  /// No description provided for @terminalKeyGroup.
  ///
  /// In en, this message translates to:
  /// **'Choose key group'**
  String get terminalKeyGroup;

  /// No description provided for @terminalKeysEditing.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get terminalKeysEditing;

  /// No description provided for @terminalKeysControl.
  ///
  /// In en, this message translates to:
  /// **'Control'**
  String get terminalKeysControl;

  /// No description provided for @terminalKeysNavigation.
  ///
  /// In en, this message translates to:
  /// **'Navigate'**
  String get terminalKeysNavigation;

  /// No description provided for @terminalKeysSymbols.
  ///
  /// In en, this message translates to:
  /// **'Symbols'**
  String get terminalKeysSymbols;

  /// No description provided for @terminalInterrupt.
  ///
  /// In en, this message translates to:
  /// **'Interrupt'**
  String get terminalInterrupt;

  /// No description provided for @terminalHistorySearch.
  ///
  /// In en, this message translates to:
  /// **'Search command history'**
  String get terminalHistorySearch;

  /// No description provided for @terminalClearScreen.
  ///
  /// In en, this message translates to:
  /// **'Clear screen'**
  String get terminalClearScreen;

  /// No description provided for @terminalLineStart.
  ///
  /// In en, this message translates to:
  /// **'Beginning of line'**
  String get terminalLineStart;

  /// No description provided for @terminalLineEnd.
  ///
  /// In en, this message translates to:
  /// **'End of line'**
  String get terminalLineEnd;

  /// No description provided for @terminalDeleteToStart.
  ///
  /// In en, this message translates to:
  /// **'Delete to beginning of line'**
  String get terminalDeleteToStart;

  /// No description provided for @terminalDeleteToEnd.
  ///
  /// In en, this message translates to:
  /// **'Delete to end of line'**
  String get terminalDeleteToEnd;

  /// No description provided for @terminalDeleteWord.
  ///
  /// In en, this message translates to:
  /// **'Delete previous word'**
  String get terminalDeleteWord;

  /// No description provided for @terminalYank.
  ///
  /// In en, this message translates to:
  /// **'Restore deleted text'**
  String get terminalYank;

  /// No description provided for @terminalEof.
  ///
  /// In en, this message translates to:
  /// **'Delete character / end of input'**
  String get terminalEof;

  /// No description provided for @terminalSuspend.
  ///
  /// In en, this message translates to:
  /// **'Suspend foreground process'**
  String get terminalSuspend;

  /// No description provided for @terminalCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel current operation'**
  String get terminalCancel;

  /// No description provided for @terminalTmuxPrefix.
  ///
  /// In en, this message translates to:
  /// **'tmux prefix'**
  String get terminalTmuxPrefix;

  /// No description provided for @terminalNanoSave.
  ///
  /// In en, this message translates to:
  /// **'nano: write file'**
  String get terminalNanoSave;

  /// No description provided for @terminalNanoExit.
  ///
  /// In en, this message translates to:
  /// **'nano: exit'**
  String get terminalNanoExit;

  /// No description provided for @terminalCursorLeft.
  ///
  /// In en, this message translates to:
  /// **'Move cursor left'**
  String get terminalCursorLeft;

  /// No description provided for @terminalCursorRight.
  ///
  /// In en, this message translates to:
  /// **'Move cursor right'**
  String get terminalCursorRight;

  /// No description provided for @terminalCursorUp.
  ///
  /// In en, this message translates to:
  /// **'Move up / previous command'**
  String get terminalCursorUp;

  /// No description provided for @terminalCursorDown.
  ///
  /// In en, this message translates to:
  /// **'Move down / next command'**
  String get terminalCursorDown;

  /// No description provided for @terminalWordBack.
  ///
  /// In en, this message translates to:
  /// **'Previous word'**
  String get terminalWordBack;

  /// No description provided for @terminalWordForward.
  ///
  /// In en, this message translates to:
  /// **'Next word'**
  String get terminalWordForward;

  /// No description provided for @terminalComplete.
  ///
  /// In en, this message translates to:
  /// **'Complete input'**
  String get terminalComplete;

  /// No description provided for @showSessionSidebar.
  ///
  /// In en, this message translates to:
  /// **'Show session sidebar'**
  String get showSessionSidebar;

  /// No description provided for @switchToTopTabs.
  ///
  /// In en, this message translates to:
  /// **'Switch to top tabs'**
  String get switchToTopTabs;

  /// No description provided for @switchToSidebarTabs.
  ///
  /// In en, this message translates to:
  /// **'Switch to sidebar tabs'**
  String get switchToSidebarTabs;

  /// No description provided for @resizeSessionSidebar.
  ///
  /// In en, this message translates to:
  /// **'Resize session sidebar'**
  String get resizeSessionSidebar;

  /// No description provided for @hideSessionSidebar.
  ///
  /// In en, this message translates to:
  /// **'Hide session sidebar'**
  String get hideSessionSidebar;

  /// No description provided for @sessionGroupDirectory.
  ///
  /// In en, this message translates to:
  /// **'Directory'**
  String get sessionGroupDirectory;

  /// No description provided for @sessionGroupCommand.
  ///
  /// In en, this message translates to:
  /// **'Command'**
  String get sessionGroupCommand;

  /// No description provided for @sessionGroupDirectoryHelp.
  ///
  /// In en, this message translates to:
  /// **'Group sessions by current directory'**
  String get sessionGroupDirectoryHelp;

  /// No description provided for @sessionGroupCommandHelp.
  ///
  /// In en, this message translates to:
  /// **'Group sessions by last executed command'**
  String get sessionGroupCommandHelp;

  /// No description provided for @sessionUnknownDirectory.
  ///
  /// In en, this message translates to:
  /// **'Unknown directory'**
  String get sessionUnknownDirectory;

  /// No description provided for @sessionNoCommand.
  ///
  /// In en, this message translates to:
  /// **'No command yet'**
  String get sessionNoCommand;

  /// No description provided for @sessionSidebarEmpty.
  ///
  /// In en, this message translates to:
  /// **'No sessions'**
  String get sessionSidebarEmpty;

  /// No description provided for @sessionSidebarTitle.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get sessionSidebarTitle;

  /// No description provided for @sessionInteractive.
  ///
  /// In en, this message translates to:
  /// **'Interactive'**
  String get sessionInteractive;

  /// No description provided for @sessionLongRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get sessionLongRunning;

  /// No description provided for @sessionUnknownCommand.
  ///
  /// In en, this message translates to:
  /// **'Unknown command'**
  String get sessionUnknownCommand;

  /// No description provided for @mobileDefaultConnection.
  ///
  /// In en, this message translates to:
  /// **'Default connection'**
  String get mobileDefaultConnection;

  /// No description provided for @mobileNoDefaultConnection.
  ///
  /// In en, this message translates to:
  /// **'No connections available yet.'**
  String get mobileNoDefaultConnection;

  /// No description provided for @mobileCreateConnectionBeforeColors.
  ///
  /// In en, this message translates to:
  /// **'Create a connection on the Connections page before choosing terminal colors.'**
  String get mobileCreateConnectionBeforeColors;

  /// No description provided for @mobileThemeModeDescription.
  ///
  /// In en, this message translates to:
  /// **'{mode, select, system{Match device appearance.} light{Always use light appearance.} dark{Always use dark appearance.} other{{mode}}}'**
  String mobileThemeModeDescription(String mode);

  /// No description provided for @mobileAttentionDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose whether the terminal may show a brief visual alert near the cursor. Requests never activate or focus the app.'**
  String get mobileAttentionDescription;

  /// No description provided for @mobileAttentionPolicyDescription.
  ///
  /// In en, this message translates to:
  /// **'{policy, select, disabled{Block alerts, but still process cancellation requests.} allow{Allow rate-limited visual alerts near the cursor.} other{{policy}}}'**
  String mobileAttentionPolicyDescription(String policy);

  /// No description provided for @mobileLocalSyncHelp.
  ///
  /// In en, this message translates to:
  /// **'Sync is off.'**
  String get mobileLocalSyncHelp;

  /// No description provided for @mobileRemoteSyncHelp.
  ///
  /// In en, this message translates to:
  /// **'Sync changes through your service.'**
  String get mobileRemoteSyncHelp;

  /// No description provided for @noPrivateKeySelected.
  ///
  /// In en, this message translates to:
  /// **'No private key selected'**
  String get noPrivateKeySelected;

  /// No description provided for @savedPrivateKey.
  ///
  /// In en, this message translates to:
  /// **'Saved private key'**
  String get savedPrivateKey;

  /// No description provided for @savedPrivateKeys.
  ///
  /// In en, this message translates to:
  /// **'{count} saved private keys'**
  String savedPrivateKeys(int count);

  /// No description provided for @showSecret.
  ///
  /// In en, this message translates to:
  /// **'Show {label}'**
  String showSecret(String label);

  /// No description provided for @hideSecret.
  ///
  /// In en, this message translates to:
  /// **'Hide {label}'**
  String hideSecret(String label);

  /// No description provided for @mobileOperationFailed.
  ///
  /// In en, this message translates to:
  /// **'The operation could not be completed. View details.'**
  String get mobileOperationFailed;

  /// No description provided for @mobileErrorDetails.
  ///
  /// In en, this message translates to:
  /// **'View details'**
  String get mobileErrorDetails;

  /// No description provided for @mobileSearchConnections.
  ///
  /// In en, this message translates to:
  /// **'Search connections or tags'**
  String get mobileSearchConnections;

  /// No description provided for @mobileSyncSaveNotice.
  ///
  /// In en, this message translates to:
  /// **'Sync settings take effect when saved.'**
  String get mobileSyncSaveNotice;

  /// No description provided for @mobileLocalSyncStatus.
  ///
  /// In en, this message translates to:
  /// **'Data is stored on this device.'**
  String get mobileLocalSyncStatus;

  /// No description provided for @mobileSavedConnection.
  ///
  /// In en, this message translates to:
  /// **'Saved connection “{name}”.'**
  String mobileSavedConnection(String name);

  /// No description provided for @mobileUseConnectionPolicy.
  ///
  /// In en, this message translates to:
  /// **'Use connection settings'**
  String get mobileUseConnectionPolicy;

  /// No description provided for @mobileNoConnections.
  ///
  /// In en, this message translates to:
  /// **'No connections yet'**
  String get mobileNoConnections;

  /// No description provided for @mobileNoMatchingConnections.
  ///
  /// In en, this message translates to:
  /// **'No matching connections'**
  String get mobileNoMatchingConnections;

  /// No description provided for @mobileAutomaticConnection.
  ///
  /// In en, this message translates to:
  /// **'New sessions automatically use “{name}”.'**
  String mobileAutomaticConnection(String name);

  /// No description provided for @mobileCapabilitiesPendingHelp.
  ///
  /// In en, this message translates to:
  /// **'Pending capabilities have no initialization check or observed event evidence yet.'**
  String get mobileCapabilitiesPendingHelp;

  /// No description provided for @mobileExternalKeyboardHelp.
  ///
  /// In en, this message translates to:
  /// **'Use these shortcuts with an external keyboard. Tap a binding to edit it and choose its scope while recording.'**
  String get mobileExternalKeyboardHelp;

  /// No description provided for @sampledRecordingDisclosure.
  ///
  /// In en, this message translates to:
  /// **'Sampled screens and observed commands; brief output or commands without hooks may be missing.'**
  String get sampledRecordingDisclosure;

  /// No description provided for @sampledRecordingInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Recording interrupted'**
  String get sampledRecordingInterrupted;

  /// No description provided for @sampledTimelineFirst.
  ///
  /// In en, this message translates to:
  /// **'First command page'**
  String get sampledTimelineFirst;

  /// No description provided for @sampledTimelinePrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous command page'**
  String get sampledTimelinePrevious;

  /// No description provided for @sampledTimelineNext.
  ///
  /// In en, this message translates to:
  /// **'Next command page'**
  String get sampledTimelineNext;

  /// No description provided for @sampledTimelineEmpty.
  ///
  /// In en, this message translates to:
  /// **'No command events on this page. Screens remain available when shell hooks are missing.'**
  String get sampledTimelineEmpty;

  /// No description provided for @sampledHookUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Command tracking unavailable'**
  String get sampledHookUnavailable;

  /// No description provided for @sampledHookAvailable.
  ///
  /// In en, this message translates to:
  /// **'Command tracking available'**
  String get sampledHookAvailable;

  /// No description provided for @sampledCommandStarted.
  ///
  /// In en, this message translates to:
  /// **'Started'**
  String get sampledCommandStarted;

  /// No description provided for @sampledCommandExit.
  ///
  /// In en, this message translates to:
  /// **'Exit {code}'**
  String sampledCommandExit(int code);

  /// No description provided for @recordingSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search recordings'**
  String get recordingSearchTitle;

  /// No description provided for @recordingSearchCoverage.
  ///
  /// In en, this message translates to:
  /// **'Search saved hook commands and sampled screen text. Active recordings and unsampled output are not included.'**
  String get recordingSearchCoverage;

  /// No description provided for @recordingSearchQuery.
  ///
  /// In en, this message translates to:
  /// **'Command or screen text'**
  String get recordingSearchQuery;

  /// No description provided for @recordingSearchHost.
  ///
  /// In en, this message translates to:
  /// **'Host, including nested SSH'**
  String get recordingSearchHost;

  /// No description provided for @recordingSearchAll.
  ///
  /// In en, this message translates to:
  /// **'Commands and screen text'**
  String get recordingSearchAll;

  /// No description provided for @recordingSearchCommands.
  ///
  /// In en, this message translates to:
  /// **'Commands only'**
  String get recordingSearchCommands;

  /// No description provided for @recordingSearchScreens.
  ///
  /// In en, this message translates to:
  /// **'Screen text only'**
  String get recordingSearchScreens;

  /// No description provided for @recordingSearchDates.
  ///
  /// In en, this message translates to:
  /// **'Recording dates'**
  String get recordingSearchDates;

  /// No description provided for @recordingSearchClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get recordingSearchClearFilters;

  /// No description provided for @recordingSearchProgress.
  ///
  /// In en, this message translates to:
  /// **'Searching recordings: {scanned} of {total}'**
  String recordingSearchProgress(int scanned, int total);

  /// No description provided for @recordingSearchSkipped.
  ///
  /// In en, this message translates to:
  /// **'{count} recordings could not be searched'**
  String recordingSearchSkipped(int count);

  /// No description provided for @recordingSearchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching saved text. Try another phrase or wider filters.'**
  String get recordingSearchEmpty;

  /// No description provided for @recordingSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Enter text or choose a filter. Select a result to open its recorded moment.'**
  String get recordingSearchHint;

  /// No description provided for @recordingSearchUnknownHost.
  ///
  /// In en, this message translates to:
  /// **'Unknown host'**
  String get recordingSearchUnknownHost;

  /// No description provided for @recordingSearchFirstPage.
  ///
  /// In en, this message translates to:
  /// **'First search page'**
  String get recordingSearchFirstPage;

  /// No description provided for @recordingSearchPreviousPage.
  ///
  /// In en, this message translates to:
  /// **'Previous search page'**
  String get recordingSearchPreviousPage;

  /// No description provided for @recordingSearchNextPage.
  ///
  /// In en, this message translates to:
  /// **'Next search page'**
  String get recordingSearchNextPage;

  /// No description provided for @recordingSearchPage.
  ///
  /// In en, this message translates to:
  /// **'Page {page}'**
  String recordingSearchPage(int page);

  /// No description provided for @recordingRetentionTitle.
  ///
  /// In en, this message translates to:
  /// **'Recording retention'**
  String get recordingRetentionTitle;

  /// No description provided for @recordingRetentionExplanation.
  ///
  /// In en, this message translates to:
  /// **'Ordinary recordings are cleaned up by both age and total storage. Kept, active and open recordings are protected. If protected files fill the budget, new recording cannot start.'**
  String get recordingRetentionExplanation;

  /// No description provided for @recordingRetentionUsage.
  ///
  /// In en, this message translates to:
  /// **'Library currently uses {gib} GiB.'**
  String recordingRetentionUsage(String gib);

  /// No description provided for @recordingRetentionDays.
  ///
  /// In en, this message translates to:
  /// **'Retention days'**
  String get recordingRetentionDays;

  /// No description provided for @recordingRetentionCapacity.
  ///
  /// In en, this message translates to:
  /// **'Storage budget (GiB)'**
  String get recordingRetentionCapacity;

  /// No description provided for @recordingRetentionDaysError.
  ///
  /// In en, this message translates to:
  /// **'Enter a whole number from 1 to 36500.'**
  String get recordingRetentionDaysError;

  /// No description provided for @recordingRetentionCapacityError.
  ///
  /// In en, this message translates to:
  /// **'Enter a positive storage limit below 8388608 GiB.'**
  String get recordingRetentionCapacityError;

  /// No description provided for @recordingRetentionApplyWarning.
  ///
  /// In en, this message translates to:
  /// **'Saving applies cleanup immediately. Deleted recordings cannot be recovered. Existing NDJSON files are not managed by this policy.'**
  String get recordingRetentionApplyWarning;

  /// No description provided for @recordingRetentionSave.
  ///
  /// In en, this message translates to:
  /// **'Save and apply'**
  String get recordingRetentionSave;

  /// No description provided for @recordingRetentionApplying.
  ///
  /// In en, this message translates to:
  /// **'Applying…'**
  String get recordingRetentionApplying;

  /// No description provided for @recordingRetentionLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not read settings or storage usage. Review the displayed values before saving to replace the settings. {detail}'**
  String recordingRetentionLoadError(String detail);

  /// No description provided for @recordingRetentionApplyError.
  ///
  /// In en, this message translates to:
  /// **'Could not finish applying cleanup. Settings may already be saved; retry after resolving this problem. {detail}'**
  String recordingRetentionApplyError(String detail);

  /// No description provided for @recordingKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep recording'**
  String get recordingKeep;

  /// No description provided for @recordingUnkeep.
  ///
  /// In en, this message translates to:
  /// **'Allow automatic cleanup'**
  String get recordingUnkeep;

  /// No description provided for @recordingKept.
  ///
  /// In en, this message translates to:
  /// **'Kept'**
  String get recordingKept;

  /// No description provided for @recordingDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete recording?'**
  String get recordingDeleteTitle;

  /// No description provided for @recordingDeleteWarning.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete “{name}”, including its recorded screens, commands and assets? This cannot be undone.'**
  String recordingDeleteWarning(String name);

  /// No description provided for @recordingDeleteInUse.
  ///
  /// In en, this message translates to:
  /// **'Close replay before deleting'**
  String get recordingDeleteInUse;

  /// No description provided for @recordingManageError.
  ///
  /// In en, this message translates to:
  /// **'Could not update the recording: {detail}'**
  String recordingManageError(String detail);

  /// No description provided for @acceptanceDeviceOnlyMasterKeyStorageDescription.
  ///
  /// In en, this message translates to:
  /// **'This acceptance build keeps its master key in this device\'\'s Keychain. It does not sync to iCloud or share the release app\'\'s key. Encrypted data cannot be restored on another device.'**
  String get acceptanceDeviceOnlyMasterKeyStorageDescription;

  /// No description provided for @terminalModeNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal terminal'**
  String get terminalModeNormal;

  /// No description provided for @terminalModeBlocks.
  ///
  /// In en, this message translates to:
  /// **'Block + AI'**
  String get terminalModeBlocks;

  /// Read the current session capability without reconnecting or changing display mode.
  ///
  /// In en, this message translates to:
  /// **'Recheck Command Block support'**
  String get terminalModeRecheck;

  /// Result of a user-requested capability check; this does not switch terminal mode.
  ///
  /// In en, this message translates to:
  /// **'The current node supports Command Blocks.'**
  String get terminalModeSupportAvailable;

  /// No description provided for @preferredTerminalMode.
  ///
  /// In en, this message translates to:
  /// **'Preferred terminal mode'**
  String get preferredTerminalMode;

  /// No description provided for @terminalModePlatformDefault.
  ///
  /// In en, this message translates to:
  /// **'Follow platform default'**
  String get terminalModePlatformDefault;

  /// No description provided for @aiConfigurationLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading saved configuration…'**
  String get aiConfigurationLoading;

  /// No description provided for @aiConfigurationUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Saved configuration could not be read. Terminal features remain available.'**
  String get aiConfigurationUnreadable;

  /// No description provided for @aiConfigurationMissing.
  ///
  /// In en, this message translates to:
  /// **'Not configured. Terminal features work independently.'**
  String get aiConfigurationMissing;

  /// No description provided for @aiConfigurationSaved.
  ///
  /// In en, this message translates to:
  /// **'Configuration saved. Open to edit or test the connection.'**
  String get aiConfigurationSaved;

  /// No description provided for @preferredTerminalModeHelp.
  ///
  /// In en, this message translates to:
  /// **'Applies to new sessions. On mobile, a configured LLM enables the unified Block + AI workspace by default, with one input for commands and AI; choose Normal to turn this default off. Without an LLM, only Normal is available. Desktop defaults to Normal. Blocks also requires shell support; switch back manually after capability is restored.'**
  String get preferredTerminalModeHelp;

  /// No description provided for @blockUnavailableChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking shell support…'**
  String get blockUnavailableChecking;

  /// No description provided for @blockUnavailableShell.
  ///
  /// In en, this message translates to:
  /// **'The current shell does not support Command Blocks.'**
  String get blockUnavailableShell;

  /// No description provided for @blockUnavailableRemote.
  ///
  /// In en, this message translates to:
  /// **'Command Block negotiation is not ready for the current SSH node.'**
  String get blockUnavailableRemote;

  /// No description provided for @blockUnavailableNested.
  ///
  /// In en, this message translates to:
  /// **'The current nested shell does not support Command Blocks.'**
  String get blockUnavailableNested;

  /// No description provided for @blockUnavailableInput.
  ///
  /// In en, this message translates to:
  /// **'The terminal is handling shell input.'**
  String get blockUnavailableInput;

  /// No description provided for @blockUnavailableFullScreen.
  ///
  /// In en, this message translates to:
  /// **'The current application needs the normal terminal.'**
  String get blockUnavailableFullScreen;

  /// No description provided for @blockUnavailableRichOutput.
  ///
  /// In en, this message translates to:
  /// **'This session contains output that needs the normal terminal.'**
  String get blockUnavailableRichOutput;

  /// No description provided for @blockUnavailableUnattributed.
  ///
  /// In en, this message translates to:
  /// **'This session contains output outside command blocks.'**
  String get blockUnavailableUnattributed;

  /// No description provided for @blockUnavailableExited.
  ///
  /// In en, this message translates to:
  /// **'This session has ended.'**
  String get blockUnavailableExited;

  /// No description provided for @blockUnavailableReadOnly.
  ///
  /// In en, this message translates to:
  /// **'This session is read-only.'**
  String get blockUnavailableReadOnly;

  /// No description provided for @blockModeAvailableNotice.
  ///
  /// In en, this message translates to:
  /// **'Command Blocks is available. Right-click this tab to switch.'**
  String get blockModeAvailableNotice;

  /// No description provided for @blockModeRestoredNotice.
  ///
  /// In en, this message translates to:
  /// **'Command Blocks is available again. Right-click this tab to switch back.'**
  String get blockModeRestoredNotice;

  /// No description provided for @normalModeFallbackNotice.
  ///
  /// In en, this message translates to:
  /// **'Switched to Normal terminal. Right-click this tab for modes.'**
  String get normalModeFallbackNotice;

  /// No description provided for @mobileBlocksAvailable.
  ///
  /// In en, this message translates to:
  /// **'Command Blocks is available. Switch in Session actions.'**
  String get mobileBlocksAvailable;

  /// No description provided for @mobileBlocksRestored.
  ///
  /// In en, this message translates to:
  /// **'Command Blocks is available again. Switch back in Session actions.'**
  String get mobileBlocksRestored;

  /// No description provided for @mobileNormalFallback.
  ///
  /// In en, this message translates to:
  /// **'Switched to Normal terminal.'**
  String get mobileNormalFallback;

  /// No description provided for @mobileSessionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get mobileSessionsTitle;

  /// No description provided for @mobileSessionsActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get mobileSessionsActive;

  /// No description provided for @mobileSessionsDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get mobileSessionsDisconnected;

  /// No description provided for @mobileSessionActive.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get mobileSessionActive;

  /// No description provided for @mobileSessionDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get mobileSessionDisconnected;

  /// No description provided for @mobileSessionViewOutput.
  ///
  /// In en, this message translates to:
  /// **'View output'**
  String get mobileSessionViewOutput;

  /// No description provided for @mobileSessionReconnect.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get mobileSessionReconnect;

  /// No description provided for @mobileSessionDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get mobileSessionDisconnect;

  /// No description provided for @mobileSessionRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove record'**
  String get mobileSessionRemove;

  /// No description provided for @mobileSessionsClearDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Clear disconnected'**
  String get mobileSessionsClearDisconnected;

  /// No description provided for @mobileSessionLocalHost.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get mobileSessionLocalHost;

  /// No description provided for @mobileSessionReconnected.
  ///
  /// In en, this message translates to:
  /// **'Reconnected · Previous output'**
  String get mobileSessionReconnected;

  /// No description provided for @mobileSessionOpenCurrent.
  ///
  /// In en, this message translates to:
  /// **'Open current connection'**
  String get mobileSessionOpenCurrent;

  /// No description provided for @mobileSessionReferencedByAi.
  ///
  /// In en, this message translates to:
  /// **'This record is in use by an AI conversation. End its current session before removing it.'**
  String get mobileSessionReferencedByAi;

  /// No description provided for @mobileSessionExitCode.
  ///
  /// In en, this message translates to:
  /// **'Exit code {code}'**
  String mobileSessionExitCode(int code);

  /// No description provided for @mobileSessionDisconnectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Connection ended'**
  String get mobileSessionDisconnectedTitle;

  /// No description provided for @mobileSessionDisconnectedDetail.
  ///
  /// In en, this message translates to:
  /// **'Output is read-only and stays available until you remove this record or quit the app.'**
  String get mobileSessionDisconnectedDetail;

  /// No description provided for @mobileSessionReconnectedDetail.
  ///
  /// In en, this message translates to:
  /// **'You are viewing output from a previous connection. Open the current connection to continue.'**
  String get mobileSessionReconnectedDetail;

  /// No description provided for @mobileSessionsClearPartial.
  ///
  /// In en, this message translates to:
  /// **'Some records are still in use by AI conversations or have unsaved recordings.'**
  String get mobileSessionsClearPartial;

  /// No description provided for @mobileSessionReconnectFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not reconnect. The original output is still available.'**
  String get mobileSessionReconnectFailed;

  /// No description provided for @mobileSessionsNoActive.
  ///
  /// In en, this message translates to:
  /// **'No active connections'**
  String get mobileSessionsNoActive;

  /// No description provided for @blockUnavailableLlm.
  ///
  /// In en, this message translates to:
  /// **'Configure an LLM in settings to use Block + AI on mobile.'**
  String get blockUnavailableLlm;

  /// No description provided for @mobileLlmWelcomeDetail.
  ///
  /// In en, this message translates to:
  /// **'Use Trail as a regular terminal, or configure an LLM to use commands and AI in one Block + AI workspace. With an LLM, new mobile sessions default to this workspace; you can choose Normal in settings. Connection details stay on this device.'**
  String get mobileLlmWelcomeDetail;

  /// No description provided for @mobileConfigureLlm.
  ///
  /// In en, this message translates to:
  /// **'Configure LLM'**
  String get mobileConfigureLlm;

  /// No description provided for @mobileLlmConfigured.
  ///
  /// In en, this message translates to:
  /// **'LLM configured · Edit'**
  String get mobileLlmConfigured;

  /// No description provided for @mobileSkipLlm.
  ///
  /// In en, this message translates to:
  /// **'Skip · Use regular terminal'**
  String get mobileSkipLlm;

  /// No description provided for @shellCapabilityAwaitingEvent.
  ///
  /// In en, this message translates to:
  /// **'Waiting for an event'**
  String get shellCapabilityAwaitingEvent;

  /// No description provided for @shellCapabilityAwaitingEventHelp.
  ///
  /// In en, this message translates to:
  /// **'The current Shell provides this capability. It will be confirmed when valid data arrives.'**
  String get shellCapabilityAwaitingEventHelp;

  /// No description provided for @shellCapabilityNotProvided.
  ///
  /// In en, this message translates to:
  /// **'Not provided'**
  String get shellCapabilityNotProvided;

  /// No description provided for @shellCapabilityNotProvidedHelp.
  ///
  /// In en, this message translates to:
  /// **'The current Shell integration does not provide this capability. Waiting will not enable it; a compatible integration can still supply it.'**
  String get shellCapabilityNotProvidedHelp;

  /// No description provided for @shellCapabilityProviderReady.
  ///
  /// In en, this message translates to:
  /// **'Implementation provided'**
  String get shellCapabilityProviderReady;

  /// No description provided for @profileSwitchRuleExamples.
  ///
  /// In en, this message translates to:
  /// **'One rule per line: host:, user:, or dir: followed by a pattern. Matching ignores case. * matches any characters; these are not regular expressions. A directory without * matches that local directory and its subdirectories; directory rules do not match remote hosts. Use the directory reported by the Shell.\nExamples:\ndir: /tmp/UX_AUDIT\nhost: build-*\nuser: developer'**
  String get profileSwitchRuleExamples;

  /// No description provided for @profileRuleLineError.
  ///
  /// In en, this message translates to:
  /// **'Line {line}: {reason}'**
  String profileRuleLineError(int line, String reason);

  /// No description provided for @profileTriggerPatternRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a regular expression.'**
  String get profileTriggerPatternRequired;

  /// No description provided for @profileTriggerPatternInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid regular expression.'**
  String get profileTriggerPatternInvalid;

  /// No description provided for @profileTriggerTextRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter text after send:.'**
  String get profileTriggerTextRequired;

  /// No description provided for @profileTriggerActionInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use notify or send: text.'**
  String get profileTriggerActionInvalid;

  /// No description provided for @profileSwitchPrefixRequired.
  ///
  /// In en, this message translates to:
  /// **'Add host:, user:, or dir: before the pattern.'**
  String get profileSwitchPrefixRequired;

  /// No description provided for @profileSwitchKindInvalid.
  ///
  /// In en, this message translates to:
  /// **'The rule type must be host, user, or dir.'**
  String get profileSwitchKindInvalid;

  /// No description provided for @profileSwitchPatternRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a matching pattern.'**
  String get profileSwitchPatternRequired;

  /// No description provided for @profileTagLimit.
  ///
  /// In en, this message translates to:
  /// **'Use {count} tags or fewer.'**
  String profileTagLimit(int count);

  /// No description provided for @profileArgumentLimit.
  ///
  /// In en, this message translates to:
  /// **'Use {count} arguments or fewer.'**
  String profileArgumentLimit(int count);

  /// No description provided for @profileFallbackLimit.
  ///
  /// In en, this message translates to:
  /// **'Use {count} fallback fonts or fewer.'**
  String profileFallbackLimit(int count);

  /// No description provided for @profileEnvironmentLimit.
  ///
  /// In en, this message translates to:
  /// **'Use {count} environment variables or fewer.'**
  String profileEnvironmentLimit(int count);

  /// No description provided for @profileTriggerLimit.
  ///
  /// In en, this message translates to:
  /// **'Use {count} triggers or fewer.'**
  String profileTriggerLimit(int count);

  /// No description provided for @profileSwitchLimit.
  ///
  /// In en, this message translates to:
  /// **'Use {count} switching rules or fewer.'**
  String profileSwitchLimit(int count);

  /// No description provided for @profileSpecialColorsHelp.
  ///
  /// In en, this message translates to:
  /// **'Foreground, background, cursor, selection, and tab.'**
  String get profileSpecialColorsHelp;

  /// No description provided for @profileNormalColorsHelp.
  ///
  /// In en, this message translates to:
  /// **'Standard ANSI 0–7 terminal colors.'**
  String get profileNormalColorsHelp;

  /// No description provided for @profileBrightColorsHelp.
  ///
  /// In en, this message translates to:
  /// **'Bright ANSI 8–15 terminal colors.'**
  String get profileBrightColorsHelp;

  /// No description provided for @terminalColorPreviewText.
  ///
  /// In en, this message translates to:
  /// **'Terminal text preview'**
  String get terminalColorPreviewText;

  /// No description provided for @terminalColorPreviewSelection.
  ///
  /// In en, this message translates to:
  /// **'Selected text'**
  String get terminalColorPreviewSelection;

  /// No description provided for @reopenedPanePlacementFallback.
  ///
  /// In en, this message translates to:
  /// **'The original pane position is no longer available. Reopened beside the active pane.'**
  String get reopenedPanePlacementFallback;

  /// No description provided for @sftpDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Downloaded {name}'**
  String sftpDownloaded(String name);

  /// No description provided for @sftpEditingLocally.
  ///
  /// In en, this message translates to:
  /// **'Editing {name} locally. Save to upload changes.'**
  String sftpEditingLocally(String name);

  /// No description provided for @sftpUploaded.
  ///
  /// In en, this message translates to:
  /// **'Changes to {name} uploaded.'**
  String sftpUploaded(String name);

  /// No description provided for @sftpDirectoryReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Cannot open {path}. Check that the directory exists, your account has access, and the SSH connection is available.'**
  String sftpDirectoryReadFailed(String path);

  /// No description provided for @sftpLocationChanged.
  ///
  /// In en, this message translates to:
  /// **'The remote location changed. Close this dialog and try again.'**
  String get sftpLocationChanged;

  /// No description provided for @sftpCreateFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not create {name}. Check for an existing item with that name, directory permissions, and the connection.'**
  String sftpCreateFailed(String name);

  /// No description provided for @sftpValidDirectoryName.
  ///
  /// In en, this message translates to:
  /// **'Enter one valid directory name without slashes or control characters.'**
  String get sftpValidDirectoryName;

  /// No description provided for @layoutRestoreIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Some panes could not be restored. The previous layout is preserved. You can replace it with the current layout to resume saving.'**
  String get layoutRestoreIncomplete;

  /// No description provided for @useCurrentLayout.
  ///
  /// In en, this message translates to:
  /// **'Use current layout'**
  String get useCurrentLayout;

  /// No description provided for @sshNotificationConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'SSH connection failed'**
  String get sshNotificationConnectionFailed;

  /// No description provided for @sshNotificationConnectionInterrupted.
  ///
  /// In en, this message translates to:
  /// **'SSH connection interrupted'**
  String get sshNotificationConnectionInterrupted;

  /// No description provided for @triggerMatchedInSession.
  ///
  /// In en, this message translates to:
  /// **'Trigger matched in {session}'**
  String triggerMatchedInSession(String session);

  /// No description provided for @recordingOpenInvalid.
  ///
  /// In en, this message translates to:
  /// **'This file is not a valid recording. Choose a recording exported by Trail.'**
  String get recordingOpenInvalid;

  /// No description provided for @recordingOpenUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This recording format is not supported. Choose a recording exported by this version of Trail.'**
  String get recordingOpenUnsupported;

  /// No description provided for @recordingOpenUnreadable.
  ///
  /// In en, this message translates to:
  /// **'This file could not be read. Download it to your device and select it again.'**
  String get recordingOpenUnreadable;

  /// No description provided for @recordingOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the recording. Please select the file again.'**
  String get recordingOpenFailed;

  /// No description provided for @sftpCurrentDirectory.
  ///
  /// In en, this message translates to:
  /// **'Current directory'**
  String get sftpCurrentDirectory;

  /// No description provided for @sftpViewFullPath.
  ///
  /// In en, this message translates to:
  /// **'View full path'**
  String get sftpViewFullPath;

  /// No description provided for @signInMethod.
  ///
  /// In en, this message translates to:
  /// **'Sign-in method'**
  String get signInMethod;

  /// No description provided for @passwordSignIn.
  ///
  /// In en, this message translates to:
  /// **'Username and password'**
  String get passwordSignIn;

  /// No description provided for @appleSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Apple'**
  String get appleSignIn;

  /// No description provided for @appleLinkExisting.
  ///
  /// In en, this message translates to:
  /// **'Link Apple to an existing account'**
  String get appleLinkExisting;

  /// No description provided for @appleLinkExistingHelp.
  ///
  /// In en, this message translates to:
  /// **'Verify your existing username and password, then authorize Apple. Your account and synced data stay together.'**
  String get appleLinkExistingHelp;

  /// No description provided for @accountSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Signed in'**
  String get accountSignedIn;

  /// No description provided for @accountUsernameUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Account connected'**
  String get accountUsernameUnavailable;

  /// No description provided for @accountSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get accountSignOut;

  /// No description provided for @accountSignOutHelp.
  ///
  /// In en, this message translates to:
  /// **'Sign out before using another account or sign-in method.'**
  String get accountSignOutHelp;

  /// No description provided for @accountSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Session expired. Sign out before signing in again.'**
  String get accountSessionExpired;

  /// No description provided for @syncNetworkFailure.
  ///
  /// In en, this message translates to:
  /// **'Cannot reach the sync service. Check your connection and retry.'**
  String get syncNetworkFailure;

  /// No description provided for @syncTimeoutFailure.
  ///
  /// In en, this message translates to:
  /// **'The sync request timed out. Please retry.'**
  String get syncTimeoutFailure;

  /// No description provided for @syncTlsFailure.
  ///
  /// In en, this message translates to:
  /// **'The secure connection could not be verified. Check the service address and certificate.'**
  String get syncTlsFailure;

  /// No description provided for @syncKeyMissingFailure.
  ///
  /// In en, this message translates to:
  /// **'The encryption key is unavailable. Check keychain access.'**
  String get syncKeyMissingFailure;

  /// No description provided for @syncKeyMismatchFailure.
  ///
  /// In en, this message translates to:
  /// **'The current key cannot decrypt sync data. Verify that this device uses the same master key as the original device.'**
  String get syncKeyMismatchFailure;

  /// No description provided for @syncInvalidDataFailure.
  ///
  /// In en, this message translates to:
  /// **'Sync data is incompatible or damaged. Check the client and server versions.'**
  String get syncInvalidDataFailure;

  /// No description provided for @syncRejectedFailure.
  ///
  /// In en, this message translates to:
  /// **'The server rejected the sync request.'**
  String get syncRejectedFailure;

  /// No description provided for @syncRevisionFailure.
  ///
  /// In en, this message translates to:
  /// **'Remote data is changing. Please retry shortly.'**
  String get syncRevisionFailure;

  /// No description provided for @syncStorageFailure.
  ///
  /// In en, this message translates to:
  /// **'Cannot read or save local sync data. Check available storage and file permissions.'**
  String get syncStorageFailure;

  /// No description provided for @syncCompleted.
  ///
  /// In en, this message translates to:
  /// **'Sync complete'**
  String get syncCompleted;

  /// No description provided for @syncProfiles.
  ///
  /// In en, this message translates to:
  /// **'Connections'**
  String get syncProfiles;

  /// No description provided for @syncPreferences.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get syncPreferences;

  /// No description provided for @syncTerminalConfig.
  ///
  /// In en, this message translates to:
  /// **'Terminal settings'**
  String get syncTerminalConfig;

  /// No description provided for @syncTerminalRepairRequired.
  ///
  /// In en, this message translates to:
  /// **'Remote terminal settings contain missing or nonstandard fields. Back up and repair the original version, then retry sync.'**
  String get syncTerminalRepairRequired;

  /// No description provided for @syncRepairTerminal.
  ///
  /// In en, this message translates to:
  /// **'Back up and repair terminal settings'**
  String get syncRepairTerminal;

  /// No description provided for @sshPersistentConnection.
  ///
  /// In en, this message translates to:
  /// **'No client timeout'**
  String get sshPersistentConnection;

  /// No description provided for @sshUnlimitedRetries.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get sshUnlimitedRetries;

  /// No description provided for @findSettings.
  ///
  /// In en, this message translates to:
  /// **'Find settings'**
  String get findSettings;

  /// No description provided for @optionalField.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get optionalField;

  /// No description provided for @cursorShapeBlock.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get cursorShapeBlock;

  /// No description provided for @cursorShapeUnderline.
  ///
  /// In en, this message translates to:
  /// **'Underline'**
  String get cursorShapeUnderline;

  /// No description provided for @cursorShapeBar.
  ///
  /// In en, this message translates to:
  /// **'Beam'**
  String get cursorShapeBar;

  /// No description provided for @sshConfigWarningCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 SSH config warning} other{{count} SSH config warnings}}'**
  String sshConfigWarningCount(int count);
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
