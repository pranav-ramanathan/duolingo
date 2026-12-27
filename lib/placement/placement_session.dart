import 'dart:math';

import '../core/model.dart';
import '../lesson/answer.dart' show answerKey;

class PlacementQuestion {
  const PlacementQuestion._(
    this.unitIndex,
    this.phrase,
    this.chooseSpanish,
    this.options,
  );

  final int unitIndex;
  final Phrase phrase;
  final bool chooseSpanish;
  final List<String> options;

  String get prompt => chooseSpanish ? phrase.english : phrase.target;
  String get expected => chooseSpanish ? phrase.target : phrase.english;
}

/// A reading check, independent of the learner's account and rewards.
/// Unit indexes are zero-based, including the first unit not yet studied.
class PlacementSession {
  PlacementSession(this.course, {this.targetUnit, Random? random})
    : _random = random ?? Random(),
      _estimate = _Estimate(course.units.length) {
    final target = targetUnit ?? 0;
    if (target < 0 || target >= course.units.length) {
      _available = false;
    } else if (targetUnit == 0 || course.units.length == 1) {
      _finished = true;
      _recommendation = 0;
    } else {
      _prepare();
    }
  }

  static const checkpointPass = 4;
  final Course course;
  final int? targetUnit;
  final Random _random;
  final _Estimate _estimate;
  final _asked = <String>{};
  final _shown = <Phrase>{};
  bool _available = true;
  bool _finished = false;
  int _answered = 0;
  int _correct = 0;
  int? _recommendation;
  Phrase? _review;
  bool? _answer;
  late PlacementQuestion _question;

  bool get available => _available;
  bool get finished => _finished;
  int? get recommendedUnit => _recommendation;
  int get answered => _answered;
  int get correct => _correct;
  Phrase? get review => _review;
  int get total => targetUnit == null ? 10 : 5;
  PlacementQuestion get question => _question;
  bool? get answer => _answer;

  // Don't ask a new learner to struggle through ten unfamiliar phrases.
  bool get lastAnswer =>
      answered == total ||
      (targetUnit == null && answered == 3 && correct == 0);

  /// A null choice means "I'm not sure". A revealed answer is final.
  void check(String? choice) {
    if (!available || finished || answer != null) return;
    if (choice != null && !question.options.contains(choice)) return;
    final hit = choice == question.expected;
    _answer = hit;
    _answered++;
    if (hit) {
      _correct++;
    } else {
      _review = question.phrase;
    }
    if (targetUnit == null) _estimate.record(question.unitIndex, hit);
  }

  void advance() {
    if (finished || answer == null) return;
    _answer = null;
    if (lastAnswer) {
      _finished = true;
      if (targetUnit == null) {
        _recommendation = _estimate.start;
      } else if (correct >= checkpointPass) {
        _recommendation = targetUnit;
      }
      return;
    }
    _prepare();
  }

  int _nextUnit() {
    final target = targetUnit;
    if (target == null) return _estimate.nextUnit;
    // Sample the earlier path, then confirm the most recent prerequisites.
    final previous = target - 1;
    return switch (answered) {
      0 => previous ~/ 3,
      1 => 2 * previous ~/ 3,
      2 => max(0, previous - 1),
      _ => previous,
    };
  }

  void _prepare() {
    final index = _nextUnit();
    final unit = course.units[index];
    final pool = unit.lessons.expand((l) => l.items).toList()..shuffle(_random);
    final candidates = pool.where((p) => !_asked.contains(answerKey(p.target)));
    final phrase =
        candidates.where((p) => !_shown.contains(p)).firstOrNull ??
        candidates.firstOrNull;
    if (phrase == null) {
      _available = false;
      return;
    }
    _asked.add(answerKey(phrase.target));
    final spanish = answered.isOdd;
    String label(Phrase p) => spanish ? p.target : p.english;

    // Prefer plausible alternatives from the same scene and sentence type.
    // An option from a future unit must never appear in a checkpoint.
    final lesson = unit.lessons.firstWhere((l) => l.items.contains(phrase));
    int group(Phrase other) {
      if (other.target.contains('?') != phrase.target.contains('?')) return 3;
      if (_shown.contains(other)) return 2;
      return lesson.items.contains(other) ? 0 : 1;
    }

    int gap(Phrase p) => (label(p).length - label(phrase).length).abs();
    pool.sort((a, b) {
      final order = group(a).compareTo(group(b));
      return order != 0 ? order : gap(a).compareTo(gap(b));
    });
    final options = <String>[];
    final translations = <String>{};
    final meanings = <String>{};
    for (final item in [phrase, ...pool]) {
      final forms = [item.target, ...item.alternatives].map(answerKey);
      final meaning = answerKey(item.english);
      if (meanings.contains(meaning) || forms.any(translations.contains)) {
        continue;
      }
      translations.addAll(forms);
      meanings.add(meaning);
      _shown.add(item);
      options.add(label(item));
      if (options.length == 4) break;
    }
    if (options.length != 4) {
      _available = false;
      return;
    }
    options.shuffle(_random);
    _question = PlacementQuestion._(
      index,
      phrase,
      spanish,
      List.unmodifiable(options),
    );
  }
}

/// Each weight represents a possible starting unit. No single answer removes
/// any unit from consideration, so an early slip can be recovered from.
class _Estimate {
  _Estimate(int length)
    : _weights = List.generate(length, (i) => 1 / sqrt(i + 1));

  // A mild bias toward earlier units keeps the opening jump manageable.
  final List<double> _weights;
  final List<int> _hits = [];
  double get _sum => _weights.reduce((a, b) => a + b);

  int get nextUnit {
    if (_hits.isEmpty) return 0;
    // Ask about the boundary that most evenly splits the remaining weight.
    var gap = _sum / 2;
    var bestGap = gap;
    var best = 0;
    for (var i = 0; i < _weights.length - 1; i++) {
      gap -= _weights[i];
      if (gap.abs() < bestGap) {
        bestGap = gap.abs();
        best = i;
      }
    }
    return best;
  }

  void record(int unit, bool correct) {
    if (correct) _hits.add(unit);
    // Approximate a familiar phrase with one slip in eight. A blind
    // four-way guess gets two right in eight. These are heuristic weights.
    for (var start = 0; start < _weights.length; start++) {
      final familiar = start > unit;
      final hits = familiar ? 7 : 2;
      _weights[start] *= correct ? hits : 8 - hits;
    }
  }

  int get start {
    if (_hits.length < 4) return 0;
    // Err toward review when the evidence is mixed. Use the lower quartile
    // and never skip past material supported by fewer than two correct answers.
    _hits.sort();
    final limit = _hits[_hits.length - 2] + 1;
    var remaining = _sum / 4;
    for (var i = 0; i < limit; i++) {
      remaining -= _weights[i];
      if (remaining <= 0) return i;
    }
    return limit;
  }
}
