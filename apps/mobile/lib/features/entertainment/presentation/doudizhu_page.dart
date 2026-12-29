import 'package:starry/core/theme/app_theme.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:starry/core/design/starry_icon.dart';
import 'package:starry/core/role_avatar_store.dart';
import 'package:starry/core/widgets/center_toast.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/entertainment/data/doudizhu_audio.dart';
import 'package:starry/features/entertainment/data/party_game_gateway.dart';
import 'package:starry/features/entertainment/domain/doudizhu_engine.dart';
import 'package:starry/features/entertainment/domain/game_setup.dart';
import 'package:starry/shared/widgets/assistant_avatar.dart';
import 'package:starry/shared/widgets/avatar_frame.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum _GamePhase { bidding, playing, finished }

/// Warm sunlit tabletop Dou Dizhu (斗地主) room matching B-20.png.
class DoudizhuPage extends StatefulWidget {
  const DoudizhuPage({
    required this.companions,
    required this.profile,
    this.decisions,
    this.speech,
    this.seed,
    super.key,
  });

  /// Exactly 2 selected companions: [leftCompanion, rightCompanion].
  final List<GameCompanion> companions;
  final UserProfile profile;

  final CardDecisionGateway? decisions;
  final DoudizhuSpeechGateway? speech;
  final int? seed;

  @override
  State<DoudizhuPage> createState() => _DoudizhuPageState();
}

