/// Formatting helpers for Offline Transfer.
library;

/// Unit labels and number style for one language (see `AppLocalizations.units`).
class Units {
  const Units({
    required this.b,
    required this.kb,
    required this.mb,
    required this.gb,
    required this.perSecond,
    required this.decimal,
    required this.seconds,
    required this.minutes,
    required this.hours,
  });

  final String b;
  final String kb;
  final String mb;
  final String gb;
  final String perSecond;
  final String decimal;
  final String Function(String s) seconds;
  final String Function(String m, String s) minutes;
  final String Function(String h, String m) hours;

  static const english = Units(
    b: 'B',
    kb: 'KB',
    mb: 'MB',
    gb: 'GB',
    perSecond: '/s',
    decimal: '.',
    seconds: _enSeconds,
    minutes: _enMinutes,
    hours: _enHours,
  );

  String _fixed(double value, int digits) =>
      value.toStringAsFixed(digits).replaceAll('.', decimal);
}

String _enSeconds(String s) => '${s}s';
String _enMinutes(String m, String s) => '${m}m ${s}s';
String _enHours(String h, String m) => '${h}h ${m}m';

/// Human-readable size: 512 B, 12.4 KB, 3.1 MB, 1.20 GB.
String formatBytes(int bytes, [Units units = Units.english]) {
  if (bytes < 0) return '—';
  if (bytes < 1024) return '$bytes ${units.b}';
  if (bytes < 1024 * 1024) return '${units._fixed(bytes / 1024, 1)} ${units.kb}';
  if (bytes < 1024 * 1024 * 1024) {
    return '${units._fixed(bytes / (1024 * 1024), 1)} ${units.mb}';
  }
  return '${units._fixed(bytes / (1024 * 1024 * 1024), 2)} ${units.gb}';
}

/// Throughput in bytes per second, e.g. "18.4 MB/s".
String formatSpeed(double bytesPerSecond, [Units units = Units.english]) {
  if (!bytesPerSecond.isFinite || bytesPerSecond <= 0) return '—';
  if (bytesPerSecond < 1024) {
    return '${bytesPerSecond.toStringAsFixed(0)} ${units.b}${units.perSecond}';
  }
  if (bytesPerSecond < 1024 * 1024) {
    return '${(bytesPerSecond / 1024).toStringAsFixed(0)} ${units.kb}${units.perSecond}';
  }
  return '${units._fixed(bytesPerSecond / (1024 * 1024), 1)} ${units.mb}${units.perSecond}';
}

/// Remaining time, e.g. "45s", "3m 05s", "1h 12m"; "—" when unknown.
String formatDuration(double? seconds, [Units units = Units.english]) {
  if (seconds == null || !seconds.isFinite || seconds < 0) return '—';
  final total = seconds.ceil();
  String two(int value) => value.toString().padLeft(2, '0');
  if (total < 60) return units.seconds('$total');
  if (total < 3600) return units.minutes('${total ~/ 60}', two(total % 60));
  return units.hours('${total ~/ 3600}', two((total % 3600) ~/ 60));
}
