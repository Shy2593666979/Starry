import 'package:starry/features/chat/presentation/widgets/reply_images.dart';
import 'package:starry/features/chat/presentation/widgets/report_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final logo = find.byWidgetPredicate((widget) =>
      widget is Image &&
      widget.image is AssetImage &&
      (widget.image as AssetImage).assetName.contains('starry_logo'));

  testWidgets('report marker opens a mixed report and collapses failed photos',
      (tester) async {
    const id = '12345678-1234-1234-1234-123456789abc';
    final parts = splitReplyImages('早呀\n[[report:$id]]');
    expect(parts.last.isReport, isTrue);
    expect(parts.last.routeId, id);
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Center(
                child: ReportCard(
                    id: id,
                    token: null,
                    fetch: () async => {
                          'title': '科技周报',
                          'name': '甜甜',
                          'date': '2026-12-17',
                          'items': [
                            {'title': '第一条', 'body': '无图正文'},
                            {
                              'title': '第二条',
                              'body': '有图正文',
                              'photo': 'https://example.org/test.jpg',
                              'source': 'https://example.org'
                            },
                          ]
                        })))));
    await tester.pumpAndSettle();
    expect(logo, findsNothing);
    await tester.tap(find.text('共 2 条资讯，查看全部'));
    await tester.pumpAndSettle();
    expect(logo, findsNothing);
    expect(find.text('听甜甜读周报'), findsOneWidget);
    expect(find.text('无图正文'), findsOneWidget);
    expect(find.text('有图正文'), findsOneWidget);
    expect(find.text('查看来源 '), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.text('扫码查看 Starry 开源项目'), findsNothing);
    expect(find.byTooltip('收藏'), findsNothing);
    expect(find.byTooltip('取消收藏'), findsNothing);
    expect(find.byTooltip('分享'), findsOneWidget);
    await tester.tap(find.byTooltip('分享'));
    await tester.pumpAndSettle();
    expect(find.text('扫码查看 Starry 开源项目'), findsNothing);
    expect(find.bySemanticsLabel('Starry GitHub 仓库二维码'), findsNothing);
    expect(logo, findsNothing);
    expect(find.text('保存图片'), findsOneWidget);
    expect(find.text('微信'), findsOneWidget);
    expect(find.text('分享文字'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('background during startup stays paused on return',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: ReportPage(id: 'background', token: null, report: {
      'title': '生活日报',
      'name': '甜甜',
      'date': '2026-12-17',
      'items': [
        {'title': '新闻', 'body': '正文'}
      ]
    })));
    final button = tester.widget<InkWell>(find
        .ancestor(of: find.text('听甜甜读日报'), matching: find.byType(InkWell))
        .first);
    button.onTap!();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('继续朗读'), findsOneWidget);
    expect(find.text('暂停朗读'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  for (final count in [5, 10]) {
    testWidgets('preview shows three of $count stories', (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Center(
                  child: ReportCard(
                      id: 'edition-$count',
                      token: null,
                      fetch: () async => {
                            'title': '科技早报',
                            'date': '2026-12-18',
                            'name': '甜甜',
                            'items': List.generate(count,
                                (i) => {'title': '新闻标题$i', 'body': '正文$i'})
                          })))));
      await tester.pumpAndSettle();
      expect(find.textContaining('新闻标题'), findsNWidgets(3));
      await tester.tap(find.text('共 $count 条资讯，查看全部'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('正文${count - 1}'), 200,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('正文${count - 1}'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('save and share export the full scrollable edition',
      (tester) async {
    const channel = MethodChannel('starry/device_tools');
    final calls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'saveReportImage' ? 'album' : 'shared';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(MaterialApp(
        home: ReportPage(id: 'demo', token: null, report: {
      'title': '生活日报',
      'name': '甜甜',
      'date': '2026-12-17',
      'items': List.generate(
          10,
          (i) => {
                'title': '新闻$i',
                'body': '测试正文。' * 10,
                'source': 'https://example.org/$i'
              })
    })));
    await tester.pumpAndSettle();
    for (final label in ['保存图片', '微信', '朋友圈', '小红书', '更多']) {
      await tester.tap(find.byTooltip('分享'));
      await tester.pumpAndSettle();
      final before = calls.length;
      await tester.tap(find.text(label).last);
      for (var i = 0; i < 60 && before == calls.length; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)));
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(calls.length, before + 1);
    }
    expect(calls.map((e) => e.method), [
      'saveReportImage',
      'reportWeChat',
      'reportMoments',
      'reportXhs',
      'shareReportImage'
    ]);
    for (final call in calls) {
      final bytes = call.arguments as Uint8List;
      expect(bytes.take(4), [137, 80, 78, 71]);
      final header = ByteData.sublistView(bytes);
      expect(header.getUint32(20), greaterThan(header.getUint32(16)));
    }
  });
}