class _DoudizhuPageState extends State<DoudizhuPage>
    with WidgetsBindingObserver {
  static const _turnSeconds = 15;
  static const _aiPhraseCooldown = Duration(seconds: 8);

  late math.Random _rng;
  late List<List<PlayingCard>> _hands; // 0: me, 1: left, 2: right
  late List<PlayingCard> _bottomCards;
  final _selectedIds = <int>{};

  _GamePhase _phase = _GamePhase.playing;
  int _landlordSeat = 0; // 0: me, 1: left, 2: right
  int _currentTurn = 0;
  int _multiplier = 2;
  int _secondsLeft = _turnSeconds;
  bool _soundOn = true;
  bool _bgmOn = true;
  bool _voiceOn = true;

  final _audio = DoudizhuAudioController();

  DoudizhuCombo? _tableCombo;
  int? _lastPlayerSeat;
  final List<String?> _seatBanners = [null, null, null];
  final List<String?> _seatBubbles = [null, null, null];
  final List<int> _bubbleEpochs = [0, 0, 0];
  bool _aiVoiceBusy = false;
  int _aiVoiceGeneration = 0;
  DateTime? _lastAiFinishedAt;
  bool _remindedThisTurn = false;

  // Bidding state (for classic bid mode)
  int _bidTurn = 0;
  final _bids = <bool>[];
  final _history = <Map<String, dynamic>>[];
  int _generation = 0;
  int _round = 0;
  bool get _robbing => _bids.contains(true);

  // Spring (春天) detection
  int _landlordPlays = 0;
  int _farmerPlays = 0;
  int? _winnerSeat;
  bool _isSpring = false;

  // Hint cycling
  List<DoudizhuCombo> _cachedHints = const [];
  int _hintIndex = 0;

  Timer? _countdownTimer;
  Timer? _aiTimer;
  Timer? _replyTimer;
  final List<Timer?> _bubbleTimers = [null, null, null];

  GameCompanion get _leftCompanion => widget.companions[0];
  GameCompanion get _rightCompanion => widget.companions[1];
  String get _myLabel => _landlordSeat == 0 ? '我 · 地主' : '我 · 农民';

  bool get _isMyOpeningOrFreeLead =>
      _phase == _GamePhase.playing &&
      _currentTurn == 0 &&
      (_tableCombo == null || _lastPlayerSeat == 0);

  bool get _isMyFollowTurn =>
      _phase == _GamePhase.playing &&
      _currentTurn == 0 &&
      _tableCombo != null &&
      _lastPlayerSeat != 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _rng = widget.seed != null ? math.Random(widget.seed) : math.Random();
    _startNewRound(initial: true);
    unawaited(_audio.startBgm());
  }

  void _cancelAiSpeechState() {
    _aiVoiceGeneration++;
    _aiVoiceBusy = false;
    unawaited(_audio.stopSpeech());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_soundOn && _bgmOn) unawaited(_audio.resumeBgm());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(_audio.pauseBgm());
      _cancelAiSpeechState();
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    _aiTimer?.cancel();
    _replyTimer?.cancel();
    for (final t in _bubbleTimers) {
      t?.cancel();
    }
    _aiVoiceGeneration++;
    _aiVoiceBusy = false;
    unawaited(_audio.dispose());
    super.dispose();
  }

  void _syncAudioSettings() {
    unawaited(_audio.setBgmEnabled(_soundOn && _bgmOn));
    unawaited(_audio.setVoiceEnabled(_soundOn && _voiceOn));
    if (!_soundOn || !_voiceOn) {
      _cancelAiSpeechState();
    }
  }

  void _startNewRound({bool initial = false}) {
    _generation++;
    _round++;
    _bids.clear();
    _history.clear();
    for (final timer in _bubbleTimers) {
      timer?.cancel();
    }
    _countdownTimer?.cancel();
    _aiTimer?.cancel();
    _replyTimer?.cancel();
    _aiVoiceGeneration++;
    _aiVoiceBusy = false;
    if (!initial) unawaited(_audio.stopSpeech());
    final dealt = DoudizhuEngine.deal(_rng);
    _hands = dealt.hands;
    _bottomCards = dealt.bottom;
    _selectedIds.clear();
    _tableCombo = null;
    _lastPlayerSeat = null;
    _seatBanners[0] = _seatBanners[1] = _seatBanners[2] = null;
    _seatBubbles[0] = _seatBubbles[1] = _seatBubbles[2] = null;
    _lastAiFinishedAt = null;
    _remindedThisTurn = false;
    _cachedHints = const [];
    _hintIndex = 0;
    _landlordPlays = 0;
    _farmerPlays = 0;
    _winnerSeat = null;
    _isSpring = false;

    _landlordSeat = -1;
    _phase = _GamePhase.bidding;
    _bidTurn = 0;
    _currentTurn = 0;
    _multiplier = 1;
    _startCountdown();

    if (!initial && mounted) setState(() {});
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    _secondsLeft = _turnSeconds;
    _remindedThisTurn = false;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_phase == _GamePhase.finished) {
        timer.cancel();
        return;
      }
      if (_secondsLeft > 1) {
        setState(() => _secondsLeft--);
        if (_phase == _GamePhase.playing &&
            _currentTurn == 0 &&
            _secondsLeft == 6 &&
            !_remindedThisTurn) {
          _remindedThisTurn = true;
          final seat = _rng.nextBool() ? 1 : 2;
          _showBubble(seat, '快点呀，我等到花儿都谢了～');
        }
      } else {
        timer.cancel();
        _onTimeout();
      }
    });
  }

  void _onTimeout() {
    if (!mounted) return;
    if (_phase == _GamePhase.bidding && _bidTurn == 0) {
      _handleBid(0, false);
      return;
    }
    if (_phase == _GamePhase.playing && _currentTurn == 0) {
      if (_isMyFollowTurn) {
        _passTurn(0);
      } else {
        final hints = DoudizhuEngine.findHints(_hands[0], null);
        if (hints.isNotEmpty) {
          _commitPlay(0, hints.first);
        }
      }
    }
  }

  bool _canSpeakCasualAiPhrase() {
    if (_aiVoiceBusy) return false;
    final last = _lastAiFinishedAt;
    return last == null || DateTime.now().difference(last) >= _aiPhraseCooldown;
  }

  String _pickPhrase(List<String> options) =>
      options[_rng.nextInt(options.length)];

  void _showBubble(int seat, String message, {bool speak = true}) {
    if (seat == 0) {
      _bubbleTimers[0]?.cancel();
      final epoch = ++_bubbleEpochs[0];
      setState(() => _seatBubbles[0] = message);
      _bubbleTimers[0] = Timer(const Duration(milliseconds: 2800), () {
        if (mounted && _bubbleEpochs[0] == epoch) {
          setState(() => _seatBubbles[0] = null);
        }
      });
      return;
    }

    // Never interrupt or overlap an in-flight / currently speaking AI phrase.
    if (_aiVoiceBusy) return;

    final shouldSpeak = speak && _soundOn && _voiceOn && widget.speech != null;
    _aiVoiceBusy = true;
    final voiceGen = ++_aiVoiceGeneration;
    final roundAtStart = _round;

    if (!shouldSpeak) {
      _bubbleTimers[1]?.cancel();
      _bubbleTimers[2]?.cancel();
      final epoch = ++_bubbleEpochs[seat];
      setState(() {
        _seatBubbles[1] = seat == 1 ? message : null;
        _seatBubbles[2] = seat == 2 ? message : null;
      });
      _bubbleTimers[seat] = Timer(const Duration(milliseconds: 2600), () {
        if (voiceGen != _aiVoiceGeneration) return;
        _aiVoiceBusy = false;
        _lastAiFinishedAt = DateTime.now();
        if (mounted && _bubbleEpochs[seat] == epoch) {
          setState(() => _seatBubbles[seat] = null);
        }
      });
      return;
    }

    var revealed = false;
    int? activeEpoch;
    unawaited(_audio
        .speakPhrase(
      roleId: widget.companions[seat - 1].id,
      text: message,
      gateway: widget.speech,
      onAudioStarted: () {
        if (!mounted ||
            voiceGen != _aiVoiceGeneration ||
            roundAtStart != _round) {
          return;
        }
        revealed = true;
        _bubbleTimers[1]?.cancel();
        _bubbleTimers[2]?.cancel();
        activeEpoch = ++_bubbleEpochs[seat];
        setState(() {
          _seatBubbles[1] = seat == 1 ? message : null;
          _seatBubbles[2] = seat == 2 ? message : null;
        });
      },
    )
        .whenComplete(() {
      if (voiceGen != _aiVoiceGeneration) return;
      _aiVoiceBusy = false;
      _lastAiFinishedAt = DateTime.now();
      if (!mounted) return;
      if (revealed && activeEpoch != null) {
        final epoch = activeEpoch!;
        _bubbleTimers[seat]?.cancel();
        _bubbleTimers[seat] = Timer(const Duration(milliseconds: 700), () {
          if (mounted && _bubbleEpochs[seat] == epoch) {
            setState(() => _seatBubbles[seat] = null);
          }
        });
      }
    }));
  }

  void _handleBid(int seat, bool call) {
    if (_phase != _GamePhase.bidding || _bidTurn != seat) return;
    _countdownTimer?.cancel();
    final rob = _robbing;
    _bids.add(call);
    setState(() {
      if (rob && call) _multiplier *= 2;
      _seatBanners[seat] = rob ? (call ? '抢地主' : '不抢') : (call ? '叫地主' : '不叫');
    });
    if (seat != 0) {
      if (call) {
        _showBubble(
          seat,
          rob
              ? _pickPhrase(const ['抢地主！这局看我的！', '我也抢，手气正旺！'])
              : _pickPhrase(const ['这把牌不错，我叫地主！', '我来当这局地主！']),
        );
      } else if (_rng.nextDouble() < 0.22 && _canSpeakCasualAiPhrase()) {
        _showBubble(
          seat,
          rob
              ? _pickPhrase(const ['算啦，先让你当吧～', '这牌不抢了，稳着打！'])
              : _pickPhrase(const ['这牌有点散，不叫啦～', '不太好，先过一把～']),
        );
      }
    }
    if (_bids.length >= 3) {
      final caller = _bids.indexOf(true);
      if (caller < 0) {
        showCenterToast(context, '无人叫地主，重新发牌');
        _startNewRound();
        return;
      }
      final last = _bids.lastIndexOf(true);
      if (last == caller || _bids.length == 4) {
        _assignLandlord(last == 3 ? caller : last);
        return;
      }
      // The first caller gets one final chance after another player robs.
      _bidTurn = caller;
    } else {
      _bidTurn = _bids.length;
    }
    if (_bidTurn == 0) {
      _startCountdown();
    } else {
      _scheduleAiTurn(_bidTurn);
    }
  }

  void _assignLandlord(int seat) {
    _aiTimer?.cancel();
    setState(() {
      _landlordSeat = seat;
      _hands[seat] = [..._hands[seat], ..._bottomCards]..sort();
      _phase = _GamePhase.playing;
      _currentTurn = seat;
      _multiplier *= 2;
      _seatBanners[0] = _seatBanners[1] = _seatBanners[2] = null;
    });
    if (seat != 0) {
      _scheduleAiTurn(seat);
    } else {
      _startCountdown();
    }
  }

  void _toggleCard(PlayingCard card) {
    if (_phase != _GamePhase.playing) return;
    if (_soundOn) HapticFeedback.selectionClick();
    setState(() {
      if (_selectedIds.contains(card.id)) {
        _selectedIds.remove(card.id);
      } else {
        _selectedIds.add(card.id);
      }
    });
  }

  void _onHint() {
    if (_phase != _GamePhase.playing || _currentTurn != 0) return;
    final target = _isMyOpeningOrFreeLead ? null : _tableCombo;
    if (_cachedHints.isEmpty) {
      _cachedHints = DoudizhuEngine.findHints(_hands[0], target);
      _hintIndex = 0;
    }
    if (_cachedHints.isEmpty) {
      showCenterToast(context, '没有大过上家的牌，点「不出」跳过');
      return;
    }
    final suggestion = _cachedHints[_hintIndex % _cachedHints.length];
    _hintIndex++;
    if (_soundOn) HapticFeedback.lightImpact();
    setState(() {
      _selectedIds
        ..clear()
        ..addAll(suggestion.cards.map((c) => c.id));
    });
  }

  void _onPlaySelected() {
    if (_phase != _GamePhase.playing || _currentTurn != 0) return;
    if (_selectedIds.isEmpty) {
      showCenterToast(context, '请先点选要出的牌');
      return;
    }
    final picked = _hands[0].where((c) => _selectedIds.contains(c.id)).toList()
      ..sort();
    final combo = DoudizhuEngine.classify(picked);
    if (combo == null) {
      showCenterToast(context, '所选牌型不合法，换个组合试试');
      return;
    }
    final target = _isMyOpeningOrFreeLead ? null : _tableCombo;
    if (!combo.beats(target)) {
      showCenterToast(context, '压不过上家的${target?.label ?? '牌'}');
      return;
    }
    _commitPlay(0, combo);
  }

  void _commitPlay(int seat, DoudizhuCombo combo) {
    _countdownTimer?.cancel();
    _aiTimer?.cancel();
    if (_soundOn) {
      SystemSound.play(SystemSoundType.click);
      HapticFeedback.mediumImpact();
    }

    _history.add(_action(seat, combo));
    final playedIds = combo.cards.map((c) => c.id).toSet();
    final nextHand =
        _hands[seat].where((c) => !playedIds.contains(c.id)).toList();

    setState(() {
      _hands[seat] = nextHand;
      if (seat == 0) _selectedIds.clear();
      _cachedHints = const [];
      _hintIndex = 0;
      _tableCombo = combo;
      _lastPlayerSeat = seat;
      _seatBanners[seat] = null;
      if (seat == _landlordSeat) {
        _landlordPlays++;
      } else {
        _farmerPlays++;
      }
      if (combo.isBomb || combo.isRocket) {
        _multiplier *= 2;
      }
    });

    if (seat == 0) {
      if (combo.isRocket) {
        _showBubble(_rng.nextBool() ? 1 : 2, '王炸！！倍数翻倍啦！');
      } else if (combo.isBomb) {
        _showBubble(_rng.nextBool() ? 1 : 2, '哇，炸弹！这也太猛了吧！');
      } else if ((combo.type == DoudizhuComboType.straight ||
              combo.type == DoudizhuComboType.pairStraight ||
              combo.type == DoudizhuComboType.airplane ||
              combo.type == DoudizhuComboType.airplaneSingles ||
              combo.type == DoudizhuComboType.airplanePairs) &&
          _canSpeakCasualAiPhrase()) {
        _showBubble(_rng.nextBool() ? 1 : 2, '这手牌打得漂亮！');
      }
    }

    // Check victory
    if (nextHand.isEmpty) {
      final landlordWon = seat == _landlordSeat;
      final spring = (landlordWon && _farmerPlays == 0) ||
          (!landlordWon && _landlordPlays <= 1);
      setState(() {
        _winnerSeat = seat;
        _isSpring = spring;
        if (spring) _multiplier *= 2;
        _phase = _GamePhase.finished;
      });
      if (seat != 0) {
        _showBubble(seat, '耶，这局拿下！不要走，再来一局！');
      } else {
        _showBubble(_rng.nextBool() ? 1 : 2, '打得漂亮，这局算你厉害！');
      }
      return;
    }

    final nextSeat = (seat + 1) % 3;
    // Clear next player's old play banner so the table stays clean
    setState(() {
      _currentTurn = nextSeat;
      _seatBanners[nextSeat] = null;
    });

    if (nextSeat == 0) {
      _startCountdown();
    } else {
      _scheduleAiTurn(nextSeat);
    }
  }

  void _passTurn(int seat) {
    if (_phase != _GamePhase.playing || _currentTurn != seat) return;
    if (_lastPlayerSeat == null || _lastPlayerSeat == seat) return;
    _countdownTimer?.cancel();
    _aiTimer?.cancel();

    final nextSeat = (seat + 1) % 3;
    _history.add(_action(seat, null));
    final clearsTrick = nextSeat == _lastPlayerSeat;

    setState(() {
      if (seat == 0) _selectedIds.clear();
      _cachedHints = const [];
      _hintIndex = 0;
      _seatBanners[seat] = '不出';
      _currentTurn = nextSeat;
      if (clearsTrick) {
        _tableCombo = null;
        _seatBanners[0] = _seatBanners[1] = _seatBanners[2] = null;
      } else {
        _seatBanners[nextSeat] = null;
      }
    });

    if (seat != 0 && _canSpeakCasualAiPhrase() && _rng.nextDouble() < 0.18) {
      _showBubble(
        seat,
        _pickPhrase(const [
          '要不起，先让你一手～',
          '哎呀，差点就被压住了～',
          '先过一手，下轮看我的！',
        ]),
      );
    }

    if (nextSeat == 0) {
      _startCountdown();
    } else {
      _scheduleAiTurn(nextSeat);
    }
  }

  List<int> _ranks(List<PlayingCard> cards) =>
      cards.map((c) => c.weight).toList();
  Map<String, dynamic> _action(int seat, DoudizhuCombo? combo) =>
      {'seat': seat, 'cards': _ranks(combo?.cards ?? const [])};

  void _scheduleAiTurn(int seat) {
    _aiTimer?.cancel();
    final token = ++_generation;
    final bidding = _phase == _GamePhase.bidding;
    final hand = _hands[seat];
    final target = bidding ? null : _tableCombo;
    final moves = <DoudizhuCombo?>[
      if (!bidding) ...DoudizhuEngine.findHints(hand, target),
      if (target != null) null,
    ];
    final canFinish = !bidding && moves.first?.cards.length == hand.length;
    final gateway = widget.decisions;
    final request = <String, dynamic>{
      'role_id': widget.companions[seat - 1].id,
      'seat': seat,
      'landlord': _landlordSeat,
      'hand': _ranks(hand),
      'counts': _hands.map((h) => h.length).toList(),
      'bottom': bidding ? <int>[] : _ranks(_bottomCards),
      'multiplier': _multiplier,
      'history': [..._history],
      'target': target == null ? null : _action(_lastPlayerSeat!, target),
      'moves': moves.map((m) => _ranks(m?.cards ?? const [])).toList(),
      'bids': [..._bids],
    };
    // Start I/O during the previous card animation. A forced play needs no network.
    Future<int?> choose() async {
      if (canFinish || (!bidding && moves.length == 1)) return 0;
      if (gateway == null) return null;
      try {
        return await gateway
            .decideCards(request)
            .timeout(const Duration(seconds: 3));
      } on Exception catch (error) {
        debugPrint('Card decision fallback: ${error.runtimeType}');
        return null;
      }
    }

    final pending = choose();
    _aiTimer = Timer(const Duration(milliseconds: 800), () async {
      final choice = await pending;
      if (!mounted ||
          token != _generation ||
          (bidding ? _bidTurn : _currentTurn) != seat) {
        return;
      }
      if (bidding) {
        final call = choice == 0 || choice == 1
            ? choice == 1
            : DoudizhuEngine.evaluateBidStrength(hand) >= (_robbing ? 44 : 36);
        _handleBid(seat, call);
        return;
      }
      final oppMin = seat == _landlordSeat
          ? math.min(
              _hands[(seat + 1) % 3].length, _hands[(seat + 2) % 3].length)
          : _hands[_landlordSeat].length;
      final move = choice != null && choice >= 0 && choice < moves.length
          ? moves[choice]
          : DoudizhuEngine.chooseAiMove(
              hand: hand,
              tableCombo: target,
              seat: seat,
              landlordSeat: _landlordSeat,
              lastPlayerSeat: _lastPlayerSeat,
              opponentMinCards: oppMin,
            );
      if (move == null) {
        _passTurn(seat);
      } else {
        final remaining = _hands[seat].length - move.cards.length;
        if (move.isRocket) {
          _showBubble(seat, '王炸！全收啦！');
        } else if (move.isBomb) {
          _showBubble(seat, '炸弹来咯，倍数翻倍！');
        } else if (remaining == 1) {
          _showBubble(seat, '我就剩最后一张啦！');
        } else if (remaining == 2) {
          _showBubble(seat, '只剩两张牌咯，小心啦！');
        } else if (move.type == DoudizhuComboType.straight) {
          _showBubble(seat, '顺子走起，接得住吗？');
        } else if (move.type == DoudizhuComboType.pairStraight) {
          _showBubble(seat, '连对压上，小心咯！');
        } else if (move.type == DoudizhuComboType.airplane ||
            move.type == DoudizhuComboType.airplaneSingles ||
            move.type == DoudizhuComboType.airplanePairs) {
          _showBubble(seat, '飞机起飞咯！');
        } else if (remaining > 0 &&
            _canSpeakCasualAiPhrase() &&
            _rng.nextDouble() < 0.20) {
          _showBubble(
            seat,
            remaining <= 5
                ? '这手牌稳了，准备收尾！'
                : _pickPhrase(const [
                    '手气太顺啦，再来一手！',
                    '别急，看我这手怎么接！',
                    '这手牌稳着打，接招吧！',
                    '不要走，决战到天亮！',
                  ]),
          );
        }
        _commitPlay(seat, move);
      }
    });
  }

  String _aiReplyForUserPhrase(String line) {
    if (line.contains('花儿都谢了')) return '来啦来啦，别催嘛～';
    if (line.contains('准备收尾')) return '别太早得意，看我拦你！';
    if (line.contains('决战到天亮')) return '决战到天亮，谁怕谁！';
    if (line.contains('手气太顺')) return '这手气我也沾沾光！';
    if (line.contains('开心')) return '哈哈，你这手气真不错呀！';
    if (line.contains('漂亮')) return '谢谢夸奖，后面还有精彩的！';
    if (line.contains('压住了')) return '哈哈，差点就拿下你了！';
    if (line.contains('倍数')) return '倍数拉满，刺激起来！';
    return '来呀，这局可太有意思了！';
  }

  void _openQuickChat({bool phrases = false}) {
    final presets = phrases
        ? const [
            '快点呀，我等到花儿都谢了～',
            '这手牌稳了，准备收尾！',
            '不要走，决战到天亮！',
            '手气太顺啦，再来一手！',
          ]
        : const [
            '😊 开心，手气真不错',
            '👏 这手牌打得漂亮！',
            '😅 哎呀，差点就被压住了',
            '🔥 倍数翻起来！',
          ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFFFDF5EB),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                phrases ? '牌桌快捷语' : '牌桌互动表情',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2D1F17),
                ),
              ),
              const SizedBox(height: 12),
              for (final line in presets)
                ListTile(
                  dense: true,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  title: Text(
                    line,
                    style: const TextStyle(
                      fontSize: 14.5,
                      color: Color(0xFF33241B),
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheet);
                    _showBubble(0, line, speak: false);
                    final replySeat = _rng.nextBool() ? 1 : 2;
                    final replyText = _aiReplyForUserPhrase(line);
                    final roundAtSend = _round;
                    _replyTimer?.cancel();
                    _replyTimer = Timer(const Duration(milliseconds: 650), () {
                      if (!mounted || roundAtSend != _round) return;
                      _showBubble(replySeat, replyText);
                    });
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openSettings() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFFFDF5EB),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '牌局设置',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF2D1F17),
                  ),
                ),
                const SizedBox(height: 10),
                ListTile(
                  leading: const Icon(Icons.refresh_rounded,
                      color: StarryPalette.primary),
                  title: const Text('重新发牌'),
                  onTap: () {
                    Navigator.pop(sheet);
                    _startNewRound();
                  },
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.music_note_rounded,
                      color: StarryPalette.primary),
                  title: const Text('背景音乐'),
                  activeThumbColor: StarryPalette.primary,
                  activeTrackColor: StarryPalette.blush,
                  value: _soundOn && _bgmOn,
                  onChanged: (v) {
                    setState(() {
                      _bgmOn = v;
                      if (v) _soundOn = true;
                    });
                    setSheetState(() {});
                    _syncAudioSettings();
                  },
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.record_voice_over_outlined,
                      color: StarryPalette.primary),
                  title: const Text('搭子语音与音效'),
                  activeThumbColor: StarryPalette.primary,
                  activeTrackColor: StarryPalette.blush,
                  value: _soundOn && _voiceOn,
                  onChanged: (v) {
                    setState(() {
                      _voiceOn = v;
                      if (v) _soundOn = true;
                    });
                    setSheetState(() {});
                    _syncAudioSettings();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.menu_book_outlined,
                      color: StarryPalette.primary),
                  title: const Text('斗地主牌型规则'),
                  onTap: () {
                    Navigator.pop(sheet);
                    showDialog<void>(
                      context: context,
                      builder: (dlg) => AlertDialog(
                        backgroundColor: const Color(0xFFFFFAF3),
                        title: const Text('牌型说明'),
                        content: const Text(
                          '牌点大小：大王 > 小王 > 2 > A > K > Q > J > 10 > ... > 3。\n'
                          '支持牌型：单张、对子、三不带、三带一、三带二、顺子（5张起）、连对（3对起）、飞机、四带二、炸弹与王炸。\n'
                          '炸弹、王炸与春天均会使当前倍数翻倍。',
                          style: TextStyle(height: 1.6),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dlg),
                            child: const Text('知道了'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.exit_to_app_rounded,
                      color: Color(0xFF8A7B71)),
                  title: const Text('退出当前牌局'),
                  onTap: () {
                    Navigator.pop(sheet);
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFEED3B2),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final topPad = MediaQuery.paddingOf(context).top;
            final bottomPad = MediaQuery.paddingOf(context).bottom;
            final h = constraints.maxHeight;
            final w = constraints.maxWidth;
            // Curved felt table begins at ~47% height (exact B-20.png ratio!)
            final tableTop = math.max(topPad + 150, h * 0.414);

            return Stack(
              fit: StackFit.expand,
              children: [
                // 1. Full-bleed sunlit wooden living room background
                Positioned.fill(
                  child: Image.asset(
                    'assets/entertainment/doudizhu_room_bg.webp',
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    errorBuilder: (_, __, ___) => const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFFFEEAD2), Color(0xFFEED2AF)],
                        ),
                      ),
                    ),
                  ),
                ),

                // Keep the warm illustration behind the table controls.
                Positioned.fill(
                    child: IgnorePointer(
                        child: ColoredBox(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                    ? const Color(0x880f192d)
                                    : const Color(0x18233d59)))),
                // 2. Two selected companions sitting in the sunlit chairs right behind the curved table
                Positioned(
                  left: 0,
                  right: 0,
                  top: topPad + 60,
                  height: tableTop - (topPad + 42),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: _CompanionSeatWidget(
                          companion: _leftCompanion,
                          cardCount: _hands[1].length,
                          isLandlord: _landlordSeat == 1,
                          isTurn: (_phase == _GamePhase.playing &&
                                  _currentTurn == 1) ||
                              (_phase == _GamePhase.bidding && _bidTurn == 1),
                          banner: _seatBanners[1],
                          isLeft: true,
                        ),
                      ),
                      Expanded(
                        child: _CompanionSeatWidget(
                          companion: _rightCompanion,
                          cardCount: _hands[2].length,
                          isLandlord: _landlordSeat == 2,
                          isTurn: (_phase == _GamePhase.playing &&
                                  _currentTurn == 2) ||
                              (_phase == _GamePhase.bidding && _bidTurn == 2),
                          banner: _seatBanners[2],
                          isLeft: false,
                        ),
                      ),
                    ],
                  ),
                ),

                // 3. Curved sunlit linen felt tabletop with honey-oak wooden rim & ♦ ♣ ♦ emblem
                Positioned(
                  left: 0,
                  right: 0,
                  top: tableTop - 16,
                  bottom: 0,
                  child: CustomPaint(
                    painter: const _TableSurfacePainter(),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                          10, 35, 10, math.max(bottomPad, 14)),
                      child: Column(
                        children: [
                          SizedBox(
                            height: h < 700 ? 53 : 66,
                            child: _buildTrick(),
                          ),
                          SizedBox(
                              height: h < 700 ? 44 : 54,
                              child: _buildControlRow()),
                          Expanded(
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: _PlayerHandArea(
                                  key: ValueKey(_round),
                                  cards: _hands[0],
                                  selectedIds: _selectedIds,
                                  maxWidth: w - 20,
                                  onToggle: _toggleCard,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          // 3d. Bottom bar: 👑 我 · 地主 on left; 😊 & 🎙️ on right
                          _buildBottomBar(),
                        ],
                      ),
                    ),
                  ),
                ),

                // 3b. Companion & player side speech bubbles placed beside each character
                if (_seatBubbles[1] != null)
                  Positioned(
                    left: (w * 0.35).clamp(108.0, 154.0),
                    top: math.max(
                        topPad + 116, tableTop - (h < 700 ? 132.0 : 184.0)),
                    child: IgnorePointer(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: (w * 0.44).clamp(124.0, 174.0),
                        ),
                        child: _SideSpeechBubble(
                          key: const ValueKey('doudizhu-bubble-seat-1'),
                          text: _seatBubbles[1]!,
                          tailSide: _BubbleTailSide.left,
                        ),
                      ),
                    ),
                  ),
                if (_seatBubbles[2] != null)
                  Positioned(
                    right: (w * 0.35).clamp(108.0, 154.0),
                    top: math.max(
                      topPad + 116,
                      tableTop -
                          (h < 700
                              ? (_seatBubbles[1] != null ? 90.0 : 132.0)
                              : (_seatBubbles[1] != null ? 136.0 : 184.0)),
                    ),
                    child: IgnorePointer(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: (w * 0.44).clamp(124.0, 174.0),
                        ),
                        child: _SideSpeechBubble(
                          key: const ValueKey('doudizhu-bubble-seat-2'),
                          text: _seatBubbles[2]!,
                          tailSide: _BubbleTailSide.right,
                        ),
                      ),
                    ),
                  ),
                if (_seatBubbles[0] != null)
                  Positioned(
                    left: 14,
                    bottom: math.max(bottomPad, 14) + 52,
                    child: IgnorePointer(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: (w * 0.66).clamp(176.0, 260.0),
                        ),
                        child: _SideSpeechBubble(
                          key: const ValueKey('doudizhu-bubble-seat-0'),
                          text: _seatBubbles[0]!,
                          tailSide: _BubbleTailSide.bottomLeft,
                        ),
                      ),
                    ),
                  ),

                // 4. Top floating cream pill toolbar (exact B-20.png layout)
                Positioned(
                  left: 10,
                  right: 10,
                  top: topPad + 6,
                  child: _buildTopToolbar(),
                ),

                // 5. Settlement celebration overlay when game finishes
                if (_phase == _GamePhase.finished && _winnerSeat != null)
                  _buildVictoryOverlay(),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopToolbar() {
    final revealBottom = _landlordSeat != -1;
    Widget barIcon(
            String tip, IconData icon, double size, VoidCallback onTap) =>
        Tooltip(
          message: tip,
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(
                width: 30,
                height: 36,
                child: Icon(icon, size: size, color: const Color(0xFF33241B)),
              ),
            ),
          ),
        );

    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xF5FDF4E8),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.78),
          width: 1.2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x267A4820),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            barIcon('返回', Icons.chevron_left_rounded, 28,
                () => Navigator.pop(context)),
            const SizedBox(width: 2),
            const Text(
              '斗地主',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFF2B1D15),
                letterSpacing: -0.2,
              ),
            ),
            _toolbarDivider(),
            // 3 mini bottom cards (底牌)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < _bottomCards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  _MiniBottomCard(
                    card: _bottomCards[i],
                    faceUp: revealBottom,
                  ),
                ],
              ],
            ),
            _toolbarDivider(),
            const Text(
              '倍数',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF3A291F),
              ),
            ),
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
              decoration: BoxDecoration(
                color: const Color(0xFFFAD2A8),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Text(
                '×$_multiplier',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFD44E19),
                ),
              ),
            ),
            _toolbarDivider(),
            barIcon(
              _soundOn ? '静音' : '开启声音',
              _soundOn ? Icons.volume_up_outlined : Icons.volume_off_outlined,
              22,
              () {
                setState(() => _soundOn = !_soundOn);
                _syncAudioSettings();
              },
            ),
            const SizedBox(width: 2),
            barIcon('牌局设置', Icons.settings_outlined, 21, _openSettings),
          ],
        ),
      ),
    );
  }

  Widget _toolbarDivider() => Container(
        margin: const EdgeInsets.symmetric(horizontal: 8),
        width: 1,
        height: 20,
        color: const Color(0xFFDDC9B4),
      );

  Widget _buildControlRow() {
    Widget fitRow(List<Widget> children) => FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: children),
        );

    // 1. Bidding phase (Player's turn to call landlord)
    if (_phase == _GamePhase.bidding) {
      if (_bidTurn == 0) {
        return fitRow([
          _CountdownClock(seconds: _secondsLeft, total: _turnSeconds),
          const SizedBox(width: 14),
          _CreamActionPill(
            label: _robbing ? '不抢' : '不叫',
            width: 112,
            onTap: () => _handleBid(0, false),
          ),
          const SizedBox(width: 12),
          _OrangeActionPill(
            label: _robbing ? '抢地主' : '叫地主',
            width: 128,
            onTap: () => _handleBid(0, true),
          ),
        ]);
      }
      final bidder = _bidTurn == 1 ? _leftCompanion.name : _rightCompanion.name;
      return Center(
        child:
            _StatusBannerPill(text: '$bidder 正在考虑${_robbing ? "抢" : "叫"}地主…'),
      );
    }

    // 2. Playing phase
    if (_phase == _GamePhase.playing) {
      if (_currentTurn != 0) {
        final actor =
            _currentTurn == 1 ? _leftCompanion.name : _rightCompanion.name;
        return Center(
          child: _StatusBannerPill(text: '轮到 $actor 出牌…'),
        );
      }
      if (_isMyOpeningOrFreeLead) {
        // Exact B-20.png opening control row: [15]  [提示]  [出牌] (NO 不出!)
        return fitRow([
          _CountdownClock(seconds: _secondsLeft, total: _turnSeconds),
          const SizedBox(width: 16),
          _CreamActionPill(
            label: '提示',
            width: 114,
            onTap: _onHint,
          ),
          const SizedBox(width: 14),
          _OrangeActionPill(
            label: '出牌',
            width: 126,
            onTap: _onPlaySelected,
          ),
        ]);
      }
      // Follow turn: [15]  [不出]  [提示]  [出牌]
      return fitRow([
        _CountdownClock(seconds: _secondsLeft, total: _turnSeconds),
        const SizedBox(width: 10),
        _CreamActionPill(
          label: '不出',
          width: 82,
          onTap: () => _passTurn(0),
        ),
        const SizedBox(width: 8),
        _CreamActionPill(
          label: '提示',
          width: 82,
          onTap: _onHint,
        ),
        const SizedBox(width: 8),
        _OrangeActionPill(
          label: '出牌',
          width: 96,
          onTap: _onPlaySelected,
        ),
      ]);
    }

    return const SizedBox.shrink();
  }

  Widget _buildTrick() {
    final combo = _tableCombo;
    final seat = _lastPlayerSeat;
    if (combo == null || seat == null) {
      return Center(
          child: Text(
              _phase == _GamePhase.bidding
                  ? (_robbing ? '争夺地主' : '等待叫地主')
                  : _currentTurn == 0
                      ? '你先出牌'
                      : '新一轮',
              style: const TextStyle(
                  color: Color(0xff88532c), fontWeight: FontWeight.w600)));
    }
    final name = seat == 0 ? '我' : widget.companions[seat - 1].name;
    return TweenAnimationBuilder<double>(
      key: ValueKey(combo),
      tween: Tween(begin: 0, end: 1),
      curve: Curves.easeOutCubic,
      duration: const Duration(milliseconds: 260),
      builder: (_, t, child) => Transform.translate(
          offset: Offset(
              (seat == 0
                      ? 0.0
                      : seat == 1
                          ? -58.0
                          : 58.0) *
                  (1 - t),
              (seat == 0 ? 28.0 : -22.0) * (1 - t)),
          child: Opacity(opacity: t, child: child)),
      child: Center(
          child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 90),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(name,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: const TextStyle(
                              fontSize: 13, color: Color(0xff754725))),
                      Text(combo.label,
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: combo.isBomb || combo.isRocket
                                  ? const Color(0xffce3811)
                                  : const Color(0xff512e1b))),
                    ])),
                const SizedBox(width: 12),
                _MiniPlayedRow(combo: combo),
              ]))),
    );
  }

  Widget _buildBottomBar() {
    final isLandlord = _landlordSeat == 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFFDF3E6),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.72),
                width: 1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x286D3E16),
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isLandlord)
                  const _GoldCrownBadge(size: 20)
                else
                  const Icon(
                    Icons.eco_rounded,
                    size: 18,
                    color: Color(0xFF5FA339),
                  ),
                const SizedBox(width: 6),
                Text(
                  _landlordSeat == -1
                      ? (_robbing ? '我 · 抢地主' : '我 · 叫地主')
                      : _myLabel,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF2D1F17),
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          _RoundIconPill(
            tooltip: '快捷表情',
            symbol: StarrySymbol.smile,
            onTap: () => _openQuickChat(phrases: false),
          ),
          const SizedBox(width: 10),
          _RoundIconPill(
            tooltip: '快捷语',
            symbol: StarrySymbol.chat,
            onTap: () => _openQuickChat(phrases: true),
          ),
        ],
      ),
    );
  }

  Widget _buildVictoryOverlay() {
    final landlordWon = _winnerSeat == _landlordSeat;
    final iAmLandlord = _landlordSeat == 0;
    final iWon = landlordWon == iAmLandlord;
    final winnerName = switch (_winnerSeat) {
      0 => '你',
      1 => _leftCompanion.name,
      _ => _rightCompanion.name,
    };
    return Positioned.fill(
      child: ColoredBox(
        color: const Color(0x88241710),
        child: Center(
          child: Container(
            width: 312,
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFFAF2), Color(0xFFF9E9D4)],
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.85),
                width: 1.5,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x403A1E0B),
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_tableCombo != null) ...[
                  _MiniPlayedRow(combo: _tableCombo!),
                  const SizedBox(height: 12),
                ],
                if (iWon)
                  const _GoldCrownBadge(size: 46)
                else
                  const Icon(
                    Icons.spa_rounded,
                    size: 42,
                    color: Color(0xFFDC5B31),
                  ),
                const SizedBox(height: 10),
                Text(
                  iWon ? '本局获胜！' : '惜败一局',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF2B1D15),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${landlordWon ? '地主' : '农民'}阵营胜出 · $winnerName 率先出完',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: Color(0xFF756051),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDF6EC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFEAD7C2)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '最终倍数 ×$_multiplier',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFD44E19),
                        ),
                      ),
                      if (_isSpring) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFE0BE),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Text(
                            landlordWon ? '春天 ×2' : '反春 ×2',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFC94B18),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF5A4537),
                          side: const BorderSide(color: Color(0xFFDCC6AE)),
                          shape: const StadiumBorder(),
                          minimumSize: const Size(0, 44),
                        ),
                        child: const Text('返回娱乐'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => _startNewRound(),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFEA6320),
                          foregroundColor: Colors.white,
                          shape: const StadiumBorder(),
                          minimumSize: const Size(0, 44),
                        ),
                        child: const Text(
                          '再来一局',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Companion Seat (Top Left / Right) ─────────────────────────

class _CompanionSeatWidget extends StatelessWidget {
  const _CompanionSeatWidget({
    required this.companion,
    required this.cardCount,
    required this.isLandlord,
    required this.isTurn,
    required this.banner,
    required this.isLeft,
  });

  final GameCompanion companion;
  final int cardCount;
  final bool isLandlord;
  final bool isTurn;
  final String? banner;
  final bool isLeft;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final portraitHeight =
            (constraints.maxHeight * 0.55).clamp(96.0, 185.0);
        return Stack(
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: [
            // Companion portrait tucked warmly into the wooden chair right above the table curve
            Positioned(
              bottom: -6,
              left: isLeft ? 0 : 12,
              right: isLeft ? 12 : 0,
              height: portraitHeight,
              child: _SeatPortrait(companion: companion, isLeft: isLeft),
            ),

            // Top name pill + orange card-back fan + "17张" pill (exact B-20.png!)
            Positioned(
              top: 6,
              left: 6,
              right: 6,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xF2FEF5E9),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isTurn
                            ? const Color(0xFFEA6724)
                            : Colors.white.withValues(alpha: 0.78),
                        width: isTurn ? 1.8 : 1.1,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1E6D3E16),
                          blurRadius: 8,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isLandlord) ...[
                          const _GoldCrownBadge(size: 16),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(
                            companion.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF2D1F17),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  _CardBackFan(count: cardCount),
                ],
              ),
            ),

            if (banner != null)
              Positioned(
                bottom: 36,
                left: isLeft ? null : 6,
                right: isLeft ? 6 : null,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xF2FFF8EE),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE7CEB3)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x226D3E16),
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Text(
                    banner!,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF6B4E3B),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

