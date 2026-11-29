import 'dart:developer' as developer;
import 'dart:io';

import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../models/protocol.dart';
import '../models/transfer_item.dart';

/// Transfer history and the state needed to resume interrupted transfers.
class TransferRepository {
  TransferRepository._();
  static final TransferRepository instance = TransferRepository._();

  late Box<TransferItem> _box;
  final _uuid = const Uuid();

  Future<void> init() async {
    _box = Hive.box<TransferItem>(AppConstants.transferBox);
  }

  /// Reuses an unfinished outgoing record for the same file and peer so the
  /// receiver can resume from its checkpoint.
  Future<TransferItem> findOrCreateOutgoing({
    required String fileName,
    required int fileSize,
    required String sourcePath,
    String? mimeType,
    String? peerDeviceId,
    String? peerDeviceName,
  }) async {
    for (final item in getAllTransfers()) {
      if (item.isSender &&
          !item.isComplete &&
          item.fileName == fileName &&
          item.fileSize == fileSize &&
          item.sourcePath == sourcePath &&
          item.peerDeviceId == peerDeviceId) {
        item
          ..peerDeviceName = peerDeviceName ?? item.peerDeviceName
          ..totalChunks = AppConstants.recordCount(fileSize)
          ..updatedAt = DateTime.now();
        await item.save();
        return item;
      }
    }
    return createTransfer(
      fileName: fileName,
      fileSize: fileSize,
      isSender: true,
      sourcePath: sourcePath,
      mimeType: mimeType,
      peerDeviceId: peerDeviceId,
      peerDeviceName: peerDeviceName,
    );
  }

  Future<TransferItem> upsertIncoming({
    required TransferInitPayload init,
    String? peerDeviceId,
    String? peerDeviceName,
  }) async {
    final existing = _box.get(init.transferId);
    if (existing != null && !existing.isSender) {
      existing
        ..fileName = init.fileName
        ..fileSize = init.fileSize
        ..totalChunks = AppConstants.recordCount(init.fileSize)
        ..mimeType = init.mimeType
        ..peerDeviceId = peerDeviceId ?? existing.peerDeviceId
        ..peerDeviceName = peerDeviceName ?? existing.peerDeviceName
        ..status = TransferStatus.connecting
        ..updatedAt = DateTime.now();
      await existing.save();
      return existing;
    }
    if (existing != null) {
      // Both roles on one device (only in tests): keep the outgoing record.
      return existing;
    }
    final item = TransferItem(
      transferId: init.transferId,
      fileName: init.fileName,
      fileSize: init.fileSize,
      totalChunks: AppConstants.recordCount(init.fileSize),
      isSender: false,
      mimeType: init.mimeType,
      peerDeviceId: peerDeviceId,
      peerDeviceName: peerDeviceName,
      status: TransferStatus.connecting,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await _box.put(item.transferId, item);
    return item;
  }

  Future<TransferItem> createTransfer({
    required String fileName,
    required int fileSize,
    required bool isSender,
    String? sourcePath,
    String? sourceHash,
    String? peerDeviceId,
    String? peerDeviceName,
    String? mimeType,
  }) async {
    final item = TransferItem(
      transferId: _uuid.v4(),
      fileName: fileName,
      fileSize: fileSize,
      sourceHash: sourceHash,
      sourcePath: sourcePath,
      totalChunks: AppConstants.recordCount(fileSize),
      isSender: isSender,
      peerDeviceId: peerDeviceId,
      peerDeviceName: peerDeviceName,
      mimeType: mimeType,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await _box.put(item.transferId, item);
    _log('[REPO] Created transfer: ${item.transferId} (${item.fileName})');
    return item;
  }

  Future<void> updateProgress({
    required String transferId,
    required int bytesTransferred,
    TransferStatus? status,
    String? destinationPath,
  }) async {
    final item = _box.get(transferId);
    if (item == null) return;
    item
      ..bytesTransferred = bytesTransferred
      ..lastConfirmedChunk = bytesTransferred ~/ AppConstants.recordSize - 1
      ..updatedAt = DateTime.now();
    if (status != null) item.status = status;
    if (destinationPath != null) item.destinationPath = destinationPath;
    await item.save();
  }

  Future<void> updateStatus(String transferId, TransferStatus status) async {
    final item = _box.get(transferId);
    if (item == null) return;
    item
      ..status = status
      ..updatedAt = DateTime.now();
    await item.save();
  }

  TransferItem? getTransfer(String transferId) => _box.get(transferId);

  List<TransferItem> getAllTransfers() =>
      _box.values.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  List<TransferItem> getResumableTransfers() =>
      _box.values.where((t) => t.isResumable).toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  /// Removes the record and, for unfinished downloads, the partial data.
  Future<void> deleteTransfer(String transferId) async {
    final item = _box.get(transferId);
    if (item != null && !item.isSender && !item.isComplete) {
      await _deletePartial(item.destinationPath);
    }
    await _box.delete(transferId);
  }

  Future<void> clearCompleted() async {
    final keys = _box.values
        .where(
          (t) =>
              t.status == TransferStatus.completed ||
              t.status == TransferStatus.cancelled,
        )
        .map((t) => t.transferId)
        .toList();
    await _box.deleteAll(keys);
  }

  Future<void> _deletePartial(String? partPath) async {
    if (partPath == null || !partPath.endsWith('.part')) return;
    for (final path in [partPath, '$partPath.json', '$partPath.ckpt']) {
      try {
        final file = File(path);
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
  }

  void _log(String msg) => developer.log(msg, name: 'TransferRepository');
}
