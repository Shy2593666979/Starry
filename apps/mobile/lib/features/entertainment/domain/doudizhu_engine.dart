import 'dart:math' as math;

enum CardSuit { spade, heart, club, diamond, joker }

/// Standard 54-card Dou Dizhu playing card.
/// Weights: 3..10 -> 3..10, J->11, Q->12, K->13, A->14, 2->15, 小王->16, 大王->17.
class PlayingCard implements Comparable<PlayingCard> {
  const PlayingCard({
    required this.id,
    required this.weight,
    required this.suit,
  });

  final int id; // 0..53 unique
  final int weight; // 3..17
  final CardSuit suit;

  bool get isJoker => suit == CardSuit.joker;
  bool get isBigJoker => weight == 17;
  bool get isSmallJoker => weight == 16;
  bool get isRed =>
      suit == CardSuit.heart || suit == CardSuit.diamond || isBigJoker;

  String get rankLabel => switch (weight) {
        11 => 'J',
        12 => 'Q',
        13 => 'K',
        14 => 'A',
        15 => '2',
        16 => '小王',
        17 => '大王',
        _ => '$weight',
      };

  String get shortRankLabel => switch (weight) {
        16 => '王',
        17 => '王',
        _ => rankLabel,
      };

  String get suitSymbol => switch (suit) {
        CardSuit.spade => '♠',
        CardSuit.heart => '♥',
        CardSuit.club => '♣',
        CardSuit.diamond => '♦',
        CardSuit.joker => isBigJoker ? '★' : '☆',
      };

  /// Sort descending by weight (大王 > 小王 > 2 > A > ... > 3), then ♠ ♥ ♣ ♦.
  @override
  int compareTo(PlayingCard other) {
    final w = other.weight.compareTo(weight);
    if (w != 0) return w;
    return suit.index.compareTo(other.suit.index);
  }

  @override
  bool operator ==(Object other) => other is PlayingCard && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => '$rankLabel$suitSymbol';
}

enum DoudizhuComboType {
  single,
  pair,
  triple,
  tripleOne,
  triplePair,
  straight,
  pairStraight,
  airplane,
  airplaneSingles,
  airplanePairs,
  fourTwoSingles,
  fourTwoPairs,
  bomb,
  rocket,
}

class DoudizhuCombo {
  const DoudizhuCombo({
    required this.type,
    required this.mainWeight,
    required this.length,
    required this.cards,
  });

  final DoudizhuComboType type;
  final int mainWeight;
  final int length; // total card count or sequence length
  final List<PlayingCard> cards;

  bool get isBomb => type == DoudizhuComboType.bomb;
  bool get isRocket => type == DoudizhuComboType.rocket;

  String get label => switch (type) {
        DoudizhuComboType.single => '单张',
        DoudizhuComboType.pair => '对子',
        DoudizhuComboType.triple => '三不带',
        DoudizhuComboType.tripleOne => '三带一',
        DoudizhuComboType.triplePair => '三带二',
        DoudizhuComboType.straight => '顺子',
        DoudizhuComboType.pairStraight => '连对',
        DoudizhuComboType.airplane ||
        DoudizhuComboType.airplaneSingles ||
        DoudizhuComboType.airplanePairs =>
          '飞机',
        DoudizhuComboType.fourTwoSingles ||
        DoudizhuComboType.fourTwoPairs =>
          '四带二',
        DoudizhuComboType.bomb => '炸弹',
        DoudizhuComboType.rocket => '王炸',
      };

  /// Whether [this] combo legally beats [previous].
  bool beats(DoudizhuCombo? previous) {
    if (previous == null) return true;
    if (isRocket) return !previous.isRocket;
    if (previous.isRocket) return false;
    if (isBomb) {
      if (!previous.isBomb) return true;
      return mainWeight > previous.mainWeight;
    }
    if (previous.isBomb) return false;
    if (type != previous.type) return false;
    if (length != previous.length) return false;
    if (cards.length != previous.cards.length) return false;
    return mainWeight > previous.mainWeight;
  }
}

/// Pure, deterministic Dou Dizhu rule evaluator, deck dealer, hint finder & AI player.
class DoudizhuEngine {
  const DoudizhuEngine._();

