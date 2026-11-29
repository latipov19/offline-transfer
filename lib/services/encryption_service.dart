import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import '../core/constants/app_constants.dart';

/// Session keys. Keys are ephemeral per pairing, shared only through the QR
/// code, never hardcoded and never logged.
///
/// Bulk encryption (AES-256-GCM) runs natively in the transfer engine, where it
/// is hardware accelerated; control messages are authenticated with HMAC-SHA256
/// (see ProtocolMessage).
class EncryptionService {
  EncryptionService._();
  static final EncryptionService instance = EncryptionService._();

  final Random _secureRandom = Random.secure();

  /// A cryptographically secure 256-bit key.
  Uint8List generateKey() {
    final key = Uint8List(AppConstants.keyLength);
    for (var i = 0; i < key.length; i++) {
      key[i] = _secureRandom.nextInt(256);
    }
    return key;
  }

  String encodeKey(Uint8List keyBytes) => base64Url.encode(keyBytes);

  Uint8List decodeKey(String encoded) => base64Url.decode(encoded);
}
