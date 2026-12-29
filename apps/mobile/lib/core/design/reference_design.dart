import 'package:starry/core/design/ink_style.dart';
import 'package:starry/core/design/approved_art.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:starry/core/design/starry_icon.dart';
import 'package:starry/core/design/home_artwork_icon.dart';
import 'package:starry/core/theme/app_theme.dart';
import 'package:starry/core/theme/today_theme.dart';

const refMint = StarryPalette.primary;
const refInk = StarryPalette.ink;
const refMuted = StarryPalette.muted;

class ReferenceBackdrop extends StatelessWidget {
  const ReferenceBackdrop(
      {required this.child,
      this.chat = false,
      this.group = false,
      this.showHeaderArt = true,
      super.key});
  final Widget child;
  final bool chat;
  final bool group;
  final bool showHeaderArt;
  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: Colors.white, child: child);
}

class ReferenceHeader extends StatelessWidget {
  const ReferenceHeader(this.title, this.subtitle,
      {this.actions = const [],
      this.back = false,
      this.padding = const EdgeInsets.fromLTRB(18, 15, 16, 15),
      super.key});
  final String title, subtitle;
  final List<Widget> actions;
  final bool back;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Padding(
      padding: padding,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (back)
          IconButton(
              tooltip: '返回',
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.chevron_left_rounded, size: 28)),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w500,
                  color: refInk,
                  height: 1.3)),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(subtitle,
                style: const TextStyle(fontSize: 12, color: refMuted))
          ],
        ])),
        ...actions,
      ]));
}

class ReferenceSurface extends StatelessWidget {
  const ReferenceSurface(
      {required this.child,
      this.padding = const EdgeInsets.all(14),
      super.key});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Material(
      color: StarryPalette.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(padding: padding, child: child));
}

class ReferenceButton extends StatelessWidget {
  const ReferenceButton(this.label,
      {required this.onPressed,
      this.icon,
      this.small = false,
      this.outlined = false,
      super.key});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool small, outlined;
  @override
  Widget build(BuildContext context) => DecoratedBox(
      decoration: BoxDecoration(
          gradient: outlined ? null : StarryPalette.brandGradient,
          borderRadius: BorderRadius.circular(28)),
      child: TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
              foregroundColor: outlined ? refMint : Colors.white,
              minimumSize: Size(small ? 0 : 90, small ? 34 : 47),
              padding: EdgeInsets.symmetric(
                  horizontal: small ? 13 : 20, vertical: 8),
              side:
                  outlined ? const BorderSide(color: StarryPalette.blush) : null,
              shape: const StadiumBorder()),
          child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null && icon != Icons.arrow_forward_rounded) ...[
                  if (icon == Icons.chat_bubble_rounded ||
                      icon == Icons.forum_rounded ||
                      icon == Icons.forum_outlined ||
                      icon == Icons.chat_rounded)
                    StarryIcon(StarrySymbol.chat,
                        size: small ? 16 : 21,
                        selected: true,
                        color: outlined ? refMint : Colors.white)
                  else
                    Icon(icon, size: small ? 15 : 20),
                  const SizedBox(width: 6)
                ],
                Flexible(
                    child: Text(label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: small ? 12 : 15,
                            fontWeight: FontWeight.w600))),
                if (icon == Icons.arrow_forward_rounded) ...[
                  const SizedBox(width: 7),
                  Icon(icon, size: small ? 16 : 20)
                ],
              ])));
}

