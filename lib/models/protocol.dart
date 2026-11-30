import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Control messages exchanged as small authenticated BYTES payloads.
/// File data never travels here; it flows through native record streams.
enum MessageType {
  /// sender → receiver, right after connecting: who is sending.
  hello,

  /// sender → receiver: metadata of the next file.
  transferInit,

  /// receiver → sender: byte offset the receiver already holds.
  transferResume,

  /// receiver → sender: bytes durably received (progress + liveness).
  progress,

  pause,
  resume,

  /// sender → receiver: SHA-256 of the whole file, after the last record.
  complete,

  /// receiver → sender: file saved and its SHA-256 matched.
  verified,

  error,
  cancel,

  /// sender → receiver: number of files and total bytes in this session.
  batch,
}

/// `[1 byte type][JSON payload][32 byte HMAC-SHA256]`.
class ProtocolMessage {
  final MessageType type;
  final Map<String, dynamic> payload;

  const ProtocolMessage({required this.type, required this.payload});

  static const int _tagLength = 32;

  Uint8List toBytes() {
    final json = utf8.encode(jsonEncode(payload));
    final result = Uint8List(1 + json.length);
    result[0] = type.index;
    result.setRange(1, result.length, json);
    return result;
  }

  Uint8List authenticatedBytes(Uint8List key) {
    final body = toBytes();
    final tag = Hmac(sha256, key).convert(body).bytes;
    return Uint8List(body.length + _tagLength)
      ..setRange(0, body.length, body)
      ..setRange(body.length, body.length + _tagLength, tag);
  }

  /// Throws [FormatException] when the tag does not match [key].
  factory ProtocolMessage.fromAuthenticatedBytes(Uint8List bytes, Uint8List key) {
    if (bytes.length < _tagLength + 2) {
      throw const FormatException('Missing authentication');
    }
    final body = Uint8List.sublistView(bytes, 0, bytes.length - _tagLength);
    final tag = Hmac(sha256, key).convert(body).bytes;
    var difference = 0;
    for (var i = 0; i < _tagLength; i++) {
      difference |= tag[i] ^ bytes[body.length + i];
    }
    if (difference != 0) throw const FormatException('Invalid authentication');
    return ProtocolMessage.fromBytes(body);
  }

  factory ProtocolMessage.fromBytes(Uint8List bytes) {
    if (bytes.isEmpty) throw const FormatException('Empty protocol message');
    final index = bytes[0];
    if (index >= MessageType.values.length) {
      throw FormatException('Unknown message type: $index');
    }
    final decoded = jsonDecode(utf8.decode(Uint8List.sublistView(bytes, 1)));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Malformed payload');
    }
    return ProtocolMessage(type: MessageType.values[index], payload: decoded);
  }

  String? get transferId => payload['tid'] as String?;
}

class HelloPayload {
  final int protocolVersion;
  final String deviceId;
  final String deviceName;

  /// Whether Wi-Fi is on at the sender; without it the link stays on Bluetooth.
  final bool? wifiEnabled;

  const HelloPayload({
    required this.protocolVersion,
    required this.deviceId,
    required this.deviceName,
    this.wifiEnabled,
  });

  Map<String, dynamic> toJson() => {
    'v': protocolVersion,
    'id': deviceId,
    'n': deviceName,
    'w': ?wifiEnabled,
  };

  factory HelloPayload.fromJson(Map<String, dynamic> json) => HelloPayload(
    protocolVersion: json['v'] as int,
    deviceId: json['id'] as String,
    deviceName: json['n'] as String,
    wifiEnabled: json['w'] as bool?,
  );
}

class BatchPayload {
  final int fileCount;
  final int totalBytes;

  const BatchPayload({required this.fileCount, required this.totalBytes});

  Map<String, dynamic> toJson() => {'c': fileCount, 'b': totalBytes};

  factory BatchPayload.fromJson(Map<String, dynamic> json) => BatchPayload(
    fileCount: json['c'] as int,
    totalBytes: json['b'] as int,
  );
}

/// Sent before a file's data stream starts.
class TransferInitPayload {
  final String transferId;
  final String fileName;
  final int fileSize;
  final String? mimeType;

  const TransferInitPayload({
    required this.transferId,
    required this.fileName,
    required this.fileSize,
    this.mimeType,
  });

  Map<String, dynamic> toJson() => {
    'tid': transferId,
    'fn': fileName,
    'fs': fileSize,
    'mt': mimeType,
  };

  factory TransferInitPayload.fromJson(Map<String, dynamic> json) =>
      TransferInitPayload(
        transferId: json['tid'] as String,
        fileName: json['fn'] as String,
        fileSize: json['fs'] as int,
        mimeType: json['mt'] as String?,
      );
}
