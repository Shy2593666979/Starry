import 'dart:ui' as ui;

import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Secondary routes share the Today-Starry dawn glass light & dark visual system.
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

  static const canvas = Color(0xFFE8EDF8);
  static const paper = Color(0xCCFFFFFF);
  static const accent = Color(0xFF224B76);
  static const danger = Color(0xFFE54E50);
  static const ink = Color(0xFF0F1D36);
  static const muted = Color(0xFF475E7B);
  static const line = Color(0x16224B76);
  static const softApricot = Color(0x14224B76);
  static const chipText = Color(0xFF0F1D36);
  static const chipSelectedBg = Color(0xFF224B76);
  static const chipSelectedBorder = Color(0xFF224B76);
  static const altButtonBg = Color(0xD9FFFFFF);
  static const playerBg = Color(0xCCFFFFFF);
  static const waveBar = Color(0xFF224B76);
  static const chevron = Color(0xFF475E7B);
  static const switchOff = Color(0x26224B76);
  static const progressTrack = Color(0x1A224B76);
  static const fieldText = Color(0xFF0F1D36);
  static const searchHint = Color(0xFF475E7B);

  static const h1Style = TextStyle(
    fontSize: 30,
    height: 1.28,
    letterSpacing: -0.3,
    fontWeight: FontWeight.w600,
    color: ink,
  );
  static const h2Style = TextStyle(
    fontSize: 19,
    height: 1.32,
    fontWeight: FontWeight.w600,
    color: ink,
  );
  static const h3Style = TextStyle(
    fontSize: 17,
    height: 1.35,
    fontWeight: FontWeight.w600,
    color: ink,
  );
  static const rowTitleStyle = TextStyle(
    fontSize: 17,
    height: 1.35,
    fontWeight: FontWeight.w600,
    color: ink,
  );
  static const rowValueStyle = TextStyle(
    fontSize: 17,
    height: 1.35,
    fontWeight: FontWeight.w500,
    color: muted,
  );
  static const smallStyle = TextStyle(
    fontSize: 15,
    height: 1.4,
    fontWeight: FontWeight.w400,
    color: muted,
  );
  static const labelStyle = TextStyle(
    fontSize: 13,
    height: 1.4,
    fontWeight: FontWeight.w400,
    color: muted,
  );
  static const paragraphStyle = TextStyle(
    fontSize: 15,
    height: 1.65,
    fontWeight: FontWeight.w400,
    color: muted,
  );
  static const emStyle = TextStyle(
    fontSize: 15,
    height: 1.4,
    fontWeight: FontWeight.w500,
    color: ink,
  );
  static const buttonTextStyle = TextStyle(
    fontSize: 14,
    height: 1.3,
    fontWeight: FontWeight.w400,
  );

  static const overlay = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
  );

  static const buttonGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF285585), Color(0xFF1E446D)],
  );

  static const cardShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x0F224B76),
      blurRadius: 16,
      offset: Offset(0, 5),
    ),
  ];
  static const buttonShadow = <BoxShadow>[];

  static const wash = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFB8DCFD), Color(0xFFE8EDF8), Color(0xFFFEEDE3)],
      stops: [0.0, 0.61, 1.0],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final c = TodayColors.of(context);
    final family = base.textTheme.bodyMedium?.fontFamily;
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide.none,
    );
    final theme = base.copyWith(
      scaffoldBackgroundColor: Colors.transparent,
      dividerColor: c.divider,
      colorScheme: base.colorScheme.copyWith(
        primary: c.primaryBg,
        onPrimary: c.primaryFg,
        onSurface: c.textPrimary,
        surface: c.solidSurface,
        outlineVariant: c.divider,
      ),
      textTheme: base.textTheme
          .copyWith(
            headlineMedium: h1Style.copyWith(color: c.textPrimary),
            headlineSmall: h2Style.copyWith(color: c.textPrimary),
            titleLarge: h1Style.copyWith(color: c.textPrimary),
            titleMedium: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: c.textPrimary),
            titleSmall: h3Style.copyWith(color: c.textPrimary),
            bodyLarge: TextStyle(
                fontSize: 15,
                height: 1.5,
                fontWeight: FontWeight.w400,
                color: c.textPrimary),
            bodyMedium: TextStyle(
                fontSize: 15,
                height: 1.5,
                fontWeight: FontWeight.w400,
                color: c.textPrimary),
            bodySmall: smallStyle.copyWith(color: c.textSecondary),
            labelLarge: buttonTextStyle.copyWith(color: c.textPrimary),
            labelMedium: labelStyle.copyWith(color: c.textSecondary),
          )
          .apply(fontFamily: family),
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: Colors.transparent,
        foregroundColor: c.textPrimary,
        centerTitle: true,
        toolbarHeight: 58,
        systemOverlayStyle: c.systemOverlayStyle,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: c.textPrimary, size: 22),
        actionsIconTheme: IconThemeData(color: c.textPrimary, size: 21),
        titleTextStyle: TextStyle(
          fontFamily: family,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: c.textPrimary,
        ),
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: c.cardPrimary,
        border: border,
        enabledBorder: border.copyWith(
          borderSide: BorderSide(color: c.cardBorder),
        ),
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: c.primaryBg.withValues(alpha: 0.45)),
        ),
        hintStyle: TextStyle(
            fontSize: 16, fontWeight: FontWeight.w400, color: c.textSecondary),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: const StadiumBorder(),
          minimumSize: const Size(0, 54),
          foregroundColor: c.primaryFg,
          backgroundColor: c.primaryBg,
          textStyle: TextStyle(
            fontFamily: family,
            fontSize: 17.5,
            fontWeight: FontWeight.w600,
          ),
          elevation: 0,
          shadowColor: Colors.transparent,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.textPrimary,
          textStyle: buttonTextStyle.copyWith(
              color: c.textPrimary, fontFamily: family),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? c.toggleOn : c.soft,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
        trackOutlineWidth: WidgetStateProperty.all(0),
      ),
      dividerTheme: DividerThemeData(
        color: c.divider,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: base.listTileTheme.copyWith(
        iconColor: c.textSecondary,
        textColor: c.textPrimary,
        minTileHeight: 60,
        titleTextStyle:
            rowTitleStyle.copyWith(fontFamily: family, color: c.textPrimary),
        subtitleTextStyle:
            smallStyle.copyWith(fontFamily: family, color: c.textSecondary),
        leadingAndTrailingTextStyle:
            rowValueStyle.copyWith(fontFamily: family, color: c.textSecondary),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: c.tabUnselectedBg,
        selectedColor: c.primaryBg,
        labelStyle: TextStyle(
            fontSize: 13, fontWeight: FontWeight.w500, color: c.textPrimary),
        shape: const StadiumBorder(),
        side: BorderSide(color: c.cardBorder),
        showCheckmark: false,
      ),
    );
    final overlayStyle = darkHeader
        ? c.systemOverlayStyle.copyWith(
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
          )
        : c.systemOverlayStyle;
    return Theme(
      data: theme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle,
        child: DecoratedBox(
          decoration: BoxDecoration(
              gradient: backgroundGradient ?? c.backdropGradient,
              image: c.isDark || backgroundGradient != null
                  ? null
                  : inkPaperTexture),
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

class ApricotPanel extends StatelessWidget {
  const ApricotPanel({
    super.key,
    required this.child,
    this.featured = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    this.radius = 23,
    this.onTap,
  });

  final Widget child;
  final bool featured;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final content = Padding(padding: padding, child: child);
    final borderRadius = BorderRadius.circular(radius);
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        enabled: c.isDark,
        filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.cardPrimary,
            image: c.isDark ? null : inkPaperTexture,
            borderRadius: borderRadius,
            border: Border.all(color: c.cardBorder, width: 1),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: borderRadius,
            clipBehavior: Clip.antiAlias,
            child:
                onTap == null ? content : InkWell(onTap: onTap, child: content),
          ),
        ),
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
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.buttonBg,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: iconSize, color: c.textPrimary),
    );
  }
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
    final c = TodayColors.of(context);
    final badge = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: enabled ? c.primaryBg : c.buttonBg,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Icon(
        playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
        color: enabled ? c.primaryFg : c.textSecondary,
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
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return SizedBox(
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
                    color: c.textPrimary,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ApricotRow extends StatelessWidget {
  const ApricotRow({
    required this.title,
    this.subtitle,
    this.titleStyle,
    this.subtitleStyle,
    this.subtitleLines = 2,
    this.trailingText,
    this.leading,
    this.trailing,
    this.showChevron = true,
    this.showDivider = true,
    this.minHeight = 58,
    this.verticalPadding = 13,
    this.onTap,
    super.key,
  });

  final String title;
  final String? subtitle;
  final TextStyle? titleStyle, subtitleStyle;
  final int subtitleLines;
  final String? trailingText;
  final Widget? leading;
  final Widget? trailing;
  final bool showChevron;
  final bool showDivider;
  final double minHeight, verticalPadding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final row = Container(
      constraints: BoxConstraints(minHeight: minHeight),
      padding: EdgeInsets.symmetric(vertical: verticalPadding),
      decoration: showDivider
          ? BoxDecoration(
              border: Border(bottom: BorderSide(color: c.divider)),
            )
          : null,
      child: Row(
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 11),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title,
                    style: titleStyle ??
                        ApricotScaffold.rowTitleStyle
                            .copyWith(color: c.textPrimary)),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    maxLines: subtitleLines,
                    overflow: TextOverflow.ellipsis,
                    style: subtitleStyle ??
                        ApricotScaffold.smallStyle
                            .copyWith(color: c.textSecondary),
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
                style: ApricotScaffold.rowValueStyle
                    .copyWith(color: c.textSecondary),
              ),
            ),
          ],
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing!,
          ],
          if (showChevron && trailing == null) ...[
            const SizedBox(width: 6),
            TodayIcon(
              TodaySymbol.chevronRight,
              size: 21,
              color: c.textPrimary,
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
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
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
    final c = TodayColors.of(context);
    final child = Material(
      color: selected ? c.primaryBg : c.tabUnselectedBg,
      shape: StadiumBorder(
        side: selected
            ? BorderSide.none
            : BorderSide(color: c.cardBorder, width: 1),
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
              fontSize: 15,
              height: 1.3,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? c.primaryFg : c.textPrimary,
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
    this.leading,
    this.onAction,
    this.top = 18,
    this.bottom = 10,
    super.key,
  });

  final String title;
  final Widget? leading;
  final String? action;
  final VoidCallback? onAction;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: bottom),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 8)],
          Expanded(
              child: Text(title,
                  style: TextStyle(
                    fontSize: 18,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ))),
          if (action != null)
            GestureDetector(
              onTap: onAction,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  action!,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    color: c.textSecondary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ApricotLabel extends StatelessWidget {
  const ApricotLabel(
    this.text, {
    this.top = 20,
    this.bottom = 9,
    super.key,
  });

  final String text;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(3, top, 3, bottom),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 19,
          height: 1.35,
          fontWeight: FontWeight.w600,
          color: c.textPrimary,
        ),
      ),
    );
  }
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
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Material(
      color: c.cardPrimary,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.cardBorder),
      ),
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label,
                style: ApricotScaffold.labelStyle
                    .copyWith(color: c.textSecondary)),
            const SizedBox(height: 6),
            child,
          ],
        ),
      ),
    );
  }
}