enum _BubbleTailSide { left, right, bottomLeft }

class _SideSpeechBubble extends StatelessWidget {
  const _SideSpeechBubble({
    super.key,
    required this.text,
    required this.tailSide,
  });

  final String text;
  final _BubbleTailSide tailSide;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFAFFFDF8),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: const Color(0xFFEED0AF),
          width: 1.1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x286D3E16),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 12.5,
          height: 1.3,
          fontWeight: FontWeight.w700,
          color: Color(0xFF3E291C),
        ),
      ),
    );

    if (tailSide == _BubbleTailSide.bottomLeft) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          body,
          Padding(
            padding: const EdgeInsets.only(left: 18),
            child: CustomPaint(
              size: const Size(12, 7),
              painter: const _BubbleTailPainter(
                direction: _BubbleTailSide.bottomLeft,
                fillColor: Color(0xFAFFFDF8),
                borderColor: Color(0xFFEED0AF),
              ),
            ),
          ),
        ],
      );
    }

    final pointer = CustomPaint(
      size: const Size(8, 13),
      painter: _BubbleTailPainter(
        direction: tailSide,
        fillColor: const Color(0xFAFFFDF8),
        borderColor: const Color(0xFFEED0AF),
      ),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: tailSide == _BubbleTailSide.left
          ? [pointer, Flexible(child: body)]
          : [Flexible(child: body), pointer],
    );
  }
}

