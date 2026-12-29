import 'package:starry/core/widgets/startup_reveal.dart';
import 'package:starry/core/widgets/startup_brand_scene.dart';
import 'package:starry/core/design/starry_wordmark.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Color sky(WidgetTester tester) => tester
      .widget<ColoredBox>(find.byKey(const ValueKey('startup-sky')))
      .color;

  for (final brightness in Brightness.values) {
    testWidgets('native launch color fades into $brightness home in 1200ms',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: const StartupBrandScene()));
      final palette =
          brightness == Brightness.dark ? TodayColors.dark : TodayColors.light;
      expect(sky(tester), palette.dawnStart);
      final center = tester.getCenter(find.byType(StarryWordmark));
      for (final alpha in [0.84375, 0.5, 0.15625, 0.0]) {
        await tester.pump(const Duration(milliseconds: 300));
        expect(sky(tester).a, closeTo(alpha, .001));
        expect(tester.getCenter(find.byType(StarryWordmark)), center);
      }
      await tester.pump(const Duration(milliseconds: 1600));
      expect(sky(tester).a, 0);
      expect(find.byType(TodayBackdrop), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('transparent launch chrome follows the cover through the fade',
      (tester) async {
    late VoidCallback ready;
    await tester.pumpWidget(MaterialApp(home: StartupReveal(builder: (onReady) {
      ready = onReady;
      return const AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(statusBarColor: Colors.transparent),
        child: Scaffold(backgroundColor: Color(0xFFF5EDE3)),
      );
    })));
    final sceneChrome = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find.descendant(
            of: find.byType(StartupBrandScene),
            matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>)));
    expect(sceneChrome.value.statusBarColor, Colors.transparent);
    expect(sceneChrome.value.systemNavigationBarColor, Colors.transparent);
    ready();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2700));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(StartupBrandScene), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.byType(StartupBrandScene), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('logo stays above center and never moves as the tagline appears',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: StartupBrandScene()));
    final logo = find.byType(StarryWordmark);
    final before = tester.getRect(logo);
    final scene = tester.getRect(find.byType(StartupBrandScene));
    expect(before.center.dx, scene.center.dx);
    expect(before.center.dy, lessThan(scene.center.dy));
    expect(before.width, closeTo(174, .001));
    expect(before.height, closeTo(174, .001));
    double logoOpacity() => tester
        .widget<Opacity>(find.byKey(const ValueKey('startup-logo')))
        .opacity;
    expect(logoOpacity(), 0);
    await tester.pump(const Duration(milliseconds: 120));
    expect(logoOpacity(), inExclusiveRange(0, 1));
    expect(tester.getRect(logo), before);
    await tester.pump(const Duration(milliseconds: 240));
    expect(logoOpacity(), closeTo(1, .000001));
    expect(tester.getRect(logo), before);
    for (final duration in [900, 900, 900]) {
      await tester.pump(Duration(milliseconds: duration));
      expect(tester.getRect(logo), before);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Chinese tagline reveals in order with punctuation',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: StartupBrandScene()));
    double opacity(String key) =>
        tester.widget<Opacity>(find.byKey(ValueKey(key))).opacity;
    expect(find.text('每个人，'), findsOneWidget);
    expect(find.text('都可以成为你的搭子'), findsOneWidget);
    expect(opacity('startup-tagline-first'), 0);
    expect(opacity('startup-tagline-second'), 0);
    await tester.pump(const Duration(milliseconds: 1000));
    expect(opacity('startup-tagline-first'), greaterThan(0));
    expect(opacity('startup-tagline-second'), 0);
    await tester.pump(const Duration(milliseconds: 1700));
    expect(opacity('startup-tagline-first'), 1);
    expect(opacity('startup-tagline-second'), 1);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion shows the complete tagline immediately',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: MediaQuery(
      data: MediaQueryData(disableAnimations: true),
      child: StartupBrandScene(),
    )));
    for (final key in [
      'startup-logo',
      'startup-tagline-first',
      'startup-tagline-second'
    ]) {
      expect(tester.widget<Opacity>(find.byKey(ValueKey(key))).opacity, 1);
    }
    expect(sky(tester).a, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('loads underneath the animated cover until explicitly ready',
      (tester) async {
    late VoidCallback ready;
    var builds = 0;
    await tester.pumpWidget(MaterialApp(home: StartupReveal(builder: (onReady) {
      builds++;
      ready = onReady;
      return const Scaffold(body: Text('已加载的首页'));
    })));
    expect(builds, 1);
    expect(find.text('已加载的首页'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(StarryWordmark), findsOneWidget);
    ready();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pump();
    expect(find.byType(StarryWordmark), findsNothing);
    expect(find.text('已加载的首页'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    ready();
    expect(tester.takeException(), isNull);
  });

  testWidgets('cached data waits for the intro while home is already mounted',
      (tester) async {
    late VoidCallback ready;
    await tester.pumpWidget(MaterialApp(home: StartupReveal(builder: (onReady) {
      ready = onReady;
      return const Scaffold(body: Text('预加载首页'));
    })));
    ready();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.byType(StartupBrandScene), findsOneWidget);
    expect(find.text('预加载首页'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pump();
    expect(find.byType(StartupBrandScene), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
