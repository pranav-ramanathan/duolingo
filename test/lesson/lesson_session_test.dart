import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/lesson/lesson_session.dart';

const _coffee = Phrase(
  id: 'es/0/0/0',
  target: 'Un café, por favor.',
  english: 'A coffee, please.',
  alternatives: ['Por favor, un café.'],
  tip: 'Use un before café.',
);
const _hello = Phrase(
  id: 'es/0/0/1',
  target: 'Hola, hola.',
  english: 'Hello, hello.',
  tip: 'H is silent.',
);
const _milk = Phrase(
  id: 'es/0/0/2',
  target: 'Con leche.',
  english: 'With milk.',
  tip: 'Con means with.',
);
const _items = [_coffee, _hello, _milk];

void main() {
  test(
    'starts with recognition and preserves duplicate tiles when shuffling',
    () {
      final session = LessonSession(_items, random: Random(11));
      expect(session.prompt.kind, Exercise.choice);
      expect(
        session.prompt.options,
        unorderedEquals(_items.map((i) => i.english)),
      );
      session.check(_coffee.english);
      session.advance();
      expect(session.prompt.kind, Exercise.bank);
      expect(session.prompt.tiles, containsAll(['Hola', 'hola']));
      expect(session.prompt.tiles.length, greaterThan(2));
      session.check('hola hola');
      expect(session.answer!.correct, isTrue);
      session.advance();
      expect(session.prompt.kind, Exercise.listen);
    },
  );

  test(
    'retries every miss until correct, without inflating progress or accuracy',
    () {
      final session = LessonSession([_coffee, _hello]);
      session.check('wrong');
      session.check(_coffee.english);
      expect(session.answer!.correct, isFalse);
      expect(session.progress, 0);
      session.advance();
      session.advance();
      expect(session.prompt.phrase, _hello);
      session.check('Hola, hola!');
      expect(session.progress, .5);
      session.advance();
      for (var i = 0; i < 5; i++) {
        expect(session.prompt.retry, isTrue);
        expect(session.prompt.phrase, _coffee);
        session.check('wrong');
        session.advance();
        expect(session.progress, .5);
      }
      session.check(_coffee.english);
      session.advance();
      expect(session.finished, isTrue);
      expect(session.progress, 1);
      expect(session.accuracy, 50);
      expect(session.correct, {_hello.id, _coffee.id});
      expect(session.missed, {_coffee.id});
    },
  );

  test('audio opt-out replaces this and future audio tasks without credit', () {
    for (final mode in [LessonMode.listening, LessonMode.speaking]) {
      final session = LessonSession(_items, mode: mode);
      expect(
        session.prompt.kind,
        mode == LessonMode.listening ? Exercise.listen : Exercise.speak,
      );
      session.replaceAudio();
      expect(session.progress, 0);
      expect(session.prompt.kind, Exercise.bank);
      session.check('por favor un cafe');
      expect(session.answer!.correct, isTrue);
      session.advance();
      expect(session.prompt.kind, Exercise.bank);
    }
  });

  test('legendary stays typed when dictation is unavailable', () {
    final session = LessonSession(_items, mode: LessonMode.legendary);
    expect(session.prompt.kind, Exercise.write);
    session.check(_coffee.target);
    session.advance();
    expect(session.prompt.kind, Exercise.dictate);
    session.replaceAudio();
    expect(session.prompt.kind, Exercise.write);
    expect(session.progress, closeTo(1 / 3, .001));
  });
}
