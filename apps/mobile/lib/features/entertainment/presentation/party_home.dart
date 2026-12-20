import 'package:bingo/core/theme/home_palette.dart';
import 'package:bingo/features/entertainment/domain/game_setup.dart';
import 'package:bingo/features/entertainment/presentation/game_widgets.dart';
import 'package:bingo/features/entertainment/presentation/party_decoration.dart';
import 'package:bingo/features/roles/presentation/home_editorial_art.dart';
import 'package:flutter/material.dart';

class EntertainmentHome extends StatelessWidget {
  const EntertainmentHome(
      {required this.people,
      required this.loading,
      required this.failed,
      required this.onRefresh,
      required this.onCreate,
      required this.onCreateRole,
      required this.onStart,
      this.username = '我',
      this.userAvatarData,
      this.resumeTitle,
      this.resumeSubtitle = '回到上次的小聚',
      this.onResume,
      super.key});
  final List<GameCompanion> people;
  final bool loading, failed;
  final String username;
  final String? userAvatarData, resumeTitle;
  final String resumeSubtitle;
  final Future<void> Function() onRefresh;
  final VoidCallback onCreate, onCreateRole;
  final ValueChanged<CompanionGame> onStart;
  final VoidCallback? onResume;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Material(
        color: const Color(0xfffff7ef),
        child: LayoutBuilder(builder: (context, box) {
          final width = box.maxWidth.clamp(0.0, 560.0);
          final hero = (width * .49).clamp(top + 110, 320.0);
          final remaining = box.maxHeight - hero - 30;
          final height = (remaining / 3).clamp(144.0, 240.0) -
              (resumeTitle == null ? 0 : 18);
          return RefreshIndicator(
              onRefresh: onRefresh,
              color: HomePalette.accent,
              edgeOffset: top,
              child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: Center(
                      child: SizedBox(
                          width: width,
                          child: Column(children: [
                            SizedBox(
                                height: hero,
                                child: Stack(fit: StackFit.expand, children: [
                                  Padding(
                                      padding: EdgeInsets.only(
                                          top: (top - 33).clamp(0, 26)),
                                      child: Image.asset(
                                          'assets/entertainment/sprout_sofa.webp',
                                          fit: BoxFit.fill,
                                          excludeFromSemantics: true)),
                                  DecoratedBox(
                                      decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              colors: const [
                                        Color(0xfffff7ef),
                                        Color(0x00fff7ef),
                                        Color(0x00fff7ef),
                                        Color(0xfffff7ef)
                                      ],
                                              stops: [
                                        (top - 33).clamp(0, 26) / hero,
                                        (top - 33).clamp(0, 26) / hero + .11,
                                        .85,
                                        1
                                      ]))),
                                  Positioned(
                                      left: width * .055,
                                      width: width * .515,
                                      top: top + (hero - top) * .08,
                                      child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: const Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text('今天，玩点什么？',
                                                    style: TextStyle(
                                                        fontSize: 26,
                                                        fontWeight:
                                                            FontWeight.w900,
                                                        color:
                                                            Color(0xff341908))),
                                                SizedBox(height: 5),
                                                Text('和搭子开一局吧',
                                                    style: TextStyle(
                                                        fontSize: 16,
                                                        color:
                                                            Color(0xff684734)))
                                              ])))
                                ])),
                            Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                child: Column(children: [
                                  if (loading)
                                    const Padding(
                                      padding: EdgeInsets.only(bottom: 10),
                                      child: LinearProgressIndicator(
                                        minHeight: 2,
                                        color: HomePalette.accent,
                                        backgroundColor: HomePalette.pillIdle,
                                      ),
                                    ),
                                  if (failed)
                                    Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 10),
                                      child: Row(
                                        children: [
                                          const Expanded(
                                            child: Text(
                                              '搭子暂时没读到，稍后重试。',
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  color: gameMuted),
                                            ),
                                          ),
                                          TextButton(
                                            onPressed: onRefresh,
                                            style: TextButton.styleFrom(
                                              foregroundColor:
                                                  HomePalette.accent,
                                            ),
                                            child: const Text('重试'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (resumeTitle != null) ...[
                                    _ResumePillBar(
                                      title: resumeTitle!,
                                      subtitle: resumeSubtitle,
                                      onResume: onResume,
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                  for (final game in CompanionGame.values) ...[
                                    _ActivityCard(
                                        game: game,
                                        height: height,
                                        onTap: loading
                                            ? null
                                            : () => onStart(game)),
                                    const SizedBox(height: 8)
                                  ],
                                  const SizedBox(height: 6)
                                ]))
                          ])))));
        }));
  }
}

class _ResumePillBar extends StatelessWidget {
  const _ResumePillBar({
    required this.title,
    required this.subtitle,
    required this.onResume,
  });

  final String title;
  final String subtitle;
  final VoidCallback? onResume;

  String get _compactSuffix {
    final trimmed = subtitle.trim();
    if (trimmed.isEmpty) return '';
    final cleaned = trimmed.replaceFirst('上次玩到', '').replaceAll(' ', '').trim();
    return cleaned.isEmpty ? '' : ' $cleaned';
  }

