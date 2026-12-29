import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';

/// System-font hierarchy shared by the main pages. No bundled font family.
abstract final class StarryTypography {
  static const pageTitle = TextStyle(
      fontSize: 18, height: 1.3, fontWeight: FontWeight.w600, letterSpacing: 0);
  static const sectionTitle = TextStyle(
      fontSize: 18,
      height: 1.35,
      fontWeight: FontWeight.w600,
      letterSpacing: 0);
  static const itemTitle = TextStyle(
      fontSize: 16,
      height: 1.35,
      fontWeight: FontWeight.w600,
      letterSpacing: 0);
  static const menuTitle = TextStyle(
      fontSize: 16, height: 1.4, fontWeight: FontWeight.w400, letterSpacing: 0);
  static const profileName = TextStyle(
      fontSize: 20,
      height: 1.35,
      fontWeight: FontWeight.w600,
      letterSpacing: 0);
  static const body = TextStyle(
      fontSize: 14, height: 1.5, fontWeight: FontWeight.w400, letterSpacing: 0);
  static const secondary = TextStyle(
      fontSize: 14, height: 1.4, fontWeight: FontWeight.w400, letterSpacing: 0);
  static const caption = TextStyle(
      fontSize: 12,
      height: 1.35,
      fontWeight: FontWeight.w400,
      letterSpacing: 0);
}

abstract final class StarryPalette {
  static const ink = Color(0xFF0F1D36);
  static const primary = Color(0xFF224B76);
  static const primaryText = Color(0xFF0F1D36);
  static const sage = Color(0xFF22568D);
  static const muted = Color(0xFF475E7B);
  static const surface = Color(0xFFF6F9FE);
  static const pageTop = Color(0xFFB8DCFD);
  static const pageBottom = Color(0xFFFEEDE3);
  static const rose = Color(0xFFE54E50);
  static const gold = Color(0xFFD99A36);
  static const lavender = Color(0xFF22568D);
  static const blue = primary;
  static const cyan = Color(0xFFB8DCFD);
  static const violet = sage;
  static const blush = Color(0xFFE8EDF8);
  static const ice = Color(0xFFE8EDF8);
  static const line = Color(0x16224B76);
  static const softSurface = Color(0xFFEEF3FB);
  static const voiceSurface = Color(0xFFEEF3FB);
  // Xingyu-AI dawn conversation tokens.
  static const chatCanvas = Color(0xFFE8EDF8);
  static const assistantBubble = Color(0xFFF5F6FD);
  static const assistantBubbleBorder = Colors.transparent;
  static const chatFieldSurface = Color(0xE0FFFFFF);
  static const chatTimePill = Color(0xFFD7E9F9);
  static const userBubble = Color(0xFFA8D4FF);
  static const userBubbleBorder = Colors.transparent;
  static const online = Color(0xFF20784A);
  static const accentBorder = Color(0x99FFFFFF);
  static const avatarButton = blush;
  static const avatarButtonInk = primary;
  static const mintBackground = ice;
  static const mintTint = blush;
  static const mintPrimary = primary;
  static const chatMenuSurface = surface;
  static const chatMenuInk = primary;
  static const chatMenuBorder = line;
  static const companionActionSurface = blush;
  static const companionActionInk = primary;
  static const companionActionIcon = primary;
  static const companionActionBorder = accentBorder;

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF285585), Color(0xFF1E446D)],
  );

  static const softGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFB8DCFD), Color(0xFFE8EDF8), Color(0xFFFEEDE3)],
    stops: [0.0, 0.61, 1.0],
  );

  static const companionGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [surface, ice],
  );

  static const companionGlow = RadialGradient(
    center: Alignment(0.9, -1),
    radius: 1,
    colors: [blush, Color(0x00E7EBF4)],
  );
}

ButtonStyle companionActionButtonStyle({double height = 54}) =>
    FilledButton.styleFrom(
        backgroundColor: StarryPalette.companionActionSurface,
        foregroundColor: StarryPalette.companionActionInk,
        minimumSize: Size(0, height),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        side: const BorderSide(color: StarryPalette.companionActionBorder),
        shape: const StadiumBorder());