  static List<PlayingCard> fullDeck() {
    final deck = <PlayingCard>[];
    var id = 0;
    for (var w = 3; w <= 15; w++) {
      for (final suit in const [
        CardSuit.spade,
        CardSuit.heart,
        CardSuit.club,
        CardSuit.diamond,
      ]) {
        deck.add(PlayingCard(id: id++, weight: w, suit: suit));
      }
    }
    deck.add(PlayingCard(id: id++, weight: 16, suit: CardSuit.joker));
    deck.add(PlayingCard(id: id++, weight: 17, suit: CardSuit.joker));
    return deck;
  }

  /// Deals 3 hands of 17 cards plus 3 bottom cards (底牌), sorted descending.
  static ({List<List<PlayingCard>> hands, List<PlayingCard> bottom}) deal([
    math.Random? random,
  ]) {
    final rng = random ?? math.Random();
    final deck = fullDeck()..shuffle(rng);
    final hands = [
      deck.sublist(0, 17)..sort(),
      deck.sublist(17, 34)..sort(),
      deck.sublist(34, 51)..sort(),
    ];
    final bottom = deck.sublist(51, 54)..sort();
    return (hands: hands, bottom: bottom);
  }

  /// Classifies a non-empty list of cards into a legal [DoudizhuCombo], or null if invalid.
  static DoudizhuCombo? classify(List<PlayingCard> rawCards) {
    if (rawCards.isEmpty) return null;
    final cards = List<PlayingCard>.of(rawCards)..sort();
    final n = cards.length;
    final counts = <int, int>{};
    for (final c in cards) {
      counts[c.weight] = (counts[c.weight] ?? 0) + 1;
    }

    // 1. Single
    if (n == 1) {
      return DoudizhuCombo(
        type: DoudizhuComboType.single,
        mainWeight: cards[0].weight,
        length: 1,
        cards: cards,
      );
    }

    // 2. Rocket (王炸) or Pair
    if (n == 2) {
      if (counts.containsKey(16) && counts.containsKey(17)) {
        return DoudizhuCombo(
          type: DoudizhuComboType.rocket,
          mainWeight: 17,
          length: 2,
          cards: cards,
        );
      }
      if (counts.length == 1) {
        return DoudizhuCombo(
          type: DoudizhuComboType.pair,
          mainWeight: cards[0].weight,
          length: 2,
          cards: cards,
        );
      }
      return null;
    }

    // 3. Triple
    if (n == 3) {
      if (counts.length == 1) {
        return DoudizhuCombo(
          type: DoudizhuComboType.triple,
          mainWeight: cards[0].weight,
          length: 3,
          cards: cards,
        );
      }
      return null;
    }

    // 4. Bomb or Triple+1
    if (n == 4) {
      if (counts.length == 1) {
        return DoudizhuCombo(
          type: DoudizhuComboType.bomb,
          mainWeight: cards[0].weight,
          length: 4,
          cards: cards,
        );
      }
      if (counts.length == 2 && counts.values.contains(3)) {
        final main = counts.entries.firstWhere((e) => e.value == 3).key;
        return DoudizhuCombo(
          type: DoudizhuComboType.tripleOne,
          mainWeight: main,
          length: 4,
          cards: cards,
        );
      }
      return null;
    }

    // 5. Triple+Pair
    if (n == 5 && counts.length == 2 && counts.values.contains(3)) {
      final main = counts.entries.firstWhere((e) => e.value == 3).key;
      return DoudizhuCombo(
        type: DoudizhuComboType.triplePair,
        mainWeight: main,
        length: 5,
        cards: cards,
      );
    }

    // 6. Straight (顺子: >=5 consecutive singles, max weight <= 14 (A))
    if (n >= 5 && counts.length == n && counts.values.every((v) => v == 1)) {
      final weights = counts.keys.toList()..sort();
      if (weights.last <= 14 && _isConsecutive(weights)) {
        return DoudizhuCombo(
          type: DoudizhuComboType.straight,
          mainWeight: weights.first,
          length: n,
          cards: cards,
        );
      }
    }

    // 7. Pair straight (连对: >=3 consecutive pairs, max weight <= 14)
    if (n >= 6 && n.isEven && counts.values.every((v) => v == 2)) {
      final weights = counts.keys.toList()..sort();
      if (weights.length >= 3 &&
          weights.last <= 14 &&
          _isConsecutive(weights)) {
        return DoudizhuCombo(
          type: DoudizhuComboType.pairStraight,
          mainWeight: weights.first,
          length: weights.length,
          cards: cards,
        );
      }
    }

    // 8. Four + two singles (6 cards) or Four + two pairs (8 cards)
    if (n == 6 && counts.values.contains(4)) {
      final main = counts.entries.firstWhere((e) => e.value == 4).key;
      return DoudizhuCombo(
        type: DoudizhuComboType.fourTwoSingles,
        mainWeight: main,
        length: 6,
        cards: cards,
      );
    }
    if (n == 8 && counts.values.contains(4)) {
      final fourEntries = counts.entries.where((e) => e.value == 4).toList();
      final otherValues = counts.entries
          .where((e) => e.key != fourEntries.last.key)
          .map((e) => e.value)
          .toList();
      if (otherValues.every((v) => v == 2 || v == 4)) {
        final main = fourEntries.map((e) => e.key).reduce(math.max);
        return DoudizhuCombo(
          type: DoudizhuComboType.fourTwoPairs,
          mainWeight: main,
          length: 8,
          cards: cards,
        );
      }
    }

    // 9. Airplanes (飞机不带 / 飞机带单 / 飞机带对)
    final tripleCandidates = counts.entries
        .where((e) => e.value == 3 && e.key <= 14)
        .map((e) => e.key)
        .toList()
      ..sort();
    if (tripleCandidates.length >= 2) {
      // Pure airplane (no wings)
      if (n % 3 == 0 &&
          tripleCandidates.length * 3 == n &&
          counts.values.every((v) => v == 3) &&
          _isConsecutive(tripleCandidates)) {
        return DoudizhuCombo(
          type: DoudizhuComboType.airplane,
          mainWeight: tripleCandidates.first,
          length: tripleCandidates.length,
          cards: cards,
        );
      }
      // Airplane + k singles (4*k cards)
      if (n % 4 == 0) {
        final k = n ~/ 4;
        final seq = _findConsecutiveSubsequence(tripleCandidates, k);
        if (seq != null) {
          return DoudizhuCombo(
            type: DoudizhuComboType.airplaneSingles,
            mainWeight: seq.first,
            length: k,
            cards: cards,
          );
        }
      }
      // Airplane + k pairs (5*k cards)
      if (n % 5 == 0) {
        final k = n ~/ 5;
        final seq = _findConsecutiveSubsequence(tripleCandidates, k);
        if (seq != null) {
          final seqSet = seq.toSet();
          final remaining = <int, int>{};
          for (final entry in counts.entries) {
            final left =
                seqSet.contains(entry.key) ? entry.value - 3 : entry.value;
            if (left > 0) remaining[entry.key] = left;
          }
          if (remaining.values.every((v) => v == 2 || v == 4)) {
            return DoudizhuCombo(
              type: DoudizhuComboType.airplanePairs,
              mainWeight: seq.first,
              length: k,
              cards: cards,
            );
          }
        }
      }
    }

    return null;
  }

