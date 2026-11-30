import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_uz.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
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
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ru'),
    Locale('uz'),
  ];

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNow;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get openSettings;

  /// No description provided for @createdBy.
  ///
  /// In en, this message translates to:
  /// **'Created by {name}'**
  String createdBy(String name);

  /// No description provided for @introTagline.
  ///
  /// In en, this message translates to:
  /// **'Share anything. At full speed.'**
  String get introTagline;

  /// No description provided for @homeStatus.
  ///
  /// In en, this message translates to:
  /// **'Ready · no internet needed'**
  String get homeStatus;

  /// No description provided for @homeHeadline.
  ///
  /// In en, this message translates to:
  /// **'Share anything.\nAt full speed.'**
  String get homeHeadline;

  /// No description provided for @homeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Device to device over Wi-Fi Direct. Encrypted, verified, any size.'**
  String get homeSubtitle;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @sendHint.
  ///
  /// In en, this message translates to:
  /// **'Pick files, then scan the receiver’s code'**
  String get sendHint;

  /// No description provided for @receive.
  ///
  /// In en, this message translates to:
  /// **'Receive'**
  String get receive;

  /// No description provided for @receiveHint.
  ///
  /// In en, this message translates to:
  /// **'Show a code to the sending device'**
  String get receiveHint;

  /// No description provided for @recent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get recent;

  /// No description provided for @transferHistory.
  ///
  /// In en, this message translates to:
  /// **'Transfer history'**
  String get transferHistory;

  /// No description provided for @historyEmptyShort.
  ///
  /// In en, this message translates to:
  /// **'Nothing sent or received yet'**
  String get historyEmptyShort;

  /// No description provided for @pillVerified.
  ///
  /// In en, this message translates to:
  /// **'SHA-256 verified'**
  String get pillVerified;

  /// No description provided for @pillResume.
  ///
  /// In en, this message translates to:
  /// **'Resumes after drops'**
  String get pillResume;

  /// No description provided for @pillNoInternet.
  ///
  /// In en, this message translates to:
  /// **'No internet'**
  String get pillNoInternet;

  /// No description provided for @pillCodeRefresh.
  ///
  /// In en, this message translates to:
  /// **'Code refreshes itself'**
  String get pillCodeRefresh;

  /// No description provided for @permissionsNeeded.
  ///
  /// In en, this message translates to:
  /// **'Nearby, Bluetooth and Wi-Fi access are needed to find the other device'**
  String get permissionsNeeded;

  /// No description provided for @locationOff.
  ///
  /// In en, this message translates to:
  /// **'Turn on Location so this phone can discover nearby devices'**
  String get locationOff;

  /// No description provided for @permissionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Permissions needed'**
  String get permissionsTitle;

  /// No description provided for @permissionsMessage.
  ///
  /// In en, this message translates to:
  /// **'Offline Transfer uses Bluetooth, Wi-Fi and the camera to pair devices. Enable them in Settings.'**
  String get permissionsMessage;

  /// No description provided for @directionSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get directionSent;

  /// No description provided for @directionReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get directionReceived;

  /// No description provided for @sendEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Any type, any size. Files are streamed directly, never copied first.'**
  String get sendEmptySubtitle;

  /// No description provided for @fileCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}}'**
  String fileCount(int count);

  /// No description provided for @chooseFiles.
  ///
  /// In en, this message translates to:
  /// **'Choose files'**
  String get chooseFiles;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @continueAction.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueAction;

  /// No description provided for @whatSharing.
  ///
  /// In en, this message translates to:
  /// **'What are you sharing?'**
  String get whatSharing;

  /// No description provided for @noSizeLimit.
  ///
  /// In en, this message translates to:
  /// **'Videos, photos, apps, archives: there is no size limit.'**
  String get noSizeLimit;

  /// No description provided for @quickPick.
  ///
  /// In en, this message translates to:
  /// **'Quick pick'**
  String get quickPick;

  /// No description provided for @kindPhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get kindPhotos;

  /// No description provided for @kindVideos.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get kindVideos;

  /// No description provided for @kindMusic.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get kindMusic;

  /// No description provided for @kindDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get kindDocuments;

  /// No description provided for @removeFile.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String removeFile(String name);

  /// No description provided for @andMore.
  ///
  /// In en, this message translates to:
  /// **'and {count} more'**
  String andMore(int count);

  /// No description provided for @skippedFiles.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file could not be read and was skipped} other{{count} files could not be read and were skipped}}'**
  String skippedFiles(int count);

  /// No description provided for @pickerAndroidOnly.
  ///
  /// In en, this message translates to:
  /// **'File picking is available on Android only'**
  String get pickerAndroidOnly;

  /// No description provided for @pickerFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the file picker'**
  String get pickerFailed;

  /// No description provided for @scanTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan code'**
  String get scanTitle;

  /// No description provided for @scanHint.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at the code on the receiving device'**
  String get scanHint;

  /// No description provided for @notOurCode.
  ///
  /// In en, this message translates to:
  /// **'That is not an Offline Transfer code'**
  String get notOurCode;

  /// No description provided for @updateBoth.
  ///
  /// In en, this message translates to:
  /// **'Update the app on both devices to pair'**
  String get updateBoth;

  /// No description provided for @codeExpired.
  ///
  /// In en, this message translates to:
  /// **'This code expired. Refresh it on the receiver.'**
  String get codeExpired;

  /// No description provided for @lookingFor.
  ///
  /// In en, this message translates to:
  /// **'Looking for {name}…'**
  String lookingFor(String name);

  /// No description provided for @foundConnecting.
  ///
  /// In en, this message translates to:
  /// **'Found {name}. Connecting securely…'**
  String foundConnecting(String name);

  /// No description provided for @retrying.
  ///
  /// In en, this message translates to:
  /// **'Retrying connection…'**
  String get retrying;

  /// No description provided for @unreachable.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the receiver. Keep both phones close and try again.'**
  String get unreachable;

  /// No description provided for @discoveryFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not start discovery. Check Bluetooth and Wi-Fi.'**
  String get discoveryFailed;

  /// No description provided for @connectionCancelled.
  ///
  /// In en, this message translates to:
  /// **'Connection cancelled'**
  String get connectionCancelled;

  /// No description provided for @connecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting'**
  String get connecting;

  /// No description provided for @resumeChanged.
  ///
  /// In en, this message translates to:
  /// **'The file changed since it was sent, so it will start over'**
  String get resumeChanged;

  /// No description provided for @receiverName.
  ///
  /// In en, this message translates to:
  /// **'Receiver'**
  String get receiverName;

  /// No description provided for @senderName.
  ///
  /// In en, this message translates to:
  /// **'Sender'**
  String get senderName;

  /// No description provided for @receiveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Let the sender scan this code. Files arrive encrypted, device to device.'**
  String get receiveSubtitle;

  /// No description provided for @refreshCode.
  ///
  /// In en, this message translates to:
  /// **'Refresh QR code'**
  String get refreshCode;

  /// No description provided for @preparingCode.
  ///
  /// In en, this message translates to:
  /// **'Preparing a secure code…'**
  String get preparingCode;

  /// No description provided for @starting.
  ///
  /// In en, this message translates to:
  /// **'Starting…'**
  String get starting;

  /// No description provided for @waitingScan.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the sender to scan…'**
  String get waitingScan;

  /// No description provided for @refreshingCode.
  ///
  /// In en, this message translates to:
  /// **'Refreshing code…'**
  String get refreshingCode;

  /// No description provided for @pairingSecurely.
  ///
  /// In en, this message translates to:
  /// **'Pairing securely…'**
  String get pairingSecurely;

  /// No description provided for @startFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not start. Make sure Bluetooth and Wi-Fi are on, then refresh.'**
  String get startFailed;

  /// No description provided for @visibleAs.
  ///
  /// In en, this message translates to:
  /// **'Visible to the sender as this name'**
  String get visibleAs;

  /// No description provided for @qrSemantics.
  ///
  /// In en, this message translates to:
  /// **'Secure pairing QR code'**
  String get qrSemantics;

  /// No description provided for @sending.
  ///
  /// In en, this message translates to:
  /// **'Sending'**
  String get sending;

  /// No description provided for @receiving.
  ///
  /// In en, this message translates to:
  /// **'Receiving'**
  String get receiving;

  /// No description provided for @cancelTransfer.
  ///
  /// In en, this message translates to:
  /// **'Cancel transfer'**
  String get cancelTransfer;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resume;

  /// No description provided for @sendingTo.
  ///
  /// In en, this message translates to:
  /// **'Sending to'**
  String get sendingTo;

  /// No description provided for @receivingFrom.
  ///
  /// In en, this message translates to:
  /// **'Receiving from'**
  String get receivingFrom;

  /// No description provided for @connected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get connected;

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get paused;

  /// No description provided for @statusWaitingFiles.
  ///
  /// In en, this message translates to:
  /// **'Waiting for files'**
  String get statusWaitingFiles;

  /// No description provided for @statusPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing'**
  String get statusPreparing;

  /// No description provided for @statusVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying SHA-256'**
  String get statusVerifying;

  /// No description provided for @statusEncrypted.
  ///
  /// In en, this message translates to:
  /// **'End-to-end encrypted'**
  String get statusEncrypted;

  /// No description provided for @statusRetrying.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting, continuing where it stopped…'**
  String get statusRetrying;

  /// No description provided for @technicalDetails.
  ///
  /// In en, this message translates to:
  /// **'Technical details: {detail}'**
  String technicalDetails(String detail);

  /// No description provided for @waitingSender.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the sender…'**
  String get waitingSender;

  /// No description provided for @preparingFile.
  ///
  /// In en, this message translates to:
  /// **'Preparing…'**
  String get preparingFile;

  /// No description provided for @bytesOf.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String bytesOf(String done, String total);

  /// No description provided for @ofTotal.
  ///
  /// In en, this message translates to:
  /// **'of {total}'**
  String ofTotal(String total);

  /// No description provided for @speed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get speed;

  /// No description provided for @timeLeft.
  ///
  /// In en, this message translates to:
  /// **'Time left'**
  String get timeLeft;

  /// No description provided for @files.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get files;

  /// No description provided for @queuePosition.
  ///
  /// In en, this message translates to:
  /// **'{index} of {count}'**
  String queuePosition(int index, int count);

  /// No description provided for @wifiOff.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi is off. Turn it on for full speed.'**
  String get wifiOff;

  /// No description provided for @wifiOffPeer.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi is off on the other phone. Turn it on there for full speed.'**
  String get wifiOffPeer;

  /// No description provided for @slowLink.
  ///
  /// In en, this message translates to:
  /// **'Slow link (Bluetooth). Keep Wi-Fi on and the phones close.'**
  String get slowLink;

  /// No description provided for @stopTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop the transfer?'**
  String get stopTitle;

  /// No description provided for @stopMessage.
  ///
  /// In en, this message translates to:
  /// **'Data already received is kept, so sending again continues where it stopped.'**
  String get stopMessage;

  /// No description provided for @keepGoing.
  ///
  /// In en, this message translates to:
  /// **'Keep going'**
  String get keepGoing;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @noAppToOpen.
  ///
  /// In en, this message translates to:
  /// **'No app on this phone can open this file type'**
  String get noAppToOpen;

  /// No description provided for @openFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the file'**
  String get openFailed;

  /// No description provided for @complete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get complete;

  /// No description provided for @interrupted.
  ///
  /// In en, this message translates to:
  /// **'Interrupted'**
  String get interrupted;

  /// No description provided for @receivedFiles.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Received 1 file} other{Received {count} files}}'**
  String receivedFiles(int count);

  /// No description provided for @sentFiles.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Sent 1 file} other{Sent {count} files}}'**
  String sentFiles(int count);

  /// No description provided for @savedTo.
  ///
  /// In en, this message translates to:
  /// **'Verified with SHA-256 and saved to {location}.'**
  String savedTo(String location);

  /// No description provided for @locationAppFolder.
  ///
  /// In en, this message translates to:
  /// **'the app’s OfflineTransfer folder'**
  String get locationAppFolder;

  /// No description provided for @deliveredTo.
  ///
  /// In en, this message translates to:
  /// **'Delivered to {name} and verified with SHA-256.'**
  String deliveredTo(String name);

  /// No description provided for @backHome.
  ///
  /// In en, this message translates to:
  /// **'Back to home'**
  String get backHome;

  /// No description provided for @transferInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Transfer interrupted'**
  String get transferInterrupted;

  /// No description provided for @transferStopped.
  ///
  /// In en, this message translates to:
  /// **'The transfer stopped.'**
  String get transferStopped;

  /// No description provided for @savedResume.
  ///
  /// In en, this message translates to:
  /// **'{size} is saved. Send the file again to continue from there.'**
  String savedResume(String size);

  /// No description provided for @resumeLater.
  ///
  /// In en, this message translates to:
  /// **'Resume any time from History; the receiver keeps what already arrived.'**
  String get resumeLater;

  /// No description provided for @fileSingle.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get fileSingle;

  /// No description provided for @connectionLostResume.
  ///
  /// In en, this message translates to:
  /// **'The connection was lost. Keep the phones close and send again; it continues where it stopped.'**
  String get connectionLostResume;

  /// No description provided for @peerCancelled.
  ///
  /// In en, this message translates to:
  /// **'The other device cancelled the transfer.'**
  String get peerCancelled;

  /// No description provided for @failNoResponse.
  ///
  /// In en, this message translates to:
  /// **'The other device did not respond'**
  String get failNoResponse;

  /// No description provided for @failInvalidResume.
  ///
  /// In en, this message translates to:
  /// **'The receiver asked for an invalid position'**
  String get failInvalidResume;

  /// No description provided for @failStalled.
  ///
  /// In en, this message translates to:
  /// **'The connection stalled'**
  String get failStalled;

  /// No description provided for @failNotConfirmed.
  ///
  /// In en, this message translates to:
  /// **'The receiver did not confirm the file'**
  String get failNotConfirmed;

  /// No description provided for @failVersion.
  ///
  /// In en, this message translates to:
  /// **'The other device runs a different app version. Update both devices.'**
  String get failVersion;

  /// No description provided for @failUnverified.
  ///
  /// In en, this message translates to:
  /// **'The sender could not be verified'**
  String get failUnverified;

  /// No description provided for @failInvalidMetadata.
  ///
  /// In en, this message translates to:
  /// **'Received invalid file details'**
  String get failInvalidMetadata;

  /// No description provided for @failPeerStopped.
  ///
  /// In en, this message translates to:
  /// **'The other device stopped the transfer'**
  String get failPeerStopped;

  /// No description provided for @failNoSpace.
  ///
  /// In en, this message translates to:
  /// **'Not enough storage. {needed} needed, {free} free.'**
  String failNoSpace(String needed, String free);

  /// No description provided for @failNoSpaceRemote.
  ///
  /// In en, this message translates to:
  /// **'The receiving phone is out of storage.'**
  String get failNoSpaceRemote;

  /// No description provided for @failIntegrity.
  ///
  /// In en, this message translates to:
  /// **'Integrity check failed, so the file was discarded. Please send it again.'**
  String get failIntegrity;

  /// No description provided for @failConnectionLost.
  ///
  /// In en, this message translates to:
  /// **'The connection was lost'**
  String get failConnectionLost;

  /// No description provided for @failCorrupted.
  ///
  /// In en, this message translates to:
  /// **'Data was corrupted in transit, so it was rejected'**
  String get failCorrupted;

  /// No description provided for @failFileChanged.
  ///
  /// In en, this message translates to:
  /// **'The file changed while it was being sent'**
  String get failFileChanged;

  /// No description provided for @failSourceMissing.
  ///
  /// In en, this message translates to:
  /// **'The original file is no longer available'**
  String get failSourceMissing;

  /// No description provided for @failWrite.
  ///
  /// In en, this message translates to:
  /// **'Could not write the file: {detail}'**
  String failWrite(String detail);

  /// No description provided for @failMetadataTooLarge.
  ///
  /// In en, this message translates to:
  /// **'File details are too large to send'**
  String get failMetadataTooLarge;

  /// No description provided for @failGeneric.
  ///
  /// In en, this message translates to:
  /// **'The transfer failed'**
  String get failGeneric;

  /// No description provided for @notifPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing transfer'**
  String get notifPreparing;

  /// No description provided for @notifSending.
  ///
  /// In en, this message translates to:
  /// **'Sending files'**
  String get notifSending;

  /// No description provided for @notifReceiving.
  ///
  /// In en, this message translates to:
  /// **'Receiving files'**
  String get notifReceiving;

  /// No description provided for @notifProgress.
  ///
  /// In en, this message translates to:
  /// **'{percent}% complete'**
  String notifProgress(String percent);

  /// No description provided for @notifChannel.
  ///
  /// In en, this message translates to:
  /// **'File transfers'**
  String get notifChannel;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @clearCompleted.
  ///
  /// In en, this message translates to:
  /// **'Clear completed'**
  String get clearCompleted;

  /// No description provided for @clearTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear finished transfers?'**
  String get clearTitle;

  /// No description provided for @clearMessage.
  ///
  /// In en, this message translates to:
  /// **'Only the list is cleared. Received files stay on this phone.'**
  String get clearMessage;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @filterSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get filterSent;

  /// No description provided for @filterReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get filterReceived;

  /// No description provided for @swipeHint.
  ///
  /// In en, this message translates to:
  /// **'Swipe a transfer to the left to remove it.'**
  String get swipeHint;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @toPeer.
  ///
  /// In en, this message translates to:
  /// **'To {name}'**
  String toPeer(String name);

  /// No description provided for @fromPeer.
  ///
  /// In en, this message translates to:
  /// **'From {name}'**
  String fromPeer(String name);

  /// No description provided for @resumeTransfer.
  ///
  /// In en, this message translates to:
  /// **'Resume transfer'**
  String get resumeTransfer;

  /// No description provided for @fileMoved.
  ///
  /// In en, this message translates to:
  /// **'This file was moved or deleted'**
  String get fileMoved;

  /// No description provided for @resumePermissions.
  ///
  /// In en, this message translates to:
  /// **'Nearby, Bluetooth and camera access are needed to resume'**
  String get resumePermissions;

  /// No description provided for @resumeLocation.
  ///
  /// In en, this message translates to:
  /// **'Turn on Location to discover the receiver'**
  String get resumeLocation;

  /// No description provided for @nothingHere.
  ///
  /// In en, this message translates to:
  /// **'Nothing here'**
  String get nothingHere;

  /// No description provided for @tryAnotherFilter.
  ///
  /// In en, this message translates to:
  /// **'Try another filter.'**
  String get tryAnotherFilter;

  /// No description provided for @noTransfers.
  ///
  /// In en, this message translates to:
  /// **'No transfers yet'**
  String get noTransfers;

  /// No description provided for @noTransfersHint.
  ///
  /// In en, this message translates to:
  /// **'Files you send or receive will appear here.'**
  String get noTransfersHint;

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get statusPending;

  /// No description provided for @statusConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting'**
  String get statusConnecting;

  /// No description provided for @statusTransferring.
  ///
  /// In en, this message translates to:
  /// **'Transferring'**
  String get statusTransferring;

  /// No description provided for @statusPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get statusPaused;

  /// No description provided for @statusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get statusCompleted;

  /// No description provided for @statusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get statusFailed;

  /// No description provided for @statusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get statusCancelled;

  /// No description provided for @statusVerifyingShort.
  ///
  /// In en, this message translates to:
  /// **'Verifying'**
  String get statusVerifyingShort;

  /// No description provided for @thisDevice.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get thisDevice;

  /// No description provided for @deviceNameFooter.
  ///
  /// In en, this message translates to:
  /// **'Senders and receivers see this name while pairing.'**
  String get deviceNameFooter;

  /// No description provided for @deviceName.
  ///
  /// In en, this message translates to:
  /// **'Device name'**
  String get deviceName;

  /// No description provided for @editDeviceName.
  ///
  /// In en, this message translates to:
  /// **'Edit device name'**
  String get editDeviceName;

  /// No description provided for @cancelEditing.
  ///
  /// In en, this message translates to:
  /// **'Cancel editing'**
  String get cancelEditing;

  /// No description provided for @saveDeviceName.
  ///
  /// In en, this message translates to:
  /// **'Save device name'**
  String get saveDeviceName;

  /// No description provided for @deviceNameUpdated.
  ///
  /// In en, this message translates to:
  /// **'Device name updated'**
  String get deviceNameUpdated;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System language'**
  String get languageSystem;

  /// No description provided for @languageCurrent.
  ///
  /// In en, this message translates to:
  /// **'Currently {language}'**
  String languageCurrent(String language);

  /// No description provided for @transfers.
  ///
  /// In en, this message translates to:
  /// **'Transfers'**
  String get transfers;

  /// No description provided for @savedToLabel.
  ///
  /// In en, this message translates to:
  /// **'Saved to'**
  String get savedToLabel;

  /// No description provided for @permissions.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get permissions;

  /// No description provided for @permissionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth, Wi-Fi, camera'**
  String get permissionsSubtitle;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get version;

  /// No description provided for @protocol.
  ///
  /// In en, this message translates to:
  /// **'Protocol'**
  String get protocol;

  /// No description provided for @encryption.
  ///
  /// In en, this message translates to:
  /// **'Encryption'**
  String get encryption;

  /// No description provided for @integrity.
  ///
  /// In en, this message translates to:
  /// **'Integrity'**
  String get integrity;

  /// No description provided for @integrityValue.
  ///
  /// In en, this message translates to:
  /// **'SHA-256 per file'**
  String get integrityValue;

  /// No description provided for @transport.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get transport;

  /// No description provided for @internet.
  ///
  /// In en, this message translates to:
  /// **'Internet'**
  String get internet;

  /// No description provided for @notRequired.
  ///
  /// In en, this message translates to:
  /// **'Not required'**
  String get notRequired;

  /// No description provided for @developer.
  ///
  /// In en, this message translates to:
  /// **'Developer'**
  String get developer;

  /// No description provided for @unitB.
  ///
  /// In en, this message translates to:
  /// **'B'**
  String get unitB;

  /// No description provided for @unitKB.
  ///
  /// In en, this message translates to:
  /// **'KB'**
  String get unitKB;

  /// No description provided for @unitMB.
  ///
  /// In en, this message translates to:
  /// **'MB'**
  String get unitMB;

  /// No description provided for @unitGB.
  ///
  /// In en, this message translates to:
  /// **'GB'**
  String get unitGB;

  /// No description provided for @unitPerSecond.
  ///
  /// In en, this message translates to:
  /// **'/s'**
  String get unitPerSecond;

  /// No description provided for @decimalSeparator.
  ///
  /// In en, this message translates to:
  /// **'.'**
  String get decimalSeparator;

  /// No description provided for @durationSeconds.
  ///
  /// In en, this message translates to:
  /// **'{s}s'**
  String durationSeconds(String s);

  /// No description provided for @durationMinutes.
  ///
  /// In en, this message translates to:
  /// **'{m}m {s}s'**
  String durationMinutes(String m, String s);

  /// No description provided for @durationHours.
  ///
  /// In en, this message translates to:
  /// **'{h}h {m}m'**
  String durationHours(String h, String m);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ru', 'uz'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ru':
      return AppLocalizationsRu();
    case 'uz':
      return AppLocalizationsUz();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
