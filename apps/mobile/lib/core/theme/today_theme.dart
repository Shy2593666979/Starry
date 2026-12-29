import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// App-wide theme mode controller (defaults to following system light/dark).
class StarryThemeController extends ValueNotifier<ThemeMode> {
  StarryThemeController([super.value = ThemeMode.system]);

  static final instance = StarryThemeController();
}

/// Exact Today-Starry light & dark design tokens matching `design/today-starry`.
@immutable
class TodayColors extends ThemeExtension<TodayColors> {
  const TodayColors({
    required this.brightness,
    required this.dawnStart,
    required this.dawnMiddle,
    required this.dawnEnd,
    required this.textPrimary,
    required this.textSecondary,
    this.mainInk = const Color(0xE6000000),
    this.subInk = const Color(0xB3000000),
    this.navInk = const Color(0xBF000000),
    required this.cardPrimary,
    required this.cardBorder,
    required this.glassSurface,
    required this.navSelected,
    required this.navSelectedInk,
    required this.buttonBg,
    required this.buttonFg,
    required this.primaryBg,
    required this.primaryFg,
    required this.tabUnselectedBg,
    required this.divider,
    required this.bubbleUser,
    required this.bubbleAgent,
    required this.bubbleText,
    required this.online,
    required this.avatarBg,
    required this.solidSurface,
    this.wash = const Color(0x6BFFFFFF),
    this.soft = const Color(0x0F000000),
    this.paper = const Color(0xFFF4F7FC),
    this.accent = const Color(0xFF226692),
    this.danger = const Color(0xFFD3453C),
    this.toggleOn = const Color(0xFF34B673),
    this.callRed = const Color(0xFFE54E50),
    this.callGreen = const Color(0xFF51BC4D),
    this.progressFill = const Color(0xFF22568D),
    this.unreadRed = const Color(0xFFF23846),
    this.tagBg = const Color(0xFFD9E8FA),
    this.tagFg = const Color(0xFF224B76),
    this.timePillBg = const Color(0xFFD7E9F9),
  });

  final Brightness brightness;
  final Color dawnStart;
  final Color dawnMiddle;
  final Color dawnEnd;
  final Color textPrimary;
  final Color textSecondary;
  final Color mainInk;
  final Color subInk;
  final Color navInk;
  final Color cardPrimary;
  final Color cardBorder;
  final Color glassSurface;
  final Color navSelected;
  final Color navSelectedInk;
  final Color buttonBg;
  final Color buttonFg;
  final Color primaryBg;
  final Color primaryFg;
  final Color tabUnselectedBg;
  final Color divider;
  final Color bubbleUser;
  final Color bubbleAgent;
  final Color bubbleText;
  final Color online;
  final Color avatarBg;
  final Color solidSurface;
  final Color wash;
  final Color soft;
  final Color paper;
  final Color accent;
  final Color danger;
  final Color toggleOn;
  final Color callRed;
  final Color callGreen;
  final Color progressFill;
  final Color unreadRed;
  final Color tagBg;
  final Color tagFg;
  final Color timePillBg;

  bool get isDark => brightness == Brightness.dark;

  static const light = TodayColors(
    brightness: Brightness.light,
    dawnStart: Color(0xFFB8DCFD),
    dawnMiddle: Color(0xFFE8EDF8),
    dawnEnd: Color(0xFFFEEDE3),
    textPrimary: Color(0xFF0F1D36),
    textSecondary: Color(0xFF475E7B),
    mainInk: Color(0xFF0F1D36),
    subInk: Color(0xFF475E7B),
    navInk: Color(0xFF22324D),
    cardPrimary: Color(0xA8FFFFFF),
    cardBorder: Color(0xDEFFFFFF),
    glassSurface: Color(0xC8FFFFFF),
    navSelected: Color(0x141E4A7A),
    navSelectedInk: Color(0xFF1E4A7A),
    buttonBg: Color(0xD9FFFFFF),
    buttonFg: Color(0xFF0F1D36),
    primaryBg: Color(0xFF224B76),
    primaryFg: Color(0xFFFFFFFF),
    tabUnselectedBg: Color(0xB8FFFFFF),
    divider: Color(0x19224B76),
    bubbleUser: Color(0xFFA8D4FF),
    bubbleAgent: Color(0xFFF9F9FF),
    bubbleText: Color(0xFF0F1D36),
    online: Color(0xFF20784A),
    avatarBg: Color(0xFFFFF8EF),
    solidSurface: Color(0xFFF6F9FE),
    wash: Color(0x80FFFFFF),
    soft: Color(0x14224B76),
    paper: Color(0xFFF7FAFF),
    accent: Color(0xFF224B76),
    danger: Color(0xFFE54E50),
    toggleOn: Color(0xFF22568D),
    callRed: Color(0xFFE54E50),
    callGreen: Color(0xFF51BC4D),
    progressFill: Color(0xFF22568D),
    unreadRed: Color(0xFFF23846),
    tagBg: Color(0xFFD9E8FA),
    tagFg: Color(0xFF224B76),
    timePillBg: Color(0xFFD7E9F9),
  );

