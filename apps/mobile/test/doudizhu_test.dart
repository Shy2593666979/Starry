import 'dart:async';
import 'dart:math' as math;

import 'package:starry/core/theme/app_theme.dart';
import 'package:starry/features/entertainment/data/party_game_gateway.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/entertainment/domain/doudizhu_engine.dart';
import 'package:starry/features/entertainment/domain/game_setup.dart';
import 'package:starry/features/entertainment/presentation/doudizhu_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

PlayingCard _card(int id, int weight, [CardSuit suit = CardSuit.spade]) =>
    PlayingCard(id: id, weight: weight, suit: suit);

class _Decision implements CardDecisionGateway {
  _Decision({this.bid = 1});
  final int bid;
  final calls = <Map<String, dynamic>>[];
  @override
  Future<int?> decideCards(Map<String, dynamic> state) async {
    calls.add(state);
    return state['landlord'] == -1 ? bid : 0;
  }
}

void main() {
  group('DoudizhuEngine', () {
    test('deals 54 unique cards into 17+17+17+3 sorted descending', () {
      final dealt = DoudizhuEngine.deal(math.Random(42));
      expect(dealt.hands.length, 3);
      for (final hand in dealt.hands) {
        expect(hand.length, 17);
        for (var i = 1; i < hand.length; i++) {
          expect(hand[i - 1].weight >= hand[i].weight, isTrue);
        }
      }
      expect(dealt.bottom.length, 3);
      final allIds = {
        ...dealt.hands[0].map((c) => c.id),
        ...dealt.hands[1].map((c) => c.id),
        ...dealt.hands[2].map((c) => c.id),
        ...dealt.bottom.map((c) => c.id),
      };
      expect(allIds.length, 54);
    });

    test('classifies and compares standard Dou Dizhu combos accurately', () {
      final single3 = DoudizhuEngine.classify([_card(1, 3)])!;
      final single2 = DoudizhuEngine.classify([_card(2, 15)])!;
      expect(single3.type, DoudizhuComboType.single);
      expect(single2.beats(single3), isTrue);
      expect(single3.beats(single2), isFalse);

      final pair8 = DoudizhuEngine.classify([
        _card(3, 8, CardSuit.spade),
        _card(4, 8, CardSuit.heart),
      ])!;
      final pairK = DoudizhuEngine.classify([
        _card(5, 13, CardSuit.spade),
        _card(6, 13, CardSuit.heart),
      ])!;
      expect(pair8.type, DoudizhuComboType.pair);
      expect(pairK.beats(pair8), isTrue);
      expect(pairK.beats(single3), isFalse);

      final straight = DoudizhuEngine.classify([
        _card(10, 3),
        _card(11, 4),
        _card(12, 5),
        _card(13, 6),
        _card(14, 7),
      ])!;
      expect(straight.type, DoudizhuComboType.straight);
      // 2 cannot be in a straight
      expect(
        DoudizhuEngine.classify([
          _card(15, 11),
          _card(16, 12),
          _card(17, 13),
          _card(18, 14),
          _card(19, 15),
        ]),
        isNull,
      );

      final pairStraight = DoudizhuEngine.classify([
        _card(20, 5, CardSuit.spade),
        _card(21, 5, CardSuit.heart),
        _card(22, 6, CardSuit.spade),
        _card(23, 6, CardSuit.heart),
        _card(24, 7, CardSuit.spade),
        _card(25, 7, CardSuit.heart),
      ])!;
      expect(pairStraight.type, DoudizhuComboType.pairStraight);

      final bomb4 = DoudizhuEngine.classify([
        _card(30, 4, CardSuit.spade),
        _card(31, 4, CardSuit.heart),
        _card(32, 4, CardSuit.club),
        _card(33, 4, CardSuit.diamond),
      ])!;
      final rocket = DoudizhuEngine.classify([
        _card(52, 16, CardSuit.joker),
        _card(53, 17, CardSuit.joker),
      ])!;
      expect(bomb4.type, DoudizhuComboType.bomb);
      expect(rocket.type, DoudizhuComboType.rocket);
      expect(bomb4.beats(straight), isTrue);
      expect(bomb4.beats(pairK), isTrue);
      expect(rocket.beats(bomb4), isTrue);
      expect(bomb4.beats(rocket), isFalse);
    });

    test('findHints returns beating moves including bombs', () {
      final hand = [
        _card(1, 5, CardSuit.spade),
        _card(2, 5, CardSuit.heart),
        _card(3, 9, CardSuit.spade),
        _card(4, 9, CardSuit.heart),
        _card(5, 9, CardSuit.club),
        _card(6, 9, CardSuit.diamond),
      ];
      final target = DoudizhuEngine.classify([
        _card(10, 7, CardSuit.spade),
        _card(11, 7, CardSuit.heart),
      ])!;
      final hints = DoudizhuEngine.findHints(hand, target);
      expect(hints.isNotEmpty, isTrue);
      expect(hints.any((c) => c.type == DoudizhuComboType.bomb), isTrue);
    });

    test('no 2 in airplane core and never split a winning rocket', () {
      final deck = DoudizhuEngine.fullDeck();
      final bad = deck
          .where(
              (c) => [3, 4, 15].contains(c.weight) && c.suit != CardSuit.club)
          .toList();
      expect(DoudizhuEngine.classify(bad), isNull);
      final jokers = deck.where((c) => c.isJoker).toList();
      final target =
          DoudizhuEngine.classify([deck.firstWhere((c) => c.weight == 15)]);
      expect(
          DoudizhuEngine.chooseAiMove(
                  hand: jokers,
                  tableCombo: target,
                  seat: 1,
                  landlordSeat: 0,
                  lastPlayerSeat: 0,
                  opponentMinCards: 5)
              ?.isRocket,
          isTrue);
    });

    test('1000 seeded rounds terminate without illegal plays or missed wins',
        () {
      final rng = math.Random(37);
      for (var i = 0; i < 1000; i++) {
        final deal = DoudizhuEngine.deal(rng);
        final hands = deal.hands;
        hands[0] = [...hands[0], ...deal.bottom]..sort();
        DoudizhuCombo? target;
        int? last;
        for (var n = 0; n < 162; n++) {
          final seat = n % 3;
          if (last == seat) target = null;
          final hand = hands[seat];
          final move = DoudizhuEngine.chooseAiMove(
              hand: hand,
              tableCombo: target,
              seat: seat,
              landlordSeat: 0,
              lastPlayerSeat: last,
              opponentMinCards: seat == 0
                  ? math.min(hands[1].length, hands[2].length)
                  : hands[0].length);
          if (DoudizhuEngine.classify(hand)?.beats(target) ?? false) {
            expect(move?.cards.length, hand.length);
          }
          if (move == null) {
            expect(target, isNotNull);
            continue;
          }
          if (!move.beats(target) || !hand.toSet().containsAll(move.cards)) {
            fail('Invalid play');
          }
          hands[seat] = hand.where((c) => !move.cards.contains(c)).toList();
          if (hands[seat].isEmpty) break;
          last = seat;
          target = move;
        }
        expect(hands.any((h) => h.isEmpty), isTrue);
      }
    });

    test('GameSetup validates exactly 2 companions for doudizhu', () {
      const a = GameCompanion(id: '1', name: '甜甜', avatarKey: '女朋友');
      const b = GameCompanion(id: '2', name: '暖暖', avatarKey: '男朋友');
      expect(
        GameSetup(game: CompanionGame.doudizhu, companions: [a])
            .validationError,
        isNotNull,
      );
      expect(
        GameSetup(game: CompanionGame.doudizhu, companions: [a, b])
            .validationError,
        isNull,
      );
    });
  });

  testWidgets('DoudizhuPage renders B-20 layout and plays hint move cleanly',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const profile = UserProfile(
      id: 'u1',
      phone: '19900000000',
      username: '小满',
      assistantName: '甜甜',
      personality: '温柔体贴',
      role: '女朋友',
      onboardingComplete: true,
    );
    const companions = [
      GameCompanion(id: '1', name: '甜甜', avatarKey: '女朋友'),
      GameCompanion(id: '2', name: '暖暖', avatarKey: '男朋友'),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: buildStarryTheme(),
        home: DoudizhuPage(
          companions: companions,
          profile: profile,
          decisions: _Decision(bid: 0),
          seed: 7,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('斗地主'), findsOneWidget);
    expect(find.text('倍数'), findsOneWidget);
    expect(find.text('×1'), findsOneWidget);
    expect(find.text('叫地主'), findsOneWidget);
    expect(find.text('不叫'), findsOneWidget);
    expect(find.text('出牌'), findsNothing);
    expect(find.text('我 · 地主'), findsNothing);
    await tester.tap(find.text('不叫'));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 850));
    }
    expect(find.text('叫地主'), findsOneWidget);
    await tester.tap(find.text('叫地主'));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 850));
    }
    expect(find.text('×2'), findsOneWidget);
    expect(find.text('甜甜'), findsOneWidget);
    expect(find.text('暖暖'), findsOneWidget);
    expect(find.text('17张'), findsNWidgets(2));
    expect(find.text('提示'), findsOneWidget);
    expect(find.text('出牌'), findsOneWidget);
    expect(find.text('不出'), findsNothing);
    expect(find.text('我 · 地主'), findsOneWidget);

    // Tap 提示 then 出牌 and verify cards leave hand and AI turns progress
    await tester.tap(find.text('提示'));
    await tester.pump();
    await tester.tap(find.text('出牌'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('轮到 甜甜 出牌…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.binding.setSurfaceSize(const Size(320, 640));
    final decisions = _Decision();
    await tester.pumpWidget(MaterialApp(
        home: DoudizhuPage(
            companions: companions,
            profile: profile,
            seed: 7,
            decisions: decisions)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('叫地主'));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 850));
    }
    expect(decisions.calls.length, 2);
    for (final state in decisions.calls) {
      expect(state['bottom'], isEmpty);
      expect(state['hand'], hasLength(17));
      expect(state.containsKey('hands'), isFalse);
    }
    await tester.tap(find.text('抢地主').last);
    await tester.pumpAndSettle();
    expect(find.text('我 · 地主'), findsOneWidget);
    await tester.tap(find.text('提示'));
    await tester.pump();
    await tester.tap(find.text('出牌'));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 850));
    }
    expect(decisions.calls.length, greaterThan(2));
    expect(decisions.calls.last['bottom'], hasLength(3));
    expect(decisions.calls.last['history'], isNotEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'DoudizhuPage plays looping BGM, voices AI table quick phrases and places bubbles beside characters',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final channelCalls = <MethodCall>[];
    const channel = MethodChannel('starry/device_tools');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      channelCalls.add(call);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));

    final spoken = <(String, String)>[];
    final speech = _FakeSpeech((roleId, text) {
      spoken.add((roleId, text));
    });

    const profile = UserProfile(
      id: 'u1',
      phone: '19900000000',
      username: '小满',
      assistantName: '甜甜',
      personality: '温柔体贴',
      role: '女朋友',
      onboardingComplete: true,
    );
    const companions = [
      GameCompanion(id: 'role-left', name: '甜甜', avatarKey: '女朋友'),
      GameCompanion(id: 'role-right', name: '暖暖', avatarKey: '男朋友'),
    ];

    await tester.pumpWidget(MaterialApp(
      theme: buildStarryTheme(),
      home: DoudizhuPage(
        companions: companions,
        profile: profile,
        decisions: _Decision(bid: 1),
        speech: speech,
        seed: 7,
      ),
    ));
    await tester.pumpAndSettle();

    // BGM started on enter
    expect(
      channelCalls.any((c) =>
          c.method == 'startLoopBgm' &&
          ((c.arguments as Map)['bytes'] as Uint8List).isNotEmpty),
      isTrue,
    );

    // User opens quick phrase sheet and sends a phrase -> shown beside user seat
    // and AI companion replies with voice + side bubble beside character.
    await tester.tap(find.byTooltip('快捷语'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('不要走，决战到天亮！'));
    await tester.pump();
    expect(find.byKey(const ValueKey('doudizhu-bubble-seat-0')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 750));
    await tester.pump(const Duration(milliseconds: 100));
    expect(spoken, isNotEmpty);
    expect(spoken.last.$2, '决战到天亮，谁怕谁！');
    expect(
      channelCalls.any((c) => c.method == 'playReplyAudio'),
      isTrue,
    );
    expect(
      channelCalls.any((c) => c.method == 'setLoopBgmVolume'),
      isTrue,
    );

    final aiBubble = find.byKey(const ValueKey('doudizhu-bubble-seat-1')).evaluate().isNotEmpty
        ? find.byKey(const ValueKey('doudizhu-bubble-seat-1'))
        : find.byKey(const ValueKey('doudizhu-bubble-seat-2'));
    expect(aiBubble, findsOneWidget);
    final rect = tester.getRect(aiBubble);
    // Positioned beside companion (inner middle band, not covering outer face edge)
    expect(rect.left, greaterThan(75));
    expect(rect.right, lessThan(315));

    // Mute toggles BGM off, unmute resumes BGM
    await tester.tap(find.byTooltip('静音'));
    await tester.pump();
    expect(channelCalls.any((c) => c.method == 'pauseLoopBgm'), isTrue);

    await tester.tap(find.byTooltip('开启声音'));
    await tester.pump();
    expect(channelCalls.any((c) => c.method == 'resumeLoopBgm'), isTrue);

    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(channelCalls.any((c) => c.method == 'stopLoopBgm'), isTrue);
  });

  testWidgets(
      'AI text waits for voice start and drops new phrases until current voice finishes',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const channel = MethodChannel('starry/device_tools');
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));

    final spoken = <String>[];
    final firstChunkGate = Completer<void>();
    final finishGate = Completer<void>();
    final speech = _ControlledSpeech(
      onRequest: spoken.add,
      firstChunkGate: () => firstChunkGate,
      finishGate: () => finishGate,
    );

    const profile = UserProfile(
      id: 'u1',
      phone: '19900000000',
      username: '小满',
      assistantName: '甜甜',
      personality: '温柔体贴',
      role: '女朋友',
      onboardingComplete: true,
    );
    const companions = [
      GameCompanion(id: 'role-left', name: '甜甜', avatarKey: '女朋友'),
      GameCompanion(id: 'role-right', name: '暖暖', avatarKey: '男朋友'),
    ];

    await tester.pumpWidget(MaterialApp(
      theme: buildStarryTheme(),
      home: DoudizhuPage(
        companions: companions,
        profile: profile,
        decisions: _Decision(bid: 1),
        speech: speech,
        seed: 7,
      ),
    ));
    await tester.pumpAndSettle();

    // Trigger AI bidding (left companion calls/robs landlord).
    await tester.tap(find.text('叫地主'));
    await tester.pump(const Duration(milliseconds: 900));

    // TTS request started, but first audio chunk hasn't arrived yet -> NO text bubble yet!
    expect(spoken.length, 1);
    expect(find.byKey(const ValueKey('doudizhu-bubble-seat-1')), findsNothing);
    expect(find.byKey(const ValueKey('doudizhu-bubble-seat-2')), findsNothing);

    // Second companion also robs while first voice is still loading -> MUST NOT trigger a 2nd voice!
    await tester.pump(const Duration(milliseconds: 900));
    expect(spoken.length, 1);

    // Deliver first audio chunk -> text bubble and voice appear TOGETHER!
    firstChunkGate.complete();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('doudizhu-bubble-seat-1')), findsOneWidget);

    final bubble = find.byKey(const ValueKey('doudizhu-bubble-seat-1'));
    final speakingSize = tester.getSize(bubble);
    expect(find.descendant(of: bubble, matching: find.byIcon(Icons.volume_up_rounded)), findsNothing);

    // User sends quick phrase while first AI voice is STILL playing -> AI reply must be dropped!
    await tester.tap(find.byTooltip('快捷语'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('不要走，决战到天亮！'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 800));
    expect(spoken.length, 1);

    // Now finish the first voice -> subsequent AI phrase can trigger cleanly!
    finishGate.complete();
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 20));
    expect(tester.getSize(bubble), speakingSize);
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byKey(const ValueKey('doudizhu-bubble-seat-1')), findsNothing);

    await tester.tap(find.byTooltip('快捷语'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('手气太顺啦，再来一手！'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 50));
    expect(spoken.length, 2);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _ControlledSpeech implements DoudizhuSpeechGateway {
  _ControlledSpeech({
    required this.onRequest,
    required this.firstChunkGate,
    required this.finishGate,
  });

  final void Function(String text) onRequest;
  final Completer<void> Function() firstChunkGate;
  final Completer<void> Function() finishGate;

  @override
  Stream<Uint8List> doudizhuSpeech(String roleId, String text) async* {
    onRequest(text);
    final start = firstChunkGate();
    if (!start.isCompleted) await start.future;
    yield Uint8List.fromList(List<int>.filled(64, 1));
    final end = finishGate();
    if (!end.isCompleted) await end.future;
  }

  @override
  void stopDoudizhuSpeech() {}
}

class _FakeSpeech implements DoudizhuSpeechGateway {
  _FakeSpeech(this.onSpeak);
  final void Function(String roleId, String text) onSpeak;
  @override
  Stream<Uint8List> doudizhuSpeech(String roleId, String text) async* {
    onSpeak(roleId, text);
    yield Uint8List.fromList(List<int>.filled(64, 1));
  }

  @override
  void stopDoudizhuSpeech() {}
}
