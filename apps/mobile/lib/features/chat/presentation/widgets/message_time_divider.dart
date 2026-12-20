import 'package:flutter/material.dart';

class MessageTimeDivider extends StatelessWidget {
  const MessageTimeDivider({super.key, required this.value});

  final DateTime value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 15, 8, 10),
        child: Center(
          child: Text(
            formatMessageTime(value, now: DateTime.now()),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF82756B),
              fontSize: 11.5,
              height: 1.45,
              fontWeight: FontWeight.w400,
              letterSpacing: 0.2,
            ),
          ),
        ),
      );
}

String formatMessageTime(DateTime value, {required DateTime now}) {
  // Keep the conversation's Beijing calendar independent of the device zone.
  const offset = Duration(hours: 8);
  final local = value.toUtc().add(offset);
  final current = now.toUtc().add(offset);
  final today = DateTime.utc(current.year, current.month, current.day);
  final date = DateTime.utc(local.year, local.month, local.day);
  final days = today.difference(date).inDays;
  final period = switch (local.hour) {
    < 6 => '凌晨',
    < 9 => '早上',
    < 12 => '上午',
    12 => '中午',
    < 18 => '下午',
    _ => '晚上',
  };
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final time = '$period$hour:${local.minute.toString().padLeft(2, '0')}';
  if (days == 0) return time;
  if (days == 1) return '昨天 $time';
  if (days > 1 && days < 7) return '周${'一二三四五六日'[date.weekday - 1]} $time';
  final year = local.year == current.year ? '' : '${local.year}年';
  return '$year${local.month}月${local.day}日 $time';
}
