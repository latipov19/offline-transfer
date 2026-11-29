import 'package:flutter/widgets.dart';

import '../core/utils/app_utils.dart';
import '../models/transfer_item.dart';
import '../services/transfer_service.dart';
import 'gen/app_localizations.dart';

export 'gen/app_localizations.dart';

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// Native names, shown in their own language so anyone can find theirs.
const languageNames = {'uz': 'O‘zbekcha', 'ru': 'Русский', 'en': 'English'};

extension AppLocalizationsX on AppLocalizations {
  Units get units => Units(
    b: unitB,
    kb: unitKB,
    mb: unitMB,
    gb: unitGB,
    perSecond: unitPerSecond,
    decimal: decimalSeparator,
    seconds: durationSeconds,
    minutes: durationMinutes,
    hours: durationHours,
  );

  String bytes(int value) => formatBytes(value, units);

  String speedOf(double bytesPerSecond) => formatSpeed(bytesPerSecond, units);

  String durationOf(double? seconds) => formatDuration(seconds, units);

  String statusLabel(TransferStatus status) => switch (status) {
    TransferStatus.pending => statusPending,
    TransferStatus.connecting => statusConnecting,
    TransferStatus.transferring => statusTransferring,
    TransferStatus.paused => statusPaused,
    TransferStatus.completed => statusCompleted,
    TransferStatus.failed => statusFailed,
    TransferStatus.cancelled => statusCancelled,
    TransferStatus.verifying => statusVerifyingShort,
  };

  String failure(TransferFailure failure) => switch (failure.reason) {
    FailureReason.noResponse => failNoResponse,
    FailureReason.invalidResume => failInvalidResume,
    FailureReason.stalled => failStalled,
    FailureReason.notConfirmed => failNotConfirmed,
    FailureReason.versionMismatch => failVersion,
    FailureReason.unverified => failUnverified,
    FailureReason.invalidMetadata => failInvalidMetadata,
    FailureReason.peerStopped => failPeerStopped,
    FailureReason.noSpace when failure.remote => failNoSpaceRemote,
    FailureReason.noSpace => failNoSpace(
      bytes(failure.needed ?? 0),
      bytes(failure.available ?? 0),
    ),
    FailureReason.integrity => failIntegrity,
    FailureReason.connectionLost => failConnectionLost,
    FailureReason.corrupted => failCorrupted,
    FailureReason.fileChanged => failFileChanged,
    FailureReason.sourceMissing => failSourceMissing,
    FailureReason.writeFailed => failWrite(failure.detail ?? ''),
    FailureReason.metadataTooLarge => failMetadataTooLarge,
    FailureReason.unknown => failGeneric,
  };
}
