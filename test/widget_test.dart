import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_transfer/core/constants/app_constants.dart';
import 'package:offline_transfer/core/utils/app_utils.dart';
import 'package:offline_transfer/l10n/l10n.dart';
import 'package:offline_transfer/l10n/locale_controller.dart';
import 'package:offline_transfer/models/transfer_item.dart';
import 'package:offline_transfer/models/pairing_info.dart';
import 'package:offline_transfer/models/protocol.dart';
import 'package:offline_transfer/services/encryption_service.dart';
import 'package:offline_transfer/services/transfer_service.dart';
import 'package:offline_transfer/widgets/file_visuals.dart';

void main() {
  group('EncryptionService', () {
    final enc = EncryptionService.instance;

    test('generates distinct 256-bit keys', () {
      final a = enc.generateKey();
      final b = enc.generateKey();
      expect(a.length, 32);
      expect(a, isNot(equals(b)));
    });

  });

  group('Localization', () {
    final en = lookupAppLocalizations(const Locale('en'));
    final uz = lookupAppLocalizations(const Locale('uz'));
    final ru = lookupAppLocalizations(const Locale('ru'));

    test('the app speaks Uzbek, Russian and English', () {
      expect(
        AppLocalizations.supportedLocales.map((l) => l.languageCode).toSet(),
        {'uz', 'ru', 'en'},
      );
      expect(uz.send, 'Yuborish');
      expect(ru.send, 'Отправить');
      expect(en.send, 'Send');
    });

    test('Russian plurals agree with the number', () {
      expect(ru.fileCount(1), '1 файл');
      expect(ru.fileCount(3), '3 файла');
      expect(ru.fileCount(5), '5 файлов');
      expect(ru.fileCount(21), '21 файл');
      expect(ru.receivedFiles(12), 'Получено 12 файлов');
      expect(uz.fileCount(5), '5 ta fayl');
      expect(en.fileCount(1), '1 file');
      expect(en.fileCount(2), '2 files');
    });

    test('units and durations follow the language', () {
      expect(en.bytes(1536), '1.5 KB');
      expect(ru.bytes(1536), '1,5 КБ');
      expect(uz.bytes(3 * 1024 * 1024 * 1024), '3,00 GB');
      expect(ru.speedOf(18.4 * 1024 * 1024), '18,4 МБ/с');
      expect(uz.durationOf(185), '3 daq 05 s');
      expect(ru.durationOf(4320), '1 ч 12 мин');
    });

    test('every failure reason has text in every language', () {
      for (final l in [en, uz, ru]) {
        for (final reason in FailureReason.values) {
          final text = l.failure(TransferFailure(reason, needed: 10, available: 5, detail: 'x'));
          expect(text.trim(), isNotEmpty, reason: '${l.localeName} ${reason.name}');
        }
        for (final status in TransferStatus.values) {
          expect(l.statusLabel(status), isNotEmpty);
        }
      }
      expect(
        ru.failure(const TransferFailure(FailureReason.noSpace, needed: 2048, available: 1024)),
        'Недостаточно памяти. Нужно 2,0 КБ, свободно 1,0 КБ.',
      );
      expect(
        uz.failure(const TransferFailure(FailureReason.noSpace, remote: true)),
        uz.failNoSpaceRemote,
      );
    });

    test('the credit keeps the author name in every language', () {
      for (final l in [en, uz, ru]) {
        expect(l.createdBy('Latipov'), contains('Latipov'));
      }
      expect(uz.createdBy('Latipov'), 'Latipov tomonidan yaratilgan');
    });

    test('device languages resolve to a supported one', () {
      expect(LocaleController.resolve(const [Locale('ru', 'RU')]), const Locale('ru'));
      expect(LocaleController.resolve(const [Locale('de'), Locale('uz')]), const Locale('uz'));
      expect(LocaleController.resolve(const [Locale('fr')]), const Locale('en'));
      expect(LocaleController.resolve(null), const Locale('en'));
    });
  });

  group('PairingInfo', () {
    PairingInfo pairing() => PairingInfo.generate(
      sessionId: 'test-session-123',
      deviceId: 'device-abc',
      deviceName: 'Test Phone',
    );

    test('QR string round-trips', () {
      final original = pairing();
      final qr = original.toQrString();
      expect(qr.startsWith(AppConstants.qrPrefix), isTrue);
      final parsed = PairingInfo.fromQrString(qr);
      expect(parsed.sessionId, original.sessionId);
      expect(parsed.deviceId, original.deviceId);
      expect(parsed.deviceName, original.deviceName);
      expect(parsed.protocolVersion, AppConstants.protocolVersion);
      expect(parsed.sessionKey, original.sessionKey);
    });

    test('rejects foreign QR codes', () {
      expect(() => PairingInfo.fromQrString('INVALID:data'), throwsFormatException);
    });

    test('fresh codes are valid and carry a 32-byte key', () {
      final info = pairing();
      expect(info.isValid, isTrue);
      expect(info.keyBytes, equals(base64Url.decode(info.sessionKey)));
      expect(info.keyBytes.length, 32);
    });

    test('expired codes are invalid', () {
      final old = PairingInfo(
        sessionId: 's',
        deviceId: 'd',
        deviceName: 'n',
        protocolVersion: AppConstants.protocolVersion,
        sessionKey: pairing().sessionKey,
        timestamp: DateTime.now()
            .subtract(AppConstants.qrLifetime + const Duration(seconds: 1))
            .millisecondsSinceEpoch,
      );
      expect(old.isValid, isFalse);
      expect(old.isSameProtocol, isTrue);
    });
  });

  group('Protocol', () {
    test('every message type survives authentication', () {
      final key = EncryptionService.instance.generateKey();
      for (final type in MessageType.values) {
        final bytes = ProtocolMessage(type: type, payload: {'tid': 'x', 'n': type.index})
            .authenticatedBytes(key);
        final parsed = ProtocolMessage.fromAuthenticatedBytes(bytes, key);
        expect(parsed.type, type);
        expect(parsed.payload['n'], type.index);
        expect(parsed.transferId, 'x');
      }
    });

    test('rejects empty and unknown messages', () {
      expect(() => ProtocolMessage.fromBytes(Uint8List(0)), throwsFormatException);
      expect(
        () => ProtocolMessage.fromBytes(Uint8List.fromList([250, 123, 125])),
        throwsFormatException,
      );
    });

    test('payload models round-trip', () {
      const init = TransferInitPayload(
        transferId: 'tid',
        fileName: 'video.mp4',
        fileSize: 5 * 1024 * 1024 * 1024,
        mimeType: 'video/mp4',
      );
      final parsed = TransferInitPayload.fromJson(init.toJson());
      expect(parsed.fileSize, init.fileSize);
      expect(parsed.mimeType, 'video/mp4');
      final batch = BatchPayload.fromJson(
        const BatchPayload(fileCount: 3, totalBytes: 99).toJson(),
      );
      expect(batch.fileCount, 3);
      final hello = HelloPayload.fromJson(
        const HelloPayload(protocolVersion: 3, deviceId: 'a', deviceName: 'b').toJson(),
      );
      expect(hello.deviceName, 'b');
    });

    test('control messages stay far below the Nearby BYTES limit', () {
      final key = EncryptionService.instance.generateKey();
      final bytes = ProtocolMessage(
        type: MessageType.transferInit,
        payload: TransferInitPayload(
          transferId: 'f' * 36,
          fileName: 'n' * 255,
          fileSize: 1 << 40,
          mimeType: 'application/octet-stream',
        ).toJson(),
      ).authenticatedBytes(key);
      expect(bytes.length, lessThan(AppConstants.maxControlPayload));
    });
  });

  group('Records', () {
    test('record count rounds up and is never zero', () {
      expect(AppConstants.recordCount(0), 1);
      expect(AppConstants.recordCount(1), 1);
      expect(AppConstants.recordCount(AppConstants.recordSize), 1);
      expect(AppConstants.recordCount(AppConstants.recordSize + 1), 2);
      // 20 GiB stays well within the native 32-bit record index.
      expect(AppConstants.recordCount(20 << 30), 20 * 1024);
    });
  });

  group('Formatting', () {
    test('bytes', () {
      expect(formatBytes(512), '512 B');
      expect(formatBytes(1536), '1.5 KB');
      expect(formatBytes(5 * 1024 * 1024), '5.0 MB');
      expect(formatBytes(3 * 1024 * 1024 * 1024), '3.00 GB');
    });

    test('speed and duration', () {
      expect(formatSpeed(0), '—');
      expect(formatSpeed(18.4 * 1024 * 1024), '18.4 MB/s');
      expect(formatDuration(null), '—');
      expect(formatDuration(42), '42s');
      expect(formatDuration(185), '3m 05s');
      expect(formatDuration(4320), '1h 12m');
    });

    test('progress exposes fraction and ETA', () {
      const progress = TransferProgress(
        transferId: 't',
        fileName: 'f',
        outgoing: true,
        bytesTransferred: 50,
        totalBytes: 200,
        speedBps: 10 * 1024,
        status: TransferProgressStatus.transferring,
      );
      expect(progress.progressFraction, 0.25);
      expect(progress.eta, closeTo(150 / (10 * 1024), 1e-9));
    });
  });

  group('File kinds', () {
    test('maps extensions case-insensitively', () {
      expect(fileKindOf('Holiday.JPG'), FileKind.image);
      expect(fileKindOf('clip.mkv'), FileKind.video);
      expect(fileKindOf('app.apk'), FileKind.app);
      expect(fileKindOf('README'), FileKind.other);
      expect(mimeTypesFor(FileKind.video), ['video/*']);
    });
  });
}
