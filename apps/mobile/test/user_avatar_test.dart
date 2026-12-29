import 'package:starry/shared/widgets/user_avatar.dart';
import 'package:starry/core/theme/home_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('default avatars share the brand palette across names', () {
    expect(UserAvatar.initialBackground, HomePalette.accentSoft);
    expect(UserAvatar.initialForeground, HomePalette.heroSubInk);
    expect(UserAvatar.emptyBackground, HomePalette.pillIdle);
    final names = ['小夏', '周小雨', '林间风', '奶油吐司', '一颗柠檬', 'Starry', '阿宁', '木槿'];
    final colors =
        names.map((name) => UserAvatar.toneFor(name).background).toSet();
    expect(colors, {UserAvatar.initialBackground});
    expect(UserAvatar.toneFor('  小夏  '), UserAvatar.toneFor('小夏'));
    for (final name in names) {
      expect(UserAvatar.toneFor(name).foreground, UserAvatar.initialForeground);
    }
  });
  testWidgets('missing and invalid uploads always use the startup star',
      (tester) async {
    for (final data in [null, '', 'not-base64', 'YWJj']) {
      for (final name in ['', '周小雨', 'Starry']) {
        await tester.pumpWidget(MaterialApp(
            home: UserAvatar(avatarData: data, username: name, size: 38)));
        await tester.pumpAndSettle();
        expect(find.image(const AssetImage('assets/ink/launch.webp')),
            findsOneWidget);
        expect(find.byType(Text), findsNothing);
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('uploaded avatars use the same soft square as default avatars',
      (tester) async {
    const imageData =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jDVsAAAAASUVORK5CYII=';
    await tester.pumpWidget(const MaterialApp(
        home: UserAvatar(
            avatarData: imageData,
            username: '小夏',
            size: 38,
            foregroundColor: Colors.white,
            backgroundGradient:
                LinearGradient(colors: [Colors.green, Colors.teal]))));
    await tester.pumpAndSettle();
    expect(find.byType(ClipOval), findsNothing);
    expect(find.byType(ClipRSuperellipse), findsOneWidget);
    expect(tester.widget<Image>(find.byType(Image)).image, isA<MemoryImage>());
    expect(find.text('夏'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
