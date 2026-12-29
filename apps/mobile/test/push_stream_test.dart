import 'dart:async';
import 'dart:io';

import 'package:starry/core/config/app_config.dart';
import 'package:starry/core/push/push_registration_service.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Gateway extends HttpApiGateway {
  _Gateway(AppConfig config) : super(config: config);
  @override
  Future<void> registerPushDevice(
      {required String installationId,
      required String clientId,
      String? manufacturer,
      String? model,
      String? appVersion}) async {}
  @override
  Future<void> unregisterPushDevice(String installationId) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('registered device forwards a proactive frame and disconnects on logout',
      () async {
    final overrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() {
      HttpOverrides.global = overrides;
    });
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final gateway = _Gateway(
        AppConfig(apiBaseUri: Uri.parse('http://127.0.0.1:${server.port}')))
      ..accessToken = 'session';
    addTearDown(gateway.close);
    final service = PushRegistrationService(gateway: gateway, isAndroid: true);
    addTearDown(service.dispose);
    final received = Completer<String>();
    final disconnected = Completer<void>();
    const channel = MethodChannel('starry/push');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'initialize':
        case 'isConfigured':
          return true;
        case 'getDeviceInfo':
          return {'installation_id': 'device'};
        case 'getClientId':
          return 'client';
        case 'proactiveFrame':
          received.complete(call.arguments as String);
      }
      return null;
    });
    const frame = '{"kind":"role","event_id":"event","target":"chat"}';
    server.listen((request) async {
      expect(request.uri.path, '/api/v1/proactive/stream');
      expect(request.headers.value('authorization'), 'Bearer session');
      expect(request.headers.value('x-installation-id'), 'device');
      final socket = await WebSocketTransformer.upgrade(request);
      socket.listen((_) {}, onDone: () {
        socket.close();
        disconnected.complete();
      });
      socket.add(frame);
    });
    await service.initialize();
    await service.activate();
    expect(await received.future.timeout(const Duration(seconds: 5)), frame);
    await service.deactivate();
    await disconnected.future.timeout(const Duration(seconds: 5));
  }, skip: !const bool.fromEnvironment('STARRY_PUSH_WS'));
}
