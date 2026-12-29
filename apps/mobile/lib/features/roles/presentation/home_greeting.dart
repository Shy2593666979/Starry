import 'package:starry/shared/widgets/tab_headers.dart';
import 'package:flutter/material.dart';

class HomeGreeting extends StatelessWidget {
  const HomeGreeting({
    required this.nickname,
    this.onCreateRole,
    super.key,
  });

  final String? nickname;
  final VoidCallback? onCreateRole;

  static String timeGreeting(int hour) {
    return switch (hour) {
      < 6 => '夜深了',
      < 11 => '早上好',
      < 14 => '中午好',
      < 17 => '下午好',
      < 20 => '傍晚好',
      _ => '晚上好',
    };
  }

  @override
  Widget build(BuildContext context) {
    final name = nickname?.trim() ?? '';
    final hour = DateTime.now().toUtc().add(const Duration(hours: 8)).hour;
    final greeting = timeGreeting(hour);
    return GreetingHeader(
      text: name.isEmpty ? greeting : '$greeting，$name',
      accent: CustomPaint(
        size: const Size.square(24),
        painter: _SkySketch(night: hour < 6 || hour >= 18),
      ),
      subtitle: '今天想和谁聊聊？',
      action: '创建搭子',
      onCreate: onCreateRole,
    );
  }
}

class _SkySketch extends CustomPainter {
  const _SkySketch({required this.night});
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = const Color(0xff28365a)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round;
    final gold = Paint()..color = const Color(0xffffd373);
    if (night) {
      final moon = Path()
        ..moveTo(10, 3)
        ..cubicTo(-2, 6, 1, 23, 14, 21)
        ..quadraticBezierTo(20, 20, 22, 14)
        ..cubicTo(14, 17, 7, 11, 10, 3)
        ..close();
      canvas.drawPath(moon, gold);
      canvas.drawPath(moon, ink);
      canvas.drawPath(
          Path()
            ..moveTo(17, 2)
            ..lineTo(18, 5)
            ..lineTo(21, 6)
            ..lineTo(18, 7)
            ..lineTo(17, 10)
            ..lineTo(16, 7)
            ..lineTo(13, 6)
            ..lineTo(16, 5)
            ..close(),
          gold);
      return;
    }
    canvas.translate(12, 12);
    final ray = Paint()
      ..strokeWidth = 1.65
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xffef9321);
    for (var i = 0; i < 8; i++) {
      canvas.drawLine(
          const Offset(0, -8.8), Offset(.2, i.isEven ? -11.2 : -10.6), ray);
      canvas.rotate(.785398);
    }
    const face = Rect.fromLTWH(-6.8, -6.5, 13.7, 13.3);
    canvas.drawOval(face, gold);
    canvas.drawOval(face, ink);
    canvas.drawLine(const Offset(-2.5, -1), const Offset(-2.5, .1), ink);
    canvas.drawLine(const Offset(2.5, -1), const Offset(2.5, .1), ink);
    canvas.drawPath(
        Path()
          ..moveTo(-1.5, 2)
          ..quadraticBezierTo(0, 3.6, 1.5, 2),
        ink);
  }

  @override
  bool shouldRepaint(_SkySketch oldDelegate) => oldDelegate.night != night;
}