  static const dark = TodayColors(
    brightness: Brightness.dark,
    dawnStart: Color(0xFF121926),
    dawnMiddle: Color(0xFF141826),
    dawnEnd: Color(0xFF1E191E),
    textPrimary: Color(0xF0F2F6FC),
    textSecondary: Color(0xB3C2D2E8),
    mainInk: Color(0xF0F2F6FC),
    subInk: Color(0xB3C2D2E8),
    navInk: Color(0xB3C2D2E8),
    cardPrimary: Color(0x1EFFFFFF),
    cardBorder: Color(0x24FFFFFF),
    glassSurface: Color(0xCC1E2433),
    navSelected: Color(0x263A72AB),
    navSelectedInk: Color(0xFF8CC4FA),
    buttonBg: Color(0x1FFFFFFF),
    buttonFg: Color(0xF0F2F6FC),
    primaryBg: Color(0xFF3A72AB),
    primaryFg: Color(0xFFFFFFFF),
    tabUnselectedBg: Color(0xFF232B3B),
    divider: Color(0x14FFFFFF),
    bubbleUser: Color(0xFF234266),
    bubbleAgent: Color(0x1CFFFFFF),
    bubbleText: Color(0xF0F2F6FC),
    online: Color(0xFF34C759),
    avatarBg: Color(0xFFFFF8EF),
    solidSurface: Color(0xFF1E2433),
    wash: Color(0x16FFFFFF),
    soft: Color(0x18FFFFFF),
    paper: Color(0xFF1E2433),
    accent: Color(0xFF8CC4FA),
    danger: Color(0xFFE54E50),
    toggleOn: Color(0xFF3A72AB),
    callRed: Color(0xFFE54E50),
    callGreen: Color(0xFF51BC4D),
    progressFill: Color(0xFF5B96D4),
    unreadRed: Color(0xFFF23846),
    tagBg: Color(0x333A72AB),
    tagFg: Color(0xFFB3D8FF),
    timePillBg: Color(0x268CC4FA),
  );

  static const chatLight = light;
  static const chatDark = dark;

  TodayColors forChat() => this;

  static TodayColors of(BuildContext context) {
    final ext = Theme.of(context).extension<TodayColors>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  LinearGradient get backdropGradient => isDark
      ? LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [dawnStart, dawnMiddle, dawnEnd],
          stops: const [0, .61, 1])
      : inkPaperGradient;

  SystemUiOverlayStyle get systemOverlayStyle => SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemStatusBarContrastEnforced: false,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      );

  @override
  TodayColors copyWith({
    Brightness? brightness,
    Color? dawnStart,
    Color? dawnMiddle,
    Color? dawnEnd,
    Color? textPrimary,
    Color? textSecondary,
    Color? mainInk,
    Color? subInk,
    Color? navInk,
    Color? cardPrimary,
    Color? cardBorder,
    Color? glassSurface,
    Color? navSelected,
    Color? navSelectedInk,
    Color? buttonBg,
    Color? buttonFg,
    Color? primaryBg,
    Color? primaryFg,
    Color? tabUnselectedBg,
    Color? divider,
    Color? bubbleUser,
    Color? bubbleAgent,
    Color? bubbleText,
    Color? online,
    Color? avatarBg,
    Color? solidSurface,
  }) =>
      TodayColors(
        brightness: brightness ?? this.brightness,
        dawnStart: dawnStart ?? this.dawnStart,
        dawnMiddle: dawnMiddle ?? this.dawnMiddle,
        dawnEnd: dawnEnd ?? this.dawnEnd,
        textPrimary: textPrimary ?? this.textPrimary,
        textSecondary: textSecondary ?? this.textSecondary,
        mainInk: mainInk ?? this.mainInk,
        subInk: subInk ?? this.subInk,
        navInk: navInk ?? this.navInk,
        cardPrimary: cardPrimary ?? this.cardPrimary,
        cardBorder: cardBorder ?? this.cardBorder,
        glassSurface: glassSurface ?? this.glassSurface,
        navSelected: navSelected ?? this.navSelected,
        navSelectedInk: navSelectedInk ?? this.navSelectedInk,
        buttonBg: buttonBg ?? this.buttonBg,
        buttonFg: buttonFg ?? this.buttonFg,
        primaryBg: primaryBg ?? this.primaryBg,
        primaryFg: primaryFg ?? this.primaryFg,
        tabUnselectedBg: tabUnselectedBg ?? this.tabUnselectedBg,
        divider: divider ?? this.divider,
        bubbleUser: bubbleUser ?? this.bubbleUser,
        bubbleAgent: bubbleAgent ?? this.bubbleAgent,
        bubbleText: bubbleText ?? this.bubbleText,
        online: online ?? this.online,
        avatarBg: avatarBg ?? this.avatarBg,
        solidSurface: solidSurface ?? this.solidSurface,
      );

  @override
  TodayColors lerp(ThemeExtension<TodayColors>? other, double t) {
    if (other is! TodayColors) return this;
    return TodayColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      dawnStart: Color.lerp(dawnStart, other.dawnStart, t)!,
      dawnMiddle: Color.lerp(dawnMiddle, other.dawnMiddle, t)!,
      dawnEnd: Color.lerp(dawnEnd, other.dawnEnd, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      mainInk: Color.lerp(mainInk, other.mainInk, t)!,
      subInk: Color.lerp(subInk, other.subInk, t)!,
      navInk: Color.lerp(navInk, other.navInk, t)!,
      cardPrimary: Color.lerp(cardPrimary, other.cardPrimary, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      glassSurface: Color.lerp(glassSurface, other.glassSurface, t)!,
      navSelected: Color.lerp(navSelected, other.navSelected, t)!,
      navSelectedInk: Color.lerp(navSelectedInk, other.navSelectedInk, t)!,
      buttonBg: Color.lerp(buttonBg, other.buttonBg, t)!,
      buttonFg: Color.lerp(buttonFg, other.buttonFg, t)!,
      primaryBg: Color.lerp(primaryBg, other.primaryBg, t)!,
      primaryFg: Color.lerp(primaryFg, other.primaryFg, t)!,
      tabUnselectedBg: Color.lerp(tabUnselectedBg, other.tabUnselectedBg, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      bubbleUser: Color.lerp(bubbleUser, other.bubbleUser, t)!,
      bubbleAgent: Color.lerp(bubbleAgent, other.bubbleAgent, t)!,
      bubbleText: Color.lerp(bubbleText, other.bubbleText, t)!,
      online: Color.lerp(online, other.online, t)!,
      avatarBg: Color.lerp(avatarBg, other.avatarBg, t)!,
      solidSurface: Color.lerp(solidSurface, other.solidSurface, t)!,
      wash: Color.lerp(wash, other.wash, t)!,
      soft: Color.lerp(soft, other.soft, t)!,
      paper: Color.lerp(paper, other.paper, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      toggleOn: Color.lerp(toggleOn, other.toggleOn, t)!,
      callRed: Color.lerp(callRed, other.callRed, t)!,
      callGreen: Color.lerp(callGreen, other.callGreen, t)!,
      progressFill: Color.lerp(progressFill, other.progressFill, t)!,
      unreadRed: Color.lerp(unreadRed, other.unreadRed, t)!,
      tagBg: Color.lerp(tagBg, other.tagBg, t)!,
      tagFg: Color.lerp(tagFg, other.tagFg, t)!,
      timePillBg: Color.lerp(timePillBg, other.timePillBg, t)!,
    );
  }
}

/// Shared backdrop for the main tabs and conversation pages.
const inkPaperGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xffcbe4ff),
      Color(0xffedf1ff),
      Color(0xfffff5ff),
      Color(0xfffff4f8)
    ],
    stops: [
      0,
      .44,
      .7,
      .78
    ]);

