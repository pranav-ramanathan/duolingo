import 'dart:math';

import 'package:senda/core/model.dart';
import 'package:senda/lesson/answer.dart' show answerKey;

typedef PairTile = ({Phrase phrase, bool target});

/// One or two boards, with no repeated prompt or ambiguous translation.
/// Candidates arrive in priority order so a recent mistake wins a tie.
class PairRound {
  PairRound(Iterable<Phrase> candidates) {
    final ids = <String>{};
    final left = <String>{};
    final right = <String>{};
    for (final phrase in candidates) {
      final spellings = [
        phrase.target,
        ...phrase.alternatives,
      ].map(answerKey).toSet();
      final translation = answerKey(phrase.english);
      if (ids.contains(phrase.id) ||
          spellings.any(left.contains) ||
          right.contains(translation)) {
        continue;
      }
      _deck.add(phrase);
      ids.add(phrase.id);
      left.addAll(spellings);
      right.add(translation);
      if (_deck.length == 10) break;
    }
    _deck.shuffle();
    deal();
  }

  final _deck = <Phrase>[];
  final matched = <String>{};
  final missed = <String>{};
  late List<Phrase> targets;
  late List<Phrase> translations;
  PairTile? selection;
  Set<PairTile> mismatch = const {};
  int streak = 0;
  int best = 0;

  int get total => _deck.length;
  int get xp => matched.length * 2;
  bool get done => matched.length == total;
  bool get boardCleared => targets.every((item) => matched.contains(item.id));

  void deal() {
    // Split six to ten cards evenly so the last board isn't one obvious pair.
    final remaining = _deck.skip(matched.length);
    final size = remaining.length > 5
        ? (remaining.length + 1) ~/ 2
        : remaining.length;
    targets = remaining.take(size).toList();
    translations = targets.toList()..shuffle();
    if (size > 1 &&
        targets.indexed.every((entry) => entry.$2 == translations[entry.$1])) {
      translations.add(translations.removeAt(0));
    }
    selection = null;
    mismatch = const {};
  }

  void pick(Phrase phrase, {required bool target}) {
    if (matched.contains(phrase.id) || !targets.contains(phrase)) return;
    final tile = (phrase: phrase, target: target);
    mismatch = const {};
    final first = selection;
    if (first == null || first.target == target) {
      selection = first == tile ? null : tile;
      return;
    }
    selection = null;
    if (first.phrase.id == phrase.id) {
      matched.add(phrase.id);
      streak++;
      best = max(best, streak);
    } else {
      // The first tile is the prompt. The other is just a distractor.
      missed.add(first.phrase.id);
      streak = 0;
      mismatch = {first, tile};
    }
  }
}
