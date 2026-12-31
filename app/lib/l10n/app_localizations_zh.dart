// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appName => 'Liao Administrative System';

  @override
  String get appRole => '管理员端';

  @override
  String get loading => '加载中…';

  @override
  String get retry => '重试';

  @override
  String get refresh => '刷新';

  @override
  String get cancel => '取消';

  @override
  String get confirm => '确认';

  @override
  String get save => '保存';

  @override
  String get edit => '编辑';

  @override
  String get close => '关闭';

  @override
  String get operationFailed => '操作失败，请稍后重试。';

  @override
  String get networkError => '网络连接失败，请检查网络后重试。';

  @override
  String get sessionExpired => '登录已过期，请重新登录。';

  @override
  String get ownerOnly => '只有特定用户可以执行此操作。';

  @override
  String get validationFailed => '输入内容无效。';

  @override
  String get emptyData => '暂无数据';

  @override
  String get unknown => '未知';

  @override
  String get ownerBadge => '特定用户';

  @override
  String get loadingFailed => '加载失败';

  @override
  String get statusOn => '已开启';

  @override
  String get statusOff => '已关闭';

  @override
  String get statusAvailable => '服务可用';

  @override
  String get statusUnavailable => '服务不可用';

  @override
  String get loginTitle => '使用 Discord 登录';

  @override
  String get loginSubtitle => '使用你的 Discord 管理员账号继续。';

  @override
  String get loginButton => '使用 Discord 登录';

  @override
  String get loginWaitingTitle => '等待浏览器完成授权';

  @override
  String get loginWaitingSubtitle => '请在浏览器中登录 Discord 并同意授权，本窗口会自动继续。';

  @override
  String get loginErrorTitle => '登录失败';

  @override
  String get loginBrowserOpenFailed => '无法打开浏览器，请稍后重试。';

  @override
  String get permissionDeniedTitle => '很抱歉，您暂无权限';

  @override
  String get permissionDeniedSubtitle =>
      '该账号不在指定 Discord 群组中，或没有所需身份组。窗口将在 3 秒后关闭。';

  @override
  String homeWelcome(String name) {
    return '欢迎你$name！';
  }

  @override
  String homeTime(String time) {
    return '当前时间为$time';
  }

  @override
  String get serverLabel => 'APP 服务器';

  @override
  String get serverOnline => '在线';

  @override
  String get serverOffline => '离线';

  @override
  String get serverStarting => '启动中';

  @override
  String get serverStart => '启动服务器';

  @override
  String get serverTryStart => '尝试开启';

  @override
  String get serverStop => '关闭服务器';

  @override
  String get serverAlreadyOnline => '服务器已在线。';

  @override
  String get serverStarted => '服务器已启动。';

  @override
  String get serverStopped => '服务器已关闭。';

  @override
  String get serverStartFailed => '服务器启动失败。';

  @override
  String get serverStopFailed => '服务器关闭失败。';

  @override
  String get serverStopConfirmTitle => '关闭服务器？';

  @override
  String get serverStopConfirmContent => '关闭后管理员端将暂时不可用，直到再次启动。';

  @override
  String get navTranslation => '翻译功能';

  @override
  String get navTranslationDesc => '语言对开关与翻译方案';

  @override
  String get navInterop => '互通功能';

  @override
  String get navInteropDesc => 'NapCat、Linux QQ 与频道互通';

  @override
  String get navOctober => '十月（Shiyue）';

  @override
  String get navOctoberDesc => 'AI 行政服务状态与开关';

  @override
  String get navSettings => '设置';

  @override
  String get navSettingsDesc => '语言、续费信息、关于与更新';

  @override
  String get quoteShuffle => '换一句';

  @override
  String get translationTitle => '翻译功能';

  @override
  String get translationSubtitle => '独立控制每个语言对的翻译与翻译方案。';

  @override
  String get translationServiceLabel => '翻译服务';

  @override
  String get translationProvider => '翻译方案';

  @override
  String get providerAuto => '自动';

  @override
  String get providerAutoDesc => 'Google 词典、Google gtx、MyMemory 依次回退';

  @override
  String get providerGoogleDict => 'Google 词典';

  @override
  String get providerGoogleDictDesc => 'clients5 Google 词典接口';

  @override
  String get providerGoogleGtx => 'Google gtx';

  @override
  String get providerGoogleGtxDesc => 'translate.googleapis.com gtx 接口';

  @override
  String get providerMyMemory => 'MyMemory';

  @override
  String get providerMyMemoryDesc => '免费翻译记忆库，每日有配额';

  @override
  String get providerLlm => 'LLM（DeepSeek）';

  @override
  String get providerLlmDesc => '由 DeepSeek 提供翻译；消息正文会发送给该服务商';

  @override
  String get pairEnZh => '英中互译';

  @override
  String get pairEnJa => '英日互译';

  @override
  String get pairEnKo => '英韩互译';

  @override
  String get pairZhJa => '中日互译';

  @override
  String get pairZhKo => '中韩互译';

  @override
  String get pairJaKo => '日韩互译';

  @override
  String get pairLightAvailable => '服务可用';

  @override
  String get pairLightEnabled => '是否开启';

  @override
  String get pairUpdated => '翻译开关已更新。';

  @override
  String get providerUpdated => '翻译方案已更新。';

  @override
  String get interopTitle => '互通功能';

  @override
  String get interopSubtitle => '服务状态、QQ 登录与频道互通开关。';

  @override
  String get napcatLabel => 'NapCat 服务';

  @override
  String get napcatRunning => '运行中';

  @override
  String get napcatStopped => '未运行';

  @override
  String get napcatStart => '尝试开启 NapCat';

  @override
  String get napcatAlreadyRunning => 'NapCat 已在运行。';

  @override
  String get napcatStarted => 'NapCat 已启动。';

  @override
  String get napcatStartFailed => 'NapCat 启动失败。';

  @override
  String get linuxQqLabel => 'Linux QQ';

  @override
  String get qqOnline => '在线';

  @override
  String get qqOffline => '离线';

  @override
  String get qqLoginTry => '尝试登录 Linux QQ';

  @override
  String get qqQrOpen => '打开 QQ 扫码登录页';

  @override
  String get qqLoginSuccess => 'Linux QQ 登录成功。';

  @override
  String get qqLoginFailed => 'Linux QQ 登录尝试失败，可打开扫码登录页。';

  @override
  String get qqLoginAlreadyOnline => 'Linux QQ 已在线。';

  @override
  String get qrOpening => '正在打开扫码登录页面…';

  @override
  String get qrCreateFailed => '获取扫码登录链接失败。';

  @override
  String get qqDiscordLabel => 'QQ-Discord 互通';

  @override
  String get qqDiscordDesc => 'QQ 群与 Discord 频道之间的双向转发';

  @override
  String get discordInterconnectLabel => 'Discord 语言频道互通';

  @override
  String get discordInterconnectDesc => 'Discord 各语言频道之间的互相转发';

  @override
  String get interopUpdated => '互通开关已更新。';

  @override
  String get qqStatusUnknown => '未知状态';

  @override
  String get octoberTitle => '十月（Shiyue）';

  @override
  String get octoberSubtitle => 'AI 行政服务状态与开关。';

  @override
  String get octoberAvailable => '可用';

  @override
  String get octoberUnavailable => '不可用';

  @override
  String get octoberCitizen => '应答服务';

  @override
  String get octoberDailyTimer => '每日流水线';

  @override
  String get octoberToggleOn => '启用十月';

  @override
  String get octoberToggleOff => '暂停十月';

  @override
  String get octoberOwnerHint => '仅特定用户可以修改十月开关与监视名单。';

  @override
  String get octoberUpdatedOn => '十月已启用。';

  @override
  String get octoberUpdatedOff => '十月已暂停。';

  @override
  String get octoberToggleFailed => '切换十月状态失败。';

  @override
  String get active => '活跃';

  @override
  String get inactive => '未运行';

  @override
  String get enabled => '已启用';

  @override
  String get disabled => '已停用';

  @override
  String get settingsTitle => '设置';

  @override
  String get settingsSubtitle => '本地化、服务器续费与关于。';

  @override
  String get languageSection => '界面语言';

  @override
  String get languageSystem => '跟随系统';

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
  String get renewalSection => '服务器续费';

  @override
  String get renewalExpiry => '到期日期';

  @override
  String get renewalAmountCny => '续费金额（人民币）';

  @override
  String get renewalAmountUsd => '续费金额（美元）';

  @override
  String get renewalPaid => '续费状态';

  @override
  String get renewalNotSet => '未设置';

  @override
  String get renewalPaidYes => '已缴清';

  @override
  String get renewalPaidNo => '未缴清';

  @override
  String renewalRemaining(int days) {
    return '剩余 $days 天';
  }

  @override
  String renewalExpired(int days) {
    return '已过期 $days 天';
  }

  @override
  String get renewalDueToday => '今天到期';

  @override
  String get renewalOwnerHint => '仅特定用户可以修改续费信息。';

  @override
  String get renewalEditTitle => '编辑续费信息';

  @override
  String get renewalUpdated => '续费信息已保存。';

  @override
  String get renewalCnyHint => '人民币金额';

  @override
  String get renewalUsdHint => '美元金额';

  @override
  String get renewalDateLabel => '到期日期';

  @override
  String get renewalClearDate => '清空日期';

  @override
  String get renewalPaidUnset => '未设置';

  @override
  String get pickDate => '选择日期';

  @override
  String get aboutSection => '关于';

  @override
  String aboutVersion(String version) {
    return '版本 $version';
  }

  @override
  String get checkUpdate => '检查更新';

  @override
  String get updateChecking => '正在检查更新…';

  @override
  String get updateLatest => '已是最新版本。';

  @override
  String updateAvailableTitle(String version) {
    return '发现新版本 $version';
  }

  @override
  String get updateNotConfigured => '更新源尚未配置。';

  @override
  String get updateFailed => '检查更新失败。';

  @override
  String get updateNotesTitle => '更新内容';

  @override
  String updatePublished(String time) {
    return '发布时间：$time';
  }

  @override
  String get downloadUpdate => '下载更新';

  @override
  String get openRelease => '打开 Release 页面';

  @override
  String updateCurrentVersion(String version) {
    return '当前版本：$version';
  }

  @override
  String updateLatestVersion(String version) {
    return '最新版本：$version';
  }

  @override
  String get releaseNotesEmpty => '暂无更新说明。';

  @override
  String get appDescription => '面向 Liao Discord 社区的管理员端';

  @override
  String get logout => '退出登录';

  @override
  String get logoutConfirmTitle => '退出登录？';

  @override
  String get logoutConfirmContent => '退出后需要重新使用 Discord 授权登录。';

  @override
  String get loggedOut => '已退出登录。';

  @override
  String get updateForcedBadge => '强制更新';

  @override
  String get updateForcedNotice => '本次更新为强制更新。点击取消将退出当前版本。';

  @override
  String get octoberMaster => '总开关';

  @override
  String get octoberMasterDesc => '一键启用或暂停每日报告与应答服务，并同步城镇监视开关';

  @override
  String get octoberTownWatch => '每日城镇监视';

  @override
  String get octoberTownWatchDesc => '每日检查名单中的城镇与市长动态，并发送城镇简报';

  @override
  String get octoberReport => '每日报告';

  @override
  String get octoberReportDesc => '每日采集数据并生成、发布报告';

  @override
  String get octoberResponder => '应答服务';

  @override
  String get octoberResponderDesc => '在 Discord 中应答成员的 @ 提及';

  @override
  String get octoberEditTownList => '编辑城镇监视名单';

  @override
  String get octoberEditNationList => '编辑每日报告国家名单';

  @override
  String get octoberTownListHint => '每行一个城镇名。用于每日城镇监视与城镇简报。';

  @override
  String get octoberNationListHint => '每行一个国家名。用于每日报告中的 EarthMC 国家数据采集与对比。';

  @override
  String octoberTownCount(int count) {
    return '监视 $count 座城镇';
  }

  @override
  String octoberNationCount(int count) {
    return '监视 $count 个国家';
  }

  @override
  String get octoberListUpdated => '监视名单已保存。';

  @override
  String get octoberSettingUpdated => '十月设置已更新。';

  @override
  String get octoberListEmpty => '名单不能为空。';

  @override
  String octoberListTooMany(int max) {
    return '名单最多支持 $max 项。';
  }

  @override
  String get octoberListInvalid => '名单项无效：每项不能超过 64 个字符，也不能包含控制字符。';

  @override
  String get octoberWaitingReport => '等待每日报告';

  @override
  String get octoberListLabel => '监视名单';

  @override
  String get octoberListOnePerLine => '每行一个名称；空行和重复项会被自动忽略。';

  @override
  String get octoberReportDependencyHint => '总开关会同步启用/暂停每日报告、应答服务和城镇监视。';

  @override
  String get octoberTownWatchDependencyHint =>
      '提示：每日城镇监视随每日报告流水线运行；关闭每日报告后它不会执行。';
}
