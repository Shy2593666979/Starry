import 'dart:convert';

import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/app_theme.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/chat/models/chat_message.dart';
import 'package:starry/features/roles/presentation/role_detail_page.dart';
import 'package:starry/shared/widgets/assistant_avatar.dart';
import 'package:starry/shared/widgets/user_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class DetailGateway implements RoleGateway, ConversationGateway {
  @override
  Future<List<RoleOption>> listRoles() async => const [
        RoleOption(
            id: 'role',
            name: '女朋友',
            builtin: true,
            conversationId: 'conversation')
      ];
  @override
  Future<List<ChatMessage>> listMessages(String conversationId) async => [
        const ChatMessage(id: 'user', role: ChatRole.user, content: '你好'),
        ChatMessage(
            id: 'assistant',
            createdAt: DateTime.utc(2026, 10, 31, 12, 9),
            role: ChatRole.assistant,
            content: '你好呀，今天过得怎么样？无论有什么开心的事情或者烦恼，都可以慢慢和我说。'),
      ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('detail uses Scheme B footer buttons and triggers callbacks',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var edits = 0;
    var chats = 0;
    await tester.pumpWidget(MaterialApp(
        theme: buildStarryTheme(),
        home: RoleDetailPage(
            role: const RoleOption(
                id: 'role',
                name: '女朋友',
                builtin: true,
                conversationId: 'conversation'),
            gateway: DetailGateway(),
            onChat: (_) async => chats++,
            onEdit: () async => edits++)));
    await tester.pumpAndSettle();
    final chatButton = find.widgetWithText(FilledButton, '开始聊天');
    final editButton = find.widgetWithText(ApricotAltButton, '编辑搭子');
    expect(chatButton, findsOneWidget);
    expect(editButton, findsOneWidget);
    expect(tester.getSize(chatButton).height, 51);
    expect(tester.getSize(editButton).height, 51);
    await tester.tap(chatButton);
    await tester.pumpAndSettle();
    await tester.tap(editButton);
    await tester.pumpAndSettle();
    expect(chats, 1);
    expect(edits, 1);
    expect(tester.takeException(), isNull);
  });
  for (final custom in [false, true]) {
    testWidgets('recent conversation uses the user avatar: custom=$custom',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const avatar =
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jDVsAAAAASUVORK5CYII=';
      await tester.pumpWidget(MaterialApp(
          theme: buildStarryTheme(),
          home: RoleDetailPage(
              role: const RoleOption(
                  id: 'role',
                  name: '女朋友',
                  builtin: true,
                  conversationId: 'conversation'),
              gateway: DetailGateway(),
              userAvatarData: custom ? avatar : null,
              userName: '周小雨',
              onChat: (_) async {})));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('你好'));
      expect(find.text('最近对话'), findsOneWidget);
      expect(find.text('20:09'), findsNothing);
      expect(find.text('你们的最近对话'), findsNothing);
      expect(find.byType(UserAvatar), findsOneWidget);
      if (custom) {
        final image = tester.widget<Image>(find.descendant(
            of: find.byType(UserAvatar), matching: find.byType(Image)));
        expect((image.image as MemoryImage).bytes, base64Decode(avatar));
      } else {
        expect(
            find.descendant(
                of: find.byType(UserAvatar),
                matching:
                    find.image(const AssetImage('assets/ink/launch.webp'))),
            findsOneWidget);
      }
      expect(find.byType(AssistantAvatar), findsNWidgets(2));
      expect(tester.getTopLeft(find.byType(UserAvatar)).dx,
          greaterThan(tester.getTopLeft(find.text('你好')).dx));
      for (final text in ['你好', '你好呀，今天过得怎么样？无论有什么开心的事情或者烦恼，都可以慢慢和我说。']) {
        expect(tester.widget<Text>(find.text(text)).maxLines, isNull);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
