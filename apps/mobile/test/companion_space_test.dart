import 'package:starry/core/config/app_config.dart';
import 'package:starry/core/theme/app_theme.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/group_chat/data/group_gateway.dart';
import 'package:starry/features/roles/presentation/companion_space_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Gateway extends HttpApiGateway {
  _Gateway()
      : super(
            config: AppConfig(apiBaseUri: Uri.parse('http://localhost:8000')));
  @override
  Future<List<RoleOption>> listRoles() async => [
        for (var i = 1; i <= 10; i++)
          RoleOption(
              id: '$i',
              name: '女朋友',
              nickname: '搭子$i',
              builtin: i != 2,
              openingLine: '测试用的自定义开场白')
      ];
  @override
  Future<List<ChatGroup>> listGroups() async => [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('starry/local_chat'),
          (call) async => call.method == 'loadRoleOrder' ? <String>[] : null));
  tearDown(() => TestDefaultBinaryMessengerBinding
      .instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('starry/local_chat'), null));
  for (final width in [320.0, 360.0]) {
    testWidgets(
        'home preview opens the full directory for every companion at $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final gateway = _Gateway();
      final opened = <String>[];
      var communityVisits = 0;
      Future<void> showHome(bool active) => tester.pumpWidget(MaterialApp(
          theme: buildStarryTheme(),
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!),
          home: Scaffold(
              body: CompanionSpacePage(
                  active: active,
                  gateway: gateway,
                  groups: gateway,
                  userId: 'strip-test',
                  nickname: '一个需要在窄屏上换行的很长很长的用户昵称',
                  onChat: (_) async {},
                  onDetail: (role) async {
                    opened.add(role.id);
                  },
                  onOpenGroup: (_) async {},
                  onCreateGroup: (_) async {},
                  onCreateRole: () async {},
                  onAllGroups: () {},
                  onCommunity: () => communityVisits++,
                  onMessages: () {}))));
      await showHome(true);
      await tester.pumpAndSettle();
      expect(find.text('我的搭子'), findsOneWidget);
      expect(find.textContaining('一个需要在窄屏上换行'), findsOneWidget);
      expect(find.text('今天想和谁聊聊？'), findsOneWidget);
      expect(find.text('共 10 个'), findsOneWidget);
      int currentId() =>
          Iterable<int>.generate(10, (i) => i + 1).singleWhere((id) =>
              find.byKey(ValueKey('companion-card-$id')).evaluate().isNotEmpty);
      final initial = currentId();
      await showHome(false);
      await showHome(true);
      final selected = currentId();
      expect(selected, isNot(initial));
      await tester
          .state<CompanionSpacePageState>(find.byType(CompanionSpacePage))
          .refresh();
      await tester.pumpAndSettle();
      expect(currentId(), selected);
      expect(find.text('和她聊聊').hitTestable(), findsOneWidget);
      final intro =
          tester.getRect(find.byKey(ValueKey('carousel-greeting-$selected')));
      final portrait =
          tester.getRect(find.byKey(ValueKey('companion-portrait-$selected')));
      final chat = tester.getRect(find.text('和她聊聊'));
      expect(intro.right, lessThanOrEqualTo(portrait.left - 10));
      expect(intro.bottom, lessThan(chat.top));
      expect(chat.right, lessThan(portrait.left));
      expect(find.textContaining('测试用的自定义开场白'), findsNothing);
      final other = selected == 2 ? 3 : 2;
      await tester.tap(find.text('搭子$other').first);
      await tester.pumpAndSettle();
      expect(currentId(), other);
      await tester.tap(find.text('搭子1').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('companion-card-1')).first);
      await tester.pumpAndSettle();
      expect(opened, ['1']);
      expect(find.text('最近聊天'), findsOneWidget);
      expect(find.text('发现搭子', skipOffstage: false), findsNothing);
      expect(find.text('搭子1'), findsWidgets);
      expect(communityVisits, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      gateway.close();
    });
  }
}