const inkPaperTexture = DecorationImage(
  image: AssetImage('assets/ink/paper.png'),
  repeat: ImageRepeat.repeat,
  scale: 2.4,
  opacity: .075,
);

class TodayBackdrop extends StatelessWidget {
  const TodayBackdrop({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: c.systemOverlayStyle,
      child: DecoratedBox(
        decoration: BoxDecoration(
            gradient: c.backdropGradient,
            image: c.isDark ? null : inkPaperTexture),
        child: child,
      ),
    );
  }
}

/// Frosted-glass card surface matching `section, .glass` (radius 23) or `nav, footer` (radius 38).
class TodayGlassCard extends StatelessWidget {
  const TodayGlassCard({
    required this.child,
    this.padding,
    this.margin,
    this.radius = 23,
    this.floatingBar = false,
    this.blur = true,
    this.onTap,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final bool floatingBar;
  final bool blur;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final fill = floatingBar ? c.glassSurface : c.cardPrimary;
    final borderRadius = BorderRadius.circular(radius);
    Widget inner =
        padding == null ? child : Padding(padding: padding!, child: child);
    inner = Material(
      color: Colors.transparent,
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              borderRadius: borderRadius,
              child: inner,
            )
          : inner,
    );
    final decorated = Container(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: borderRadius,
        border: Border.all(color: c.cardBorder, width: 1),
      ),
      child: inner,
    );
    Widget surface = ClipRRect(
      borderRadius: borderRadius,
      child: blur && (floatingBar || c.isDark)
          ? BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: decorated,
            )
          : decorated,
    );
    if (margin != null) {
      surface = Padding(padding: margin!, child: surface);
    }
    return surface;
  }
}

/// Exact Today pill button (`height: 36, borderRadius: 40, padding: horizontal 14, fontSize: 14`).
class TodayPillButton extends StatelessWidget {
  const TodayPillButton({
    required this.label,
    required this.onPressed,
    this.leading,
    this.trailing,
    this.primary = false,
    this.height = 36,
    this.fontSize = 16,
    this.fontWeight,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
    this.onLongPress,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final Widget? leading;
  final Widget? trailing;
  final bool primary;
  final double height;
  final double fontSize;
  final FontWeight? fontWeight;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final bg = primary ? c.primaryBg : c.buttonBg;
    final fg = primary ? c.primaryFg : c.buttonFg;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(40),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(40),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Padding(
            padding: padding,
            child: IconTheme(
              data: IconThemeData(color: fg, size: 17),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (leading != null) ...[
                    leading!,
                    const SizedBox(width: 5),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: fontSize,
                        height: 1.2,
                        fontWeight: fontWeight ??
                            (primary ? FontWeight.w600 : FontWeight.w500),
                        color: fg,
                      ),
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 5),
                    trailing!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Exact Today page header (`height: 74, marginBottom: 8`).
class TodayPageHeader extends StatelessWidget {
  const TodayPageHeader({
    required this.title,
    this.trailing,
    this.titleWidget,
    super.key,
  });

  final String title;
  final Widget? titleWidget;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SizedBox(
        height: 74,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: titleWidget ??
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 24,
                      height: 1.2,
                      letterSpacing: -0.4,
                      fontWeight: FontWeight.w600,
                      color: c.mainInk,
                    ),
                  ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 11),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Exact Today section title row (`.title`: `margin: 13px 3px 8px`, `fontSize: 18`, right `全部 >` 13px).
class TodaySectionHeader extends StatelessWidget {
  const TodaySectionHeader(
    this.title, {
    this.actionLabel,
    this.onAction,
    this.top = 13,
    this.bottom = 8,
    super.key,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 17,
              height: 1.3,
              fontWeight: FontWeight.w600,
              color: c.mainInk,
            ),
          ),
        ),
        if (actionLabel != null)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                actionLabel!,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.3,
                  fontWeight: FontWeight.w400,
                  color: c.mainInk,
                ),
              ),
              TodayIcon(
                TodaySymbol.chevronRight,
                size: 18,
                color: c.mainInk,
              ),
            ],
          ),
      ],
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(3, top, 3, bottom),
      child: onAction == null
          ? row
          : GestureDetector(
              onTap: onAction,
              behavior: HitTestBehavior.opaque,
              child: row,
            ),
    );
  }
}

