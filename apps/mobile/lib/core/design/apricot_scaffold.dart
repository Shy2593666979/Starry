import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Secondary routes use the exact Scheme B ("暖杏柔和") visual system:
/// radial-gradient(ellipse 120% 44% at 91% -3%, #ffdbc1, transparent), #f9f4ed.
class ApricotScaffold extends StatelessWidget {
  const ApricotScaffold({
    super.key,
    required this.body,
    this.darkHeader = false,
    this.backgroundGradient,
    this.appBar,
    this.bottomNavigationBar,
    this.floatingActionButton,
  });

  final Widget body;
  final bool darkHeader;
  final Gradient? backgroundGradient;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar, floatingActionButton;

  static const canvas = Color(0xFFF9F4ED);
  static const paper = Color(0xFFFFFEFA);
  static const accent = Color(0xFFD65C36);
  static const danger = Color(0xFFC54C36);
  static const ink = Color(0xFF261E1A);
  static const muted = Color(0xFF88786E);
  static const line = Color(0xFFEFE6DD);
  static const softApricot = Color(0xFFFBE6D7);
  static const chipText = Color(0xFF685A50);
  static const chipSelectedBg = Color(0xFFFFE3CF);
  static const chipSelectedBorder = Color(0xFFEC9F79);
  static const altButtonBg = Color(0xFFF9E9DE);
  static const playerBg = Color(0xFFFFF1E7);
  static const waveBar = Color(0xFFE88056);
  static const chevron = Color(0xFF97897E);
  static const switchOff = Color(0xFFE6DFD9);
  static const progressTrack = Color(0xFFE9DED2);
  static const fieldText = Color(0xFF312420);
  static const searchHint = Color(0xFF908278);

  static const h1Style = TextStyle(
    fontSize: 26,
    height: 1.33,
    letterSpacing: -0.6,
    fontWeight: FontWeight.w600,
    color: ink,
  );
  static const h2Style = TextStyle(
    fontSize: 19,
    height: 1.35,
    fontWeight: FontWeight.w600,
    color: ink,
  );
  static const h3Style = TextStyle(
    fontSize: 16,
    height: 1.4,
    fontWeight: FontWeight.w500,
    color: ink,
  );
  static const rowTitleStyle = TextStyle(
    fontSize: 15,
    height: 1.4,
    fontWeight: FontWeight.w500,
    color: ink,
  );
  static const rowValueStyle = TextStyle(
    fontSize: 14,
    height: 1.4,
    fontWeight: FontWeight.w400,
    color: muted,
  );
  static const smallStyle = TextStyle(
    fontSize: 13,
    height: 1.45,
    fontWeight: FontWeight.w400,
    color: muted,
  );
  static const labelStyle = TextStyle(
    fontSize: 13,
    height: 1.4,
    fontWeight: FontWeight.w500,
    color: muted,
  );
  static const paragraphStyle = TextStyle(
    fontSize: 14,
    height: 1.8,
    fontWeight: FontWeight.w400,
    color: muted,
  );
  static const emStyle = TextStyle(
    fontSize: 14,
    height: 1.4,
    fontWeight: FontWeight.w500,
    color: accent,
  );
  static const buttonTextStyle = TextStyle(
    fontSize: 15,
    height: 1.3,
    fontWeight: FontWeight.w500,
  );

