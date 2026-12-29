import 'dart:async';
import 'package:flutter/services.dart';
import 'package:starry/features/entertainment/data/party_game_gateway.dart';
import 'dart:math';
import 'package:starry/features/entertainment/domain/gomoku.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/entertainment/domain/game_setup.dart';
import 'package:starry/features/entertainment/presentation/gomoku_page.dart';
import 'package:starry/features/entertainment/domain/personality.dart';
import 'package:starry/features/entertainment/presentation/personality_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Rock implements Random {
  @override
  int nextInt(int max) => 0;
  @override
  bool nextBool() => false;
  @override
  double nextDouble() => 0;
}

class _ModelVoice extends _Voice implements GomokuCommentGateway {
  late Map<String, dynamic> snapshot;
  @override
  Future<String?> gomokuComment(Map<String, dynamic> position) async {
    snapshot = position;
    return '我先占个正中间，轮到你啦。';
  }
}

class _Voice implements DoudizhuSpeechGateway {
  final chunks = StreamController<Uint8List>();
  String? text, role;
  @override
  Stream<Uint8List> doudizhuSpeech(String id, String line) {
    role = id;
    text = line;
    return chunks.stream;
  }

  @override
  void stopDoudizhuSpeech() {}
}

Widget _board(Gomoku game, [_Voice? speech]) => GomokuPage(
    game: game,
    speech: speech,
    person: const GameCompanion(id: 'one', name: '甜甜', avatarKey: '女朋友'),
    profile: const UserProfile(
        id: 'me',
        phone: '',
        username: '我',
        assistantName: '',
        personality: '',
        role: '',
        onboardingComplete: true));

Future<void> _choose(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 950));
  await tester.pump(const Duration(milliseconds: 1200));
  await tester.pump();
}