class ApricotFooter extends StatelessWidget {
  const ApricotFooter({required this.child, this.bottom = 14, super.key});

  final double bottom;

  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, bottom),
          child: child,
        ),
      );
}

class ApricotAltButton extends StatelessWidget {
  const ApricotAltButton({
    required this.label,
    this.onPressed,
    this.height = 54,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: c.buttonBg,
        foregroundColor: c.buttonFg,
        minimumSize: Size(0, height),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        side: BorderSide(color: c.cardBorder, width: 1),
        shape: const StadiumBorder(),
        textStyle: Theme.of(context)
            .textTheme
            .labelLarge
            ?.copyWith(fontSize: 17.5, fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    );
  }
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
              child: SizedBox.square(
                dimension: size,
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
    final c = TodayColors.of(context);
    if (checkmark) {
      return Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: selected ? c.primaryBg : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected
                ? c.primaryBg
                : c.textSecondary.withValues(alpha: 0.45),
            width: 1.5,
          ),
        ),
        alignment: Alignment.center,
        child: selected
            ? Icon(Icons.check_rounded, size: 15, color: c.primaryFg)
            : null,
      );
    }
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color:
              selected ? c.primaryBg : c.textSecondary.withValues(alpha: 0.45),
          width: 1.6,
        ),
      ),
      alignment: Alignment.center,
      child: selected
          ? Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: c.primaryBg,
                shape: BoxShape.circle,
              ),
            )
          : null,
    );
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
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (final tab in tabs)
            Padding(
              padding: const EdgeInsets.only(right: 7),
              child: Semantics(
                button: true,
                selected: tab.value == selected,
                child: Material(
                  color:
                      tab.value == selected ? c.primaryBg : c.tabUnselectedBg,
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onSelected(tab.value),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      child: Text(
                        tab.label,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: tab.value == selected
                              ? c.primaryFg
                              : c.textPrimary,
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
}
