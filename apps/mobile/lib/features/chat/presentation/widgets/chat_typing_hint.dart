import 'dart:math' as math;
import 'package:bingo/core/appearance/chat_appearance.dart';
import 'package:flutter/material.dart';
import 'package:bingo/shared/widgets/assistant_avatar.dart';
import 'package:bingo/shared/widgets/avatar_frame.dart';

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
    final size =
        !group && AppearanceScope.of(context).bubble == 'mint' ? 32.0 : 36.0;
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
                        crossAxisAlignment: group
                            ? CrossAxisAlignment.start
                            : CrossAxisAlignment.end,
                        children: [
                          ChatPortrait(
                              size: size,
                              onTap: onAvatarTap,
                              onLongPress: onAvatarLongPress,
                              child: AssistantAvatar(role: role, size: size)),
                          SizedBox(width: size == 32 ? 8 : 6),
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
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: Color(0xff88786e)))),
                                const DecoratedBox(
                                    decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.all(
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
      vsync: this, duration: const Duration(milliseconds: 1200));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _animation.stop();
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
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: _animation,
      builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final wave = math
                .pow(
                    (1 + math.cos((_animation.value - i * .23) * 2 * math.pi)) /
                        2,
                    2)
                .toDouble();
            return Container(
                key: ValueKey('typing-dot-$i'),
                width: 8,
                height: 8,
                margin: const EdgeInsets.symmetric(horizontal: 2.5),
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color.lerp(const Color(0xffe1e1e1),
                        const Color(0xff999999), wave)));
          })));
}
