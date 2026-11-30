// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Uzbek (`uz`).
class AppLocalizationsUz extends AppLocalizations {
  AppLocalizationsUz([String locale = 'uz']) : super(locale);

  @override
  String get back => 'Orqaga';

  @override
  String get cancel => 'Bekor qilish';

  @override
  String get done => 'Tayyor';

  @override
  String get open => 'Ochish';

  @override
  String get settings => 'Sozlamalar';

  @override
  String get notNow => 'Hozir emas';

  @override
  String get openSettings => 'Sozlamalarni ochish';

  @override
  String createdBy(String name) {
    return '$name tomonidan yaratilgan';
  }

  @override
  String get introTagline => 'Istalgan fayl. Maksimal tezlik.';

  @override
  String get homeStatus => 'Tayyor · internet shart emas';

  @override
  String get homeHeadline => 'Istalgan faylni ulashing.\nMaksimal tezlikda.';

  @override
  String get homeSubtitle =>
      'Wi-Fi Direct orqali qurilmadan qurilmaga. Shifrlangan, tekshirilgan, istalgan hajmda.';

  @override
  String get send => 'Yuborish';

  @override
  String get sendHint =>
      'Fayllarni tanlang, so‘ng qabul qiluvchining kodini skanerlang';

  @override
  String get receive => 'Qabul qilish';

  @override
  String get receiveHint => 'Yuboruvchi qurilmaga kodni ko‘rsating';

  @override
  String get recent => 'So‘nggilar';

  @override
  String get transferHistory => 'Uzatishlar tarixi';

  @override
  String get historyEmptyShort =>
      'Hali hech narsa yuborilmagan yoki qabul qilinmagan';

  @override
  String get pillVerified => 'SHA-256 bilan tekshiriladi';

  @override
  String get pillResume => 'Uzilsa, davom etadi';

  @override
  String get pillNoInternet => 'Internetsiz';

  @override
  String get pillCodeRefresh => 'Kod o‘zi yangilanadi';

  @override
  String get permissionsNeeded =>
      'Boshqa qurilmani topish uchun yaqin qurilmalar, Bluetooth va Wi-Fi ruxsatlari kerak';

  @override
  String get locationOff =>
      'Yaqin qurilmalarni topish uchun joylashuvni (Location) yoqing';

  @override
  String get permissionsTitle => 'Ruxsatlar kerak';

  @override
  String get permissionsMessage =>
      'Offline Transfer qurilmalarni ulash uchun Bluetooth, Wi-Fi va kameradan foydalanadi. Ularni sozlamalarda yoqing.';

  @override
  String get directionSent => 'Yuborilgan';

  @override
  String get directionReceived => 'Qabul qilingan';

  @override
  String get sendEmptySubtitle =>
      'Istalgan tur, istalgan hajm. Fayllar oldindan nusxalanmasdan to‘g‘ridan-to‘g‘ri uzatiladi.';

