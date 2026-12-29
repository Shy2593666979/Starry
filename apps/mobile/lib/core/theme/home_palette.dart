import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';

/// Shared Today-Starry palette tokens (legacy name preserved for existing call sites).
abstract final class HomePalette {
  static const canvas = Color(0xFFE8EDF8);
  static const recentSurface = Color(0xCCFFFFFF);
  static const navBackground = Color(0xE0FFFFFF);
  static const navTopLine = Color(0xE6FFFFFF);
  static const ink = Color(0xFF0F1D36);
  static const muted = Color(0xFF475E7B);
  static const accent = Color(0xFF224B76);
  static const accentDeep = Color(0xFF0F1D36);
  static const accentSoft = Color(0x14224B76);
  static const action = Color(0xFF224B76);
  static const heroInk = Color(0xFF0F1D36);
  static const heroSubInk = Color(0xFF475E7B);
  static const heroTop = Color(0xCCFFFFFF);
  static const heroMiddle = Color(0xCCFFFFFF);
  static const heroBottom = Color(0xCCFFFFFF);
  static const heroBorder = Color(0xE6FFFFFF);
  static const pillIdle = Color(0xCCFFFFFF);
  static const pillBorder = Color(0xE6FFFFFF);
  static const divider = Color(0x16224B76);
  static const partyStart = Color(0xCCFFFFFF);
  static const partyEnd = Color(0xCCFFFFFF);
  static const communityStart = Color(0xCCFFFFFF);
  static const communityEnd = Color(0xCCFFFFFF);
  static const createSurface = Color(0xFF224B76);
  static const communitySurface = Color(0xCCFFFFFF);
  static const entryBorder = Color(0xE6FFFFFF);
  static const entryIcon = Color(0xFF0F1D36);
  static const navMuted = Color(0xFF475E7B);
  static const navInk = Color(0xFF1E4A7A);
  static const onlineGreen = Color(0xFF20784A);

  /// Soft translucent card tints retained for companion carousels if reused.
  static const heroTints = <(Color left, Color right, Color mid)>[
    (Color(0x99FFFFFF), Color(0x99FFFFFF), Color(0xFF242E37)),
    (Color(0x99FFFFFF), Color(0x99FFFFFF), Color(0xFF242E37)),
    (Color(0x99FFFFFF), Color(0x99FFFFFF), Color(0xFF242E37)),
    (Color(0x99FFFFFF), Color(0x99FFFFFF), Color(0xFF242E37)),
    (Color(0x99FFFFFF), Color(0x99FFFFFF), Color(0xFF242E37)),
  ];

  static (Color left, Color right, Color mid) tintForIndex(int index) =>
      heroTints[index % heroTints.length];

  static const cardShadow = <BoxShadow>[];
  static const controlShadow = <BoxShadow>[];
}

/// Unified Today Dawn vertical gradient backdrop matching `design/today-starry`.
class MainApricotBackdrop extends StatelessWidget {
  const MainApricotBackdrop({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => TodayBackdrop(child: child);
}
