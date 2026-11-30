// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get back => 'Back';

  @override
  String get cancel => 'Cancel';

  @override
  String get done => 'Done';

  @override
  String get open => 'Open';

  @override
  String get settings => 'Settings';

  @override
  String get notNow => 'Not now';

  @override
  String get openSettings => 'Open Settings';

  @override
  String createdBy(String name) {
    return 'Created by $name';
  }

  @override
  String get introTagline => 'Share anything. At full speed.';

  @override
  String get homeStatus => 'Ready · no internet needed';

  @override
  String get homeHeadline => 'Share anything.\nAt full speed.';

  @override
  String get homeSubtitle =>
      'Device to device over Wi-Fi Direct. Encrypted, verified, any size.';

  @override
  String get send => 'Send';

  @override
  String get sendHint => 'Pick files, then scan the receiver’s code';

  @override
  String get receive => 'Receive';

  @override
  String get receiveHint => 'Show a code to the sending device';

  @override
  String get recent => 'Recent';

  @override
  String get transferHistory => 'Transfer history';

  @override
  String get historyEmptyShort => 'Nothing sent or received yet';

  @override
  String get pillVerified => 'SHA-256 verified';

  @override
  String get pillResume => 'Resumes after drops';

  @override
  String get pillNoInternet => 'No internet';

  @override
  String get pillCodeRefresh => 'Code refreshes itself';

  @override
  String get permissionsNeeded =>
      'Nearby, Bluetooth and Wi-Fi access are needed to find the other device';

  @override
  String get locationOff =>
      'Turn on Location so this phone can discover nearby devices';

  @override
  String get permissionsTitle => 'Permissions needed';

  @override
  String get permissionsMessage =>
      'Offline Transfer uses Bluetooth, Wi-Fi and the camera to pair devices. Enable them in Settings.';

  @override
  String get directionSent => 'Sent';

  @override
  String get directionReceived => 'Received';

  @override
  String get sendEmptySubtitle =>
      'Any type, any size. Files are streamed directly, never copied first.';

  @override
  String fileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0';
  }

  @override
  String get chooseFiles => 'Choose files';

  @override
  String get add => 'Add';

  @override
  String get continueAction => 'Continue';

  @override
  String get whatSharing => 'What are you sharing?';

  @override
  String get noSizeLimit =>
      'Videos, photos, apps, archives: there is no size limit.';

  @override
  String get quickPick => 'Quick pick';

  @override
  String get kindPhotos => 'Photos';

  @override
  String get kindVideos => 'Videos';

  @override
  String get kindMusic => 'Music';

  @override
  String get kindDocuments => 'Documents';

  @override
  String removeFile(String name) {
    return 'Remove $name';
  }

  @override
  String andMore(int count) {
    return 'and $count more';
  }

  @override
  String skippedFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files could not be read and were skipped',
      one: '1 file could not be read and was skipped',
    );
    return '$_temp0';
  }

  @override
  String get pickerAndroidOnly => 'File picking is available on Android only';

  @override
  String get pickerFailed => 'Could not open the file picker';

  @override
  String get scanTitle => 'Scan code';

  @override
  String get scanHint => 'Point the camera at the code on the receiving device';

  @override
  String get notOurCode => 'That is not an Offline Transfer code';

  @override
  String get updateBoth => 'Update the app on both devices to pair';

  @override
  String get codeExpired => 'This code expired. Refresh it on the receiver.';

  @override
  String lookingFor(String name) {
    return 'Looking for $name…';
  }

  @override
  String foundConnecting(String name) {
    return 'Found $name. Connecting securely…';
  }

  @override
  String get retrying => 'Retrying connection…';

  @override
  String get unreachable =>
      'Could not reach the receiver. Keep both phones close and try again.';

  @override
  String get discoveryFailed =>
      'Could not start discovery. Check Bluetooth and Wi-Fi.';

  @override
  String get connectionCancelled => 'Connection cancelled';

  @override
  String get connecting => 'Connecting';

  @override
  String get resumeChanged =>
      'The file changed since it was sent, so it will start over';

  @override
  String get receiverName => 'Receiver';

  @override
  String get senderName => 'Sender';

  @override
  String get receiveSubtitle =>
      'Let the sender scan this code. Files arrive encrypted, device to device.';

  @override
  String get refreshCode => 'Refresh QR code';

  @override
  String get preparingCode => 'Preparing a secure code…';

  @override
  String get starting => 'Starting…';

  @override
  String get waitingScan => 'Waiting for the sender to scan…';

  @override
  String get refreshingCode => 'Refreshing code…';

  @override
  String get pairingSecurely => 'Pairing securely…';

  @override
  String get startFailed =>
      'Could not start. Make sure Bluetooth and Wi-Fi are on, then refresh.';

  @override
  String get visibleAs => 'Visible to the sender as this name';

  @override
  String get qrSemantics => 'Secure pairing QR code';

  @override
  String get sending => 'Sending';

  @override
  String get receiving => 'Receiving';

  @override
  String get cancelTransfer => 'Cancel transfer';

  @override
  String get pause => 'Pause';

  @override
  String get resume => 'Resume';

  @override
  String get sendingTo => 'Sending to';

  @override
  String get receivingFrom => 'Receiving from';

  @override
  String get connected => 'Connected';

  @override
  String get paused => 'Paused';

  @override
  String get statusWaitingFiles => 'Waiting for files';

  @override
  String get statusPreparing => 'Preparing';

  @override
  String get statusVerifying => 'Verifying SHA-256';

  @override
  String get statusEncrypted => 'End-to-end encrypted';

  @override
  String get statusRetrying => 'Reconnecting, continuing where it stopped…';

  @override
  String technicalDetails(String detail) {
    return 'Technical details: $detail';
  }

  @override
  String get waitingSender => 'Waiting for the sender…';

  @override
  String get preparingFile => 'Preparing…';

  @override
  String bytesOf(String done, String total) {
    return '$done of $total';
  }

  @override
  String ofTotal(String total) {
    return 'of $total';
  }

  @override
  String get speed => 'Speed';

  @override
  String get timeLeft => 'Time left';

  @override
  String get files => 'Files';

  @override
  String queuePosition(int index, int count) {
    return '$index of $count';
  }

  @override
  String get wifiOff => 'Wi-Fi is off. Turn it on for full speed.';

  @override
  String get wifiOffPeer =>
      'Wi-Fi is off on the other phone. Turn it on there for full speed.';

  @override
  String get slowLink =>
      'Slow link (Bluetooth). Keep Wi-Fi on and the phones close.';

  @override
  String get stopTitle => 'Stop the transfer?';

  @override
  String get stopMessage =>
      'Data already received is kept, so sending again continues where it stopped.';

  @override
  String get keepGoing => 'Keep going';

  @override
  String get stop => 'Stop';

  @override
  String get noAppToOpen => 'No app on this phone can open this file type';

  @override
  String get openFailed => 'Could not open the file';

  @override
  String get complete => 'Complete';

  @override
  String get interrupted => 'Interrupted';

  @override
  String receivedFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Received $count files',
      one: 'Received 1 file',
    );
    return '$_temp0';
  }

  @override
  String sentFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sent $count files',
      one: 'Sent 1 file',
    );
    return '$_temp0';
  }

  @override
  String savedTo(String location) {
    return 'Verified with SHA-256 and saved to $location.';
  }

  @override
  String get locationAppFolder => 'the app’s OfflineTransfer folder';

  @override
  String deliveredTo(String name) {
    return 'Delivered to $name and verified with SHA-256.';
  }

  @override
  String get backHome => 'Back to home';

  @override
  String get transferInterrupted => 'Transfer interrupted';

  @override
  String get transferStopped => 'The transfer stopped.';

  @override
  String savedResume(String size) {
    return '$size is saved. Send the file again to continue from there.';
  }

  @override
  String get resumeLater =>
      'Resume any time from History; the receiver keeps what already arrived.';

  @override
  String get fileSingle => 'File';

  @override
  String get connectionLostResume =>
      'The connection was lost. Keep the phones close and send again; it continues where it stopped.';

  @override
  String get peerCancelled => 'The other device cancelled the transfer.';

  @override
  String get failNoResponse => 'The other device did not respond';

  @override
  String get failInvalidResume => 'The receiver asked for an invalid position';

  @override
  String get failStalled => 'The connection stalled';

  @override
  String get failNotConfirmed => 'The receiver did not confirm the file';

  @override
  String get failVersion =>
      'The other device runs a different app version. Update both devices.';

  @override
  String get failUnverified => 'The sender could not be verified';

  @override
  String get failInvalidMetadata => 'Received invalid file details';

  @override
  String get failPeerStopped => 'The other device stopped the transfer';

  @override
  String failNoSpace(String needed, String free) {
    return 'Not enough storage. $needed needed, $free free.';
  }

  @override
  String get failNoSpaceRemote => 'The receiving phone is out of storage.';

  @override
  String get failIntegrity =>
      'Integrity check failed, so the file was discarded. Please send it again.';

  @override
  String get failConnectionLost => 'The connection was lost';

  @override
  String get failCorrupted =>
      'Data was corrupted in transit, so it was rejected';

  @override
  String get failFileChanged => 'The file changed while it was being sent';

  @override
  String get failSourceMissing => 'The original file is no longer available';

  @override
  String failWrite(String detail) {
    return 'Could not write the file: $detail';
  }

  @override
  String get failMetadataTooLarge => 'File details are too large to send';

  @override
  String get failGeneric => 'The transfer failed';

  @override
  String get notifPreparing => 'Preparing transfer';

  @override
  String get notifSending => 'Sending files';

  @override
  String get notifReceiving => 'Receiving files';

  @override
  String notifProgress(String percent) {
    return '$percent% complete';
  }

  @override
  String get notifChannel => 'File transfers';

  @override
  String get history => 'History';

  @override
  String get clearCompleted => 'Clear completed';

  @override
  String get clearTitle => 'Clear finished transfers?';

  @override
  String get clearMessage =>
      'Only the list is cleared. Received files stay on this phone.';

  @override
  String get clear => 'Clear';

  @override
  String get filterAll => 'All';

  @override
  String get filterSent => 'Sent';

  @override
  String get filterReceived => 'Received';

  @override
  String get swipeHint => 'Swipe a transfer to the left to remove it.';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String toPeer(String name) {
    return 'To $name';
  }

  @override
  String fromPeer(String name) {
    return 'From $name';
  }

  @override
  String get resumeTransfer => 'Resume transfer';

  @override
  String get fileMoved => 'This file was moved or deleted';

  @override
  String get resumePermissions =>
      'Nearby, Bluetooth and camera access are needed to resume';

  @override
  String get resumeLocation => 'Turn on Location to discover the receiver';

  @override
  String get nothingHere => 'Nothing here';

  @override
  String get tryAnotherFilter => 'Try another filter.';

  @override
  String get noTransfers => 'No transfers yet';

  @override
  String get noTransfersHint => 'Files you send or receive will appear here.';

  @override
  String get statusPending => 'Waiting';

  @override
  String get statusConnecting => 'Connecting';

  @override
  String get statusTransferring => 'Transferring';

  @override
  String get statusPaused => 'Paused';

  @override
  String get statusCompleted => 'Completed';

  @override
  String get statusFailed => 'Failed';

  @override
  String get statusCancelled => 'Cancelled';

  @override
  String get statusVerifyingShort => 'Verifying';

  @override
  String get thisDevice => 'This device';

  @override
  String get deviceNameFooter =>
      'Senders and receivers see this name while pairing.';

  @override
  String get deviceName => 'Device name';

  @override
  String get editDeviceName => 'Edit device name';

  @override
  String get cancelEditing => 'Cancel editing';

  @override
  String get saveDeviceName => 'Save device name';

  @override
  String get deviceNameUpdated => 'Device name updated';

  @override
  String get appearance => 'Appearance';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'System language';

  @override
  String languageCurrent(String language) {
    return 'Currently $language';
  }

  @override
  String get transfers => 'Transfers';

  @override
  String get savedToLabel => 'Saved to';

  @override
  String get permissions => 'Permissions';

  @override
  String get permissionsSubtitle => 'Bluetooth, Wi-Fi, camera';

  @override
  String get about => 'About';

  @override
  String get version => 'Version';

  @override
  String get protocol => 'Protocol';

  @override
  String get encryption => 'Encryption';

  @override
  String get integrity => 'Integrity';

  @override
  String get integrityValue => 'SHA-256 per file';

  @override
  String get transport => 'Transport';

  @override
  String get internet => 'Internet';

  @override
  String get notRequired => 'Not required';

  @override
  String get developer => 'Developer';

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
  String get decimalSeparator => '.';

  @override
  String durationSeconds(String s) {
    return '${s}s';
  }

  @override
  String durationMinutes(String m, String s) {
    return '${m}m ${s}s';
  }

  @override
  String durationHours(String h, String m) {
    return '${h}h ${m}m';
  }
}
