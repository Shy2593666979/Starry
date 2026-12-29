import 'package:starry/shared/widgets/icon_feedback.dart';
import 'package:starry/core/design/sketch_controls.dart';
import 'package:starry/core/design/ink_style.dart';
import 'package:starry/shared/widgets/user_avatar.dart';
import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/entertainment/presentation/party_decoration.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/entertainment/domain/game_setup.dart';
import 'package:starry/features/entertainment/presentation/game_widgets.dart';

import 'package:starry/features/group_chat/data/group_gateway.dart';
import 'package:flutter/material.dart';

class GameSetupPage extends StatefulWidget {
  const GameSetupPage(
      {required this.game,
      required this.people,
      required this.groups,
      required this.profile,
      required this.onCreateRole,
      this.groupsFailed = false,
      super.key});
  final CompanionGame game;
  final List<GameCompanion> people;
  final List<ChatGroup> groups;
  final UserProfile profile;
  final VoidCallback onCreateRole;
  final bool groupsFailed;
  @override
  State<GameSetupPage> createState() => _GameSetupPageState();
}

class _GameSetupPageState extends State<GameSetupPage> {
  int _step = 0, _rounds = 5, _seats = 7;
  bool _fromGroup = false;
  ChatGroup? _group;
  String _mood = '朋友派对';
  String? _identity;
  TodayColors get _colors => TodayColors.of(context);
  final _selected = <String>{};
  int get _max => switch (widget.game) {
        CompanionGame.truth => 5,
        CompanionGame.doudizhu => 2,
        CompanionGame.wolf => _seats - 1,
      };
  PartyDecorationKind get _decorationKind => switch (widget.game) {
        CompanionGame.truth => PartyDecorationKind.truth,
        CompanionGame.wolf => PartyDecorationKind.wolf,
        CompanionGame.doudizhu => PartyDecorationKind.doudizhu,
      };
  String get _username => widget.profile.username?.trim().isNotEmpty == true
      ? widget.profile.username!
      : '我';
  List<GameCompanion> get _available => _fromGroup
      ? _group?.activeMembers.map(GameCompanion.fromMember).toList() ?? []
      : widget.people;
  List<GameCompanion> get _chosen =>
      _available.where((p) => _selected.contains(p.id)).toList();
  GameSetup get _draft => GameSetup(
      game: widget.game,
      companions: _chosen,
      groupId: _fromGroup ? _group?.id : null,
      groupName: _fromGroup ? _group?.name : null,
      rounds: _rounds,
      wolfSeats: _seats,
      identity: _identity,
      mood: _mood);
  @override
  void initState() {
    super.initState();
    _group = widget.groups.firstOrNull;
  }