class _BubbleTailPainter extends CustomPainter {
  const _BubbleTailPainter({
    required this.direction,
    required this.fillColor,
    required this.borderColor,
  });

  final _BubbleTailSide direction;
  final Color fillColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    final strokePath = Path();
    switch (direction) {
      case _BubbleTailSide.left:
        path
          ..moveTo(size.width + 1, 0)
          ..lineTo(0, size.height / 2)
          ..lineTo(size.width + 1, size.height)
          ..close();
        strokePath
          ..moveTo(size.width, 0.5)
          ..lineTo(0.8, size.height / 2)
          ..lineTo(size.width, size.height - 0.5);
      case _BubbleTailSide.right:
        path
          ..moveTo(-1, 0)
          ..lineTo(size.width, size.height / 2)
          ..lineTo(-1, size.height)
          ..close();
        strokePath
          ..moveTo(0, 0.5)
          ..lineTo(size.width - 0.8, size.height / 2)
          ..lineTo(0, size.height - 0.5);
      case _BubbleTailSide.bottomLeft:
        path
          ..moveTo(0, -1)
          ..lineTo(size.width / 2, size.height)
          ..lineTo(size.width, -1)
          ..close();
        strokePath
          ..moveTo(0.5, 0)
          ..lineTo(size.width / 2, size.height - 0.8)
          ..lineTo(size.width - 0.5, 0);
    }
    canvas.drawPath(path, Paint()..color = fillColor);
    canvas.drawPath(
      strokePath,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _BubbleTailPainter oldDelegate) =>
      oldDelegate.direction != direction ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.borderColor != borderColor;
}

