// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appName => 'Liao Administrative System';

  @override
  String get appRole => 'Admin-Konsole';

  @override
  String get loading => 'Wird geladen…';

  @override
  String get retry => 'Erneut versuchen';

  @override
  String get refresh => 'Aktualisieren';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get confirm => 'Bestätigen';

  @override
  String get save => 'Speichern';

  @override
  String get edit => 'Bearbeiten';

  @override
  String get close => 'Schließen';

  @override
  String get operationFailed =>
      'Vorgang fehlgeschlagen. Bitte erneut versuchen.';

  @override
  String get networkError =>
      'Netzwerkfehler. Verbindung prüfen und erneut versuchen.';

  @override
  String get sessionExpired =>
      'Die Sitzung ist abgelaufen. Bitte erneut anmelden.';

  @override
  String get ownerOnly => 'Nur der festgelegte Benutzer darf dies tun.';

  @override
  String get validationFailed => 'Die eingegebenen Daten sind ungültig.';

  @override
  String get emptyData => 'Keine Daten';

  @override
  String get unknown => 'Unbekannt';

  @override
  String get ownerBadge => 'Festgelegter Benutzer';

  @override
  String get loadingFailed => 'Laden fehlgeschlagen';

  @override
  String get statusOn => 'An';

  @override
  String get statusOff => 'Aus';

  @override
  String get statusAvailable => 'Verfügbar';

  @override
  String get statusUnavailable => 'Nicht verfügbar';

  @override
  String get loginTitle => 'Mit Discord anmelden';

  @override
  String get loginSubtitle => 'Mit dem Discord-Administratorkonto fortfahren.';

  @override
  String get loginButton => 'Mit Discord anmelden';

  @override
  String get loginWaitingTitle => 'Warte auf Browser-Bestätigung';

  @override
  String get loginWaitingSubtitle =>
      'Im Browser bei Discord anmelden und die Anfrage bestätigen. Dieses Fenster fährt automatisch fort.';

  @override
  String get loginErrorTitle => 'Anmeldung fehlgeschlagen';

  @override
  String get loginBrowserOpenFailed =>
      'Browser konnte nicht geöffnet werden. Bitte erneut versuchen.';

  @override
  String get permissionDeniedTitle => 'Leider haben Sie keine Berechtigung';

  @override
  String get permissionDeniedSubtitle =>
      'Dieses Konto ist nicht im erforderlichen Discord-Server oder hat nicht die erforderliche Rolle. Dieses Fenster schließt sich in 3 Sekunden.';

  @override
  String homeWelcome(String name) {
    return 'Willkommen, $name!';
  }

  @override
  String homeTime(String time) {
    return 'Aktuelle Uhrzeit: $time';
  }

  @override
  String get serverLabel => 'App-Server';

  @override
  String get serverOnline => 'Online';

  @override
  String get serverOffline => 'Offline';

  @override
  String get serverStarting => 'Startet';

  @override
  String get serverStart => 'Server starten';

  @override
  String get serverTryStart => 'Start versuchen';

  @override
  String get serverStop => 'Server stoppen';

  @override
  String get serverAlreadyOnline => 'Der Server ist bereits online.';

  @override
  String get serverStarted => 'Server gestartet.';

  @override
  String get serverStopped => 'Server gestoppt.';

  @override
  String get serverStartFailed => 'Server konnte nicht gestartet werden.';

  @override
  String get serverStopFailed => 'Server konnte nicht gestoppt werden.';

  @override
  String get serverStopConfirmTitle => 'Server stoppen?';

  @override
  String get serverStopConfirmContent =>
      'Die Admin-Konsole ist dann bis zum nächsten Start nicht mehr verfügbar.';

  @override
  String get navTranslation => 'Übersetzung';

  @override
  String get navTranslationDesc =>
      'Sprachpaar-Schalter und Übersetzungsdienste';

  @override
  String get navInterop => 'Verbindung';

  @override
  String get navInteropDesc => 'NapCat, Linux QQ und Kanalverbindung';

  @override
  String get navOctober => 'Shiyue (Oktober)';

  @override
  String get navOctoberDesc => 'KI-Verwaltungsdienst: Status und Schalter';

  @override
  String get navSettings => 'Einstellungen';

  @override
  String get navSettingsDesc => 'Sprache, Verlängerung, Info und Updates';

  @override
  String get quoteShuffle => 'Anderes Zitat';

  @override
  String get translationTitle => 'Übersetzung';

  @override
  String get translationSubtitle =>
      'Jedes Sprachpaar und den Übersetzungsdienst separat steuern.';

  @override
  String get translationServiceLabel => 'Übersetzungsdienst';

  @override
  String get translationProvider => 'Übersetzungsdienst';

  @override
  String get providerAuto => 'Automatisch';

  @override
  String get providerAutoDesc =>
      'Rückfallreihenfolge: Google Wörterbuch, Google gtx, MyMemory';

  @override
  String get providerGoogleDict => 'Google Wörterbuch';

  @override
  String get providerGoogleDictDesc => 'clients5-Google-Wörterbuch-Endpunkt';

  @override
  String get providerGoogleGtx => 'Google gtx';

  @override
  String get providerGoogleGtxDesc => 'translate.googleapis.com-gtx-Endpunkt';

  @override
  String get providerMyMemory => 'MyMemory';

  @override
  String get providerMyMemoryDesc =>
      'Kostenloses Translation Memory mit Tageskontingent';

  @override
  String get providerLlm => 'LLM (DeepSeek)';

  @override
  String get providerLlmDesc =>
      'DeepSeek-Übersetzung; der Nachrichtentext wird an diesen Anbieter gesendet';

  @override
  String get pairEnZh => 'Englisch · Chinesisch';

  @override
  String get pairEnJa => 'Englisch · Japanisch';

  @override
  String get pairEnKo => 'Englisch · Koreanisch';

  @override
  String get pairZhJa => 'Chinesisch · Japanisch';

  @override
  String get pairZhKo => 'Chinesisch · Koreanisch';

  @override
  String get pairJaKo => 'Japanisch · Koreanisch';

  @override
  String get pairLightAvailable => 'Dienst';

  @override
  String get pairLightEnabled => 'Aktiv';

  @override
  String get pairUpdated => 'Übersetzungsschalter aktualisiert.';

  @override
  String get providerUpdated => 'Übersetzungsdienst aktualisiert.';

  @override
  String get interopTitle => 'Verbindung';

  @override
  String get interopSubtitle =>
      'Dienststatus, QQ-Anmeldung und Kanalverbindungs-Schalter.';

  @override
  String get napcatLabel => 'NapCat-Dienst';

  @override
  String get napcatRunning => 'Läuft';

  @override
  String get napcatStopped => 'Nicht aktiv';

  @override
  String get napcatStart => 'NapCat starten versuchen';

  @override
  String get napcatAlreadyRunning => 'NapCat läuft bereits.';

  @override
  String get napcatStarted => 'NapCat gestartet.';

  @override
  String get napcatStartFailed => 'NapCat konnte nicht gestartet werden.';

  @override
  String get linuxQqLabel => 'Linux QQ';

  @override
  String get qqOnline => 'Online';

  @override
  String get qqOffline => 'Offline';

  @override
  String get qqLoginTry => 'Linux-QQ-Anmeldung versuchen';

  @override
  String get qqQrOpen => 'QQ-QR-Anmeldeseite öffnen';

  @override
  String get qqLoginSuccess => 'Linux QQ angemeldet.';

  @override
  String get qqLoginFailed =>
      'Linux-QQ-Anmeldung fehlgeschlagen. Die QR-Anmeldeseite kann geöffnet werden.';

  @override
  String get qqLoginAlreadyOnline => 'Linux QQ ist bereits online.';

  @override
  String get qrOpening => 'QR-Anmeldeseite wird geöffnet…';

  @override
  String get qrCreateFailed => 'QR-Anmeldelink konnte nicht erstellt werden.';

  @override
  String get qqDiscordLabel => 'QQ-Discord-Verbindung';

  @override
  String get qqDiscordDesc =>
      'Bidirektionale Weiterleitung zwischen QQ-Gruppe und Discord-Kanälen';

  @override
  String get discordInterconnectLabel => 'Discord-Kanalverbindung';

  @override
  String get discordInterconnectDesc =>
      'Nachrichten zwischen den Discord-Sprachkanälen weiterleiten';

  @override
  String get interopUpdated => 'Verbindungsschalter aktualisiert.';

  @override
  String get qqStatusUnknown => 'Unbekannt';

  @override
  String get octoberTitle => 'Shiyue (Oktober)';

  @override
  String get octoberSubtitle => 'KI-Verwaltungsdienst: Status und Schalter.';

  @override
  String get octoberAvailable => 'Verfügbar';

  @override
  String get octoberUnavailable => 'Nicht verfügbar';

  @override
  String get octoberCitizen => 'Antwortdienst';

  @override
  String get octoberDailyTimer => 'Tägliche Pipeline';

  @override
  String get octoberToggleOn => 'Shiyue aktivieren';

  @override
  String get octoberToggleOff => 'Shiyue pausieren';

  @override
  String get octoberOwnerHint =>
      'Nur der festgelegte Benutzer kann Oktober-Schalter und Überwachungslisten ändern.';

  @override
  String get octoberUpdatedOn => 'Shiyue aktiviert.';

  @override
  String get octoberUpdatedOff => 'Shiyue pausiert.';

  @override
  String get octoberToggleFailed =>
      'Status von Shiyue konnte nicht geändert werden.';

  @override
  String get active => 'Aktiv';

  @override
  String get inactive => 'Inaktiv';

  @override
  String get enabled => 'Aktiviert';

  @override
  String get disabled => 'Deaktiviert';

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get settingsSubtitle => 'Sprache, Serververlängerung und Info.';

  @override
  String get languageSection => 'Oberflächensprache';

  @override
  String get languageSystem => 'Systemeinstellung folgen';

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
  String get renewalSection => 'Serververlängerung';

  @override
  String get renewalExpiry => 'Ablaufdatum';

  @override
  String get renewalAmountCny => 'Verlängerungsbetrag (CNY)';

  @override
  String get renewalAmountUsd => 'Verlängerungsbetrag (USD)';

  @override
  String get renewalPaid => 'Zahlungsstatus';

  @override
  String get renewalNotSet => 'Nicht festgelegt';

  @override
  String get renewalPaidYes => 'Bezahlt';

  @override
  String get renewalPaidNo => 'Unbezahlt';

  @override
  String renewalRemaining(int days) {
    return 'Noch $days Tage';
  }

  @override
  String renewalExpired(int days) {
    return 'Vor $days Tagen abgelaufen';
  }

  @override
  String get renewalDueToday => 'Heute fällig';

  @override
  String get renewalOwnerHint =>
      'Nur der festgelegte Benutzer kann die Verlängerungsdaten bearbeiten.';

  @override
  String get renewalEditTitle => 'Verlängerungsdaten bearbeiten';

  @override
  String get renewalUpdated => 'Verlängerungsdaten gespeichert.';

  @override
  String get renewalCnyHint => 'Betrag in CNY';

  @override
  String get renewalUsdHint => 'Betrag in USD';

  @override
  String get renewalDateLabel => 'Ablaufdatum';

  @override
  String get renewalClearDate => 'Datum löschen';

  @override
  String get renewalPaidUnset => 'Nicht festgelegt';

  @override
  String get pickDate => 'Datum wählen';

  @override
  String get aboutSection => 'Über';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get checkUpdate => 'Nach Updates suchen';

  @override
  String get updateChecking => 'Suche nach Updates…';

  @override
  String get updateLatest => 'Sie nutzen die neueste Version.';

  @override
  String updateAvailableTitle(String version) {
    return 'Neue Version $version';
  }

  @override
  String get updateNotConfigured =>
      'Die Update-Quelle ist noch nicht konfiguriert.';

  @override
  String get updateFailed => 'Updates konnten nicht geprüft werden.';

  @override
  String get updateNotesTitle => 'Änderungsprotokoll';

  @override
  String updatePublished(String time) {
    return 'Veröffentlicht: $time';
  }

  @override
  String get downloadUpdate => 'Update herunterladen';

  @override
  String get openRelease => 'Release-Seite öffnen';

  @override
  String updateCurrentVersion(String version) {
    return 'Aktuelle Version: $version';
  }

  @override
  String updateLatestVersion(String version) {
    return 'Neueste Version: $version';
  }

  @override
  String get releaseNotesEmpty => 'Keine Änderungsprotokolle.';

  @override
  String get appDescription => 'Admin-Konsole für die Liao-Discord-Community';

  @override
  String get logout => 'Abmelden';

  @override
  String get logoutConfirmTitle => 'Abmelden?';

  @override
  String get logoutConfirmContent =>
      'Sie müssen sich erneut mit Discord anmelden.';

  @override
  String get loggedOut => 'Abgemeldet.';

  @override
  String get updateForcedBadge => 'Pflichtupdate';

  @override
  String get updateForcedNotice =>
      'Dieses Update ist erforderlich. Abbrechen beendet die aktuelle Version der App.';

  @override
  String get octoberMaster => 'Hauptschalter';

  @override
  String get octoberMasterDesc =>
      'Tagesbericht und Antwortdienst gemeinsam aktivieren oder pausieren und den Stadtüberwachungsschalter synchronisieren';

  @override
  String get octoberTownWatch => 'Tägliche Städteüberwachung';

  @override
  String get octoberTownWatchDesc =>
      'Städte und ihre Bürgermeister täglich prüfen und eine Städtezusammenfassung senden';

  @override
  String get octoberReport => 'Tagesbericht';

  @override
  String get octoberReportDesc =>
      'Daten sammeln und den Tagesbericht erstellen und veröffentlichen';

  @override
  String get octoberResponder => 'Antwortdienst';

  @override
  String get octoberResponderDesc =>
      'Auf @-Erwähnungen von Mitgliedern auf Discord antworten';

  @override
  String get octoberEditTownList => 'Städteüberwachungsliste bearbeiten';

  @override
  String get octoberEditNationList =>
      'Ländernamen für den Tagesbericht bearbeiten';

  @override
  String get octoberTownListHint =>
      'Ein Stadtname pro Zeile. Wird für die tägliche Städteüberwachung und die Zusammenfassung verwendet.';

  @override
  String get octoberNationListHint =>
      'Ein Ländername pro Zeile. Wird für die EarthMC-Länderdatenerfassung und -vergleiche im Tagesbericht verwendet.';

  @override
  String octoberTownCount(int count) {
    return 'Überwacht $count Städte';
  }

  @override
  String octoberNationCount(int count) {
    return 'Überwacht $count Länder';
  }

  @override
  String get octoberListUpdated => 'Überwachungsliste gespeichert.';

  @override
  String get octoberSettingUpdated => 'Oktober-Einstellungen aktualisiert.';

  @override
  String get octoberListEmpty => 'Die Liste darf nicht leer sein.';

  @override
  String octoberListTooMany(int max) {
    return 'Die Liste darf höchstens $max Einträge enthalten.';
  }

  @override
  String get octoberListInvalid =>
      'Ungültiger Listeneintrag: Jeder Eintrag darf höchstens 64 Zeichen lang sein und keine Steuerzeichen enthalten.';

  @override
  String get octoberWaitingReport => 'Warte auf den Tagesbericht';

  @override
  String get octoberListLabel => 'Überwachungsliste';

  @override
  String get octoberListOnePerLine =>
      'Ein Name pro Zeile; Leerzeilen und Duplikate werden ignoriert.';

  @override
  String get octoberReportDependencyHint =>
      'Der Hauptschalter aktiviert oder pausiert Tagesbericht, Antwortdienst und Städteüberwachung gemeinsam.';

  @override
  String get octoberTownWatchDependencyHint =>
      'Hinweis: Die tägliche Städteüberwachung läuft innerhalb des Tagesberichts; bei ausgeschaltetem Tagesbericht wird sie nicht ausgeführt.';
}
