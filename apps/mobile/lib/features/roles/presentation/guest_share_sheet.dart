import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';

enum GuestAction { send, save, copy, community, revoke }

Future<GuestAction?> showGuestShareSheet(
    BuildContext context, bool community) async {
  final c = TodayColors.of(context);
  final action = await showModalBottomSheet<GuestAction>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheet) => Container(
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: Theme.of(sheet).brightness == Brightness.dark
                        ? const [Color(0xff212d42), Color(0xff242133)]
                        : const [Color(0xffecf4ff), Color(0xfffff6f1)]),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28))),
            child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 22, 18, 12),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('分享搭子',
                          style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary)),
                      Padding(
                          padding: const EdgeInsets.symmetric(
                              vertical: 14, horizontal: 8),
                          child: Text(
                              '好友长按名片二维码即可免登录聊天。名片展示头像、昵称和性格标签，聊天记录彼此独立。请只分享给信任的人。',
                              style: TextStyle(
                                  fontSize: 14,
                                  height: 1.55,
                                  color: c.textSecondary))),
                      Material(
                          color: Theme.of(sheet)
                              .colorScheme
                              .surface
                              .withValues(alpha: .74),
                          borderRadius: BorderRadius.circular(22),
                          clipBehavior: Clip.antiAlias,
                          child: Column(children: [
                            for (final item in [
                              (GuestAction.send, '分享图片名片', 'share.png'),
                              (GuestAction.save, '保存名片到手机', 'mini-photo.png'),
                              (GuestAction.copy, '复制聊天链接', 'sketch-send.webp'),
                              if (community)
                                (GuestAction.community, '发布到社区', 'launch.webp'),
                            ])
                              ListTile(
                                  leading: Image.asset('assets/ink/${item.$3}',
                                      width: 30, height: 30),
                                  title: Text(item.$2),
                                  trailing:
                                      const Icon(Icons.chevron_right_rounded),
                                  onTap: () => Navigator.pop(sheet, item.$1)),
                          ])),
                      TextButton(
                          onPressed: () =>
                              Navigator.pop(sheet, GuestAction.revoke),
                          child: Text('停用分享链接',
                              style: TextStyle(color: c.textSecondary)))
                    ]))),
          ));
  if (action != GuestAction.revoke || !context.mounted) return action;
  final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
              title: const Text('停用分享链接？'),
              content: const Text('之前发出的名片二维码和链接将全部失效，再次分享会生成新链接。'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog, false),
                    child: const Text('取消')),
                FilledButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: const Text('停用')),
              ]));
  return confirmed == true ? action : null;
}
