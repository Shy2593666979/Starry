import 'package:starry/core/widgets/starry_confirm_dialog.dart';
import 'package:starry/core/widgets/center_toast.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/chat/data/chat_gateway.dart';
import 'package:starry/features/entertainment/domain/game_setup.dart';
import 'package:starry/features/entertainment/data/party_game_gateway.dart';
import 'package:starry/features/entertainment/presentation/doudizhu_page.dart';
import 'package:starry/features/entertainment/presentation/party_game_room_page.dart';
import 'package:starry/features/entertainment/presentation/game_setup_page.dart';
import 'package:starry/features/entertainment/presentation/party_home.dart';
import 'package:starry/features/entertainment/presentation/entertainment_art.dart';
import 'package:starry/features/group_chat/data/group_gateway.dart';
import 'package:flutter/material.dart';
import 'package:starry/features/entertainment/domain/gomoku.dart';
import 'package:starry/features/entertainment/presentation/gomoku_page.dart';
import 'package:starry/features/entertainment/presentation/personality_page.dart';

class EntertainmentPage extends StatefulWidget {
  const EntertainmentPage(
      {required this.roles,
      required this.groups,
      required this.profile,
      required this.onCreate,
      required this.onCreateRole,
      this.onReady,
      super.key});
  final RoleGateway roles;
  final GroupGateway groups;
  final UserProfile profile;
  final VoidCallback onCreate, onCreateRole;
  final VoidCallback? onReady;
  @override
  State<EntertainmentPage> createState() => EntertainmentPageState();
}

class EntertainmentPageState extends State<EntertainmentPage> {
  bool _startupReported = false;
  DateTime? _lastRefresh;
  Future<void>? _refreshTask;

  Future<void> refreshIfStale() async {
    if (_lastRefresh != null &&
        DateTime.now().difference(_lastRefresh!) <
            const Duration(seconds: 60)) {
      return;
    }
    await refresh();
  }

  List<GameCompanion> _people = [];
  List<ChatGroup> _groups = [];
  bool _loading = true, _failed = false, _groupsFailed = false;
  int _generation = 0;
  Map<String, dynamic>? _session;
  bool _starting = false;
  Gomoku? _board;
  String? _opponentId;

  Future<void> _playGomoku([GameCompanion? previous]) async {
    final person = previous ??
        await Navigator.push<GameCompanion>(
            context,
            MaterialPageRoute(
                builder: (_) => OpponentPage(
                    people: _people, onCreate: widget.onCreateRole)));
    if (!mounted || person == null) return;
    // A cancelled challenge must not displace an unfinished game.
    final board = _opponentId == person.id && _board?.finished == false
        ? _board!
        : Gomoku();
    await Navigator.push<void>(
        context,
        MaterialPageRoute(
            builder: (_) => GomokuPage(
                game: board,
                person: person,
                profile: widget.profile,
                speech: widget.roles is DoudizhuSpeechGateway
                    ? widget.roles as DoudizhuSpeechGateway
                    : null)));
    if (!mounted) return;
    if (board.ready || identical(board, _board)) {
      setState(() {
        _opponentId = person.id;
        _board = board.finished ? null : board;
      });
    }
  }

  PartyGameGateway? get games => widget.roles is PartyGameGateway
      ? widget.roles as PartyGameGateway
      : null;
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() =>
      _refreshTask ??= _load().whenComplete(() => _refreshTask = null);

  Future<void> _load() async {
    final generation = ++_generation;
    if (mounted) {
      setState(() {
        _loading = _people.isEmpty;
        _failed = false;
      });
    }
    final results = await Future.wait<Object?>([
      widget.roles
          .listRoles()
          .then<Object?>((v) => v)
          .catchError((Object _) => null),
      widget.groups
          .listGroups()
          .then<Object?>((v) => v)
          .catchError((Object _) => null),
      if (games != null)
        games!
            .listPartyGames()
            .then<Object?>((v) => v)
            .catchError((Object _) => null),
    ]);
    if (!mounted || generation != _generation) return;
    setState(() {
      if (results[0] is List<RoleOption>) {
        _people = (results[0]! as List<RoleOption>)
            .where((p) => !p.archived)
            .map(GameCompanion.fromRole)
            .toList();
      } else {
        _failed = true;
      }
      _groupsFailed = results[1] == null;
      _groups = (results[1] as List<ChatGroup>? ?? [])
          .where((g) => !g.archived)
          .toList();
      _loading = false;
      if (results.every((value) => value != null)) {
        _lastRefresh = DateTime.now();
      }
      if (results.length > 2 && results[2] is List<Map<String, dynamic>>) {
        final unfinished = (results[2] as List<Map<String, dynamic>>)
            .where((v) => v['phase'] != 'finished');
        _session = unfinished.firstOrNull;
      }
    });
    if (!_startupReported && widget.onReady != null) {
      await Future.wait(_people.take(4).map((person) => precacheImage(
              EntertainmentPortrait.imageProviderFor(person, cacheWidth: 220),
              context,
              onError: (_, __) {})))
          .timeout(const Duration(seconds: 3), onTimeout: () => []);
      if (mounted && generation == _generation && !_startupReported) {
        _startupReported = true;
        widget.onReady?.call();
      }
    }
  }

