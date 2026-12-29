import 'package:starry/shared/widgets/icon_feedback.dart';
import 'package:flutter/material.dart';
import 'package:starry/core/theme/today_theme.dart';

Widget inkArt(String id, double size) => Image.asset('assets/ink/$id.png',
    width: size, height: size, fit: BoxFit.contain, excludeFromSemantics: true);

class PaperBackdrop extends StatelessWidget {
  const PaperBackdrop({required this.child, super.key});
  const PaperBackdrop.tab({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => TodayBackdrop(child: child);
}

class InkNavigation extends StatelessWidget {
  const InkNavigation(
      {required this.selected,
      required this.controller,
      required this.onSelected,
      required this.unread,
      super.key});
  final ValueChanged<int> onSelected;
  final int unread, selected;
  final PageController controller;
  @override
  Widget build(BuildContext context) {
    const labels = ['首页', '聊天', '娱乐', '社区', '我的'];
    final c = TodayColors.of(context);
    return Stack(children: [
      // Match the full-page gradient and texture origin, covering scrolling
      // content completely by the time it reaches the icons.
      Positioned.fill(
        child: ClipRect(
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (bounds) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.white],
            ).createShader(Rect.fromLTWH(0, 0, bounds.width, 16)),
            child: OverflowBox(
              alignment: Alignment.bottomCenter,
              minHeight: MediaQuery.sizeOf(context).height,
              maxHeight: MediaQuery.sizeOf(context).height,
              child: const PaperBackdrop.tab(child: SizedBox.expand()),
            ),
          ),
        ),
      ),
      SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(6, 16, 6, 24),
          child: Stack(alignment: Alignment.topCenter, children: [
            Positioned.fill(
                child: IgnorePointer(
                    child: AnimatedBuilder(
                        animation: controller,
                        builder: (context, child) {
                          final page = controller.hasClients &&
                                  controller.position.hasContentDimensions
                              ? controller.page ?? selected.toDouble()
                              : selected.toDouble();
                          return FractionallySizedBox(
                              widthFactor: 1 / labels.length,
                              alignment: Alignment(
                                  2 * page / (labels.length - 1) - 1, 0),
                              child: child);
                        },
                        child: const Align(
                            key: ValueKey('tab-indicator'),
                            alignment: Alignment(0, -.54),
                            child: DecoratedBox(
                                decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                          color: Color(0x4dffcf69),
                                          blurRadius: 14,
                                          spreadRadius: 3)
                                    ]),
                                child: SizedBox.square(dimension: 31)))))),
            Row(children: [
              for (int i = 0; i < labels.length; i++)
                Expanded(
                    child: Semantics(
                        button: true,
                        selected: i == selected,
                        child: IconFeedback(
                                   size: const Size.square(48),
                            onTap: () => onSelected(i),
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Badge.count(
                                      count: unread,
                                      isLabelVisible: i == 1 && unread > 0,
                                      child: AnimatedScale(
                                          scale: i == selected ? 1 : .90,
                                          duration:
                                              const Duration(milliseconds: 170),
                                          curve: Curves.easeOut,
                                          child: inkArt('tab$i', 48))),
                                  const SizedBox(height: 3),
                                  Text(labels[i],
                                      maxLines: 1,
                                      style: TextStyle(
                                          fontSize: 14,
                                          height: 1.25,
                                          color: c.mainInk,
                                          fontWeight: i == selected
                                              ? FontWeight.w700
                                              : FontWeight.w400)),
                                ]))))
            ])
          ])),
    ]);
  }
}

class InkTitle extends StatelessWidget {
  const InkTitle(this.child, {super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: const _Marker(), child: child);
}

class _Marker extends CustomPainter {
  const _Marker();
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final p = Paint()
      ..strokeCap = StrokeCap.round
      ..color = const Color(0x55ffcb53)
      ..strokeWidth = 4;
    for (int i = 0; i < 4; i++) {
      canvas.drawLine(Offset(-9 + (i % 2) * 4, h - 4 + i * 1.7),
          Offset(w + 9 - (i % 3) * 3, h - 6 + i * 1.7), p);
    }
    final star = Path()
      ..moveTo(0, -6)
      ..quadraticBezierTo(1, -1, 5, 0)
      ..quadraticBezierTo(1, 1, 0, 6)
      ..quadraticBezierTo(-1, 1, -5, 0)
      ..quadraticBezierTo(-1, -1, 0, -6)
      ..close();
    canvas.translate(w + 9, 1);
    canvas.drawPath(star, p..color = const Color(0xffffdf64));
    canvas.drawPath(
        star,
        p
          ..style = PaintingStyle.stroke
          ..strokeWidth = .8
          ..color = const Color(0xffcb6909));
  }

  @override
  bool shouldRepaint(_Marker oldDelegate) => false;
}

class InkFilterLabel extends StatelessWidget {
  const InkFilterLabel(this.label, {required this.selected, super.key});
  final String label;
  final bool selected;
  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final text = Text(label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
            fontSize: 16,
            height: 1.3,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            color: selected ? c.mainInk : c.subInk));
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        child: Center(child: selected ? InkTitle(text) : text));
  }
}
