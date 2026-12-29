import 'package:starry/shared/widgets/call_control.dart';
import 'package:starry/shared/widgets/icon_feedback.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:ui' as ui;

void main() {
  for (final width in [320.0, 414.0]) {
    testWidgets('Call press stays inside the disc at width $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 810);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var taps = 0;
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: RepaintBoundary(
                  key: key,
                  child: Row(children: [
                    CallControl(Icons.volume_up_outlined, '扬声器', () => taps++,
                        active: true),
                    CallControl(Icons.mic_off_outlined, '取消静音', () => taps++),
                  ])))));
      await tester.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      Future<List<int>> pixels() async {
        final image = boundary.toImageSync();
        final bytes = await tester.runAsync(
            () => image.toByteData(format: ui.ImageByteFormat.rawRgba));
        image.dispose();
        return bytes!.buffer.asUint8List();
      }

      final before = await pixels();
      final press =
          await tester.startGesture(tester.getCenter(find.text('扬声器')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 80));
      final after = await pixels();
      final radius = width < 350 ? 30.0 : 39.0;
      final center = Offset(width / 4, radius);
      var changes = 0;
      for (var i = 0; i < before.length; i += 4) {
        if (before[i] == after[i] &&
            before[i + 1] == after[i + 1] &&
            before[i + 2] == after[i + 2]) {
          continue;
        }
        final point = Offset((i ~/ 4) % width + .5, (i ~/ 4 ~/ width) + .5);
        expect((point - center).distance, lessThan(radius + 1));
        changes++;
      }
      expect(changes, greaterThan(500));
      await press.up();
      await tester.pumpAndSettle();
      expect(taps, 1);
      await tester.tap(find.byType(IconFeedback).last);
      expect(taps, 2);
    });
  }
}
