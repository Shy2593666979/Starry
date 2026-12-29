import 'package:starry/core/widgets/starry_confirm_dialog.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

class RegionLocationService {
  const RegionLocationService();

  static const _channel = MethodChannel('starry/region_location');

  Future<bool> pendingClear(String userId) async =>
      await _channel.invokeMethod<bool>('pendingClear', {'user_id': userId}) ??
      false;

  Future<void> didClear(String userId) =>
      _channel.invokeMethod<void>('didClear', {'user_id': userId});

  Future<bool?> preciseCache(String userId) =>
      _channel.invokeMethod<bool>('getPreciseCache', {'user_id': userId});

  Future<void> setPreciseCache(String userId, bool enabled) =>
      _channel.invokeMethod<void>(
          'setPreciseCache', {'user_id': userId, 'enabled': enabled});

  Future<bool> confirmCache(BuildContext context) async =>
      await showStarryConfirmDialog(context,
          title: '让搭子了解你的位置？',
          message:
              '打开应用或返回前台时更新精确位置，由高德解析地址。\n\n用于聊天、通话、附近推荐、路线和搭子约定。服务器只保留最新位置，最长 7 天。\n\n可随时在隐私设置中关闭并清除。',
          confirmLabel: '允许',
          cancelLabel: '仅使用地区') ??
      false;

  Future<({bool denied, Map<String, String>? fix})> preciseFix(String userId,
      {bool retry = false}) async {
    final v = await _channel.invokeMapMethod<String, String>(
        'nearbyCoordinates', {'user_id': userId, 'retry': retry});
    final status = v?['status'];
    if (status != 'success' || v?['precise'] != 'true') {
      return (
        denied:
            status == 'disabled' || status == 'denied' || status == 'success',
        fix: null
      );
    }
    final fix = <String, String>{};
    for (final key in ['longitude', 'latitude', 'accuracy_m']) {
      final raw = v?[key] ?? '';
      final number = double.tryParse(raw);
      if (number == null ||
          !number.isFinite ||
          (key == 'longitude' && number.abs() > 180) ||
          (key == 'latitude' && number.abs() > 85) ||
          (key == 'accuracy_m' && (number < 0 || number > 200))) {
        return (denied: false, fix: null);
      }
      fix[key] = raw;
    }
    return (denied: false, fix: fix);
  }

  Future<bool> isEnabled(String userId) async =>
      await _channel.invokeMethod<bool>('getEnabled', {'user_id': userId}) ??
      true;

  Future<void> setEnabled(String userId, bool enabled) =>
      _channel.invokeMethod<void>(
          'setEnabled', {'user_id': userId, 'enabled': enabled});

  Future<Map<String, String>?> current({bool retry = false}) async {
    return (await lookup(retry: retry)).region;
  }

  Future<({bool denied, Map<String, String>? region})> lookup(
      {bool retry = false}) async {
    final value = await _channel
        .invokeMapMethod<String, String>('currentRegion', {'retry': retry});
    if (value?['status'] != 'success') {
      return (denied: value?['status'] == 'denied', region: null);
    }
    return (
      denied: false,
      region: {
        for (final key in ['province', 'city', 'district'])
          key: value![key] ?? ''
      }
    );
  }

  Future<void> cancel() => _channel.invokeMethod<void>('cancel');
}