ThemeData buildMintTheme(BuildContext context) {
  final theme = Theme.of(context);
  final dark = theme.brightness == Brightness.dark;
  final c = TodayColors.of(context);
  return theme.copyWith(
      scaffoldBackgroundColor: dark ? c.dawnMiddle : StarryPalette.mintBackground,
      colorScheme: theme.colorScheme.copyWith(
          primary: dark ? c.primaryBg : StarryPalette.mintPrimary,
          onPrimary: dark ? c.primaryFg : Colors.white,
          primaryContainer: dark ? c.cardPrimary : StarryPalette.mintTint,
          onPrimaryContainer: dark ? c.textPrimary : StarryPalette.mintPrimary),
      filledButtonTheme: FilledButtonThemeData(
          style: theme.filledButtonTheme.style?.copyWith(
              backgroundColor: WidgetStateProperty.resolveWith((states) =>
                  states.contains(WidgetState.disabled)
                      ? theme.filledButtonTheme.style?.backgroundColor
                          ?.resolve(states)
                      : (dark ? c.primaryBg : StarryPalette.mintPrimary)))));
}

ThemeData buildStarryTheme() {
  final colors = ColorScheme.fromSeed(
    seedColor: StarryPalette.blue,
    brightness: Brightness.light,
    surface: StarryPalette.surface,
  ).copyWith(
    primary: StarryPalette.blue,
    secondary: StarryPalette.violet,
    onSurface: StarryPalette.ink,
    outline: const Color(0x22000000),
    outlineVariant: StarryPalette.line,
    surfaceContainer: StarryPalette.softSurface,
    surfaceContainerHigh: StarryPalette.blush,
  );
  final base = ThemeData(
    colorScheme: colors,
    useMaterial3: true,
    extensions: const [TodayColors.light],
  );
  return base.copyWith(
    scaffoldBackgroundColor: StarryPalette.ice,
    textTheme: base.textTheme
        .copyWith(
          titleLarge:
              base.textTheme.titleLarge?.merge(StarryTypography.pageTitle),
          titleMedium:
              base.textTheme.titleMedium?.merge(StarryTypography.sectionTitle),
          titleSmall:
              base.textTheme.titleSmall?.merge(StarryTypography.itemTitle),
          bodyLarge: base.textTheme.bodyLarge?.copyWith(
              fontSize: 16, height: 1.5, fontWeight: FontWeight.w400),
          bodyMedium: base.textTheme.bodyMedium?.merge(StarryTypography.body),
          bodySmall: base.textTheme.bodySmall?.merge(StarryTypography.caption),
          labelLarge: base.textTheme.labelLarge?.copyWith(
              fontSize: 14, height: 1.4, fontWeight: FontWeight.w500),
        )
        .apply(
          bodyColor: colors.onSurface,
          displayColor: colors.onSurface,
        ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: const TextStyle(
          fontSize: 18,
          height: 1.3,
          fontWeight: FontWeight.w700,
          color: StarryPalette.ink),
      foregroundColor: colors.onSurface,
      systemOverlayStyle: TodayColors.light.systemOverlayStyle,
    ),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (context) => TodayIcon(
        TodaySymbol.chevronLeft,
        size: 20,
        color: TodayColors.of(context).textPrimary,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: TodayColors.light.cardPrimary,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      prefixIconColor: TodayColors.light.textSecondary,
      suffixIconColor: TodayColors.light.textSecondary,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: TodayColors.light.cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colors.primary, width: 1.2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colors.error),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: TodayColors.light.primaryBg,
        foregroundColor: TodayColors.light.primaryFg,
        minimumSize: const Size(0, 48),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        foregroundColor: TodayColors.light.textPrimary,
        side: const BorderSide(color: Color(0x22000000)),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: TodayColors.light.cardPrimary,
      selectedColor: TodayColors.light.primaryBg,
      side: BorderSide(color: TodayColors.light.cardBorder),
      shape: const StadiumBorder(),
      labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: TodayColors.light.textPrimary),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      showCheckmark: false,
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      minVerticalPadding: 12,
      iconColor: TodayColors.light.textPrimary,
      titleTextStyle: TextStyle(
          fontSize: 15,
          height: 1.4,
          fontWeight: FontWeight.w500,
          color: TodayColors.light.textPrimary),
      subtitleTextStyle: TextStyle(
          fontSize: 13, height: 1.45, color: TodayColors.light.textSecondary),
    ),
    dividerTheme: const DividerThemeData(
        color: StarryPalette.line, thickness: 1, space: 1),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: StarryPalette.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: StarryPalette.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      textStyle: TextStyle(fontSize: 14, color: TodayColors.light.textPrimary),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: TodayColors.light.textPrimary,
      unselectedLabelColor: TodayColors.light.textSecondary,
      labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      unselectedLabelStyle:
          const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      indicatorColor: TodayColors.light.primaryBg,
      dividerColor: StarryPalette.line,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: TodayColors.light.textPrimary,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        shape: const StadiumBorder(),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: StarryPalette.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(23)),
      titleTextStyle: TextStyle(
          fontSize: 18,
          height: 1.4,
          fontWeight: FontWeight.w700,
          color: TodayColors.light.textPrimary),
      contentTextStyle: TextStyle(
          fontSize: 14, height: 1.6, color: TodayColors.light.textSecondary),
    ),
    cardTheme: CardThemeData(
      color: TodayColors.light.cardPrimary,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(23)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: TodayColors.light.primaryBg,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
  );
}