/// Exact Today unread badge (19x19 circle, primaryBg / primaryFg, 11px).
class TodayBadge extends StatelessWidget {
  const TodayBadge({required this.count, super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final label = count > 99 ? '99+' : '$count';
    return Semantics(
      label: '$count条未读消息',
      child: Container(
        constraints: const BoxConstraints(minWidth: 27, minHeight: 19.5),
        padding: EdgeInsets.symmetric(horizontal: count > 9 ? 6 : 0),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.unreadRed,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14,
            height: 1.1,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

/// All 25 icons from `design/today-starry/index.html` & `screens.js` rendered via exact vector geometry.
enum TodaySymbol {
  home,
  chat,
  chatOutline,
  games,
  community,
  profile,
  plus,
  chevronRight,
  chevronLeft,
  search,
  more,
  voice,
  smile,
  heart,
  star,
  share,
  appearance,
  lock,
  phone,
  eye,
  play,
  check,
  call,
  pin,
  menu,
  calendar,
  doc,
  people,
  groups,
  mic,
  palette,
  settings,
  editBox,
}

class TodayIcon extends StatelessWidget {
  const TodayIcon(
    this.symbol, {
    this.size = 22,
    this.color,
    this.filled = false,
    super.key,
  });

  final TodaySymbol symbol;
  final double size;
  final Color? color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final effective = color ??
        IconTheme.of(context).color ??
        TodayColors.of(context).textPrimary;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _TodayIconPainter(
          symbol: symbol,
          color: effective,
          filled: filled,
        ),
      ),
    );
  }
}

class _TodayIconPainter extends CustomPainter {
  const _TodayIconPainter({
    required this.symbol,
    required this.color,
    required this.filled,
  });

  final TodaySymbol symbol;
  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    final strokeWidth = symbol == TodaySymbol.more ? 3.0 : 1.7;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final cutout = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final cutoutFill = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    switch (symbol) {
      case TodaySymbol.home:
        final house = Path()
          ..moveTo(3, 10)
          ..lineTo(12, 3)
          ..lineTo(21, 10)
          ..lineTo(21, 20)
          ..lineTo(3, 20)
          ..close();
        final door = Path()
          ..moveTo(10, 20)
          ..lineTo(10, 13.5)
          ..lineTo(14, 13.5)
          ..lineTo(14, 20);
        if (filled) {
          canvas.drawPath(house, fillPaint);
          canvas.drawPath(house, stroke);
          canvas.drawPath(door, cutoutFill);
        } else {
          canvas.drawPath(house, stroke);
          canvas.drawPath(door, stroke);
        }

      case TodaySymbol.chatOutline:
      case TodaySymbol.chat:
        final bubble = Path()
          ..moveTo(21, 11)
          ..arcToPoint(
            const Offset(9, 19),
            radius: const Radius.elliptical(9, 8),
            largeArc: false,
            clockwise: true,
          )
          ..lineTo(3, 21)
          ..lineTo(4.6, 16)
          ..arcToPoint(
            const Offset(21, 11),
            radius: const Radius.elliptical(9, 8),
            largeArc: true,
            clockwise: true,
          )
          ..close();
        if (filled) {
          canvas.drawPath(bubble, fillPaint);
          canvas.drawCircle(const Offset(8.5, 11.2), 1.2, cutoutFill);
          canvas.drawCircle(const Offset(12, 11.2), 1.2, cutoutFill);
          canvas.drawCircle(const Offset(15.5, 11.2), 1.2, cutoutFill);
        } else {
          canvas.drawPath(bubble, stroke);
          if (symbol == TodaySymbol.chat) {
            for (final x in [8.5, 12.0, 15.5]) {
              canvas.drawCircle(Offset(x, 11.2), 1, fillPaint);
            }
          }
        }

      case TodaySymbol.games:
        final pad = Path()
          ..moveTo(8, 6)
          ..lineTo(16, 6)
          ..quadraticBezierTo(20, 6, 21, 14)
          ..quadraticBezierTo(22, 22, 15, 16)
          ..lineTo(9, 16)
          ..quadraticBezierTo(2, 22, 3, 14)
          ..quadraticBezierTo(4, 6, 8, 6)
          ..close();
        if (filled) {
          canvas.drawPath(pad, fillPaint);
          canvas.drawLine(const Offset(6.2, 11), const Offset(9.8, 11), cutout);
          canvas.drawLine(const Offset(8, 9.2), const Offset(8, 12.8), cutout);
          canvas.drawCircle(const Offset(15.2, 12), 1.0, cutoutFill);
          canvas.drawCircle(const Offset(17.4, 10), 1.0, cutoutFill);
        } else {
          canvas.drawPath(pad, stroke);
          canvas.drawLine(const Offset(6, 11), const Offset(10, 11), stroke);
          canvas.drawLine(const Offset(8, 9), const Offset(8, 13), stroke);
          canvas.drawLine(const Offset(15, 12), const Offset(15.2, 12), stroke);
          canvas.drawLine(
              const Offset(17.2, 10), const Offset(17.4, 10), stroke);
        }

      case TodaySymbol.community:
        final ring = Path()
          ..moveTo(4, 12)
          ..quadraticBezierTo(-3, 20, 12, 15)
          ..quadraticBezierTo(27, 10, 20, 8);
        if (filled) {
          canvas.drawCircle(const Offset(12, 12), 7.6, fillPaint);
          canvas.drawPath(ring, cutout);
          canvas.drawPath(ring, stroke..strokeWidth = 1.4);
        } else {
          canvas.drawCircle(const Offset(12, 12), 8, stroke);
          canvas.drawPath(ring, stroke);
        }

      case TodaySymbol.profile:
        final body = Path()
          ..moveTo(4, 21)
          ..arcToPoint(
            const Offset(20, 21),
            radius: const Radius.elliptical(8, 7),
            largeArc: false,
            clockwise: true,
          )
          ..close();
        if (filled) {
          canvas.drawCircle(const Offset(12, 7.2), 4.2, fillPaint);
          canvas.drawPath(body, fillPaint);
        } else {
          canvas.drawCircle(const Offset(12, 7), 4, stroke);
          canvas.drawPath(body, stroke);
        }

      case TodaySymbol.plus:
        // M5 12h14m-7-7v14
        canvas.drawLine(const Offset(5, 12), const Offset(19, 12), stroke);
        canvas.drawLine(const Offset(12, 5), const Offset(12, 19), stroke);

      case TodaySymbol.chevronRight:
        // M9 6l6 6-6 6
        final p = Path()
          ..moveTo(9, 6)
          ..lineTo(15, 12)
          ..lineTo(9, 18);
        canvas.drawPath(p, stroke);

      case TodaySymbol.chevronLeft:
        // M15 5l-7 7 7 7
        final p = Path()
          ..moveTo(15, 5)
          ..lineTo(8, 12)
          ..lineTo(15, 19);
        canvas.drawPath(p, stroke);

      case TodaySymbol.search:
        // Circle (10,10,r=7) + M15 15l6 6
        canvas.drawCircle(const Offset(10, 10), 7, stroke);
        canvas.drawLine(const Offset(15, 15), const Offset(21, 21), stroke);

      case TodaySymbol.more:
        // M4 12h.3 m7.5 0h.4 m7.5 0h.3
        canvas.drawLine(const Offset(4, 12), const Offset(4.3, 12), stroke);
        canvas.drawLine(const Offset(11.8, 12), const Offset(12.2, 12), stroke);
        canvas.drawLine(const Offset(19.7, 12), const Offset(20.0, 12), stroke);

      case TodaySymbol.voice:
        // M3 10v4m5-9v14m5-16v18m5-14v10m4-7v4
        canvas.drawLine(const Offset(3, 10), const Offset(3, 14), stroke);
        canvas.drawLine(const Offset(8, 5), const Offset(8, 19), stroke);
        canvas.drawLine(const Offset(13, 3), const Offset(13, 21), stroke);
        canvas.drawLine(const Offset(18, 7), const Offset(18, 17), stroke);
        canvas.drawLine(const Offset(22, 10), const Offset(22, 14), stroke);

      case TodaySymbol.smile:
        // Circle (12,12,r=9) + eyes (8,10), (16,10) + smile M8 15q4 4 8 0
        canvas.drawCircle(const Offset(12, 12), 9, stroke);
        canvas.drawLine(const Offset(8, 10), const Offset(8.1, 10), stroke);
        canvas.drawLine(const Offset(15.9, 10), const Offset(16.0, 10), stroke);
        final mouth = Path()
          ..moveTo(8, 15)
          ..quadraticBezierTo(12, 19, 16, 15);
        canvas.drawPath(mouth, stroke);

      case TodaySymbol.heart:
        // M12 21Q-2 11 4 5q4-4 8 1 4-5 8-1 6 6-8 16Z
        final heart = Path()
          ..moveTo(12, 21)
          ..quadraticBezierTo(-2, 11, 4, 5)
          ..quadraticBezierTo(8, 1, 12, 6)
          ..quadraticBezierTo(16, 1, 20, 5)
          ..quadraticBezierTo(26, 11, 12, 21)
          ..close();
        if (filled) canvas.drawPath(heart, fillPaint);
        canvas.drawPath(heart, stroke);

      case TodaySymbol.star:
        // M12 3l3 6 7 1-5 5 1 7-6-4-6 4 1-7-5-5 7-1Z
        final star = Path()
          ..moveTo(12, 3)
          ..lineTo(15, 9)
          ..lineTo(22, 10)
          ..lineTo(17, 15)
          ..lineTo(18, 22)
          ..lineTo(12, 18)
          ..lineTo(6, 22)
          ..lineTo(7, 15)
          ..lineTo(2, 10)
          ..lineTo(9, 9)
          ..close();
        if (filled) canvas.drawPath(star, fillPaint);
        canvas.drawPath(star, stroke);

      case TodaySymbol.share:
        final arrow = Path()
          ..moveTo(8, 7.5)
          ..lineTo(12, 3.5)
          ..lineTo(16, 7.5);
        canvas.drawPath(arrow, stroke);
        canvas.drawLine(const Offset(12, 3.8), const Offset(12, 15), stroke);
        final tray = Path()
          ..moveTo(5, 13.5)
          ..lineTo(5, 18.5)
          ..quadraticBezierTo(5, 20.5, 7, 20.5)
          ..lineTo(17, 20.5)
          ..quadraticBezierTo(19, 20.5, 19, 18.5)
          ..lineTo(19, 13.5);
        canvas.drawPath(tray, stroke);

      case TodaySymbol.appearance:
        // M5 5h14v14H5ZM9 5v14m6-14v14
        canvas.drawRect(const Rect.fromLTWH(5, 5, 14, 14), stroke);
        canvas.drawLine(const Offset(9, 5), const Offset(9, 19), stroke);
        canvas.drawLine(const Offset(15, 5), const Offset(15, 19), stroke);

      case TodaySymbol.lock:
        final shackle = Path()
          ..moveTo(7.25, 10)
          ..lineTo(7.25, 7)
          ..arcToPoint(const Offset(16.75, 7),
              radius: const Radius.circular(4.75))
          ..lineTo(16.75, 10);
        canvas.drawPath(shackle, stroke);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3.75, 10, 16.5, 12),
            const Radius.circular(2.5),
          ),
          stroke,
        );