  static const overlay = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: canvas,
    systemNavigationBarIconBrightness: Brightness.dark,
  );

  static const buttonGradient = LinearGradient(
    begin: Alignment(-0.96, -0.26),
    end: Alignment(0.96, 0.26),
    colors: [Color(0xFFF1814E), Color(0xFFD8542F)],
  );

  static const cardShadow = [
    BoxShadow(
      color: Color(0x0686400D),
      blurRadius: 14,
      offset: Offset(0, 3),
    ),
  ];

  static const buttonShadow = [
    BoxShadow(
      color: Color(0x25D65C36),
      blurRadius: 14,
      offset: Offset(0, 5),
    ),
  ];

  static const wash = BoxDecoration(
    color: canvas,
    gradient: RadialGradient(
      center: Alignment(0.82, -1.06),
      radius: 1.07,
      colors: [Color(0xFFFFDBC1), canvas],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final family = base.textTheme.bodyMedium?.fontFamily;
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide.none,
    );
    final theme = base.copyWith(
      scaffoldBackgroundColor: canvas,
      dividerColor: line,
      colorScheme: base.colorScheme.copyWith(
        primary: accent,
        onPrimary: Colors.white,
        onSurface: ink,
        surface: paper,
        outlineVariant: line,
      ),
      textTheme: base.textTheme.copyWith(
        headlineMedium: h1Style,
        headlineSmall: h2Style,
        titleLarge: h1Style,
        titleMedium: const TextStyle(
            fontSize: 17, fontWeight: FontWeight.w500, color: ink),
        titleSmall: h3Style,
        bodyLarge: const TextStyle(
            fontSize: 15, height: 1.5, fontWeight: FontWeight.w400, color: ink),
        bodyMedium: const TextStyle(
            fontSize: 15, height: 1.5, fontWeight: FontWeight.w400, color: ink),
        bodySmall: smallStyle,
        labelLarge: buttonTextStyle.copyWith(color: ink),
        labelMedium: labelStyle,
      ).apply(fontFamily: family),
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: Colors.transparent,
        foregroundColor: ink,
        centerTitle: true,
        toolbarHeight: 52,
        systemOverlayStyle: overlay,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: ink, size: 22),
        actionsIconTheme: const IconThemeData(color: accent, size: 21),
        titleTextStyle: TextStyle(
          fontFamily: family,
          fontSize: 17,
          fontWeight: FontWeight.w500,
          color: ink,
        ),
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: Colors.white,
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: const BorderSide(color: chipSelectedBorder),
        ),
        hintStyle: const TextStyle(fontSize: 14, color: searchHint),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: const StadiumBorder(),
          minimumSize: const Size(0, 51),
          foregroundColor: Colors.white,
          backgroundColor: accent,
          textStyle: buttonTextStyle.copyWith(fontFamily: family),
          elevation: 0,
          shadowColor: Colors.transparent,
        ).copyWith(
          backgroundBuilder: (context, states, child) =>
              states.contains(WidgetState.disabled)
                  ? (child ?? const SizedBox.shrink())
                  : DecoratedBox(
                      decoration: const BoxDecoration(
                        borderRadius: BorderRadius.all(Radius.circular(30)),
                        gradient: buttonGradient,
                        boxShadow: buttonShadow,
                      ),
                      child: child,
                    ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accent,
          textStyle: emStyle.copyWith(fontFamily: family),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? accent : switchOff,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
        trackOutlineWidth: WidgetStateProperty.all(0),
      ),
      dividerTheme: const DividerThemeData(
        color: line,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: base.listTileTheme.copyWith(
        iconColor: muted,
        textColor: ink,
        minTileHeight: 56,
        titleTextStyle: rowTitleStyle,
        subtitleTextStyle: smallStyle,
        leadingAndTrailingTextStyle: rowValueStyle,
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: Colors.white,
        selectedColor: chipSelectedBg,
        labelStyle: const TextStyle(fontSize: 13, color: chipText),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        side: BorderSide.none,
        showCheckmark: false,
      ),
    );
    return Theme(
      data: theme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: darkHeader
            ? overlay.copyWith(
                statusBarIconBrightness: Brightness.light,
                statusBarBrightness: Brightness.dark,
              )
            : overlay,
        child: CustomPaint(
          painter: backgroundGradient == null
              ? const _ApricotWashPainter()
              : _GradientPainter(backgroundGradient!),
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: appBar,
            body: body,
            bottomNavigationBar: bottomNavigationBar,
            floatingActionButton: floatingActionButton,
          ),
        ),
      ),
    );
  }
}

class _GradientPainter extends CustomPainter {
  const _GradientPainter(this.gradient);
  final Gradient gradient;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRect(bounds, Paint()..shader = gradient.createShader(bounds));
  }

  @override
  bool shouldRepaint(_GradientPainter oldDelegate) =>
      gradient != oldDelegate.gradient;
}