  static bool _isConsecutive(List<int> sorted) {
    for (var i = 1; i < sorted.length; i++) {
      if (sorted[i] != sorted[i - 1] + 1) return false;
    }
    return true;
  }

  static List<int>? _findConsecutiveSubsequence(List<int> sorted, int k) {
    if (k < 2 || sorted.length < k) return null;
    // Prefer highest sequence when multiple exist (e.g. 333 444 555 + 666)
    for (var start = sorted.length - k; start >= 0; start--) {
      final sub = sorted.sublist(start, start + k);
      if (_isConsecutive(sub)) return sub;
    }
    return null;
  }

  static Map<int, List<PlayingCard>> _groupByWeight(List<PlayingCard> hand) {
    final map = <int, List<PlayingCard>>{};
    for (final card in hand) {
      map.putIfAbsent(card.weight, () => []).add(card);
    }
    return map;
  }

  /// Finds all candidate legal moves in [hand] that beat [target] (ordered weakest-first).
  /// When [target] is null (opening / free lead), returns smart lead suggestions.
  static List<DoudizhuCombo> findHints(
    List<PlayingCard> hand,
    DoudizhuCombo? target,
  ) {
    if (hand.isEmpty) return const [];
    final groups = _groupByWeight(hand);
    final weightsAsc = groups.keys.toList()..sort();

    if (target == null) {
      return _openingCandidates(hand, groups, weightsAsc);
    }

    if (target.isRocket) return const [];
    // Always offer an immediate win before considering individual kickers.
    final whole = classify(hand);
    if (whole != null && whole.beats(target)) return [whole];

    final results = <DoudizhuCombo>[];

    void addIfBeats(List<PlayingCard> picked) {
      final combo = classify(picked);
      if (combo != null && combo.beats(target)) {
        results.add(combo);
      }
    }

    switch (target.type) {
      case DoudizhuComboType.single:
        // Prefer exact single cards before breaking pairs/triples/bombs
        for (final sizePref in [1, 2, 3, 4]) {
          for (final w in weightsAsc) {
            if (w > target.mainWeight && groups[w]!.length == sizePref) {
              addIfBeats([groups[w]!.first]);
            }
          }
        }
      case DoudizhuComboType.pair:
        for (final sizePref in [2, 3, 4]) {
          for (final w in weightsAsc) {
            if (w > target.mainWeight && groups[w]!.length == sizePref) {
              addIfBeats(groups[w]!.take(2).toList());
            }
          }
        }
      case DoudizhuComboType.triple:
        for (final w in weightsAsc) {
          if (w > target.mainWeight && groups[w]!.length >= 3) {
            addIfBeats(groups[w]!.take(3).toList());
          }
        }
      case DoudizhuComboType.tripleOne:
        for (final w in weightsAsc) {
          if (w > target.mainWeight && groups[w]!.length >= 3) {
            final kicker = _pickSmallestSingles(groups, {w}, 1);
            if (kicker != null) {
              addIfBeats([...groups[w]!.take(3), ...kicker]);
            }
          }
        }
      case DoudizhuComboType.triplePair:
        for (final w in weightsAsc) {
          if (w > target.mainWeight && groups[w]!.length >= 3) {
            final kicker = _pickSmallestPairs(groups, {w}, 1);
            if (kicker != null) {
              addIfBeats([...groups[w]!.take(3), ...kicker]);
            }
          }
        }
      case DoudizhuComboType.straight:
        final len = target.length;
        for (var start = target.mainWeight + 1;
            start + len - 1 <= 14;
            start++) {
          var ok = true;
          final picked = <PlayingCard>[];
          for (var w = start; w < start + len; w++) {
            if (!groups.containsKey(w)) {
              ok = false;
              break;
            }
            picked.add(groups[w]!.first);
          }
          if (ok) addIfBeats(picked);
        }
      case DoudizhuComboType.pairStraight:
        final len = target.length;
        for (var start = target.mainWeight + 1;
            start + len - 1 <= 14;
            start++) {
          var ok = true;
          final picked = <PlayingCard>[];
          for (var w = start; w < start + len; w++) {
            if ((groups[w]?.length ?? 0) < 2) {
              ok = false;
              break;
            }
            picked.addAll(groups[w]!.take(2));
          }
          if (ok) addIfBeats(picked);
        }
      case DoudizhuComboType.airplane:
      case DoudizhuComboType.airplaneSingles:
      case DoudizhuComboType.airplanePairs:
        final k = target.length;
        for (var start = target.mainWeight + 1; start + k - 1 <= 14; start++) {
          var ok = true;
          final core = <PlayingCard>[];
          final used = <int>{};
          for (var w = start; w < start + k; w++) {
            if ((groups[w]?.length ?? 0) < 3) {
              ok = false;
              break;
            }
            core.addAll(groups[w]!.take(3));
            used.add(w);
          }
          if (!ok) continue;
          if (target.type == DoudizhuComboType.airplane) {
            addIfBeats(core);
          } else if (target.type == DoudizhuComboType.airplaneSingles) {
            final wings = _pickSmallestSingles(groups, used, k);
            if (wings != null) addIfBeats([...core, ...wings]);
          } else {
            final wings = _pickSmallestPairs(groups, used, k);
            if (wings != null) addIfBeats([...core, ...wings]);
          }
        }
      case DoudizhuComboType.fourTwoSingles:
        for (final w in weightsAsc) {
          if (w > target.mainWeight && groups[w]!.length == 4) {
            final wings = _pickSmallestSingles(groups, {w}, 2);
            if (wings != null) addIfBeats([...groups[w]!, ...wings]);
          }
        }
      case DoudizhuComboType.fourTwoPairs:
        for (final w in weightsAsc) {
          if (w > target.mainWeight && groups[w]!.length == 4) {
            final wings = _pickSmallestPairs(groups, {w}, 2);
            if (wings != null) addIfBeats([...groups[w]!, ...wings]);
          }
        }
      case DoudizhuComboType.bomb:
        for (final w in weightsAsc) {
          if (w > target.mainWeight && groups[w]!.length == 4) {
            addIfBeats(groups[w]!);
          }
        }
      case DoudizhuComboType.rocket:
        break;
    }

    // Add bombs (if target wasn't already a bomb)
    if (!target.isBomb) {
      for (final w in weightsAsc) {
        if (groups[w]!.length == 4) {
          addIfBeats(groups[w]!);
        }
      }
    }

    // Add rocket if held
    if (groups.containsKey(16) && groups.containsKey(17)) {
      addIfBeats([groups[17]!.first, groups[16]!.first]);
    }

    return results;
  }

