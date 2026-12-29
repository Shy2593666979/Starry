import 'package:starry/core/theme/today_theme.dart';
import 'dart:math' as math;
import 'package:starry/core/appearance/chat_appearance.dart';
import 'package:flutter/material.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
import 'package:starry/shared/widgets/avatar_frame.dart';

class ChatTypingHint extends StatelessWidget {
  const ChatTypingHint(
      {required this.name,
      required this.role,
      this.group = false,
      this.onAvatarTap,
      this.onAvatarLongPress,
      super.key});
  final String name;
  final String? role;
  final VoidCallback? onAvatarTap, onAvatarLongPress;

  final bool group;
  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final size = AppearanceScope.messageAvatarSize(context);
    return Align(
        alignment: Alignment.centerLeft,
        child: Semantics(
            label: '$name正在输入',
            liveRegion: true,
            child: ExcludeSemantics(
                child: Padding(
                    key: const ValueKey('chat-typing-hint'),
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ChatPortrait(
                              size: size,
                              onTap: onAvatarTap,
                              onLongPress: onAvatarLongPress,
                              child: TodayCircleAvatar(role: role, size: size)),
                          SizedBox(
                              width: group ||
                                      AppearanceScope.skin(context).id == "mint"
                                  ? 8
                                  : 6),
                          Flexible(
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                if (group)
                                  Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Text(name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: c.textSecondary))),
                                DecoratedBox(
                                    decoration: BoxDecoration(
                                        color: c.bubbleAgent,
                                        borderRadius: const BorderRadius.all(
                                            Radius.circular(16))),
                                    child: Padding(
                                        padding: EdgeInsets.symmetric(
                                            horizontal: 15, vertical: 15),
                                        child: TypingDots()))
                              ]))
                        ])))));
  }
}

class TypingDots extends StatefulWidget {
  const TypingDots({super.key});
  @override
  State<TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<TypingDots>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1850));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _animation.reset();
    } else if (!_animation.isAnimating) {
      _animation.repeat();
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, _) => SizedBox(
          width: 47,
          height: 12,
          child: Stack(clipBehavior: Clip.none, children: [
            for (var i = 0; i < 3; i++) _star(i, still),
          ]),
        ),
      ),
    );
  }

  Widget _star(int i, bool still) {
    final phase = (_animation.value + (2 - i) * 400 / 1850) % 1;
    final glow = still
        ? 1.0
        : Curves.easeInOut.transform(
            (phase < .45 ? phase / .45 : (1 - phase) / .55).clamp(0.0, 1.0));
    final scale = const [.55, .99, .60][i] * (.66 + .39 * glow);
    return Positioned(
      left: 16.0 * i,
      top: const [2.0, -1.0, 0.0][i],
      child: Opacity(
        key: ValueKey('typing-star-$i'),
        opacity: .48 + .52 * glow,
        child: Transform.rotate(
          angle: (-9 + 14 * glow) * math.pi / 180,
          child: Transform.scale(
            scale: scale,
            child: CustomPaint(
              size: const Size(15, 12),
              painter: _TypingStarPainter(i == 1),
            ),
          ),
        ),
      ),
    );
  }
}

class _TypingStarPainter extends CustomPainter {
  const _TypingStarPainter(this.gold);
  final bool gold;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    final star = Path()
      ..moveTo(0, -11)
      ..quadraticBezierTo(1.7, -2, 10, 0)
      ..quadraticBezierTo(2, 2, 0, 11)
      ..quadraticBezierTo(-2, 2, -10, 0)
      ..quadraticBezierTo(-2, -2, 0, -11)
      ..close();
    canvas.drawPath(
        star,
        Paint()
          ..color = gold ? const Color(0xffffca53) : const Color(0xff90a8fc));
    canvas.drawPath(
        star,
        Paint()
          ..color = const Color(0xff182454)
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 1.2);
  }

  @override
  bool shouldRepaint(_TypingStarPainter oldDelegate) =>
      oldDelegate.gold != gold;
}
