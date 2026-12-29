import 'package:starry/core/theme/app_theme.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/settings/presentation/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _HealthyServer implements ServerGateway {
  var healthChecks = 0;

  @override
  Future<bool> checkHealth() async {
    healthChecks++;
    return true;
  }
}

void main() {
  testWidgets('settings keeps account details and separates logout',
      (tester) async {
    const channel = MethodChannel('starry/device_tools');
    final messenger = tester.binding.defaultBinaryMessenger;
    var notifications = 0;
    var backgroundSettings = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'openBackgroundSettings') backgroundSettings++;
      if (call.method == 'notificationStatus') return 'enabled';
      if (call.method == 'notificationTestResult') return 'posted';
      if (call.method == 'testNotification') {
        notifications++;
        return true;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    var logoutCount = 0;
    final gateway = _HealthyServer();
    await tester.pumpWidget(MaterialApp(
      theme: buildStarryTheme(),
      home: SettingsPage(
        gateway: gateway,
        profile: const UserProfile(
          id: 'user-1',
          phone: '13800138000',
          username: '小明',
          assistantName: 'Starry',
          personality: '温柔体贴',
          role: '女朋友',
          onboardingComplete: true,
        ),
        callCaptionsEnabled: false,
        onCallCaptionsChanged: (_) async {},
        onEditProfile: (_) async => null,
        onLogout: () => logoutCount++,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('个人资料'), findsOneWidget);
    expect(find.text('账号与安全'), findsOneWidget);
    expect(gateway.healthChecks, 1);
    await tester.scrollUntilVisible(find.text('消息通知'), 180);
    expect(find.text('系统通知'), findsNothing);
    expect(find.text('测试悬浮通知'), findsNothing);
    await tester.tap(find.text('消息通知'));
    await tester.pumpAndSettle();
    expect(find.text('高重要性'), findsOneWidget);
    await tester.tap(find.text('测试悬浮通知'));
    await tester.pump();
    expect(find.text('等待切换'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('已提交系统'), findsOneWidget);
    expect(notifications, 1);
    await tester.ensureVisible(find.text('后台收不到消息？'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('后台收不到消息？'));
    await tester.pumpAndSettle();
    expect(backgroundSettings, 1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('服务在线'), 250);
    expect(find.text('服务在线'), findsOneWidget);
    expect(find.byIcon(Icons.refresh_rounded), findsNothing);
    expect(find.text('服务端地址'), findsNothing);
    expect(find.text('本地网络传输'), findsNothing);

    await tester.scrollUntilVisible(find.text('退出登录'), 200);
    await tester.tap(find.text('退出登录'));
    await tester.pumpAndSettle();
    expect(logoutCount, 0);
    expect(find.text('确认退出登录吗？'), findsOneWidget);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(logoutCount, 0);

    await tester.tap(find.text('退出登录'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '确认退出'));
    await tester.pumpAndSettle();
    expect(logoutCount, 1);
  });
}
