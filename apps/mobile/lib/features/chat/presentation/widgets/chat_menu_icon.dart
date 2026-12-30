import 'package:starry/core/design/ink_style.dart';
import 'package:starry/features/chat/presentation/widgets/composer_art.dart';
import 'package:starry/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

enum ChatMenuSymbol { photo, camera, call, point, focus, promise, sleep, diary }

class ChatMenuIcon extends StatelessWidget {
  const ChatMenuIcon({
    super.key,
    required this.symbol,
    this.size = 22,
    this.menuTile = false,
    this.handDrawn = false,
    this.color = StarryPalette.chatMenuInk,
  });

  final ChatMenuSymbol symbol;
  final double size;
  final bool menuTile, handDrawn;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (handDrawn) {
      switch (symbol) {
        case ChatMenuSymbol.photo:
          return ComposerArt(ComposerDrawing.photo, size);
        case ChatMenuSymbol.camera:
          return ComposerArt(ComposerDrawing.camera, size);
        case ChatMenuSymbol.call:
          return ComposerArt(ComposerDrawing.phone, size);
        case ChatMenuSymbol.point:
          return ComposerArt(ComposerDrawing.location, size);
        case ChatMenuSymbol.promise:
          return inkArt('mini-calendar', size * .86);
        case ChatMenuSymbol.diary:
          return ComposerArt(ComposerDrawing.diary, size);
        case ChatMenuSymbol.focus:
        case ChatMenuSymbol.sleep:
          break;
      }
    }
    return CustomPaint(
      size: Size.square(size),
      painter: menuTile
          ? _MenuTilePainter(symbol, color)
          : _ChatMenuIconPainter(symbol, color),
    );
  }
}

class _ChatMenuIconPainter extends CustomPainter {
  const _ChatMenuIconPainter(this.symbol, this.color);

  final ChatMenuSymbol symbol;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path();
    switch (symbol) {
      case ChatMenuSymbol.photo:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(3, 4, 18, 16), const Radius.circular(3)),
          stroke,
        );
        path
          ..moveTo(4, 17)
          ..lineTo(9, 12)
          ..lineTo(13, 16)
          ..lineTo(16, 13)
          ..lineTo(20, 17);
        canvas.drawCircle(const Offset(15, 9), 1, stroke);
      case ChatMenuSymbol.camera:
        path
          ..moveTo(3, 8)
          ..lineTo(7, 8)
          ..lineTo(9, 4)
          ..lineTo(15, 4)
          ..lineTo(17, 8)
          ..lineTo(21, 8)
          ..lineTo(21, 20)
          ..lineTo(3, 20)
          ..close();
        canvas.drawCircle(const Offset(12, 13), 4, stroke);
      case ChatMenuSymbol.call:
        path
          ..moveTo(6, 3)
          ..lineTo(10, 8)
          ..lineTo(8, 11)
          ..cubicTo(9, 14, 11, 16, 14, 17)
          ..lineTo(17, 15)
          ..lineTo(21, 18)
          ..cubicTo(21, 21, 19, 22, 17, 21)
          ..cubicTo(9, 19, 4, 14, 3, 7)
          ..cubicTo(3, 5, 4, 3, 6, 3)
          ..close();
      case ChatMenuSymbol.point:
        path
          ..moveTo(19, 10)
          ..cubicTo(19, 15, 12, 21, 12, 21)
          ..cubicTo(12, 21, 5, 15, 5, 10)
          ..arcToPoint(const Offset(19, 10),
              radius: const Radius.circular(7), largeArc: true)
          ..close();
        canvas.drawCircle(const Offset(12, 10), 2, stroke);
      case ChatMenuSymbol.focus:
        canvas.drawCircle(const Offset(12, 12), 9, stroke);
        path
          ..moveTo(12, 7)
          ..lineTo(12, 12)
          ..lineTo(15, 14);
      case ChatMenuSymbol.promise:
        path
          ..moveTo(12, 20)
          ..lineTo(3.6, 12)
          ..arcToPoint(const Offset(12, 5.4),
              radius: const Radius.circular(5.3))
          ..arcToPoint(const Offset(20.4, 12),
              radius: const Radius.circular(5.3))
          ..close();
      case ChatMenuSymbol.sleep:
        path
          ..moveTo(20, 15)
          ..arcToPoint(const Offset(9, 3), radius: const Radius.circular(9))
          ..arcToPoint(const Offset(20, 15),
              radius: const Radius.circular(9),
              largeArc: true,
              clockwise: false)
          ..close();
      case ChatMenuSymbol.diary:
        path
          ..moveTo(6, 3)
          ..lineTo(17, 3)
          ..arcToPoint(const Offset(19, 5), radius: const Radius.circular(2))
          ..lineTo(19, 21)
          ..lineTo(6, 21)
          ..arcToPoint(const Offset(3, 18), radius: const Radius.circular(3))
          ..lineTo(3, 6)
          ..arcToPoint(const Offset(6, 3), radius: const Radius.circular(3))
          ..close()
          ..moveTo(6, 3)
          ..lineTo(6, 21)
          ..moveTo(10, 8)
          ..lineTo(15, 8)
          ..moveTo(10, 12)
          ..lineTo(15, 12)
          ..moveTo(10, 16)
          ..lineTo(13, 16);
    }
    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(_ChatMenuIconPainter oldDelegate) =>
      symbol != oldDelegate.symbol || color != oldDelegate.color;
}

