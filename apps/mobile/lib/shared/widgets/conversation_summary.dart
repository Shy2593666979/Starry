import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';

class ConversationSummaryView extends StatelessWidget {
  const ConversationSummaryView({
    required this.name,
    required this.preview,
    required this.time,
    this.status,
    this.nameWeight = FontWeight.w600,
    this.mentioned = false,
    super.key,
  });

  final String name, preview, time;
  final Widget? status;
  final FontWeight nameWeight;
  final bool mentioned;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final secondaryStyle = TextStyle(
      fontSize: 14,
      height: 1.3,
      fontWeight: FontWeight.w400,
      color: c.isDark ? c.subInk : const Color(0xFF263E5E),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [
          Expanded(
            child: Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 15,
                    height: 1.25,
                    fontWeight: nameWeight,
                    color: c.mainInk)),
          ),
          const SizedBox(width: 8),
          Text(time, style: secondaryStyle.copyWith(fontSize: 12)),
        ]),
        const SizedBox(height: 2),
        Row(children: [
          Expanded(
            child: Text(preview,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: secondaryStyle),
          ),
          if (mentioned) ...[
            const SizedBox(width: 6),
            Text('@我',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: c.mainInk)),
          ],
          if (status != null) ...[const SizedBox(width: 8), status!],
        ]),
      ],
    );
  }
}
