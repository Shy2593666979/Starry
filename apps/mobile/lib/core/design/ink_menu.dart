import 'package:starry/core/design/ink_style.dart';
import 'package:starry/core/design/sketch_controls.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';

/// The same sheet of paper for anchored menus and bottom sheets.
class InkMenuSurface extends StatelessWidget {
  const InkMenuSurface({required this.child, this.anchored = false, super.key});
  final Widget child;
  final bool anchored;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final radius = anchored
        ? BorderRadius.circular(24)
        : const BorderRadius.vertical(top: Radius.circular(28));
    return Material(
      color: c.solidSurface,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      elevation: anchored ? 8 : 0,
      shadowColor: const Color(0x44304166),
      child: Ink(
        decoration: BoxDecoration(
          gradient: c.isDark
              ? null
              : const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                      Color(0xfff2f8ff),
                      Color(0xfffffbff),
                      Color(0xfffff4ed)
                    ]),
          image: c.isDark ? null : inkPaperTexture,
          borderRadius: radius,
          border: Border.all(color: c.cardBorder),
        ),
        child: child,
      ),
    );
  }
}

class InkMenuRow extends StatelessWidget {
  const InkMenuRow(
      {required this.title,
      required this.art,
      required this.onTap,
      this.subtitle,
      this.last = false,
      super.key});
  final String title, art;
  final String? subtitle;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          inkArt(art, 48),
          const SizedBox(width: 12),
          Expanded(
              child: Container(
            constraints: BoxConstraints(minHeight: subtitle == null ? 62 : 74),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: last
                ? null
                : BoxDecoration(
                    border: StitchBorder(
                        c.isDark ? c.divider : const Color(0x443c6092))),
            child: Row(children: [
              Expanded(
                  child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 16,
                          height: 1.35,
                          color: c.textPrimary,
                          fontWeight: FontWeight.w600)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(subtitle!,
                        style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            fontWeight: FontWeight.w400,
                            color: c.textSecondary)),
                  ],
                ],
              )),
              const SizedBox(width: 4),
              TodayIcon(TodaySymbol.chevronRight,
                  size: 19, color: c.textSecondary),
            ]),
          )),
        ]),
      ),
    );
  }
}
