import 'dart:async';
import 'dart:developer' as developer;
import 'dart:typed_data';

import 'package:nearby_connections/nearby_connections.dart';

import '../core/constants/app_constants.dart';
import 'transfer_engine.dart';

/// Connection states for the state machine.
enum ConnectionState {
  idle,
  advertising,
  discovering,
  pairing,
  connecting,
  connected,
  transferring,
  paused,
  reconnecting,
  disconnected,
  failed,
}

/// Advertising, discovery and connection lifecycle (via nearby_connections);
/// connections are accepted by the native [TransferEngine], which also carries
/// every payload. UI observes the streams exposed here.
class NearbyService {
  NearbyService._();
  static final NearbyService instance = NearbyService._();

  final Nearby _nearby = Nearby();
  TransferEngine get _engine => NativeTransferEngine.instance;

  // ── State ──────────────────────────────────────────────────────────────
  ConnectionState _state = ConnectionState.idle;
  ConnectionState get state => _state;

  String? _connectedEndpointId;
  String? _acceptedEndpointId;
  String? _connectedDeviceName;
  String? _sessionId;
  Uint8List? _sessionKey;

  String? get connectedEndpointId => _connectedEndpointId;
  String? get connectedDeviceName => _connectedDeviceName;

  // ── Streams ────────────────────────────────────────────────────────────
  static const int _maxBuffered = 256;
  final _stateController = StreamController<ConnectionState>.broadcast();
  final List<Uint8List> _payloadBuffer = [];
  late final StreamController<Uint8List> _payloadController =
      StreamController<Uint8List>.broadcast(onListen: _flushBuffer);
  final _connectionController = StreamController<String>.broadcast();
  final _disconnectionController = StreamController<String>.broadcast();
  StreamSubscription<EngineEvent>? _engineSubscription;

  Stream<ConnectionState> get stateStream => _stateController.stream;
  Stream<Uint8List> get payloadStream => _payloadController.stream;
  Stream<String> get connectionStream => _connectionController.stream;
  Stream<String> get disconnectionStream => _disconnectionController.stream;

  void _flushBuffer() {
    while (_payloadBuffer.isNotEmpty && !_payloadController.isClosed) {
      _payloadController.add(_payloadBuffer.removeAt(0));
    }
  }

  void _listenToEngine() {
    _engineSubscription ??= _engine.events.listen((event) {
      if (event.type != EngineEventType.bytes || event.data == null) return;
      final expected = _acceptedEndpointId ?? _connectedEndpointId;
      if (expected != null && event.endpointId != expected) return;
      final data = event.data!;
      if (_payloadController.hasListener) {
        _payloadController.add(data);
      } else if (_payloadBuffer.length < _maxBuffered) {
        _payloadBuffer.add(data);
      }
    });
  }

  // ── Advertising (receiver) ─────────────────────────────────────────────

  Future<void> startAdvertising({
    required String deviceName,
    required String sessionId,
    required void Function(String endpointId, String endpointName)
    onConnectionRequest,
  }) async {
    _updateState(ConnectionState.advertising);
    _log('[NEARBY] Starting advertising as: $deviceName');

    try {
      await _nearby.startAdvertising(
        '${AppConstants.qrPrefix}$sessionId',
        Strategy.P2P_POINT_TO_POINT,
        onConnectionInitiated: (endpointId, connectionInfo) {
          _log('[NEARBY] Connection request from: ${connectionInfo.endpointName}');
          _connectedDeviceName = connectionInfo.endpointName;
          _updateState(ConnectionState.pairing);
          onConnectionRequest(endpointId, connectionInfo.endpointName);
        },
        onConnectionResult: (endpointId, status) {
          if (status == Status.CONNECTED) {
            _log('[NEARBY] Connection established: $endpointId');
            _connectedEndpointId = endpointId;
            _updateState(ConnectionState.connected);
            // Free the radio for the transfer.
            stopAdvertising();
            _addIfOpen(_connectionController, endpointId);
          } else {
            _log('[NEARBY] Connection failed/rejected: $status');
            _acceptedEndpointId = null;
            _updateState(ConnectionState.failed);
          }
        },
        onDisconnected: _onDisconnected,
        serviceId: AppConstants.serviceId,
      );
    } catch (e) {
      _log('[NEARBY] startAdvertising error: $e');
      _updateState(ConnectionState.failed);
      rethrow;
    }
  }

  Future<void> stopAdvertising() async {
    try {
      await _nearby.stopAdvertising();
    } catch (_) {}
    if (_state == ConnectionState.advertising) {
      _updateState(ConnectionState.idle);
    }
  }

  // ── Discovery (sender) ─────────────────────────────────────────────────