  @override
  String fileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ta fayl',
    );
    return '$_temp0';
  }

  @override
  String get chooseFiles => 'Fayllarni tanlash';

  @override
  String get add => 'Qo‘shish';

  @override
  String get continueAction => 'Davom etish';

  @override
  String get whatSharing => 'Nimani ulashmoqchisiz?';

  @override
  String get noSizeLimit => 'Video, rasm, ilova, arxiv — hajm cheklanmagan.';

  @override
  String get quickPick => 'Tezkor tanlash';

  @override
  String get kindPhotos => 'Rasmlar';

  @override
  String get kindVideos => 'Videolar';

  @override
  String get kindMusic => 'Musiqa';

  @override
  String get kindDocuments => 'Hujjatlar';

  @override
  String removeFile(String name) {
    return 'Olib tashlash: $name';
  }

  @override
  String andMore(int count) {
    return 'va yana $count ta';
  }

  @override
  String skippedFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ta faylni o‘qib bo‘lmadi, ular o‘tkazib yuborildi',
    );
    return '$_temp0';
  }

  @override
  String get pickerAndroidOnly => 'Fayl tanlash faqat Android’da ishlaydi';

  @override
  String get pickerFailed => 'Fayl tanlash oynasini ochib bo‘lmadi';

  @override
  String get scanTitle => 'Kodni skanerlash';

  @override
  String get scanHint => 'Kamerani qabul qiluvchi qurilmadagi kodga qarating';

  @override
  String get notOurCode => 'Bu Offline Transfer kodi emas';

  @override
  String get updateBoth =>
      'Ulanish uchun ikkala qurilmada ham ilovani yangilang';

  @override
  String get codeExpired =>
      'Kod eskirgan. Uni qabul qiluvchi qurilmada yangilang.';

  @override
  String lookingFor(String name) {
    return '$name qidirilmoqda…';
  }

  @override
  String foundConnecting(String name) {
    return '$name topildi. Xavfsiz ulanmoqda…';
  }

  @override
  String get retrying => 'Qayta ulanilmoqda…';

  @override
  String get unreachable =>
      'Qabul qiluvchiga ulanib bo‘lmadi. Telefonlarni yaqin tuting va qayta urinib ko‘ring.';

  @override
  String get discoveryFailed =>
      'Qidiruvni boshlab bo‘lmadi. Bluetooth va Wi-Fi’ni tekshiring.';

  @override
  String get connectionCancelled => 'Ulanish bekor qilindi';

  @override
  String get connecting => 'Ulanmoqda';

  @override
  String get resumeChanged =>
      'Fayl o‘zgargan, shuning uchun u boshidan yuboriladi';

  @override
  String get receiverName => 'Qabul qiluvchi';

  @override
  String get senderName => 'Yuboruvchi';

  @override
  String get receiveSubtitle =>
      'Yuboruvchi shu kodni skanerlasin. Fayllar shifrlangan holda to‘g‘ridan-to‘g‘ri keladi.';

  @override
  String get refreshCode => 'QR kodni yangilash';

  @override
  String get preparingCode => 'Xavfsiz kod tayyorlanmoqda…';

  @override
  String get starting => 'Ishga tushmoqda…';

  @override
  String get waitingScan => 'Yuboruvchi kodni skanerlashi kutilmoqda…';

  @override
  String get refreshingCode => 'Kod yangilanmoqda…';

  @override
  String get pairingSecurely => 'Xavfsiz ulanmoqda…';

  @override
  String get startFailed =>
      'Ishga tushirib bo‘lmadi. Bluetooth va Wi-Fi yoqilganini tekshirib, kodni yangilang.';

  @override
  String get visibleAs => 'Yuboruvchi sizni shu nom bilan ko‘radi';

  @override
  String get qrSemantics => 'Xavfsiz ulanish uchun QR kod';

  @override
  String get sending => 'Yuborilmoqda';

  @override
  String get receiving => 'Qabul qilinmoqda';

  @override
  String get cancelTransfer => 'Uzatishni bekor qilish';

  @override
  String get pause => 'Pauza';

  @override
  String get resume => 'Davom ettirish';

  @override
  String get sendingTo => 'Qabul qiluvchi';

  @override
  String get receivingFrom => 'Yuboruvchi';

  @override
  String get connected => 'Ulangan';

  @override
  String get paused => 'Pauzada';

  @override
  String get statusWaitingFiles => 'Fayllar kutilmoqda';

  @override
  String get statusPreparing => 'Tayyorlanmoqda';

  @override
  String get statusVerifying => 'SHA-256 tekshirilmoqda';

  @override
  String get statusEncrypted => 'Uchdan-uchgacha shifrlangan';

  @override
  String get statusRetrying =>
      'Qayta ulanmoqda, to‘xtagan joyidan davom etadi…';

  @override
  String technicalDetails(String detail) {
    return 'Texnik ma’lumot: $detail';
  }

  @override
  String get waitingSender => 'Yuboruvchi kutilmoqda…';

  @override
  String get preparingFile => 'Tayyorlanmoqda…';

  @override
  String bytesOf(String done, String total) {
    return '$done / $total';
  }

  @override
  String ofTotal(String total) {
    return 'jami $total';
  }

  @override
  String get speed => 'Tezlik';

  @override
  String get timeLeft => 'Qolgan vaqt';

  @override
  String get files => 'Fayllar';

  @override
  String queuePosition(int index, int count) {
    return '$index / $count';
  }

  @override
  String get wifiOff => 'Wi-Fi o‘chiq. To‘liq tezlik uchun uni yoqing.';

  @override
  String get wifiOffPeer =>
      'Boshqa telefonda Wi-Fi o‘chiq. To‘liq tezlik uchun uni o‘sha yerda yoqing.';

  @override
  String get slowLink =>
      'Sekin ulanish (Bluetooth). Wi-Fi’ni yoqing va telefonlarni yaqin tuting.';

  @override
  String get stopTitle => 'Uzatish to‘xtatilsinmi?';

  @override
  String get stopMessage =>
      'Qabul qilingan qism saqlanadi, qayta yuborilganda uzatish to‘xtagan joyidan davom etadi.';

  @override
  String get keepGoing => 'Davom etish';

  @override
  String get stop => 'To‘xtatish';

  @override
  String get noAppToOpen => 'Bu turdagi faylni ochadigan ilova topilmadi';

  @override
  String get openFailed => 'Faylni ochib bo‘lmadi';

  @override
  String get complete => 'Yakunlandi';

  @override
  String get interrupted => 'Uzildi';

  @override
  String receivedFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ta fayl qabul qilindi',
    );
    return '$_temp0';
  }

  @override
  String sentFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ta fayl yuborildi',
    );
    return '$_temp0';
  }

  @override
  String savedTo(String location) {
    return 'SHA-256 bilan tekshirildi va $location papkasiga saqlandi.';
  }

  @override
  String get locationAppFolder => 'ilovaning OfflineTransfer';

  @override
  String deliveredTo(String name) {
    return '$name qurilmasiga yetkazildi va SHA-256 bilan tekshirildi.';
  }

  @override
  String get backHome => 'Bosh sahifaga';

  @override
  String get transferInterrupted => 'Uzatish uzildi';

  @override
  String get transferStopped => 'Uzatish to‘xtadi.';

  @override
  String savedResume(String size) {
    return '$size saqlandi. Shu joydan davom ettirish uchun faylni qayta yuboring.';
  }

  @override
  String get resumeLater =>
      'Tarix bo‘limidan istalgan vaqtda davom ettiring — qabul qiluvchida kelgan qism saqlanib qoladi.';

  @override
  String get fileSingle => 'Fayl';

  @override
  String get connectionLostResume =>
      'Aloqa uzildi. Telefonlarni yaqin tuting va qayta yuboring — uzatish to‘xtagan joyidan davom etadi.';

  @override
  String get peerCancelled => 'Boshqa qurilma uzatishni bekor qildi.';

  @override
  String get failNoResponse => 'Boshqa qurilma javob bermadi';

  @override
  String get failInvalidResume => 'Qabul qiluvchi noto‘g‘ri joyni so‘radi';

  @override
  String get failStalled => 'Aloqa to‘xtab qoldi';

  @override
  String get failNotConfirmed => 'Qabul qiluvchi faylni tasdiqlamadi';

  @override
  String get failVersion =>
      'Boshqa qurilmada ilovaning boshqa versiyasi o‘rnatilgan. Ikkala qurilmani ham yangilang.';

  @override
  String get failUnverified => 'Yuboruvchini tasdiqlab bo‘lmadi';

  @override
  String get failInvalidMetadata => 'Fayl haqida noto‘g‘ri ma’lumot keldi';

  @override
  String get failPeerStopped => 'Boshqa qurilma uzatishni to‘xtatdi';

  @override
  String failNoSpace(String needed, String free) {
    return 'Xotira yetarli emas. $needed kerak, $free bo‘sh.';
  }

  @override
  String get failNoSpaceRemote => 'Qabul qiluvchi telefonda joy yetarli emas.';

  @override
  String get failIntegrity =>
      'Yaxlitlik tekshiruvidan o‘tmadi, shuning uchun fayl o‘chirildi. Iltimos, qayta yuboring.';

  @override
  String get failConnectionLost => 'Aloqa uzildi';

  @override
  String get failCorrupted => 'Ma’lumot yo‘lda buzildi va rad etildi';

  @override
  String get failFileChanged => 'Fayl yuborilayotgan paytda o‘zgardi';

  @override
  String get failSourceMissing => 'Asl fayl endi mavjud emas';

  @override
  String failWrite(String detail) {
    return 'Faylni yozib bo‘lmadi: $detail';
  }

  @override
  String get failMetadataTooLarge => 'Fayl ma’lumotlari juda katta';

  @override
  String get failGeneric => 'Uzatish amalga oshmadi';

  @override
  String get notifPreparing => 'Uzatish tayyorlanmoqda';

  @override
  String get notifSending => 'Fayllar yuborilmoqda';

  @override
  String get notifReceiving => 'Fayllar qabul qilinmoqda';

  @override
  String notifProgress(String percent) {
    return '$percent% bajarildi';
  }

  @override
  String get notifChannel => 'Fayl uzatish';

  @override
  String get history => 'Tarix';

  @override
  String get clearCompleted => 'Yakunlanganlarni tozalash';

  @override
  String get clearTitle => 'Yakunlangan uzatishlar tozalansinmi?';

  @override
  String get clearMessage =>
      'Faqat ro‘yxat tozalanadi. Qabul qilingan fayllar telefonda qoladi.';

  @override
  String get clear => 'Tozalash';

  @override
  String get filterAll => 'Barchasi';

  @override
  String get filterSent => 'Yuborilgan';

  @override
  String get filterReceived => 'Qabul qilingan';

  @override
  String get swipeHint => 'Yozuvni o‘chirish uchun uni chapga suring.';

  @override
  String get today => 'Bugun';

  @override
  String get yesterday => 'Kecha';

  @override
  String toPeer(String name) {
    return 'Kimga: $name';
  }

  @override
  String fromPeer(String name) {
    return 'Kimdan: $name';
  }

  @override
  String get resumeTransfer => 'Uzatishni davom ettirish';

  @override
  String get fileMoved => 'Bu fayl ko‘chirilgan yoki o‘chirilgan';

  @override
  String get resumePermissions =>
      'Davom ettirish uchun yaqin qurilmalar, Bluetooth va kamera ruxsatlari kerak';

  @override
  String get resumeLocation =>
      'Qabul qiluvchini topish uchun joylashuvni (Location) yoqing';

  @override
  String get nothingHere => 'Bu yerda hech narsa yo‘q';

  @override
  String get tryAnotherFilter => 'Boshqa filtrni tanlab ko‘ring.';

  @override
  String get noTransfers => 'Hali uzatishlar yo‘q';

  @override
  String get noTransfersHint =>
      'Yuborgan va qabul qilgan fayllaringiz shu yerda ko‘rinadi.';

  @override
  String get statusPending => 'Kutilmoqda';

  @override
  String get statusConnecting => 'Ulanmoqda';

  @override
  String get statusTransferring => 'Uzatilmoqda';

  @override
  String get statusPaused => 'Pauzada';

  @override
  String get statusCompleted => 'Yakunlangan';

  @override
  String get statusFailed => 'Xato';

  @override
  String get statusCancelled => 'Bekor qilingan';

  @override
  String get statusVerifyingShort => 'Tekshirilmoqda';

  @override
  String get thisDevice => 'Ushbu qurilma';

  @override
  String get deviceNameFooter =>
      'Ulanish vaqtida boshqa qurilmalar shu nomni ko‘radi.';

  @override
  String get deviceName => 'Qurilma nomi';

  @override
  String get editDeviceName => 'Qurilma nomini tahrirlash';

  @override
  String get cancelEditing => 'Tahrirni bekor qilish';

  @override
  String get saveDeviceName => 'Qurilma nomini saqlash';

  @override
  String get deviceNameUpdated => 'Qurilma nomi yangilandi';

  @override
  String get appearance => 'Ko‘rinish';

  @override
  String get themeSystem => 'Tizim';

  @override
  String get themeLight => 'Yorug‘';

  @override
  String get themeDark => 'Qorong‘i';

  @override
  String get language => 'Til';

  @override
  String get languageSystem => 'Tizim tili';

  @override
  String languageCurrent(String language) {
    return 'Hozir: $language';
  }

  @override
  String get transfers => 'Uzatishlar';

  @override
  String get savedToLabel => 'Saqlash joyi';

  @override
  String get permissions => 'Ruxsatlar';

  @override
  String get permissionsSubtitle => 'Bluetooth, Wi-Fi, kamera';

  @override
  String get about => 'Ilova haqida';

  @override
  String get version => 'Versiya';

  @override
  String get protocol => 'Protokol';

  @override
  String get encryption => 'Shifrlash';

  @override
  String get integrity => 'Yaxlitlik';

  @override
  String get integrityValue => 'Har bir faylga SHA-256';

  @override
  String get transport => 'Aloqa';

  @override
  String get internet => 'Internet';

  @override
  String get notRequired => 'Shart emas';

  @override
  String get developer => 'Ishlab chiquvchi';

  @override
  String get unitB => 'B';

  @override
  String get unitKB => 'KB';

  @override
  String get unitMB => 'MB';

  @override
  String get unitGB => 'GB';

  @override
  String get unitPerSecond => '/s';

  @override
  String get decimalSeparator => ',';

  @override
  String durationSeconds(String s) {
    return '$s s';
  }

  @override
  String durationMinutes(String m, String s) {
    return '$m daq $s s';
  }

  @override
  String durationHours(String h, String m) {
    return '$h soat $m daq';
  }
}
