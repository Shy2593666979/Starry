import 'dart:math' as math;
import 'package:flutter/material.dart';

enum Scene { sunrise, coffee, hike, room, truth, wolf, poker }

/// Small landscape sketches and right-aligned artwork for the game cards.
/// The card itself owns the title, action, accessibility and touch target.
class SceneArt extends StatelessWidget {
  const SceneArt(this.scene, {this.width, this.height, super.key});
  final Scene scene;
  final double? width, height;
  @override
  Widget build(BuildContext context) => SizedBox(
      width: width,
      height: height,
      child:
          RepaintBoundary(child: CustomPaint(painter: _ScenePainter(scene))));
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.scene);
  final Scene scene;
  @override
  bool shouldRepaint(_ScenePainter old) => scene != old.scene;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final art = _Illustration(canvas);
    switch (scene) {
      case Scene.truth:
      case Scene.wolf:
      case Scene.poker:
        final palette = switch (scene) {
          Scene.truth => [0xffffdfe8, 0xffffb5c7],
          Scene.wolf => [0xff363b88, 0xffa484d7],
          _ => [0xffffeccc, 0xffffc16c],
        };
        art.wash(Offset.zero & size, palette);
        final scale = math.min(size.width / 352, size.height / 148);
        canvas.translate(
            size.width - 178 * scale, (size.height - 148 * scale) / 2);
        canvas.scale(scale);
        if (scene == Scene.truth) {
          art.truth();
        } else if (scene == Scene.wolf) {
          art.wolf();
        } else {
          art.poker();
        }
      default:
        final scale = math.max(size.width / 180, size.height / 120);
        canvas.translate(
            (size.width - 180 * scale) / 2, (size.height - 120 * scale) / 2);
        canvas.scale(scale);
        switch (scene) {
          case Scene.sunrise:
            art.landscape(false);
          case Scene.hike:
            art.landscape(true);
          case Scene.room:
            art.room();
          case Scene.coffee:
            art.coffee();
          default:
            break;
        }
    }
    canvas.restore();
  }
}

