import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/chat/models/chat_message.dart';
import 'package:starry/features/chat/presentation/widgets/chat_map_cache.dart';
import 'package:starry/features/chat/presentation/widgets/message_bubble.dart';
import 'package:starry/features/chat/presentation/widgets/place_card.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const id = 'a9b98782-d112-4015-a7ca-95b8fdf5962b';
  for (final brightness in Brightness.values) {
    testWidgets('place card follows chat avatar and theme in $brightness',
        (tester) async {
      addTearDown(ChatMapCache.clear);
      ChatMapCache.get('test', 'place', id);
      ChatMapCache.put('test', 'place', id, {
        'name': '合椒魂麻辣香锅（石景山店）',
        'origin': {'source': 'device', 'name': '当前位置'},
        'distance': 30,
        'address': '八角东街65号',
        'tags': ['川菜', '豆腐', '麻辣香锅'],
        'rating': '4.1',
        'price': '20',
        'photos': [],
        'tel': '',
        'hours': ''
      });
      var taps = 0;
      await tester.pumpWidget(MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: Scaffold(
              body: SizedBox(
                  width: 320,
                  child: MessageBubble(
                    message: ChatMessage(
                        id: 'food',
                        role: ChatRole.assistant,
                        content: '[[place:$id]]',
                        createdAt: DateTime.utc(2026)),
                    assistantRole: '男朋友',
                    imageAccessToken: 'test',
                    onAvatarTap: () => taps++,
                    onAvatarLongPress: () => taps += 10,
                  )))));
      await tester.pumpAndSettle();
      final avatar = find.byType(TodayCircleAvatar);
      final card = find.byType(PlaceCard);
      expect(tester.getSize(avatar), const Size.square(46));
      expect(tester.getTopLeft(avatar).dy, tester.getTopLeft(card).dy);
      expect(tester.getTopLeft(card).dx - tester.getTopRight(avatar).dx, 8);
      final c =
          brightness == Brightness.light ? TodayColors.light : TodayColors.dark;
      expect(
          tester
              .widget<Material>(find
                  .descendant(of: card, matching: find.byType(Material))
                  .first)
              .color,
          c.bubbleAgent);
      expect(tester.widget<Text>(find.text('导航')).style!.color, c.accent);
      await tester.tap(avatar);
      await tester.longPress(avatar);
      expect(taps, 11);
      expect(tester.takeException(), isNull);
    });
  }
}
