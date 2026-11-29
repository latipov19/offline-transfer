import 'package:hive/hive.dart';

part 'transfer_item.g.dart';

@HiveType(typeId: 0)
enum TransferStatus {
  @HiveField(0)
  pending,

  @HiveField(1)
  connecting,

  @HiveField(2)
  transferring,

  @HiveField(3)
  paused,

  @HiveField(4)
  completed,

  @HiveField(5)
  failed,

  @HiveField(6)
  cancelled,

  @HiveField(7)
  verifying,
}

@HiveType(typeId: 1)
class TransferItem extends HiveObject {
  @HiveField(0)
  late String transferId;

  @HiveField(1)
  late String fileName;

  @HiveField(2)
  late int fileSize;

  @HiveField(3)
  late String? sourceHash;

  @HiveField(4)
  late String? sourcePath;

  @HiveField(5)
  late String? destinationPath;

  @HiveField(6)
  late int bytesTransferred;

  @HiveField(7)
  late int lastConfirmedChunk;

  @HiveField(8)
  late int totalChunks;

  @HiveField(9)
  late TransferStatus status;

  @HiveField(10)
  late DateTime createdAt;

  @HiveField(11)
  late DateTime updatedAt;

  @HiveField(12)
  late String? peerDeviceId;

  @HiveField(13)
  late String? peerDeviceName;

  @HiveField(14)
  late bool isSender;

  @HiveField(15)
  late String? mimeType;

  TransferItem({
    required this.transferId,
    required this.fileName,
    required this.fileSize,
    this.sourceHash,
    this.sourcePath,
    this.destinationPath,
    this.bytesTransferred = 0,
    this.lastConfirmedChunk = -1,
    required this.totalChunks,
    this.status = TransferStatus.pending,
    required this.createdAt,
    required this.updatedAt,
    this.peerDeviceId,
    this.peerDeviceName,
    required this.isSender,
    this.mimeType,
  });

  double get progress => fileSize > 0 ? bytesTransferred / fileSize : 0.0;

  bool get isComplete => status == TransferStatus.completed;
}
