import 'dart:async';
import 'dart:ui' as ui;

import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/shared/widgets/assistant_avatar.dart';
import 'package:starry/shared/widgets/avatar_frame.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr/qr.dart';

/// Encode the complete visitor URL locally. The fragment is the guest token.
Future<Uint8List> guestCardPng(RoleOption role, Uri link) async {
  if (!link.hasAuthority ||
      !['https', 'http'].contains(link.scheme) ||
      link.fragment.isEmpty) {
    throw const FormatException('Invalid guest link');
  }
  final qr = QrImage(QrCode.fromData(
      data: link.toString(), errorCorrectLevel: QrErrorCorrectLevel.M));
  final loaded = <ImageInfo>[];
  Future<ui.Image> load(ImageProvider provider) async {
    final stream = provider.resolve(ImageConfiguration.empty);
    final ready = Completer<ImageInfo>();
    final listener = ImageStreamListener((image, _) {
      if (!ready.isCompleted) {
        ready.complete(image);
      } else {
        image.dispose();
      }
    }, onError: (error, stack) {
      if (!ready.isCompleted) ready.completeError(error, stack);
    });
    stream.addListener(listener);
    try {
      final info = await ready.future.timeout(const Duration(seconds: 8));
      loaded.add(info);
      return info.image;
    } finally {
      stream.removeListener(listener);
    }
  }

  try {
    final logo = await load(const AssetImage(defaultAvatarAsset));
    final paper = await load(const AssetImage('assets/ink/paper.png'));
    final portrait = await load(AssistantAvatar.imageProviderFor(role.name))
        .catchError((Object _) => logo);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(3);
    const bounds = Rect.fromLTWH(0, 0, 360, 540);
    canvas.drawRect(
        bounds,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment(-.55, 1),
              colors: [
                Color(0xffcfe5ff),
                Color(0xffeeeaff),
                Color(0xffffebdf)
              ]).createShader(bounds));
    paintImage(
        canvas: canvas,
        rect: bounds,
        image: paper,
        fit: BoxFit.cover,
        opacity: .08);
    void box(Rect rect, double radius, int color) => canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(radius)),
        Paint()..color = Color(color));
    void text(String value, double x, double y, double width, double size,
        FontWeight weight,
        {int color = 0xff172e52, bool left = false}) {
      final painter = TextPainter(
          text: TextSpan(
              text: value.replaceAll(RegExp(r'\s+'), ' ').trim(),
              style: TextStyle(
                  fontFamily: 'sans-serif',
                  fontSize: size,
                  fontWeight: weight,
                  color: Color(color),
                  height: 1.25)),
          textDirection: TextDirection.ltr,
          maxLines: 1,
          ellipsis: '…')
        ..layout(maxWidth: width);
      painter.paint(canvas,
          Offset(left ? x : x - painter.width / 2, y - painter.height / 2));
      painter.dispose();
    }

    void star(double x, double y, double r) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(r);
      final path = Path()
        ..moveTo(0, -1)
        ..quadraticBezierTo(.17, -.16, 1, 0)
        ..quadraticBezierTo(.18, .17, 0, 1)
        ..quadraticBezierTo(-.17, .17, -1, 0)
        ..quadraticBezierTo(-.17, -.17, 0, -1)
        ..close();
      canvas.drawPath(path, Paint()..color = const Color(0xffffdb76));
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = .09
            ..color = const Color(0xffe69330));
      canvas.restore();
    }

    paintImage(
        canvas: canvas, rect: const Rect.fromLTWH(19, 15, 39, 39), image: logo);
    text('星语', 60, 34, 120, 18, FontWeight.w700, left: true);
    text('AI 搭子', 302, 34, 92, 14, FontWeight.w500, color: 0xff49668e);
    canvas.save();
    canvas.translate(180, 155);
    canvas.rotate(-.12);
    box(const Rect.fromLTWH(-101, -93, 202, 186), 88, 0xbdffffff);
    canvas.restore();
    const head = Rect.fromLTWH(89, 64, 182, 182);
    canvas.save();
    canvas.clipPath(Path()..addOval(head));
    canvas.drawRect(head, Paint()..color = const Color(0xffffe1dc));
    paintImage(
        canvas: canvas,
        rect: head,
        image: portrait,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high);
    canvas.restore();
    star(85, 97, 14);
    star(68, 119, 6);
    star(278, 192, 17);
    star(298, 171, 6);
    star(283, 76, 5);
    star(69, 226, 6);
    box(const Rect.fromLTWH(132, 289, 96, 9), 5, 0xffffdb85);
    text(role.displayName, 180, 276, 320, 34, FontWeight.w700);
    final tags = role.personalityTags
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .take(3)
        .toList();
    if (tags.isNotEmpty) {
      final width = tags.length == 3 ? 94.0 : 118.0;
      for (var i = 0; i < tags.length; i++) {
        final x = 180 + (i - (tags.length - 1) / 2) * (width + 10);
        box(Rect.fromCenter(center: Offset(x, 329), width: width, height: 32),
            16, 0xbbffffff);
        text(tags[i], x, 329, width - 12, 14, FontWeight.w500);
      }
    }
    text('“ 今天的小事，也想听你说说。 ”', 180, tags.isEmpty ? 356 : 377, 326, 18,
        FontWeight.w600);
    box(const Rect.fromLTWH(18, 409, 324, 114), 20, 0xfafffdf8);
    text('和${role.displayName}聊聊天', 35, 452, 183, 20, FontWeight.w700,
        left: true);
    text('长按识别二维码 · 免登录', 35, 482, 183, 13, FontWeight.w500,
        left: true, color: 0xff516685);
    // Integer pixels and a white four-module quiet zone survive image compression.
    canvas.scale(1 / 3);
    final n = qr.moduleCount;
    final step = 318 ~/ (n + 8);
    final x0 = (282 * 3 - n * step / 2).roundToDouble();
    final y0 = (466 * 3 - n * step / 2).roundToDouble();
    box(const Rect.fromLTWH(687, 1239, 318, 318), 18, 0xffffffff);
    final dark = Paint()
      ..color = const Color(0xff0b192f)
      ..isAntiAlias = false;
    for (var row = 0; row < n; row++) {
      for (var col = 0; col < n; col++) {
        if (qr.isDark(row, col)) {
          canvas.drawRect(
              Rect.fromLTWH(x0 + col * step, y0 + row * step, step.toDouble(),
                  step.toDouble()),
              dark);
        }
      }
    }
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(1080, 1620);
      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        return Uint8List.sublistView(bytes!);
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  } finally {
    for (final info in loaded) {
      info.dispose();
    }
  }
}
