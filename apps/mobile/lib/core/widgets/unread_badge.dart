import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';

class UnreadBadge extends StatelessWidget {
  const UnreadBadge({required this.count, this.color, super.key});
  final int count;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final bg = color ?? c.unreadRed;
    const fg = Colors.white;
    return Semantics(
        label: '$count条未读消息',
        child: Container(
            constraints: const BoxConstraints(minWidth: 27, minHeight: 19.5),
            padding: EdgeInsets.symmetric(horizontal: count > 9 ? 6 : 0),
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: bg, borderRadius: BorderRadius.circular(20)),
            child: Text(count > 99 ? '99+' : '$count',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 14,
                    height: 1.1,
                    color: fg,
                    fontWeight: FontWeight.w700))));
  }
}
