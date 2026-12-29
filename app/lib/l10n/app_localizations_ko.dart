// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get appName => 'Liao Administrative System';

  @override
  String get appRole => '관리자 콘솔';

  @override
  String get loading => '불러오는 중…';

  @override
  String get retry => '다시 시도';

  @override
  String get refresh => '새로고침';

  @override
  String get cancel => '취소';

  @override
  String get confirm => '확인';

  @override
  String get save => '저장';

  @override
  String get edit => '편집';

  @override
  String get close => '닫기';

  @override
  String get operationFailed => '작업에 실패했습니다. 다시 시도해 주세요.';

  @override
  String get networkError => '네트워크 오류입니다. 연결을 확인한 후 다시 시도해 주세요.';

  @override
  String get sessionExpired => '세션이 만료되었습니다. 다시 로그인해 주세요.';

  @override
  String get ownerOnly => '지정된 사용자만 이 작업을 할 수 있습니다.';

  @override
  String get validationFailed => '입력한 데이터가 올바르지 않습니다.';

  @override
  String get emptyData => '데이터 없음';

  @override
  String get unknown => '알 수 없음';

  @override
  String get ownerBadge => '지정 사용자';

  @override
  String get loadingFailed => '불러오기 실패';

  @override
  String get statusOn => '켜짐';

  @override
  String get statusOff => '꺼짐';

  @override
  String get statusAvailable => '사용 가능';

  @override
  String get statusUnavailable => '사용 불가';

  @override
  String get loginTitle => 'Discord로 로그인';

  @override
  String get loginSubtitle => 'Discord 관리자 계정으로 계속하세요.';

  @override
  String get loginButton => 'Discord로 로그인';

  @override
  String get loginWaitingTitle => '브라우저 인증을 기다리는 중';

  @override
  String get loginWaitingSubtitle =>
      '브라우저에서 Discord에 로그인하고 요청을 승인하세요. 이 창은 자동으로 계속됩니다.';

  @override
  String get loginErrorTitle => '로그인 실패';

  @override
  String get loginBrowserOpenFailed => '브라우저를 열지 못했습니다. 다시 시도해 주세요.';

  @override
  String get permissionDeniedTitle => '죄송합니다. 권한이 없습니다';

  @override
  String get permissionDeniedSubtitle =>
      '이 계정은 지정된 Discord 서버에 없거나 필요한 역할이 없습니다. 이 창은 3초 후에 닫힙니다.';

  @override
  String homeWelcome(String name) {
    return '$name님, 환영합니다!';
  }

  @override
  String homeTime(String time) {
    return '현재 시간: $time';
  }

  @override
  String get serverLabel => '앱 서버';

  @override
  String get serverOnline => '온라인';

  @override
  String get serverOffline => '오프라인';

  @override
  String get serverStarting => '시작 중';

  @override
  String get serverStart => '서버 시작';

  @override
  String get serverTryStart => '시작 시도';

  @override
  String get serverStop => '서버 종료';

  @override
  String get serverAlreadyOnline => '서버가 이미 온라인입니다.';

  @override
  String get serverStarted => '서버를 시작했습니다.';

  @override
  String get serverStopped => '서버를 종료했습니다.';

  @override
  String get serverStartFailed => '서버를 시작하지 못했습니다.';

  @override
  String get serverStopFailed => '서버를 종료하지 못했습니다.';

  @override
  String get serverStopConfirmTitle => '서버를 종료할까요?';

  @override
  String get serverStopConfirmContent => '서버를 다시 시작할 때까지 관리자 콘솔을 사용할 수 없습니다.';

  @override
  String get navTranslation => '번역 기능';

  @override
  String get navTranslationDesc => '언어 쌍 스위치와 번역 제공자';

  @override
  String get navInterop => '연동 기능';

  @override
  String get navInteropDesc => 'NapCat, Linux QQ 및 채널 연동';

  @override
  String get navOctober => '시월 (Shiyue)';

  @override
  String get navOctoberDesc => 'AI 행정 서비스 상태와 스위치';

  @override
  String get navSettings => '설정';

  @override
  String get navSettingsDesc => '언어, 갱신 정보, 정보 및 업데이트';

  @override
  String get quoteShuffle => '다른 문장';

  @override
  String get translationTitle => '번역 기능';

  @override
  String get translationSubtitle => '언어 쌍별 번역과 번역 제공자를 개별적으로 제어합니다.';

  @override
  String get translationServiceLabel => '번역 서비스';

  @override
  String get translationProvider => '번역 제공자';

  @override
  String get providerAuto => '자동';

  @override
  String get providerAutoDesc => 'Google 사전, Google gtx, MyMemory 순서로 대체';

  @override
  String get providerGoogleDict => 'Google 사전';

  @override
  String get providerGoogleDictDesc => 'clients5 Google 사전 엔드포인트';

  @override
  String get providerGoogleGtx => 'Google gtx';

  @override
  String get providerGoogleGtxDesc => 'translate.googleapis.com gtx 엔드포인트';

  @override
  String get providerMyMemory => 'MyMemory';

  @override
  String get providerMyMemoryDesc => '무료 번역 메모리(일일 할당량 있음)';

  @override
  String get providerLlm => 'LLM (DeepSeek)';

  @override
  String get providerLlmDesc => 'DeepSeek 번역. 메시지 본문이 해당 서비스로 전송됩니다';

  @override
  String get pairEnZh => '영어 · 중국어';

  @override
  String get pairEnJa => '영어 · 일본어';

  @override
  String get pairEnKo => '영어 · 한국어';

  @override
  String get pairZhJa => '중국어 · 일본어';

  @override
  String get pairZhKo => '중국어 · 한국어';

  @override
  String get pairJaKo => '일본어 · 한국어';

  @override
  String get pairLightAvailable => '서비스';

  @override
  String get pairLightEnabled => '활성화';

  @override
  String get pairUpdated => '번역 스위치를 업데이트했습니다.';

  @override
  String get providerUpdated => '번역 제공자를 업데이트했습니다.';

  @override
  String get interopTitle => '연동 기능';

  @override
  String get interopSubtitle => '서비스 상태, QQ 로그인, 채널 연동 스위치.';

  @override
  String get napcatLabel => 'NapCat 서비스';

  @override
  String get napcatRunning => '실행 중';

  @override
  String get napcatStopped => '중지됨';

  @override
  String get napcatStart => 'NapCat 시작 시도';

  @override
  String get napcatAlreadyRunning => 'NapCat이 이미 실행 중입니다.';

  @override
  String get napcatStarted => 'NapCat을 시작했습니다.';

  @override
  String get napcatStartFailed => 'NapCat을 시작하지 못했습니다.';

  @override
  String get linuxQqLabel => 'Linux QQ';

  @override
  String get qqOnline => '온라인';

  @override
  String get qqOffline => '오프라인';

  @override
  String get qqLoginTry => 'Linux QQ 로그인 시도';

  @override
  String get qqQrOpen => 'QQ QR 로그인 페이지 열기';

  @override
  String get qqLoginSuccess => 'Linux QQ에 로그인했습니다.';

  @override
  String get qqLoginFailed => 'Linux QQ 로그인에 실패했습니다. QR 로그인 페이지를 열 수 있습니다.';

  @override
  String get qqLoginAlreadyOnline => 'Linux QQ가 이미 온라인입니다.';

  @override
  String get qrOpening => 'QR 로그인 페이지를 여는 중…';

  @override
  String get qrCreateFailed => 'QR 로그인 링크를 만들지 못했습니다.';

  @override
  String get qqDiscordLabel => 'QQ-Discord 연동';

  @override
  String get qqDiscordDesc => 'QQ 그룹과 Discord 채널 간 양방향 전달';

  @override
  String get discordInterconnectLabel => 'Discord 언어 채널 연동';

  @override
  String get discordInterconnectDesc => 'Discord 언어 채널 간 메시지 전달';

  @override
  String get interopUpdated => '연동 스위치를 업데이트했습니다.';

  @override
  String get qqStatusUnknown => '알 수 없는 상태';

  @override
  String get octoberTitle => '시월 (Shiyue)';

  @override
  String get octoberSubtitle => 'AI 행정 서비스 상태와 스위치.';

  @override
  String get octoberAvailable => '사용 가능';

  @override
  String get octoberUnavailable => '사용 불가';

  @override
  String get octoberCitizen => '응답 서비스';

  @override
  String get octoberDailyTimer => '일일 파이프라인';

  @override
  String get octoberToggleOn => 'Shiyue 활성화';

  @override
  String get octoberToggleOff => 'Shiyue 일시 중지';

  @override
  String get octoberOwnerHint => '지정된 사용자만 Shiyue를 켜거나 끌 수 있습니다.';

  @override
  String get octoberUpdatedOn => 'Shiyue를 활성화했습니다.';

  @override
  String get octoberUpdatedOff => 'Shiyue를 일시 중지했습니다.';

  @override
  String get octoberToggleFailed => 'Shiyue 상태를 변경하지 못했습니다.';

  @override
  String get active => '활성';

  @override
  String get inactive => '비활성';

  @override
  String get enabled => '활성화됨';

  @override
  String get disabled => '비활성화됨';

  @override
  String get settingsTitle => '설정';

  @override
  String get settingsSubtitle => '언어, 서버 갱신 및 정보.';

  @override
  String get languageSection => '인터페이스 언어';

  @override
  String get languageSystem => '시스템 설정 따르기';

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
  String get renewalSection => '서버 갱신';

  @override
  String get renewalExpiry => '만료일';

  @override
  String get renewalAmountCny => '갱신 금액(CNY)';

  @override
  String get renewalAmountUsd => '갱신 금액(USD)';

  @override
  String get renewalPaid => '갱신 상태';

  @override
  String get renewalNotSet => '설정되지 않음';

  @override
  String get renewalPaidYes => '납부 완료';

  @override
  String get renewalPaidNo => '미납';

  @override
  String renewalRemaining(int days) {
    return '$days일 남음';
  }

  @override
  String renewalExpired(int days) {
    return '$days일 경과';
  }

  @override
  String get renewalDueToday => '오늘 만료';

  @override
  String get renewalOwnerHint => '지정된 사용자만 갱신 정보를 수정할 수 있습니다.';

  @override
  String get renewalEditTitle => '갱신 정보 편집';

  @override
  String get renewalUpdated => '갱신 정보를 저장했습니다.';

  @override
  String get renewalCnyHint => '위안화 금액';

  @override
  String get renewalUsdHint => '달러 금액';

  @override
  String get renewalDateLabel => '만료일';

  @override
  String get renewalClearDate => '날짜 지우기';

  @override
  String get renewalPaidUnset => '설정되지 않음';

  @override
  String get pickDate => '날짜 선택';

  @override
  String get aboutSection => '정보';

  @override
  String aboutVersion(String version) {
    return '버전 $version';
  }

  @override
  String get checkUpdate => '업데이트 확인';

  @override
  String get updateChecking => '업데이트 확인 중…';

  @override
  String get updateLatest => '최신 버전입니다.';

  @override
  String updateAvailableTitle(String version) {
    return '새 버전 $version';
  }

  @override
  String get updateNotConfigured => '업데이트 소스가 아직 설정되지 않았습니다.';

  @override
  String get updateFailed => '업데이트를 확인하지 못했습니다.';

  @override
  String get updateNotesTitle => '업데이트 내용';

  @override
  String updatePublished(String time) {
    return '게시 시간: $time';
  }

  @override
  String get downloadUpdate => '업데이트 다운로드';

  @override
  String get openRelease => '릴리스 페이지 열기';

  @override
  String updateCurrentVersion(String version) {
    return '현재 버전: $version';
  }

  @override
  String updateLatestVersion(String version) {
    return '최신 버전: $version';
  }

  @override
  String get releaseNotesEmpty => '업데이트 내용이 없습니다.';

  @override
  String get appDescription => 'Liao Discord 커뮤니티용 관리자 콘솔';

  @override
  String get logout => '로그아웃';

  @override
  String get logoutConfirmTitle => '로그아웃할까요?';

  @override
  String get logoutConfirmContent => '다시 Discord로 로그인해야 합니다.';

  @override
  String get loggedOut => '로그아웃했습니다.';
}