  static List<DoudizhuCombo> _openingCandidates(
    List<PlayingCard> hand,
    Map<int, List<PlayingCard>> groups,
    List<int> weightsAsc,
  ) {
    final results = <DoudizhuCombo>[];
    // 0. If entire hand is one valid combo, always put it first!
    final whole = classify(hand);
    if (whole != null) results.add(whole);

    // Keep connected triples together. Offer runs with distinct legal wings.
    for (final copies in [3, 2, 1]) {
      final minRun = copies == 3
          ? 2
          : copies == 2
              ? 3
              : 5;
      for (var start = 3; start <= 15 - minRun; start++) {
        final core = <PlayingCard>[];
        final ranks = <int>{};
        for (var rank = start; rank <= 14; rank++) {
          final group = groups[rank];
          if (group == null || group.length < copies || group.length == 4) {
            break;
          }
          core.addAll(group.take(copies));
          ranks.add(rank);
        }
        if (ranks.length < minRun) continue;
        if (copies == 3) {
          for (final wings in [
            _pickSmallestPairs(groups, ranks, ranks.length),
            _pickSmallestSingles(groups, ranks, ranks.length)
          ]) {
            if (wings != null) {
              final move = classify([...core, ...wings]);
              if (move != null) results.add(move);
            }
          }
        }
        results.add(classify(core)!);
      }
    }

    // 3. Lowest triple + single / pair / triple
    for (final w in weightsAsc) {
      if (groups[w]!.length == 3) {
        final one = _pickSmallestSingles(groups, {w}, 1);
        if (one != null) {
          final c = classify([...groups[w]!, ...one]);
          if (c != null) results.add(c);
        }
        final pair = _pickSmallestPairs(groups, {w}, 1);
        if (pair != null) {
          final c = classify([...groups[w]!, ...pair]);
          if (c != null) results.add(c);
        }
        final c = classify(groups[w]!);
        if (c != null) results.add(c);
      }
    }

    // 4. Pairs (lowest first)
    for (final w in weightsAsc) {
      if (groups[w]!.length == 2) {
        final c = classify(groups[w]!);
        if (c != null) results.add(c);
      }
    }

    // 5. Singles (lowest first)
    for (final w in weightsAsc) {
      if (groups[w]!.length == 1) {
        final c = classify([groups[w]!.first]);
        if (c != null) results.add(c);
      }
    }

    // 6. Bombs / rocket last
    for (final w in weightsAsc) {
      if (groups[w]!.length == 4) {
        final c = classify(groups[w]!);
        if (c != null) results.add(c);
      }
    }
    if (groups.containsKey(16) && groups.containsKey(17)) {
      final c = classify([groups[17]!.first, groups[16]!.first]);
      if (c != null) results.add(c);
    }

    // Also allow the model to split a set to block a player going out.
    for (final group in groups.values) {
      if (group.length >= 3) results.add(classify(group.take(2).toList())!);
      if (group.length >= 2) results.add(classify([group.first])!);
      if (group.length == 4) {
        final exclude = {group.first.weight};
        for (final extra in [
          _pickSmallestSingles(groups, exclude, 2),
          _pickSmallestPairs(groups, exclude, 2)
        ]) {
          if (extra != null) {
            final combo = classify([...group, ...extra]);
            if (combo != null) results.add(combo);
          }
        }
      }
    }
    // Deduplicate by card id set
    final seen = <String>{};
    return results.where((c) {
      final key = c.cards.map((e) => e.id).join(',');
      return seen.add(key);
    }).toList();
  }

