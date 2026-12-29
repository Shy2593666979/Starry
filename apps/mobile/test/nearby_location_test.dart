import 'package:starry/core/device/nearby_location.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('device lookup is limited to local searches', () {
    for (final text in [
      '帮我推荐我附近的几个餐厅',
      '附近有什么好吃的？',
      '离我最近的理发店',
      '用户发送的语音转文字后：附近的商场',
      '查一下周围的小区',
      '我这边有哪些餐厅'
    ]) {
      expect(NearbyLocation.needsFix(text), isTrue, reason: text);
    }
    for (final text in [
      '你好',
      '我刚在附近吃过了',
      '北京站附近的餐厅',
      '查一下故宫附近的商场',
      '看看刚才分享的位置附近有什么',
      '不用定位，推荐一下附近的店',
      '我这有个问题想问你'
    ]) {
      expect(NearbyLocation.needsFix(text), isFalse, reason: text);
    }
  });
  test('coordinates are request metadata and fail closed', () async {
    const channel = MethodChannel('starry/region_location');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var status = 'success';
    var accuracy = '10';
    var calls = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls++;
      expect(call.method, 'nearbyCoordinates');
      expect(call.arguments['user_id'], 'u');
      return {
        'status': status,
        'longitude': '116.2',
        'latitude': '40',
        'precise': 'true',
        'accuracy_m': accuracy
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    expect(await NearbyLocation.metadata('今天怎么样', 'u'), isEmpty);
    expect(calls, 0);
    Future<Map<String, dynamic>> query() =>
        NearbyLocation.metadata('附近餐厅', 'u');
    expect(await query(), {
      'nearby_origin': {'status': 'ok', 'longitude': 116.2, 'latitude': 40.0}
    });
    accuracy = '800';
    expect(await query(), {
      'nearby_origin': {'status': 'unavailable'}
    });
    for (status in ['disabled', 'denied']) {
      expect(await query(), {
        'nearby_origin': {'status': status}
      });
    }
  });
}
