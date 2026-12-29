import 'dart:io';
import 'package:starry/core/config/app_config.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/chat/presentation/widgets/chat_map_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('route snapshot survives a revisit but never an account switch', () {
    ChatMapCache.get('account1', 'route', 'a');
    ChatMapCache.put('account1', 'route', 'a', {'mode': 'walking'});
    expect(ChatMapCache.get('account1', 'route', 'a')?['mode'], 'walking');
    expect(ChatMapCache.get('account2', 'route', 'a'), isNull);
    expect(ChatMapCache.get('account1', 'route', 'a'), isNull);
    ChatMapCache.clear();
  });
  test('GET recovers once when a resumed connection drops', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final api = HttpApiGateway(
        config: AppConfig(
            apiBaseUri: Uri.parse('http://127.0.0.1:${server.port}')));
    addTearDown(() async {
      api.close();
      await server.close(force: true);
    });
    var calls = 0;
    server.listen((request) async {
      if (++calls == 1) {
        (await request.response.detachSocket(writeHeaders: false)).destroy();
        return;
      }
      request.response.write('{"distance":622}');
      await request.response.close();
    });
    api.resumeConnections();
    expect((await api.fetchPlace('a'))['distance'], 622);
    expect(calls, 2);
  });
}
