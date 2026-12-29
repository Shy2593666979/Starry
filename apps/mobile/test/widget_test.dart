import 'dart:async';
import 'dart:io';
import 'package:starry/features/auth/presentation/auth_page.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/app.dart';
import 'package:starry/core/design/starry_wordmark.dart';
import 'package:starry/core/widgets/startup_brand_scene.dart';
import 'package:starry/features/auth/data/auth_token_store.dart';
import 'package:starry/features/auth/presentation/password_recovery_page.dart';
import 'package:starry/features/auth/presentation/user_agreement_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class EmptyTokenStore implements TokenStore {
  @override
  Future<void> clear() async {}

  @override
  Future<String?> read() async => null;

  @override
  Future<void> write(String token) async {}
}

class FailingTokenStore extends EmptyTokenStore {
  int reads = 0;
  bool cleared = false;

  @override
  Future<String?> read() async {
    reads++;
    if (reads == 1) throw const SocketException('Failed host lookup');
    return null;
  }

  @override
  Future<void> clear() async {
    cleared = true;
  }
}

void main() {
  test('auth failures distinguish network causes and server responses', () {
    expect(authFailureMessage(TimeoutException('timeout')), contains('超时'));
    expect(authFailureMessage(const HandshakeException()), contains('安全连接'));
    expect(
        authFailureMessage(
            const SocketException('denied', osError: OSError('blocked', 13))),
        contains('权限'));
    expect(authFailureMessage(const ApiException('密码错误', statusCode: 401)),
        '密码错误');
  });

  testWidgets('startup preserves stored login on interruption and offers retry',
      (tester) async {
    final store = FailingTokenStore();
    await tester.pumpWidget(StarryApp(tokenStore: store));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2800));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(store.cleared, isFalse);
    expect(find.textContaining('DNS'), findsOneWidget);
    await tester.tap(find.text('重新连接'));
    await tester.pumpAndSettle();
    expect(store.reads, 2);
    expect(find.text('欢迎回来'), findsOneWidget);
    expect(store.cleared, isFalse);
  });

  testWidgets('restores session without waiting for a splash animation',
      (tester) async {
    await tester.pumpWidget(StarryApp(tokenStore: EmptyTokenStore()));

    expect(find.byType(StarryWordmark), findsOneWidget);
    final startup = tester.state(find.byType(StartupBrandScene));
    expect(find.text('你的个人智能助理'), findsNothing);

    await tester.pump();
    await tester.pump();

    expect(find.text('欢迎回来'), findsOneWidget);
    expect(tester.state(find.byType(StartupBrandScene)), same(startup));
    await tester.pump(const Duration(milliseconds: 2700));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pump();
    expect(find.text('手机号'), findsOneWidget);
    expect(find.text('密码'), findsOneWidget);
    expect(find.text('忘记密码？'), findsOneWidget);
    expect(find.text('验证码登录'), findsNothing);
    expect(find.text('或使用其他方式登录'), findsNothing);
    expect(find.text('注册'), findsOneWidget);

    await tester.ensureVisible(find.text('《用户协议》'));
    await tester.tap(find.text('《用户协议》'));
    await tester.pumpAndSettle();
    expect(find.byType(UserAgreementPage), findsOneWidget);
    await tester.tap(find.text('我已了解，返回'));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);

    await tester.ensureVisible(find.text('《隐私政策》'));
    await tester.tap(find.text('《隐私政策》'));
    await tester.pumpAndSettle();
    expect(find.byType(PrivacyPolicyPage), findsOneWidget);
    await tester.tap(find.text('我已了解，返回'));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);

    await tester.ensureVisible(find.text('忘记密码？'));
    await tester.tap(find.text('忘记密码？'));
    await tester.pumpAndSettle();
    expect(find.byType(PasswordRecoveryPage), findsOneWidget);
    expect(find.text('恢复码'), findsNothing);
    expect(find.text('请输入手机号'), findsOneWidget);
    expect(find.text('请输入注册时的昵称'), findsOneWidget);
    expect(find.text('请选择注册时填写的生日'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('注册'));
    await tester.tap(find.text('注册'));
    await tester.pumpAndSettle();
    expect(find.text('注册并登录'), findsOneWidget);
    expect(find.text('验证码'), findsOneWidget);
    expect(find.text('获取验证码'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.enterText(find.byType(TextFormField).first, '13800000001');
    await tester.ensureVisible(find.text('获取验证码'));
    await tester.tap(find.text('获取验证码'));
    await tester.pumpAndSettle();
    expect(find.text('测试验证码'), findsOneWidget);
    final code =
        tester.widget<SelectableText>(find.byType(SelectableText)).data!;
    expect(code, matches(RegExp(r'^[0-9]{6}$')));
    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();
    final field = find.byType(TextFormField).at(1);
    final state = tester.state<FormFieldState<String>>(field);
    expect(state.validate(), isFalse);
    await tester.enterText(field, code == '123456' ? '654321' : '123456');
    expect(state.validate(), isFalse);
    await tester.enterText(field, code);
    expect(state.validate(), isTrue);
    await tester.enterText(find.byType(TextFormField).first, '13800000002');
    expect(state.validate(), isFalse);
    expect(find.text('验证码登录'), findsNothing);
    expect(find.text('或使用其他方式登录'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
