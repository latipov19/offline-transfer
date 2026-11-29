import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/services.dart';

enum EngineEventType { bytes, progress, sendDone, sendError, recvDone, recvError }

/// Event emitted by the native data plane.
class EngineEvent {
  final EngineEventType type;
  final String? transferId;
  final String? endpointId;
  final Uint8List? data;
  final int bytes;
  final String? sha256;
  final String? message;
  final bool cancelled;

  /// For [EngineEventType.recvError]: bytes durably saved for resuming.
  final int? checkpoint;
  final String? code;
  final int? needed;
  final int? available;

  const EngineEvent({
    required this.type,
    this.transferId,
    this.endpointId,
    this.data,
    this.bytes = 0,
    this.sha256,
    this.message,
    this.cancelled = false,
    this.checkpoint,
    this.code,
    this.needed,
    this.available,
  });

  static EngineEvent? fromMap(Map<Object?, Object?> map) {
    final type = switch (map['type']) {
      'bytes' => EngineEventType.bytes,
      'progress' => EngineEventType.progress,
      'sendDone' => EngineEventType.sendDone,
      'sendError' => EngineEventType.sendError,
      'recvDone' => EngineEventType.recvDone,
      'recvError' => EngineEventType.recvError,
      _ => null,
    };
    if (type == null) return null;
    return EngineEvent(
      type: type,
      transferId: map['transferId'] as String?,
      endpointId: map['endpointId'] as String?,
      data: map['data'] as Uint8List?,
      bytes: (map['bytes'] as num?)?.toInt() ?? 0,
      sha256: map['sha256'] as String?,
      message: map['message'] as String?,
      cancelled: map['cancelled'] == true,
      checkpoint: (map['checkpoint'] as num?)?.toInt(),
      code: map['code'] as String?,
      needed: (map['needed'] as num?)?.toInt(),
      available: (map['available'] as num?)?.toInt(),
    );
  }
}

/// Moves file data. The production implementation is native (Kotlin); tests
/// use an in-memory fake with the same contract.
abstract class TransferEngine {
  Stream<EngineEvent> get events;

  Future<void> accept(String endpointId);

  Future<void> sendBytes(String endpointId, Uint8List data);

  /// Streams [source] from [offset]; finishes with sendDone (whole-file SHA-256)
  /// or sendError.
  Future<void> startSend({
    required String endpointId,
    required String transferId,
    required Uint8List key,
    required String source,
    required int size,
    required int offset,
  });

  Future<void> pauseSend(String transferId);

  Future<void> resumeSend(String transferId);

  Future<void> cancelSend(String transferId);

  /// Writes the next matching stream into [partPath] from [offset]; finishes
  /// with recvDone (whole-file SHA-256) or recvError (with a checkpoint).
  Future<void> armReceive({
    required String transferId,
    required Uint8List key,
    required String partPath,
    required int offset,
    required int size,
  });

  Future<void> cancelReceive(String transferId);

  Future<void> reset();
}

class NativeTransferEngine implements TransferEngine {
  NativeTransferEngine._();
  static final NativeTransferEngine instance = NativeTransferEngine._();

  static const _methods = MethodChannel('offline_transfer/engine');
  static const _eventChannel = EventChannel('offline_transfer/engine/events');

  final _events = StreamController<EngineEvent>.broadcast();
  StreamSubscription<Object?>? _native;

  /// One permanent native subscription, so payloads are never dropped between
  /// Dart listeners.
  @override
  Stream<EngineEvent> get events {
    _native ??= _eventChannel.receiveBroadcastStream().listen(
      (raw) {
        if (raw is! Map) return;
        final event = EngineEvent.fromMap(raw);
        if (event != null) _events.add(event);
      },
      onError: (Object error) {
        developer.log('Engine event error: $error', name: 'TransferEngine');
      },
    );
    return _events.stream;
  }

