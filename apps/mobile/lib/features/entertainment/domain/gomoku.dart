import 'dart:math';

enum Hand {
  rock('石头'),
  paper('布'),
  scissors('剪刀');

  const Hand(this.label);
  final String label;
  bool beats(Hand other) => (index - other.index) % 3 == 1;
}

/// Freestyle rules: black opens, an unbroken line of five or more wins.
class Gomoku {
  Gomoku({Random? random}) : _random = random ?? Random() {
    restart();
  }
  static const size = 15;
  static const _directions = [(1, 0), (0, 1), (1, 1), (1, -1)];
  final Random _random;
  final _cells = List.filled(size * size, 0);
  final _moves = <int>[];
  int? _human;
  late Hand _opponent;
  bool get ready => _human != null;
  int get human => _human!;
  late int nextCommentRound;

  // Commit the opponent's hand before the player makes a choice.
  Hand reveal(Hand choice) {
    if (ready) throw StateError('先手已确定');
    final hand = _opponent;
    if (choice == hand) {
      _drawHand();
    } else {
      _human = choice.beats(hand) ? 1 : 2;
    }
    return hand;
  }

  void _drawHand() => _opponent = Hand.values[_random.nextInt(3)];
  String? _previousLine;
  String _pick(List<String> lines) {
    final options = lines.where((line) => line != _previousLine).toList();
    return _previousLine = options[_random.nextInt(options.length)];
  }

  String opening() => human == 1
      ? _pick(['你先来，我看看你怎么开局。', '黑棋归你啦，第一步想好了吗？', '这次你先手，我可要认真啦。'])
      : _pick(['那我先占个天元，轮到你啦。', '我先来，从正中间开始吧。', '这局我执黑，你打算怎么接？']);

  String? comment() {
    if (!ready || finished || count != nextCommentRound * 2) return null;
    nextCommentRound += 5 + _random.nextInt(6);
    // Prefer a fresh block or a live line over an old, closed four.
    for (final i in _moves.reversed.take(2)) {
      final owner = at(i);
      final rival = 3 - owner;
      for (final (dx, dy) in _directions) {
        final len = _run(i, dx, dy, rival) + _run(i, -dx, -dy, rival);
        if (len >= 4) {
          return owner == human
              ? _pick(['差一点！你这一步正好堵住我了。', '这都被你看出来啦，我得换条路了。'])
              : _pick(['还好赶上了，再晚一步你就赢了。', '你差一点就连成五颗了，好险！']);
        }
      }
    }
    var best = 0;
    var mine = false;
    var direction = '';
    for (final i in _moves.reversed) {
      final stone = at(i);
      for (final (dx, dy) in _directions) {
        final before = _run(i, -dx, -dy, stone), after = _run(i, dx, dy, stone);
        final length = before + after + 1;
        if (length < 3 || length <= best) continue;
        bool open(int step) {
          final x = i % size + dx * step, y = i ~/ size + dy * step;
          return x >= 0 &&
              x < size &&
              y >= 0 &&
              y < size &&
              at(y * size + x) == 0;
        }

        if (!open(-before - 1) && !open(after + 1)) continue;
        best = length;
        mine = stone != human;
        direction = dx == 0
            ? '竖'
            : dy == 0
                ? '横'
                : '斜';
      }
    }
    if (best >= 4) {
      return mine
          ? _pick(['看到我那条$direction线了吗？就差一颗啦。', '我这四颗排得还挺整齐吧。'])
          : _pick(['你这条$direction线都连了四颗了，我得小心了。', '哎，你这条四连可真吓人。']);
    }
    if (best == 3) {
      return mine
          ? _pick(['我的三颗总算连上啦。', '我这边$direction着连了三颗，发现没？'])
          : _pick(['你这三颗连起来，我可不敢大意。', '你$direction着连了三颗，我可看见了哦。']);
    }
    final x = last! % size, y = last! ~/ size;
    if (min(min(x, y), min(size - 1 - x, size - 1 - y)) < 3) {
      return _pick(['这都下到边上了，真有意思。', '棋子都快贴着边了呢。']);
    }
    if (at(112) != 0) return _pick(['天元已经被占了，接下来往哪儿走呢？', '中间这颗棋子，说不定一会儿就有用了。']);
    return _pick(['正中间还空着呢，要不要抢一下？', '咱俩居然都没占天元。']);
  }

  int get turn => 1 + _moves.length % 2;
  int get count => _moves.length;
  List<int> get moves => List.unmodifiable(_moves);
  final _spoken = <String>[];
  List<String> get spoken => List.unmodifiable(_spoken);
  void remember(String text) {
    if (_spoken.length == 3) _spoken.removeAt(0);
    _spoken.add(text);
  }

  int? get last => _moves.lastOrNull;
  int at(int i) => _cells[i];
  List<int> winning = const [];
  bool get finished => winning.isNotEmpty || count == _cells.length;
  bool get thinking => ready && !finished && turn != human;

  void restart() {
    _human = null;
    _drawHand();
    nextCommentRound = 3 + _random.nextInt(3);
    _cells.fillRange(0, _cells.length, 0);
    _moves.clear();
    _spoken.clear();
    winning = const [];
  }

  int _run(int i, int dx, int dy, int stone) {
    var x = i % size + dx, y = i ~/ size + dy, n = 0;
    while (x >= 0 &&
        x < size &&
        y >= 0 &&
        y < size &&
        _cells[y * size + x] == stone) {
      n++;
      x += dx;
      y += dy;
    }
    return n;
  }

  bool play(int i) {
    if (!ready || finished || i < 0 || i >= _cells.length || _cells[i] != 0) {
      return false;
    }
    final stone = turn;
    _cells[i] = stone;
    _moves.add(i);
    for (final (dx, dy) in _directions) {
      final before = _run(i, -dx, -dy, stone), after = _run(i, dx, dy, stone);
      if (before + after >= 4) {
        winning = [
          for (var k = -before; k <= after; k++) i + k * (dy * size + dx)
        ];
        break;
      }
    }
    return true;
  }

  // Score all five-cell windows through the candidate, including broken lines.
  int _score(int i, int stone) {
    var total = 0;
    for (final (dx, dy) in _directions) {
      for (var start = -4; start <= 0; start++) {
        var n = 0;
        for (var k = start; k < start + 5; k++) {
          final x = i % size + k * dx, y = i ~/ size + k * dy;
          if (x < 0 || x >= size || y < 0 || y >= size) {
            n = -1;
            break;
          }
          final v = _cells[y * size + x];
          if (v == 0) continue;
          if (v != stone) {
            n = -1;
            break;
          }
          n++;
        }
        if (n == 4) return 1000000;
        if (n > 0) total += const [0, 3, 65, 1600][n];
      }
    }
    return total;
  }

  int? bestMove() {
    if (!ready || finished) return null;
    if (count == 0) return _cells.length ~/ 2;
    final choices = <int>[];
    var best = -1;
    for (var i = 0; i < _cells.length; i++) {
      if (_cells[i] != 0) continue;
      final score = _score(i, turn) * 11 + _score(i, 3 - turn) * 10;
      if (score > best) {
        best = score;
        choices.clear();
      }
      if (score == best) choices.add(i);
    }
    return choices[_random.nextInt(choices.length)];
  }
}