ThemeData buildStarryDarkTheme() {
  const c = TodayColors.dark;
  final colors = ColorScheme.fromSeed(
    seedColor: const Color(0xFF9FB4CC),
    brightness: Brightness.dark,
    surface: c.solidSurface,
  ).copyWith(
    primary: c.primaryBg,
    onPrimary: c.primaryFg,
    secondary: const Color(0xFF9FB4CC),
    onSurface: c.textPrimary,
    outline: c.cardBorder,
    outlineVariant: c.divider,
    surfaceContainer: const Color(0xFF232630),
    surfaceContainerHigh: const Color(0xFF2A2B30),
  );
  final base = ThemeData(
    colorScheme: colors,
    brightness: Brightness.dark,
    useMaterial3: true,
    extensions: const [TodayColors.dark],
  );
  return base.copyWith(
    scaffoldBackgroundColor: c.dawnMiddle,
    textTheme: base.textTheme
        .copyWith(
          titleLarge:
              base.textTheme.titleLarge?.merge(StarryTypography.pageTitle),
          titleMedium:
              base.textTheme.titleMedium?.merge(StarryTypography.sectionTitle),
          titleSmall:
              base.textTheme.titleSmall?.merge(StarryTypography.itemTitle),
          bodyLarge: base.textTheme.bodyLarge?.copyWith(
              fontSize: 16, height: 1.5, fontWeight: FontWeight.w400),
          bodyMedium: base.textTheme.bodyMedium?.merge(StarryTypography.body),
          bodySmall: base.textTheme.bodySmall?.merge(StarryTypography.caption),
          labelLarge: base.textTheme.labelLarge?.copyWith(
              fontSize: 14, height: 1.4, fontWeight: FontWeight.w500),
        )
        .apply(
          bodyColor: c.textPrimary,
          displayColor: c.textPrimary,
        ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
          fontSize: 18,
          height: 1.3,
          fontWeight: FontWeight.w700,
          color: c.textPrimary),
      foregroundColor: c.textPrimary,
      systemOverlayStyle: c.systemOverlayStyle,
    ),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (context) => TodayIcon(
        TodaySymbol.chevronLeft,
        size: 20,
        color: TodayColors.of(context).textPrimary,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.cardPrimary,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      prefixIconColor: c.textSecondary,
      suffixIconColor: c.textSecondary,
      hintStyle: TextStyle(color: c.textSecondary),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.primaryBg, width: 1.2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colors.error),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.primaryBg,
        foregroundColor: c.primaryFg,
        minimumSize: const Size(0, 48),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        foregroundColor: c.textPrimary,
        side: BorderSide(color: c.cardBorder),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: c.tabUnselectedBg,
      selectedColor: c.primaryBg,
      side: BorderSide(color: c.cardBorder),
      shape: const StadiumBorder(),
      labelStyle: TextStyle(
          fontSize: 13, fontWeight: FontWeight.w500, color: c.textPrimary),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      showCheckmark: false,
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      minVerticalPadding: 12,
      iconColor: c.textPrimary,
      titleTextStyle: TextStyle(
          fontSize: 15,
          height: 1.4,
          fontWeight: FontWeight.w500,
          color: c.textPrimary),
      subtitleTextStyle:
          TextStyle(fontSize: 13, height: 1.45, color: c.textSecondary),
    ),
    dividerTheme: DividerThemeData(color: c.divider, thickness: 1, space: 1),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.solidSurface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.solidSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      textStyle: TextStyle(fontSize: 14, color: c.textPrimary),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: c.textPrimary,
      unselectedLabelColor: c.textSecondary,
      labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      unselectedLabelStyle:
          const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      indicatorColor: c.primaryBg,
      dividerColor: c.divider,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.textPrimary,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        shape: const StadiumBorder(),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.solidSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(23)),
      titleTextStyle: TextStyle(
          fontSize: 18,
          height: 1.4,
          fontWeight: FontWeight.w700,
          color: c.textPrimary),
      contentTextStyle:
          TextStyle(fontSize: 14, height: 1.6, color: c.textSecondary),
    ),
    cardTheme: CardThemeData(
      color: c.cardPrimary,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(23)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: const Color(0xFF2A2B30),
      contentTextStyle: TextStyle(color: c.textPrimary),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
  );
}
