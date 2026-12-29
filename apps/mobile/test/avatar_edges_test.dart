import 'dart:convert';
import 'dart:ui' as ui;
import 'package:starry/core/role_avatar_store.dart';
import 'package:starry/shared/widgets/assistant_avatar.dart';
import 'package:starry/shared/widgets/user_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(RoleAvatarStore.clear);
  testWidgets(
      'dark uploaded portraits fill both avatar shapes without a pale rim',
      (tester) async {
    final data = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawColor(const Color(0xff101010), BlendMode.src);
      final picture = recorder.endRecording();
      final image = await picture.toImage(64, 64);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      picture.dispose();
      return base64Encode(bytes!.buffer.asUint8List());
    });
    RoleAvatarStore.set('edge', data!);
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
        home: Center(
            child: RepaintBoundary(
                key: key,
                child: ColoredBox(
                    color: Colors.black,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      AssistantAvatar(
                          role: 'edge',
                          size: 64,
                          backgroundColor: Colors.white),
                      AssistantAvatar(
                          role: 'edge',
                          size: 64,
                          cornerRadius: 32,
                          backgroundColor: Colors.white),
                      ClipOval(
                          child: UserAvatar(
                              avatarData: data,
                              size: 64,
                              backgroundColor: Colors.white)),
                    ]))))));
    await tester.runAsync(() async {
      await precacheImage(MemoryImage(RoleAvatarStore.images.value['edge']!),
          key.currentContext!);
      for (final img in tester.widgetList<Image>(find.byType(Image))) {
        await precacheImage(img.image, key.currentContext!);
      }
    });
    await tester.pumpAndSettle();
    final bytes = await tester.runAsync(() async {
      final image = await (key.currentContext!.findRenderObject()!
              as RenderRepaintBoundary)
          .toImage(pixelRatio: 2);
      final result = await image.toByteData();
      image.dispose();
      return result!;
    });
    for (var x = 0; x < 384; x++) {
      expect(bytes!.getUint8((64 * 384 + x) * 4), inInclusiveRange(14, 18),
          reason: 'centerline x=$x');
    }
    var maxChannel = 0;
    for (var i = 0; i < bytes!.lengthInBytes; i += 4) {
      if (bytes.getUint8(i) > maxChannel) maxChannel = bytes.getUint8(i);
    }
    expect(maxChannel, lessThanOrEqualTo(19));
  });
}
