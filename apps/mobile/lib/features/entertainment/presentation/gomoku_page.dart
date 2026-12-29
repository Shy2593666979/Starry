import 'package:starry/core/design/ink_style.dart';
import 'package:starry/features/entertainment/data/doudizhu_audio.dart';
import 'package:starry/features/entertainment/data/party_game_gateway.dart';
import 'package:starry/features/entertainment/presentation/gomoku_toss.dart';
import 'dart:async';
import 'dart:math';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/shared/widgets/user_avatar.dart';
import 'package:flutter/material.dart';
import 'package:starry/features/entertainment/domain/game_setup.dart';
import 'package:starry/features/entertainment/domain/gomoku.dart';
import 'package:starry/features/entertainment/presentation/game_widgets.dart';
import 'package:starry/features/entertainment/presentation/play_scene.dart';

class OpponentPage extends StatelessWidget {
  const OpponentPage({required this.people, required this.onCreate, super.key});
  final List<GameCompanion> people;
  final VoidCallback onCreate;
  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return PlayPage(
        title: '五子棋',
        child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
            children: [
              ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Stack(children: [
                    const Positioned.fill(child: PlayScene(PlayArt.stones)),
                    Padding(
                        padding: const EdgeInsets.fromLTRB(16, 22, 12, 50),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('选一位搭子对弈',
                                  style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xff14213b))),
                              const SizedBox(height: 6),
                              const Text('猜拳定先手，赢的一方执黑',
                                  style: TextStyle(
                                      fontSize: 14, color: Color(0xff284966))),
                            ]))
                  ])),
              const SizedBox(height: 14),
              if (people.isEmpty)
                PlayButton('先创建一位搭子', Icons.add_rounded, () {
                  Navigator.pop(context);
                  onCreate();
                })
              else
                TodayGlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Column(children: [
                      for (final person in people) ...[
                        if (person != people.first)
                          Divider(height: 1, color: c.divider),
                        ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: GamePortrait(person, size: 46),
                            title: Text(person.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: c.mainInk)),
                            trailing: Icon(Icons.chevron_right_rounded,
                                color: c.subInk),
                            onTap: () => Navigator.pop(context, person)),
                      ]
                    ]))
            ]));
  }
}

class GomokuPage extends StatefulWidget {
  const GomokuPage(
      {required this.game,
      required this.person,
      required this.profile,
      this.speech,
      super.key});
  final Gomoku game;
  final DoudizhuSpeechGateway? speech;
  final GameCompanion person;
  final UserProfile profile;
  @override
  State<GomokuPage> createState() => _GomokuPageState();
}

