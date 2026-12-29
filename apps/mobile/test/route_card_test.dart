import 'dart:async';

import 'package:starry/features/chat/presentation/widgets/chat_viewport_resize.dart';
import 'package:starry/features/chat/presentation/widgets/reply_images.dart';
import 'package:starry/features/chat/presentation/widgets/route_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const id = 'a9b98782-d112-4015-a7ca-95b8fdf5962b';
  test('split a route alongside chat text and photos', () {
    final parts =
        splitReplyImages('开车去。[[route:$id]]接下来 https://example.org/car.jpg');
    expect(parts.map((p) => p.isMedia), [false, true, false, true]);
    expect(parts[1].routeId, id);
  });
  testWidgets(
      'narrow route card changes mode, opens details and passes coordinates to Android',
      (t) async {
    MethodCall? launch;
    const channel = MethodChannel('starry/device_tools');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      launch = call;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    final modes = <String?>[];
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: MediaQuery(
                    data: const MediaQueryData(
                        size: Size(320, 640), textScaler: TextScaler.linear(2)),
                    child: SizedBox(
                        width: 230,
                        child: RouteCard(
                            id: id,
                            token: null,
                            fetch: (id, {mode, required refresh}) async {
                              modes.add(mode);
                              return {
                                'origin': {
                                  'name': '北京站',
                                  'address': '北京站',
                                  'location': '116.42,39.90'
                                },
                                'destination': {
                                  'name': '天坛公园东门',
                                  'address': '天坛公园东门',
                                  'location': '116.41,39.88'
                                },
                                'map': {
                                  'latitude': 39.89,
                                  'longitude': 116.42,
                                  'zoom': 15
                                },
                                'mode': mode ?? 'driving',
                                'duration': 1260,
                                'distance': 4200,
                                'steps': ['沿路直行']
                              };
                            })))))));
    await t.pumpAndSettle();
    expect(find.text('预计 21分'), findsOneWidget);
    await t.tap(find.text('步行'));
    await t.pumpAndSettle();
    expect(modes, [null, 'walking']);
    await t.tap(find.text('路线详情'));
    await t.pumpAndSettle();
    expect(find.text('沿路直行'), findsOneWidget);
    Navigator.pop(t.element(find.text('沿路直行')));
    await t.pumpAndSettle();
    await t.tap(find.text('导航'));
    await t.pumpAndSettle();
    expect(launch?.method, 'openRoute');
    final query = Uri.parse(launch!.arguments as String).queryParameters;
    expect(query['mode'], 'walk');
    expect(query['from'], '116.42,39.90,北京站');
    expect(query['to'], '116.41,39.88,天坛公园东门');
  });

  testWidgets(
      'async route card growth auto-scrolls to bottom when anchored and preserves history when scrolled up',
      (t) async {
    Map<String, dynamic> sampleRoute() => {
          'origin': {
            'name': '北京市',
            'address': '北京市',
            'location': '116.40,39.90'
          },
          'destination': {
            'name': '洛阳市',
            'address': '洛阳市',
            'location': '112.45,34.62'
          },
          'map': {
            'latitude': 37.26,
            'longitude': 114.42,
            'zoom': 6,
            'lines': <Map<String, dynamic>>[],
            'pins': [
              [0.2, 0.2],
              [0.8, 0.8]
            ],
          },
          'mode': 'driving',
          'duration': 30800,
          'distance': 800000,
          'tolls': 335,
          'steps': ['沿京港澳高速行驶'],
        };

    // Case 1: Anchored at bottom on initial entry -> stays pinned to bottom after RouteCard expands.
    final scrollBottom = ScrollController();
    addTearDown(scrollBottom.dispose);
    final pendingBottom = Completer<Map<String, dynamic>>();
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 500,
          width: 360,
          child: ChatViewportResize(
            controller: scrollBottom,
            child: ListView(
              controller: scrollBottom,
              children: [
                for (var i = 0; i < 12; i++)
                  SizedBox(height: 60, child: Text('历史消息 $i')),
                RouteCard(
                  id: id,
                  token: null,
                  fetch: (_, {mode, required refresh}) => pendingBottom.future,
                ),
              ],
            ),
          ),
        ),
      ),
    ));
    await t.pump();
    scrollBottom.jumpTo(scrollBottom.position.maxScrollExtent);
    await t.pump();
    final beforeExtent = scrollBottom.position.maxScrollExtent;
    pendingBottom.complete(sampleRoute());
    await t.pump();
    await t.pump();
    expect(scrollBottom.position.maxScrollExtent, greaterThan(beforeExtent + 150));
    expect(scrollBottom.position.extentAfter, closeTo(0, .5));
    expect(find.text('路线详情'), findsOneWidget);
    expect(find.text('导航'), findsOneWidget);

    // Case 2: Scrolled up reading history -> RouteCard expanding does NOT hijack scroll position.
    final scrollHistory = ScrollController();
    addTearDown(scrollHistory.dispose);
    final pendingHistory = Completer<Map<String, dynamic>>();
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 500,
          width: 360,
          child: ChatViewportResize(
            controller: scrollHistory,
            child: ListView(
              controller: scrollHistory,
              children: [
                for (var i = 0; i < 12; i++)
                  SizedBox(height: 60, child: Text('历史消息 $i')),
                RouteCard(
                  id: id,
                  token: null,
                  fetch: (_, {mode, required refresh}) => pendingHistory.future,
                ),
              ],
            ),
          ),
        ),
      ),
    ));
    await t.pump();
    scrollHistory.jumpTo(120);
    await t.pump();
    pendingHistory.complete(sampleRoute());
    await t.pump();
    await t.pump();
    expect(scrollHistory.offset, closeTo(120, .5));
  });
}