class _SeatPortrait extends StatelessWidget {
  const _SeatPortrait({required this.companion, required this.isLeft});

  final GameCompanion companion;
  final bool isLeft;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: RoleAvatarStore.images,
      builder: (context, _) {
        final uploaded = RoleAvatarStore.images.value[companion.avatarKey];
        final asset = squareAvatarAsset(
          RoleAvatarStore.assets[companion.avatarKey] ??
              assistantAvatarAsset(companion.avatarKey),
        );
        final image = uploaded != null
            ? Image.memory(
                uploaded,
                gaplessPlayback: true,
                fit: BoxFit.cover,
                alignment: const Alignment(0, -0.25),
                cacheWidth: 420,
              )
            : Image.asset(
                asset,
                fit: BoxFit.cover,
                alignment: const Alignment(0, -0.25),
                cacheWidth: 420,
                errorBuilder: (_, __, ___) => AssistantAvatar(
                  role: companion.avatarKey,
                  size: 120,
                  cornerRadius: 60,
                ),
              );

        return Align(
          alignment:
              isLeft ? const Alignment(-0.26, 1.0) : const Alignment(0.26, 1.0),
          child: AspectRatio(
            aspectRatio: 0.96,
            child: ClipPath(
              clipper: const _PortraitArchClipper(),
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (rect) => const RadialGradient(
                  center: Alignment(0, 0.05),
                  radius: 0.72,
                  colors: [
                    Colors.white,
                    Colors.white,
                    Color(0x00FFFFFF),
                  ],
                  stops: [0.0, 0.78, 1.0],
                ).createShader(rect),
                child: image,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PortraitArchClipper extends CustomClipper<Path> {
  const _PortraitArchClipper();

  @override
  Path getClip(Size size) {
    final r = size.width * 0.46;
    return Path()
      ..moveTo(0, size.height)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, size.width / 2, 0)
      ..quadraticBezierTo(size.width, 0, size.width, r)
      ..lineTo(size.width, size.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _CardBackFan extends StatelessWidget {
  const _CardBackFan({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final visibleCards = count.clamp(1, 9);
    return SizedBox(
      width: 112,
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < visibleCards; i++)
            Positioned(
              left: 4 + i * 7.2,
              top: 2 + (i - visibleCards / 2).abs() * 0.5,
              child: Transform.rotate(
                angle: (i - (visibleCards - 1) / 2) * 0.065,
                child: Container(
                  width: 28,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFF0833D), Color(0xFFD85B1F)],
                    ),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: const Color(0xFFFFF8EE),
                      width: 1.3,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x246D3A14),
                        blurRadius: 3,
                        offset: Offset(0, 1.5),
                      ),
                    ],
                  ),
                  child: i == visibleCards - 1
                      ? const Center(
                          child: Icon(
                            Icons.auto_awesome_mosaic_rounded,
                            size: 12,
                            color: Color(0xFFFFE5C2),
                          ),
                        )
                      : null,
                ),
              ),
            ),
          Positioned(
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xF5FDF3E7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.78),
                  width: 1,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x206D3E16),
                    blurRadius: 5,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                '$count张',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: count <= 2
                      ? const Color(0xFFD93B1F)
                      : const Color(0xFF2D1F17),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Curved Felt Tabletop Painter ─────────────────────────

class _TableSurfacePainter extends CustomPainter {
  const _TableSurfacePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Outer honey-oak curved wooden rim
    final outerPath = Path()
      ..moveTo(-12, 26)
      ..quadraticBezierTo(w / 2, -16, w + 12, 26)
      ..lineTo(w + 12, h)
      ..lineTo(-12, h)
      ..close();

    // Soft cast shadow above wooden rim
    canvas.drawPath(
      outerPath.shift(const Offset(0, -4)),
      Paint()
        ..color = const Color(0x285B3110)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    canvas.drawPath(
      outerPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFEFAC68),
            Color(0xFFD4813B),
            Color(0xFFC57431),
          ],
          stops: [0.0, 0.08, 1.0],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // 2. Inner cream-apricot linen felt playing surface
    final feltPath = Path()
      ..moveTo(-6, 34)
      ..quadraticBezierTo(w / 2, -6, w + 6, 34)
      ..lineTo(w + 6, h - 22)
      ..quadraticBezierTo(w / 2, h + 2, -6, h - 22)
      ..close();

    canvas.drawPath(
      feltPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFF6E0C5),
            Color(0xFFEFD4B4),
            Color(0xFFE7C6A0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // Fine grain on the rim and a subtle pool of warm light on the linen.
    canvas.save();
    canvas.clipPath(outerPath);
    final grain = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;
    for (var i = 0; i < 12; i++) {
      grain.color =
          i.isEven ? const Color(0x44fff4ca) : const Color(0x2873330f);
      for (final edge in [25.0 + i, h - 24 + i]) {
        canvas.drawPath(
            Path()
              ..moveTo(-12, edge)
              ..quadraticBezierTo(
                  w * .46,
                  edge + (edge < h / 2 ? -42 : 26) + math.sin(i) * 2,
                  w + 12,
                  edge),
            grain);
      }
    }
    canvas.clipPath(feltPath);
    canvas.drawPaint(Paint()
      ..shader = const RadialGradient(
              center: Alignment(-.45, -.55),
              radius: .96,
              colors: [Color(0x62fffaea), Color(0x05fff0cc), Color(0x10b96016)])
          .createShader(Offset.zero & size));
    canvas.restore();

    // 3. Delicate inset stitched warm-tan arc border matching B-20.png
    final stitchPath = Path()
      ..moveTo(4, 42)
      ..quadraticBezierTo(w / 2, 4, w - 4, 42);
    canvas.drawPath(
      stitchPath,
      Paint()
        ..color = const Color(0x66B67D48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // 4. Centered ♦ ♣ ♦ warm amber felt ornament below top arc
    final cx = w / 2;
    const cy = 28.0;
    final ornPaint = Paint()..color = const Color(0xFFE2863C);
    // Left & right mini diamonds
    for (final dx in [-18.0, 18.0]) {
      final d = Path()
        ..moveTo(cx + dx, cy - 4)
        ..lineTo(cx + dx + 4.5, cy)
        ..lineTo(cx + dx, cy + 4)
        ..lineTo(cx + dx - 4.5, cy)
        ..close();
      canvas.drawPath(d, ornPaint);
    }
    // Center mini club
    canvas.drawCircle(Offset(cx, cy - 3.2), 3.0, ornPaint);
    canvas.drawCircle(Offset(cx - 3.2, cy + 0.8), 2.8, ornPaint);
    canvas.drawCircle(Offset(cx + 3.2, cy + 0.8), 2.8, ornPaint);
    canvas.drawPath(
      Path()
        ..moveTo(cx - 1.8, cy + 5.5)
        ..lineTo(cx, cy + 0.5)
        ..lineTo(cx + 1.8, cy + 5.5)
        ..close(),
      ornPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ───────────────────────── Player 2-Row Ivory Hand (B-20.png!) ─────────────────────────

class _PlayerHandArea extends StatefulWidget {
  const _PlayerHandArea({
    super.key,
    required this.cards,
    required this.selectedIds,
    required this.maxWidth,
    required this.onToggle,
  });

  final List<PlayingCard> cards;
  final Set<int> selectedIds;
  final double maxWidth;
  final ValueChanged<PlayingCard> onToggle;

  @override
  State<_PlayerHandArea> createState() => _PlayerHandAreaState();
}

class _PlayerHandAreaState extends State<_PlayerHandArea> {
  final _dragToggled = <int>{};

  @override
  Widget build(BuildContext context) {
    final cards = widget.cards;
    if (cards.isEmpty) return const SizedBox.shrink();

    // Exact B-20.png layout: split into 2 rows of up to 10 cards each when > 10 cards!
    if (cards.length > 10) {
      final topCount = (cards.length + 1) ~/ 2;
      final topRow = cards.sublist(0, topCount);
      final bottomRow = cards.sublist(topCount);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildCardRow(topRow),
          const SizedBox(height: 10),
          _buildCardRow(bottomRow),
        ],
      );
    }
    return _buildCardRow(cards);
  }

  Widget _buildCardRow(List<PlayingCard> rowCards) {
    final n = rowCards.length;
    final availW = widget.maxWidth;
    // Card width sized cleanly so 10 cards have crisp visible rank & suit with slight overlap
    final cardW = n <= 6
        ? (availW / 6.2).clamp(48.0, 62.0)
        : (availW / (n * 0.78 + 0.25)).clamp(41.0, 56.0);
    final cardH = (cardW * 1.92).clamp(84.0, 108.0);
    final step =
        n <= 1 ? 0.0 : math.min(cardW * 0.86, (availW - cardW) / (n - 1));
    final totalW = cardW + step * (n - 1);

    int indexForDx(double dx) {
      if (n <= 1 || step <= 0) return 0;
      final idx = ((dx - cardW * 0.15) / step).floor();
      return idx.clamp(0, n - 1);
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (d) {
        _dragToggled.clear();
        final card = rowCards[indexForDx(d.localPosition.dx)];
        _dragToggled.add(card.id);
        widget.onToggle(card);
      },
      onHorizontalDragUpdate: (d) {
        final card = rowCards[indexForDx(d.localPosition.dx)];
        if (_dragToggled.add(card.id)) {
          widget.onToggle(card);
        }
      },
      onHorizontalDragEnd: (_) => _dragToggled.clear(),
      child: SizedBox(
        width: totalW,
        height: cardH + 16,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = 0; i < n; i++)
              _buildSingleCard(
                card: rowCards[i],
                index: i,
                total: n,
                left: i * step,
                width: cardW,
                height: cardH,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSingleCard({
    required PlayingCard card,
    required int index,
    required int total,
    required double left,
    required double width,
    required double height,
  }) {
    final selected = widget.selectedIds.contains(card.id);
    // Gentle shallow arc matching B-20.png
    final norm = total <= 1 ? 0.0 : (index / (total - 1)) * 2 - 1; // -1..1
    final arcDy = norm * norm * 5.0;
    final angle = norm * 0.062;

    return AnimatedPositioned(
      key: ValueKey(card.id),
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      left: left,
      top: (selected ? 0.0 : 12.0) + arcDy,
      width: width,
      height: height,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 190 + index * 22),
        curve: Curves.easeOutCubic,
        builder: (_, t, child) => Transform.translate(
            offset: Offset(0, 32 * (1 - t)),
            child: Opacity(opacity: t, child: child)),
        child: Transform.rotate(
          angle: angle,
          child: GestureDetector(
              onTap: () => widget.onToggle(card),
              child: _IvoryPlayingCard(
                card: card,
                selected: selected,
                width: width,
              )),
        ),
      ),
    );
  }
}

class _IvoryPlayingCard extends StatelessWidget {
  const _IvoryPlayingCard({
    required this.card,
    required this.selected,
    required this.width,
  });

  final PlayingCard card;
  final bool selected;
  final double width;

  @override
  Widget build(BuildContext context) {
    final ink = card.isRed ? const Color(0xFFD6281E) : const Color(0xFF1F1915);
    final compact = width < 44;

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFEFA), Color(0xFFFAF2E5)],
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: selected ? StarryPalette.primary : const Color(0xFFE7D7C2),
          width: selected ? 2.2 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: selected ? const Color(0x45224B76) : const Color(0x286D431E),
            blurRadius: selected ? 10 : 6,
            offset: Offset(0, selected ? 5 : 3),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.only(top: compact ? 5 : 6, left: 2, right: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (card.isJoker) ...[
              Text(
                card.isBigJoker ? '大' : '小',
                style: TextStyle(
                  fontSize: compact ? 14 : 16,
                  height: 1.08,
                  fontWeight: FontWeight.w900,
                  color: ink,
                ),
              ),
              Text(
                '王',
                style: TextStyle(
                  fontSize: compact ? 14 : 16,
                  height: 1.08,
                  fontWeight: FontWeight.w900,
                  color: ink,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                card.isBigJoker ? '★' : '☆',
                style: TextStyle(fontSize: compact ? 15 : 17, color: ink),
              ),
            ] else ...[
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  card.rankLabel,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: card.weight == 10
                        ? (compact ? 20 : 23)
                        : (compact ? 24 : 28),
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                    letterSpacing: card.weight == 10 ? -1.4 : -0.4,
                    color: ink,
                  ),
                ),
              ),
              const SizedBox(height: 1),
              _CardSuitMark(card.suit, ink, compact ? 16 : 19),
            ],
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── Mini Cards & Toolbar/Control Widgets ─────────────────────────

class _MiniBottomCard extends StatelessWidget {
  const _MiniBottomCard({required this.card, required this.faceUp});

  final PlayingCard card;
  final bool faceUp;

  @override
  Widget build(BuildContext context) {
    if (!faceUp) {
      return Container(
        width: 24,
        height: 34,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF0833D), Color(0xFFD85B1F)],
          ),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: Colors.white, width: 1.2),
        ),
      );
    }
    final ink = card.isRed ? const Color(0xFFD6281E) : const Color(0xFF1F1915);
    return Container(
      width: 25,
      height: 35,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFEFA),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: const Color(0xFFE5D2BC), width: 0.9),
        boxShadow: const [
          BoxShadow(
            color: Color(0x166D431E),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            card.isJoker ? (card.isBigJoker ? '大' : '小') : card.rankLabel,
            style: TextStyle(
              fontSize: card.weight == 10 ? 10.5 : 12.5,
              height: 1.0,
              fontWeight: FontWeight.w900,
              letterSpacing: card.weight == 10 ? -0.8 : 0,
              color: ink,
            ),
          ),
          const SizedBox(height: 1),
          if (card.isJoker)
            Text('王', style: TextStyle(fontSize: 9.5, height: 1, color: ink))
          else
            _CardSuitMark(card.suit, ink, 10),
        ],
      ),
    );
  }
}