/// Paints CSS: radial-gradient(ellipse 120% 44% at 91% -3%, #ffdbc1, transparent), #f9f4ed.
class _ApricotWashPainter extends CustomPainter {
  const _ApricotWashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = ApricotScaffold.canvas,
    );
    if (size.width <= 0 || size.height <= 0) return;
    final cx = size.width * 0.91;
    final cy = -size.height * 0.03;
    final rx = size.width * 1.20;
    final ry = size.height * 0.44;
    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(1.0, ry / rx);
    final shader = ui.Gradient.radial(
      Offset.zero,
      rx,
      const [Color(0xFFFFDBC1), Color(0x00FFDBC1)],
      const [0.0, 1.0],
    );
    canvas.drawCircle(Offset.zero, rx, Paint()..shader = shader);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class ApricotPanel extends StatelessWidget {
  const ApricotPanel({
    super.key,
    required this.child,
    this.featured = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    this.radius = 21,
    this.onTap,
  });

  final Widget child;
  final bool featured;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: featured ? null : ApricotScaffold.paper,
        borderRadius: BorderRadius.circular(radius),
        gradient: featured
            ? const LinearGradient(
                begin: Alignment(-0.53, -0.85),
                end: Alignment(0.53, 0.85),
                colors: [Color(0xEDFFFEFA), Color(0xFFFFF0E2)],
              )
            : null,
        boxShadow: ApricotScaffold.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: onTap == null ? content : InkWell(onTap: onTap, child: content),
      ),
    );
  }
}

class ApricotCircleIcon extends StatelessWidget {
  const ApricotCircleIcon(
    this.icon, {
    this.size = 42,
    this.iconSize = 21,
    super.key,
  });

  final IconData icon;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          color: ApricotScaffold.softApricot,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: iconSize, color: ApricotScaffold.accent),
      );
}

class ApricotPlayBadge extends StatelessWidget {
  const ApricotPlayBadge({
    this.playing = false,
    this.enabled = true,
    this.size = 34,
    this.onTap,
    super.key,
  });

  final bool playing;
  final bool enabled;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: enabled ? ApricotScaffold.accent : ApricotScaffold.muted,
        shape: BoxShape.circle,
        boxShadow: enabled
            ? const [
                BoxShadow(
                  color: Color(0x30DF714B),
                  blurRadius: 6,
                  offset: Offset(0, 3),
                ),
              ]
            : null,
      ),
      alignment: Alignment.center,
      child: Icon(
        playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
        color: Colors.white,
        size: size * 0.56,
      ),
    );
    if (onTap == null) return badge;
    return GestureDetector(
      onTap: enabled ? onTap : null,
      behavior: HitTestBehavior.opaque,
      child: badge,
    );
  }
}

class ApricotWaveform extends StatelessWidget {
  const ApricotWaveform({
    this.barCount = 24,
    this.height = 30,
    super.key,
  });

  final int barCount;
  final double height;

  static const _pattern = <double>[
    6,
    14,
    18,
    9,
    11,
    22,
    27,
    19,
    12,
    9,
    18,
    11,
    15,
    24,
    13,
    7,
    16,
    21,
    10,
    14,
    23,
    16,
    9,
    12,
    19,
    11,
    7,
    15,
    22,
    14,
    8,
    11,
  ];

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < barCount; i++)
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1.5),
                  child: Container(
                    width: 3,
                    height: (_pattern[i % _pattern.length] / 30 * height)
                        .clamp(4.0, height),
                    decoration: BoxDecoration(
                      color: ApricotScaffold.waveBar,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

class ApricotRow extends StatelessWidget {
  const ApricotRow({
    required this.title,
    this.subtitle,
    this.trailingText,
    this.leading,
    this.trailing,
    this.showChevron = true,
    this.showDivider = true,
    this.minHeight = 56,
    this.onTap,
    super.key,
  });

  final String title;
  final String? subtitle;
  final String? trailingText;
  final Widget? leading;
  final Widget? trailing;
  final bool showChevron;
  final bool showDivider;
  final double minHeight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      constraints: BoxConstraints(minHeight: minHeight),
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: showDivider
          ? const BoxDecoration(
              border: Border(bottom: BorderSide(color: ApricotScaffold.line)),
            )
          : null,
      child: Row(
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: ApricotScaffold.rowTitleStyle),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ApricotScaffold.smallStyle,
                  ),
                ],
              ],
            ),
          ),
          if (trailingText != null && trailingText!.isNotEmpty) ...[
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: Text(
                trailingText!,
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ApricotScaffold.rowValueStyle,
              ),
            ),
          ],
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing!,
          ],
          if (showChevron && trailing == null) ...[
            const SizedBox(width: 6),
            const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: ApricotScaffold.chevron,
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(onTap: onTap, child: row);
  }
}

