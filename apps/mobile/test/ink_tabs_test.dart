import 'package:starry/core/design/ink_style.dart';
import 'package:starry/core/design/reference_design.dart';
import 'package:starry/core/role_avatar_store.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
      'all primary tabs keep the illustrated navigation and tap targets',
      (tester) async {
    final controller = PageController();
    addTearDown(controller.dispose);
    tester.view.physicalSize = const Size(960, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const labels = ['首页', '聊天', '娱乐', '社区', '我的'];
    int? tapped;
    double? height;
    for (var i = 0; i < labels.length; i++) {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              bottomNavigationBar: ReferenceNavigation(
                  entertainment: true,
                  pageController: controller,
                  selected: i,
                  unread: 3,
                  onSelected: (v) => tapped = v,
                  onCreate: () {}))));
      await tester.pumpAndSettle();
      final nav = find.byType(InkNavigation);
      height ??= tester.getSize(nav).height;
      expect(tester.getSize(nav).height, height);
      expect(find.text('3'), findsOneWidget);
      expect(tester.widget<Text>(find.text(labels[i])).style?.fontWeight,
          FontWeight.w700);
      await tester.tap(find.text(labels[i]));
      expect(tapped, i);
    }
  });
  testWidgets('uploaded portrait overrides illustrated defaults',
      (tester) async {
    final previous = RoleAvatarStore.images.value;
    addTearDown(() => RoleAvatarStore.images.value = previous);
    RoleAvatarStore.images.value = {};
    await tester.pumpWidget(const MaterialApp(
        home: Center(child: InkPortrait(role: '女朋友', size: 48))));
    expect(
        find.image(const AssetImage('assets/avatars_square/girlfriend.webp')),
        findsOneWidget);
    final bytes =
        (await rootBundle.load('assets/ink/star.png')).buffer.asUint8List();
    RoleAvatarStore.images.value = {'女朋友': bytes};
    await tester.pump();
    expect(
        find.image(const AssetImage('assets/avatars_square/girlfriend.webp')),
        findsNothing);
    expect(find.byType(TodayCircleAvatar), findsOneWidget);
  });
}