  void _selectSource(bool value) => setState(() {
        _fromGroup = value;
        _selected.clear();
      });
  void _toggle(GameCompanion p) => setState(() {
        if (_selected.contains(p.id)) {
          _selected.remove(p.id);
        } else if (_selected.length < _max) {
          _selected.add(p.id);
        }
      });
  void _back() {
    if (_step > 0) {
      setState(() => _step--);
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: ApricotScaffold(
          appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              centerTitle: true,
              actions: [
                if (_step == 0)
                  TextButton(
                      onPressed: () => setState(() => _step = 1),
                      child: const Text('设置', style: ApricotScaffold.emStyle))
              ],
              leading: IconButton(
                  onPressed: _back,
                  icon: TodayIcon(TodaySymbol.chevronLeft,
                      size: 20, color: TodayColors.of(context).textPrimary)),
              title: Text([widget.game.title, '选择玩法', '准备开场'][_step],
                  style: TextStyle(
                      fontSize: 17,
                      color: TodayColors.of(context).textPrimary,
                      fontWeight: FontWeight.w700))),
          body: Column(children: [
            if (_step > 0)
              Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: LinearProgressIndicator(
                      value: (_step + 1) / 3,
                      backgroundColor: ApricotScaffold.line,
                      color: ApricotScaffold.accent,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(8))),
            Expanded(
                child: ListView(
                    key: ValueKey(_step),
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 18),
                    children: [
                  if (_step == 0)
                    TodayPageHero(
                      title: widget.game == CompanionGame.doudizhu
                          ? '欢迎来到斗地主'
                          : '和搭子一起玩${widget.game.title}',
                      subtitle: switch (widget.game) {
                        CompanionGame.truth => '答出真心，完成挑战，拉近彼此距离！',
                        CompanionGame.doudizhu => '经典扑克牌对战，斗智又斗勇！',
                        CompanionGame.wolf => '隐藏身份，推理发言，找出狼人！',
                      },
                      fontSize: widget.game == CompanionGame.truth ? 27 : 32,
                      top: 22,
                      subtitleSize: 18,
                      bottom: 24,
                    ),
                  if (_step > 0)
                    ApricotPanel(
                        featured: true,
                        padding: EdgeInsets.all(_step == 0 ? 9 : 14),
                        child: _step < 2
                            ? Row(children: [
                                PartyDecoration(_decorationKind,
                                    width: _step == 0 ? 115 : 132, height: 92),
                                const SizedBox(width: 14),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text(widget.game.title,
                                          style: ApricotScaffold.h2Style),
                                      const SizedBox(height: 4),
                                      Text(['邀请谁', '选玩法', '准备开场'][_step],
                                          style: ApricotScaffold.smallStyle)
                                    ]))
                              ])
                            : Column(children: [
                                PartyDecoration(_decorationKind,
                                    width: 132, height: 100),
                                const SizedBox(height: 6),
                                Text(widget.game.title,
                                    style: ApricotScaffold.h2Style),
                                const SizedBox(height: 4),
                                Text(['邀请谁', '选玩法', '准备开场'][_step],
                                    style: ApricotScaffold.smallStyle)
                              ])),
                  const SizedBox(height: 14),
                  ...(_step == 0
                      ? _pick()
                      : _step == 1
                          ? _configure()
                          : _confirm())
                ])),
            ApricotFooter(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (_step == 0 && widget.game != CompanionGame.doudizhu)
                _selectionSummary(),
              if (_draft.validationError != null)
                Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(_draft.validationError!,
                        style: ApricotScaffold.smallStyle)),
              SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                      onPressed: _draft.validationError != null
                          ? null
                          : () {
                              if (_step == 1) {
                                setState(() => _step++);
                              } else {
                                Navigator.pop(context, _draft);
                              }
                            },
                      child: Text(_step == 0
                          ? widget.game == CompanionGame.doudizhu
                              ? '开始游戏'
                              : '开始小聚 ›'
                          : _step == 2
                              ? '开始体验小聚'
                              : '下一步'))),
            ])),
          ])));

  List<Widget> _pick() {
    final people = _available;
    final seated = widget.game == CompanionGame.doudizhu && _chosen.length == 2;
    return [
      if (widget.groups.isNotEmpty || widget.groupsFailed)
        ApricotTabs(
            padding: EdgeInsets.zero,
            tabs: const [
              (value: 0, label: '我的搭子'),
              (value: 1, label: '已有群聊'),
            ],
            selected: _fromGroup ? 1 : 0,
            onSelected: (v) => _selectSource(v == 1)),
      const SizedBox(height: 14),
      if (widget.game == CompanionGame.wolf) ...[
        _seatChoices(),
        const SizedBox(height: 14)
      ],
      if (_fromGroup) ...[
        if (widget.groupsFailed)
          Text('群聊暂时没读到，可返回娱乐页下拉重试，或从我的搭子组局。',
              style: TextStyle(color: _colors.subInk, height: 1.8)),
        if (widget.groups.isEmpty && !widget.groupsFailed)
          Text('还没有群聊，可以切到「我的搭子」组局。',
              style: TextStyle(color: _colors.subInk, height: 1.8)),
        for (final g in widget.groups)
          Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => setState(() {
                            _group = g;
                            _selected.clear();
                          }),
                      child: Container(
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                              color: _group?.id == g.id
                                  ? _colors.tagBg
                                  : _colors.cardPrimary,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                  color: _group?.id == g.id
                                      ? _colors.tagFg
                                      : _colors.cardBorder)),
                          child: Row(children: [
                            SizedBox(
                                width: 54,
                                child: Wrap(
                                    spacing: 3,
                                    runSpacing: 3,
                                    children: g.activeMembers
                                        .take(4)
                                        .map((p) => GamePortrait(
                                            GameCompanion.fromMember(p),
                                            size: 24))
                                        .toList())),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(g.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: _colors.mainInk)),
                                  const SizedBox(height: 4),
                                  Text('${g.activeMembers.length} 位搭子',
                                      style: TextStyle(
                                          fontSize: 14, color: _colors.subInk))
                                ])),
                            Icon(
                                _group?.id == g.id
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                size: 21,
                                color: _group?.id == g.id
                                    ? _colors.tagFg
                                    : _colors.subInk)
                          ]))))),
        const SizedBox(height: 8),
      ],
      if (people.isEmpty && !_fromGroup)
        TextButton.icon(
            onPressed: widget.onCreateRole,
            icon: sketchIcon('add', 25),
            label: const Text('先创建我的搭子')),
      if (seated)
        ApricotPanel(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ApricotRow(
                  title: _fromGroup ? _group?.name ?? '温暖桌面' : '温暖桌面',
                  trailingText: '重新选人',
                  onTap: () => setState(_selected.clear)),
              const SizedBox(height: 16),
              Text('3 个玩家', style: ApricotScaffold.h2Style),
              const SizedBox(height: 12),
              Row(children: [
                for (final person in _chosen)
                  Expanded(
                      child: IconFeedback(
                                 size: const Size.square(86),
                          onTap: () => _toggle(person),
                          child: Column(children: [
                            FittedBox(
                                fit: BoxFit.scaleDown,
                                child: GamePortrait(person, size: 86)),
                            const SizedBox(height: 6),
                            Text(person.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: ApricotScaffold.rowTitleStyle)
                          ]))),
                Expanded(
                    child: Column(children: [
                  FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ClipOval(
                          child: UserAvatar(
                              avatarData: widget.profile.userAvatarData,
                              username: _username,
                              size: 86))),
                  const SizedBox(height: 6),
                  Text(_username,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ApricotScaffold.rowTitleStyle)
                ])),
              ]),
              const SizedBox(height: 20),
              const Divider(height: 1),
              ApricotRow(
                  title: '扑克牌',
                  trailingText: '经典玩法',
                  showDivider: false,
                  onTap: () => setState(() => _step = 1))
            ]))
      else if (people.isNotEmpty)
        ApricotPanel(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ApricotSplitHeader('选择搭子',
                  top: 0, bottom: 0, leading: inkArt('people', 32)),
              for (final person in people)
                Builder(builder: (context) {
                  final selected = _selected.contains(person.id);
                  final disabled = !selected && _selected.length >= _max;
                  final c = TodayColors.of(context);
                  return Semantics(
                      selected: selected,
                      button: true,
                      enabled: !disabled,
                      child: Opacity(
                          opacity: disabled ? .5 : 1,
                          child: ApricotRow(
                              leading: GamePortrait(person, size: 70),
                              title: person.name,
                              showDivider: person != people.last,
                              trailing: Icon(
                                  selected
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  size: 24,
                                  color:
                                      selected ? c.primaryBg : c.textSecondary),
                              onTap: disabled ? null : () => _toggle(person))));
                })
            ])),
    ];
  }

  Widget _selectionSummary() => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('已选择 ${_chosen.length}/$_max 人',
              style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: _colors.mainInk)),
          const Spacer(),
          if (_chosen.isNotEmpty)
            TextButton(
                style: TextButton.styleFrom(
                    minimumSize: const Size(0, 28),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                onPressed: () => setState(_selected.clear),
                child: Text('清空',
                    style: TextStyle(color: _colors.tagFg, fontSize: 12.5)))
        ]),
        if (_chosen.isNotEmpty) ...[
          const SizedBox(height: 8),
          SizedBox(
              height: 36,
              child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _chosen.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final p = _chosen[i];
                    return Container(
                        padding: const EdgeInsets.fromLTRB(4, 3, 8, 3),
                        decoration: BoxDecoration(
                            color: _colors.tagBg,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: _colors.tagFg.withValues(alpha: .22))),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          GamePortrait(p, size: 26),
                          const SizedBox(width: 6),
                          ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 84),
                              child: Text(p.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: _colors.mainInk))),
                          const SizedBox(width: 4),
                          GestureDetector(
                              onTap: () => _toggle(p),
                              child: Icon(Icons.close_rounded,
                                  size: 15, color: _colors.subInk)),
                        ]));
                  })),
        ],
      ]));

  Widget _seatChoices() => Row(children: [
        for (final (seats, title, desc) in [
          (5, '5 人小局', '1狼 · 1预 · 3民'),
          (7, '7 人标准局', '2狼 · 1预 · 1巫 · 3民'),
        ]) ...[
          if (seats == 7) const SizedBox(width: 10),
          Expanded(
              child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => setState(() {
                            _seats = seats;
                            if (_seats == 5 && _identity == 'witch') {
                              _identity = null;
                            }
                            while (_selected.length > _max) {
                              _selected.remove(_selected.last);
                            }
                          }),
                      child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 11),
                          decoration: BoxDecoration(
                              color: _seats == seats
                                  ? _colors.tagBg
                                  : _colors.cardPrimary,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                  color: _seats == seats
                                      ? _colors.tagFg
                                      : _colors.cardBorder,
                                  width: _seats == seats ? 1.5 : 1)),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Expanded(
                                      child: Text(title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: _seats == seats
                                                  ? _colors.tagFg
                                                  : _colors.mainInk))),
                                  Icon(
                                      _seats == seats
                                          ? Icons.check_circle_rounded
                                          : Icons.circle_outlined,
                                      size: 17,
                                      color: _seats == seats
                                          ? _colors.tagFg
                                          : _colors.subInk
                                              .withValues(alpha: .5)),
                                ]),
                                const SizedBox(height: 3),
                                Text(desc,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 11, color: _colors.subInk)),
                              ]))))),
        ],
      ]);

  Widget _identityChoices() {
    final c = _colors;
    final options = <String?, String>{
      null: '随机身份',
      'wolf': '狼人',
      'seer': '预言家',
      if (_seats == 7) 'witch': '女巫',
      'villager': '村民',
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('你的身份',
          style: TextStyle(
              fontSize: 16, fontWeight: FontWeight.w600, color: c.mainInk)),
      const SizedBox(height: 6),
      LayoutBuilder(builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = ((width + 8) /
                (MediaQuery.textScalerOf(context).scale(14) * 4 + 44))
            .floor()
            .clamp(1, options.length == 4 ? 2 : 3);
        return Wrap(spacing: 8, runSpacing: 6, children: [
          for (final option in options.entries)
            SizedBox(
                width: (width - 8 * (columns - 1)) / columns,
                child: ChoiceChip(
                  key: ValueKey('identity-${option.key ?? 'random'}'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  labelPadding: EdgeInsets.zero,
                  label: Center(
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (_identity == option.key) ...[
                      Icon(Icons.check_rounded, size: 16, color: c.tagFg),
                      const SizedBox(width: 3),
                    ],
                    Flexible(child: Text(option.value)),
                  ])),
                  selected: _identity == option.key,
                  showCheckmark: false,
                  labelStyle: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: _identity == option.key ? c.tagFg : c.mainInk),
                  backgroundColor: c.cardPrimary,
                  selectedColor: c.tagBg,
                  shape: const StadiumBorder(),
                  side: BorderSide(
                      color: _identity == option.key ? c.tagFg : c.cardBorder),
                  onSelected: (_) => setState(() => _identity = option.key),
                )),
        ]);
      }),
    ]);
  }

  List<Widget> _configure() => [
        GameSectionTitle(
            switch (widget.game) {
              CompanionGame.truth => '选好玩法，就出发。',
              CompanionGame.doudizhu => '凑齐三人，这就发牌。',
              CompanionGame.wolf => '今晚，谁藏着秘密？',
            },
            subtitle: '玩法固定，聊天自由。每位搭子都是独立的参与者。'),
        if (widget.game == CompanionGame.doudizhu) ...[
          GameSurface(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('经典三人斗地主',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _colors.mainInk)),
                const SizedBox(height: 8),
                Text(
                    '每人 17 张牌，你先叫地主。有人叫后，其余玩家依次决定是否抢地主。有人抢时，首叫者可再抢一次。无人叫则重新发牌。地主拿到 3 张底牌后先出牌。支持单张、对子、三带、顺子、连对、飞机、四带二、炸弹与王炸，炸弹/王炸倍数翻倍。',
                    style: TextStyle(
                        fontSize: 12.5, height: 1.75, color: _colors.subInk)),
              ])),
        ] else if (widget.game == CompanionGame.truth) ...[
          Text('游戏轮次',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: _colors.mainInk)),
          const SizedBox(height: 13),
          SegmentedButton<int>(
              segments: [
                for (final n in [3, 5, 8])
                  ButtonSegment(value: n, label: Text('$n 轮'))
              ],
              selected: {
                _rounds
              },
              onSelectionChanged: (value) =>
                  setState(() => _rounds = value.first)),
          const SizedBox(height: 27),
          Text('派对氛围',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: _colors.mainInk)),
          const SizedBox(height: 13),
          RadioGroup<String>(
              groupValue: _mood,
              onChanged: (value) => setState(() => _mood = value!),
              child: Column(children: [
                for (final (label, note, icon) in [
                  ('朋友派对', '轻松有趣，慢慢增进了解', Icons.people_outline),
                  ('心动派对', '温柔一点，聊聊彼此的心事', Icons.favorite_outline),
                  ('世界观派对', '脑洞设定，试试有趣的假设', Icons.auto_awesome_outlined)
                ])
                  Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: RadioListTile<String>(
                          value: label,
                          activeColor: _colors.tagFg,
                          selected: _mood == label,
                          selectedTileColor: _colors.tagBg,
                          secondary: inkArt(
                              switch (icon) {
                                Icons.people_outline => 'people',
                                Icons.favorite_outline => 'mini-bubble',
                                _ => 'star'
                              },
                              34),
                          title: Text(label,
                              style: TextStyle(
                                  fontSize: 14, color: _colors.mainInk)),
                          subtitle: Text(note,
                              style: TextStyle(
                                  fontSize: 12, color: _colors.subInk)),
                          shape: RoundedRectangleBorder(
                              side: BorderSide(
                                  color: _mood == label
                                      ? _colors.tagFg
                                      : _colors.divider),
                              borderRadius: BorderRadius.circular(16)))),
              ])),
          const SizedBox(height: 12),
          Text('不想回答，可以随时换题或跳过。题目与挑战都应能在聊天中完成。',
              style:
                  TextStyle(fontSize: 12, height: 1.8, color: _colors.subInk)),
        ] else ...[
          _seatChoices(),
          const SizedBox(height: 20),
          _identityChoices(),
          const SizedBox(height: 18),
          GameSurface(
              lilac: true,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.nights_stay_rounded,
                        color: _colors.tagFg, size: 40),
                    const SizedBox(height: 12),
                    Text(
                        _seats == 7
                            ? '2 狼人 · 1 预言家 · 1 女巫 · 3 村民'
                            : '1 狼人 · 1 预言家 · 3 村民',
                        style: TextStyle(
                            fontSize: 15, height: 1.8, color: _colors.mainInk)),
                    const SizedBox(height: 10),
                    Text('白天一起讨论、正式投票；夜间身份行动仅自己可见。消灭全部狼人，好人获胜；狼人数量不少于好人时，狼人获胜。',
                        style: TextStyle(
                            fontSize: 12, height: 1.9, color: _colors.subInk))
                  ])),
          if (_draft.validationError != null) ...[
            const SizedBox(height: 15),
            TextButton(
                onPressed: () => setState(() => _step = 0),
                child: const Text('返回补选搭子'))
          ],
        ],
        const SizedBox(height: 25),
        Text('本局玩家',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: _colors.mainInk)),
        const SizedBox(height: 16),
        GameRoster(
            people: _chosen,
            username: _username,
            userAvatarData: widget.profile.userAvatarData),
      ];

  List<Widget> _confirm() => [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('参与成员',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
          TextButton(
              onPressed: () => setState(() => _step = 0),
              child: const Text('更换'))
        ]),
        ApricotPanel(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: GameRoster(
                people: _chosen,
                username: _username,
                userAvatarData: widget.profile.userAvatarData)),
        const SizedBox(height: 12),
        ApricotPanel(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Column(children: [
              _detail(
                  '玩法',
                  switch (widget.game) {
                    CompanionGame.truth => '$_mood · $_rounds 轮',
                    CompanionGame.doudizhu => '叫抢地主 · 3 人局',
                    CompanionGame.wolf => '$_seats 人局',
                  }),
              _detail('房间名称', _draft.roomName),
              _detail('参与人数', '你和 ${_chosen.length} 位搭子'),
              _detail('预计时长', widget.game.duration),
            ])),
        const SizedBox(height: 17),
        ExpansionTile(
            tilePadding: EdgeInsets.symmetric(horizontal: 4),
            title: Text('玩法与隐私说明',
                style: TextStyle(fontSize: 14, color: _colors.mainInk)),
            children: [
              Padding(
                  padding: EdgeInsets.fromLTRB(6, 0, 6, 16),
                  child: Text('身份、查验等信息只对有权限的玩家可见。游戏中的发言与日常陪伴记忆分开，未经选择不保存共同回忆。',
                      style: TextStyle(
                          fontSize: 12, height: 1.9, color: _colors.subInk)))
            ]),
        const SizedBox(height: 14),
        Text('开场有人接话，搭子依次参与。每轮结束会有提示；轮到你时等待你的回答。',
            style:
                TextStyle(fontSize: 12, height: 1.9, color: _colors.mainInk)),
        const SizedBox(height: 12),
        Text('当前进入的是本地界面体验，不创建真实群聊、不调用 AI，也不会发送聊天消息。',
            style: TextStyle(fontSize: 12, height: 1.9, color: _colors.subInk)),
      ];
  Widget _detail(String title, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(fontSize: 12, color: _colors.subInk)),
        const SizedBox(width: 18),
        Expanded(
            child: Text(value,
                textAlign: TextAlign.end,
                style: TextStyle(
                    fontSize: 12, height: 1.6, color: _colors.mainInk)))
      ]));
}
