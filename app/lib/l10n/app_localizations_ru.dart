// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appName => 'Liao Administrative System';

  @override
  String get appRole => 'Консоль администратора';

  @override
  String get loading => 'Загрузка…';

  @override
  String get retry => 'Повторить';

  @override
  String get refresh => 'Обновить';

  @override
  String get cancel => 'Отмена';

  @override
  String get confirm => 'Подтвердить';

  @override
  String get save => 'Сохранить';

  @override
  String get edit => 'Изменить';

  @override
  String get close => 'Закрыть';

  @override
  String get operationFailed =>
      'Не удалось выполнить операцию. Повторите попытку.';

  @override
  String get networkError =>
      'Ошибка сети. Проверьте подключение и повторите попытку.';

  @override
  String get sessionExpired => 'Сессия истекла. Войдите снова.';

  @override
  String get ownerOnly =>
      'Это действие доступно только указанному пользователю.';

  @override
  String get validationFailed => 'Введены неверные данные.';

  @override
  String get emptyData => 'Нет данных';

  @override
  String get unknown => 'Неизвестно';

  @override
  String get ownerBadge => 'Указанный пользователь';

  @override
  String get loadingFailed => 'Ошибка загрузки';

  @override
  String get statusOn => 'Вкл.';

  @override
  String get statusOff => 'Выкл.';

  @override
  String get statusAvailable => 'Доступно';

  @override
  String get statusUnavailable => 'Недоступно';

  @override
  String get loginTitle => 'Вход через Discord';

  @override
  String get loginSubtitle =>
      'Продолжите с учётной записью администратора Discord.';

  @override
  String get loginButton => 'Войти через Discord';

  @override
  String get loginWaitingTitle => 'Ожидание подтверждения в браузере';

  @override
  String get loginWaitingSubtitle =>
      'Войдите в Discord в браузере и подтвердите запрос. Это окно продолжит работу автоматически.';

  @override
  String get loginErrorTitle => 'Ошибка входа';

  @override
  String get loginBrowserOpenFailed =>
      'Не удалось открыть браузер. Повторите попытку.';

  @override
  String get permissionDeniedTitle => 'Извините, у вас нет прав';

  @override
  String get permissionDeniedSubtitle =>
      'Эта учётная запись не состоит в указанном сервере Discord или не имеет нужной роли. Окно закроется через 3 секунды.';

  @override
  String homeWelcome(String name) {
    return 'Добро пожаловать, $name!';
  }

  @override
  String homeTime(String time) {
    return 'Текущее время: $time';
  }

  @override
  String get serverLabel => 'Сервер приложения';

  @override
  String get serverOnline => 'Онлайн';

  @override
  String get serverOffline => 'Офлайн';

  @override
  String get serverStarting => 'Запуск';

  @override
  String get serverStart => 'Запустить сервер';

  @override
  String get serverTryStart => 'Попробовать запустить';

  @override
  String get serverStop => 'Остановить сервер';

  @override
  String get serverAlreadyOnline => 'Сервер уже онлайн.';

  @override
  String get serverStarted => 'Сервер запущен.';

  @override
  String get serverStopped => 'Сервер остановлен.';

  @override
  String get serverStartFailed => 'Не удалось запустить сервер.';

  @override
  String get serverStopFailed => 'Не удалось остановить сервер.';

  @override
  String get serverStopConfirmTitle => 'Остановить сервер?';

  @override
  String get serverStopConfirmContent =>
      'Консоль администратора будет недоступна до следующего запуска.';

  @override
  String get navTranslation => 'Перевод';

  @override
  String get navTranslationDesc =>
      'Переключатели языковых пар и службы перевода';

  @override
  String get navInterop => 'Взаимосвязь';

  @override
  String get navInteropDesc => 'NapCat, Linux QQ и связь каналов';

  @override
  String get navOctober => 'Шиюэ (Октябрь)';

  @override
  String get navOctoberDesc => 'Статус и переключатель ИИ-админслужбы';

  @override
  String get navSettings => 'Настройки';

  @override
  String get navSettingsDesc => 'Язык, продление, сведения и обновления';

  @override
  String get quoteShuffle => 'Другая цитата';

  @override
  String get translationTitle => 'Перевод';

  @override
  String get translationSubtitle =>
      'Управляйте каждой языковой парой и службой перевода отдельно.';

  @override
  String get translationServiceLabel => 'Служба перевода';

  @override
  String get translationProvider => 'Служба перевода';

  @override
  String get providerAuto => 'Авто';

  @override
  String get providerAutoDesc =>
      'Порядок: Google Словарь, Google gtx, MyMemory';

  @override
  String get providerGoogleDict => 'Google Словарь';

  @override
  String get providerGoogleDictDesc => 'Конечная точка словаря clients5 Google';

  @override
  String get providerGoogleGtx => 'Google gtx';

  @override
  String get providerGoogleGtxDesc =>
      'Конечная точка gtx на translate.googleapis.com';

  @override
  String get providerMyMemory => 'MyMemory';

  @override
  String get providerMyMemoryDesc =>
      'Бесплатная память переводов с дневной квотой';

  @override
  String get providerLlm => 'LLM (DeepSeek)';

  @override
  String get providerLlmDesc =>
      'Перевод DeepSeek; текст сообщения отправляется этому поставщику';

  @override
  String get pairEnZh => 'Английский · Китайский';

  @override
  String get pairEnJa => 'Английский · Японский';

  @override
  String get pairEnKo => 'Английский · Корейский';

  @override
  String get pairZhJa => 'Китайский · Японский';

  @override
  String get pairZhKo => 'Китайский · Корейский';

  @override
  String get pairJaKo => 'Японский · Корейский';

  @override
  String get pairLightAvailable => 'Служба';

  @override
  String get pairLightEnabled => 'Вкл.';

  @override
  String get pairUpdated => 'Переключатель перевода обновлён.';

  @override
  String get providerUpdated => 'Служба перевода обновлена.';

  @override
  String get interopTitle => 'Взаимосвязь';

  @override
  String get interopSubtitle =>
      'Статус служб, вход QQ и переключатели связи каналов.';

  @override
  String get napcatLabel => 'Служба NapCat';

  @override
  String get napcatRunning => 'Работает';

  @override
  String get napcatStopped => 'Не работает';

  @override
  String get napcatStart => 'Попробовать запустить NapCat';

  @override
  String get napcatAlreadyRunning => 'NapCat уже работает.';

  @override
  String get napcatStarted => 'NapCat запущен.';

  @override
  String get napcatStartFailed => 'Не удалось запустить NapCat.';

  @override
  String get linuxQqLabel => 'Linux QQ';

  @override
  String get qqOnline => 'Онлайн';

  @override
  String get qqOffline => 'Офлайн';

  @override
  String get qqLoginTry => 'Попробовать вход Linux QQ';

  @override
  String get qqQrOpen => 'Открыть страницу входа QQ по QR';

  @override
  String get qqLoginSuccess => 'Вход в Linux QQ выполнен.';

  @override
  String get qqLoginFailed =>
      'Не удалось войти в Linux QQ. Можно открыть страницу входа по QR.';

  @override
  String get qqLoginAlreadyOnline => 'Linux QQ уже онлайн.';

  @override
  String get qrOpening => 'Открытие страницы входа по QR…';

  @override
  String get qrCreateFailed => 'Не удалось создать ссылку для QR-входа.';

  @override
  String get qqDiscordLabel => 'Связь QQ-Discord';

  @override
  String get qqDiscordDesc =>
      'Двунаправленная пересылка между группой QQ и каналами Discord';

  @override
  String get discordInterconnectLabel => 'Связь языковых каналов Discord';

  @override
  String get discordInterconnectDesc =>
      'Пересылка сообщений между языковыми каналами Discord';

  @override
  String get interopUpdated => 'Переключатель связи обновлён.';

  @override
  String get qqStatusUnknown => 'Неизвестно';

  @override
  String get octoberTitle => 'Шиюэ (Октябрь)';

  @override
  String get octoberSubtitle => 'Статус и переключатель ИИ-админслужбы.';

  @override
  String get octoberAvailable => 'Доступно';

  @override
  String get octoberUnavailable => 'Недоступно';

  @override
  String get octoberCitizen => 'Служба ответов';

  @override
  String get octoberDailyTimer => 'Ежедневный конвейер';

  @override
  String get octoberToggleOn => 'Включить Shiyue';

  @override
  String get octoberToggleOff => 'Приостановить Shiyue';

  @override
  String get octoberOwnerHint =>
      'Менять переключатели и списки наблюдения Октября может только назначенный пользователь.';

  @override
  String get octoberUpdatedOn => 'Shiyue включён.';

  @override
  String get octoberUpdatedOff => 'Shiyue приостановлен.';

  @override
  String get octoberToggleFailed => 'Не удалось изменить состояние Shiyue.';

  @override
  String get active => 'Активно';

  @override
  String get inactive => 'Неактивно';

  @override
  String get enabled => 'Включено';

  @override
  String get disabled => 'Отключено';

  @override
  String get settingsTitle => 'Настройки';

  @override
  String get settingsSubtitle => 'Язык, продление сервера и сведения.';

  @override
  String get languageSection => 'Язык интерфейса';

  @override
  String get languageSystem => 'Как в системе';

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
  String get renewalSection => 'Продление сервера';

  @override
  String get renewalExpiry => 'Дата окончания';

  @override
  String get renewalAmountCny => 'Сумма продления (CNY)';

  @override
  String get renewalAmountUsd => 'Сумма продления (USD)';

  @override
  String get renewalPaid => 'Статус оплаты';

  @override
  String get renewalNotSet => 'Не задано';

  @override
  String get renewalPaidYes => 'Оплачено';

  @override
  String get renewalPaidNo => 'Не оплачено';

  @override
  String renewalRemaining(int days) {
    return 'Осталось дней: $days';
  }

  @override
  String renewalExpired(int days) {
    return 'Просрочено на $days дн.';
  }

  @override
  String get renewalDueToday => 'Срок сегодня';

  @override
  String get renewalOwnerHint =>
      'Редактировать данные о продлении может только указанный пользователь.';

  @override
  String get renewalEditTitle => 'Изменить данные о продлении';

  @override
  String get renewalUpdated => 'Данные о продлении сохранены.';

  @override
  String get renewalCnyHint => 'Сумма в CNY';

  @override
  String get renewalUsdHint => 'Сумма в USD';

  @override
  String get renewalDateLabel => 'Дата окончания';

  @override
  String get renewalClearDate => 'Очистить дату';

  @override
  String get renewalPaidUnset => 'Не задано';

  @override
  String get pickDate => 'Выбрать дату';

  @override
  String get aboutSection => 'О программе';

  @override
  String aboutVersion(String version) {
    return 'Версия $version';
  }

  @override
  String get checkUpdate => 'Проверить обновления';

  @override
  String get updateChecking => 'Проверка обновлений…';

  @override
  String get updateLatest => 'Установлена последняя версия.';

  @override
  String updateAvailableTitle(String version) {
    return 'Новая версия $version';
  }

  @override
  String get updateNotConfigured => 'Источник обновлений ещё не настроен.';

  @override
  String get updateFailed => 'Не удалось проверить обновления.';

  @override
  String get updateNotesTitle => 'Список изменений';

  @override
  String updatePublished(String time) {
    return 'Опубликовано: $time';
  }

  @override
  String get downloadUpdate => 'Скачать обновление';

  @override
  String get openRelease => 'Открыть страницу релиза';

  @override
  String updateCurrentVersion(String version) {
    return 'Текущая версия: $version';
  }

  @override
  String updateLatestVersion(String version) {
    return 'Последняя версия: $version';
  }

  @override
  String get releaseNotesEmpty => 'Нет списка изменений.';

  @override
  String get appDescription =>
      'Консоль администратора сообщества Liao в Discord';

  @override
  String get logout => 'Выйти';

  @override
  String get logoutConfirmTitle => 'Выйти?';

  @override
  String get logoutConfirmContent => 'Потребуется снова войти через Discord.';

  @override
  String get loggedOut => 'Вы вышли из системы.';

  @override
  String get updateForcedBadge => 'Обязательное обновление';

  @override
  String get updateForcedNotice =>
      'Это обновление обязательно. При отмене текущая версия приложения будет закрыта.';

  @override
  String get octoberMaster => 'Общий переключатель';

  @override
  String get octoberMasterDesc =>
      'Включить или приостановить ежедневный отчёт и службу ответов, синхронизируя переключатель наблюдения за городами';

  @override
  String get octoberTownWatch => 'Ежедневное наблюдение за городами';

  @override
  String get octoberTownWatchDesc =>
      'Ежедневно проверять города из списка и их мэров и отправлять сводку по городам';

  @override
  String get octoberReport => 'Ежедневный отчёт';

  @override
  String get octoberReportDesc =>
      'Собирать данные и создавать и публиковать ежедневный отчёт';

  @override
  String get octoberResponder => 'Служба ответов';

  @override
  String get octoberResponderDesc =>
      'Отвечать на @-упоминания участников в Discord';

  @override
  String get octoberEditTownList => 'Изменить список городов';

  @override
  String get octoberEditNationList => 'Изменить список стран для отчёта';

  @override
  String get octoberTownListHint =>
      'По одному названию города на строку. Используется для ежедневного наблюдения за городами и сводки.';

  @override
  String get octoberNationListHint =>
      'По одному названию страны на строку. Используется для сбора и сравнения данных EarthMC в ежедневном отчёте.';

  @override
  String octoberTownCount(int count) {
    return 'Наблюдение за городами: $count';
  }

  @override
  String octoberNationCount(int count) {
    return 'Наблюдение за странами: $count';
  }

  @override
  String get octoberListUpdated => 'Список наблюдения сохранён.';

  @override
  String get octoberSettingUpdated => 'Настройки Октября обновлены.';

  @override
  String get octoberListEmpty => 'Список не может быть пустым.';

  @override
  String octoberListTooMany(int max) {
    return 'Список может содержать не более $max пунктов.';
  }

  @override
  String get octoberListInvalid =>
      'Недопустимый пункт списка: каждый пункт должен быть не длиннее 64 символов и не содержать управляющих символов.';

  @override
  String get octoberWaitingReport => 'Ожидание ежедневного отчёта';

  @override
  String get octoberListLabel => 'Список наблюдения';

  @override
  String get octoberListOnePerLine =>
      'По одному названию на строку; пустые строки и дубликаты игнорируются.';

  @override
  String get octoberReportDependencyHint =>
      'Общий переключатель одновременно включает или приостанавливает ежедневный отчёт, службу ответов и наблюдение за городами.';

  @override
  String get octoberTownWatchDependencyHint =>
      'Примечание: ежедневное наблюдение за городами выполняется в рамках ежедневного отчёта и не запускается, когда отчёт отключён.';
}