void main() {
  testWidgets('a draw retries before play, one reply per tap and no undo',
      (tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final game = Gomoku(random: _Rock());
    await tester.pumpWidget(MaterialApp(home: _board(game)));
    expect(find.byKey(const ValueKey('gomoku-board')), findsNothing);
    await _choose(tester, '石头');
    expect(game.ready, isFalse);
    await _choose(tester, '布');
    expect(game.human, 1);
    final start = game.count;
    final board = tester.getRect(find.byKey(const ValueKey('gomoku-board')));
    await tester.tapAt(board.center + Offset(board.width / 16, 0));
    await tester.tapAt(board.center - Offset(board.width / 16, 0));
    expect(game.count, start + 1);
    expect(game.at(113), game.human);
    await tester.pump(const Duration(seconds: 1));
    expect(game.count, start + 2);
    expect(find.text('悔棋'), findsNothing);
    expect(find.text('重新开始'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  test('legal moves, win in every direction, no row wrapping', () {
    for (final step in [1, 15, 14, 16]) {
      final game = Gomoku(random: _Rock())..reveal(Hand.paper);
      for (var i = 0; i < 5; i++) {
        expect(game.play(52 + i * step), isTrue);
        expect(game.play(52 + i * step), isFalse);
        if (i < 4) game.play(i);
      }
      expect(game.winning.length, 5);
      expect(game.play(100), isFalse);
      expect(game.bestMove(), isNull);
    }
    final g = Gomoku(random: _Rock())..reveal(Hand.paper);
    for (final i in [12, 40, 13, 41, 14, 42, 15, 43, 16]) {
      g.play(i);
    }
    expect(g.finished, isFalse);
  });
  test('local player takes wins and blocks immediate threats', () {
    final g = Gomoku(random: _Rock())..reveal(Hand.paper);
    for (final i in [0, 76, 1, 77, 2, 78, 3]) {
      g.play(i);
    }
    expect(g.bestMove(), 4);
    g.play(79);
    expect(g.bestMove(), 4);
  });
  test('each hand has one win one loss and one tie; opening odds stay balanced',
      () {
    for (final choice in Hand.values) {
      expect(Hand.values.where(choice.beats), hasLength(1));
      expect(Hand.values.where((other) => other.beats(choice)), hasLength(1));
      final g = Gomoku(random: Random(42));
      var wins = 0;
      for (var i = 0; i < 10000; i++) {
        g.restart();
        while (!g.ready) {
          g.reveal(choice);
        }
        if (g.human == 1) wins++;
      }
      expect(wins, inInclusiveRange(4800, 5200));
    }
  });
  test('board comments refer to the position and use complete rounds', () {
    final g = Gomoku(random: _Rock())..reveal(Hand.paper);
    for (final i in [0, 60, 1, 75, 2]) {
      g.play(i);
      expect(g.comment(), isNull);
    }
    g.play(90);
    expect(g.comment(), contains('三颗'));
    expect(g.nextCommentRound, 8);
    expect(g.comment(), isNull);
    g.restart();
    expect(g.ready, isFalse);
    expect(g.count, 0);
  });
  testWidgets(
      'companion opens at center with captions only during actual audio',
      (tester) async {
    final voice = _ModelVoice();
    final done = Completer<void>();
    const channel = MethodChannel('starry/device_tools');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      if (call.method == 'finishReplyAudio') await done.future;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    final game = Gomoku(random: _Rock());
    await tester.pumpWidget(MaterialApp(home: _board(game, voice)));
    await _choose(tester, '剪刀');
    expect(game.at(112), 1);
    expect(game.human, 2);
    expect(voice.role, 'one');
    expect(voice.snapshot['moves'], [112]);
    expect(voice.snapshot['human'], 2);
    expect(voice.text, '我先占个正中间，轮到你啦。');
    expect(find.text(voice.text!), findsNothing);
    voice.chunks.add(Uint8List(100));
    await tester.pump();
    await tester.pump();
    expect(find.text(voice.text!), findsOneWidget);
    expect(game.spoken, [voice.text]);
    unawaited(voice.chunks.close());
    await tester.pump();
    expect(find.text(voice.text!), findsOneWidget);
    done.complete();
    await tester.pump();
    await tester.pump();
    expect(find.text(voice.text!), findsNothing);
  });
  for (final humanWins in [true, false]) {
    testWidgets('settlement and return for humanWins=$humanWins',
        (tester) async {
      final game = Gomoku(random: _Rock())
        ..reveal(humanWins ? Hand.paper : Hand.scissors);
      for (final i in [0, 60, 1, 75, 2, 90, 3, 120]) {
        game.play(i);
      }
      await tester.pumpWidget(MaterialApp(
          home: Builder(
              builder: (context) => TextButton(
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute<void>(builder: (_) => _board(game))),
                  child: const Text('娱乐')))));
      await tester.tap(find.text('娱乐'));
      await tester.pumpAndSettle();
      if (humanWins) {
        final rect = tester.getRect(find.byKey(const ValueKey('gomoku-board')));
        await tester
            .tapAt(rect.topLeft + Offset(rect.width * 5 / 16, rect.width / 16));
      } else {
        await tester.pump(const Duration(milliseconds: 700));
      }
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(find.text(humanWins ? '你赢了！' : '甜甜赢了！').hitTestable(),
          findsOneWidget);
      await tester.tap(find.text(humanWins ? '重新开始' : '回到主页面'));
      await tester.pumpAndSettle();
      expect(find.text(humanWins ? '猜拳决定先手' : '娱乐'), findsOneWidget);
    });
  }
  testWidgets('a full board with no five also offers both exits',
      (tester) async {
    final game = Gomoku(random: _Rock())..reveal(Hand.paper);
    final dark = <int>[], light = <int>[];
    for (var i = 0; i < 225; i++) {
      ((i % 15 + 2 * (i ~/ 15)) % 4 < 2 ? dark : light).add(i);
    }
    for (var i = 0; i < 112; i++) {
      expect(game.play(dark[i]), isTrue);
      expect(game.play(light[i]), isTrue);
    }
    await tester.pumpWidget(MaterialApp(home: _board(game)));
    final rect = tester.getRect(find.byKey(const ValueKey('gomoku-board')));
    final last = dark.last;
    await tester.tapAt(rect.topLeft +
        Offset((last % 15 + 1) * rect.width / 16,
            (last ~/ 15 + 1) * rect.width / 16));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(game.finished, isTrue);
    expect(game.winning, isEmpty);
    expect(find.text('重新开始'), findsOneWidget);
    expect(find.text('回到主页面'), findsOneWidget);
  });

  testWidgets(
      'voice timeout falls back to temporary text and ignores late audio',
      (tester) async {
    final voice = _Voice();
    final game = Gomoku(random: _Rock());
    await tester.pumpWidget(MaterialApp(home: _board(game, voice)));
    await _choose(tester, '布');
    await tester.pump(const Duration(seconds: 5));
    expect(find.text(voice.text!), findsOneWidget);
    voice.chunks.add(Uint8List(100));
    unawaited(voice.chunks.close());
    await tester.pump(const Duration(seconds: 3));
    expect(find.text(voice.text!), findsNothing);
  });
  test('each draw has ten fresh questions and balanced scoring', () {
    expect(questionBank.map((q) => q.$1).toSet(), hasLength(100));
    for (final (_, options) in questionBank) {
      expect(options.map((o) => o.$1).toSet(), hasLength(4));
      expect(options.map((o) => o.$2).toSet(), hasLength(4));
    }
    final deck = PersonalityDeck(random: Random(42));
    var previous = <String>{};
    for (var i = 0; i < 100; i++) {
      final round = deck.draw();
      final titles = round.map((q) => q.$1).toSet();
      expect(titles, hasLength(10));
      expect(titles.intersection(previous), isEmpty);
      previous = titles;
      final result = PersonalityResult(round, List.filled(10, 0));
      for (final axis in axes) {
        expect((result.votes[axis.$1] ?? 0) + (result.votes[axis.$2] ?? 0), 5);
      }
    }
  });
  test('all 16 results are reachable with 5 votes on each axis', () {
    final prompts = PersonalityDeck().draw();
    expect(prompts.length, 10);
    expect(portraits.length, 16);
    for (final code in portraits.keys) {
      final answers = [
        for (final q in prompts)
          q.$2.indexWhere((a) => a.$2.split('').every(code.contains))
      ];
      final result = PersonalityResult(prompts, answers);
      expect(result.code, code);
      for (final letter in code.split('')) {
        expect(result.votes[letter], 5);
      }
    }
  });
  testWidgets('quiz advances on tap, scores the tenth answer and restarts',
      (tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: PersonalityPage()));
    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Prompt currentQuestion() =>
        questionBank.singleWhere((q) => find.text(q.$1).evaluate().isNotEmpty);
    final round = <Prompt>[];
    final answers = <int>[];
    for (var i = 0; i < 10; i++) {
      expect(find.text('上一题'), findsNothing);
      expect(find.text('下一题'), findsNothing);
      expect(find.text('查看结果'), findsNothing);
      expect(find.textContaining('按第一反应选择'), findsNothing);
      expect(find.text("${(i + 1).toString().padLeft(2, '0')} / 10"),
          findsOneWidget);
      final q = currentQuestion();
      round.add(q);
      final button = find.byKey(const ValueKey('answer-0'));
      answers.add(q.$2.indexWhere((o) => find
          .descendant(of: button, matching: find.text(o.$1))
          .evaluate()
          .isNotEmpty));
      await tap(button);
      expect(find.text(q.$1), findsNothing);
    }
    expect(find.text(PersonalityResult(round, answers).code), findsOneWidget);
    await tap(find.text('再测一次'));
    expect(find.text('01 / 10'), findsOneWidget);
    expect(round, isNot(contains(currentQuestion())));
    expect(tester.takeException(), isNull);
  });
}