  @override
  Widget build(BuildContext context) {
    final suffix = _compactSuffix;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: HomePalette.controlShadow,
      ),
      child: Material(
        color: HomePalette.recentSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: HomePalette.entryBorder.withValues(alpha: .75),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onResume,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
            child: Row(
              children: [
                const EditorialNavIcon(
                  slot: 2,
                  selected: false,
                  size: 20,
                  color: HomePalette.accent,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Row(
                    children: [
                      const Text(
                        '继续 · ',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: HomePalette.ink,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: HomePalette.ink,
                          ),
                        ),
                      ),
                      if (suffix.isNotEmpty)
                        Flexible(
                          child: Text(
                            suffix,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: HomePalette.ink,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 19,
                  color: Color(0xFF7D6D63),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard(
      {required this.game, required this.onTap, required this.height});
  final double height;
  final CompanionGame game;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final truth = game == CompanionGame.truth;
    final doudizhu = game == CompanionGame.doudizhu;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final subtitleText = switch (game) {
      CompanionGame.truth => '聊真心，做挑战，更了解彼此',
      CompanionGame.wolf => '天黑请闭眼，找出隐藏的狼人',
      CompanionGame.doudizhu => '和两位搭子凑一桌，随时开局',
    };
    final ctaText = switch (game) {
      CompanionGame.truth => '去玩一玩',
      CompanionGame.wolf => '去组局',
      CompanionGame.doudizhu => '去开一局',
    };

    final wolf = game == CompanionGame.wolf;
    final kind = truth
        ? PartyDecorationKind.truth
        : wolf
            ? PartyDecorationKind.masks
            : PartyDecorationKind.table;
    final accent = wolf ? const Color(0xff38291f) : const Color(0xffe85025);
    return DecoratedBox(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x16bd642d), blurRadius: 9, offset: Offset(0, 4))
            ]),
        child: Material(
            color: Colors.transparent,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: const BorderSide(color: Colors.white)),
            child: Ink(
                decoration: BoxDecoration(
                    gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: truth
                            ? const [Color(0xffffeada), Color(0xffffc8a7)]
                            : doudizhu
                                ? const [Color(0xfffff1df), Color(0xffffdfbf)]
                                : const [
                                    Color(0xfffff2d6),
                                    Color(0xffffdfa9)
                                  ])),
                child: InkWell(
                    onTap: onTap,
                    child: LayoutBuilder(builder: (context, box) {
                      final w = box.maxWidth;
                      final large = textScale > 1.2;
                      return ConstrainedBox(
                          constraints:
                              BoxConstraints(minWidth: w, minHeight: height),
                          child:
                              Stack(alignment: Alignment.centerLeft, children: [
                            Positioned(
                                right: w * (truth ? .04 : wolf ? .020 : .009),
                                width: w * (truth ? .395 : wolf ? .498 : .516),
                                top: 5,
                                bottom: 6,
                                child: Center(
                                    child: AspectRatio(
                                        aspectRatio: truth
                                            ? 1.12
                                            : wolf
                                                ? 438 / 314
                                                : 454 / 332,
                                        child: RepaintBoundary(
                                            child: PartyDecoration(kind))))),
                            Padding(
                                padding:
                                    EdgeInsets.fromLTRB(w * .055, 12, 0, 12),
                                child: SizedBox(
                                    width: w * .46,
                                    child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(game.title,
                                              style: TextStyle(
                                                  fontSize:
                                                      (w * .071).clamp(20, 28),
                                                  height: 1.24,
                                                  fontWeight: FontWeight.w900,
                                                  color:
                                                      const Color(0xff391b0b))),
                                          const SizedBox(height: 5),
                                          Text(subtitleText,
                                              style: TextStyle(
                                                  fontSize:
                                                      (w * .034).clamp(11, 14),
                                                  height: 1.4,
                                                  color:
                                                      const Color(0xff62402c))),
                                          SizedBox(height: height * .09),
                                          DecoratedBox(
                                              decoration: BoxDecoration(
                                                  border: Border.all(
                                                      color: Colors.white70),
                                                  borderRadius:
                                                      BorderRadius.circular(40),
                                                  gradient: LinearGradient(
                                                      begin: Alignment.topLeft,
                                                      end:
                                                          Alignment.bottomRight,
                                                      colors: [
                                                        wolf
                                                            ? const Color(
                                                                0xff584639)
                                                            : const Color(
                                                                0xffff7945),
                                                        accent
                                                      ])),
                                              child: Padding(
                                                  padding: EdgeInsets.symmetric(
                                                      horizontal:
                                                          large ? 9 : 18,
                                                      vertical: 7),
                                                  child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Flexible(
                                                            child: Text(ctaText,
                                                                style: const TextStyle(
                                                                    fontSize:
                                                                        15,
                                                                    height: 1.2,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .bold,
                                                                    color: Colors
                                                                        .white))),
                                                        const SizedBox(
                                                            width: 5),
                                                        const Icon(
                                                            Icons
                                                                .chevron_right_rounded,
                                                            color: Colors.white,
                                                            size: 19)
                                                      ])))
                                        ])))
                          ]));
                    })))));
  }
}
