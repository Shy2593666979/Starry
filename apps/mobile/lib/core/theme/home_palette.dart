import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Warm apricot editorial palette shared across all 5 main tabs (暖杏柔和 B-series).
abstract final class HomePalette {
  static const canvas = Color(0xFFFAF3EB);
  static const recentSurface = Color(0xFFFFFDFA);
  static const navBackground = Color(0xFFFCF8F3);
  static const navTopLine = Color(0xFFEFE5DA);
  static const ink = Color(0xFF241C17);
  static const muted = Color(0xFF8A7B71);
  static const accent = Color(0xFFDC5B31);
  static const accentDeep = Color(0xFFD0522A);
  static const accentSoft = Color(0xFFFDE9DC);
  static const action = Color(0xFF28201C);
  static const heroInk = Color(0xFF241C17);
  static const heroSubInk = Color(0xFF75665C);
  static const heroTop = Color(0xFFFDE7DA);
  static const heroMiddle = Color(0xFFFBD4BF);
  static const heroBottom = Color(0xFFF5C3A8);
  static const heroBorder = Color(0xFFF5DFD3);
  static const pillIdle = Color(0xFFF1E8DF);
  static const pillBorder = Color(0xFFE7DCD0);
  static const divider = Color(0xFFF3EAE1);
  static const partyStart = Color(0xFFFDECE0);
  static const partyEnd = Color(0xFFFBC7AC);
  static const communityStart = Color(0xFFFEF4DA);
  static const communityEnd = Color(0xFFF9D88D);
  static const createSurface = Color(0xFFFFFDFA);
  static const communitySurface = Color(0xFFFEF4DA);
  static const entryBorder = Color(0xFFF2E7DC);
  static const entryIcon = Color(0xFFDC5B31);
  static const navMuted = Color(0xFF988D85);
  static const navInk = Color(0xFF241C17);
  static const onlineGreen = Color(0xFF4CB429);

  /// Warm portrait card backgrounds & bottom gradient scrim tones for Home B3.
  static const heroTints = <(Color left, Color right, Color mid)>[
    (Color(0xFFFEE8DC), Color(0xFFF7C9B0), Color(0xFFAE7152)), // 暖桃杏 (甜甜)
    (Color(0xFFFDF0D4), Color(0xFFF1D49F), Color(0xFF9C7A4C)), // 暖麦金 (暖暖)
    (Color(0xFFFCE8E3), Color(0xFFEEC5B8), Color(0xFF9D6B5E)), // 柔玫杏
    (Color(0xFFEFF4E9), Color(0xFFD6E4CA), Color(0xFF6B8161)), // 暖青苔
    (Color(0xFFF2ECF8), Color(0xFFDFD2EE), Color(0xFF7B6B8F)), // 柔雾紫
  ];

  static (Color left, Color right, Color mid) tintForIndex(int index) =>
      heroTints[index % heroTints.length];

  static const cardShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x0A60412E),
      blurRadius: 16,
      offset: Offset(0, 4),
    ),
  ];

  static const controlShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x0D60412E),
      blurRadius: 12,
      offset: Offset(0, 3),
    ),
  ];
}

/// Unified warm apricot backdrop with subtle top-right sunlit wash matching all 5 main B designs.
class MainApricotBackdrop extends StatelessWidget {
  const MainApricotBackdrop({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: HomePalette.canvas,
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0.92, -1.04),
                      radius: 1.15,
                      colors: [
                        Color(0xFFFDE0CA),
                        Color(0x99FCEAD9),
                        Color(0x00FAF3EB),
                      ],
                      stops: [0.0, 0.48, 1.0],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 220,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0x88FCEFE5),
                        Color(0x00FAF3EB),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(child: child),
          ],
        ),
      ),
    );
  }
}