  @override
  Future<void> accept(String endpointId) async {
    events; // ensure the native sink is attached before payloads arrive
    await _methods.invokeMethod<void>('accept', {'endpointId': endpointId});
  }

  @override
  Future<void> sendBytes(String endpointId, Uint8List data) =>
      _methods.invokeMethod<void>('sendBytes', {
        'endpointId': endpointId,
        'data': data,
      });

  @override
  Future<void> startSend({
    required String endpointId,
    required String transferId,
    required Uint8List key,
    required String source,
    required int size,
    required int offset,
  }) => _methods.invokeMethod<void>('startSend', {
    'endpointId': endpointId,
    'transferId': transferId,
    'key': key,
    'source': source,
    'size': size,
    'offset': offset,
  });

  @override
  Future<void> pauseSend(String transferId) =>
      _methods.invokeMethod<void>('pauseSend', {'transferId': transferId});

  @override
  Future<void> resumeSend(String transferId) =>
      _methods.invokeMethod<void>('resumeSend', {'transferId': transferId});

  @override
  Future<void> cancelSend(String transferId) =>
      _methods.invokeMethod<void>('cancelSend', {'transferId': transferId});

  @override
  Future<void> armReceive({
    required String transferId,
    required Uint8List key,
    required String partPath,
    required int offset,
    required int size,
  }) => _methods.invokeMethod<void>('armReceive', {
    'transferId': transferId,
    'key': key,
    'partPath': partPath,
    'offset': offset,
    'size': size,
  });

  @override
  Future<void> cancelReceive(String transferId) =>
      _methods.invokeMethod<void>('cancelReceive', {'transferId': transferId});

  @override
  Future<void> reset() async {
    try {
      await _methods.invokeMethod<void>('reset');
    } on MissingPluginException {
      // Not running on Android (tests, previews).
    }
  }
}

/// A file chosen with the system document picker. [uri] is a content URI the
/// app holds a persistable read grant for, so nothing is copied up front.
class PickedFile {
  final String uri;
  final String name;
  final int size;
  final String? mimeType;

  const PickedFile({
    required this.uri,
    required this.name,
    required this.size,
    this.mimeType,
  });
}

/// Device helpers backed by the same native channel.
class NativeFiles {
  NativeFiles._();
  static const _methods = MethodChannel('offline_transfer/engine');

  static Future<List<PickedFile>> pick({List<String> mimeTypes = const []}) async {
    final raw = await _methods.invokeListMethod<Map<Object?, Object?>>(
      'pickFiles',
      {'mimeTypes': mimeTypes},
    );
    return [
      for (final item in raw ?? const <Map<Object?, Object?>>[])
        PickedFile(
          uri: item['uri'] as String,
          name: item['name'] as String? ?? 'file',
          size: (item['size'] as num?)?.toInt() ?? -1,
          mimeType: item['mimeType'] as String?,
        ),
    ];
  }

  /// Whether [source] can still be read, and its current size.
  static Future<({bool exists, int size})> stat(String source) async {
    try {
      final raw = await _methods.invokeMapMethod<String, Object?>(
        'statSource',
        {'source': source},
      );
      return (
        exists: raw?['exists'] == true,
        size: (raw?['size'] as num?)?.toInt() ?? -1,
      );
    } on MissingPluginException {
      return (exists: false, size: -1);
    }
  }

  static Future<void> release(String source) async {
    try {
      await _methods.invokeMethod<void>('releaseSource', {'source': source});
    } on MissingPluginException {
      // Nothing to release off-device.
    }
  }

  static Future<bool> isWifiEnabled() async {
    try {
      return await _methods.invokeMethod<bool>('isWifiEnabled') ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return true;
    }
  }

  static Future<void> scanFile(String path) async {
    try {
      await _methods.invokeMethod<void>('scanFile', {'path': path});
    } on MissingPluginException {
      // Media scanning is Android-only.
    } on PlatformException {
      // Non-fatal: the file is saved either way.
    }
  }
}