// Card suits must stay distinct even when the device font lacks their glyphs.
class _CardSuitMark extends StatelessWidget {
  const _CardSuitMark(this.suit, this.ink, this.size);
  final CardSuit suit;
  final Color ink;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
      label: switch (suit) {
        CardSuit.spade => '黑桃',
        CardSuit.heart => '红桃',
        CardSuit.club => '梅花',
        CardSuit.diamond => '方块',
        CardSuit.joker => '王'
      },
      child: CustomPaint(
          size: Size.square(size), painter: _SuitPainter(suit, ink)));
}

class _SuitPainter extends CustomPainter {
  const _SuitPainter(this.suit, this.ink);
  final CardSuit suit;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = ink;
    canvas.save();
    canvas.scale(size.width / 20, size.height / 20);
    switch (suit) {
      case CardSuit.diamond:
        canvas.drawPath(
            Path()
              ..moveTo(10, 0)
              ..lineTo(18, 10)
              ..lineTo(10, 20)
              ..lineTo(2, 10)
              ..close(),
            paint);
      case CardSuit.club:
        for (final center in const [
          Offset(10, 5.7),
          Offset(5.4, 11.3),
          Offset(14.6, 11.3)
        ]) {
          canvas.drawCircle(center, 4.9, paint);
        }
      case CardSuit.heart:
        canvas.drawPath(
            Path()
              ..moveTo(10, 19)
              ..cubicTo(7, 16, 0, 11, 0.6, 6)
              ..cubicTo(1, 0, 7, 0, 10, 5)
              ..cubicTo(13, 0, 19, 0, 19.4, 6)
              ..cubicTo(20, 11, 13, 16, 10, 19)
              ..close(),
            paint);
      case CardSuit.spade:
        canvas.drawPath(
            Path()
              ..moveTo(10, 0)
              ..cubicTo(7, 4, 0.5, 7, 0.5, 11)
              ..cubicTo(.5, 16, 6, 18, 10, 13)
              ..cubicTo(14, 18, 19.5, 16, 19.5, 11)
              ..cubicTo(19.5, 7, 13, 4, 10, 0)
              ..close(),
            paint);
      case CardSuit.joker:
        break;
    }
    if (suit == CardSuit.club || suit == CardSuit.spade) {
      canvas.drawPath(
          Path()
            ..moveTo(9, 11)
            ..quadraticBezierTo(9, 17, 6, 19.5)
            ..lineTo(14, 19.5)
            ..quadraticBezierTo(11, 17, 11, 11)
            ..close(),
          paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SuitPainter oldDelegate) =>
      oldDelegate.suit != suit || oldDelegate.ink != ink;
}

class _MiniPlayedRow extends StatelessWidget {
  const _MiniPlayedRow({required this.combo});

