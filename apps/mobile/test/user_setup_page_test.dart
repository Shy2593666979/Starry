import 'package:starry/core/theme/app_theme.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/auth/presentation/user_setup_page.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/shared/widgets/user_avatar.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

const profile = UserProfile(
    id: 'user',
    phone: '13800002222',
    username: null,
    assistantName: null,
    personality: null,
    role: null,
    onboardingComplete: false);

class DetailsGateway implements UserDetailsGateway {
  String? nickname;
  String? gender;
  DateTime? birthday;
  String? avatar;

  @override
  Future<UserDetailsResult> saveUserDetails(
      {required String nickname,
      required String gender,
      required DateTime birthday,
      String? avatarData}) async {
    this.nickname = nickname;
    this.gender = gender;
    this.birthday = birthday;
    avatar = avatarData;
    return const UserDetailsResult(profile);
  }
}

void main() {
  testWidgets('first login only asks for user details with a birthday wheel',
      (tester) async {
    final gateway = DetailsGateway();
    UserProfile? saved;
    await tester.pumpWidget(MaterialApp(
        theme: buildStarryTheme(),
        locale: const Locale('zh', 'CN'),
        supportedLocales: const [Locale('zh', 'CN')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: UserSetupPage(
            gateway: gateway,
            profile: profile,
            onSaved: (value) => saved = value)));
    expect(find.text('昵称'), findsOneWidget);
    expect(find.text('性别'), findsOneWidget);
    expect(find.text('请选择'), findsOneWidget);
    expect(find.text('不愿透露'), findsNothing);
    expect(find.text('其他'), findsNothing);
    expect(find.text('生日'), findsOneWidget);
    expect(find.text('助手名称'), findsNothing);
    expect(find.text('助手角色'), findsNothing);
    expect(find.text('助手性格'), findsNothing);
    expect(
        find.image(const AssetImage('assets/ink/launch.webp')), findsOneWidget);
    expect(tester.widget<UserAvatar>(find.byType(UserAvatar)).username, '');
    await tester.enterText(find.byType(TextFormField), '小雨');
    await tester.pumpAndSettle();
    expect(
        find.image(const AssetImage('assets/ink/launch.webp')), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '');
    await tester.pumpAndSettle();
    expect(find.text('雨'), findsNothing);
    expect(tester.widget<UserAvatar>(find.byType(UserAvatar)).username, '');
    await tester.enterText(find.byType(TextFormField), '小雨');
    await tester.pumpAndSettle();
    final labelBounds = tester.getRect(find.text('昵称'));
    final fieldBounds = tester.getRect(find.byType(TextFormField));
    expect(labelBounds.right, lessThanOrEqualTo(fieldBounds.left));
    tester.testTextInput.hide();
    await tester.tap(find.text('性别'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('女'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('生日'));
    await tester.tap(find.text('生日'));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoPicker), findsNWidgets(3));
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('保存'));
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(gateway.nickname, '小雨');
    expect(gateway.gender, '女');
    expect(gateway.birthday, DateTime(2000, 1, 1));
    expect(gateway.avatar, isNull);
    expect(saved, profile);
    expect(tester.takeException(), isNull);
  });
}
