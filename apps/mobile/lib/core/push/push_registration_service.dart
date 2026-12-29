import 'dart:async';
import 'dart:io';

import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:flutter/services.dart';

class PushRegistrationService {
  PushRegistrationService({
    required PushGateway gateway,
    bool? isAndroid,
  })  : _gateway = gateway,
        _isAndroid = isAndroid ?? Platform.isAndroid;

  final bool _isAndroid;

  static const _channel = MethodChannel('starry/push');

  final PushGateway _gateway;
  Map<String, dynamic>? _deviceInfo;
  String? _clientId;
  bool _configured = false;
  bool _authenticated = false;
  bool _starting = false;
  bool _started = false;
  Timer? _retry;
  String? _registered;
  WebSocket? _socket;
  Timer? _reconnect;
  int _generation = 0;
  int _failures = 0;
  bool _connecting = false;

  void _stopStream() {
    _generation++;
    _reconnect?.cancel();
    _connecting = false;
    _failures = 0;
    unawaited(_socket?.close());
    _socket = null;
  }

  Future<void> _listen(int generation) async {
    final gateway = _gateway;
    if (!const bool.fromEnvironment('STARRY_PUSH_WS') ||
        gateway is! HttpApiGateway ||
        _connecting ||
        !_authenticated ||
        generation != _generation ||
        _registered == null) {
      return;
    }
    final token = gateway.accessToken;
    if (token == null || token.isEmpty) return;
    final uri = gateway.config.endpoint('/proactive/stream');
    _connecting = true;
    WebSocket? connection;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      connection = await WebSocket.connect(
        uri.replace(scheme: uri.scheme == 'https' ? 'wss' : 'ws').toString(),
        customClient: client,
        headers: {
          'Authorization': 'Bearer $token',
          'X-Installation-Id': _deviceInfo!['installation_id']
        },
      ).timeout(const Duration(seconds: 15));
      if (generation != _generation || token != gateway.accessToken) return;
      _socket = connection;
      connection.pingInterval = const Duration(seconds: 30);
      final uptime = Stopwatch()..start();
      await for (final frame in connection) {
        if (generation != _generation || token != gateway.accessToken) break;
        if (frame is String && frame.length <= 4096) {
          await _channel.invokeMethod<void>('proactiveFrame', frame);
        }
      }
      if (uptime.elapsed.inMinutes >= 1) _failures = 0;
    } on Exception {
      // The Getui delivery and existing HTTP sync remain independent.
    } finally {
      client.close(force: true);
      unawaited(connection?.close());
      if (generation == _generation) {
        _socket = null;
        _connecting = false;
        if (_authenticated && token == gateway.accessToken) {
          const delays = [5, 15, 30, 60, 120, 300];
          final delay = delays[_failures.clamp(0, delays.length - 1)];
          _failures++;
          _reconnect = Timer(
              Duration(
                  seconds: delay, milliseconds: DateTime.now().microsecond * 3),
              () => unawaited(_listen(generation)));
        }
      }
    }
  }

  void resume() {
    if (_authenticated && _registered != null && !_connecting) {
      _reconnect?.cancel();
      unawaited(_listen(_generation));
    }
    if (_configured && _authenticated && !_starting && _registered == null) {
      unawaited(_startSdk());
    }
  }

  Future<void> initialize() async {
    if (!_isAndroid) return;
    _configured = await _channel.invokeMethod<bool>('isConfigured') ?? false;
    if (!_configured) return;
    _deviceInfo = Map<String, dynamic>.from(
      await _channel.invokeMapMethod<String, dynamic>('getDeviceInfo') ??
          const {},
    );
    if (_authenticated) unawaited(_startSdk());
  }

  Future<void> activate() async {
    _authenticated = true;
    if (!_configured) return;
    unawaited(_startSdk());
  }

  Future<void> _startSdk() async {
    if (_starting) return;
    _retry?.cancel();
    _starting = true;
    try {
      if (!_started) {
        await _channel.invokeMethod<void>('requestPermission');
        _started = await _channel.invokeMethod<bool>('initialize') ?? false;
      }
      if (!_started) return;
      await _loadClientId();
      await _registerIfReady();
    } on Exception {
      // Push registration is best-effort and must not delay app startup.
    } finally {
      _starting = false;
      if (_authenticated && _registered == null) {
        _retry = Timer(const Duration(minutes: 1), resume);
      }
    }
  }

  Future<void> _loadClientId() async {
    for (var attempt = 0; _authenticated && attempt < 10; attempt++) {
      _clientId = await _channel.invokeMethod<String>('getClientId');
      if (_clientId?.trim().isNotEmpty ?? false) return;
      await Future<void>.delayed(const Duration(seconds: 2));
    }
  }

  Future<void> deactivate() async {
    _stopStream();
    _authenticated = false;
    _retry?.cancel();
    _registered = null;
    if (_configured) {
      try {
        await _channel.invokeMethod<void>('deactivatePush');
      } on Exception {
        // Device unregistration must still run.
      }
    }
    final installationId = _deviceInfo?['installation_id'] as String?;
    if (!_configured || installationId == null) return;
    try {
      await _gateway.unregisterPushDevice(installationId);
    } on Exception {
      // Logout must still work if the server is temporarily unavailable.
    }
  }

  Future<void> _registerIfReady() async {
    final info = _deviceInfo;
    final clientId = _clientId;
    if (!_configured || !_authenticated || info == null || clientId == null) {
      return;
    }
    if (clientId.trim().isEmpty || clientId == _registered) return;
    final generation = _generation;
    await _gateway.registerPushDevice(
      installationId: info['installation_id'] as String,
      clientId: clientId,
      manufacturer: info['manufacturer'] as String?,
      model: info['model'] as String?,
      appVersion: info['app_version'] as String?,
    );
    if (_authenticated && generation == _generation) {
      _registered = clientId;
      unawaited(_listen(_generation));
    }
  }

  void dispose() {
    _stopStream();
    _authenticated = false;
    _retry?.cancel();
  }
}
