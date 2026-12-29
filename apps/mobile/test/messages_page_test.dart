import 'dart:async';
import 'dart:io';

import 'package:starry/core/config/app_config.dart';
import 'package:starry/core/design/ink_menu.dart';
import 'package:starry/core/theme/app_theme.dart';
import 'package:starry/core/theme/home_palette.dart';
import 'package:starry/core/widgets/unread_badge.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/conversations/presentation/messages_page.dart';
import 'package:starry/features/group_chat/data/group_gateway.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

class _Gateway extends HttpApiGateway {
  _Gateway()
      : super(
            config: AppConfig(apiBaseUri: Uri.parse('http://localhost:8000')));
  final roles = <Map<String, dynamic>>[
    {
      'id': 'one',
      'name': '女朋友',
      'nickname': '甜甜',
      'builtin': true,
      'message_count': 2,
      'conversation_id': 'c1',
      'last_message': '晚安啦',
      'pinned': true,
      'unread_count': 3,
      'last_message_at': '2026-10-30T03:00:00Z'
    },
    {
      'id': 'two',
      'name': '男朋友',
      'nickname': '暖暖',
      'builtin': true,
      'message_count': 2,
      'conversation_id': 'c2',
      'last_message': '一起去看电影吧',
      'unread_count': 1,
      'last_message_at': '2026-10-30T02:00:00Z'
    },
    {
      'id': 'hidden',
      'name': '同事',
      'builtin': true,
      'message_count': 2,
      'archived': true
    }
  ];
  final group = <String, dynamic>{
    'id': 'group',
    'name': '深夜心情树洞',
    'cover': 'night',
    'members': <Map<String, dynamic>>[],
    'pinned': false,
    'unread_count': 12,
    'last_activity_at': '2026-10-30T01:00:00Z'
  };
  @override
  Future<List<RoleOption>> listRoles() async =>
      roles.map(RoleOption.fromJson).toList();
  @override
  Future<List<ChatGroup>> listGroups() async => [ChatGroup.fromJson(group)];
  @override
  Future<ChatSettings> updateChatSettings(String id,
      {bool? muted, bool? pinned}) async {
    final row = roles.firstWhere((r) => r['conversation_id'] == id);
    if (muted != null) row['muted'] = muted;
    if (pinned != null) row['pinned'] = pinned;
    return ChatSettings(
        muted: row['muted'] == true, pinned: row['pinned'] == true);
  }

  @override
  Future<void> markConversationRead(String id) async =>
      roles.firstWhere((r) => r['conversation_id'] == id)['unread_count'] = 0;
  @override
  Future<void> archiveConversation(String id) async =>
      roles.firstWhere((r) => r['conversation_id'] == id)['archived'] = true;
  @override
  Future<ChatGroup> updateGroup(String id, Map<String, dynamic> data) async {
    group.addAll(data);
    return ChatGroup.fromJson(group);
  }

  @override
  Future<void> readGroup(String id, int seq) async {
    group['unread_count'] = 0;
  }
}

class _ReturnRefreshGateway extends _Gateway {
  int loads = 0;
  final refreshPending = Completer<List<RoleOption>>();
  @override
  Future<List<RoleOption>> listRoles() =>
      ++loads == 1 ? super.listRoles() : refreshPending.future;
}

class _PendingGateway extends _Gateway {
  int requests = 0;
  final pending = Completer<List<RoleOption>>();
  @override
  Future<List<RoleOption>> listRoles() {
    requests++;
    return pending.future;
  }
}

class _PartialGateway extends _Gateway {
  Object? roleFailure, groupFailure;
  int roleCalls = 0, groupCalls = 0;
  @override
  Future<List<RoleOption>> listRoles() async {
    roleCalls++;
    if (roleFailure case final error?) throw error;
    return super.listRoles();
  }

  @override
  Future<List<ChatGroup>> listGroups() async {
    groupCalls++;
    if (groupFailure case final error?) throw error;
    return super.listGroups();
  }
}

