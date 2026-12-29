import 'package:flutter/material.dart';
import 'package:starry/core/theme/today_theme.dart';

Widget sketchIcon(String name, double size, {bool plain = false}) {
  final image = Image.asset('assets/ink/sketch-$name.webp',
      width: size,
      height: size,
      fit: BoxFit.contain,
      excludeFromSemantics: true);
  if (!plain && name != 'add' && name != 'search' && name != 'pencil') {
    return image;
  }
  return Transform.translate(
      offset: name == 'add' ? Offset(size * .065, -size * .11) : Offset.zero,
      child: ClipPath(clipper: _PlainIconClip(name), child: image));
}

// Keep the ink outline while hiding the accent in the top-right corner.
// Coordinates include BoxFit.contain's padding in the square icon slot.
class _PlainIconClip extends CustomClipper<Path> {
  const _PlainIconClip(this.name);
  final String name;

  @override
  Path getClip(Size size) {
    final s = size.width;
    final path = Path()..moveTo(0, 0);
    switch (name) {
      case 'add':
        path
          ..lineTo(.59 * s, 0)
          ..lineTo(.59 * s, .42 * s)
          ..lineTo(s, .46 * s);
      case 'search':
        path
          ..lineTo(.61 * s, 0)
          ..lineTo(.65 * s, .18 * s)
          ..lineTo(s, .38 * s);
      case 'pencil':
        path
          ..lineTo(.69 * s, 0)
          ..lineTo(.72 * s, .16 * s)
          ..lineTo(s, .34 * s);
      case 'play':
        path
          ..lineTo(.62 * s, 0)
          ..lineTo(.62 * s, .27 * s)
          ..lineTo(.79 * s, .27 * s)
          ..lineTo(s, .42 * s);
      default:
        path.lineTo(s, 0);
    }
    return path
      ..lineTo(s, s)
      ..lineTo(0, s)
      ..close();
  }

  @override
  bool shouldReclip(_PlainIconClip oldClipper) => name != oldClipper.name;
}

/// A painted label can be used inside a larger tap target (e.g. a game card).
class SketchLabel extends StatelessWidget {
  const SketchLabel(this.label,
      {this.art,
      this.onTap,
      this.onLongPress,
      this.compact = false,
      this.tint = const Color(0xffe5edff),
      this.muted = false,
      super.key});
  final String label;
  final String? art;
  final bool compact, muted;
  final Color tint;
  final VoidCallback? onTap, onLongPress;
  @override
  Widget build(BuildContext context) {
    final content = Padding(
        padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 14, vertical: compact ? 6 : 8),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (art != null) ...[
            sketchIcon(art!, compact ? 19 : 24),
            SizedBox(width: compact ? 4 : 6)
          ],
          Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: compact ? 13 : 15,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                      color: muted
                          ? const Color(0xff647086)
                          : const Color(0xff172e55)))),
        ]));
    return CustomPaint(
      painter: _Wash(muted ? const Color(0xffeeeef4) : tint),
      child: onTap == null
          ? content
          : ClipPath(
              clipper: const _WashClip(),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                    onTap: onTap, onLongPress: onLongPress, child: content),
              ),
            ),
    );
  }
}

class _WashClip extends CustomClipper<Path> {
  const _WashClip();
  @override
  Path getClip(Size size) {
    final w = size.width, h = size.height, r = h * .41;
    final shape = Path()
      ..moveTo(r, 1.3)
      ..quadraticBezierTo(w * .5, -.4, w - r, 1)
      ..cubicTo(w + 3, 0, w + 3, h - 1, w - r, h - 1.2)
      ..quadraticBezierTo(w * .45, h + .3, r, h - 1)
      ..cubicTo(-3, h - 1, -2, 1, r, 1.3)
      ..close();
    return shape;
  }

  @override
  bool shouldReclip(_WashClip oldClipper) => false;
}

class _Wash extends CustomPainter {
  const _Wash(this.tint);
  final Color tint;
  @override
  void paint(Canvas canvas, Size size) {
    final shape = const _WashClip().getClip(size);
    canvas.drawPath(shape.shift(const Offset(0, 1.7)),
        Paint()..color = const Color(0x20213b69));
    canvas.drawPath(
        shape,
        Paint()
          ..shader = LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color.lerp(tint, Colors.white, .72)!, tint])
              .createShader(Offset.zero & size));
    canvas.drawPath(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.15
          ..color = const Color(0xc02a4068));
  }

  @override
  bool shouldRepaint(_Wash oldDelegate) => oldDelegate.tint != tint;
}

class SketchSection extends StatelessWidget {
  const SketchSection(this.title, this.art,
      {this.action, this.onTap, super.key});
  final String title, art;
  final String? action;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Semantics(
        header: true,
        child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Row(children: [
              sketchIcon(art, 27, plain: art == 'play'),
              const SizedBox(width: 7),
              Expanded(
                  child: Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: c.mainInk,
                          fontWeight: FontWeight.w600,
                          fontSize: 17))),
              if (action != null) ...[
                Text(action!, style: TextStyle(fontSize: 14, color: c.subInk)),
                TodayIcon(TodaySymbol.chevronRight, size: 17, color: c.mainInk)
              ]
            ])));
  }
}

class StitchBorder extends BoxBorder {
  const StitchBorder(this.color);
  final Color color;
  @override
  BorderSide get top => BorderSide.none;
  @override
  BorderSide get bottom => BorderSide(color: color);
  @override
  EdgeInsets get dimensions => EdgeInsets.zero;
  @override
  bool get isUniform => false;
  @override
  ShapeBorder scale(double t) => this;
  @override
  void paint(Canvas canvas, Rect rect,
      {TextDirection? textDirection,
      BoxShape shape = BoxShape.rectangle,
      BorderRadius? borderRadius}) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    for (double x = rect.left + 2; x < rect.right - 5; x += 8) {
      canvas.drawLine(
          Offset(x, rect.bottom), Offset(x + 3.5, rect.bottom), paint);
    }
  }
}