  Future<void> _start(CompanionGame game) async {
    if (_loading || _starting) return;
    if (game != CompanionGame.doudizhu && games == null) {
      showCenterToast(context, '游戏服务尚未连接，请更新客户端配置');
      return;
    }
    if (_failed && _people.isEmpty) {
      showCenterToast(context, '搭子读取失败，请先重试');
      return;
    }
    final setup = await Navigator.of(context).push<GameSetup>(MaterialPageRoute(
        builder: (_) => GameSetupPage(
            game: game,
            people: _people,
            groups: _groups,
            profile: widget.profile,
            groupsFailed: _groupsFailed,
            onCreateRole: widget.onCreateRole)));
    if (setup == null || !mounted) return;
    if (setup.game == CompanionGame.doudizhu) {
      await Navigator.of(context).push<void>(MaterialPageRoute(
          builder: (_) => DoudizhuPage(
                decisions: widget.roles is CardDecisionGateway
                    ? widget.roles as CardDecisionGateway
                    : null,
                speech: widget.roles is DoudizhuSpeechGateway
                    ? widget.roles as DoudizhuSpeechGateway
                    : null,
                companions: setup.companions,
                profile: widget.profile,
              )));
      return;
    }
    if (_session != null && _session!['phase'] != 'finished') {
      final previous = _session!['mode'] == 'truth' ? '真心话小聚' : '搭子推理局';
      final replace = await showStarryConfirmDialog(context,
          title: '结束「$previous」并开新局？',
          message: '原局结束后不能继续，聊天记录会保留。',
          cancelLabel: '保留原局',
          confirmLabel: '结束并开新局',
          destructive: true);
      if (replace != true || !mounted) return;
    }
    setState(() => _starting = true);
    try {
      if (_session != null && _session!['phase'] != 'finished') {
        await games!.partyGameAction(
            _session!['id'] as String,
            'end',
            '',
            _session!['revision'] as int,
            'new-game-${DateTime.now().microsecondsSinceEpoch}');
      }
      final next = await games!.createPartyGame(setup);
      if (!mounted) return;
      setState(() => _session = next);
      await _resume();
    } catch (error) {
      if (mounted) showCenterToast(context, error.toString());
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _resume() async {
    final session = _session;
    if (session == null || games == null) return;
    await Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => PartyGameRoomPage(
            gateway: games!, initial: session, profile: widget.profile)));
    if (mounted) {
      try {
        final next = await games!.getPartyGame(session['id'] as String);
        if (mounted) setState(() => _session = next);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final opponent = _people.where((p) => p.id == _opponentId).firstOrNull;
    final boardActive =
        opponent != null && _board?.ready == true && _board?.finished == false;
    return EntertainmentHome(
      loading: _loading || _starting,
      failed: _failed,
      onRefresh: refresh,
      onGomoku: () => _playGomoku(),
      onQuiz: () => Navigator.push<void>(
          context, MaterialPageRoute(builder: (_) => const PersonalityPage())),
      boardTitle: boardActive ? '和${opponent.name}下五子棋' : null,
      onBoard: boardActive ? () => _playGomoku(opponent) : null,
      onStart: _start,
      resumeTitle: _session != null && _session!['phase'] != 'finished'
          ? (_session!['mode'] == 'truth' ? '真心话小聚' : '搭子推理局')
          : null,
      resumeSubtitle:
          _session?['round'] == null ? '' : '第 ${_session!['round']} 轮',
      onResume: _resume,
    );
  }
}