class _Illustration {
  _Illustration(this.c);
  final Canvas c;
  Paint ink(int color) => Paint()..color = Color(color);
  Paint gradient(Rect bounds, List<int> colors) => Paint()
    ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors.map(Color.new).toList())
        .createShader(bounds);
  void wash(Rect bounds, List<int> colors) =>
      c.drawRect(bounds, gradient(bounds, colors));
  void dot(double x, double y, double r, int color) =>
      c.drawCircle(Offset(x, y), r, ink(color));
  void oval(double x, double y, double w, double h, int color) => c.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: w, height: h), ink(color));
  void block(double x, double y, double w, double h, double r, int color) =>
      c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
          ink(color));
  void line(
          double x, double y, double xx, double yy, double width, int color) =>
      c.drawLine(
          Offset(x, y),
          Offset(xx, yy),
          ink(color)
            ..strokeCap = StrokeCap.round
            ..strokeWidth = width);
  void stroke(Path path, double width, int color) => c.drawPath(
      path,
      ink(color)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round);
  void sparkle(double x, double y, double r, int color) {
    final p = Path()..moveTo(x, y - r);
    for (final (dx, dy) in [(r, 0.0), (0.0, r), (-r, 0.0), (0.0, -r)]) {
      p.quadraticBezierTo(x, y, x + dx, y + dy);
    }
    c.drawPath(p, ink(color));
  }

  void pine(double x, double y, double h, int color) {
    final p = Path()..moveTo(x, y - h);
    for (final s in [1, -1]) {
      p.moveTo(x, y - h);
      for (var i = 0; i < 3; i++) {
        p.lineTo(x + s * h * (.16 + i * .05), y - h * (.62 - i * .28));
        p.lineTo(x + s * h * (.065 + i * .04), y - h * (.64 - i * .28));
      }
      p.lineTo(x, y);
      p.close();
    }
    c.drawPath(p, ink(color));
  }

  void landscape(bool trail) {
    const frame = Rect.fromLTWH(0, 0, 180, 120);
    c.drawRect(
        frame,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: trail
                ? const [
                    Color(0xff7cbad9),
                    Color(0xffffefc6),
                    Color(0xff88bb93)
                  ]
                : const [
                    Color(0xff8096ce),
                    Color(0xfff8b8ab),
                    Color(0xffffdc93),
                    Color(0xff8d9ab5)
                  ],
          ).createShader(frame));
    final x = trail ? 128.0 : 107.0;
    c.drawCircle(
        Offset(x, 48),
        40,
        Paint()
          ..shader = RadialGradient(colors: const [
            Color(0xeaffedab),
            Color(0x00ffde84)
          ]).createShader(Rect.fromCircle(center: Offset(x, 48), radius: 40)));
    dot(x, 48, 13, 0xfffff6cf);
    for (final (a, b) in [(34.0, 26.0), (151.0, 40.0), (79.0, 52.0)]) {
      oval(a, b, 47, 4, 0x78fff0db);
      oval(a + 3, b - 2, 18, 6, 0x74fff2de);
    }
    for (var i = 0; i < 3; i++) {
      final p = Path()..moveTo(0, 120);
      for (var j = 0; j < 14; j++) {
        p.lineTo(
            j * 15.0,
            59 +
                i * 14 +
                math.sin(j * 1.6 + i) * 6 +
                math.cos(j * .85 + i) * 9);
      }
      p.lineTo(180, 120);
      p.close();
      c.drawPath(
          p,
          ink((trail
              ? [0xff7da7aa, 0xff497e78, 0xff78a268]
              : [0xffba92a2, 0xff817a9e, 0xff4a597b])[i]));
    }
    if (trail) {
      c.drawPath(
          Path()
            ..moveTo(81, 120)
            ..cubicTo(124, 101, 79, 102, 117, 82)
            ..cubicTo(99, 97, 131, 108, 113, 120)
            ..close(),
          ink(0xffe6c691));
      for (final (a, b, shirt) in [
        (71.0, 72.0, 0xffe89a59),
        (99.0, 69.0, 0xff51779b)
      ]) {
        line(a - 3, b + 18, a - 6, b + 39, 4, 0xff243f49);
        line(a + 3, b + 18, a + 5, b + 37, 4, 0xff293e45);
        dot(a, b - 4, 6, 0xff433738);
        block(a - 10, b + 2, 20, 21, 6, shirt);
        block(a - 7, b + 3, 14, 19, 4, 0xff25434c);
        block(a - 5, b + 12, 10, 7, 2, 0xff567975);
        line(a - 3, b + 7, a + 3, b + 7, 1.5, 0xffdfc294);
      }
    } else {
      c.drawPath(
          Path()
            ..moveTo(0, 85)
            ..quadraticBezierTo(68, 77, 180, 86)
            ..lineTo(180, 120)
            ..lineTo(0, 120)
            ..close(),
          gradient(frame, [0xff7890bc, 0xfff8c7ae]));
      for (var i = 0; i < 8; i++) {
        final k = math.sin(i * 14) * 7;
        line(97 + k, 86 + i * 3, 114 - k, 86 + i * 3, 1.6, 0xbaffefb8);
      }
      for (final a in [49.0, 65.0, 76.0]) {
        stroke(
            Path()
              ..moveTo(a - 4, a * .38 + 8)
              ..relativeQuadraticBezierTo(3, -1, 5, 2)
              ..relativeQuadraticBezierTo(1, -3, 5, -4),
            1.6,
            0xff5b536e);
      }
    }
    for (var i = 0; i < 12; i++) {
      final edge = i < 6 ? i * 8.0 : 180 - (i - 6) * 8.0;
      pine(edge, 127, 31 + math.sin(i * 64) * 12 + (i % 6 == 0 ? 20 : 0),
          trail ? 0xff28584b : 0xff324767);
    }
  }

  void coffee() {
    wash(const Rect.fromLTWH(0, 0, 180, 120),
        [0xff65423d, 0xffba7f52, 0xffedc898]);
    for (var i = 0; i < 6; i++) {
      line(0, 23 + i * 23, 180, i * 23 - 5, 1, 0x40614032);
    }
    for (var i = 0; i < 5; i++) {
      dot(18 + i * 35, 16 + math.sin(i * 3) * 8, 5 + i % 3 * 3, 0x59ffe7a6);
    }
    oval(92, 97, 137, 36, 0x56532e2b);
    oval(87, 91, 132, 39, 0xffdbbda2);
    oval(87, 87, 132, 38, 0xfffff1db);
    oval(124, 63, 44, 36, 0xfffff0dc);
    oval(125, 63, 28, 21, 0xffac764f);
    c.drawPath(
        Path()
          ..moveTo(42, 45)
          ..quadraticBezierTo(43, 98, 84, 95)
          ..quadraticBezierTo(127, 98, 127, 45)
          ..close(),
        gradient(const Rect.fromLTWH(44, 62, 81, 16),
            [0xffdab391, 0xfffff9ee, 0xffecccb0]));
    oval(84, 45, 86, 35, 0xfffff8e8);
    oval(84, 45, 77, 28, 0xffa35e34);
    oval(83, 46, 71, 24, 0xffcb8748);
    for (var i = 0; i < 4; i++) {
      oval(72 + i * 2, 41 + i * 3, 18 - i * 3, 5, 0xffffebc9);
      oval(94 - i * 2, 41 + i * 3, 18 - i * 3, 5, 0xffffebc9);
    }
    line(83, 39, 83, 56, 2, 0xffffefd1);
    for (final x in [68.0, 86.0, 100.0]) {
      stroke(
          Path()
            ..moveTo(x, 27)
            ..relativeCubicTo(11, -9, -9, -10, 2, -22),
          2,
          0x86fff9e2);
    }
    for (final (x, y) in [(128.0, 108.0), (141.0, 100.0), (40.0, 104.0)]) {
      oval(x, y, 14, 9, 0xff623529);
      line(x - 4, y + 1, x + 4, y - 1, 1, 0xffc49061);
    }
  }

  void room() {
    wash(const Rect.fromLTWH(0, 0, 180, 120), [0xffd39871, 0xffffe8c8]);
    block(73, -6, 66, 80, 2, 0xfff8d9bd);
    block(78, 0, 56, 69, 1, 0xfffff2cc);
    line(106, 0, 106, 67, 3, 0xffdeb28d);
    line(78, 35, 135, 35, 3, 0xffdeb28d);
    block(0, 88, 180, 38, 0, 0xffc58a5e);
    oval(91, 108, 118, 20, 0xfff6d5ac);
    for (var i = 0; i < 6; i++) {
      final x = 41 + math.sin(i * 2) * 13, y = 40 + i * 5.0;
      line(43, 82, x, y, 2, 0xff415f45);
      oval(x, y, 13, 16, i.isEven ? 0xff537b54 : 0xff83a469);
    }
    block(31, 74, 23, 26, 5, 0xfffcdfb0);
    block(60, 55, 82, 42, 11, 0xffaf5d3e);
    block(62, 54, 39, 31, 7, 0xffe79b64);
    block(103, 54, 37, 31, 7, 0xffd88b59);
    block(72, 62, 19, 19, 5, 0xffffdfb6);
    block(59, 84, 85, 14, 6, 0xffbd6544);
    block(62, 79, 79, 12, 6, 0xffffbb7b);
    for (final x in [54.0, 136.0]) {
      block(x, 69, 12, 30, 6, 0xffec995e);
      block(x + 4, 98, 4, 7, 1, 0xff633d34);
    }
    oval(84, 93, 49, 10, 0xff764931);
    line(68, 96, 64, 114, 3, 0xff714431);
    line(100, 96, 104, 114, 3, 0xff714431);
    block(80, 83, 10, 9, 3, 0xfff9ead5);
  }

  void heart(double x, double y, double r, int color) {
    c.save();
    c.translate(x, y);
    c.scale(r);
    c.drawPath(
        Path()
          ..moveTo(0, .92)
          ..cubicTo(-.21, .72, -1, .22, -1, -.28)
          ..cubicTo(-1, -.9, -.32, -1, 0, -.54)
          ..cubicTo(.32, -1, 1, -.9, 1, -.28)
          ..cubicTo(1, .22, .21, .72, 0, .92),
        ink(color));
    c.restore();
  }

  void card(double x, double y, double angle, String face,
      {bool pink = false}) {
    c.save();
    c.translate(x, y);
    c.rotate(angle);
    final w = pink ? 70.0 : 55.0, h = pink ? 98.0 : 83.0;
    final rect = Rect.fromCenter(center: Offset.zero, width: w, height: h);
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(8));
    c.drawRRect(
        rr.shift(const Offset(1, 7)),
        ink(0x525e192d)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    c.drawRRect(
        rr, gradient(rect, [0xfffffefa, pink ? 0xffffc4c9 : 0xffffdfc1]));
    c.drawRRect(
        rr.deflate(1.5),
        ink(0xdfffffff)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
    final red = face == 'K' || pink;
    final color = red ? 0xffeb4f67 : 0xff332b38;
    if (face == 'heart') {
      heart(0, 0, 19, color);
      oval(-9, -9, 7, 3, 0x90ffffff);
    } else {
      // Draw the markings as paths so their geometry is independent of fonts.
      if (pink) {
        stroke(
            Path()
              ..moveTo(-13, -14)
              ..cubicTo(-11, -30, 14, -30, 14, -14)
              ..cubicTo(14, -4, 0, -5, 0, 7),
            8,
            color);
        dot(0, 21, 4.7, color);
      } else {
        c.save();
        c.translate(-14, -25);
        switch (face) {
          case 'A':
            stroke(
                Path()
                  ..moveTo(-6, 8)
                  ..lineTo(0, -8)
                  ..lineTo(6, 8),
                3.2,
                color);
            line(-4, 3, 4, 3, 2.6, color);
          case 'K':
            line(-5, -8, -5, 8, 3.2, color);
            line(-5, 2, 5, -8, 3.2, color);
            line(-1, -2, 6, 8, 3.2, color);
          case 'Q':
            c.drawOval(
                const Rect.fromLTWH(-6, -8, 12, 15),
                ink(color)
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 3.2);
            line(2, 4, 7, 9, 3, color);
        }
        c.restore();
      }
      if (!pink) {
        if (red) {
          heart(-14, -7, 7, color);
        } else {
          c.save();
          c.translate(-14, -7);
          c.rotate(math.pi);
          heart(0, 0, 7, color);
          c.restore();
          line(-14, -7, -14, 0, 2.7, color);
        }
      }
    }
    c.restore();
  }

  void truth() {
    for (final (x, y, r) in [
      (-23.0, 109.0, 17.0),
      (13.0, 64.0, 9.0),
      (157.0, 18.0, 8.0)
    ]) {
      heart(x, y, r, 0x69fffdfa);
    }
    card(108, 85, .32, 'heart', pink: true);
    card(69, 70, -.23, '?', pink: true);
    sparkle(119, 21, 8, 0xfffff4eb);
    sparkle(24, 113, 7, 0xfffff8f2);
  }

  void wolf() {
    for (var i = 0; i < 36; i++) {
      final x = math.sin(i * 129.6) * 151 + 16,
          y = math.cos(i * 9.71) * 55 + 63;
      sparkle(x, y, i % 7 == 0 ? 4.5 : 1.6, 0xc6fff8dc);
    }
    const moon = Offset(85, 67);
    c.drawCircle(
        moon,
        61,
        ink(0x8bffe1c0)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11));
    c.drawCircle(
        moon,
        55,
        gradient(Rect.fromCircle(center: moon, radius: 55),
            [0xfffffce4, 0xffffd8ae]));
    for (final (x, y, r) in [
      (62.0, 39.0, 12.0),
      (46.0, 52.0, 5.0),
      (118.0, 80.0, 9.0),
      (92.0, 96.0, 6.0)
    ]) {
      dot(x, y, r, 0x21cc8a84);
    }
    for (var i = 0; i < 15; i++) {
      pine(i * 16 - 42, 156, 28 + math.sin(i * 3.5) * 19, 0xff615195);
    }
    c.drawPath(
        Path()
          ..moveTo(-25, 148)
          ..lineTo(52, 119)
          ..lineTo(61, 109)
          ..lineTo(105, 114)
          ..lineTo(154, 138)
          ..lineTo(178, 120)
          ..lineTo(178, 148)
          ..close(),
        ink(0xff39346a));
    for (final (x, h) in [
      (150.0, 54.0),
      (176.0, 85.0),
      (15.0, 43.0),
      (-2.0, 29.0)
    ]) {
      pine(x, 151, h, 0xff302e62);
    }
    // The lifted muzzle, ruff, haunch and tail form one continuous silhouette.
    final wolf = Path()
      ..moveTo(58, 44)
      ..lineTo(70, 49)
      ..lineTo(76, 49)
      ..lineTo(81, 41)
      ..lineTo(83, 54)
      ..quadraticBezierTo(91, 58, 94, 69)
      ..lineTo(99, 71)
      ..lineTo(96, 74)
      ..cubicTo(101, 84, 119, 82, 123, 100)
      ..quadraticBezierTo(128, 114, 145, 121)
      ..quadraticBezierTo(125, 124, 115, 109)
      ..lineTo(117, 116)
      ..lineTo(92, 114)
      ..quadraticBezierTo(89, 111, 99, 109)
      ..quadraticBezierTo(88, 98, 93, 91)
      ..lineTo(83, 87)
      ..lineTo(80, 108)
      ..lineTo(83, 111)
      ..lineTo(68, 110)
      ..quadraticBezierTo(69, 106, 74, 106)
      ..lineTo(74, 82)
      ..lineTo(69, 85)
      ..lineTo(70, 76)
      ..lineTo(66, 78)
      ..quadraticBezierTo(71, 64, 67, 58)
      ..lineTo(57, 48)
      ..close();
    c.drawPath(
        wolf,
        gradient(
            const Rect.fromLTWH(60, 48, 58, 69), [0xff29285b, 0xff514080]));
    dot(73, 54, 1.2, 0xffffcea4);
    stroke(
        Path()
          ..moveTo(84, 58)
          ..quadraticBezierTo(90, 63, 91, 70),
        1.3,
        0xaacdb3e7);
  }

  void poker() {
    oval(88, 128, 157, 14, 0x33b0702d);
    for (final (x, y) in [(12.0, 34.0), (14.0, 119.0), (158.0, 90.0)]) {
      oval(x, y + 4, 30, 15, 0xffdb8027);
      oval(x, y, 30, 15, 0xffffef86);
      oval(x, y, 23, 11, 0xffffb52d);
      sparkle(x + 9, y - 4, 5, 0xfffffeea);
    }
    card(57, 81, -.46, 'A');
    card(85, 65, -.11, 'K');
    card(115, 65, .26, 'Q');
    stroke(
        Path()
          ..moveTo(122, 76)
          ..quadraticBezierTo(126, 53, 148, 54),
        4,
        0xff52403a);
    block(115, 65, 18, 17, 4, 0xff453841);
    c.drawCircle(
        const Offset(116, 103),
        32,
        Paint()
          ..shader = const RadialGradient(
              center: Alignment(-.45, -.55),
              radius: .85,
              colors: [
                Color(0xff817383),
                Color(0xff382e3b),
                Color(0xff1f1926)
              ]).createShader(const Rect.fromLTWH(84, 71, 64, 64)));
    c.save();
    c.translate(116, 102);
    c.rotate(math.pi);
    heart(0, 0, 12, 0xffffd46c);
    c.restore();
    line(116, 104, 116, 114, 4, 0xffffd46c);
    sparkle(149, 53, 18, 0xffffad15);
    sparkle(149, 53, 10, 0xfffff9ae);
    sparkle(38, 22, 7, 0xffffffff);
  }
}
