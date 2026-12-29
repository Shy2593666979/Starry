import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/roles/presentation/home_companion_carousel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> mountCarousel(WidgetTester tester, {double width = 360}) async {
  await tester.binding.setSurfaceSize(Size(width, 800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: HomeCompanionCarousel(
              roles: [
                for (var i = 0; i < 8; i++)
                  RoleOption(
                      id: 'r$i',
                      name: '老师',
                      nickname: '搭子$i',
                      builtin: true)
              ],
              active: true,
              headline: '今天，想和谁一起？',
              onChat: (_) async {},
              onDetail: (_) async {},
              onAll: () {}))));
  await tester.pumpAndSettle();
}

PageController pages(WidgetTester tester) =>
    tester.widget<PageView>(find.byType(PageView)).controller!;

void main() {
  testWidgets('dual portrait carousel peeks next companion and advances on tap',
      (tester) async {
    await mountCarousel(tester);
    final initial = pages(tester).page!;
    expect(find.byKey(const ValueKey('companion-card-r0')), findsOneWidget);
    expect(find.byKey(const ValueKey('companion-card-r1')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('companion-card-r1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(pages(tester).page! - initial, inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(pages(tester).page, closeTo(initial + 1, .001));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('auto-advance and pagination dots keep active card synced',
      (tester) async {
    await mountCarousel(tester);
    final initial = pages(tester).page!;
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(pages(tester).page, closeTo(initial + 1, .001));
    await tester.tap(find.byKey(const ValueKey('carousel-dot-r2')));
    await tester.pumpAndSettle();
    expect(pages(tester).page, closeTo(initial + 2, .001));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final width in [320.0, 390.0]) {
    testWidgets('dual portrait carousel renders cleanly at width $width',
        (tester) async {
      await mountCarousel(tester, width: width);
      expect(find.text('今天，想和谁一起？'), findsOneWidget);
      expect(find.text('和我聊聊'), findsOneWidget);
      expect(find.text('在线'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
