import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';

Future<bool?> showStarryConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = '取消',
  bool destructive = false,
  bool compact = false,
}) =>
    showDialog<bool>(
        context: context,
        barrierColor: compact ? Colors.black26 : const Color(0x73000000),
        builder: (_) => StarryConfirmDialog(
            title: title,
            compact: compact,
            message: message,
            confirmLabel: confirmLabel,
            cancelLabel: cancelLabel,
            destructive: destructive));

/// Shared confirmation layout; dismissal never confirms the operation.
class StarryConfirmDialog extends StatelessWidget {
  const StarryConfirmDialog(
      {required this.title,
      required this.message,
      required this.confirmLabel,
      this.cancelLabel = '取消',
      this.destructive = false,
      this.compact = false,
      super.key});
  final String title, message, confirmLabel, cancelLabel;
  final bool destructive, compact;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final accent =
        destructive ? Color.lerp(c.danger, Colors.black, .22)! : c.primaryBg;
    final accentFg = destructive ? Colors.white : c.primaryFg;
    final shape = const StadiumBorder();
    final labelStyle = Theme.of(context)
        .textTheme
        .labelLarge
        ?.copyWith(fontSize: compact ? 20 : 17, fontWeight: FontWeight.w700);
    return Dialog(
        backgroundColor: c.solidSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding:
            EdgeInsets.symmetric(horizontal: compact ? 14 : 20, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: DecoratedBox(
            decoration: BoxDecoration(image: c.isDark ? null : inkPaperTexture),
            child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: compact ? 364 : 350),
                child: SingleChildScrollView(
                    padding: compact
                        ? const EdgeInsets.fromLTRB(16, 30, 16, 20)
                        : const EdgeInsets.fromLTRB(22, 24, 22, 22),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: compact ? 25 : 21,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary)),
                      const SizedBox(height: 10),
                      Text(message,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: compact ? 18.5 : 16,
                              fontWeight: compact ? FontWeight.w500 : null,
                              height: compact ? 1.48 : 1.55,
                              color: c.isDark
                                  ? c.textSecondary
                                  : const Color(0xFF263E5E))),
                      const SizedBox(height: 22),
                      Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                                flex: 1,
                                child: TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, false),
                                    style: TextButton.styleFrom(
                                        backgroundColor: c.buttonBg,
                                        foregroundColor: c.buttonFg,
                                        minimumSize: const Size(0, 48),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 12),
                                        shape: shape,
                                        side: BorderSide(color: c.divider),
                                        textStyle: labelStyle),
                                    child: Text(cancelLabel,
                                        textAlign: TextAlign.center))),
                            const SizedBox(width: 12),
                            Expanded(
                                flex: confirmLabel.length > 4 ? 2 : 1,
                                child: FilledButton(
                                    onPressed: () =>
                                        Navigator.pop(context, true),
                                    style: FilledButton.styleFrom(
                                        backgroundColor: accent,
                                        foregroundColor: accentFg,
                                        minimumSize: const Size(0, 48),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 12),
                                        shape: shape,
                                        textStyle: labelStyle),
                                    child: Text(confirmLabel,
                                        textAlign: TextAlign.center))),
                          ]),
                    ])))));
  }
}
