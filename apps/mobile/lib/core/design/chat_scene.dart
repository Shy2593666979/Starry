import 'package:starry/core/theme/app_theme.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';

/// Shared materials for the Today-Starry conversation scene.
abstract final class ChatScene {
  static const messageText = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.48,
    letterSpacing: 0,
  );
  static Color messageInk(TodayColors colors, bool isUser) =>
      isUser && !colors.isDark ? const Color(0xFF102A49) : colors.bubbleText;

  static const ink = StarryPalette.ink;
  static const muted = StarryPalette.muted;
  static const accent = StarryPalette.sage;
  static const leaf = StarryPalette.userBubble;
  static const ivory = StarryPalette.surface;
}

/// Default chat bubble matching `design/today-starry` (radius 19, borderless).
class SageBubble extends StatelessWidget {
  const SageBubble(
      {required this.isUser,
      required this.child,
      this.tailAtTop = false,
      this.padding = const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
      super.key});
  final bool isUser;
  final Widget child;
  final EdgeInsets padding;
  final bool tailAtTop;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final radius = BorderRadius.only(
      topLeft: Radius.circular(!isUser && tailAtTop ? 6 : 17),
      topRight: Radius.circular(isUser && tailAtTop ? 6 : 17),
      bottomLeft: const Radius.circular(17),
      bottomRight: const Radius.circular(17),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isUser ? c.bubbleUser : c.bubbleAgent,
        borderRadius: radius,
        boxShadow: c.isDark
            ? const []
            : isUser
                ? const [
                    BoxShadow(
                      color: Color(0x10255281),
                      blurRadius: 5,
                      offset: Offset(0, 2),
                    ),
                  ]
                : const [
                    BoxShadow(
                      color: Color(0x0A224B76),
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
      ),
      child: Padding(
        padding: padding,
        child: child,
      ),
    );
  }
}
