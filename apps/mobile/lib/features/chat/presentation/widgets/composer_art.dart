import 'dart:math' as math;

import 'package:flutter/material.dart';

enum ComposerDrawing { keyboard, photo, camera, phone, location, diary }

class ComposerArt extends StatelessWidget {
  const ComposerArt(this.drawing, this.size, {super.key});
  final ComposerDrawing drawing;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _Drawing(drawing),
        ),
      );
}

class _Drawing extends CustomPainter {
  const _Drawing(this.drawing);
  final ComposerDrawing drawing;

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 48);
    final ink = Paint()
      ..color = const Color(0xff111e46)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    void paintShape(Path p, int top, int bottom) {
      c.drawPath(
          p,
          Paint()
            ..shader = LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(top), Color(bottom)])
                .createShader(p.getBounds()));
      c.drawPath(p, ink);
    }

    void dot(double x, double y, double r, int color) =>
        c.drawCircle(Offset(x, y), r, Paint()..color = Color(color));
    Path circle(double x, double y, double r) =>
        Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
    switch (drawing) {
      case ComposerDrawing.diary:
        c.translate(1, 0);
        ink.strokeWidth = 2.2;
        paintShape(
            Path()
              ..addRRect(
                  RRect.fromLTRBR(9, 5, 41, 43, const Radius.circular(6))),
            0xfffffdf4,
            0xffffe6cc);
        paintShape(
            Path()
              ..moveTo(26, 5)
              ..lineTo(26, 18)
              ..lineTo(30, 15)
              ..lineTo(34, 18)
              ..lineTo(34, 5)
              ..close(),
            0xffffb7c5,
            0xffff849f);
        for (final y in [14.0, 24.0, 34.0]) {
          paintShape(
              Path()
                ..addRRect(RRect.fromLTRBR(
                    5, y - 2, 13, y + 2, const Radius.circular(2))),
              0xffe2eaff,
              0xff9bb9ff);
        }
        ink.color = const Color(0xff6575a1);
        c.drawLine(const Offset(19, 24), const Offset(34, 24), ink);
        c.drawLine(const Offset(19, 31), const Offset(30, 31), ink);
      case ComposerDrawing.keyboard:
        ink.strokeWidth = 2.4;
        paintShape(
            Path()
              ..addRRect(
                  RRect.fromLTRBR(2, 9, 46, 39, const Radius.circular(8))),
            0xfff1f7ff,
            0xff9eaffb);
        for (final y in [17.0, 24.0]) {
          for (int i = 0; i < 5; i++) {
            dot(10 + i * 7.0, y, 1.85, 0xff19254c);
          }
        }
        c.drawLine(const Offset(16, 32), const Offset(32, 32), ink);
      case ComposerDrawing.photo:
        // Match the camera's 42 x 32 frame and baseline.
        final frame = Path()
          ..addRRect(RRect.fromLTRBR(3, 8, 45, 40, const Radius.circular(7)));
        paintShape(frame, 0xfff2f8ff, 0xffb6dafc);
        c.save();
        c.clipPath(frame);
        paintShape(
            Path()
              ..moveTo(19, 40)
              ..lineTo(31, 27)
              ..quadraticBezierTo(33, 25, 35, 27)
              ..lineTo(48, 40)
              ..lineTo(48, 43)
              ..lineTo(19, 43)
              ..close(),
            0xffdfd9ff,
            0xffa2a4ed);
        paintShape(
            Path()
              ..moveTo(0, 37)
              ..lineTo(13, 23)
              ..quadraticBezierTo(15, 21, 17, 23)
              ..lineTo(36, 43)
              ..lineTo(0, 43)
              ..close(),
            0xffe1deff,
            0xffadb5ff);
        c.restore();
        c.drawPath(frame, ink);
        ink.color = const Color(0xff936422);
        ink.strokeWidth = 1.5;
        paintShape(circle(33, 18, 4.6), 0xffffe6a0, 0xffffc15a);
      case ComposerDrawing.camera:
        paintShape(
            Path()
              ..moveTo(10, 13)
              ..lineTo(15, 13)
              ..lineTo(18, 8)
              ..lineTo(30, 8)
              ..lineTo(33, 13)
              ..lineTo(38, 13)
              ..quadraticBezierTo(45, 13, 45, 20)
              ..lineTo(45, 33)
              ..quadraticBezierTo(45, 40, 38, 40)
              ..lineTo(10, 40)
              ..quadraticBezierTo(3, 40, 3, 33)
              ..lineTo(3, 20)
              ..quadraticBezierTo(3, 13, 10, 13)
              ..close(),
            0xffffefd4,
            0xffffae79);
        paintShape(circle(24, 26, 10), 0xffffffff, 0xffffe9d6);
        paintShape(circle(24, 26, 6.2), 0xffc0deff, 0xff7d8cd6);
        dot(22, 24, 1.9, 0xffffffff);
        dot(38, 19, 2, 0xff293159);
      case ComposerDrawing.phone:
        c.translate(0, -1);
        paintShape(
            Path()
              ..moveTo(6, 10)
              ..quadraticBezierTo(13, 3, 16, 9)
              ..lineTo(20, 17)
              ..quadraticBezierTo(21, 20, 15, 23)
              ..quadraticBezierTo(18, 30, 26, 33)
              ..quadraticBezierTo(29, 26, 33, 28)
              ..lineTo(41, 32)
              ..quadraticBezierTo(46, 35, 39, 42)
              ..cubicTo(30, 50, -5, 21, 6, 10)
              ..close(),
            0xffd7ffec,
            0xff62c9b1);
        ink.color = const Color(0xff448e94);
        ink.strokeWidth = 2.4;
        for (final r in [8.0, 15.0]) {
          c.drawArc(Rect.fromCircle(center: const Offset(27, 21), radius: r),
              -math.pi / 2, 1.45, false, ink);
        }
      case ComposerDrawing.location:
        c.drawOval(const Rect.fromLTWH(11, 39, 26, 5),
            Paint()..color = const Color(0x409a86bc));
        paintShape(
            Path()
              ..moveTo(24, 42)
              ..quadraticBezierTo(7, 29, 7, 20)
              ..cubicTo(7, -2, 41, -2, 41, 20)
              ..quadraticBezierTo(41, 29, 24, 42)
              ..close(),
            0xffffdadb,
            0xffff849f);
        paintShape(circle(24, 20, 6.7), 0xffffffff, 0xfffff1dc);
        c.drawArc(
            const Rect.fromLTWH(12, 8, 24, 24),
            3.45,
            .8,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.6
              ..strokeCap = StrokeCap.round
              ..color = const Color(0xccffffff));
    }
  }

  @override
  bool shouldRepaint(_Drawing oldDelegate) => drawing != oldDelegate.drawing;
}
