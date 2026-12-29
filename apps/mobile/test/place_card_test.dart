import 'package:starry/features/chat/presentation/widgets/place_card.dart';
import 'package:starry/features/chat/presentation/widgets/reply_images.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const id = 'a9b98782-d112-4015-a7ca-95b8fdf5962b';
  test('place route and image remain separate', () {
    final parts = splitReplyImages(
        '附近这家。[[place:$id]]然后去这里。[[route:$id]] https://example.org/a.jpg');
    expect(parts.map((p) => p.isMedia), [false, true, false, true, true]);
    expect(parts[1].isPlace, isTrue);
    expect(parts[3].isPlace, isFalse);
  });
  testWidgets(
      'narrow place with long name, no image, large text and navigation',
      (tester) async {
    MethodCall? launch;
    const channel = MethodChannel('starry/device_tools');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      launch = call;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: MediaQuery(
                    data: const MediaQueryData(
                        size: Size(320, 640), textScaler: TextScaler.linear(2)),
                    child: SizedBox(
                        width: 224,
                        child: PlaceCard(
                            id: id,
                            token: null,
                            fetch: (id) async => {
                                  'name': '南门烤鸭·新京菜·门框卤煮爆肚(北京站店)',
                                  'location': '116.43,39.90',
                                  'origin': {
                                    'name': '北京站',
                                    'location': '116.42,39.90'
                                  },
                                  'distance': 342,
                                  'address': '东受禄街37号',
                                  'tags': ['北京菜', '烤鸭', '单人套餐'],
                                  'rating': '4.6',
                                  'price': '60',
                                  'photos': [],
                                  'tel': '010-12345678',
                                  'hours': '10:00-22:00'
                                })))))));
    await tester.pumpAndSettle();
    expect(find.text('距北京站 342 米'), findsOneWidget);
    expect(find.byIcon(Icons.storefront_rounded), findsOneWidget);
    await tester.tap(find.text('导航'));
    await tester.pumpAndSettle();
    expect(launch?.method, 'openRoute');
    final query = Uri.parse(launch!.arguments as String).queryParameters;
    expect(query['from'], '116.42,39.90,北京站');
    expect(query['mode'], 'walk');
    await tester.tap(find.text('东受禄街37号'));
    await tester.pumpAndSettle();
    expect(find.text('步行导航'), findsOneWidget);
    await tester.tap(find.text('电话'));
    await tester.pumpAndSettle();
    expect(launch?.method, 'dialPlace');
    expect(launch?.arguments, '010-12345678');
  });
  testWidgets(
      'device card uses distance from you and opens a destination-only route',
      (tester) async {
    const channel = MethodChannel('starry/device_tools');
    MethodCall? launch;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      launch = call;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: PlaceCard(
                id: id,
                token: null,
                fetch: (_) async => {
                      'name': '测试餐厅',
                      'location': '116,40',
                      'origin': {'name': '当前位置', 'source': 'device'},
                      'distance': 622,
                      'address': '测试街',
                      'tags': ['小吃'],
                      'photos': [],
                    }))));
    await tester.pumpAndSettle();
    expect(find.text('距你 622 米'), findsOneWidget);
    await tester.tap(find.text('导航'));
    await tester.pumpAndSettle();
    final args = Uri.parse(launch!.arguments as String).queryParameters;
    expect(args.containsKey('from'), isFalse);
    expect(args['to'], '116,40,测试餐厅');
  });
}
