import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';

class MessageTimeDivider extends StatelessWidget {
  const MessageTimeDivider({super.key, required this.value});

  final DateTime value;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Center(
        child: Text(
          formatMessageTime(value, now: DateTime.now()),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: c.isDark ? c.textSecondary : const Color(0xFF415B78),
            fontSize: 13,
            height: 1.25,
            fontWeight: FontWeight.w400,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

String formatMessageTime(DateTime value, {required DateTime now}) {
  // Keep the conversation's Beijing calendar independent of the device zone.
  const offset = Duration(hours: 8);
  final local = value.toUtc().add(offset);
  final current = now.toUtc().add(offset);
  final today = DateTime.utc(current.year, current.month, current.day);
  final date = DateTime.utc(local.year, local.month, local.day);
  final days = today.difference(date).inDays;
  final time =
      "${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}";
  if (days == 0) return time;
  if (days == 1) return '昨天 $time';
  if (days > 1 && days < 7) return '周${'一二三四五六日'[date.weekday - 1]} $time';
  final year = local.year == current.year ? '' : '${local.year}年';
  return '$year${local.month}月${local.day}日 $time';
}