class ReferenceNavigation extends StatelessWidget {
  const ReferenceNavigation(
      {required this.selected,
      required this.onSelected,
      required this.onCreate,
      this.pageController,
      this.creating = false,
      this.unread = 0,
      this.homeStyle = false,
      this.entertainment = false,
      super.key});
  final PageController? pageController;
  final int selected, unread;
  final ValueChanged<int> onSelected;
  final VoidCallback onCreate;
  final bool creating;
  final bool homeStyle;
  final bool entertainment;
  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    if (entertainment && pageController != null) {
      return InkNavigation(
          selected: selected,
          controller: pageController!,
          onSelected: onSelected,
          unread: unread);
    }
    if (entertainment) {
      const symbols = [
        TodaySymbol.home,
        TodaySymbol.chatOutline,
        TodaySymbol.games,
        TodaySymbol.groups,
        TodaySymbol.profile,
      ];
      const labels = ['首页', '聊天', '娱乐', '社区', '我的'];
      final extra =
          (MediaQuery.textScalerOf(context).scale(15) - 15).clamp(0.0, 24.0);
      final bottomInset = MediaQuery.paddingOf(context).bottom;
      final bottomMargin = math.max(28.0, bottomInset + 18.0);
      // Fade scrolling content out before the system gesture area.
      return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                c.dawnEnd.withValues(alpha: 0),
                c.dawnEnd,
              ],
              stops: [0, (65 + extra) / (65 + extra + bottomMargin)],
            ),
          ),
          child: Padding(
            padding: EdgeInsets.only(bottom: bottomMargin),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  height: 65 + extra,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: c.isDark ? c.glassSurface : const Color(0x91FFFFFF),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: c.cardBorder, width: 1),
                  ),
                  child: Stack(fit: StackFit.expand, children: [
                    if (pageController case final controller?)
                      AnimatedBuilder(
                        animation: controller,
                        child: const SizedBox.expand(
                          key: ValueKey('tab-indicator'),
                        ),
                        builder: (context, child) {
                          final position = controller.hasClients &&
                                  controller.position.hasContentDimensions
                              ? controller.page ?? selected.toDouble()
                              : selected.toDouble();
                          return FractionallySizedBox(
                            widthFactor: 1 / labels.length,
                            heightFactor: 1,
                            alignment: AlignmentDirectional(
                                2 * position / (labels.length - 1) - 1, 0),
                            child: child,
                          );
                        },
                      ),
                    Row(
                      children: [
                        for (var slot = 0; slot < 5; slot++)
                          Expanded(
                            child: Semantics(
                              label: labels[slot],
                              button: true,
                              selected: slot == selected,
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () => onSelected(slot),
                                  child: Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        TodayIcon(
                                          symbols[slot],
                                          size: 26,
                                          filled: slot == selected,
                                          color: slot == selected
                                              ? c.textPrimary
                                              : c.navInk,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          labels[slot],
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 14,
                                            height: 1.25,
                                            fontWeight: slot == selected
                                                ? FontWeight.w600
                                                : FontWeight.w400,
                                            color: slot == selected
                                                ? c.textPrimary
                                                : c.navInk,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ]),
                ),
              ),
            ),
          ));
    }
    final page =
        creating ? 2 : switch (selected) { 0 => 0, 1 => 1, 2 => 3, _ => 4 };
    final extra = (MediaQuery.textScalerOf(context).scale(11.5) - 11.5) * 1.4;
    return Material(
        color: c.glassSurface,
        child: DecoratedBox(
            decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.cardBorder))),
            child: SafeArea(
                top: false,
                child: SizedBox(
                    height: 62 + extra,
                    child: Row(children: [
                      for (var slot = 0; slot < 5; slot++)
                        Expanded(
                            child: Semantics(
                                label: slot == 2 ? '创建中心' : null,
                                button: true,
                                selected: slot != 2 && slot == page,
                                onTap: slot == 2 ? onCreate : null,
                                excludeSemantics: slot == 2,
                                child: InkWell(
                                    onTap: () => slot == 2
                                        ? onCreate()
                                        : onSelected(
                                            slot > 2 ? slot - 1 : slot),
                                    child: Padding(
                                        padding: EdgeInsets.only(
                                            top: homeStyle
                                                ? (slot == 2 ? 4 : 9)
                                                : 7),
                                        child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (homeStyle)
                                                HomeArtworkIcon(
                                                  const [
                                                    HomeArtwork.home,
                                                    HomeArtwork.chatTab,
                                                    HomeArtwork.create,
                                                    HomeArtwork.compass,
                                                    HomeArtwork.profile
                                                  ][slot],
                                                  size: slot == 2 ? 32 : 22,
                                                  color: slot == 0 || slot == 2
                                                      ? c.textPrimary
                                                      : c.textSecondary,
                                                )
                                              else
                                                ApprovedNavIcon(
                                                    page: page,
                                                    item: slot,
                                                    activeColor: c.textPrimary,
                                                    inactiveColor:
                                                        c.textSecondary),
                                              if (slot != 2 || homeStyle) ...[
                                                const SizedBox(height: 3),
                                                Text(
                                                    [
                                                      '首页',
                                                      '聊天',
                                                      if (homeStyle)
                                                        '创建'
                                                      else
                                                        '',
                                                      '社区',
                                                      '我的'
                                                    ][slot],
                                                    style: TextStyle(
                                                        fontSize: 12,
                                                        height: 1.25,
                                                        fontWeight: slot == page
                                                            ? FontWeight.w600
                                                            : FontWeight.w400,
                                                        color: slot == page
                                                            ? c.textPrimary
                                                            : c.textSecondary))
                                              ],
                                            ])))))
                    ])))));
  }
}
