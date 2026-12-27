import 'dart:collection';
import 'dart:math';

import 'package:senda/core/model.dart';

import 'answer.dart';

enum LessonMode {
  normal,
  legendary,
  review,
  listening,
  speaking,
  words,
  mistakes,
  timed,
}

enum Exercise {
  choice,
  bank,
  listen,
  speak,
  write,
  dictate,
  missingWord;

  bool get listening =>
      this == listen || this == dictate || this == missingWord;
}

const _mixed = [
  Exercise.choice,
  Exercise.bank,
  Exercise.listen,
  Exercise.speak,
  Exercise.write,
];

List<Exercise> _sequence(LessonMode mode) => switch (mode) {
  LessonMode.normal => _mixed,
  LessonMode.legendary => const [Exercise.write, Exercise.dictate],
  LessonMode.review => const [Exercise.bank, ..._mixed],
  LessonMode.listening => const [
    Exercise.listen,
    Exercise.missingWord,
    Exercise.dictate,
  ],
  LessonMode.speaking => const [Exercise.speak],
  LessonMode.words ||
  LessonMode.timed => const [Exercise.choice, Exercise.bank],
  LessonMode.mistakes => const [Exercise.bank, Exercise.write, Exercise.choice],
};

class Prompt {
  const Prompt(
    this.phrase,
    this.kind, {
    required this.retry,
    this.options = const [],
    this.tiles = const [],
  });

  final Phrase phrase;
  final Exercise kind;
  final bool retry;
  final List<String> options;
  final List<String> tiles;

  String get expected => switch (kind) {
    Exercise.choice => phrase.english,
    Exercise.missingWord => wordsOf(phrase.target).last,
    _ => phrase.target,
  };

  List<String> get alternatives => switch (kind) {
    Exercise.write || Exercise.bank => phrase.alternatives,
    _ => const [],
  };

  Answer grade(String text) => Answer.grade(
    text,
    expected,
    alternatives: alternatives,
    spanish: kind != Exercise.choice,
    spoken: kind == Exercise.speak,
  );
}

typedef _Task = ({Phrase phrase, Exercise kind, bool retry});

/// The queue contains exactly one entry for each still-unsolved challenge.
/// Retrying a miss cannot advance progress twice or erase the first attempt.
class LessonSession {
  LessonSession(
    List<Phrase> items, {
    this.mode = LessonMode.normal,
    Iterable<Phrase> pool = const [],
    Random? random,
  }) : total = items.length,
       _pool = [...items, ...pool],
       _random = random ?? Random() {
    final kinds = _sequence(mode);
    for (final (i, phrase) in items.indexed) {
      _queue.add((phrase: phrase, kind: kinds[i % kinds.length], retry: false));
    }
    if (!finished) _prepare();
  }

  final LessonMode mode;
  final int total;
  final Random _random;
  final List<Phrase> _pool;
  final _queue = Queue<_Task>();
  final _disabled = <Exercise>{};
  final correct = <String>{};
  final missed = <String>{};
  late Prompt prompt;
  Answer? answer;
  int _solved = 0;
  int _firstTry = 0;
  int combo = 0;

  bool get finished => _queue.isEmpty;
  double get progress => total == 0 ? 0 : _solved / total;
  int get accuracy => total == 0 ? 0 : (100 * _firstTry / total).round();
  int get solved => _solved;

  void check(String text) {
    if (finished || answer != null || wordsOf(text).isEmpty) return;
    final result = answer = prompt.grade(text);
    if (result.correct) {
      correct.add(prompt.phrase.id);
      if (!prompt.retry) _firstTry++;
      _solved++;
      combo++;
    } else {
      missed.add(prompt.phrase.id);
      combo = 0;
    }
  }

  void advance() {
    if (answer == null) return;
    final task = _queue.removeFirst();
    if (!answer!.correct) {
      _queue.add((phrase: task.phrase, kind: task.kind, retry: true));
    }
    answer = null;
    if (!finished) _prepare();
  }

  void replaceAudio() {
    if (finished || answer != null) return;
    if (prompt.kind.listening) {
      _disabled.addAll(Exercise.values.where((kind) => kind.listening));
    } else if (prompt.kind == Exercise.speak) {
      _disabled.add(Exercise.speak);
    } else {
      return;
    }
    _prepare();
  }

  void _prepare() {
    final task = _queue.first;
    var kind = task.kind;
    if (_disabled.contains(kind)) {
      kind = mode == LessonMode.legendary ? Exercise.write : Exercise.bank;
    }
    if (kind == Exercise.missingWord &&
        wordsOf(task.phrase.target).length < 2) {
      kind = Exercise.dictate;
    }
    final phrase = task.phrase;
    final options = <String>[];
    if (kind == Exercise.choice) {
      final seen = {answerKey(phrase.english)};
      final targets = [
        phrase.target,
        ...phrase.alternatives,
      ].map(answerKey).toSet();
      for (final other in _pool) {
        if (targets.contains(answerKey(other.target))) continue;
        if (seen.add(answerKey(other.english))) options.add(other.english);
        if (options.length == 8) break;
      }
      if (options.isEmpty) {
        kind = Exercise.bank;
      } else {
        options.shuffle(_random);
        if (options.length > 2) options.length = 2;
        options.add(phrase.english);
        options.shuffle(_random);
      }
    }

    prompt = Prompt(
      phrase,
      kind,
      retry: task.retry,
      options: options,
      tiles: switch (kind) {
        Exercise.bank || Exercise.listen || Exercise.write => _tiles(phrase),
        _ => const [],
      },
    );
  }

  List<String> _tiles(Phrase phrase) {
    final words = wordsOf(phrase.target);
    final seen = words.map(answerKey).toSet();
    final distractors = <String>[];
    for (final other in _pool) {
      for (final word in wordsOf(other.target)) {
        if (seen.add(answerKey(word))) distractors.add(word);
      }
      if (distractors.length >= 16) break;
    }
    distractors.shuffle(_random);
    final count = (7 - words.length).clamp(2, 4);
    return [...words, ...distractors.take(count)]..shuffle(_random);
  }
}
