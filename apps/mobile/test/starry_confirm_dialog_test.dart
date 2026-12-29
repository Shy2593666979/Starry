import 'package:starry/core/theme/app_theme.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/widgets/starry_confirm_dialog.dart';
import 'package:starry/features/group_chat/presentation/create_center_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('quick creation returns each action and supports cancellation',
      (tester) async {
    final results = <String?>[];
    await tester.pumpWidget(MaterialApp(
        theme: buildStarryTheme(),
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () async => results.add(
                        await showModalBottomSheet<String>(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) => const CreateChoiceDialog())),
                    child: const Text('展开'))))));
    for (final label in ['创建搭子', '创建群聊', '发布搭子', '取消']) {
      await tester.tap(find.text('展开'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(results, ['role', 'group', 'share', null]);
  });

  testWidgets(
      'confirmation distinguishes cancel, dismiss and confirm on a narrow screen',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final results = <bool?>[];
    await tester.pumpWidget(MaterialApp(
        theme: buildStarryTheme(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!),
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () async => results.add(
                        await showStarryConfirmDialog(context,
                            title: '确认注销账号？',
                            message: '账号、对话与自定义搭子将被删除，注销后无法恢复。',
                            confirmLabel: '确认注销',
                            cancelLabel: '暂不注销',
                            destructive: true)),
                    child: const Text('打开'))))));
    Future<void> open() async {
      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
    }

    await open();
    final cancel = find.widgetWithText(TextButton, '暂不注销');
    final confirm = find.widgetWithText(FilledButton, '确认注销');
    expect(
        find.descendant(
            of: find.byType(StarryConfirmDialog), matching: find.byType(Icon)),
        findsNothing);
    expect(tester.getSize(cancel).width, tester.getSize(confirm).width);
    expect(tester.widget<Dialog>(find.byType(Dialog)).backgroundColor,
        TodayColors.light.solidSurface);
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    await open();
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    await open();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(results, [false, null, true]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'creation entries remain reachable with large text on a narrow screen',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final opened = <String>[];
    await tester.pumpWidget(MaterialApp(
        theme: buildStarryTheme(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!),
        home: CreateCenterPage(
            onCreateRole: () async => opened.add('role'),
            onCreateGroup: () async => opened.add('group'),
            onPublish: () async => opened.add('share'),
            onManageRoles: () => opened.add('roles'),
            onVoices: () => opened.add('voices'))));
    await tester.pumpAndSettle();
    for (final text in ['创建搭子', '创建群聊', '我的搭子', '创建音色']) {
      await tester.scrollUntilVisible(find.text(text), 160,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(text));
      await tester.pumpAndSettle();
      expect(find.text(text).hitTestable(), findsOneWidget);
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }
    expect(opened, ['role', 'group', 'roles', 'voices']);
    expect(tester.takeException(), isNull);
  });
}
