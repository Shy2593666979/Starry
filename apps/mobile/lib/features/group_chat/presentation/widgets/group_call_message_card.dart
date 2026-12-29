import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/group_chat/data/group_gateway.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
import 'package:starry/shared/widgets/user_avatar.dart';
import 'package:flutter/material.dart';

/// A persisted call receipt, distinct from conversational system notices.
class GroupCallMessageCard extends StatelessWidget {
  const GroupCallMessageCard(
      {required this.record,
      required this.members,
      this.userAvatarData,
      this.username = '',
      super.key});
  final Map<String, dynamic> record;
  final List<GroupPerson> members;
  final String? userAvatarData;
  final String username;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final seconds = (record['duration_seconds'] as num? ?? 0).toInt();
    final connected = record['status'] == 'completed';
    final duration =
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    final people =
        (record['participants'] as List? ?? []).whereType<Map>().toList();
    final count = (record['participant_count'] as num? ?? 0).toInt();
    final invited = (record['invited_count'] as num? ?? people.length).toInt();
    final status = connected ? '通话已结束' : '未接通';
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 280),
      child: Material(
        color: c.bubbleUser,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(19),
            side: BorderSide(color: c.cardBorder)),
        child: InkWell(
          onTap: () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                      title: const Text('群聊语音通话'),
                      content: Text(
                          '你发起 · $status\n${connected ? '通话时长 $duration\n$count 人参与' : '邀请 $invited 位搭子'}${people.isEmpty ? '' : '\n${[
                              ...people.map((p) => p['name']),
                              if (connected) username.isEmpty ? '我' : username
                            ].join('、')}'}'),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('知道了'))
                      ])),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(14, 13, 14, 11),
                child: Row(children: [
                  Container(
                      width: 32,
                      height: 32,
                      decoration:
                          BoxDecoration(color: c.soft, shape: BoxShape.circle),
                      child: Icon(
                          connected
                              ? Icons.call_outlined
                              : Icons.call_end_outlined,
                          size: 18,
                          color: c.accent)),
                  const SizedBox(width: 9),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text('群聊语音通话',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: c.textPrimary)),
                        const SizedBox(height: 4),
                        Text('你发起 · $status',
                            style: TextStyle(
                                fontSize: 11, color: c.textSecondary)),
                      ])),
                  Icon(Icons.chevron_right_rounded,
                      size: 16, color: c.textSecondary),
                ])),
            Container(
                color: c.soft,
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 11),
                child: Row(children: [
                  Expanded(
                      child: Wrap(
                          spacing: 3,
                          runSpacing: 5,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                        ...people.map((person) {
                          final member = members
                              .where((m) => m.id == person['id'])
                              .firstOrNull;
                          return TodayCircleAvatar(
                              key: ValueKey(
                                  'group-call-participant-${person['id']}'),
                              role: member?.roleName,
                              size: 24);
                        }),
                        if (connected && people.isNotEmpty)
                          ClipOval(
                              child: UserAvatar(
                                  backgroundColor: c.solidSurface,
                                  foregroundColor: c.textPrimary,
                                  key: const ValueKey(
                                      'group-call-participant-user'),
                                  avatarData: userAvatarData,
                                  username: username,
                                  size: 24)),
                        Text(connected ? '$count 人参与' : '邀请 $invited 位搭子',
                            style: TextStyle(
                                fontSize: 10, color: c.textSecondary)),
                      ])),
                  Text(connected ? duration : '未产生通话',
                      style: TextStyle(
                          fontSize: connected ? 23 : 12,
                          fontWeight: FontWeight.w500,
                          color: c.textPrimary)),
                ])),
          ]),
        ),
      ),
    );
  }
}