class _GomokuPageState extends State<GomokuPage> with WidgetsBindingObserver {
  Timer? timer, _captionTimer, _speechTimeout;
  final _audio = DoudizhuAudioController();
  int _generation = 0;
  bool _sound = true, _foreground = true;
  String? _line;
  late bool _toss;
  Gomoku get game => widget.game;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _toss = !game.ready;
    if (!_toss) _respond();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) _silence();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    _captionTimer?.cancel();
    _speechTimeout?.cancel();
    _generation++;
    unawaited(_audio.dispose());
    super.dispose();
  }

  void _silence() {
    _captionTimer?.cancel();
    _speechTimeout?.cancel();
    _generation++;
    unawaited(_audio.stopSpeech());
    if (_line != null) setState(() => _line = null);
  }

  Future<void> _speak(String fallback) async {
    if (!_foreground || game.finished) return;
    final id = ++_generation;
    bool valid() => mounted && id == _generation;
    var text = fallback;
    final gateway = widget.speech;
    if (gateway is GomokuCommentGateway) {
      final count = game.count;
      try {
        final line = await (gateway as GomokuCommentGateway).gomokuComment({
          'role_id': widget.person.id,
          'human': game.human,
          'moves': game.moves,
          'previous': game.spoken,
        }).timeout(const Duration(seconds: 4));
        if (line != null && line.trim().isNotEmpty) text = line;
      } catch (_) {
        // Offline or older servers can still use the local board reaction.
      }
      if (!valid() || game.count - count > 2) return;
    }
    var started = false;
    if (_sound && widget.speech != null) {
      final timeout = _speechTimeout = Timer(const Duration(seconds: 5), () {
        if (valid() && !started) {
          _silence();
          _captionOnly(text);
        }
      });
      try {
        final played = await _audio.speakPhrase(
            roleId: widget.person.id,
            text: text,
            gateway: widget.speech,
            onAudioStarted: () {
              if (!valid()) return;
              started = true;
              game.remember(text);
              setState(() => _line = text);
            });
        if (valid() && !played) await _audio.stopSpeech();
      } finally {
        timeout.cancel();
      }
    }
    if (!valid()) return;
    if (started) {
      setState(() => _line = null);
    } else {
      _captionOnly(text);
    }
  }

  void _captionOnly(String text) {
    game.remember(text);
    final id = ++_generation;
    setState(() => _line = text);
    _captionTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && id == _generation) setState(() => _line = null);
    });
  }

  void _begin() {
    setState(() => _toss = false);
    if (game.human == 2) game.play(game.bestMove()!);
    unawaited(_speak(game.opening()));
  }

  void _respond() {
    timer?.cancel();
    if (!game.thinking) return;
    timer = Timer(const Duration(milliseconds: 650), () {
      if (!mounted || !game.thinking) return;
      final i = game.bestMove();
      if (i != null && game.play(i)) _afterMove();
    });
  }

  void _place(int index) {
    if (_toss || game.thinking || !game.play(index)) return;
    _afterMove();
  }

  void _afterMove() {
    setState(() {});
    if (game.finished) {
      _silence();
      timer = Timer(const Duration(milliseconds: 520), () {
        if (mounted) unawaited(_settle());
      });
      return;
    }
    final comment = game.comment();
    if (comment != null) {
      _silence();
      unawaited(_speak(comment));
    }
    _respond();
  }

  Future<void> _settle() async {
    final draw = game.winning.isEmpty;
    final won = !draw && game.turn != game.human;
    final again = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) {
          final c = TodayColors.of(ctx);
          return PopScope(
              canPop: false,
              child: Dialog(
                  backgroundColor: c.solidSurface,
                  surfaceTintColor: Colors.transparent,
                  insetPadding: const EdgeInsets.symmetric(horizontal: 24),
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26)),
                  child: DecoratedBox(
                      decoration: BoxDecoration(
                          image: c.isDark ? null : inkPaperTexture),
                      child: SingleChildScrollView(
                          padding: const EdgeInsets.all(22),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(
                                draw
                                    ? '平局'
                                    : won
                                        ? '你赢了！'
                                        : '${widget.person.name}赢了！',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 23,
                                    fontWeight: FontWeight.w700,
                                    color: c.mainInk)),
                            const SizedBox(height: 8),
                            Text('共下了 ${game.count} 手',
                                style: TextStyle(color: c.subInk)),
                            const SizedBox(height: 22),
                            SizedBox(
                                width: double.infinity,
                                child: TodayPillButton(
                                    primary: true,
                                    height: 50,
                                    label: '重新开始',
                                    onPressed: () => Navigator.pop(ctx, true))),
                            const SizedBox(height: 10),
                            SizedBox(
                                width: double.infinity,
                                child: TodayPillButton(
                                    height: 48,
                                    label: '回到主页面',
                                    onPressed: () => Navigator.pop(ctx, false)))
                          ])))));
        });
    if (!mounted) return;
    if (again == true) {
      setState(() {
        game.restart();
        _toss = true;
      });
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final me = ClipOval(
        child: UserAvatar(
            username: widget.profile.username ?? '',
            avatarData: widget.profile.userAvatarData,
            size: 60,
            useAppFallback: true));
    final rival = GamePortrait(widget.person, size: 60);
    if (_toss) {
      return PlayPage(
          title: '五子棋',
          child: GomokuToss(
              game: game,
              player: me,
              rival: rival,
              name: widget.person.name,
              onReady: _begin));
    }
    final status = game.finished
        ? game.winning.isEmpty
            ? '平局'
            : game.turn != game.human
                ? '你赢了！'
                : '搭子获胜'
        : game.thinking
            ? '搭子思考中…'
            : '轮到你落子';
    Widget player(Widget avatar, String name, int stone) => Expanded(
            child: Column(children: [
          avatar,
          const SizedBox(height: 6),
          Text(name,
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w600, color: c.mainInk),
              overflow: TextOverflow.ellipsis,
              maxLines: 1),
          const SizedBox(height: 3),
          Row(mainAxisSize: MainAxisSize.min, children: [
            CustomPaint(size: const Size.square(15), painter: _Stone(stone)),
            const SizedBox(width: 4),
            Text(stone == 1 ? '黑棋' : '白棋',
                style: TextStyle(fontSize: 13, color: c.subInk)),
          ])
        ]));
    return PlayPage(
        title: '五子棋',
        action: IconButton(
            tooltip: _sound ? '关闭搭子语音' : '开启搭子语音',
            icon: Icon(
                _sound ? Icons.volume_up_outlined : Icons.volume_off_outlined,
                color: c.tagFg),
            onPressed: () {
              setState(() => _sound = !_sound);
              if (!_sound) _silence();
            }),
        child: LayoutBuilder(builder: (context, view) {
          final edge = min(
              view.maxWidth - 18, (view.maxHeight - 244).clamp(290.0, 520.0));
          return SingleChildScrollView(
              child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: view.maxHeight),
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Padding(
                            padding: const EdgeInsets.symmetric(
                                vertical: 14, horizontal: 8),
                            child: Row(children: [
                              player(me, '我', game.human),
                              Expanded(
                                  flex: 2,
                                  child: Column(children: [
                                    Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 8),
                                        decoration: BoxDecoration(
                                            color: c.tagBg,
                                            border:
                                                Border.all(color: c.cardBorder),
                                            borderRadius:
                                                BorderRadius.circular(24)),
                                        child: Text(status,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                color: c.tagFg,
                                                fontSize: 15))),
                                    const SizedBox(height: 6),
                                    Text(
                                        game.count < 2
                                            ? game.human == 1
                                                ? '你执黑先行'
                                                : '搭子执黑先行'
                                            : '已落 ${game.count} 手',
                                        style: TextStyle(
                                            color: c.subInk, fontSize: 13))
                                  ])),
                              player(rival, widget.person.name, 3 - game.human),
                            ])),
                        SizedBox.square(
                            dimension: edge,
                            child: GestureDetector(
                              key: const ValueKey('gomoku-board'),
                              behavior: HitTestBehavior.opaque,
                              onTapUp: (tap) {
                                final unit = edge / 16;
                                final x =
                                    (tap.localPosition.dx / unit).round() - 1;
                                final y =
                                    (tap.localPosition.dy / unit).round() - 1;
                                if (x >= 0 && x < 15 && y >= 0 && y < 15) {
                                  _place(y * 15 + x);
                                }
                              },
                              child: CustomPaint(
                                  painter: _Board(
                                      game,
                                      game.count,
                                      game.last,
                                      Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.fontFamily)),
                            )),
                        SizedBox(
                            height: 94,
                            child: Center(
                                child: _line == null
                                    ? null
                                    : Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 16),
                                        child: TodayGlassCard(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 14, vertical: 10),
                                            child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  inkArt('mini-bubble', 28),
                                                  const SizedBox(width: 10),
                                                  Flexible(
                                                      child: Text(_line!,
                                                          maxLines: 3,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: TextStyle(
                                                              color: c.mainInk,
                                                              fontSize: 15,
                                                              height: 1.35)))
                                                ]))))),
                        ShaderMask(
                            blendMode: BlendMode.dstIn,
                            shaderCallback: (r) => const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, Colors.black],
                                stops: [0, .5]).createShader(r),
                            child: SizedBox(
                                width: view.maxWidth,
                                height: min(view.maxWidth / 3, 115.0),
                                child: const PlayScene(PlayArt.meadow))),
                      ])));
        }));
  }
}