class ApricotChip extends StatelessWidget {
  const ApricotChip({
    required this.label,
    this.selected = false,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    this.center = false,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final child = Material(
      color: selected ? ApricotScaffold.chipSelectedBg : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: selected
            ? const BorderSide(color: ApricotScaffold.chipSelectedBorder)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: Text(
            label,
            textAlign: center ? TextAlign.center : TextAlign.start,
            style: TextStyle(
              fontSize: 13,
              height: 1.35,
              fontWeight: FontWeight.w400,
              color:
                  selected ? ApricotScaffold.accent : ApricotScaffold.chipText,
            ),
          ),
        ),
      ),
    );
    return Semantics(button: onTap != null, selected: selected, child: child);
  }
}

class ApricotSplitHeader extends StatelessWidget {
  const ApricotSplitHeader(
    this.title, {
    this.action,
    this.onAction,
    this.top = 20,
    this.bottom = 12,
    super.key,
  });

  final String title;
  final String? action;
  final VoidCallback? onAction;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top, bottom: bottom),
        child: Row(
          children: [
            Expanded(child: Text(title, style: ApricotScaffold.h3Style)),
            if (action != null)
              GestureDetector(
                onTap: onAction,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    action!,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: ApricotScaffold.accent,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

class ApricotLabel extends StatelessWidget {
  const ApricotLabel(
    this.text, {
    this.top = 22,
    this.bottom = 8,
    super.key,
  });

  final String text;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top, bottom: bottom),
        child: Text(text, style: ApricotScaffold.labelStyle),
      );
}

class ApricotFieldBox extends StatelessWidget {
  const ApricotFieldBox({
    required this.label,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(17, 14, 17, 14),
    super.key,
  });

  final String label;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: ApricotScaffold.smallStyle),
              const SizedBox(height: 6),
              child,
            ],
          ),
        ),
      );
}

class ApricotFooter extends StatelessWidget {
  const ApricotFooter({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0.0, 0.24],
            colors: [Color(0x00F9F4ED), ApricotScaffold.canvas],
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
            child: child,
          ),
        ),
      );
}

class ApricotAltButton extends StatelessWidget {
  const ApricotAltButton({
    required this.label,
    this.onPressed,
    this.height = 51,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final double height;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: ApricotScaffold.altButtonBg,
          foregroundColor: ApricotScaffold.accent,
          minimumSize: Size(0, height),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: const StadiumBorder(),
          textStyle: ApricotScaffold.buttonTextStyle,
        ),
        child: Text(label),
      );
}

class ApricotAvatarStack extends StatelessWidget {
  const ApricotAvatarStack({
    required this.avatars,
    this.size = 36,
    this.overlap = 8,
    super.key,
  });

  final List<Widget> avatars;
  final double size;
  final double overlap;

  @override
  Widget build(BuildContext context) {
    if (avatars.isEmpty) return const SizedBox.shrink();
    final step = size - overlap;
    final totalWidth = size + (avatars.length - 1) * step;
    return SizedBox(
      width: totalWidth,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < avatars.length; i++)
            Positioned(
              left: i * step,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: ClipOval(child: avatars[i]),
              ),
            ),
        ],
      ),
    );
  }
}

class ApricotRadioIndicator extends StatelessWidget {
  const ApricotRadioIndicator({
    required this.selected,
    this.checkmark = false,
    super.key,
  });

  final bool selected;
  final bool checkmark;

  @override
  Widget build(BuildContext context) {
    if (checkmark) {
      return selected
          ? const Icon(Icons.check_rounded,
              size: 18, color: ApricotScaffold.accent)
          : const Icon(Icons.radio_button_unchecked_rounded,
              size: 16, color: ApricotScaffold.muted);
    }
    return selected
        ? const Icon(Icons.circle, size: 12, color: ApricotScaffold.accent)
        : const Icon(Icons.radio_button_unchecked_rounded,
            size: 15, color: ApricotScaffold.muted);
  }
}

class ApricotTabs extends StatelessWidget {
  const ApricotTabs({
    required this.tabs,
    required this.selected,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
    super.key,
  });

  final List<({int value, String label})> tabs;
  final int selected;
  final ValueChanged<int> onSelected;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: padding,
        child: Row(
          children: [
            for (final tab in tabs)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Semantics(
                  button: true,
                  selected: tab.value == selected,
                  child: Material(
                    color: tab.value == selected
                        ? ApricotScaffold.accent
                        : Colors.transparent,
                    shape: const StadiumBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => onSelected(tab.value),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 7),
                        child: Text(
                          tab.label,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: tab.value == selected
                                ? Colors.white
                                : ApricotScaffold.muted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}
