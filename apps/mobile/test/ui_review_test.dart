import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/memory/presentation/memory_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Memories implements MemoryGateway {
  final items = [
    MemoryItem(id: 'm1', content: '喜欢深蓝色', createdAt: DateTime(2026))
  ];
  final removed = <String>[];
  @override
  Future<List<MemoryItem>> listMemories() async => items;
  @override
  Future<MemoryItem> addMemory(String content) => throw UnimplementedError();
  @override
  Future<void> deleteMemory(String memoryId) async {
    removed.add(memoryId);
    items.removeWhere((item) => item.id == memoryId);
  }
}

void main() {
  test('profile masks private phone data without changing the stored value',
      () {
    for (final entry in {
      '13812345678': '138****5678',
      '+86 138 1234 5678': '****5678',
      '333': '****',
      '': ''
    }.entries) {
      final profile = UserProfile(
          id: '1',
          phone: entry.key,
          username: null,
          assistantName: null,
          personality: null,
          role: null,
          onboardingComplete: true);
      expect(profile.maskedPhone, entry.value);
      expect(profile.phone, entry.key);
    }
  });
  testWidgets('memory deletion requires explicit consent even in dark mode',
      (tester) async {
    final gateway = _Memories();
    await tester.pumpWidget(MaterialApp(
        theme: ThemeData.dark(), home: MemoryPage(gateway: gateway)));
    await tester.pumpAndSettle();
    expect(find.text('新建记忆'), findsOneWidget);
    for (final confirm in [false, true]) {
      await tester.tap(find.byTooltip('删除记忆'));
      await tester.pumpAndSettle();
      expect(find.textContaining('无法恢复'), findsOneWidget);
      expect(gateway.removed, isEmpty);
      await tester.tap(find.text(confirm ? '删除记忆' : '取消'));
      await tester.pumpAndSettle();
      expect(find.text('喜欢深蓝色'), confirm ? findsNothing : findsOneWidget);
    }
    expect(gateway.removed, ['m1']);
  });
}
