import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/entertainment/domain/game_setup.dart';
import 'package:starry/features/entertainment/presentation/entertainment_art.dart';
import 'package:starry/shared/widgets/user_avatar.dart';
import 'package:flutter/material.dart';

const gameInk = Color(0xFF1E1C1A);
const gameMuted = Color(0xFF837971);
const gameLine = Color(0xFFECE2D6);
const gameRose = Color(0xFFD96141);
const gameLilac = Color(0xFF9C7A68);

class GameAccent extends StatelessWidget {
  const GameAccent({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox(
      width: 22, height: 26, child: CustomPaint(painter: _AccentPainter()));
}

class _AccentPainter extends CustomPainter {
  const _AccentPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = gameRose
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(3, 9), const Offset(5, 2), paint);
    canvas.drawLine(const Offset(8, 14), const Offset(17, 7), paint);
    canvas.drawLine(const Offset(12, 22), const Offset(20, 21), paint);
  }

  @override
  bool shouldRepaint(covariant _AccentPainter oldDelegate) => false;
}

class GameSurface extends StatelessWidget {
  const GameSurface(
      {required this.child,
      this.lilac = false,
      this.padding = const EdgeInsets.all(18),
      super.key});
  final Widget child;
  final bool lilac;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => TodayGlassCard(
        radius: 23,
        padding: padding,
        child: child,
      );
}

class GameButton extends StatelessWidget {
  const GameButton(this.label,
      {required this.onPressed, this.outlined = false, super.key});
  final String label;
  final VoidCallback? onPressed;
  final bool outlined;
  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final child = Text(label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500));
    return SizedBox(
        width: double.infinity,
        child: outlined
            ? OutlinedButton(
                onPressed: onPressed,
                style: OutlinedButton.styleFrom(
                    backgroundColor: c.buttonBg,
                    foregroundColor: c.buttonFg,
                    minimumSize: const Size(0, 52),
                    side: BorderSide.none,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12)),
                child: child)
            : FilledButton(
                onPressed: onPressed,
                style: FilledButton.styleFrom(
                    backgroundColor: c.primaryBg,
                    foregroundColor: c.primaryFg,
                    minimumSize: const Size(0, 52),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12)),
                child: child));
  }
}

class GamePortrait extends StatelessWidget {
  const GamePortrait(this.person, {this.size = 54, super.key});
  final GameCompanion person;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox.square(
      dimension: size,
      child: ClipRRect(
          borderRadius: BorderRadius.circular(size / 2),
          child: ColoredBox(
              color: TodayColors.of(context).avatarBg,
              child: EntertainmentPortrait(person,
                  cacheWidth: (size * 3).ceil().clamp(120, 240)))));
}

class GameRoster extends StatelessWidget {
  const GameRoster(
      {required this.people,
      required this.username,
      this.userAvatarData,
      super.key});
  final List<GameCompanion> people;
  final String username;
  final String? userAvatarData;
  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 12, runSpacing: 16, children: [
        _item(
            UserAvatar(
                username: username, avatarData: userAvatarData, size: 51),
            '$username（你）'),
        ...people.map((p) => _item(GamePortrait(p, size: 51), p.name))
      ]);
  Widget _item(Widget avatar, String label) => SizedBox(
      width: 68,
      child: Column(children: [
        avatar,
        const SizedBox(height: 8),
        Text(label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, height: 1.4, color: gameInk))
      ]));
}

class GameSectionTitle extends StatelessWidget {
  const GameSectionTitle(this.title, {this.subtitle, super.key});
  final String title;
  final String? subtitle;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: const TextStyle(
                fontSize: 23,
                height: 1.4,
                color: gameInk,
                fontWeight: FontWeight.w600)),
        if (subtitle != null) ...[
          const SizedBox(height: 7),
          Text(subtitle!,
              style:
                  const TextStyle(fontSize: 13, height: 1.8, color: gameMuted))
        ]
      ]));
}
