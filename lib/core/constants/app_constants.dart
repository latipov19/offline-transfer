class AppConstants {
  AppConstants._();

  // App info
  static const String appName = 'Offline Transfer';
  static const String appVersion = '1.2.0';

  /// v3: native AES-256-GCM record streams over Nearby STREAM payloads.
  static const int protocolVersion = 3;

  // Hive boxes
  static const String transferBox = 'transfers';
  static const String settingsBox = 'settings';

  // Settings keys
  static const String keyDeviceName = 'device_name';
  static const String keyThemeMode = 'theme_mode';
  static const String keyLanguage = 'language';

  // Transfer
  /// Plaintext bytes per sealed record; resume points are record boundaries.
  /// Must match SecureStream.RECORD_SIZE on the native side.
  static const int recordSize = 1 << 20;

  /// Nearby's hard limit for a single BYTES payload (control messages).
  static const int maxControlPayload = 32 * 1024;

  static const Duration responseTimeout = Duration(seconds: 30);
  static const Duration helloTimeout = Duration(seconds: 20);
  static const Duration stallTimeout = Duration(seconds: 45);
  static const Duration verificationTimeout = Duration(minutes: 3);
  static const Duration progressAckInterval = Duration(seconds: 1);

  // Nearby
  static const String serviceId = 'com.offlinetransfer.nearby';

  // File storage
  static const String receivedFolder = 'OfflineTransfer';
  static const String incomingFolder = '.incoming';

  // QR
  static const String qrPrefix = 'OT:';
  static const Duration qrLifetime = Duration(minutes: 5);

  // Security
  static const int keyLength = 32; // AES-256 key bytes

  /// Number of records needed for a file of [fileSize] bytes (at least 1).
  static int recordCount(int fileSize) =>
      fileSize <= 0 ? 1 : ((fileSize - 1) ~/ recordSize) + 1;
}
