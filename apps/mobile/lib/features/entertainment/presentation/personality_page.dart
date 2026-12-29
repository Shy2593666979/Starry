import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';
import 'package:starry/features/entertainment/domain/personality.dart';
import 'package:starry/features/entertainment/presentation/play_scene.dart';

class PersonalityPage extends StatefulWidget {
  const PersonalityPage({super.key});
  @override
  State<PersonalityPage> createState() => _PersonalityPageState();
}

class _PersonalityPageState extends State<PersonalityPage> {
  int get step => answers.length;
  static final _deck = PersonalityDeck();
  List<Prompt> prompts = _deck.draw();
  final answers = <int>[];
  final scroll = ScrollController();
  void advance(VoidCallback update) {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(update);
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final done = step == prompts.length;
    return PlayPage(
        title: done ? '我的性格画像' : '性格测试',
        cloudTheme: true,
        child: Column(children: [
          if (!done)
            Padding(
                padding: const EdgeInsets.fromLTRB(21, 4, 21, 0),
                child: Row(children: [
                  Expanded(
                      child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                        for (int i = 0; i < prompts.length; i++)
                          Flexible(
                              child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Icon(
                                      i <= step
                                          ? Icons.star_rounded
                                          : Icons.star_border_rounded,
                                      size: 20,
                                      color: i <= step
                                          ? const Color(0xfff39c1e)
                                          : c.subInk))),
                      ])),
                  const SizedBox(width: 16),
                  Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                          color: c.glassSurface,
                          borderRadius: BorderRadius.circular(24)),
                      child: Text(
                          '${(step + 1).toString().padLeft(2, '0')} / 10',
                          style: TextStyle(
                              color: c.mainInk,
                              fontSize: 14,
                              fontWeight: FontWeight.w600)))
                ])),
          Expanded(
              child: SingleChildScrollView(
                  controller: scroll,
                  child: Column(children: [
                    Image.asset('assets/ink/quiz-cloud.webp',
                        height: (MediaQuery.sizeOf(context).width * .43)
                            .clamp(114.0, 180.0),
                        excludeFromSemantics: true),
                    Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                        child: done ? _result(c) : _question(c)),
                  ]))),
          if (done)
            Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
                child: Row(children: [
                  Expanded(
                      child: PlayButton('再测一次', Icons.refresh_rounded, () {
                    advance(() {
                      prompts = _deck.draw();
                      answers.clear();
                    });
                  })),
                  const SizedBox(width: 14),
                  Expanded(
                      child: PlayButton('回到娱乐', Icons.home_outlined,
                          () => Navigator.pop(context),
                          primary: true)),
                ]))
        ]));
  }

  Widget _question(TodayColors c) {
    final (title, options) = prompts[step];
    final index = step;
    return Column(
        key: ValueKey(index),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(title,
                  style: TextStyle(
                      fontSize: 22,
                      height: 1.4,
                      fontWeight: FontWeight.w700,
                      color: c.mainInk))),
          const SizedBox(height: 18),
          for (final (i, option) in options.indexed)
            Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Semantics(
                    button: true,
                    child: Material(
                        color:
                            c.isDark ? c.cardPrimary : const Color(0xeaffffff),
                        clipBehavior: Clip.antiAlias,
                        shape: const StadiumBorder(),
                        child: InkWell(
                            key: ValueKey('answer-$i'),
                            onTap: () {
                              if (index != step) return;
                              advance(() => answers.add(i));
                            },
                            child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 12, horizontal: 13),
                                child: Row(children: [
                                  CircleAvatar(
                                      radius: 14,
                                      backgroundColor: c.tagBg,
                                      child: Text('ABCD'[i],
                                          style: TextStyle(
                                              color: c.mainInk,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600))),
                                  const SizedBox(width: 10),
                                  Expanded(
                                      child: Text(option.$1,
                                          style: TextStyle(
                                              fontSize: 15,
                                              height: 1.4,
                                              color: c.mainInk))),
                                ])))))),
        ]);
  }

  Widget _result(TodayColors c) {
    final result = PersonalityResult(prompts, answers);
    final (title, description, tip) = portraits[result.code]!;
    return Column(children: [
      Text(result.code,
          style: TextStyle(
              color: c.tagFg,
              fontWeight: FontWeight.w600,
              letterSpacing: 4,
              fontSize: 17)),
      Text(title,
          style: TextStyle(
              fontSize: 26, fontWeight: FontWeight.w700, color: c.mainInk)),
      const SizedBox(height: 10),
      Text(description,
          style: TextStyle(fontSize: 16, height: 1.6, color: c.mainInk)),
      const SizedBox(height: 14),
      TodayGlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            for (final (i, a) in axes.indexed)
              Builder(builder: (_) {
                final n = result.votes[result.code[i]]!;
                return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      Text(result.code[i] == a.$1 ? a.$3 : a.$4,
                          style: TextStyle(
                              color: c.mainInk, fontWeight: FontWeight.w600)),
                      const SizedBox(width: 14),
                      Expanded(
                          child: Row(children: [
                        for (var j = 0; j < 5; j++)
                          Expanded(
                              child: Container(
                                  height: 9,
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 2),
                                  decoration: BoxDecoration(
                                      color: j < n ? c.progressFill : c.divider,
                                      borderRadius: BorderRadius.circular(6))))
                      ])),
                      const SizedBox(width: 12),
                      Text('$n / 5', style: TextStyle(color: c.subInk))
                    ]));
              }),
            const SizedBox(height: 8),
            Text('每道题对应两个维度，数字表示你在该维度的 5 次选择中，有几次偏向这一侧。',
                style: TextStyle(fontSize: 12, height: 1.5, color: c.subInk))
          ])),
      const SizedBox(height: 14),
      Text(tip, style: TextStyle(fontSize: 15, height: 1.5, color: c.tagFg)),
      const SizedBox(height: 10),
      Text('星语原创趣味测试，仅作自我探索参考。',
          style: TextStyle(fontSize: 12, color: c.subInk)),
    ]);
  }
}
