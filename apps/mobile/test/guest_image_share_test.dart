import 'dart:io';
import 'package:starry/core/config/app_config.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/roles/presentation/role_detail_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const example =
    'https://agentchat.cloud/starry/api/v1/visit/#DemoOnly_0123456789abcdefghijklmnopqrstuvwxyz-0123456789';

class _Gateway extends HttpApiGateway {
  _Gateway()
      : super(
            config:
                AppConfig(apiBaseUri: Uri.parse('https://example.invalid')));
  @override
  Future<Uri> guestLink(String id) async => Uri.parse(example);
  @override
  Future<UserProfile> getProfile() async => throw StateError('Offline');
}

void main() {
  LiveTestWidgetsFlutterBinding().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.onlyPumps;
  testWidgets('guest sharing sends only a PNG and saving uses the same card',
      (t) async {
    const channel = MethodChannel('starry/device_tools');
    final calls = <MethodCall>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      calls.add(call);
      return 'shared';
    });
    addTearDown(() => t.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    if (Platform.environment['GUEST_CARD_PREVIEW'] != null) {
      await (FontLoader('sans-serif')
            ..addFont(File('C:/Windows/Fonts/msyh.ttc')
                .readAsBytes()
                .then((x) => ByteData.view(x.buffer))))
          .load();
    }
    const role = RoleOption(
        id: 'one',
        name: '女朋友',
        nickname: '甜甜',
        builtin: true,
        traits: ['温柔', '爱听故事', '有点俏皮']);
    await t.pumpWidget(MaterialApp(
        home: RoleDetailPage(
            role: role, gateway: _Gateway(), onChat: (_) async {})));
    await t.pumpAndSettle();
    for (final action in ['分享图片名片', '保存名片到手机']) {
      await t.tap(find.text('分享'));
      await t.pumpAndSettle();
      expect(find.text('复制聊天链接'), findsOneWidget);
      await t.tap(find.text(action));
      await t.pumpAndSettle();
      for (var i = 0; i < 50 && calls.isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 80));
      }
      expect(calls.single.method,
          action == '分享图片名片' ? 'shareGuestImage' : 'saveGuestImage');
      final png = calls.single.arguments as Uint8List;
      expect(png.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
      final data = ByteData.sublistView(png);
      expect(data.getUint32(16), 1080);
      expect(data.getUint32(20), 1620);
      if (Platform.environment['GUEST_CARD_PREVIEW'] != null) {
        await File('../../.tmp/guest-image-check.png').writeAsBytes(png);
      }
      calls.clear();
    }
    await t.pumpWidget(const SizedBox.shrink());
  });
}
