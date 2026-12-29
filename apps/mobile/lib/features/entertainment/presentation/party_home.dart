import 'package:starry/features/entertainment/presentation/play_scene.dart';
import 'package:starry/core/design/sketch_controls.dart';
import 'package:starry/core/design/ink_style.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/entertainment/domain/game_setup.dart';
import 'package:flutter/material.dart';

class EntertainmentHome extends StatelessWidget {
  const EntertainmentHome({
    required this.loading,
    required this.failed,
    required this.onRefresh,
    required this.onGomoku,
    required this.onQuiz,
    this.boardTitle,
    this.onBoard,
    required this.onStart,
    this.resumeTitle,
    this.resumeSubtitle = '回到上次的小聚',
    this.onResume,
    super.key,
  });

  final bool loading, failed;
  final String? resumeTitle;
  final String resumeSubtitle;
  final Future<void> Function() onRefresh;
  final VoidCallback onGomoku, onQuiz;
  final String? boardTitle;
  final VoidCallback? onBoard;
  final ValueChanged<CompanionGame> onStart;
  final VoidCallback? onResume;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final hasResume = resumeTitle != null && onResume != null;
    final bannerHeight = (MediaQuery.sizeOf(context).width - 16) *
        (hasResume || boardTitle != null ? .38 : .41);
    return PaperBackdrop.tab(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: onRefresh,
          color: c.primaryBg,
          backgroundColor: c.solidSurface,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 138),
            children: [
              if (loading)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: LinearProgressIndicator(
                    minHeight: 2,
                    color: c.primaryBg,
                    backgroundColor: c.buttonBg,
                  ),
                ),
              if (failed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '搭子暂时没读到，稍后重试。',
                          style:
                              TextStyle(fontSize: 12, color: c.textSecondary),
                        ),
                      ),
                      TextButton(
                        onPressed: onRefresh,
                        child: const Text('重试'),
                      ),
                    ],
                  ),
                ),
              if (boardTitle != null && onBoard != null)
                _resumeCard(c, boardTitle!, onBoard!),
              if (hasResume)
                _resumeCard(c, resumeTitle!, onResume!,
                    subtitle: resumeSubtitle),
              Row(children: [
                Expanded(
                    child: _FeatureCard(PlayArt.stones, '五子棋', '一对一对弈',
                        loading || failed ? null : onGomoku)),
                const SizedBox(width: 10),
                Expanded(
                    child:
                        _FeatureCard(PlayArt.cards, '性格测试', '10 道趣味题', onQuiz)),
              ]),
              const SizedBox(height: 10),
              _GameHeroCard(
                game: CompanionGame.truth,
                subtitle: '敢不敢说出真心话？',
                cta: '开始游戏',
                height: bannerHeight,
                darkCard: false,
                onTap: loading ? null : () => onStart(CompanionGame.truth),
              ),
              _GameHeroCard(
                game: CompanionGame.wolf,
                subtitle: '谁是隐藏的狼人？',
                cta: '开始游戏',
                height: bannerHeight,
                darkCard: true,
                onTap: loading ? null : () => onStart(CompanionGame.wolf),
              ),
              _GameHeroCard(
                game: CompanionGame.doudizhu,
                subtitle: '经典牌局，欢乐对战！',
                cta: '开始游戏',
                height: bannerHeight,
                darkCard: false,
                onTap: loading ? null : () => onStart(CompanionGame.doudizhu),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _resumeCard(TodayColors c, String title, VoidCallback action,
          {String subtitle = ''}) =>
      TodayGlassCard(
          radius: 20,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          margin: const EdgeInsets.only(bottom: 10),
          onTap: action,
          child: Row(children: [
            sketchIcon('room', 56),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('最近一起玩',
                      style: TextStyle(fontSize: 13, color: c.subInk)),
                  const SizedBox(height: 2),
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: c.mainInk)),
                  if (subtitle.isNotEmpty)
                    Text(subtitle,
                        style: TextStyle(fontSize: 12, color: c.subInk)),
                ])),
            const SizedBox(width: 6),
            const SketchLabel('继续', art: 'send', compact: true)
          ]));
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard(this.art, this.title, this.caption, this.onTap);
  final PlayArt art;
  final String title, caption;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    const ink = Color(0xff132341);
    return Semantics(
        button: true,
        enabled: onTap != null,
        child: ClipRRect(
            borderRadius: BorderRadius.circular(19),
            child: Stack(children: [
              Positioned.fill(child: PlayScene(art)),
              Positioned.fill(
                  child: DecoratedBox(
                      decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(19),
                          border:
                              Border.all(color: Colors.white, width: 1.2)))),
              Material(
                  color: Colors.transparent,
                  child: InkWell(
                      onTap: onTap,
                      child: Container(
                          width: double.infinity,
                          constraints: const BoxConstraints(minHeight: 137),
                          padding: const EdgeInsets.fromLTRB(13, 13, 10, 13),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(title,
                                    style: const TextStyle(
                                        fontSize: 20,
                                        height: 1.3,
                                        fontWeight: FontWeight.w700,
                                        color: ink)),
                                const SizedBox(height: 3),
                                Text(caption,
                                    style: const TextStyle(
                                        fontSize: 13,
                                        height: 1.35,
                                        color: ink)),
                                const SizedBox(height: 14),
                                Container(
                                    padding: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                        color: Colors.white70,
                                        shape: BoxShape.circle,
                                        border: Border.all(color: ink)),
                                    child: const Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 19,
                                        color: ink))
                              ]))))
            ])));
  }
}

class _GameHeroCard extends StatelessWidget {
  const _GameHeroCard({
    required this.game,
    required this.subtitle,
    required this.cta,
    required this.height,
    required this.darkCard,
    required this.onTap,
  });

  final CompanionGame game;
  final String subtitle;
  final String cta;

  final double height;
  final bool darkCard;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final titleColor = darkCard ? Colors.white : const Color(0xFF0F1D36);
    final subColor =
        darkCard ? const Color(0xE6EAEFFF) : const Color(0xFF263E5E);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          constraints: BoxConstraints(minHeight: height),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color:
                  darkCard ? const Color(0x28FFFFFF) : const Color(0xB3FFFFFF),
              width: 1,
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                  child: Image.asset('assets/ink/${game.name}.webp',
                      fit: BoxFit.fill, excludeFromSemantics: true)),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: height),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(15, 10, 15, 10),
                      child: LayoutBuilder(
                        builder: (context, constraints) => Align(
                          alignment: Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: (constraints.maxWidth * 0.68)
                                  .clamp(150.0, 250.0),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  game.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 20,
                                    height: 1.2,
                                    fontWeight: FontWeight.w600,
                                    color: titleColor,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    height: 1.3,
                                    fontWeight: FontWeight.w400,
                                    color: subColor,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SketchLabel(cta,
                                    compact: true,
                                    art: 'play',
                                    tint: switch (game) {
                                      CompanionGame.wolf =>
                                        const Color(0xffdedbff),
                                      CompanionGame.truth =>
                                        const Color(0xfffff1f6),
                                      CompanionGame.doudizhu =>
                                        const Color(0xffffefbd)
                                    }),
                              ],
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
        ),
      ),
    );
  }
}
