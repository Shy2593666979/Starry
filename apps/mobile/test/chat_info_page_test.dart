import 'dart:async';

import 'package:starry/core/appearance/appearance_page.dart';
import 'package:starry/core/appearance/chat_appearance.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/chat/models/chat_message.dart';
import 'package:starry/features/chat/presentation/chat_controller.dart';
import 'package:starry/features/chat/presentation/chat_info_page.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/roles/data/local_role_order_store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Gateway implements ChatGateway, ConversationGateway, ChatInfoGateway {
  ChatSettings settings = const ChatSettings();
  bool failSave = false, cleared = false;
  List<ChatMessage> history = [
    const ChatMessage(id: 'one', role: ChatRole.user, content: '今天有点累')
  ];
  final searches = <String, Completer<List<ChatMessage>>>{};
  @override
  Future<List<ChatMessage>> listMessages(String id) async => history;
  @override
  Future<ChatSettings> getChatSettings(String id) async => settings;
  @override
  Future<ChatSettings> updateChatSettings(String id,
      {bool? muted, bool? pinned}) async {
    if (failSave) throw StateError('offline');
    return settings = ChatSettings(
        muted: muted ?? settings.muted, pinned: pinned ?? settings.pinned);
  }

  @override
  Future<void> clearChatMessages(String id) async {
    cleared = true;
    history = [];
  }

  @override
  Future<List<ChatMessage>> searchChatMessages(String id, String query) =>
      (searches[query] = Completer<List<ChatMessage>>()).future;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('pinning partitions local order and preserves each group order', () {
    const roles = [
      RoleOption(id: 'a', name: 'a', builtin: true),
      RoleOption(id: 'b', name: 'b', builtin: true, pinned: true),
      RoleOption(id: 'c', name: 'c', builtin: true, pinned: true)
    ];
    expect(applyLocalRoleOrder(roles, ['c', 'a', 'b']).map((role) => role.id),
        ['c', 'b', 'a']);
  });

  Future<(_Gateway, ChatController)> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final gateway = _Gateway();
    final controller = ChatController(gateway: gateway, remoteHistory: gateway);
    await controller.bindConversation('alice', 'first', '女朋友');
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
        home: ChatInfoPage(
            controller: controller,
            gateway: gateway,
            partnerName: '甜甜',
            partnerRole: '女朋友',
            appearanceStore: AppearanceStore('alice'),
            roleId: 'girlfriend')));
    await tester.pumpAndSettle();
    return (gateway, controller);
  }

  testWidgets('partner editing on narrow screens ignores duplicate taps',
      (tester) async {
    final (_, controller) = await open(tester);
    tester.view.physicalSize = const Size(320, 850);
    final pending = Completer<void>();
    var opens = 0;
    await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
            data: const MediaQueryData(
                size: Size(320, 850), textScaler: TextScaler.linear(2)),
            child: ChatInfoPage(
                controller: controller,
                partnerName: 'IG TheShy',
                partnerRole: 'ig_shy',
                onEdit: (_) {
                  opens++;
                  return pending.future;
                }))));
    await tester.pumpAndSettle();
    expect(find.text('IG TheShy'), findsOneWidget);
    expect(find.text('语音通话'), findsNothing);
    await tester.scrollUntilVisible(find.text('编辑搭子'), 160,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑搭子'));
    await tester.pump();
    await tester.tap(find.text('编辑搭子'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(opens, 1);
    pending.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'settings failure keeps old switch and clear requires confirmation',
      (tester) async {
    final (gateway, controller) = await open(tester);
    gateway.failSave = true;
    final muteRow = find.text('消息免打扰');
    await tester.tap(muteRow);
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<CupertinoSwitch>(find.byKey(const ValueKey('消息免打扰')))
            .value,
        false);
    gateway.failSave = false;
    await tester.tap(muteRow);
    await tester.pumpAndSettle();
    expect(gateway.settings.muted, true);
    await tester.ensureVisible(find.text('清空聊天记录'));
    await tester.tap(find.text('清空聊天记录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(gateway.cleared, false);
    expect(controller.messages, isNotEmpty);
    await tester.tap(find.text('清空聊天记录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('清空记录', skipOffstage: false));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    expect(gateway.cleared, true);
    expect(controller.messages, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('search ignores stale responses and background opens correct tab',
      (tester) async {
    final (gateway, _) = await open(tester);
    await tester.tap(find.text('查找聊天记录'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '旧词');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.enterText(find.byType(TextField), '新词');
    await tester.pump(const Duration(milliseconds: 350));
    gateway.searches['新词']!.complete(
        [const ChatMessage(id: 'new', role: ChatRole.user, content: '新词结果')]);
    await tester.pumpAndSettle();
    gateway.searches['旧词']!.complete(
        [const ChatMessage(id: 'old', role: ChatRole.user, content: '旧词结果')]);
    await tester.pumpAndSettle();
    expect(find.text('新词结果'), findsOneWidget);
    expect(find.text('旧词结果'), findsNothing);
    final summary = tester.widget<Text>(find.text('新词结果'));
    final span = summary.textSpan! as TextSpan;
    expect(
        span.children!.whereType<TextSpan>().any(
            (part) => part.text == '新词' && part.style?.backgroundColor != null),
        isTrue);
    await tester.tap(find.byTooltip('清空关键词'));
    await tester.pumpAndSettle();
    expect(find.text('新词结果'), findsNothing);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('聊天外观'));
    await tester.pumpAndSettle();
    expect(
        tester.widget<AppearancePage>(find.byType(AppearancePage)).initialTab,
        2);
    expect(tester.takeException(), isNull);
  });
}
