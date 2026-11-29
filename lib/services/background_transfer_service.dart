import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android foreground service that keeps the CPU and Wi-Fi awake during a
/// transfer and shows its progress in a notification.
class BackgroundTransferService {
  static const _channel = MethodChannel('offline_transfer/background');

  /// [labels] localizes the notification: preparing, sending, receiving,
  /// progress (with a `{p}` percent placeholder) and channel.
  static Future<void> start({Map<String, String>? labels}) async {
    if (!kIsWeb && Platform.isAndroid) {
      await _channel.invokeMethod<void>('start', labels);
    }
  }

  static Future<void> stop() async {
    if (!kIsWeb && Platform.isAndroid) {
      await _channel.invokeMethod<void>('stop');
    }
  }
}
