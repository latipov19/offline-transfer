// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get back => 'Назад';

  @override
  String get cancel => 'Отмена';

  @override
  String get done => 'Готово';

  @override
  String get open => 'Открыть';

  @override
  String get settings => 'Настройки';

  @override
  String get notNow => 'Не сейчас';

  @override
  String get openSettings => 'Открыть настройки';

  @override
  String createdBy(String name) {
    return 'Создано автором $name';
  }

  @override
  String get introTagline => 'Что угодно. На полной скорости.';

  @override
  String get homeStatus => 'Готово · интернет не нужен';

  @override
  String get homeHeadline => 'Делитесь чем угодно.\nНа полной скорости.';

  @override
  String get homeSubtitle =>
      'Напрямую по Wi-Fi Direct. С шифрованием, проверкой и без ограничений по размеру.';

  @override
  String get send => 'Отправить';

  @override
  String get sendHint => 'Выберите файлы и отсканируйте код получателя';

  @override
  String get receive => 'Получить';

  @override
  String get receiveHint => 'Покажите код отправляющему устройству';

  @override
  String get recent => 'Недавние';

  @override
  String get transferHistory => 'История передач';

  @override
  String get historyEmptyShort => 'Пока ничего не отправлено и не получено';

  @override
  String get pillVerified => 'Проверка SHA-256';

  @override
  String get pillResume => 'Докачка после обрыва';

  @override
  String get pillNoInternet => 'Без интернета';

  @override
  String get pillCodeRefresh => 'Код обновляется сам';

  @override
  String get permissionsNeeded =>
      'Чтобы найти другое устройство, нужен доступ к устройствам поблизости, Bluetooth и Wi-Fi';

  @override
  String get locationOff =>
      'Включите геолокацию, чтобы телефон мог найти устройства рядом';

  @override
  String get permissionsTitle => 'Нужны разрешения';

  @override
  String get permissionsMessage =>
      'Offline Transfer использует Bluetooth, Wi-Fi и камеру для сопряжения устройств. Включите их в настройках.';

  @override
  String get directionSent => 'Отправлено';

  @override
  String get directionReceived => 'Получено';

  @override
  String get sendEmptySubtitle =>
      'Любой тип и размер. Файлы передаются напрямую, без предварительного копирования.';

  @override
  String fileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count файла',
      many: '$count файлов',
      few: '$count файла',
      one: '$count файл',
    );
    return '$_temp0';
  }

  @override
  String get chooseFiles => 'Выбрать файлы';

  @override
  String get add => 'Добавить';

  @override
  String get continueAction => 'Продолжить';

  @override
  String get whatSharing => 'Чем поделимся?';

  @override
  String get noSizeLimit =>
      'Видео, фото, приложения, архивы — без ограничений по размеру.';

  @override
  String get quickPick => 'Быстрый выбор';

  @override
  String get kindPhotos => 'Фото';

  @override
  String get kindVideos => 'Видео';

  @override
  String get kindMusic => 'Музыка';

  @override
  String get kindDocuments => 'Документы';

  @override
  String removeFile(String name) {
    return 'Убрать $name';
  }

  @override
  String andMore(int count) {
    return 'и ещё $count';
  }

  @override
  String skippedFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count файла не удалось прочитать, они пропущены',
      many: '$count файлов не удалось прочитать, они пропущены',
      few: '$count файла не удалось прочитать, они пропущены',
      one: '$count файл не удалось прочитать, он пропущен',
    );
    return '$_temp0';
  }

  @override
  String get pickerAndroidOnly => 'Выбор файлов доступен только на Android';

  @override
  String get pickerFailed => 'Не удалось открыть выбор файлов';

  @override
  String get scanTitle => 'Сканирование кода';

  @override
  String get scanHint => 'Наведите камеру на код на устройстве получателя';

  @override
  String get notOurCode => 'Это не код Offline Transfer';

  @override
  String get updateBoth =>
      'Для сопряжения обновите приложение на обоих устройствах';

  @override
  String get codeExpired =>
      'Код устарел. Обновите его на устройстве получателя.';

  @override
  String lookingFor(String name) {
    return 'Ищем $name…';
  }

  @override
  String foundConnecting(String name) {
    return '$name найден. Безопасное подключение…';
  }

  @override
  String get retrying => 'Повторное подключение…';

  @override
  String get unreachable =>
      'Не удалось связаться с получателем. Держите телефоны рядом и попробуйте снова.';

  @override
  String get discoveryFailed =>
      'Не удалось начать поиск. Проверьте Bluetooth и Wi-Fi.';

  @override
  String get connectionCancelled => 'Подключение отменено';

  @override
  String get connecting => 'Подключение';

  @override
  String get resumeChanged =>
      'Файл изменился, поэтому отправка начнётся заново';

  @override
  String get receiverName => 'Получатель';

  @override
  String get senderName => 'Отправитель';

  @override
  String get receiveSubtitle =>
      'Пусть отправитель отсканирует этот код. Файлы придут напрямую и в зашифрованном виде.';

  @override
  String get refreshCode => 'Обновить QR-код';

  @override
  String get preparingCode => 'Готовим защищённый код…';

  @override
  String get starting => 'Запуск…';

  @override
  String get waitingScan => 'Ждём, пока отправитель отсканирует код…';

  @override
  String get refreshingCode => 'Обновляем код…';

  @override
  String get pairingSecurely => 'Безопасное сопряжение…';

  @override
  String get startFailed =>
      'Не удалось запустить. Включите Bluetooth и Wi-Fi и обновите код.';

  @override
  String get visibleAs => 'Отправитель видит вас под этим именем';

  @override
  String get qrSemantics => 'QR-код для защищённого сопряжения';

  @override
  String get sending => 'Отправка';

  @override
  String get receiving => 'Получение';

  @override
  String get cancelTransfer => 'Отменить передачу';

  @override
  String get pause => 'Пауза';

  @override
  String get resume => 'Продолжить';

  @override
  String get sendingTo => 'Кому';

  @override
  String get receivingFrom => 'От кого';

  @override
  String get connected => 'Подключено';

  @override
  String get paused => 'На паузе';

  @override
  String get statusWaitingFiles => 'Ожидание файлов';

  @override
  String get statusPreparing => 'Подготовка';

  @override
  String get statusVerifying => 'Проверка SHA-256';

  @override
  String get statusEncrypted => 'Сквозное шифрование';

  @override
  String get statusRetrying => 'Переподключение, продолжаем с того же места…';

  @override
  String technicalDetails(String detail) {
    return 'Технические сведения: $detail';
  }

  @override
  String get waitingSender => 'Ожидание отправителя…';

  @override
  String get preparingFile => 'Подготовка…';

  @override
  String bytesOf(String done, String total) {
    return '$done из $total';
  }

  @override
  String ofTotal(String total) {
    return 'из $total';
  }

  @override
  String get speed => 'Скорость';

  @override
  String get timeLeft => 'Осталось';

  @override
  String get files => 'Файлы';

  @override
  String queuePosition(int index, int count) {
    return '$index из $count';
  }

  @override
  String get wifiOff => 'Wi-Fi выключен. Включите его для полной скорости.';

  @override
  String get wifiOffPeer =>
      'На другом телефоне выключен Wi-Fi. Включите его для полной скорости.';

  @override
  String get slowLink =>
      'Медленное соединение (Bluetooth). Включите Wi-Fi и держите телефоны рядом.';

  @override
  String get stopTitle => 'Остановить передачу?';

  @override
  String get stopMessage =>
      'Полученные данные сохранятся — при повторной отправке передача продолжится с того же места.';

  @override
  String get keepGoing => 'Продолжить';

  @override
  String get stop => 'Остановить';

  @override
  String get noAppToOpen => 'На телефоне нет приложения для файлов этого типа';

  @override
  String get openFailed => 'Не удалось открыть файл';

  @override
  String get complete => 'Готово';

  @override
  String get interrupted => 'Прервано';

  @override
  String receivedFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Получено $count файла',
      many: 'Получено $count файлов',
      few: 'Получено $count файла',
      one: 'Получен $count файл',
    );
    return '$_temp0';
  }

  @override
  String sentFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Отправлено $count файла',
      many: 'Отправлено $count файлов',
      few: 'Отправлено $count файла',
      one: 'Отправлен $count файл',
    );
    return '$_temp0';
  }

  @override
  String savedTo(String location) {
    return 'Проверено по SHA-256 и сохранено в $location.';
  }

  @override
  String get locationAppFolder => 'папку OfflineTransfer приложения';

  @override
  String deliveredTo(String name) {
    return 'Доставлено на $name и проверено по SHA-256.';
  }

  @override
  String get backHome => 'На главную';

  @override
  String get transferInterrupted => 'Передача прервана';

  @override
  String get transferStopped => 'Передача остановлена.';

  @override
  String savedResume(String size) {
    return 'Сохранено $size. Отправьте файл снова, чтобы продолжить с этого места.';
  }

  @override
  String get resumeLater =>
      'Продолжите в любой момент из истории — у получателя сохранится уже полученное.';

  @override
  String get fileSingle => 'Файл';

  @override
  String get connectionLostResume =>
      'Связь потеряна. Держите телефоны рядом и отправьте снова — передача продолжится с того же места.';

  @override
  String get peerCancelled => 'Другое устройство отменило передачу.';

  @override
  String get failNoResponse => 'Другое устройство не отвечает';

  @override
  String get failInvalidResume => 'Получатель запросил неверную позицию';

  @override
  String get failStalled => 'Соединение зависло';

  @override
  String get failNotConfirmed => 'Получатель не подтвердил файл';

  @override
  String get failVersion =>
      'На другом устройстве другая версия приложения. Обновите оба устройства.';

  @override
  String get failUnverified => 'Не удалось проверить отправителя';

  @override
  String get failInvalidMetadata => 'Получены неверные сведения о файле';

  @override
  String get failPeerStopped => 'Другое устройство остановило передачу';

  @override
  String failNoSpace(String needed, String free) {
    return 'Недостаточно памяти. Нужно $needed, свободно $free.';
  }

  @override
  String get failNoSpaceRemote => 'На телефоне получателя недостаточно памяти.';

  @override
  String get failIntegrity =>
      'Проверка целостности не пройдена, файл удалён. Отправьте его снова.';

  @override
  String get failConnectionLost => 'Связь потеряна';

  @override
  String get failCorrupted => 'Данные повреждены при передаче и отклонены';

  @override
  String get failFileChanged => 'Файл изменился во время отправки';

  @override
  String get failSourceMissing => 'Исходный файл больше недоступен';

  @override
  String failWrite(String detail) {
    return 'Не удалось записать файл: $detail';
  }

  @override
  String get failMetadataTooLarge => 'Сведения о файле слишком большие';

  @override
  String get failGeneric => 'Передача не удалась';

  @override
  String get notifPreparing => 'Подготовка передачи';

  @override
  String get notifSending => 'Отправка файлов';

  @override
  String get notifReceiving => 'Получение файлов';

  @override
  String notifProgress(String percent) {
    return 'Выполнено $percent%';
  }

  @override
  String get notifChannel => 'Передача файлов';

  @override
  String get history => 'История';

  @override
  String get clearCompleted => 'Очистить завершённые';

  @override
  String get clearTitle => 'Очистить завершённые передачи?';

  @override
  String get clearMessage =>
      'Очистится только список. Полученные файлы останутся на телефоне.';

  @override
  String get clear => 'Очистить';

  @override
  String get filterAll => 'Все';

  @override
  String get filterSent => 'Отправленные';

  @override
  String get filterReceived => 'Полученные';

  @override
  String get swipeHint => 'Смахните запись влево, чтобы удалить её.';

  @override
  String get today => 'Сегодня';

  @override
  String get yesterday => 'Вчера';

  @override
  String toPeer(String name) {
    return 'Кому: $name';
  }

  @override
  String fromPeer(String name) {
    return 'От: $name';
  }

  @override
  String get resumeTransfer => 'Продолжить передачу';

  @override
  String get fileMoved => 'Файл перемещён или удалён';

  @override
  String get resumePermissions =>
      'Для продолжения нужен доступ к устройствам поблизости, Bluetooth и камере';

  @override
  String get resumeLocation => 'Включите геолокацию, чтобы найти получателя';

  @override
  String get nothingHere => 'Здесь пусто';

  @override
  String get tryAnotherFilter => 'Попробуйте другой фильтр.';

  @override
  String get noTransfers => 'Передач пока нет';

  @override
  String get noTransfersHint =>
      'Здесь появятся отправленные и полученные файлы.';

  @override
  String get statusPending => 'Ожидание';

  @override
  String get statusConnecting => 'Подключение';

  @override
  String get statusTransferring => 'Передача';

  @override
  String get statusPaused => 'На паузе';

  @override
  String get statusCompleted => 'Завершено';

  @override
  String get statusFailed => 'Ошибка';

  @override
  String get statusCancelled => 'Отменено';

  @override
  String get statusVerifyingShort => 'Проверка';

  @override
  String get thisDevice => 'Это устройство';

  @override
  String get deviceNameFooter =>
      'Это имя видят другие устройства при сопряжении.';

  @override
  String get deviceName => 'Имя устройства';

  @override
  String get editDeviceName => 'Изменить имя устройства';

  @override
  String get cancelEditing => 'Отменить изменение';

  @override
  String get saveDeviceName => 'Сохранить имя устройства';

  @override
  String get deviceNameUpdated => 'Имя устройства обновлено';

  @override
  String get appearance => 'Оформление';

  @override
  String get themeSystem => 'Системная';

  @override
  String get themeLight => 'Светлая';

  @override
  String get themeDark => 'Тёмная';

  @override
  String get language => 'Язык';

  @override
  String get languageSystem => 'Язык системы';

  @override
  String languageCurrent(String language) {
    return 'Сейчас: $language';
  }

  @override
  String get transfers => 'Передачи';

  @override
  String get savedToLabel => 'Папка сохранения';

  @override
  String get permissions => 'Разрешения';

  @override
  String get permissionsSubtitle => 'Bluetooth, Wi-Fi, камера';

  @override
  String get about => 'О приложении';

  @override
  String get version => 'Версия';

  @override
  String get protocol => 'Протокол';

  @override
  String get encryption => 'Шифрование';

  @override
  String get integrity => 'Целостность';

  @override
  String get integrityValue => 'SHA-256 для каждого файла';

  @override
  String get transport => 'Канал связи';

  @override
  String get internet => 'Интернет';

  @override
  String get notRequired => 'Не нужен';

  @override
  String get developer => 'Разработчик';

  @override
  String get unitB => 'Б';

  @override
  String get unitKB => 'КБ';

  @override
  String get unitMB => 'МБ';

  @override
  String get unitGB => 'ГБ';

  @override
  String get unitPerSecond => '/с';

  @override
  String get decimalSeparator => ',';

  @override
  String durationSeconds(String s) {
    return '$s с';
  }

  @override
  String durationMinutes(String m, String s) {
    return '$m мин $s с';
  }

  @override
  String durationHours(String h, String m) {
    return '$h ч $m мин';
  }
}
