import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/lesson/answer.dart';
import 'package:senda/placement/placement_session.dart';

import 'course_fixture.dart';

Iterable<Phrase> phrases(CourseUnit unit) =>
    unit.lessons.expand((lesson) => lesson.items);

void respond(PlacementSession session, bool correct) {
  final question = session.question;
  final choice = correct
      ? question.expected
      : question.options.firstWhere((s) => s != question.expected);
  session.check(choice);
  expect(session.answer, correct);
  expect(session.recommendedUnit, isNull, reason: 'Still showing feedback');
  session.advance();
}

void main() {
  for (final length in [12, 24, 36]) {
    final course = spanishCourse(length);

    group('$length Spanish units', () {
      test('locates every boundary between familiar and unfamiliar units', () {
        for (var known = 0; known < length; known++) {
          final session = PlacementSession(course, random: Random(known));
          final asked = <String>{};
          while (!session.finished) {
            expect(session.available, isTrue);
            final question = session.question;
            expect(asked.add(question.phrase.id), isTrue);
            expect(
              phrases(course.units[question.unitIndex]),
              contains(question.phrase),
            );
            expect(question.options.map(answerKey).toSet(), hasLength(4));
            expect(question.options, contains(question.expected));
            expect(session.answered, lessThan(10));
            respond(session, question.unitIndex < known);
          }
          expect(
            session.recommendedUnit,
            known,
            reason: 'The first $known units are familiar.',
          );
        }
      });

      test(
        'every answer pattern stays in range and requires repeated evidence to skip',
        () {
          for (var pattern = 0; pattern < 1 << 10; pattern++) {
            final session = PlacementSession(course, random: Random(pattern));
            final recognized = <int>[];
            while (!session.finished) {
              expect(session.available, isTrue);
              expect(session.answered, lessThan(10));
              final hit = pattern & (1 << session.answered) != 0;
              if (hit) recognized.add(session.question.unitIndex);
              session.check(hit ? session.question.expected : null);
              session.advance();
            }
            final start = session.recommendedUnit!;
            expect(start, inInclusiveRange(0, length - 1));
            if (start > 0) {
              expect(recognized.length, greaterThanOrEqualTo(4));
              expect(
                recognized.where((i) => i >= start - 1).length,
                greaterThanOrEqualTo(2),
              );
            }
          }
        },
      );

      test('an early slip does not rule out advanced material', () {
        final session = PlacementSession(course, random: Random(15));
        respond(session, false);
        while (!session.finished) {
          respond(session, true);
        }
        expect(session.recommendedUnit, greaterThanOrEqualTo(length * .7));
      });

      test('each jump checks prior units, with at least two questions '
          'from the preceding unit and a strict four-out-of-five pass', () {
        for (var target = 1; target < length; target++) {
          for (final score in [0, 3, 4, 5]) {
            final session = PlacementSession(
              course,
              targetUnit: target,
              random: Random(target),
            );
            final tested = <int>[];
            final asked = <String>{};
            while (!session.finished) {
              final question = session.question;
              expect(tested.length, lessThan(5));
              tested.add(question.unitIndex);
              expect(question.unitIndex, lessThan(target));
              expect(asked.add(question.phrase.id), isTrue);
              final earlier = course.units.take(target).expand(phrases);
              final labels = earlier.map(
                (p) => question.chooseSpanish ? p.target : p.english,
              );
              expect(labels, containsAll(question.options));
              respond(session, tested.length <= score);
            }
            expect(tested, hasLength(5));
            expect(
              tested.where((u) => u == target - 1).length,
              greaterThanOrEqualTo(2),
            );
            expect(session.correct, score);
            expect(session.recommendedUnit, score >= 4 ? target : isNull);
          }
        }
      });
    });
  }

  final course = spanishCourse(12);

  test('a short jump checks fresh phrases, even within a single unit', () {
    for (var seed = 0; seed < 12; seed++) {
      final session = PlacementSession(
        course,
        targetUnit: 1,
        random: Random(seed),
      );
      final shown = <String>{};
      while (!session.finished) {
        final question = session.question;
        expect(shown, isNot(contains(question.phrase.english)));
        expect(shown, isNot(contains(question.phrase.target)));
        shown.addAll(question.options);
        respond(session, true);
      }
    }
  });

  test('ambiguous translations cannot manufacture a passing checkpoint', () {
    final first = course.units.first;
    final items = [
      ...first.lessons.first.items.take(3),
      const Phrase(
        id: 'es/0/0/3',
        target: 'Por favor, un café.',
        english: 'One coffee, please.',
        tip: 'Another valid word order.',
      ),
    ];
    final sparse = Course(
      code: course.code,
      name: course.name,
      locale: course.locale,
      units: [
        CourseUnit(
          id: first.id,
          title: first.title,
          guide: first.guide,
          lessons: [Lesson(id: 'es/0/0', title: 'Coffee', items: items)],
        ),
        course.units[1],
      ],
    );
    final session = PlacementSession(sparse, targetUnit: 1, random: Random(8));
    expect(session.available, isFalse);
    expect(session.recommendedUnit, isNull);
  });

  test('questions adapt, while a fixed seed reproduces choices and order', () {
    final higher = PlacementSession(course, random: Random(14));
    final lower = PlacementSession(course, random: Random(14));
    expect(higher.question.prompt, lower.question.prompt);
    expect(higher.question.options, lower.question.options);
    respond(higher, true);
    respond(lower, false);
    expect(higher.question.unitIndex, greaterThan(lower.question.unitIndex));
    expect(higher.question.chooseSpanish, isTrue);
  });

  test('skip shows a correction, cannot be rescored and ends early '
      'when all three introductory phrases are unfamiliar', () {
    final session = PlacementSession(course, random: Random(82));
    for (var i = 0; i < 3; i++) {
      session.advance();
      expect(session.answered, i);
      expect(session.question.unitIndex, 0);
      final phrase = session.question.phrase;
      session.check(null);
      session.check(session.question.expected);
      expect(session.answer, isFalse);
      expect(session.question.phrase, same(phrase));
      expect(session.answered, i + 1);
      session.advance();
    }
    expect(session.finished, isTrue);
    expect(session.correct, 0);
    expect(session.recommendedUnit, 0);
  });

  test(
    'a first-unit request requires no skip and invalid targets fail closed',
    () {
      for (final target in [-1, 12, 42]) {
        final session = PlacementSession(course, targetUnit: target);
        expect(session.available, isFalse);
        expect(session.recommendedUnit, isNull);
      }
      final first = PlacementSession(course, targetUnit: 0);
      expect(first.finished, isTrue);
      expect(first.recommendedUnit, 0);
      expect(first.answered, 0);
      expect(PlacementSession(spanishCourse(1)).recommendedUnit, 0);
    },
  );
}
