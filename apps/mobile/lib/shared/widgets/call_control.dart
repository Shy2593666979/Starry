import 'package:starry/shared/widgets/icon_feedback.dart';
import 'package:starry/core/design/ink_style.dart';
import 'package:flutter/material.dart';
import 'package:starry/core/theme/today_theme.dart';

class CallControl extends StatelessWidget {
  const CallControl(this.icon, this.label, this.onTap,
      {this.active = false, super.key});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final compact = MediaQuery.sizeOf(context).height < 740 ||
        MediaQuery.sizeOf(context).width < 350;
    final size = compact ? 60.0 : 78.0;
    return Expanded(
        child: Semantics(
            toggled: active,
            child: Tooltip(
                message: label,
                child: IconFeedback(
                           size: Size.square(size),
                    onTap: onTap,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                          width: size,
                          height: size,
                          decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: active
                                  ? (c.isDark
                                      ? c.primaryBg
                                      : icon == Icons.mic_off_outlined
                                          ? c.primaryBg
                                          : const Color(0xffcee2ff))
                                  : c.isDark
                                      ? c.wash
                                      : const Color(0x88ffffff),
                              border:
                                  Border.all(color: c.cardBorder, width: 1.5)),
                          child: icon != Icons.mic_off_outlined && !c.isDark
                              ? Center(
                                  child: inkArt(
                                      switch (icon) {
                                        Icons.volume_up_outlined =>
                                          'mini-speaker',
                                        Icons.person_add_alt_1_outlined =>
                                          'mini-invite',
                                        _ => 'mini-microphone'
                                      },
                                      size * .49))
                              : Icon(icon,
                                  color: active ? c.primaryFg : c.textPrimary,
                                  size: size * .50)),
                      SizedBox(height: compact ? 6 : 10),
                      Text(label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: compact ? 15 : 18,
                              fontWeight: FontWeight.w500,
                              color: c.textSecondary)),
                    ])))));
  }
}
