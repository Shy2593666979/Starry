import 'package:flutter/services.dart';

/// A device fix is transient request metadata, never an outgoing location message.
class NearbyLocation {
  static const _channel = MethodChannel('starry/region_location');
  static final _relative = RegExp(
    r'我(?:的)?(?:位置|这里|这边|现在|所在位置)?(?:的)?(?:附近|周围|周边|旁边)|离我(?:现在的位置)?最近|距我最近|我这(?:儿|里|边)(?:有没|有什么|有啥|有哪些|哪)|我现在的位置|离我比较近|距离我最近|我最近的',
  );
  static final _search = RegExp(
    r'找|搜|查|推荐|有没|有什么|有啥|有哪些|哪[里儿家个]|最近|吃|喝|逛|玩|住|买|理发|剪发|餐厅|饭店|商场|酒店|超市|小区|店|医院|药房|药店|银行|停车|厕所|公园|景点|地铁|加油|充电|咖啡|美食|学校|书馆|菜场|市场|健身|便利|奶茶|电影院|火锅|烤肉|烧烤|早餐|午餐|晚餐|餐馆|饭馆|美发|加油站|充电桩|书店|药房|诊所|公厕|商圈|广场|购物中心|便利店|快递|宾馆|旅馆',
  );
  static final _local = RegExp(
    r'(?:^|[，。！？,!?：:]|推荐|搜索|看看|查查|找找|找|搜|查|一下|几个|几家|一家|一个|些|下|在|有|去|这|这里|这边|当前位置|现在位置|周围|帮我)(?:附近|周围|周边)',
  );

  static bool needsFix(String text) {
    final query = text
        .replaceFirst(RegExp(r'^(?:@[^\s]+\s+)+'), '')
        .replaceAll(RegExp(r'\s+'), '')
        .replaceFirst(RegExp(r'^用户发送的语音转文字后[:：]'), '');
    if (query.startsWith('[[starry.sticker.') ||
        RegExp(r'刚才发|分享的位置|那个位置|不要定位|不用定位|别定位').hasMatch(query)) {
      return false;
    }
    if (RegExp(r'^(我|我们)(刚|刚才|昨天|今天|经常|平时|正在|以前|刚刚)?在附近.*(了|过)[。！!~]?$')
        .hasMatch(query)) {
      return false;
    }
    return _search.hasMatch(query) &&
        (_relative.hasMatch(query) || _local.hasMatch(query));
  }

  static Future<Map<String, dynamic>> metadata(
      String text, String? userId) async {
    if (userId == null || !needsFix(text)) return const {};
    Map<String, dynamic> failed(String status) => {
          'nearby_origin': {'status': status}
        };
    try {
      final args = {'user_id': userId};
      var value = await _channel.invokeMapMethod<String, String>(
          'nearbyCoordinates', args);
      if (value?['status'] == 'busy') {
        await Future<void>.delayed(const Duration(milliseconds: 350));
        value = await _channel.invokeMapMethod<String, String>(
            'nearbyCoordinates', args);
      }
      final status = value?['status'];
      if (status == 'disabled' || status == 'denied') return failed(status!);
      if (status != 'success') return failed('unavailable');
      if (value?['precise'] != 'true') return failed('denied');
      final accuracy = double.tryParse(value?['accuracy_m'] ?? '');
      final lon = double.tryParse(value?['longitude'] ?? '');
      final lat = double.tryParse(value?['latitude'] ?? '');
      if (accuracy == null ||
          !accuracy.isFinite ||
          accuracy < 0 ||
          accuracy > 200 ||
          lon == null ||
          !lon.isFinite ||
          lon.abs() > 180 ||
          lat == null ||
          !lat.isFinite ||
          lat.abs() > 85) {
        return failed('unavailable');
      }
      return {
        'nearby_origin': {'status': 'ok', 'longitude': lon, 'latitude': lat}
      };
    } on PlatformException {
      return failed('unavailable');
    } on MissingPluginException {
      return failed('unavailable');
    }
  }
}
