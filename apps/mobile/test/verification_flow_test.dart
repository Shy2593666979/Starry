import 'package:starry/core/config/app_config.dart';
import 'package:starry/core/theme/app_theme.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/auth/presentation/auth_page.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Api extends HttpApiGateway {
  _Api() : super(config: AppConfig(apiBaseUri: Uri.parse('http://localhost')));
  final calls = <String>[];
  @override
  Future<bool> previewCodesEnabled() async => true;
  @override
  Future<String> requestCode(String phone, String purpose) async {
    calls.add('$purpose/$phone');
    return '012345';
  }

  @override
  Future<String> verifyReset(String phone, String code) async {
    calls.add('verify/$code');
    return 'proof';
  }

  @override
  Future<void> resetVerified(
      String phone, String ticket, String password) async {
    calls.add('reset/$ticket/$password');
  }

  static const result = AuthResult(
      accessToken: 'demo',
      user: UserProfile(
          id: 'u',
          phone: '',
          username: null,
          role: null,
          personality: null,
          assistantName: null,
          onboardingComplete: false));
  @override
  Future<AuthResult> loginVerified(String phone, String code) async {
    calls.add('login/$code');
    return result;
  }

  @override
  Future<AuthResult> registerVerified(
      String phone, String password, String code) async {
    calls.add('register/$code/$password');
    return result;
  }
}

class _LegacyApi extends _Api {
  @override
  Future<bool> previewCodesEnabled() async => throw Exception('Not Found');

  @override
  Future<AuthResult> register(String phone, String password) async {
    calls.add('register/$phone');
    return _Api.result;
  }
}

void main() {
  testWidgets(
      'legacy registration requires the displayed code before submitting',
      (t) async {
    final api = _LegacyApi();
    addTearDown(api.close);
    var signedIn = false;
    await t.pumpWidget(MaterialApp(
        theme: buildStarryTheme(),
        home: AuthPage(
          gateway: api,
          onAuthenticated: (_) async {
            signedIn = true;
          },
        )));
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await tap(find.text('注册'));
    final fields = find.byType(TextFormField);
    await t.enterText(fields.first, '13900000001');
    await t.enterText(fields.last, 'example01');
    await tap(find.byType(Checkbox));
    await tap(find.text('注册并登录'));
    expect(api.calls, isEmpty);
    await tap(find.text('获取验证码'));
    final code = t.widget<SelectableText>(find.byType(SelectableText)).data!;
    await tap(find.text('知道了'));
    await t.enterText(fields.at(1), code);
    await tap(find.text('注册并登录'));
    expect(api.calls, ['register/13900000001']);
    expect(signedIn, isTrue);
    await t.pumpWidget(const SizedBox());
  });

  for (final purpose in ['register', 'login', 'reset']) {
    testWidgets('preview code flow $purpose', (t) async {
      t.view.physicalSize = const Size(360, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final api = _Api();
      addTearDown(api.close);
      var signedIn = false;
      await t.pumpWidget(MaterialApp(
          theme: buildStarryTheme(),
          home: AuthPage(
              gateway: api,
              onAuthenticated: (_) async {
                signedIn = true;
              })));
      await t.pumpAndSettle();
      Future<void> tap(Finder finder) async {
        await t.ensureVisible(finder);
        await t.pumpAndSettle();
        await t.tap(finder);
        await t.pumpAndSettle();
      }

      await tap(find.text(
          {'register': '注册', 'login': '验证码登录', 'reset': '忘记密码？'}[purpose]!));
      final fields = find.byType(TextFormField);
      await t.enterText(fields.first, '13900000001');
      await tap(find.text('获取验证码'));
      expect(find.text('012345'), findsOneWidget);
      await tap(find.text('知道了'));
      await t.enterText(fields.at(1), '012345');
      if (purpose == 'reset') {
        await tap(find.text('下一步'));
        await t.enterText(fields.first, 'example01');
        await t.enterText(fields.last, 'example01');
        await tap(find.text('确认重置密码'));
        expect(api.calls.last, 'reset/proof/example01');
      } else {
        if (purpose == 'register') await t.enterText(fields.last, 'example01');
        await tap(find.byType(Checkbox));
        await tap(find.byType(FilledButton).first);
        expect(signedIn, isTrue);
        expect(api.calls.last,
            purpose == 'login' ? 'login/012345' : 'register/012345/example01');
      }
      expect(api.calls.first, '$purpose/13900000001');
      await t.pumpWidget(const SizedBox());
    });
  }
}
