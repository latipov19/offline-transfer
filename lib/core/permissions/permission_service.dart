import 'dart:developer' as developer;
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

enum PermissionResult { granted, denied, permanentlyDenied, locationServiceOff }

/// Runtime permissions for Nearby Connections, per Android version.
class PermissionService {
  PermissionService._();
  static final PermissionService instance = PermissionService._();

  final _deviceInfoPlugin = DeviceInfoPlugin();
  int? _cachedSdkInt;

  /// [needsCamera] for the sender (QR scan); [needsStorage] for the receiver
  /// on Android 10 and lower, where writing to Download/ needs a permission.
  Future<PermissionResult> requestNearbyPermissions({
    bool needsCamera = true,
    bool needsStorage = false,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return PermissionResult.granted;

    final sdk = await _getAndroidSdkInt();
    _log('[PERMISSIONS] Android SDK: $sdk');

    final required = <Permission>[if (needsCamera) Permission.camera];
    final optional = <Permission>[];
    if (sdk >= 33) {
      // Android 13+: Wi-Fi and Bluetooth have their own "nearby" permissions.
      required.addAll([
        Permission.nearbyWifiDevices,
        Permission.bluetoothScan,
        Permission.bluetoothAdvertise,
        Permission.bluetoothConnect,
      ]);
      optional.add(Permission.notification); // progress notification
    } else if (sdk >= 31) {
      required.addAll([
        Permission.bluetoothScan,
        Permission.bluetoothAdvertise,
        Permission.bluetoothConnect,
        Permission.locationWhenInUse,
      ]);
    } else {
      required.addAll([Permission.bluetooth, Permission.locationWhenInUse]);
      if (needsStorage && sdk <= 29) required.add(Permission.storage);
    }

    final statuses = await [...required, ...optional].request();
    final denied = [
      for (final permission in required)
        if (!(statuses[permission]?.isGranted ?? false) &&
            !(statuses[permission]?.isLimited ?? false))
          permission,
    ];
    if (denied.isNotEmpty) {
      _log('[PERMISSIONS] Denied: ${denied.join(', ')}');
      final permanently = denied.any(
        (permission) => statuses[permission]?.isPermanentlyDenied ?? false,
      );
      return permanently ? PermissionResult.permanentlyDenied : PermissionResult.denied;
    }

    // Below Android 13 discovery silently finds nothing with Location off.
    if (sdk < 33) {
      try {
        final service = await Permission.locationWhenInUse.serviceStatus;
        if (service.isDisabled) return PermissionResult.locationServiceOff;
      } catch (e) {
        _log('[PERMISSIONS] Could not read location service status: $e');
      }
    }
    _log('[PERMISSIONS] All permissions granted');
    return PermissionResult.granted;
  }

  Future<bool> requestCamera() async {
    if (kIsWeb) return true;
    return (await Permission.camera.request()).isGranted;
  }

  Future<int> _getAndroidSdkInt() async {
    final cached = _cachedSdkInt;
    if (cached != null) return cached;
    try {
      final info = await _deviceInfoPlugin.androidInfo;
      return _cachedSdkInt = info.version.sdkInt;
    } catch (e) {
      _log('[PERMISSIONS] Could not get SDK int: $e');
    }
    return _cachedSdkInt = 21;
  }

  void _log(String message) => developer.log(message, name: 'PermissionService');
}
