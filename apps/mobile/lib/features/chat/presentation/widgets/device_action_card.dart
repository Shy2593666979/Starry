import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/appearance/chat_appearance.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
import 'package:starry/shared/widgets/avatar_frame.dart';
import 'package:flutter/material.dart';

class DeviceActionCard extends StatelessWidget {
  const DeviceActionCard({
    required this.action,
    required this.onApprove,
    required this.onReject,
    this.assistantRole,
    this.onAvatarTap,
    this.onAvatarLongPress,
    super.key,
  });

  final DeviceAction action;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final String? assistantRole;
  final VoidCallback? onAvatarTap, onAvatarLongPress;

  @override
  Widget build(BuildContext context) {
    final skin = AppearanceScope.skin(context);
    final c = TodayColors.of(context);
    final standard = skin.id == 'mint';
    final ink = standard ? c.textPrimary : TodayColors.chatLight.textPrimary;
    final muted =
        standard ? c.textSecondary : TodayColors.chatLight.textSecondary;
    final accent = standard ? c.accent : skin.accent;
    final scheduledAt =
        DateTime.tryParse(action.arguments['scheduled_at']?.toString() ?? '')
            ?.toLocal();
    final time = scheduledAt == null
        ? action.description
        : '${scheduledAt.hour.toString().padLeft(2, '0')}:${scheduledAt.minute.toString().padLeft(2, '0')}';
    final now = DateUtils.dateOnly(DateTime.now());
    final date = scheduledAt == null ? null : DateUtils.dateOnly(scheduledAt);
    final day = date == now
        ? '今天'
        : date == now.add(const Duration(days: 1))
            ? '明天'
            : date == null
                ? null
                : '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final recurrence = switch (action.arguments['recurrence']) {
      'daily' => '每天',
      'weekdays' => '工作日',
      _ => '不重复',
    };
    final metadata = [
      if (day != null) day,
      if (action.arguments['label'] case final String label)
        if (label.trim().isNotEmpty) label.trim(),
      recurrence,
    ].join(' · ');
    final rejected = action.status == 'rejected';
    final (statusLabel, statusIcon) = switch (action.status) {
      'succeeded' => ('创建成功', Icons.check_rounded),
      'submitted' => ('已交给系统时钟 · 待系统确认', Icons.schedule_rounded),
      'report_pending' => ('设备已执行 · 待同步', Icons.cloud_upload_outlined),
      'failure_report_pending' => ('创建失败 · 待同步', Icons.cloud_upload_outlined),
      'approved' => ('待设备反馈', Icons.schedule_rounded),
      'failed' => ('创建失败', Icons.error_outline_rounded),
      'rejected' => ('已拒绝 · 闹钟未创建', Icons.close_rounded),
      'processing' => ('正在处理…', Icons.schedule_rounded),
      _ => ('待确认', Icons.schedule_rounded),
    };
    final buttonShape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(11));
    final actionLabel = Theme.of(context)
        .textTheme
        .labelLarge
        ?.copyWith(fontSize: 12, fontWeight: FontWeight.w600);
    final confirmStyle = FilledButton.styleFrom(
        backgroundColor: standard ? c.primaryBg : skin.user,
        foregroundColor: standard ? c.primaryFg : skin.accent,
        minimumSize: const Size(0, 38),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        textStyle: actionLabel,
        shape: buttonShape,
        side: standard
            ? BorderSide.none
            : BorderSide(color: accent.withValues(alpha: .25)));

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ChatPortrait(
              size: AppearanceScope.messageAvatarSize(context),
              onTap: onAvatarTap,
              onLongPress: onAvatarLongPress,
              child: TodayCircleAvatar(role: assistantRole, size: AppearanceScope.messageAvatarSize(context))),
          const SizedBox(width: 8),
          Flexible(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 300),
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 13),
              decoration: BoxDecoration(
                color: standard ? c.bubbleAgent : skin.other,
                border: Border.all(
                    color:
                        standard ? c.cardBorder : accent.withValues(alpha: .2)),
                borderRadius: BorderRadius.circular(19),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: standard ? c.soft : skin.user,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child:
                          Icon(Icons.alarm_outlined, color: accent, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(time,
                              style: TextStyle(
                                  fontSize: scheduledAt == null ? 14 : 29,
                                  height: 1.2,
                                  color: ink,
                                  fontWeight: FontWeight.w600)),
                          const SizedBox(height: 5),
                          Text(metadata,
                              style: TextStyle(fontSize: 11, color: muted)),
                        ],
                      ),
                    ),
                  ]),
                  if (action.status == 'pending') ...[
                    const SizedBox(height: 16),
                    Row(children: [
                      OutlinedButton.icon(
                        onPressed: onReject,
                        style: OutlinedButton.styleFrom(
                            foregroundColor: c.danger,
                            backgroundColor: c.danger.withValues(alpha: .08),
                            side: BorderSide(
                                color: c.danger.withValues(alpha: .22)),
                            minimumSize: const Size(84, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            textStyle: actionLabel,
                            shape: buttonShape),
                        icon: const Icon(Icons.close_rounded, size: 15),
                        label: const Text('拒绝'),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: onApprove,
                          style: confirmStyle,
                          icon: const Icon(Icons.check_rounded, size: 15),
                          label: const Text('确认创建'),
                        ),
                      ),
                    ]),
                  ] else ...[
                    const SizedBox(height: 14),
                    Divider(height: 1, color: c.divider),
                    const SizedBox(height: 12),
                    Row(children: [
                      Icon(statusIcon,
                          size: 17, color: rejected ? c.danger : muted),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(statusLabel,
                            style: TextStyle(
                                fontSize: 12,
                                color: rejected ? c.danger : muted)),
                      ),
                    ]),
                    if (action.result != null &&
                        {'failed', 'failure_report_pending'}
                            .contains(action.status)) ...[
                      const SizedBox(height: 8),
                      Text(action.result!,
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                    if (action.status == 'failed') ...[
                      const SizedBox(height: 12),
                      FilledButton.icon(
                          onPressed: onApprove,
                          style: confirmStyle,
                          icon: const Icon(Icons.refresh_rounded, size: 15),
                          label: const Text('重试创建')),
                    ],
                    if (action.status == 'processing') ...[
                      const SizedBox(height: 12),
                      LinearProgressIndicator(
                          color: muted, backgroundColor: c.soft),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
