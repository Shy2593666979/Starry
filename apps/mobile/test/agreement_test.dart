import 'package:starry/features/chat/presentation/agreement_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('manage agreements from a single chat', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final rows = <Map<String, dynamic>>[];
    Future<Object?> request(String action, Map<String, dynamic> data) async {
      switch (action) {
        case 'create':
          rows.add({...data, 'title': '每日早报', 'id': 'a', 'version': 1});
        case 'delete':
          rows.clear();
        case 'records':
          return [
            {'title': '每日早报', 'sent': '2026-12-10 09:00', 'content': '早呀'}
          ];
      }
      return rows;
    }

    await tester.pumpWidget(
        MaterialApp(home: AgreementPage(partner: '甜甜', request: request)));
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      final f = find.text(label);
      await tester.ensureVisible(f);
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    expect(find.text('还没有约定'), findsOneWidget);
    await tap('新建约定');
    await tester.enterText(find.byType(TextField), '整理新闻');
    await tap('创建约定');
    await tap('每日早报');
    await tap('执行记录');
    expect(find.text('早呀'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap('删除约定');
    await tester.tap(find.widgetWithText(FilledButton, '删除约定'));
    await tester.pumpAndSettle();
    expect(rows, isEmpty);
  });
}
