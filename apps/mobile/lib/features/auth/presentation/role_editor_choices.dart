import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

class EditorChoiceCard extends StatelessWidget {
  const EditorChoiceCard(
      {required this.label,
      required this.selected,
      required this.onTap,
      this.subtitle,
      this.icon,
      super.key});
  final String label;
  final String? subtitle;
  final Widget? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
              color: selected
                  ? TodayColors.of(context).tagBg
                  : TodayColors.of(context).cardPrimary,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: selected
                      ? TodayColors.of(context).tagFg
                      : TodayColors.of(context).divider,
                  width: selected ? 1.4 : 1)),
          child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            if (icon != null) ...[
                              icon!,
                              const SizedBox(width: 8)
                            ],
                            Expanded(
                                child: Text(label,
                                    style: const TextStyle(
                                        fontSize: 14,
                                        height: 1.35,
                                        fontWeight: FontWeight.w500,
                                        color: StarryPalette.ink))),
                            const SizedBox(width: 4),
                            Icon(
                                selected
                                    ? Icons.check_circle_rounded
                                    : Icons.circle_outlined,
                                size: 17,
                                color: selected
                                    ? StarryPalette.primary
                                    : StarryPalette.accentBorder),
                          ]),
                          if (subtitle != null) ...[
                            const SizedBox(height: 7),
                            Text(subtitle!,
                                style: const TextStyle(
                                    fontSize: 12,
                                    height: 1.5,
                                    color: StarryPalette.muted))
                          ],
                        ])),
              )),
        ),
      );
}

class EditorChoiceGrid extends StatelessWidget {
  const EditorChoiceGrid({required this.children, super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, size) {
        final single = MediaQuery.textScalerOf(context).scale(14) > 22;
        final width = single ? size.maxWidth : (size.maxWidth - 10) / 2;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          for (final child in children) SizedBox(width: width, child: child)
        ]);
      });
}

class RoleTraitPicker extends StatelessWidget {
  const RoleTraitPicker(
      {required this.selected,
      required this.onToggle,
      this.showTitle = true,
      super.key});
  final List<String> selected;
  final ValueChanged<String> onToggle;
  final bool showTitle;

  static const _groups = {
    '相处方式': [
      '主动关心',
      '温柔体贴',
      '善于倾听',
      '安静陪伴',
      '情绪安抚',
      '甜蜜互动',
      '鼓励支持',
      '尊重节奏',
      '陪伴聊天'
    ],
    '聊天个性': [
      '阳光开朗',
      '幽默风趣',
      '沉稳可靠',
      '思路清晰',
      '天马行空',
      '童真快乐',
      '耐心讲解',
      '积极向上',
      '高效协作'
    ],
    '兴趣日常': ['学习督促', '工作搭子', '旅行分享', '音乐同好', '阅读交流', '游戏搭子'],
  };

  @override
  Widget build(BuildContext context) {
    final oldTags = selected
        .where((tag) => !_groups.values.any((group) => group.contains(tag)))
        .toList();
    final groups = {..._groups, if (oldTags.isNotEmpty) '其他已选': oldTags};
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark ? const Color(0xffbcdcff) : const Color(0xff214d79);
    Widget choices(List<String> labels) => LayoutBuilder(builder: (context, c) {
          final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
          final cols = (c.maxWidth / (92 * scale)).floor().clamp(1, 3);
          return Wrap(spacing: 9, runSpacing: 9, children: [
            for (final label in labels)
              SizedBox(
                  width: (c.maxWidth - (cols - 1) * 9) / cols,
                  child: Opacity(
                      opacity: selected.length >= 3 && !selected.contains(label)
                          ? .62
                          : 1,
                      child: option(label, dark, accent))),
          ]);
        });
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        if (showTitle)
          const Expanded(child: Text('性格标签', style: ApricotScaffold.h3Style))
        else
          const Expanded(child: Text('选 2～3 个')),
        Text('已选 ${selected.length} / 3',
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.w500, color: accent))
      ]),
      const SizedBox(height: 6),
      if (showTitle || selected.length >= 3)
        Text(selected.length >= 3 ? '已选满，取消一个标签后可更换' : '选择 2～3 个最符合搭子个性的标签',
            style: TextStyle(fontSize: 13, color: accent)),
      for (final group in groups.entries)
        if (group.key == '相处方式' || group.key == '其他已选') ...[
          Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 8),
              child: Text(group.key, style: ApricotScaffold.labelStyle)),
          choices(group.value)
        ] else
          ExpansionTile(
              key: PageStorageKey(group.key),
              tilePadding: EdgeInsets.zero,
              shape: const Border(),
              collapsedShape: const Border(),
              initiallyExpanded: group.value.any(selected.contains),
              title: Text(group.key, style: ApricotScaffold.labelStyle),
              trailing: group.value.any(selected.contains)
                  ? Icon(Icons.check_circle_outline, color: accent)
                  : null,
              children: [choices(group.value)]),
    ]);
  }

  Widget option(String label, bool dark, Color accent) {
    final active = selected.contains(label);
    return Semantics(
        selected: active,
        button: true,
        child: Material(
            color: active
                ? (dark ? const Color(0xff244567) : const Color(0xffd2e8ff))
                : (dark ? Colors.white10 : Colors.white),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
                side: active
                    ? BorderSide(color: dark ? accent : const Color(0xff668db9))
                    : BorderSide.none),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
                key: ValueKey('trait-option-$label'),
                onTap: () => onToggle(label),
                child: Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
                    child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (active) ...[
                            Icon(Icons.check_rounded, size: 15, color: accent),
                            const SizedBox(width: 3)
                          ],
                          Flexible(
                              child: Text(label,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: active
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: active
                                          ? accent
                                          : (dark
                                              ? Colors.white70
                                              : const Color(0xff435776))))),
                        ])))));
  }
}
