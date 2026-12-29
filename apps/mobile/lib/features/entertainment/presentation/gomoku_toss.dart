import 'dart:math';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/entertainment/domain/gomoku.dart';
import 'package:flutter/material.dart';

class GomokuToss extends StatefulWidget {
  const GomokuToss(
      {required this.game,
      required this.player,
      required this.rival,
      required this.name,
      required this.onReady,
      super.key});
  final Gomoku game;
  final Widget player, rival;
  final String name;
  final VoidCallback onReady;
  @override
  State<GomokuToss> createState() => _TossState();
}

class _TossState extends State<GomokuToss> with SingleTickerProviderStateMixin {
  late final motion = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));
  Hand? mine, other;
  bool busy = false;
  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  Future<void> choose(Hand hand) async {
    if (busy) return;
    setState(() {
      busy = true;
      mine = other = null;
    });
    try {
      await motion.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted) return;
    setState(() {
      mine = hand;
      other = widget.game.reveal(hand);
    });
    await Future<void>.delayed(const Duration(milliseconds: 1150));
    if (!mounted) return;
    if (widget.game.ready) {
      widget.onReady();
    } else {
      setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final result = mine == null
        ? (busy ? '剪刀，石头，布！' : '猜拳决定先手')
        : mine == other
            ? '平局，再来一次'
            : widget.game.human == 1
                ? '你赢了，执黑先行'
                : '搭子赢了，执黑先行';
    Widget side(Widget avatar, String name, Hand? hand, bool right) => Expanded(
            child: Column(children: [
          avatar,
          const SizedBox(height: 6),
          Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: c.mainInk, fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 22),
          AnimatedBuilder(
              animation: motion,
              builder: (_, child) {
                final bounce = sin(motion.value * pi * 3).abs();
                return Transform.translate(
                    offset: Offset(0, -14 * bounce),
                    child: Transform.rotate(
                        angle: (right ? 1 : -1) * (.15 + .32 * bounce),
                        child: child));
              },
              child: Transform.flip(
                  flipX: right, child: _HandArt(hand ?? Hand.rock, 82))),
          const SizedBox(height: 8),
          Text(hand?.label ?? '待出拳',
              style: TextStyle(color: c.subInk, fontSize: 14))
        ]));
    return LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 20),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(result,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 23,
                                  color: c.mainInk)),
                          const SizedBox(height: 8),
                          Text('赢的一方执黑先行，平局重猜',
                              style: TextStyle(color: c.subInk, fontSize: 14)),
                          const SizedBox(height: 26),
                          TodayGlassCard(
                              padding: const EdgeInsets.symmetric(
                                  vertical: 26, horizontal: 8),
                              child: Row(children: [
                                side(widget.player, '我', mine, false),
                                Text('VS',
                                    style: TextStyle(
                                        fontStyle: FontStyle.italic,
                                        fontWeight: FontWeight.w800,
                                        color: c.tagFg,
                                        fontSize: 20)),
                                side(widget.rival, widget.name, other, true),
                              ])),
                          const SizedBox(height: 30),
                          Row(children: [
                            for (final hand in [
                              Hand.scissors,
                              Hand.rock,
                              Hand.paper
                            ])
                              Expanded(
                                  child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4),
                                      child: Material(
                                          color: mine == hand
                                              ? c.tagBg
                                              : c.cardPrimary,
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              side: BorderSide(
                                                  color: mine == hand
                                                      ? c.tagFg
                                                      : c.cardBorder)),
                                          child: InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              onTap: busy
                                                  ? null
                                                  : () => choose(hand),
                                              child: Padding(
                                                  padding: const EdgeInsets
                                                      .symmetric(vertical: 13),
                                                  child: Column(children: [
                                                    _HandArt(hand, 46),
                                                    const SizedBox(height: 6),
                                                    Text(hand.label,
                                                        style: TextStyle(
                                                            color: c.mainInk,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            fontSize: 16))
                                                  ]))))))
                          ])
                        ])))));
  }
}

class _HandArt extends StatelessWidget {
  const _HandArt(this.hand, this.size);
  final Hand hand;
  final double size;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _HandPainter(hand));
}

class _HandPainter extends CustomPainter {
  _HandPainter(this.hand);
  final Hand hand;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    final ink = Paint()
      ..color = const Color(0xff283856)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.8;
    final skin = Paint()..color = const Color(0xffffdda6);
    void stroke(Path path) {
      canvas.drawPath(path, skin);
      canvas.drawPath(path, ink);
    }

    final open = hand == Hand.paper;
    final peace = hand == Hand.scissors;
    if (hand == Hand.rock) canvas.translate(0, -9);
    final palm = Path()
      ..moveTo(32, 82)
      ..cubicTo(25, 76, 17, 67, 11, 54)
      ..cubicTo(5, 41, 16, 36, 25, 49)
      ..lineTo(28, 52);
    if (open || peace) {
      palm
        ..lineTo(peace ? 14 : 21, 20)
        ..cubicTo(17, 9, 26, 8, 30, 17)
        ..lineTo(42, 42)
        ..lineTo(peace ? 53 : 40, 12)
        ..cubicTo(peace ? 58 : 41, 2, peace ? 70 : 54, 4, peace ? 67 : 55, 15)
        ..lineTo(56, 42);
    } else {
      palm.lineTo(56, 41);
    }
    if (open) {
      palm
        ..lineTo(60, 20)
        ..cubicTo(61, 10, 75, 12, 74, 23)
        ..lineTo(70, 47)
        ..lineTo(77, 32)
        ..cubicTo(82, 23, 92, 29, 89, 39)
        ..lineTo(80, 68);
    } else {
      palm
        ..lineTo(80, 48)
        ..lineTo(80, 68);
    }
    palm
      ..quadraticBezierTo(78, 78, 69, 83)
      ..quadraticBezierTo(49, 91, 32, 82)
      ..close();
    stroke(palm);
    if (!open) {
      for (int i = peace ? 2 : 0; i < 4; i++) {
        final y = [35.0, 32.0, 36.0, 42.0][i];
        stroke(Path()
          ..addRRect(RRect.fromRectAndRadius(
              Rect.fromLTWH(23 + i * 15, y, 15, i == 3 ? 21 : 26),
              const Radius.circular(8))));
      }
      stroke(Path()
        ..moveTo(16, 65)
        ..cubicTo(9, 53, 17, 47, 25, 48)
        ..lineTo(45, 52)
        ..cubicTo(57, 56, 51, 68, 40, 66)
        ..lineTo(31, 65));
    } else {
      canvas.drawPath(
          Path()
            ..moveTo(31, 58)
            ..quadraticBezierTo(43, 60, 45, 72),
          ink);
    }
    skin.color = const Color(0xffaccfff);
    stroke(Path()
      ..addRRect(RRect.fromRectAndRadius(
          const Rect.fromLTWH(28, 80, 46, 14), const Radius.circular(6))));
  }

  @override
  bool shouldRepaint(_HandPainter old) => old.hand != hand;
}