// Menu tiles have more room than inline activity icons.
class _MenuTilePainter extends CustomPainter {
  const _MenuTilePainter(this.symbol, this.color);
  final ChatMenuSymbol symbol;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 28, size.height / 28);
    final ink = Paint()..color = color;
    final wash = Paint()..color = color.withValues(alpha: color.a * .14);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void shape(Path path) {
      canvas.drawPath(path, wash);
      canvas.drawPath(path, line);
    }

    Path box(double x, double y, double w, double h, double r) => Path()
      ..addRRect(RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, w, h), Radius.circular(r)));
    void stroke(double x, double y, double u, double v) =>
        canvas.drawLine(Offset(x, y), Offset(u, v), line);
    switch (symbol) {
      case ChatMenuSymbol.photo:
        final frame = box(3, 4, 22, 20, 5);
        canvas.drawPath(frame, line);
        final hills = Path()
          ..moveTo(3.5, 20)
          ..lineTo(9, 14.5)
          ..quadraticBezierTo(10.7, 12.8, 12.4, 14.5)
          ..lineTo(16, 18)
          ..lineTo(18.5, 15.5)
          ..quadraticBezierTo(20, 14, 21.5, 15.5)
          ..lineTo(25, 19);
        canvas.drawPath(hills, line);
        canvas.drawPath(
            hills
              ..lineTo(23, 23)
              ..lineTo(5, 23)
              ..close(),
            wash);
        canvas.drawCircle(const Offset(17.5, 10), 2, ink);
      case ChatMenuSymbol.camera:
        shape(Path()
          ..moveTo(7, 7)
          ..quadraticBezierTo(8, 7, 9, 5)
          ..quadraticBezierTo(9.5, 3.8, 11.5, 3.8)
          ..lineTo(16.5, 3.8)
          ..quadraticBezierTo(18.5, 3.8, 19, 5)
          ..quadraticBezierTo(20, 7, 21, 7)
          ..quadraticBezierTo(25.5, 7, 25.5, 11.5)
          ..lineTo(25.5, 19)
          ..quadraticBezierTo(25.5, 23.5, 21, 23.5)
          ..lineTo(7, 23.5)
          ..quadraticBezierTo(2.5, 23.5, 2.5, 19)
          ..lineTo(2.5, 11.5)
          ..quadraticBezierTo(2.5, 7, 7, 7)
          ..close());
        canvas.drawCircle(const Offset(14, 14.8), 4.6, line);
        canvas.drawCircle(const Offset(21.4, 10.6), 1.1, ink);
      case ChatMenuSymbol.call:
        shape(Path()
          ..moveTo(4.5, 5)
          ..quadraticBezierTo(8, 1.5, 9.6, 5)
          ..lineTo(11.6, 9)
          ..quadraticBezierTo(12.2, 10.5, 10.5, 11.8)
          ..lineTo(9.4, 12.8)
          ..quadraticBezierTo(11.4, 16.7, 15.4, 18.6)
          ..lineTo(16.7, 17)
          ..quadraticBezierTo(17.8, 15.6, 19.6, 16.5)
          ..lineTo(23.2, 18.4)
          ..quadraticBezierTo(26.5, 20, 23, 23.5)
          ..cubicTo(17.6, 29, -1, 10.6, 4.5, 5)
          ..close());
        canvas.drawPath(
            Path()
              ..moveTo(16, 4)
              ..quadraticBezierTo(23, 5, 24, 12)
              ..moveTo(16, 8.5)
              ..quadraticBezierTo(19, 9, 19.5, 12),
            line);
      case ChatMenuSymbol.point:
        shape(Path()
          ..moveTo(14, 22)
          ..cubicTo(11, 20, 5.6, 15, 5.6, 10.8)
          ..arcToPoint(const Offset(22.4, 10.8),
              radius: const Radius.circular(8.4))
          ..cubicTo(22.4, 15, 17, 20, 14, 22)
          ..close());
        canvas.drawCircle(const Offset(14, 10.8), 3, line);
        stroke(10, 25, 18, 25);
      case ChatMenuSymbol.focus:
        canvas.drawCircle(const Offset(14, 15.5), 9.6, line);
        stroke(11.5, 2.5, 16.5, 2.5);
        stroke(14, 2.5, 14, 5.5);
        stroke(21, 8.5, 23, 6.5);
        canvas.drawPath(
            Path()
              ..moveTo(14, 15.5)
              ..lineTo(14, 8.7)
              ..arcToPoint(const Offset(19.9, 18.9),
                  radius: const Radius.circular(6.8))
              ..close(),
            wash);
        stroke(14, 15.5, 17.5, 11);
        canvas.drawCircle(const Offset(14, 15.5), 1.5, ink);
      case ChatMenuSymbol.promise:
        canvas.drawPath(box(3.5, 5.5, 21, 19.5, 4.5), line);
        canvas.drawPath(box(4, 6, 20, 5, 2), wash);
        stroke(9, 2.7, 9, 8);
        stroke(19, 2.7, 19, 8);
        stroke(4, 11, 24, 11);
        canvas.drawPath(
            Path()
              ..moveTo(14, 22)
              ..cubicTo(12.5, 20.8, 9.3, 18.8, 9.3, 16.6)
              ..cubicTo(9.3, 14, 12.4, 13, 14, 15.4)
              ..cubicTo(15.6, 13, 18.7, 14, 18.7, 16.6)
              ..cubicTo(18.7, 18.8, 15.5, 20.8, 14, 22)
              ..close(),
            ink);
      case ChatMenuSymbol.sleep:
        shape(Path()
          ..moveTo(12, 3.5)
          ..cubicTo(9, 12, 16, 19, 24.5, 16)
          ..arcToPoint(const Offset(12, 3.5),
              radius: const Radius.circular(10.8), largeArc: true)
          ..close());
        canvas.drawPath(
            Path()
              ..moveTo(20, 2)
              ..quadraticBezierTo(20.8, 6.4, 25, 7)
              ..quadraticBezierTo(20.8, 7.6, 20, 12)
              ..quadraticBezierTo(19.2, 7.6, 15, 7)
              ..quadraticBezierTo(19.2, 6.4, 20, 2)
              ..close(),
            ink);
      case ChatMenuSymbol.diary:
        canvas.drawPath(box(5, 3, 18.5, 22, 4), line);
        canvas.drawPath(box(6, 4, 4.5, 20, 2), wash);
        for (final y in [8.0, 14.0, 20.0]) {
          stroke(3, y, 7, y);
        }
        stroke(11.5, 10, 19, 10);
        stroke(11.5, 15, 16.5, 15);
    }
  }

  @override
  bool shouldRepaint(_MenuTilePainter oldDelegate) =>
      oldDelegate.symbol != symbol || oldDelegate.color != color;
}