      case TodaySymbol.phone:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(5, 2.5, 14, 19),
            const Radius.circular(2.5),
          ),
          stroke,
        );
        canvas.drawLine(const Offset(11.1, 18), const Offset(12.9, 18), stroke);

      case TodaySymbol.eye:
        // M3 12q9-14 18 0-9 14-18 0ZM15 12a3 3 0 1 1-6 0 3 3 0 1 1 6 0
        final eye = Path()
          ..moveTo(3, 12)
          ..quadraticBezierTo(12, -2, 21, 12)
          ..quadraticBezierTo(12, 26, 3, 12)
          ..close();
        canvas.drawPath(eye, stroke);
        canvas.drawCircle(const Offset(12, 12), 3, stroke);

      case TodaySymbol.play:
        // M9 5l10 7-10 7Z
        final tri = Path()
          ..moveTo(9, 5)
          ..lineTo(19, 12)
          ..lineTo(9, 19)
          ..close();
        if (filled) canvas.drawPath(tri, fillPaint);
        canvas.drawPath(tri, stroke);

      case TodaySymbol.check:
        // M5 12l5 5L20 6
        final p = Path()
          ..moveTo(5, 12)
          ..lineTo(10, 17)
          ..lineTo(20, 6);
        canvas.drawPath(p, stroke);

      case TodaySymbol.call:
        final handset = Path()
          ..moveTo(5, 4)
          ..quadraticBezierTo(0, 9, 8, 17)
          ..quadraticBezierTo(16, 25, 21, 19)
          ..lineTo(16, 14)
          ..lineTo(13, 16)
          ..lineTo(8, 11)
          ..lineTo(10, 8)
          ..close();
        if (filled) {
          canvas.drawPath(handset, fillPaint);
        } else {
          canvas.drawPath(handset, stroke);
        }

      case TodaySymbol.pin:
        // M12 22S4 14 4 9a8 8 0 1 1 16 0q0 5-8 13ZM15 9a3 3 0 1 1-6 0 3 3 0 1 1 6 0
        final pin = Path()
          ..moveTo(12, 22)
          ..quadraticBezierTo(4, 14, 4, 9)
          ..arcToPoint(const Offset(20, 9),
              radius: const Radius.circular(8), largeArc: true, clockwise: true)
          ..quadraticBezierTo(20, 14, 12, 22)
          ..close();
        canvas.drawPath(pin, stroke);
        canvas.drawCircle(const Offset(12, 9), 3, stroke);

      case TodaySymbol.menu:
        // M4 6h16M4 12h16M4 18h16
        canvas.drawLine(const Offset(4, 6), const Offset(20, 6), stroke);
        canvas.drawLine(const Offset(4, 12), const Offset(20, 12), stroke);
        canvas.drawLine(const Offset(4, 18), const Offset(20, 18), stroke);

      case TodaySymbol.calendar:
        // M3 5h18v15H3zM7 3v4m10-4v4M3 10h18
        canvas.drawRect(const Rect.fromLTWH(3, 5, 18, 15), stroke);
        canvas.drawLine(const Offset(7, 3), const Offset(7, 7), stroke);
        canvas.drawLine(const Offset(17, 3), const Offset(17, 7), stroke);
        canvas.drawLine(const Offset(3, 10), const Offset(21, 10), stroke);

      case TodaySymbol.doc:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(5, 3, 14, 18),
            const Radius.circular(2.5),
          ),
          stroke,
        );
        canvas.drawLine(
            const Offset(8.5, 8.5), const Offset(15.5, 8.5), stroke);
        canvas.drawLine(
            const Offset(8.5, 12.2), const Offset(15.5, 12.2), stroke);
        canvas.drawLine(
            const Offset(8.5, 15.9), const Offset(13.2, 15.9), stroke);

      case TodaySymbol.people:
        canvas.drawCircle(const Offset(9.5, 7.5), 3.3, stroke);
        final p1 = Path()
          ..moveTo(3.5, 19.5)
          ..arcToPoint(
            const Offset(15.5, 19.5),
            radius: const Radius.elliptical(6, 5.2),
            clockwise: true,
          );
        canvas.drawPath(p1, stroke);
        canvas.drawCircle(const Offset(16.2, 8.6), 2.5, stroke);
        final p2 = Path()
          ..moveTo(15.5, 14.3)
          ..quadraticBezierTo(20.2, 14.8, 20.8, 19.2);
        canvas.drawPath(p2, stroke);

      case TodaySymbol.groups:
        canvas.drawCircle(const Offset(12, 7.2), 3.1, stroke);
        final c1 = Path()
          ..moveTo(6.5, 19.5)
          ..arcToPoint(
            const Offset(17.5, 19.5),
            radius: const Radius.elliptical(5.5, 4.8),
            clockwise: true,
          );
        canvas.drawPath(c1, stroke);
        canvas.drawCircle(const Offset(5.6, 9.2), 2.2, stroke);
        final cl = Path()
          ..moveTo(2.2, 18.8)
          ..quadraticBezierTo(2.8, 14.8, 6.6, 14.5);
        canvas.drawPath(cl, stroke);
        canvas.drawCircle(const Offset(18.4, 9.2), 2.2, stroke);
        final cr = Path()
          ..moveTo(21.8, 18.8)
          ..quadraticBezierTo(21.2, 14.8, 17.4, 14.5);
        canvas.drawPath(cr, stroke);

      case TodaySymbol.mic:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(8.6, 3.2, 6.8, 11),
            const Radius.circular(3.4),
          ),
          stroke,
        );
        final arc = Path()
          ..moveTo(5.6, 11.2)
          ..arcToPoint(
            const Offset(18.4, 11.2),
            radius: const Radius.circular(6.4),
            clockwise: false,
          );
        canvas.drawPath(arc, stroke);
        canvas.drawLine(const Offset(12, 17.6), const Offset(12, 21), stroke);
        canvas.drawLine(const Offset(8.5, 21), const Offset(15.5, 21), stroke);

      case TodaySymbol.palette:
        final pal = Path()
          ..moveTo(12, 3.2)
          ..cubicTo(6.8, 3.2, 3, 7.1, 3, 12.1)
          ..cubicTo(3, 17.1, 7, 20.8, 12, 20.8)
          ..cubicTo(13.6, 20.8, 14.5, 19.8, 14.5, 18.6)
          ..cubicTo(14.5, 17.5, 13.7, 16.9, 13.7, 16.0)
          ..cubicTo(13.7, 15.1, 14.4, 14.6, 15.5, 14.6)
          ..lineTo(17.4, 14.6)
          ..cubicTo(19.6, 14.6, 21, 13.2, 21, 11.0)
          ..cubicTo(21, 6.7, 17.1, 3.2, 12, 3.2)
          ..close();
        canvas.drawPath(pal, stroke);
        canvas.drawCircle(const Offset(7.5, 10.6), 1.1, fillPaint);
        canvas.drawCircle(const Offset(10.6, 7.6), 1.1, fillPaint);
        canvas.drawCircle(const Offset(14.6, 7.8), 1.1, fillPaint);
        canvas.drawCircle(const Offset(17.1, 10.6), 1.1, fillPaint);

      case TodaySymbol.settings:
        canvas.drawCircle(const Offset(12, 12), 3.1, stroke);
        final gear = Path();
        for (var i = 0; i < 8; i++) {
          final a0 = i * math.pi / 4 - 0.16;
          final a1 = i * math.pi / 4 + 0.16;
          final a2 = (i + 0.5) * math.pi / 4 - 0.14;
          final a3 = (i + 0.5) * math.pi / 4 + 0.14;
          final p0 = Offset(12 + 8.8 * math.cos(a0), 12 + 8.8 * math.sin(a0));
          final p1 = Offset(12 + 8.8 * math.cos(a1), 12 + 8.8 * math.sin(a1));
          final p2 = Offset(12 + 6.7 * math.cos(a2), 12 + 6.7 * math.sin(a2));
          final p3 = Offset(12 + 6.7 * math.cos(a3), 12 + 6.7 * math.sin(a3));
          if (i == 0) {
            gear.moveTo(p0.dx, p0.dy);
          } else {
            gear.lineTo(p0.dx, p0.dy);
          }
          gear.lineTo(p1.dx, p1.dy);
          gear.lineTo(p2.dx, p2.dy);
          gear.lineTo(p3.dx, p3.dy);
        }
        gear.close();
        canvas.drawPath(gear, stroke);

      case TodaySymbol.editBox:
        final box = Path()
          ..moveTo(13.5, 4.5)
          ..lineTo(6.5, 4.5)
          ..quadraticBezierTo(4, 4.5, 4, 7)
          ..lineTo(4, 17.5)
          ..quadraticBezierTo(4, 20, 6.5, 20)
          ..lineTo(17, 20)
          ..quadraticBezierTo(19.5, 20, 19.5, 17.5)
          ..lineTo(19.5, 10.5);
        canvas.drawPath(box, stroke);
        canvas.drawLine(
            const Offset(10.5, 13.5), const Offset(19.5, 4.5), stroke);
        canvas.drawLine(
            const Offset(10.5, 13.5), const Offset(9.5, 16.2), stroke);
        canvas.drawLine(
            const Offset(12.2, 15.2), const Offset(9.5, 16.2), stroke);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_TodayIconPainter oldDelegate) =>
      oldDelegate.symbol != symbol ||
      oldDelegate.color != color ||
      oldDelegate.filled != filled;
}