  final DoudizhuCombo combo;

  @override
  Widget build(BuildContext context) {
    final cards = combo.cards;
    const cw = 39.0;
    const ch = 55.0;
    final step = cards.length <= 8 ? 27.0 : 23.0;
    final totalW = cw + step * (cards.length - 1);
    return SizedBox(
      width: totalW.clamp(cw, 246.0),
      height: ch,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: totalW,
          height: ch,
          child: Stack(
            children: [
              for (var i = 0; i < cards.length; i++)
                Positioned(
                  left: i * step,
                  top: 0,
                  width: cw,
                  height: ch,
                  child: FittedBox(
                      child: _MiniBottomCard(card: cards[i], faceUp: true)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountdownClock extends StatelessWidget {
  const _CountdownClock({required this.seconds, required this.total});

  final int seconds;
  final int total;

  @override
  Widget build(BuildContext context) {
    final progress = (seconds / total).clamp(0.0, 1.0);
    return Container(
      width: 50,
      height: 50,
      decoration: const BoxDecoration(
        color: Color(0xFFFDF5EA),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Color(0x286D3E16),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.square(
            dimension: 46,
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 4.5,
              strokeCap: StrokeCap.round,
              backgroundColor: const Color(0xFFF1DAC1),
              valueColor: AlwaysStoppedAnimation<Color>(
                seconds <= 5
                    ? const Color(0xFFD93B1F)
                    : const Color(0xFFEB732A),
              ),
            ),
          ),
          Text(
            '$seconds',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Color(0xFF2B1D15),
            ),
          ),
        ],
      ),
    );
  }
}

class _CreamActionPill extends StatelessWidget {
  const _CreamActionPill({
    required this.label,
    required this.width,
    required this.onTap,
  });

  final String label;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 48,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFAF2), Color(0xFFF5E6D3)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.85),
          width: 1.2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x286D3E16),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFF2B1D15),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OrangeActionPill extends StatelessWidget {
  const _OrangeActionPill({
    required this.label,
    required this.width,
    required this.onTap,
  });

  final String label;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 48,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF37B30), Color(0xFFDF5719)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFFFFB27D).withValues(alpha: 0.65),
          width: 1.2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x42A83B0E),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 18.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusBannerPill extends StatelessWidget {
  const _StatusBannerPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xEBFDF4E8),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.78)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1E6D3E16),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
          color: Color(0xFF533B2C),
        ),
      ),
    );
  }
}

class _RoundIconPill extends StatelessWidget {
  const _RoundIconPill({
    required this.tooltip,
    required this.symbol,
    required this.onTap,
  });

  final String tooltip;
  final StarrySymbol symbol;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: const Color(0xFFFDF3E6),
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.78),
            width: 1,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x286D3E16),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Center(
              child: StarryIcon(
                symbol,
                size: 22,
                color: const Color(0xFF473124),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GoldCrownBadge extends StatelessWidget {
  const _GoldCrownBadge({this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: const CustomPaint(painter: _GoldCrownPainter()),
      );
}

class _GoldCrownPainter extends CustomPainter {
  const _GoldCrownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.12, h * 0.78)
      ..lineTo(w * 0.08, h * 0.30)
      ..lineTo(w * 0.33, h * 0.52)
      ..lineTo(w * 0.50, h * 0.16)
      ..lineTo(w * 0.67, h * 0.52)
      ..lineTo(w * 0.92, h * 0.30)
      ..lineTo(w * 0.88, h * 0.78)
      ..quadraticBezierTo(w * 0.50, h * 0.88, w * 0.12, h * 0.78)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFEE84), Color(0xFFF6B529), Color(0xFFD9800E)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFB3660A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
