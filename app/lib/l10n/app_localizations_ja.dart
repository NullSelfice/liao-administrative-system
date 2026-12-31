// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get appName => 'Liao Administrative System';

  @override
  String get appRole => '管理者コンソール';

  @override
  String get loading => '読み込み中…';

  @override
  String get retry => '再試行';

  @override
  String get refresh => '更新';

  @override
  String get cancel => 'キャンセル';

  @override
  String get confirm => '確認';

  @override
  String get save => '保存';

  @override
  String get edit => '編集';

  @override
  String get close => '閉じる';

  @override
  String get operationFailed => '操作に失敗しました。もう一度お試しください。';

  @override
  String get networkError => 'ネットワークに接続できません。接続を確認してもう一度お試しください。';

  @override
  String get sessionExpired => 'セッションの有効期限が切れました。もう一度サインインしてください。';

  @override
  String get ownerOnly => 'この操作は指定されたユーザーのみが実行できます。';

  @override
  String get validationFailed => '入力内容が無効です。';

  @override
  String get emptyData => 'データがありません';

  @override
  String get unknown => '不明';

  @override
  String get ownerBadge => '指定ユーザー';

  @override
  String get loadingFailed => '読み込みに失敗しました';

  @override
  String get statusOn => 'オン';

  @override
  String get statusOff => 'オフ';

  @override
  String get statusAvailable => '利用可能';

  @override
  String get statusUnavailable => '利用不可';

  @override
  String get loginTitle => 'Discord でサインイン';

  @override
  String get loginSubtitle => 'Discord の管理者アカウントで続行してください。';

  @override
  String get loginButton => 'Discord でサインイン';

  @override
  String get loginWaitingTitle => 'ブラウザでの承認を待っています';

  @override
  String get loginWaitingSubtitle =>
      'ブラウザで Discord にサインインして承認してください。このウィンドウは自動的に続行します。';

  @override
  String get loginErrorTitle => 'サインインに失敗しました';

  @override
  String get loginBrowserOpenFailed => 'ブラウザを開けませんでした。もう一度お試しください。';

  @override
  String get permissionDeniedTitle => '申し訳ありません、権限がありません';

  @override
  String get permissionDeniedSubtitle =>
      'このアカウントは指定された Discord サーバーに所属していないか、必要なロールがありません。このウィンドウは3秒後に閉じます。';

  @override
  String homeWelcome(String name) {
    return 'ようこそ、$nameさん！';
  }

  @override
  String homeTime(String time) {
    return '現在の時刻：$time';
  }

  @override
  String get serverLabel => 'アプリサーバー';

  @override
  String get serverOnline => 'オンライン';

  @override
  String get serverOffline => 'オフライン';

  @override
  String get serverStarting => '起動中';

  @override
  String get serverStart => 'サーバーを起動';

  @override
  String get serverTryStart => '起動を試みる';

  @override
  String get serverStop => 'サーバーを停止';

  @override
  String get serverAlreadyOnline => 'サーバーはすでにオンラインです。';

  @override
  String get serverStarted => 'サーバーを起動しました。';

  @override
  String get serverStopped => 'サーバーを停止しました。';

  @override
  String get serverStartFailed => 'サーバーを起動できませんでした。';

  @override
  String get serverStopFailed => 'サーバーを停止できませんでした。';

  @override
  String get serverStopConfirmTitle => 'サーバーを停止しますか？';

  @override
  String get serverStopConfirmContent => '停止すると、再度起動するまで管理コンソールは利用できなくなります。';

  @override
  String get navTranslation => '翻訳機能';

  @override
  String get navTranslationDesc => '言語ペアのスイッチと翻訳プロバイダー';

  @override
  String get navInterop => '連携機能';

  @override
  String get navInteropDesc => 'NapCat、Linux QQ、チャンネル連携';

  @override
  String get navOctober => '十月（Shiyue）';

  @override
  String get navOctoberDesc => 'AI 行政サービスの状態とスイッチ';

  @override
  String get navSettings => '設定';

  @override
  String get navSettingsDesc => '言語、更新情報、このアプリについて';

  @override
  String get quoteShuffle => '別の一文';

  @override
  String get translationTitle => '翻訳機能';

  @override
  String get translationSubtitle => '言語ペアごとの翻訳と翻訳プロバイダーを個別に制御します。';

  @override
  String get translationServiceLabel => '翻訳サービス';

  @override
  String get translationProvider => '翻訳プロバイダー';

  @override
  String get providerAuto => '自動';

  @override
  String get providerAutoDesc => 'Google 辞書、Google gtx、MyMemory の順にフォールバック';

  @override
  String get providerGoogleDict => 'Google 辞書';

  @override
  String get providerGoogleDictDesc => 'clients5 Google 辞書エンドポイント';

  @override
  String get providerGoogleGtx => 'Google gtx';

  @override
  String get providerGoogleGtxDesc => 'translate.googleapis.com gtx エンドポイント';

  @override
  String get providerMyMemory => 'MyMemory';

  @override
  String get providerMyMemoryDesc => '無料の翻訳メモリ（1日の割り当てあり）';

  @override
  String get providerLlm => 'LLM（DeepSeek）';

  @override
  String get providerLlmDesc => 'DeepSeek による翻訳。メッセージ本文は同サービスに送信されます';

  @override
  String get pairEnZh => '英語・中国語';

  @override
  String get pairEnJa => '英語・日本語';

  @override
  String get pairEnKo => '英語・韓国語';

  @override
  String get pairZhJa => '中国語・日本語';

  @override
  String get pairZhKo => '中国語・韓国語';

  @override
  String get pairJaKo => '日本語・韓国語';

  @override
  String get pairLightAvailable => 'サービス';

  @override
  String get pairLightEnabled => '有効';

  @override
  String get pairUpdated => '翻訳スイッチを更新しました。';

  @override
  String get providerUpdated => '翻訳プロバイダーを更新しました。';

  @override
  String get interopTitle => '連携機能';

  @override
  String get interopSubtitle => 'サービスの状態、QQ ログイン、チャンネル連携スイッチ。';

  @override
  String get napcatLabel => 'NapCat サービス';

  @override
  String get napcatRunning => '稼働中';

  @override
  String get napcatStopped => '停止中';

  @override
  String get napcatStart => 'NapCat の起動を試みる';

  @override
  String get napcatAlreadyRunning => 'NapCat はすでに稼働しています。';

  @override
  String get napcatStarted => 'NapCat を起動しました。';

  @override
  String get napcatStartFailed => 'NapCat を起動できませんでした。';

  @override
  String get linuxQqLabel => 'Linux QQ';

  @override
  String get qqOnline => 'オンライン';

  @override
  String get qqOffline => 'オフライン';

  @override
  String get qqLoginTry => 'Linux QQ ログインを試みる';

  @override
  String get qqQrOpen => 'QQ QR ログインページを開く';

  @override
  String get qqLoginSuccess => 'Linux QQ にログインしました。';

  @override
  String get qqLoginFailed => 'Linux QQ のログインに失敗しました。QR ログインページを開けます。';

  @override
  String get qqLoginAlreadyOnline => 'Linux QQ はすでにオンラインです。';

  @override
  String get qrOpening => 'QR ログインページを開いています…';

  @override
  String get qrCreateFailed => 'QR ログインリンクを作成できませんでした。';

  @override
  String get qqDiscordLabel => 'QQ-Discord 連携';

  @override
  String get qqDiscordDesc => 'QQ グループと Discord チャンネル間の双方向転送';

  @override
  String get discordInterconnectLabel => 'Discord 言語チャンネル連携';

  @override
  String get discordInterconnectDesc => 'Discord の各言語チャンネル間の転送';

  @override
  String get interopUpdated => '連携スイッチを更新しました。';

  @override
  String get qqStatusUnknown => '状態不明';

  @override
  String get octoberTitle => '十月（Shiyue）';

  @override
  String get octoberSubtitle => 'AI 行政サービスの状態とスイッチ。';

  @override
  String get octoberAvailable => '利用可能';

  @override
  String get octoberUnavailable => '利用不可';

  @override
  String get octoberCitizen => '応答サービス';

  @override
  String get octoberDailyTimer => '日次パイプライン';

  @override
  String get octoberToggleOn => 'Shiyue を有効化';

  @override
  String get octoberToggleOff => 'Shiyue を一時停止';

  @override
  String get octoberOwnerHint => '十月のスイッチと監視リストを変更できるのは特定のユーザーのみです。';

  @override
  String get octoberUpdatedOn => 'Shiyue を有効化しました。';

  @override
  String get octoberUpdatedOff => 'Shiyue を一時停止しました。';

  @override
  String get octoberToggleFailed => 'Shiyue の状態を変更できませんでした。';

  @override
  String get active => '稼働中';

  @override
  String get inactive => '停止中';

  @override
  String get enabled => '有効';

  @override
  String get disabled => '無効';

  @override
  String get settingsTitle => '設定';

  @override
  String get settingsSubtitle => '言語、サーバー更新、このアプリについて。';

  @override
  String get languageSection => '表示言語';

  @override
  String get languageSystem => 'システムに従う';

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
  String get renewalSection => 'サーバー更新';

  @override
  String get renewalExpiry => '有効期限';

  @override
  String get renewalAmountCny => '更新料金（人民元）';

  @override
  String get renewalAmountUsd => '更新料金（米ドル）';

  @override
  String get renewalPaid => '支払い状況';

  @override
  String get renewalNotSet => '未設定';

  @override
  String get renewalPaidYes => '支払い済み';

  @override
  String get renewalPaidNo => '未払い';

  @override
  String renewalRemaining(int days) {
    return '残り $days 日';
  }

  @override
  String renewalExpired(int days) {
    return '期限切れから $days 日';
  }

  @override
  String get renewalDueToday => '本日が期限';

  @override
  String get renewalOwnerHint => '更新情報を編集できるのは指定ユーザーのみです。';

  @override
  String get renewalEditTitle => '更新情報を編集';

  @override
  String get renewalUpdated => '更新情報を保存しました。';

  @override
  String get renewalCnyHint => '人民元の金額';

  @override
  String get renewalUsdHint => '米ドルの金額';

  @override
  String get renewalDateLabel => '有効期限';

  @override
  String get renewalClearDate => '日付をクリア';

  @override
  String get renewalPaidUnset => '未設定';

  @override
  String get pickDate => '日付を選択';

  @override
  String get aboutSection => 'このアプリについて';

  @override
  String aboutVersion(String version) {
    return 'バージョン $version';
  }

  @override
  String get checkUpdate => '更新を確認';

  @override
  String get updateChecking => '更新を確認しています…';

  @override
  String get updateLatest => '最新バージョンです。';

  @override
  String updateAvailableTitle(String version) {
    return '新しいバージョン $version';
  }

  @override
  String get updateNotConfigured => '更新元がまだ設定されていません。';

  @override
  String get updateFailed => '更新を確認できませんでした。';

  @override
  String get updateNotesTitle => '更新内容';

  @override
  String updatePublished(String time) {
    return '公開日時：$time';
  }

  @override
  String get downloadUpdate => '更新をダウンロード';

  @override
  String get openRelease => 'リリースページを開く';

  @override
  String updateCurrentVersion(String version) {
    return '現在のバージョン：$version';
  }

  @override
  String updateLatestVersion(String version) {
    return '最新バージョン：$version';
  }

  @override
  String get releaseNotesEmpty => '更新内容はありません。';

  @override
  String get appDescription => 'Liao Discord コミュニティ向けの管理者コンソール';

  @override
  String get logout => 'サインアウト';

  @override
  String get logoutConfirmTitle => 'サインアウトしますか？';

  @override
  String get logoutConfirmContent => '再度 Discord でサインインする必要があります。';

  @override
  String get loggedOut => 'サインアウトしました。';

  @override
  String get updateForcedBadge => '強制アップデート';

  @override
  String get updateForcedNotice => 'この更新は必須です。キャンセルすると現在のバージョンを終了します。';

  @override
  String get octoberMaster => 'マスタースイッチ';

  @override
  String get octoberMasterDesc => '日次レポートと応答サービスを一括で有効/停止し、街監視スイッチも同期します';

  @override
  String get octoberTownWatch => '毎日の街監視';

  @override
  String get octoberTownWatchDesc => 'リスト内の街と市長の動向を毎日確認し、街の概要を送信します';

  @override
  String get octoberReport => '日次レポート';

  @override
  String get octoberReportDesc => '毎日データを収集し、レポートを生成・投稿します';

  @override
  String get octoberResponder => '応答サービス';

  @override
  String get octoberResponderDesc => 'Discord でメンバーの @ メンションに応答します';

  @override
  String get octoberEditTownList => '街監視リストを編集';

  @override
  String get octoberEditNationList => '日次レポートの国家リストを編集';

  @override
  String get octoberTownListHint => '1 行に 1 つの街名。毎日の街監視と街の概要に使用します。';

  @override
  String get octoberNationListHint =>
      '1 行に 1 つの国家名。日次レポートの EarthMC 国家データ収集と比較に使用します。';

  @override
  String octoberTownCount(int count) {
    return '監視中の街：$count 件';
  }

  @override
  String octoberNationCount(int count) {
    return '監視中の国家：$count 件';
  }

  @override
  String get octoberListUpdated => '監視リストを保存しました。';

  @override
  String get octoberSettingUpdated => '十月の設定を更新しました。';

  @override
  String get octoberListEmpty => 'リストは空にできません。';

  @override
  String octoberListTooMany(int max) {
    return 'リストは最大 $max 件です。';
  }

  @override
  String get octoberListInvalid => '無効なリスト項目：各項目は 64 文字以内で、制御文字を含めないでください。';

  @override
  String get octoberWaitingReport => '日次レポートを待機中';

  @override
  String get octoberListLabel => '監視リスト';

  @override
  String get octoberListOnePerLine => '1 行に 1 つの名前。空行と重複は自動的に無視されます。';

  @override
  String get octoberReportDependencyHint =>
      'マスタースイッチは日次レポート、応答サービス、街監視をまとめて有効/一時停止します。';

  @override
  String get octoberTownWatchDependencyHint =>
      'ヒント：毎日の街監視は日次レポートのパイプラインで実行されます。日次レポートをオフにすると実行されません。';
}
