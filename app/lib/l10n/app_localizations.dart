import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_ru.dart';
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
    Locale('de'),
    Locale('en'),
    Locale('ja'),
    Locale('ko'),
    Locale('ru'),
    Locale('zh'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Liao Administrative System'**
  String get appName;

  /// No description provided for @appRole.
  ///
  /// In en, this message translates to:
  /// **'Admin Console'**
  String get appRole;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @operationFailed.
  ///
  /// In en, this message translates to:
  /// **'Operation failed. Please try again.'**
  String get operationFailed;

  /// No description provided for @networkError.
  ///
  /// In en, this message translates to:
  /// **'Network error. Check your connection and try again.'**
  String get networkError;

  /// No description provided for @sessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Please sign in again.'**
  String get sessionExpired;

  /// No description provided for @ownerOnly.
  ///
  /// In en, this message translates to:
  /// **'Only the designated user can do this.'**
  String get ownerOnly;

  /// No description provided for @validationFailed.
  ///
  /// In en, this message translates to:
  /// **'The entered data is invalid.'**
  String get validationFailed;

  /// No description provided for @emptyData.
  ///
  /// In en, this message translates to:
  /// **'No data'**
  String get emptyData;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// No description provided for @ownerBadge.
  ///
  /// In en, this message translates to:
  /// **'Designated user'**
  String get ownerBadge;

  /// No description provided for @loadingFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load'**
  String get loadingFailed;

  /// No description provided for @statusOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get statusOn;

  /// No description provided for @statusOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get statusOff;

  /// No description provided for @statusAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get statusAvailable;

  /// No description provided for @statusUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get statusUnavailable;

  /// No description provided for @loginTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Discord'**
  String get loginTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use your Discord administrator account to continue.'**
  String get loginSubtitle;

  /// No description provided for @loginButton.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Discord'**
  String get loginButton;

  /// No description provided for @loginWaitingTitle.
  ///
  /// In en, this message translates to:
  /// **'Waiting for browser authorization'**
  String get loginWaitingTitle;

  /// No description provided for @loginWaitingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Discord in your browser and approve the request. This window will continue automatically.'**
  String get loginWaitingSubtitle;

  /// No description provided for @loginErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign-in failed'**
  String get loginErrorTitle;

  /// No description provided for @loginBrowserOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the browser. Please try again.'**
  String get loginBrowserOpenFailed;

  /// No description provided for @permissionDeniedTitle.
  ///
  /// In en, this message translates to:
  /// **'Sorry, you do not have permission'**
  String get permissionDeniedTitle;

  /// No description provided for @permissionDeniedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'This account is not in the required Discord guild or lacks the required role. This window will close in 3 seconds.'**
  String get permissionDeniedSubtitle;

  /// No description provided for @homeWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome, {name}!'**
  String homeWelcome(String name);

  /// No description provided for @homeTime.
  ///
  /// In en, this message translates to:
  /// **'Current time: {time}'**
  String homeTime(String time);

  /// No description provided for @serverLabel.
  ///
  /// In en, this message translates to:
  /// **'App Server'**
  String get serverLabel;

  /// No description provided for @serverOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get serverOnline;

  /// No description provided for @serverOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get serverOffline;

  /// No description provided for @serverStarting.
  ///
  /// In en, this message translates to:
  /// **'Starting'**
  String get serverStarting;

  /// No description provided for @serverStart.
  ///
  /// In en, this message translates to:
  /// **'Start server'**
  String get serverStart;

  /// No description provided for @serverTryStart.
  ///
  /// In en, this message translates to:
  /// **'Try to start'**
  String get serverTryStart;

  /// No description provided for @serverStop.
  ///
  /// In en, this message translates to:
  /// **'Stop server'**
  String get serverStop;

  /// No description provided for @serverAlreadyOnline.
  ///
  /// In en, this message translates to:
  /// **'The server is already online.'**
  String get serverAlreadyOnline;

  /// No description provided for @serverStarted.
  ///
  /// In en, this message translates to:
  /// **'Server started.'**
  String get serverStarted;

  /// No description provided for @serverStopped.
  ///
  /// In en, this message translates to:
  /// **'Server stopped.'**
  String get serverStopped;

  /// No description provided for @serverStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not start the server.'**
  String get serverStartFailed;

  /// No description provided for @serverStopFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not stop the server.'**
  String get serverStopFailed;

  /// No description provided for @serverStopConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop the server?'**
  String get serverStopConfirmTitle;

  /// No description provided for @serverStopConfirmContent.
  ///
  /// In en, this message translates to:
  /// **'The admin console will become unavailable until it is started again.'**
  String get serverStopConfirmContent;

  /// No description provided for @navTranslation.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get navTranslation;

  /// No description provided for @navTranslationDesc.
  ///
  /// In en, this message translates to:
  /// **'Language-pair switches and translation providers'**
  String get navTranslationDesc;

  /// No description provided for @navInterop.
  ///
  /// In en, this message translates to:
  /// **'Interconnect'**
  String get navInterop;

  /// No description provided for @navInteropDesc.
  ///
  /// In en, this message translates to:
  /// **'NapCat, Linux QQ and channel interconnect'**
  String get navInteropDesc;

  /// No description provided for @navOctober.
  ///
  /// In en, this message translates to:
  /// **'Shiyue (October)'**
  String get navOctober;

  /// No description provided for @navOctoberDesc.
  ///
  /// In en, this message translates to:
  /// **'AI administrative service status and switch'**
  String get navOctoberDesc;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @navSettingsDesc.
  ///
  /// In en, this message translates to:
  /// **'Language, renewal, about and updates'**
  String get navSettingsDesc;

  /// No description provided for @quoteShuffle.
  ///
  /// In en, this message translates to:
  /// **'Another quote'**
  String get quoteShuffle;

  /// No description provided for @translationTitle.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get translationTitle;

  /// No description provided for @translationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Control each language pair and the translation provider independently.'**
  String get translationSubtitle;

  /// No description provided for @translationServiceLabel.
  ///
  /// In en, this message translates to:
  /// **'Translation service'**
  String get translationServiceLabel;

  /// No description provided for @translationProvider.
  ///
  /// In en, this message translates to:
  /// **'Translation provider'**
  String get translationProvider;

  /// No description provided for @providerAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get providerAuto;

  /// No description provided for @providerAutoDesc.
  ///
  /// In en, this message translates to:
  /// **'Fallback order: Google Dictionary, Google gtx, MyMemory'**
  String get providerAutoDesc;

  /// No description provided for @providerGoogleDict.
  ///
  /// In en, this message translates to:
  /// **'Google Dictionary'**
  String get providerGoogleDict;

  /// No description provided for @providerGoogleDictDesc.
  ///
  /// In en, this message translates to:
  /// **'clients5 Google dictionary endpoint'**
  String get providerGoogleDictDesc;

  /// No description provided for @providerGoogleGtx.
  ///
  /// In en, this message translates to:
  /// **'Google gtx'**
  String get providerGoogleGtx;

  /// No description provided for @providerGoogleGtxDesc.
  ///
  /// In en, this message translates to:
  /// **'translate.googleapis.com gtx endpoint'**
  String get providerGoogleGtxDesc;

  /// No description provided for @providerMyMemory.
  ///
  /// In en, this message translates to:
  /// **'MyMemory'**
  String get providerMyMemory;

  /// No description provided for @providerMyMemoryDesc.
  ///
  /// In en, this message translates to:
  /// **'Free translation memory with a daily quota'**
  String get providerMyMemoryDesc;

  /// No description provided for @providerLlm.
  ///
  /// In en, this message translates to:
  /// **'LLM (DeepSeek)'**
  String get providerLlm;

  /// No description provided for @providerLlmDesc.
  ///
  /// In en, this message translates to:
  /// **'DeepSeek translation; message text is sent to that provider'**
  String get providerLlmDesc;

  /// No description provided for @pairEnZh.
  ///
  /// In en, this message translates to:
  /// **'English · Chinese'**
  String get pairEnZh;

  /// No description provided for @pairEnJa.
  ///
  /// In en, this message translates to:
  /// **'English · Japanese'**
  String get pairEnJa;

  /// No description provided for @pairEnKo.
  ///
  /// In en, this message translates to:
  /// **'English · Korean'**
  String get pairEnKo;

  /// No description provided for @pairZhJa.
  ///
  /// In en, this message translates to:
  /// **'Chinese · Japanese'**
  String get pairZhJa;

  /// No description provided for @pairZhKo.
  ///
  /// In en, this message translates to:
  /// **'Chinese · Korean'**
  String get pairZhKo;

  /// No description provided for @pairJaKo.
  ///
  /// In en, this message translates to:
  /// **'Japanese · Korean'**
  String get pairJaKo;

  /// No description provided for @pairLightAvailable.
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get pairLightAvailable;

  /// No description provided for @pairLightEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get pairLightEnabled;

  /// No description provided for @pairUpdated.
  ///
  /// In en, this message translates to:
  /// **'Translation switch updated.'**
  String get pairUpdated;

  /// No description provided for @providerUpdated.
  ///
  /// In en, this message translates to:
  /// **'Translation provider updated.'**
  String get providerUpdated;

  /// No description provided for @interopTitle.
  ///
  /// In en, this message translates to:
  /// **'Interconnect'**
  String get interopTitle;

  /// No description provided for @interopSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Service status, QQ login and channel interconnect switches.'**
  String get interopSubtitle;

  /// No description provided for @napcatLabel.
  ///
  /// In en, this message translates to:
  /// **'NapCat service'**
  String get napcatLabel;

  /// No description provided for @napcatRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get napcatRunning;

  /// No description provided for @napcatStopped.
  ///
  /// In en, this message translates to:
  /// **'Not running'**
  String get napcatStopped;

  /// No description provided for @napcatStart.
  ///
  /// In en, this message translates to:
  /// **'Try to start NapCat'**
  String get napcatStart;

  /// No description provided for @napcatAlreadyRunning.
  ///
  /// In en, this message translates to:
  /// **'NapCat is already running.'**
  String get napcatAlreadyRunning;

  /// No description provided for @napcatStarted.
  ///
  /// In en, this message translates to:
  /// **'NapCat started.'**
  String get napcatStarted;

  /// No description provided for @napcatStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not start NapCat.'**
  String get napcatStartFailed;

  /// No description provided for @linuxQqLabel.
  ///
  /// In en, this message translates to:
  /// **'Linux QQ'**
  String get linuxQqLabel;

  /// No description provided for @qqOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get qqOnline;

  /// No description provided for @qqOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get qqOffline;

  /// No description provided for @qqLoginTry.
  ///
  /// In en, this message translates to:
  /// **'Try Linux QQ login'**
  String get qqLoginTry;

  /// No description provided for @qqQrOpen.
  ///
  /// In en, this message translates to:
  /// **'Open QQ QR login page'**
  String get qqQrOpen;

  /// No description provided for @qqLoginSuccess.
  ///
  /// In en, this message translates to:
  /// **'Linux QQ logged in.'**
  String get qqLoginSuccess;

  /// No description provided for @qqLoginFailed.
  ///
  /// In en, this message translates to:
  /// **'Linux QQ login attempt failed. You can open the QR login page.'**
  String get qqLoginFailed;

  /// No description provided for @qqLoginAlreadyOnline.
  ///
  /// In en, this message translates to:
  /// **'Linux QQ is already online.'**
  String get qqLoginAlreadyOnline;

  /// No description provided for @qrOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening the QR login page…'**
  String get qrOpening;

  /// No description provided for @qrCreateFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not create the QR login link.'**
  String get qrCreateFailed;

  /// No description provided for @qqDiscordLabel.
  ///
  /// In en, this message translates to:
  /// **'QQ-Discord interconnect'**
  String get qqDiscordLabel;

  /// No description provided for @qqDiscordDesc.
  ///
  /// In en, this message translates to:
  /// **'Bidirectional relay between the QQ group and Discord channels'**
  String get qqDiscordDesc;

  /// No description provided for @discordInterconnectLabel.
  ///
  /// In en, this message translates to:
  /// **'Discord channel interconnect'**
  String get discordInterconnectLabel;

  /// No description provided for @discordInterconnectDesc.
  ///
  /// In en, this message translates to:
  /// **'Relay messages between the Discord language channels'**
  String get discordInterconnectDesc;

  /// No description provided for @interopUpdated.
  ///
  /// In en, this message translates to:
  /// **'Interconnect switch updated.'**
  String get interopUpdated;

  /// No description provided for @qqStatusUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get qqStatusUnknown;

  /// No description provided for @octoberTitle.
  ///
  /// In en, this message translates to:
  /// **'Shiyue (October)'**
  String get octoberTitle;

  /// No description provided for @octoberSubtitle.
  ///
  /// In en, this message translates to:
  /// **'AI administrative service status and switch.'**
  String get octoberSubtitle;

  /// No description provided for @octoberAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get octoberAvailable;

  /// No description provided for @octoberUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get octoberUnavailable;

  /// No description provided for @octoberCitizen.
  ///
  /// In en, this message translates to:
  /// **'Reply service'**
  String get octoberCitizen;

  /// No description provided for @octoberDailyTimer.
  ///
  /// In en, this message translates to:
  /// **'Daily pipeline'**
  String get octoberDailyTimer;

  /// No description provided for @octoberToggleOn.
  ///
  /// In en, this message translates to:
  /// **'Enable Shiyue'**
  String get octoberToggleOn;

  /// No description provided for @octoberToggleOff.
  ///
  /// In en, this message translates to:
  /// **'Pause Shiyue'**
  String get octoberToggleOff;

  /// No description provided for @octoberOwnerHint.
  ///
  /// In en, this message translates to:
  /// **'Only the designated user can change October switches and watch lists.'**
  String get octoberOwnerHint;

  /// No description provided for @octoberUpdatedOn.
  ///
  /// In en, this message translates to:
  /// **'Shiyue enabled.'**
  String get octoberUpdatedOn;

  /// No description provided for @octoberUpdatedOff.
  ///
  /// In en, this message translates to:
  /// **'Shiyue paused.'**
  String get octoberUpdatedOff;

  /// No description provided for @octoberToggleFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not change Shiyue\'s state.'**
  String get octoberToggleFailed;

  /// No description provided for @active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// No description provided for @inactive.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get inactive;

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

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Language, server renewal and about.'**
  String get settingsSubtitle;

  /// No description provided for @languageSection.
  ///
  /// In en, this message translates to:
  /// **'Interface language'**
  String get languageSection;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow system'**
  String get languageSystem;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageChinese.
  ///
  /// In en, this message translates to:
  /// **'中文'**
  String get languageChinese;

  /// No description provided for @languageJapanese.
  ///
  /// In en, this message translates to:
  /// **'日本語'**
  String get languageJapanese;

  /// No description provided for @languageKorean.
  ///
  /// In en, this message translates to:
  /// **'한국어'**
  String get languageKorean;

  /// No description provided for @languageGerman.
  ///
  /// In en, this message translates to:
  /// **'Deutsch'**
  String get languageGerman;

  /// No description provided for @languageRussian.
  ///
  /// In en, this message translates to:
  /// **'Русский'**
  String get languageRussian;

  /// No description provided for @renewalSection.
  ///
  /// In en, this message translates to:
  /// **'Server renewal'**
  String get renewalSection;

  /// No description provided for @renewalExpiry.
  ///
  /// In en, this message translates to:
  /// **'Expiry date'**
  String get renewalExpiry;

  /// No description provided for @renewalAmountCny.
  ///
  /// In en, this message translates to:
  /// **'Renewal amount (CNY)'**
  String get renewalAmountCny;

  /// No description provided for @renewalAmountUsd.
  ///
  /// In en, this message translates to:
  /// **'Renewal amount (USD)'**
  String get renewalAmountUsd;

  /// No description provided for @renewalPaid.
  ///
  /// In en, this message translates to:
  /// **'Renewal status'**
  String get renewalPaid;

  /// No description provided for @renewalNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get renewalNotSet;

  /// No description provided for @renewalPaidYes.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get renewalPaidYes;

  /// No description provided for @renewalPaidNo.
  ///
  /// In en, this message translates to:
  /// **'Unpaid'**
  String get renewalPaidNo;

  /// No description provided for @renewalRemaining.
  ///
  /// In en, this message translates to:
  /// **'{days} days left'**
  String renewalRemaining(int days);

  /// No description provided for @renewalExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired {days} days ago'**
  String renewalExpired(int days);

  /// No description provided for @renewalDueToday.
  ///
  /// In en, this message translates to:
  /// **'Due today'**
  String get renewalDueToday;

  /// No description provided for @renewalOwnerHint.
  ///
  /// In en, this message translates to:
  /// **'Only the designated user can edit the renewal information.'**
  String get renewalOwnerHint;

  /// No description provided for @renewalEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit renewal information'**
  String get renewalEditTitle;

  /// No description provided for @renewalUpdated.
  ///
  /// In en, this message translates to:
  /// **'Renewal information saved.'**
  String get renewalUpdated;

  /// No description provided for @renewalCnyHint.
  ///
  /// In en, this message translates to:
  /// **'Amount in CNY'**
  String get renewalCnyHint;

  /// No description provided for @renewalUsdHint.
  ///
  /// In en, this message translates to:
  /// **'Amount in USD'**
  String get renewalUsdHint;

  /// No description provided for @renewalDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Expiry date'**
  String get renewalDateLabel;

  /// No description provided for @renewalClearDate.
  ///
  /// In en, this message translates to:
  /// **'Clear date'**
  String get renewalClearDate;

  /// No description provided for @renewalPaidUnset.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get renewalPaidUnset;

  /// No description provided for @pickDate.
  ///
  /// In en, this message translates to:
  /// **'Pick a date'**
  String get pickDate;

  /// No description provided for @aboutSection.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get aboutSection;

  /// No description provided for @aboutVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String aboutVersion(String version);

  /// No description provided for @checkUpdate.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get checkUpdate;

  /// No description provided for @updateChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking for updates…'**
  String get updateChecking;

  /// No description provided for @updateLatest.
  ///
  /// In en, this message translates to:
  /// **'You are on the latest version.'**
  String get updateLatest;

  /// No description provided for @updateAvailableTitle.
  ///
  /// In en, this message translates to:
  /// **'New version {version}'**
  String updateAvailableTitle(String version);

  /// No description provided for @updateNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'The update source is not configured yet.'**
  String get updateNotConfigured;

  /// No description provided for @updateFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not check for updates.'**
  String get updateFailed;

  /// No description provided for @updateNotesTitle.
  ///
  /// In en, this message translates to:
  /// **'Release notes'**
  String get updateNotesTitle;

  /// No description provided for @updatePublished.
  ///
  /// In en, this message translates to:
  /// **'Published: {time}'**
  String updatePublished(String time);

  /// No description provided for @downloadUpdate.
  ///
  /// In en, this message translates to:
  /// **'Download update'**
  String get downloadUpdate;

  /// No description provided for @openRelease.
  ///
  /// In en, this message translates to:
  /// **'Open release page'**
  String get openRelease;

  /// No description provided for @updateCurrentVersion.
  ///
  /// In en, this message translates to:
  /// **'Current version: {version}'**
  String updateCurrentVersion(String version);

  /// No description provided for @updateLatestVersion.
  ///
  /// In en, this message translates to:
  /// **'Latest version: {version}'**
  String updateLatestVersion(String version);

  /// No description provided for @releaseNotesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No release notes.'**
  String get releaseNotesEmpty;

  /// No description provided for @appDescription.
  ///
  /// In en, this message translates to:
  /// **'Admin console for the Liao Discord community'**
  String get appDescription;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get logout;

  /// No description provided for @logoutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get logoutConfirmTitle;

  /// No description provided for @logoutConfirmContent.
  ///
  /// In en, this message translates to:
  /// **'You will need to sign in with Discord again.'**
  String get logoutConfirmContent;

  /// No description provided for @loggedOut.
  ///
  /// In en, this message translates to:
  /// **'Signed out.'**
  String get loggedOut;

  /// No description provided for @updateForcedBadge.
  ///
  /// In en, this message translates to:
  /// **'Required update'**
  String get updateForcedBadge;

  /// No description provided for @updateForcedNotice.
  ///
  /// In en, this message translates to:
  /// **'This update is required. Cancelling will close this version of the app.'**
  String get updateForcedNotice;

  /// No description provided for @octoberMaster.
  ///
  /// In en, this message translates to:
  /// **'Master switch'**
  String get octoberMaster;

  /// No description provided for @octoberMasterDesc.
  ///
  /// In en, this message translates to:
  /// **'Enable or pause the daily report and responder together, and sync the town-watch switch'**
  String get octoberMasterDesc;

  /// No description provided for @octoberTownWatch.
  ///
  /// In en, this message translates to:
  /// **'Daily town watch'**
  String get octoberTownWatch;

  /// No description provided for @octoberTownWatchDesc.
  ///
  /// In en, this message translates to:
  /// **'Check the listed towns and their mayors daily and send a town summary'**
  String get octoberTownWatchDesc;

  /// No description provided for @octoberReport.
  ///
  /// In en, this message translates to:
  /// **'Daily report'**
  String get octoberReport;

  /// No description provided for @octoberReportDesc.
  ///
  /// In en, this message translates to:
  /// **'Collect data and generate and publish the daily report'**
  String get octoberReportDesc;

  /// No description provided for @octoberResponder.
  ///
  /// In en, this message translates to:
  /// **'Responder service'**
  String get octoberResponder;

  /// No description provided for @octoberResponderDesc.
  ///
  /// In en, this message translates to:
  /// **'Reply to member @ mentions on Discord'**
  String get octoberResponderDesc;

  /// No description provided for @octoberEditTownList.
  ///
  /// In en, this message translates to:
  /// **'Edit town watch list'**
  String get octoberEditTownList;

  /// No description provided for @octoberEditNationList.
  ///
  /// In en, this message translates to:
  /// **'Edit daily report nations'**
  String get octoberEditNationList;

  /// No description provided for @octoberTownListHint.
  ///
  /// In en, this message translates to:
  /// **'One town name per line. Used by daily town watch and the town summary.'**
  String get octoberTownListHint;

  /// No description provided for @octoberNationListHint.
  ///
  /// In en, this message translates to:
  /// **'One nation name per line. Used for EarthMC nation data collection and comparisons in the daily report.'**
  String get octoberNationListHint;

  /// No description provided for @octoberTownCount.
  ///
  /// In en, this message translates to:
  /// **'Watching {count} towns'**
  String octoberTownCount(int count);

  /// No description provided for @octoberNationCount.
  ///
  /// In en, this message translates to:
  /// **'Watching {count} nations'**
  String octoberNationCount(int count);

  /// No description provided for @octoberListUpdated.
  ///
  /// In en, this message translates to:
  /// **'Watch list saved.'**
  String get octoberListUpdated;

  /// No description provided for @octoberSettingUpdated.
  ///
  /// In en, this message translates to:
  /// **'October settings updated.'**
  String get octoberSettingUpdated;

  /// No description provided for @octoberListEmpty.
  ///
  /// In en, this message translates to:
  /// **'The list cannot be empty.'**
  String get octoberListEmpty;

  /// No description provided for @octoberListTooMany.
  ///
  /// In en, this message translates to:
  /// **'The list may contain at most {max} items.'**
  String octoberListTooMany(int max);

  /// No description provided for @octoberListInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid list entry: each item must be at most 64 characters and contain no control characters.'**
  String get octoberListInvalid;

  /// No description provided for @octoberWaitingReport.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the daily report'**
  String get octoberWaitingReport;

  /// No description provided for @octoberListLabel.
  ///
  /// In en, this message translates to:
  /// **'Watch list'**
  String get octoberListLabel;

  /// No description provided for @octoberListOnePerLine.
  ///
  /// In en, this message translates to:
  /// **'One name per line; blank lines and duplicates are ignored.'**
  String get octoberListOnePerLine;

  /// No description provided for @octoberReportDependencyHint.
  ///
  /// In en, this message translates to:
  /// **'The master switch enables or pauses the daily report, responder service and town watch together.'**
  String get octoberReportDependencyHint;

  /// No description provided for @octoberTownWatchDependencyHint.
  ///
  /// In en, this message translates to:
  /// **'Note: daily town watch runs inside the daily report pipeline; it will not run while the daily report is off.'**
  String get octoberTownWatchDependencyHint;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'de',
    'en',
    'ja',
    'ko',
    'ru',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'ja':
      return AppLocalizationsJa();
    case 'ko':
      return AppLocalizationsKo();
    case 'ru':
      return AppLocalizationsRu();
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
