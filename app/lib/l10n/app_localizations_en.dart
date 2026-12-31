// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Liao Administrative System';

  @override
  String get appRole => 'Admin Console';

  @override
  String get loading => 'Loading…';

  @override
  String get retry => 'Retry';

  @override
  String get refresh => 'Refresh';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String get save => 'Save';

  @override
  String get edit => 'Edit';

  @override
  String get close => 'Close';

  @override
  String get operationFailed => 'Operation failed. Please try again.';

  @override
  String get networkError =>
      'Network error. Check your connection and try again.';

  @override
  String get sessionExpired =>
      'Your session has expired. Please sign in again.';

  @override
  String get ownerOnly => 'Only the designated user can do this.';

  @override
  String get validationFailed => 'The entered data is invalid.';

  @override
  String get emptyData => 'No data';

  @override
  String get unknown => 'Unknown';

  @override
  String get ownerBadge => 'Designated user';

  @override
  String get loadingFailed => 'Failed to load';

  @override
  String get statusOn => 'On';

  @override
  String get statusOff => 'Off';

  @override
  String get statusAvailable => 'Available';

  @override
  String get statusUnavailable => 'Unavailable';

  @override
  String get loginTitle => 'Sign in with Discord';

  @override
  String get loginSubtitle =>
      'Use your Discord administrator account to continue.';

  @override
  String get loginButton => 'Sign in with Discord';

  @override
  String get loginWaitingTitle => 'Waiting for browser authorization';

  @override
  String get loginWaitingSubtitle =>
      'Sign in to Discord in your browser and approve the request. This window will continue automatically.';

  @override
  String get loginErrorTitle => 'Sign-in failed';

  @override
  String get loginBrowserOpenFailed =>
      'Could not open the browser. Please try again.';

  @override
  String get permissionDeniedTitle => 'Sorry, you do not have permission';

  @override
  String get permissionDeniedSubtitle =>
      'This account is not in the required Discord guild or lacks the required role. This window will close in 3 seconds.';

  @override
  String homeWelcome(String name) {
    return 'Welcome, $name!';
  }

  @override
  String homeTime(String time) {
    return 'Current time: $time';
  }

  @override
  String get serverLabel => 'App Server';

  @override
  String get serverOnline => 'Online';

  @override
  String get serverOffline => 'Offline';

  @override
  String get serverStarting => 'Starting';

  @override
  String get serverStart => 'Start server';

  @override
  String get serverTryStart => 'Try to start';

  @override
  String get serverStop => 'Stop server';

  @override
  String get serverAlreadyOnline => 'The server is already online.';

  @override
  String get serverStarted => 'Server started.';

  @override
  String get serverStopped => 'Server stopped.';

  @override
  String get serverStartFailed => 'Could not start the server.';

  @override
  String get serverStopFailed => 'Could not stop the server.';

  @override
  String get serverStopConfirmTitle => 'Stop the server?';

  @override
  String get serverStopConfirmContent =>
      'The admin console will become unavailable until it is started again.';

  @override
  String get navTranslation => 'Translation';

  @override
  String get navTranslationDesc =>
      'Language-pair switches and translation providers';

  @override
  String get navInterop => 'Interconnect';

  @override
  String get navInteropDesc => 'NapCat, Linux QQ and channel interconnect';

  @override
  String get navOctober => 'Shiyue (October)';

  @override
  String get navOctoberDesc => 'AI administrative service status and switch';

  @override
  String get navSettings => 'Settings';

  @override
  String get navSettingsDesc => 'Language, renewal, about and updates';

  @override
  String get quoteShuffle => 'Another quote';

  @override
  String get translationTitle => 'Translation';

  @override
  String get translationSubtitle =>
      'Control each language pair and the translation provider independently.';

  @override
  String get translationServiceLabel => 'Translation service';

  @override
  String get translationProvider => 'Translation provider';

  @override
  String get providerAuto => 'Auto';

  @override
  String get providerAutoDesc =>
      'Fallback order: Google Dictionary, Google gtx, MyMemory';

  @override
  String get providerGoogleDict => 'Google Dictionary';

  @override
  String get providerGoogleDictDesc => 'clients5 Google dictionary endpoint';

  @override
  String get providerGoogleGtx => 'Google gtx';

  @override
  String get providerGoogleGtxDesc => 'translate.googleapis.com gtx endpoint';

  @override
  String get providerMyMemory => 'MyMemory';

  @override
  String get providerMyMemoryDesc =>
      'Free translation memory with a daily quota';

  @override
  String get providerLlm => 'LLM (DeepSeek)';

  @override
  String get providerLlmDesc =>
      'DeepSeek translation; message text is sent to that provider';

  @override
  String get pairEnZh => 'English · Chinese';

  @override
  String get pairEnJa => 'English · Japanese';

  @override
  String get pairEnKo => 'English · Korean';

  @override
  String get pairZhJa => 'Chinese · Japanese';

  @override
  String get pairZhKo => 'Chinese · Korean';

  @override
  String get pairJaKo => 'Japanese · Korean';

  @override
  String get pairLightAvailable => 'Service';

  @override
  String get pairLightEnabled => 'Enabled';

  @override
  String get pairUpdated => 'Translation switch updated.';

  @override
  String get providerUpdated => 'Translation provider updated.';

  @override
  String get interopTitle => 'Interconnect';

  @override
  String get interopSubtitle =>
      'Service status, QQ login and channel interconnect switches.';

  @override
  String get napcatLabel => 'NapCat service';

  @override
  String get napcatRunning => 'Running';

  @override
  String get napcatStopped => 'Not running';

  @override
  String get napcatStart => 'Try to start NapCat';

  @override
  String get napcatAlreadyRunning => 'NapCat is already running.';

  @override
  String get napcatStarted => 'NapCat started.';

  @override
  String get napcatStartFailed => 'Could not start NapCat.';

  @override
  String get linuxQqLabel => 'Linux QQ';

  @override
  String get qqOnline => 'Online';

  @override
  String get qqOffline => 'Offline';

  @override
  String get qqLoginTry => 'Try Linux QQ login';

  @override
  String get qqQrOpen => 'Open QQ QR login page';

  @override
  String get qqLoginSuccess => 'Linux QQ logged in.';

  @override
  String get qqLoginFailed =>
      'Linux QQ login attempt failed. You can open the QR login page.';

  @override
  String get qqLoginAlreadyOnline => 'Linux QQ is already online.';

  @override
  String get qrOpening => 'Opening the QR login page…';

  @override
  String get qrCreateFailed => 'Could not create the QR login link.';

  @override
  String get qqDiscordLabel => 'QQ-Discord interconnect';

  @override
  String get qqDiscordDesc =>
      'Bidirectional relay between the QQ group and Discord channels';

  @override
  String get discordInterconnectLabel => 'Discord channel interconnect';

  @override
  String get discordInterconnectDesc =>
      'Relay messages between the Discord language channels';

  @override
  String get interopUpdated => 'Interconnect switch updated.';

  @override
  String get qqStatusUnknown => 'Unknown';

  @override
  String get octoberTitle => 'Shiyue (October)';

  @override
  String get octoberSubtitle => 'AI administrative service status and switch.';

  @override
  String get octoberAvailable => 'Available';

  @override
  String get octoberUnavailable => 'Unavailable';

  @override
  String get octoberCitizen => 'Reply service';

  @override
  String get octoberDailyTimer => 'Daily pipeline';

  @override
  String get octoberToggleOn => 'Enable Shiyue';

  @override
  String get octoberToggleOff => 'Pause Shiyue';

  @override
  String get octoberOwnerHint =>
      'Only the designated user can change October switches and watch lists.';

  @override
  String get octoberUpdatedOn => 'Shiyue enabled.';

  @override
  String get octoberUpdatedOff => 'Shiyue paused.';

  @override
  String get octoberToggleFailed => 'Could not change Shiyue\'s state.';

  @override
  String get active => 'Active';

  @override
  String get inactive => 'Inactive';

  @override
  String get enabled => 'Enabled';

  @override
  String get disabled => 'Disabled';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSubtitle => 'Language, server renewal and about.';

  @override
  String get languageSection => 'Interface language';

  @override
  String get languageSystem => 'Follow system';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageChinese => '中文';

  @override
  String get languageJapanese => '日本語';

  @override
  String get languageKorean => '한국어';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get languageRussian => 'Русский';

  @override
  String get renewalSection => 'Server renewal';

  @override
  String get renewalExpiry => 'Expiry date';

  @override
  String get renewalAmountCny => 'Renewal amount (CNY)';

  @override
  String get renewalAmountUsd => 'Renewal amount (USD)';

  @override
  String get renewalPaid => 'Renewal status';

  @override
  String get renewalNotSet => 'Not set';

  @override
  String get renewalPaidYes => 'Paid';

  @override
  String get renewalPaidNo => 'Unpaid';

  @override
  String renewalRemaining(int days) {
    return '$days days left';
  }

  @override
  String renewalExpired(int days) {
    return 'Expired $days days ago';
  }

  @override
  String get renewalDueToday => 'Due today';

  @override
  String get renewalOwnerHint =>
      'Only the designated user can edit the renewal information.';

  @override
  String get renewalEditTitle => 'Edit renewal information';

  @override
  String get renewalUpdated => 'Renewal information saved.';

  @override
  String get renewalCnyHint => 'Amount in CNY';

  @override
  String get renewalUsdHint => 'Amount in USD';

  @override
  String get renewalDateLabel => 'Expiry date';

  @override
  String get renewalClearDate => 'Clear date';

  @override
  String get renewalPaidUnset => 'Not set';

  @override
  String get pickDate => 'Pick a date';

  @override
  String get aboutSection => 'About';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get checkUpdate => 'Check for updates';

  @override
  String get updateChecking => 'Checking for updates…';

  @override
  String get updateLatest => 'You are on the latest version.';

  @override
  String updateAvailableTitle(String version) {
    return 'New version $version';
  }

  @override
  String get updateNotConfigured => 'The update source is not configured yet.';

  @override
  String get updateFailed => 'Could not check for updates.';

  @override
  String get updateNotesTitle => 'Release notes';

  @override
  String updatePublished(String time) {
    return 'Published: $time';
  }

  @override
  String get downloadUpdate => 'Download update';

  @override
  String get openRelease => 'Open release page';

  @override
  String updateCurrentVersion(String version) {
    return 'Current version: $version';
  }

  @override
  String updateLatestVersion(String version) {
    return 'Latest version: $version';
  }

  @override
  String get releaseNotesEmpty => 'No release notes.';

  @override
  String get appDescription => 'Admin console for the Liao Discord community';

  @override
  String get logout => 'Sign out';

  @override
  String get logoutConfirmTitle => 'Sign out?';

  @override
  String get logoutConfirmContent =>
      'You will need to sign in with Discord again.';

  @override
  String get loggedOut => 'Signed out.';

  @override
  String get updateForcedBadge => 'Required update';

  @override
  String get updateForcedNotice =>
      'This update is required. Cancelling will close this version of the app.';

  @override
  String get octoberMaster => 'Master switch';

  @override
  String get octoberMasterDesc =>
      'Enable or pause the daily report and responder together, and sync the town-watch switch';

  @override
  String get octoberTownWatch => 'Daily town watch';

  @override
  String get octoberTownWatchDesc =>
      'Check the listed towns and their mayors daily and send a town summary';

  @override
  String get octoberReport => 'Daily report';

  @override
  String get octoberReportDesc =>
      'Collect data and generate and publish the daily report';

  @override
  String get octoberResponder => 'Responder service';

  @override
  String get octoberResponderDesc => 'Reply to member @ mentions on Discord';

  @override
  String get octoberEditTownList => 'Edit town watch list';

  @override
  String get octoberEditNationList => 'Edit daily report nations';

  @override
  String get octoberTownListHint =>
      'One town name per line. Used by daily town watch and the town summary.';

  @override
  String get octoberNationListHint =>
      'One nation name per line. Used for EarthMC nation data collection and comparisons in the daily report.';

  @override
  String octoberTownCount(int count) {
    return 'Watching $count towns';
  }

  @override
  String octoberNationCount(int count) {
    return 'Watching $count nations';
  }

  @override
  String get octoberListUpdated => 'Watch list saved.';

  @override
  String get octoberSettingUpdated => 'October settings updated.';

  @override
  String get octoberListEmpty => 'The list cannot be empty.';

  @override
  String octoberListTooMany(int max) {
    return 'The list may contain at most $max items.';
  }

  @override
  String get octoberListInvalid =>
      'Invalid list entry: each item must be at most 64 characters and contain no control characters.';

  @override
  String get octoberWaitingReport => 'Waiting for the daily report';

  @override
  String get octoberListLabel => 'Watch list';

  @override
  String get octoberListOnePerLine =>
      'One name per line; blank lines and duplicates are ignored.';

  @override
  String get octoberReportDependencyHint =>
      'The master switch enables or pauses the daily report, responder service and town watch together.';

  @override
  String get octoberTownWatchDependencyHint =>
      'Note: daily town watch runs inside the daily report pipeline; it will not run while the daily report is off.';
}
