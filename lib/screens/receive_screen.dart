import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../models/pairing_info.dart';
import '../services/nearby_service.dart';
import '../services/storage_service.dart';
import '../widgets/transfer_panels.dart';
import 'transfer_screen.dart';

class ReceiveScreen extends StatefulWidget {
  const ReceiveScreen({super.key});

  @override
  State<ReceiveScreen> createState() => _ReceiveScreenState();
}

class _ReceiveScreenState extends State<ReceiveScreen> {
  String _qrData = '';
  String _status = 'Preparing a secure code…';
  String? _deviceName;
  bool _connected = false;
  bool _navigated = false;
  StreamSubscription<String>? _connectionSub;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _connectionSub?.cancel();
    _refreshTimer?.cancel();
    if (!_navigated) NearbyService.instance.stopAll();
    super.dispose();
  }

  Future<void> _start() async {
    try {
      final deviceId = await StorageService.instance.getDeviceId();
      final deviceName = await StorageService.instance.getDeviceName();
      final sessionId = const Uuid().v4();
      final pairing = PairingInfo.generate(
        sessionId: sessionId,
        deviceId: deviceId,
        deviceName: deviceName,
      );
      NearbyService.instance.setSession(sessionId: sessionId, sessionKey: pairing.keyBytes);
      if (!mounted) return;
      setState(() {
        _qrData = pairing.toQrString();
        _deviceName = deviceName;
        _status = 'Starting…';
      });

      await _connectionSub?.cancel();
      _connectionSub = NearbyService.instance.connectionStream.listen(_onConnected);
      await NearbyService.instance.startAdvertising(
        deviceName: deviceName,
        sessionId: sessionId,
        onConnectionRequest: _onConnectionRequest,
      );
      if (mounted) setState(() => _status = 'Waiting for the sender to scan…');

      // Codes expire after 5 minutes; rotate a little earlier.
      _refreshTimer?.cancel();
      _refreshTimer = Timer(const Duration(minutes: 4), () {
        if (mounted && !_connected) _refresh();
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _status = 'Could not start. Make sure Bluetooth and Wi-Fi are on, then refresh.',
        );
      }
    }
  }

  Future<void> _refresh() async {
    if (!mounted || _connected) return;
    setState(() {
      _qrData = '';
      _status = 'Refreshing code…';
    });
    _refreshTimer?.cancel();
    await _connectionSub?.cancel();
    await NearbyService.instance.stopAll();
    await _start();
  }

  void _onConnectionRequest(String endpointId, String endpointName) {
    NearbyService.instance.acceptConnection(endpointId: endpointId);
    if (mounted) setState(() => _status = 'Pairing securely…');
  }

  void _onConnected(String endpointId) {
    if (!mounted || _navigated) return;
    _navigated = true;
    _connected = true;
    _refreshTimer?.cancel();
    _connectionSub?.cancel();
    HapticFeedback.mediumImpact();
    NearbyService.instance.stopAdvertising();
    Navigator.of(context).pushReplacement(
      CupertinoPageRoute<void>(
        builder: (_) => TransferScreen(
          isReceiver: true,
          sessionKey: NearbyService.instance.sessionKey!,
          peerName: NearbyService.instance.connectedDeviceName ?? 'Sender',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ReceivePanel(
    qrData: _qrData,
    status: _status,
    deviceName: _deviceName,
    connected: _connected,
    onRefresh: _refresh,
  );
}