  static List<PlayingCard>? _pickSmallestSingles(
    Map<int, List<PlayingCard>> groups,
    Set<int> exclude,
    int count,
  ) {
    final weightsAsc = groups.keys.toList()..sort();
    final picked = <PlayingCard>[];
    for (final pref in [1, 2, 3]) {
      for (final w in weightsAsc) {
        if (exclude.contains(w) || groups[w]!.length != pref) continue;
        for (final card in groups[w]!) {
          picked.add(card);
          if (picked.length == count) return picked;
        }
      }
    }
    return null;
  }

  static List<PlayingCard>? _pickSmallestPairs(
    Map<int, List<PlayingCard>> groups,
    Set<int> exclude,
    int count,
  ) {
    final weightsAsc = groups.keys.toList()..sort();
    final picked = <PlayingCard>[];
    for (final pref in [2, 3]) {
      for (final w in weightsAsc) {
        if (exclude.contains(w) || groups[w]!.length != pref) continue;
        picked.addAll(groups[w]!.take(2));
        if (picked.length == count * 2) return picked;
      }
    }
    return null;
  }

  /// Evaluates hand strength (0..100) for AI bidding decisions.
  static int evaluateBidStrength(List<PlayingCard> hand) {
    final groups = _groupByWeight(hand);
    var score = 0;
    if (groups.containsKey(17)) score += 26;
    if (groups.containsKey(16)) score += 18;
    score += (groups[15]?.length ?? 0) * 12; // 2s
    score += (groups[14]?.length ?? 0) * 6; // As
    for (final entry in groups.entries) {
      if (entry.value.length == 4) score += 22;
      if (entry.value.length == 3 && entry.key >= 10) score += 8;
    }
    return score.clamp(0, 100);
  }