  Future<void> startDiscovery({
    required String deviceName,
    required void Function(String endpointId, String endpointName) onEndpointFound,
    required void Function(String endpointId) onEndpointLost,
  }) async {
    _updateState(ConnectionState.discovering);
    _log('[NEARBY] Starting discovery...');

    try {
      await _nearby.startDiscovery(
        deviceName,
        Strategy.P2P_POINT_TO_POINT,
        onEndpointFound: (endpointId, endpointName, serviceId) {
          _log('[NEARBY] Found endpoint: $endpointName');
          onEndpointFound(endpointId, endpointName);
        },
        onEndpointLost: (endpointId) {
          _log('[NEARBY] Lost endpoint: $endpointId');
          if (endpointId != null) onEndpointLost(endpointId);
        },
        serviceId: AppConstants.serviceId,
      );
    } catch (e) {
      _log('[NEARBY] startDiscovery error: $e');
      _updateState(ConnectionState.failed);
      rethrow;
    }
  }

  Future<void> stopDiscovery() async {
    try {
      await _nearby.stopDiscovery();
    } catch (_) {}
  }

  // ── Connection ─────────────────────────────────────────────────────────

  Future<void> requestConnection({
    required String deviceName,
    required String endpointId,
  }) async {
    _updateState(ConnectionState.connecting);
    _log('[NEARBY] Requesting connection to: $endpointId');

    try {
      await _nearby.requestConnection(
        deviceName,
        endpointId,
        onConnectionInitiated: (endpointId, connectionInfo) {
          _log('[NEARBY] Connection initiated with: ${connectionInfo.endpointName}');
          _connectedDeviceName = connectionInfo.endpointName;
          _updateState(ConnectionState.pairing);
          // The sender trusts the endpoint it found via the QR session id.
          acceptConnection(endpointId: endpointId);
        },
        onConnectionResult: (endpointId, status) {
          if (status == Status.CONNECTED) {
            _log('[NEARBY] Connected to: $endpointId');
            _connectedEndpointId = endpointId;
            _updateState(ConnectionState.connected);
            stopDiscovery();
            _addIfOpen(_connectionController, endpointId);
          } else {
            _log('[NEARBY] Connection result failed: $status');
            _acceptedEndpointId = null;
            _updateState(ConnectionState.failed);
          }
        },
        onDisconnected: _onDisconnected,
      );
    } catch (e) {
      _log('[NEARBY] requestConnection error: $e');
      _updateState(ConnectionState.failed);
      rethrow;
    }
  }

  void _onDisconnected(String endpointId) {
    _log('[NEARBY] Disconnected from: $endpointId');
    if (_connectedEndpointId == endpointId || _acceptedEndpointId == endpointId) {
      _connectedEndpointId = null;
      _acceptedEndpointId = null;
      _updateState(ConnectionState.disconnected);
      _addIfOpen(_disconnectionController, endpointId);
    }
  }

  Future<void> acceptConnection({required String endpointId}) async {
    _acceptedEndpointId = endpointId;
    _listenToEngine();
    try {
      await _engine.accept(endpointId);
    } catch (e) {
      _log('[NEARBY] acceptConnection error: $e');
    }
  }

  Future<void> rejectConnection({required String endpointId}) async {
    try {
      await _nearby.rejectConnection(endpointId);
    } catch (_) {}
  }

  // ── Payload sending ────────────────────────────────────────────────────

  /// Sends one control message; data streams go through [TransferEngine].
  Future<void> sendPayload(Uint8List data) async {
    final endpointId = _connectedEndpointId;
    if (endpointId == null) {
      throw StateError('Not connected to any endpoint');
    }
    if (data.length > AppConstants.maxControlPayload) {
      throw StateError('Control message exceeds the Nearby payload limit');
    }
    await _engine.sendBytes(endpointId, data);
  }

  // ── Disconnect ─────────────────────────────────────────────────────────

  Future<void> disconnect() async {
    final endpointId = _connectedEndpointId;
    if (endpointId != null) {
      try {
        await _nearby.disconnectFromEndpoint(endpointId);
      } catch (_) {}
    }
    _connectedEndpointId = null;
    _acceptedEndpointId = null;
    _payloadBuffer.clear();
    _updateState(ConnectionState.idle);
  }

  Future<void> stopAll() async {
    await _engine.reset();
    try {
      await _nearby.stopAdvertising();
      await _nearby.stopDiscovery();
      await _nearby.stopAllEndpoints();
    } catch (_) {}
    _connectedEndpointId = null;
    _acceptedEndpointId = null;
    _payloadBuffer.clear();
    _updateState(ConnectionState.idle);
  }

  // ── Session ────────────────────────────────────────────────────────────

  void setSession({required String sessionId, required Uint8List sessionKey}) {
    _sessionId = sessionId;
    _sessionKey = sessionKey;
    _payloadBuffer.clear();
  }

  void clearPayloadBuffer() => _payloadBuffer.clear();

  String? get sessionId => _sessionId;
  Uint8List? get sessionKey => _sessionKey;

  // ── Helpers ────────────────────────────────────────────────────────────

  void _updateState(ConnectionState newState) {
    _state = newState;
    _addIfOpen(_stateController, newState);
  }

  void _addIfOpen<T>(StreamController<T> controller, T value) {
    if (!controller.isClosed) controller.add(value);
  }

  void _log(String message) => developer.log(message, name: 'NearbyService');

  void dispose() {
    _engineSubscription?.cancel();
    _engineSubscription = null;
    _stateController.close();
    _payloadController.close();
    _connectionController.close();
    _disconnectionController.close();
  }
}
