import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/chat/models/chat_message.dart';
import 'package:starry/features/chat/presentation/widgets/chat_map_cache.dart';
import 'package:starry/features/chat/presentation/widgets/chat_typing_hint.dart';
import 'package:starry/features/chat/presentation/widgets/device_action_card.dart';
import 'package:starry/features/chat/presentation/widgets/message_bubble.dart';
import 'package:starry/features/chat/presentation/widgets/report_card.dart';
import 'package:starry/features/group_chat/presentation/widgets/chat_quote_card.dart';
import 'package:starry/features/group_chat/presentation/widgets/group_call_message_card.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final b in Brightness.values) {
    testWidgets('chat cards follow $b with circular portraits', (t) async {
      await t.binding.setSurfaceSize(const Size(360, 890));
      addTearDown(() => t.binding.setSurfaceSize(null));
      addTearDown(ChatMapCache.clear);
      const id = 'a9b98782-d112-4015-a7ca-95b8fdf5962b';
      ChatMapCache.get('demo', 'report', id);
      ChatMapCache.put('demo', 'report', id, {
        'title': '今日早报',
        'date': '2026-12-21',
        'name': '暖暖',
        'items': [
          for (final title in ['冬至到了，今天吃什么？', '周末公园有一场露天音乐会', '双子座流星雨观测小记'])
            {'title': title, 'body': '内容'}
        ]
      });
      final colors =
          b == Brightness.dark ? TodayColors.dark : TodayColors.light;
      final key = GlobalKey();
      await t.pumpWidget(RepaintBoundary(
          key: key,
          child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData(brightness: b),
              home: Scaffold(
                  body: TodayBackdrop(
                      child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 12),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                DeviceActionCard(
                                    assistantRole: '男朋友',
                                    action: const DeviceAction(
                                        id: 'alarm',
                                        tool: 'device_alarm_create',
                                        title: '创建闹钟',
                                        description: '早起',
                                        arguments: {
                                          'scheduled_at': '2026-12-22T07:30:00',
                                          'label': '起床',
                                          'recurrence': 'weekdays'
                                        },
                                        status: 'pending'),
                                    onApprove: () {},
                                    onReject: () {}),
                                MessageBubble(
                                    message: ChatMessage(
                                        id: 'report',
                                        role: ChatRole.assistant,
                                        content: '[[report:$id]]',
                                        createdAt: DateTime(2026)),
                                    assistantRole: '男朋友',
                                    imageAccessToken: 'demo'),
                                const SizedBox(height: 10),
                                const Align(
                                    alignment: Alignment.centerRight,
                                    child: GroupCallMessageCard(
                                        members: [],
                                        username: '小满',
                                        record: {
                                          'duration_seconds': 728,
                                          'participant_count': 3,
                                          'status': 'completed',
                                          'participants': [
                                            {'id': 'a', 'name': '暖暖'},
                                            {'id': 'b', 'name': '甜甜'}
                                          ]
                                        })),
                                const SizedBox(height: 16),
                                Container(
                                    margin: const EdgeInsets.only(left: 44),
                                    decoration: BoxDecoration(
                                        color: colors.bubbleAgent,
                                        borderRadius:
                                            BorderRadius.circular(19)),
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const ChatQuoteCard(
                                              sender: '小满',
                                              content: '周六一起去听音乐会吗？',
                                              isUser: false),
                                          Text('好呀，我来看看几点开始。',
                                              style: TextStyle(
                                                  color: colors.bubbleText))
                                        ])),
                                const SizedBox(height: 10),
                                const ChatTypingHint(name: '暖暖', role: '男朋友')
                              ])))))));
      await t.pump();
      final alarm = find.byType(DeviceActionCard);
      final portrait =
          find.descendant(of: alarm, matching: find.byType(TodayCircleAvatar));
      expect(t.getSize(portrait), const Size.square(46));
      expect(
          t.getTopLeft(portrait).dy,
          t
              .getTopLeft(find
                  .descendant(of: alarm, matching: find.byType(Container))
                  .first)
              .dy);
      expect(
          find.descendant(
              of: find.byType(GroupCallMessageCard),
              matching: find.byType(TodayCircleAvatar)),
          findsNWidgets(2));
      expect(
          find.descendant(
              of: find.byType(ChatTypingHint),
              matching: find.byType(TodayCircleAvatar)),
          findsOneWidget);
      expect(
          t
              .widget<Material>(find
                  .descendant(
                      of: find.byType(ReportCard),
                      matching: find.byType(Material))
                  .first)
              .color,
          colors.bubbleAgent);
      expect(
          t.widget<Text>(find.text('小满')).style!.color, colors.textSecondary);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
