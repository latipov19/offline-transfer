/// Formatting helpers for Offline Transfer.
library;

/// Human-readable size: 512 B, 12.4 KB, 3.1 MB, 1.20 GB.
String formatBytes(int bytes) {
  if (bytes < 0) return '—';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

/// Throughput in bytes per second, e.g. "18.4 MB/s".
String formatSpeed(double bytesPerSecond) {
  if (!bytesPerSecond.isFinite || bytesPerSecond <= 0) return '—';
  if (bytesPerSecond < 1024) return '${bytesPerSecond.toStringAsFixed(0)} B/s';
  if (bytesPerSecond < 1024 * 1024) {
    return '${(bytesPerSecond / 1024).toStringAsFixed(0)} KB/s';
  }
  return '${(bytesPerSecond / (1024 * 1024)).toStringAsFixed(1)} MB/s';
}

/// Remaining time, e.g. "45s", "3m 05s", "1h 12m"; "—" when unknown.
String formatDuration(double? seconds) {
  if (seconds == null || !seconds.isFinite || seconds < 0) return '—';
  final total = seconds.ceil();
  if (total < 60) return '${total}s';
  if (total < 3600) {
    return '${total ~/ 60}m ${(total % 60).toString().padLeft(2, '0')}s';
  }
  return '${total ~/ 3600}h ${((total % 3600) ~/ 60).toString().padLeft(2, '0')}m';
}
