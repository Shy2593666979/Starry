import 'package:bingo/core/design/apricot_scaffold.dart';
import 'package:bingo/core/design/companion_launch_ui.dart';
import 'package:bingo/core/design/reference_design.dart';
import 'package:bingo/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

class CreateChoiceDialog extends StatelessWidget {
  const CreateChoiceDialog({super.key});
  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: ApricotScaffold.paper,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('创建搭子', style: ApricotScaffold.h2Style),
                  const SizedBox(height: 8),
                  const Text('选择创建方式', style: ApricotScaffold.smallStyle),
                  const SizedBox(height: 20),
                  _choice(context, 'role', Icons.auto_fix_high_rounded, '创建搭子',
                      '从头像、设定和背景开始创建'),
                  _choice(context, 'group', Icons.group_add_outlined, '创建群聊',
                      '选择几位搭子，创建属于你们的群聊'),
                  const SizedBox(height: 16),
                  SizedBox(
                      width: double.infinity,
                      child: ApricotAltButton(
                          label: '取消',
                          height: 46,
                          onPressed: () => Navigator.pop(context))),
                ]))),
      );
  Widget _choice(BuildContext context, String action, IconData icon,
          String title, String text) =>
      InkWell(
          onTap: () => Navigator.pop(context, action),
          borderRadius: BorderRadius.circular(18),
          child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(children: [
                ApricotCircleIcon(icon),
                const SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(title,
                          style: CompanionLaunch.text(15,
                              weight: FontWeight.w500)),
                      const SizedBox(height: 4),
                      Text(text, style: ApricotScaffold.smallStyle),
                    ])),
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right_rounded,
                    size: 18, color: ApricotScaffold.muted),
              ])));
}

class CreateCenterPage extends StatelessWidget {
  const CreateCenterPage(
      {required this.onCreateRole,
      required this.onCreateGroup,
      required this.onPublish,
      this.onDestination,
      this.onManageRoles,
      this.onVoices,
      this.entertainmentNavigation = false,
      super.key});
  final Future<void> Function() onCreateRole, onCreateGroup, onPublish;
  final VoidCallback? onManageRoles, onVoices;
  final ValueChanged<int>? onDestination;
  final bool entertainmentNavigation;

  @override
  Widget build(BuildContext context) => ApricotScaffold(
      appBar: onDestination == null
          ? AppBar(title: const Text('创建'), centerTitle: true)
          : null,
      bottomNavigationBar: onDestination == null
          ? null
          : ReferenceNavigation(
              selected: -1,
              creating: !entertainmentNavigation,
              entertainment: entertainmentNavigation,
              onSelected: onDestination!,
              onCreate: () {}),
      body: SafeArea(
          top: onDestination != null,
          bottom: false,
          child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                if (onDestination != null)
                  const SizedBox(
                      height: 48,
                      child: Center(
                          child: Text('创建',
                              style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w500,
                                  color: BingoPalette.ink)))),
                const SizedBox(height: 4),
                const ApricotPanel(
                    featured: true,
                    padding: EdgeInsets.symmetric(vertical: 21, horizontal: 14),
                    child: Column(children: [
                      Text('想创建什么？', style: ApricotScaffold.h1Style),
                      SizedBox(height: 4),
                      Text('选择创建方式', style: ApricotScaffold.smallStyle),
                    ])),
                const SizedBox(height: 12),
                _entry(
                    leading: ClipOval(
                        child: Image.asset('assets/avatars_square/girlfriend.webp',
                            width: 58, height: 58, fit: BoxFit.cover)),
                    title: '创建搭子',
                    subtitle: '从头像、性格和声音开始',
                    onTap: onCreateRole),
                const SizedBox(height: 12),
                _entry(
                    leading: ApricotAvatarStack(
                        size: 36,
                        overlap: 8,
                        avatars: [
                          Image.asset('assets/avatars_square/girlfriend.webp',
                              width: 36, height: 36, fit: BoxFit.cover),
                          Image.asset('assets/avatars_square/boyfriend.webp',
                              width: 36, height: 36, fit: BoxFit.cover),
                        ]),
                    title: '创建群聊',
                    subtitle: '邀请几位搭子一起聊天',
                    onTap: onCreateGroup),
                const ApricotLabel('管理'),
                ApricotPanel(
                    child: Column(children: [
                  ApricotRow(title: '我的搭子', onTap: onManageRoles),
                  ApricotRow(
                      title: '我的音色',
                      showDivider: false,
                      onTap: onVoices),
                ])),
              ])));

  Widget _entry(
          {required Widget leading,
          required String title,
          required String subtitle,
          required VoidCallback onTap}) =>
      ApricotPanel(
          onTap: onTap,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          child: Row(children: [
            leading,
            const SizedBox(width: 14),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title, style: ApricotScaffold.h2Style),
                  const SizedBox(height: 4),
                  Text(subtitle, style: ApricotScaffold.paragraphStyle),
                ])),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right_rounded,
                size: 18, color: ApricotScaffold.muted),
          ]));
}
