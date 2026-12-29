import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';

enum PlayArt { stones, cards, moon, meadow }

/// Two covers on the first row and a panorama on each remaining row.
/// Inset the source slightly to keep filtering inside the artwork.
class PlayScene extends StatelessWidget {
  const PlayScene(this.art, {super.key});
  final PlayArt art;
  @override
  Widget build(BuildContext context) {
    if (art == PlayArt.cards) {
      return ColoredBox(
          color: const Color(0xffe3efff),
          child: Image.asset('assets/ink/quiz-cloud.webp',
              alignment: Alignment.bottomRight,
              fit: BoxFit.fitWidth,
              excludeFromSemantics: true));
    }
    final cover = art == PlayArt.stones;
    return ClipRect(
        child: FractionallySizedBox(
      alignment: switch (art) {
        PlayArt.stones => const Alignment(-.993, -.996),
        PlayArt.cards => const Alignment(.993, -.996),
        PlayArt.moon => Alignment.center,
        PlayArt.meadow => const Alignment(0, .996),
      },
      widthFactor: cover ? 2.016 : 1,
      heightFactor: 3.04,
      child: Image.asset('assets/ink/play-scenes.jpg',
          fit: BoxFit.fill, excludeFromSemantics: true),
    ));
  }
}

class PlayPage extends StatelessWidget {
  const PlayPage(
      {required this.title,
      required this.child,
      this.cloudTheme = false,
      this.action,
      super.key});
  final String title;
  final Widget child;
  final bool cloudTheme;
  final Widget? action;
  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Scaffold(
        body: DecoratedBox(
            decoration: BoxDecoration(
                image: c.isDark ? null : inkPaperTexture,
                gradient: cloudTheme
                    ? (c.isDark
                        ? c.backdropGradient
                        : const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                                Color(0xffcbe4ff),
                                Color(0xffe9effe),
                                Color(0xfff6f4fa),
                                Color(0xfffff6ee)
                              ],
                            stops: [
                                0,
                                .43,
                                .74,
                                1
                              ]))
                    : LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: c.isDark
                            ? const [Color(0xff202439), Color(0xff151928)]
                            : const [
                                Color(0xfffff4e8),
                                Color(0xfffff9f1),
                                Color(0xffffe9ce)
                              ])),
            child: SafeArea(
                child: Column(children: [
              SizedBox(
                  height: 56,
                  child: Stack(alignment: Alignment.center, children: [
                    Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                            padding: const EdgeInsets.only(left: 10),
                            child: cloudTheme
                                ? IconButton(
                                    onPressed: () =>
                                        Navigator.maybePop(context),
                                    tooltip: '返回',
                                    icon: Icon(Icons.arrow_back_ios_new_rounded,
                                        color: c.mainInk, size: 22))
                                : IconButton.filledTonal(
                                    onPressed: () =>
                                        Navigator.maybePop(context),
                                    tooltip: '返回',
                                    style: IconButton.styleFrom(
                                        backgroundColor: c.cardPrimary,
                                        foregroundColor: c.mainInk,
                                        side: BorderSide(color: c.subInk)),
                                    icon: const Icon(Icons.arrow_back_rounded,
                                        size: 21)))),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      if (!cloudTheme)
                        const Icon(Icons.auto_awesome_rounded,
                            color: Color(0xffefa333), size: 16),
                      Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(title,
                              style: TextStyle(
                                  fontSize: cloudTheme ? 23 : 21,
                                  fontWeight: FontWeight.w700,
                                  color: c.mainInk))),
                      if (!cloudTheme)
                        const Icon(Icons.auto_awesome_rounded,
                            color: Color(0xffefa333), size: 16),
                    ]),
                    if (action != null)
                      Align(
                          alignment: Alignment.centerRight,
                          child: Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: action))
                  ])),
              Expanded(child: child)
            ]))));
  }
}

class PlayButton extends StatelessWidget {
  const PlayButton(this.label, this.icon, this.onTap,
      {this.primary = false, super.key});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool primary;
  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 19),
        label: Text(label, textAlign: TextAlign.center),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          foregroundColor: c.mainInk,
          backgroundColor: onTap == null
              ? c.cardPrimary
              : primary
                  ? c.tagBg
                  : c.cardPrimary,
          side: BorderSide(
              color: onTap == null ? c.divider : c.tagFg, width: 1.2),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ));
  }
}