void main() {
  Future<MessagesPageState> openList(
      WidgetTester tester, _Gateway gateway) async {
    addTearDown(gateway.close);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MessagesPage(
      gateway: gateway,
      groups: gateway,
      onRole: (_) async {},
      onGroup: (_) async {},
      onCreate: () {},
      onPartners: () {},
    ))));
    await tester.pumpAndSettle();
    return tester.state<MessagesPageState>(find.byType(MessagesPage));
  }

  testWidgets('time stays beside name and read previews use full second row',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final gateway = _Gateway();
    const preview = '我刚试了你推荐的游戏，超好玩！';
    gateway.roles[1]['unread_count'] = 0;
    gateway.roles[1]['last_message'] = preview;
    await openList(tester, gateway);
    final row = find.byKey(const ValueKey('chat-two'));
    final texts = find.descendant(of: row, matching: find.byType(Text));
    final name = find.text('暖暖');
    final message = find.text(preview);
    final date = texts.at(1);
    expect(tester.getCenter(date).dy, closeTo(tester.getCenter(name).dy, 1));
    expect(
        tester.getRect(message).right, closeTo(tester.getRect(date).right, 1));
    expect(tester.widget<Text>(message).style!.fontWeight, FontWeight.w400);
    expect(tester.widget<Text>(name).style!.fontSize, 15);
    expect(tester.widget<Text>(name).style!.fontWeight, FontWeight.w600);
    expect(tester.widget<Text>(date).style!.fontSize, 12);
    expect(tester.widget<Text>(date).style!.fontWeight, FontWeight.w400);
    expect(tester.widget<Text>(message).style!.fontSize, 14);
  });

  testWidgets('group timeout preserves single chats and retries only groups',
      (tester) async {
    final gateway = _PartialGateway()..groupFailure = TimeoutException('group');
    await openList(tester, gateway);
    expect(find.text('甜甜'), findsOneWidget);
    expect(find.text('群聊 · 连接超时'), findsOneWidget);
    await tester.tap(find.text('单聊'));
    await tester.pumpAndSettle();
    expect(find.text('重试'), findsNothing);
    await tester.tap(find.text('全部'));
    await tester.pumpAndSettle();
    gateway.groupFailure = null;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(gateway.roleCalls, 1);
    expect(gateway.groupCalls, 2);
    expect(find.text('深夜心情树洞'), findsOneWidget);
    expect(find.text('重试'), findsNothing);
  });

  testWidgets('invalid role data leaves the group accessible', (tester) async {
    final gateway = _PartialGateway()
      ..roleFailure = const FormatException('private');
    await openList(tester, gateway);
    expect(find.text('单聊 · 返回的数据格式异常'), findsOneWidget);
    expect(find.text('深夜心情树洞'), findsOneWidget);
    expect(find.textContaining('private'), findsNothing);
    expect(find.text('还没有最近的对话'), findsNothing);
  });

  testWidgets('offline refresh keeps last successful rows until retry',
      (tester) async {
    final gateway = _PartialGateway();
    final state = await openList(tester, gateway);
    gateway.roleFailure =
        gateway.groupFailure = const SocketException('offline');
    await state.refresh();
    await tester.pumpAndSettle();
    expect(find.text('甜甜'), findsOneWidget);
    expect(find.text('深夜心情树洞'), findsOneWidget);
    expect(find.text('单聊和群聊 · 网络连接异常'), findsOneWidget);
    gateway.roleFailure = gateway.groupFailure = null;
    gateway.roles.clear();
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('重试'), findsNothing);
    expect(find.text('甜甜'), findsNothing);
    expect(find.text('深夜心情树洞'), findsOneWidget);
  });

  testWidgets('expired session explains sign-in without showing server payload',
      (tester) async {
    final gateway = _PartialGateway();
    gateway.roleFailure =
        gateway.groupFailure = const ApiException('private', statusCode: 401);
    await openList(tester, gateway);
    expect(find.textContaining('登录已过期'), findsOneWidget);
    expect(find.textContaining('private'), findsNothing);
    expect(find.text('重试'), findsOneWidget);
  });

  testWidgets('groups appear before a slow role request finishes',
      (tester) async {
    final gateway = _PendingGateway();
    addTearDown(gateway.close);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MessagesPage(
      gateway: gateway,
      groups: gateway,
      onRole: (_) async {},
      onGroup: (_) async {},
      onCreate: () {},
      onPartners: () {},
    ))));
    await tester.pump();
    expect(find.text('深夜心情树洞'), findsOneWidget);
    gateway.pending.complete(gateway.roles.map(RoleOption.fromJson).toList());
    await tester.pumpAndSettle();
    expect(find.text('甜甜'), findsOneWidget);
  });

  testWidgets('read badge clears locally and stale refresh cannot restore it',
      (tester) async {
    final gateway = _Gateway();
    final key = GlobalKey<MessagesPageState>();
    var unread = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MessagesPage(
                key: key,
                gateway: gateway,
                groups: gateway,
                onRole: (_) async {},
                onGroup: (_) async {},
                onCreate: () {},
                onPartners: () {},
                onUnreadChanged: (value) => unread = value))));
    await tester.pumpAndSettle();
    final before = unread;
    final role = RoleOption.fromJson(gateway.roles.first);
    key.currentState!.markRoleRead(role);
    await tester.pump();
    expect(unread, before - 3);
    final badge = find.descendant(
        of: find.byKey(const ValueKey('chat-one')),
        matching: find.byType(UnreadBadge));
    expect(badge, findsNothing);
    await key.currentState!.refresh();
    await tester.pump();
    expect(badge, findsNothing);
    gateway.roles.first['last_message_at'] = '2026-10-30T04:00:00Z';
    gateway.roles.first['unread_count'] = 1;
    await key.currentState!.refresh();
    await tester.pump();
    expect(tester.widget<UnreadBadge>(badge).count, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    gateway.close();
  });

  testWidgets(
      'returning from chat accepts another tap while refresh is pending',
      (tester) async {
    final gateway = _ReturnRefreshGateway();
    var opens = 0;
    Completer<void>? route;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MessagesPage(
      gateway: gateway,
      groups: gateway,
      onRole: (_) {
        opens++;
        route = Completer<void>();
        return route!.future;
      },
      onGroup: (_) async {},
      onCreate: () {},
      onPartners: () {},
    ))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甜甜'));
    await tester.pump();
    expect(opens, 1);
    await tester.tap(find.text('甜甜'));
    expect(opens, 1);
    route!.complete();
    await tester.pump();
    await tester.tap(find.text('暖暖'));
    await tester.pump();
    expect(opens, 2);
    route!.complete();
    gateway.refreshPending
        .complete(gateway.roles.map(RoleOption.fromJson).toList());
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    gateway.close();
  });
  testWidgets('rapid tab refreshes share the pending chat request',
      (tester) async {
    final gateway = _PendingGateway();
    final key = GlobalKey<MessagesPageState>();
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MessagesPage(
      key: key,
      gateway: gateway,
      groups: gateway,
      onRole: (_) async {},
      onGroup: (_) async {},
      onCreate: () {},
      onPartners: () {},
    ))));
    final requests = List.generate(12, (_) => key.currentState!.refresh());
    await tester.pump();
    expect(gateway.requests, 1);
    gateway.pending.complete(gateway.roles.map(RoleOption.fromJson).toList());
    await tester.pumpAndSettle();
    await Future.wait(requests);
    expect(find.text('甜甜'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    gateway.close();
  });
  Future<void> size(WidgetTester tester, {double scale = 1}) async {
    tester.view.physicalSize = const Size(320, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('short conversation lists fill the viewport without online dots',
      (tester) async {
    await size(tester);
    final gateway = _Gateway();
    addTearDown(gateway.close);
    await tester.pumpWidget(MaterialApp(
        theme: buildStarryTheme(),
        home: Scaffold(
            body: MessagesPage(
                gateway: gateway,
                groups: gateway,
                onRole: (_) async {},
                onGroup: (_) async {},
                onCreate: () {},
                onPartners: () {}))));
    await tester.pumpAndSettle();
    final sheet = find.byKey(const ValueKey('conversation-list-sheet'));
    final bounds = tester.getRect(sheet);
    expect(bounds.width, closeTo(300, 1));
    expect(bounds.top,
        greaterThan(tester.getBottomLeft(find.byType(TextField)).dy));
    expect(
        find.descendant(
            of: sheet,
            matching: find.byWidgetPredicate((w) {
              if (w is! Container || w.decoration is! BoxDecoration) {
                return false;
              }
              final d = w.decoration! as BoxDecoration;
              return d.shape == BoxShape.circle &&
                  (d.color == HomePalette.onlineGreen ||
                      d.color == StarryPalette.online);
            })),
        findsNothing);
    expect(find.byType(UnreadBadge), findsWidgets);
  });

  testWidgets(
      'history opens real conversations with previews and searchable group names',
      (tester) async {
    await size(tester);
    final gateway = _Gateway();
    String? opened;
    await tester.pumpWidget(MaterialApp(
        theme: buildStarryTheme(),
        home: Scaffold(
            body: MessagesPage(
                gateway: gateway,
                groups: gateway,
                onRole: (r) async {
                  opened = r.id;
                },
                onGroup: (g) async {
                  opened = g.id;
                },
                onCreate: () {},
                onPartners: () {}))));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('新建'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('聊天记录'));
    await tester.pumpAndSettle();
    expect(find.text('一起去看电影吧'), findsOneWidget);
    expect(find.text('深夜心情树洞'), findsOneWidget);
    expect(find.text('发起聊天'), findsOneWidget);
    await tester.tap(find.byTooltip('搜索'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '树洞');
    await tester.pumpAndSettle();
    expect(find.text('甜甜'), findsNothing);
    await tester.tap(find.text('深夜心情树洞'));
    await tester.pumpAndSettle();
    expect(opened, 'group');
  });

  testWidgets('real counts, pinned collapse, filters and new menu callbacks',
      (tester) async {
    await size(tester);
    final gateway = _Gateway();
    int create = 0, role = 0, community = 0, unread = 0;
    await tester.pumpWidget(MaterialApp(
        theme: buildStarryTheme(),
        home: Scaffold(
            body: MessagesPage(
                gateway: gateway,
                groups: gateway,
                onRole: (_) async {},
                onGroup: (_) async {},
                onCreate: () => create++,
                onPartners: () {},
                onCreateRole: () => role++,
                onCommunity: () => community++,
                onUnreadChanged: (n) => unread = n))));
    await tester.pumpAndSettle();
    expect(find.text('Starry 搭子'), findsNothing);
    expect(find.text('聊天'), findsNothing);
    expect(find.text('全部'), findsOneWidget);
    expect(find.text('单聊'), findsOneWidget);
    expect(find.text('群聊'), findsOneWidget);
    final search = find.widgetWithText(TextField, '搜索搭子或聊天记录');
    expect(search, findsOneWidget);
    expect(tester.getCenter(search).dy,
        closeTo(tester.getCenter(find.byTooltip('新建')).dy, 1));
    await tester.tap(search);
    await tester.enterText(search, '甜甜');
    await tester.pumpAndSettle();
    expect(find.text('暖暖'), findsNothing);
    await tester.tap(find.byTooltip('退出搜索'));
    await tester.pumpAndSettle();
    expect(find.text('暖暖'), findsOneWidget);
    expect(unread, 16);
    expect(tester.getTopLeft(find.text('甜甜')).dy,
        lessThan(tester.getTopLeft(find.text('暖暖')).dy));
    await tester.tap(find.text('群聊'));
    await tester.pumpAndSettle();
    expect(find.text('暖暖'), findsNothing);
    expect(find.text('深夜心情树洞'), findsOneWidget);
    for (final title in ['创建群聊', '创建搭子', '从社区添加']) {
      await tester.tap(find.byTooltip('新建'));
      await tester.pumpAndSettle();
      expect(find.text('创建搭子'), findsOneWidget);
      expect(
          tester
              .widgetList<InkMenuRow>(find.byType(InkMenuRow))
              .map((row) => row.art),
          orderedEquals(['groups', 'people', 'doc', 'tab3']));
      await tester.tap(find.text(title).last);
      await tester.pumpAndSettle();
    }
    expect([create, role, community], [1, 1, 1]);
    expect(tester.takeException(), isNull);
    gateway.close();
  });
  testWidgets('long press saves read, mute, pin and archive with confirmation',
      (tester) async {
    await size(tester);
    final gateway = _Gateway();
    await tester.pumpWidget(MaterialApp(
        theme: buildStarryTheme(),
        home: Scaffold(
            body: MessagesPage(
                gateway: gateway,
                groups: gateway,
                onRole: (_) async {},
                onGroup: (_) async {},
                onCreate: () {},
                onPartners: () {}))));
    await tester.pumpAndSettle();
    Future<void> action(String title) async {
      await tester.longPress(find.text('暖暖'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(title).last);
      await tester.pumpAndSettle();
    }

    await action('标记为已读');
    expect(gateway.roles[1]['unread_count'], 0);
    await action('消息免打扰');
    expect(gateway.roles[1]['muted'], true);
    await action('置顶聊天');
    expect(gateway.roles[1]['pinned'], true);
    await action('移出列表');
    expect(find.text('移出列表？'), findsOneWidget);
    expect(find.textContaining('保留搭子、群聊和聊天记录'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.text('暖暖'), findsOneWidget);
    await action('移出列表');
    await tester.tap(find.text('移出列表'));
    await tester.pumpAndSettle();
    expect(gateway.roles[1]['archived'], true);
    expect(find.text('暖暖'), findsNothing);
    expect(tester.takeException(), isNull);
    gateway.close();
  });
  testWidgets(
      'large text, long names and previews fit the narrow list and menus',
      (tester) async {
    await size(tester);
    final gateway = _Gateway();
    gateway.roles[0]['nickname'] = '这是一个很长很长的搭子名字';
    const longPreview = '我想跟你分享今天发生的一件小事，我们可以晚一点再慢慢聊下去。';
    gateway.roles[1]['last_message'] = longPreview;
    await tester.pumpWidget(MaterialApp(
        theme: buildStarryTheme(),
        builder: (_, child) => MediaQuery(
            data: const MediaQueryData(
                size: Size(320, 850), textScaler: TextScaler.linear(1.4)),
            child: child!),
        home: Scaffold(
            body: MessagesPage(
                gateway: gateway,
                groups: gateway,
                onRole: (_) async {},
                onGroup: (_) async {},
                onCreate: () {},
                onPartners: () {}))));
    await tester.pumpAndSettle();
    final preview = find.text(longPreview);
    expect(tester.widget<Text>(preview).maxLines, 1);
    expect(tester.renderObject<RenderParagraph>(preview).didExceedMaxLines,
        isTrue);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('新建'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('创建群聊'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('暖暖'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    gateway.close();
  });
}