class _Stone extends CustomPainter {
  const _Stone(this.stone);
  final int stone;
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final center = Offset(r, r);
    canvas.drawCircle(
        center + Offset(0, r * .13),
        r,
        Paint()
          ..color = const Color(0x60452518)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .15));
    canvas.drawCircle(
        center,
        r,
        Paint()
          ..shader = RadialGradient(
                  center: const Alignment(-.38, -.5),
                  radius: .78,
                  colors: stone == 1
                      ? const [
                          Color(0xff83839b),
                          Color(0xff302e45),
                          Color(0xff121524)
                        ]
                      : const [
                          Colors.white,
                          Color(0xfffffbf5),
                          Color(0xffd6c6c3)
                        ])
              .createShader(Offset.zero & size));
    canvas.drawCircle(
        center,
        r,
        Paint()
          ..color =
              (stone == 1 ? const Color(0xff101125) : const Color(0xff997b6c))
          ..strokeWidth = .7
          ..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(_Stone old) => old.stone != stone;
}

class _Board extends CustomPainter {
  _Board(this.game, this.count, this.last, this.fontFamily);
  final String? fontFamily;
  final Gomoku game;

  final int count;
  final int? last;
  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 16;
    Offset point(int index) =>
        Offset((index % 15 + 1) * u, (index ~/ 15 + 1) * u);
    final rect = RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(1), const Radius.circular(16));
    canvas.drawRRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xffffd698),
                Color(0xffffe9bd),
                Color(0xffffd49b)
              ]).createShader(rect.outerRect));
    canvas.drawRRect(
        rect,
        Paint()
          ..color = const Color(0xffcf884b)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4);
    canvas.save();
    canvas.clipRRect(rect);
    final grain = Random(92);
    final lines = Paint()
      ..color = const Color(0x0c9b5124)
      ..strokeWidth = .7;
    for (var i = 0; i < 550; i++) {
      final x = grain.nextDouble() * size.width,
          y = grain.nextDouble() * size.height;
      canvas.drawLine(
          Offset(x, y),
          Offset(x + grain.nextDouble() * u * 4, y + grain.nextDouble() * 2),
          lines);
    }
    canvas.restore();
    final grid = Paint()..color = const Color(0xff935429);
    for (var i = 0; i < 15; i++) {
      grid.strokeWidth = i == 0 || i == 14 ? 1.25 : .72;
      canvas.drawLine(point(i), point(210 + i), grid);
      canvas.drawLine(point(i * 15), point(i * 15 + 14), grid);
      final text = TextPainter(
          text: TextSpan(
              text: '${i + 1}',
              style: TextStyle(
                  color: const Color(0xff603715),
                  fontFamily: fontFamily,
                  fontSize: u * .45,
                  fontWeight: FontWeight.w600)),
          textDirection: TextDirection.ltr)
        ..layout();
      final shift = Offset(text.width / 2, text.height / 2);
      text.paint(canvas, Offset((i + 1) * u, u * .49) - shift);
      text.paint(canvas, Offset(u * .49, (i + 1) * u) - shift);
      text.dispose();
    }
    for (final index in [48, 56, 112, 168, 176]) {
      canvas.drawCircle(point(index), u * .13, grid);
    }
    for (int i = 0; i < 225; i++) {
      if (game.at(i) == 0) continue;
      final r = u * .428;
      canvas.save();
      canvas.translate(point(i).dx - r, point(i).dy - r);
      _Stone(game.at(i)).paint(canvas, Size.square(r * 2));
      canvas.restore();
      if (i == last || game.winning.contains(i)) {
        canvas.drawCircle(
            point(i),
            r + 1,
            Paint()
              ..color = (game.winning.isEmpty
                  ? const Color(0xffe9563f)
                  : const Color(0xff168665))
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2);
      }
    }
  }

  @override
  bool shouldRepaint(_Board old) =>
      old.fontFamily != fontFamily ||
      old.game != game ||
      old.count != count ||
      old.last != last;
}