  /// Smart AI move choice respecting landlord vs teammate cooperation.
  static DoudizhuCombo? chooseAiMove({
    required List<PlayingCard> hand,
    required DoudizhuCombo? tableCombo,
    required int seat,
    required int landlordSeat,
    required int? lastPlayerSeat,
    required int opponentMinCards,
  }) {
    final hints = findHints(hand, tableCombo);
    if (hints.isEmpty) return null;

    // Leading freely: always play best opening candidate
    if (tableCombo == null || lastPlayerSeat == seat) {
      return hints.first;
    }

    // Teammate cooperation: if both seats are farmers and teammate played a decent card,
    // pass unless we can win immediately or teammate played very low.
    final isLandlord = seat == landlordSeat;
    final lastWasLandlord = lastPlayerSeat == landlordSeat;
    if (!isLandlord && !lastWasLandlord) {
      // Teammate is currently winning the trick!
      if (hints.first.cards.length == hand.length) return hints.first;
      if (tableCombo.mainWeight >= 11 || tableCombo.isBomb) {
        return null; // Let teammate keep control
      }
    }

    // Avoid wasting bombs/rockets early unless opponent is low on cards or we can clear out
    final chosen = hints.first;
    if ((chosen.isBomb || chosen.isRocket) &&
        hand.length > 6 &&
        opponentMinCards > 5 &&
        !tableCombo.isBomb) {
      return null;
    }

    return chosen;
  }
}