/// Centered xingyu-ai secondary page hero title + subtitle.
class TodayPageHero extends StatelessWidget {
  const TodayPageHero({
    required this.title,
    this.subtitle,
    this.top = 6,
    this.bottom = 18,
    this.fontSize = 30,
    this.subtitleSize = 16.5,
    super.key,
  });

  final String title;
  final String? subtitle;
  final double top;
  final double bottom;
  final double fontSize, subtitleSize;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(6, top, 6, bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: fontSize,
              height: 1.24,
              letterSpacing: -0.4,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: subtitleSize,
                height: 1.45,
                fontWeight: FontWeight.w400,
                letterSpacing: subtitleSize > 17 ? .9 : .3,
                color: c.isDark ? c.textSecondary : const Color(0xFF445D7B),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// `.p7` toggle switch (`40x25`, `#34B673` on / `--soft` off) matching `settings.png` & `chat-info.png`.
class TodaySwitch extends StatelessWidget {
  const TodaySwitch({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Semantics(
      toggled: value,
      child: GestureDetector(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 40,
          height: 25,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: value ? c.toggleOn : c.soft,
            borderRadius: BorderRadius.circular(20),
          ),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 19,
            height: 19,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}

/// `.p7` 36-bar monochrome audio waveform matching `call.png`, `voices.png`, `record.png`, `listen.png`.
class TodayWaveMeter extends StatelessWidget {
  const TodayWaveMeter({
    this.barCount = 36,
    this.height = 62,
    this.color,
    super.key,
  });

  final int barCount;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final barColor = color ?? c.textPrimary;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : barCount * 7.0;
        final count = (maxWidth / 7.0).floor().clamp(6, barCount);
        return SizedBox(
          height: height,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < count; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Container(
                    width: 3,
                    height: (7 +
                            42 *
                                math.pow(math.sin(i * 0.28), 2) *
                                math.pow(math.cos(i * 1.71), 2))
                        .clamp(6.0, height)
                        .toDouble(),
                    decoration: BoxDecoration(
                      color: barColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// `.p7` segmented pill tabs (`background: --soft, padding: 4, borderRadius: 30`).
class TodaySegmentedTabs extends StatelessWidget {
  const TodaySegmentedTabs({
    required this.labels,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.soft,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selected,
                child: Material(
                  color: i == selected ? c.primaryBg : Colors.transparent,
                  borderRadius: BorderRadius.circular(40),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onSelected(i),
                    borderRadius: BorderRadius.circular(40),
                    child: SizedBox(
                      height: 36,
                      child: Center(
                        child: Text(
                          labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.2,
                            fontWeight: FontWeight.w500,
                            color: i == selected ? c.primaryFg : c.textPrimary,
                          ),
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

/// `.p7` glass input field (`borderRadius: 18, padding: 16x17`, leading 19px icon).
class TodayGlassField extends StatelessWidget {
  const TodayGlassField({
    required this.child,
    this.leading,
    this.trailing,
    this.onTap,
    super.key,
  });

  final Widget child;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return TodayGlassCard(
      radius: 18,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 6),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          children: [
            if (leading != null) ...[
              IconTheme(
                data: IconThemeData(color: c.textSecondary, size: 19),
                child: leading!,
              ),
              const SizedBox(width: 12),
            ],
            Expanded(child: child),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              IconTheme(
                data: IconThemeData(color: c.textSecondary, size: 19),
                child: trailing!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// `.p7` 3-column Theme Mode visual preview cards (`appearance.png`).
class TodayThemeModeChooser extends StatelessWidget {
  const TodayThemeModeChooser({
    required this.mode,
    required this.onChanged,
    super.key,
  });

  final ThemeMode mode;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    const items = [
      (ThemeMode.light, '浅色'),
      (ThemeMode.dark, '深色'),
      (ThemeMode.system, '跟随系统'),
    ];
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 9),
          Expanded(
            child: Semantics(
              button: true,
              selected: mode == items[i].$1,
              child: GestureDetector(
                onTap: () => onChanged(items[i].$1),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      height: 118,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: mode == items[i].$1
                            ? Border.all(color: c.primaryBg, width: 2.2)
                            : Border.all(
                                color: c.isDark
                                    ? const Color(0x22FFFFFF)
                                    : const Color(0xFFD5E3F4),
                                width: 1,
                              ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: CustomPaint(
                        painter: _ThemePreviewPainter(i),
                        child: const SizedBox.expand(),
                      ),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      items[i].$2,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: mode == items[i].$1
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: c.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ThemePreviewPainter extends CustomPainter {
  const _ThemePreviewPainter(this.index);
  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (index == 0) {
      // Light card preview
      canvas.drawRect(
        Rect.fromLTWH(0, 0, w, h),
        Paint()..color = const Color(0xFFDDEBFD),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, h * 0.20, w, h * 0.80),
          const Radius.circular(12),
        ),
        Paint()..color = const Color(0xFFF4F8FE),
      );
      _drawRows(canvas, w, h, const Color(0xFFDCE8F8), const Color(0xFFB7CDE8));
    } else if (index == 1) {
      // Dark card preview
      canvas.drawRect(
        Rect.fromLTWH(0, 0, w, h),
        Paint()..color = const Color(0xFF1D283A),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, h * 0.20, w, h * 0.80),
          const Radius.circular(12),
        ),
        Paint()..color = const Color(0xFF283548),
      );
      _drawRows(canvas, w, h, const Color(0xFF42526B), const Color(0xFF5A6D8A));
    } else {
      // System diagonal split preview (sun top-left + moon bottom-right)
      canvas.drawRect(
        Rect.fromLTWH(0, 0, w, h),
        Paint()..color = const Color(0xFFEAF2FC),
      );
      _drawRows(canvas, w, h, const Color(0xFFD5E4F7), const Color(0xFFB3CAE6));
      final darkTri = Path()
        ..moveTo(w, 0)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(darkTri, Paint()..color = const Color(0xFF9EB5CF));
      // Sun top-left
      final sunC = Offset(w * 0.28, h * 0.24);
      final sunP = Paint()..color = const Color(0xFF4A7BB0);
      canvas.drawCircle(sunC, 6.5, sunP);
      final ray = Paint()
        ..color = const Color(0xFF4A7BB0)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      for (var k = 0; k < 8; k++) {
        final a = k * math.pi / 4;
        canvas.drawLine(
          sunC + Offset(9 * math.cos(a), 9 * math.sin(a)),
          sunC + Offset(12.5 * math.cos(a), 12.5 * math.sin(a)),
          ray,
        );
      }
      // White crescent moon bottom-right
      final moonC = Offset(w * 0.68, h * 0.68);
      canvas.saveLayer(Rect.fromLTWH(0, 0, w, h), Paint());
      canvas.drawCircle(moonC, 9.5, Paint()..color = Colors.white);
      canvas.drawCircle(
        moonC + const Offset(4.2, -2.5),
        8.2,
        Paint()..blendMode = BlendMode.clear,
      );
      canvas.restore();
    }
  }

  void _drawRows(Canvas canvas, double w, double h, Color dot, Color bar) {
    final dp = Paint()..color = dot;
    final bp = Paint()..color = bar;
    for (var r = 0; r < 3; r++) {
      final y = h * (0.34 + r * 0.21);
      canvas.drawCircle(Offset(w * 0.22, y), 6, dp);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.38, y - 3.5, w * 0.46, 5),
          const Radius.circular(3),
        ),
        bp,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.38, y + 4.5, w * 0.30, 4),
          const Radius.circular(3),
        ),
        dp,
      );
    }
  }

  @override
  bool shouldRepaint(_ThemePreviewPainter oldDelegate) =>
      oldDelegate.index != index;
}

/// Preserves original `.p5`/`.p6` chat typography & ink contrast for single & group chat screens.
class TodayChatScope extends StatelessWidget {
  const TodayChatScope({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chatColors = TodayColors.of(context).forChat();
    return Theme(
      data: theme.copyWith(
        extensions: [
          ...theme.extensions.values.where((e) => e is! TodayColors),
          chatColors,
        ],
      ),
      child: child,
    );
  }
}
