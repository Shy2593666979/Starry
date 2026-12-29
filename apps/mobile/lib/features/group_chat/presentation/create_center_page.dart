import 'package:starry/core/design/sketch_controls.dart';
import 'package:starry/core/design/ink_menu.dart';
import 'package:starry/core/design/ink_style.dart';
import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/design/reference_design.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/shared/widgets/today_avatars.dart';
import 'package:flutter/material.dart';

class CreateChoiceDialog extends StatelessWidget {
  const CreateChoiceDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return InkMenuSurface(
        child: SafeArea(
            top: false,
            child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 9, 14, 26),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  for (final item in const [
                    ('role', '创建搭子'),
                    ('group', '创建群聊'),
                    ('share', '发布搭子')
                  ])
                    InkMenuRow(
                        title: item.$2,
                        art: switch (item.$1) {
                          'role' => 'people',
                          'group' => 'groups',
                          _ => 'share'
                        },
                        last: item.$1 == 'share',
                        onTap: () => Navigator.pop(context, item.$1)),
                  const SizedBox(height: 14),
                  SizedBox(
                      width: double.infinity,
                      height: 55,
                      child: FilledButton(
                          onPressed: () => Navigator.pop(context),
                          style: FilledButton.styleFrom(
                              backgroundColor: c.soft,
                              foregroundColor: c.textPrimary),
                          child: Text('取消',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge!
                                  .copyWith(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: c.textPrimary))))
                ]))));
  }
}

class CreateCenterPage extends StatelessWidget {
  const CreateCenterPage({
    required this.onCreateRole,
    required this.onCreateGroup,
    required this.onPublish,
    this.onInspiration,
    this.onDestination,
    this.onManageRoles,
    this.onVoices,
    this.entertainmentNavigation = false,
    super.key,
  });

  final Future<void> Function(String)? onInspiration;
  final Future<void> Function() onCreateRole;
  final Future<void> Function() onCreateGroup;
  final Future<void> Function() onPublish;
  final VoidCallback? onManageRoles;
  final VoidCallback? onVoices;
  final ValueChanged<int>? onDestination;
  final bool entertainmentNavigation;

  Future<void> _choices(BuildContext context) async {
    final choice = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black26,
        isScrollControlled: true,
        builder: (_) => const CreateChoiceDialog());
    if (!context.mounted) return;
    switch (choice) {
      case 'role':
        await onCreateRole();
      case 'group':
        await onCreateGroup();
      case 'share':
        await onPublish();
    }
  }

  Widget _more(BuildContext context) => IconButton(
      tooltip: '快捷创建',
      icon: sketchIcon('add', 27),
      onPressed: () => _choices(context));

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return ApricotScaffold(
      appBar: onDestination == null
          ? AppBar(
              title: const Text('创建中心'),
              centerTitle: true,
              actions: [_more(context)])
          : null,
      bottomNavigationBar: onDestination == null
          ? null
          : ReferenceNavigation(
              selected: -1,
              creating: !entertainmentNavigation,
              entertainment: entertainmentNavigation,
              onSelected: onDestination!,
              onCreate: () => _choices(context),
            ),
      body: SafeArea(
        top: onDestination != null,
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
          children: [
            if (onDestination != null)
              SizedBox(
                height: 52,
                child: Stack(alignment: Alignment.center, children: [
                  Align(
                      alignment: Alignment.centerRight, child: _more(context)),
                  Center(
                    child: Text(
                      '创建中心',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                  )
                ]),
              ),
            const TodayPageHero(
              subtitleSize: 16,
              fontSize: 29,
              title: '今天想创建什么？',
              subtitle: '选择一种方式，开始你的新连接。',
              top: 22,
              bottom: 30,
            ),
            Row(
              children: [
                Expanded(
                  child: _quickCard(
                    context,
                    icon: TodaySymbol.people,
                    label: '创建搭子',
                    onTap: onCreateRole,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _quickCard(
                    context,
                    icon: TodaySymbol.groups,
                    label: '创建群聊',
                    onTap: onCreateGroup,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _quickCard(
                    context,
                    icon: TodaySymbol.plus,
                    label: '发布搭子',
                    onTap: onPublish,
                  ),
                ),
              ],
            ),
            Padding(
                padding: const EdgeInsets.fromLTRB(12, 30, 0, 14),
                child: Align(
                    alignment: Alignment.centerLeft,
                    child: InkTitle(Text('灵感推荐',
                        style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary))))),
            TodayGlassCard(
                radius: 22,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Column(children: [
                  for (final idea in const [
                    ('一起去看日出', '找个早起的人，一起等天亮', 'sunrise'),
                    ('周末咖啡搭子', '挑家小店，边喝边聊', 'coffee'),
                    ('城市轻徒步', '沿着河边走一段，吹吹风', 'hike'),
                  ]) ...[
                    if (idea.$3 != 'sunrise')
                      Divider(height: 1, color: c.divider),
                    InkWell(
                        onTap: () =>
                            onInspiration?.call(idea.$1) ?? onCreateGroup(),
                        child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(children: [
                              inkArt('mini-${idea.$3}', 72),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text(idea.$1,
                                        style: TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w600,
                                            color: c.textPrimary)),
                                    const SizedBox(height: 5),
                                    Text(idea.$2,
                                        style: TextStyle(
                                            fontSize: 14,
                                            color: c.textSecondary))
                                  ])),
                              TodayIcon(TodaySymbol.chevronRight,
                                  size: 19, color: c.textPrimary)
                            ])))
                  ]
                ])),
            if (onVoices != null) ...[
              const SizedBox(height: 12),
              TodayGlassCard(
                radius: 20,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: ApricotRow(
                  leading: TodayIcon(
                    TodaySymbol.mic,
                    size: 22,
                    color: c.textPrimary,
                  ),
                  title: '创建音色',
                  subtitle: '录制一段经过授权的声音',
                  showDivider: false,
                  onTap: onVoices,
                ),
              ),
            ],
            if (onManageRoles != null) ...[
              GestureDetector(
                onTap: onManageRoles,
                behavior: HitTestBehavior.opaque,
                child: const ApricotLabel('我的搭子'),
              ),
              TodayGlassCard(
                radius: 22,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                onTap: onManageRoles,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final entry in const [
                      ('女朋友', '甜甜'),
                      ('男朋友', '暖暖'),
                      ('学长', '小周'),
                      ('闺蜜', '小晴'),
                      ('老师', '小田老师'),
                    ])
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TodayCircleAvatar(role: entry.$1, size: 54),
                            const SizedBox(height: 8),
                            Text(
                              entry.$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: c.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _quickCard(
    BuildContext context, {
    required TodaySymbol icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final c = TodayColors.of(context);
    return TodayGlassCard(
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          inkArt(icon == TodaySymbol.plus ? 'share' : icon.name, 60),
          const SizedBox(height: 10),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
