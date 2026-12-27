import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/lesson/new_words.dart';

void main() {
  test('the bundled course introduces café, please and later vocabulary', () {
    final course = Course.fromJson(
      jsonDecode(File('assets/course/es.json').readAsStringSync()),
    );
    final introductions = newWordsByItem(course);
    final first = course.lessons.first.items.first;
    final second = course.lessons[1].items.first;

    expect(introductions[first.id], {
      3: (english: 'coffee', contextual: false),
      9: (english: 'please', contextual: false),
      13: (english: 'please', contextual: false),
    });
    expect(introductions[second.id], {
      4: (english: 'toast', contextual: false),
    });
  });

  test('first occurrence follows item, lesson and unit order', () {
    const first = Phrase(
      id: 'first',
      target: '¡Café, café, por favor!',
      english: 'Coffee, coffee, please!',
      tip: 'Repeat the order.',
      wordHints: {'café': 'coffee', 'por favor': 'please'},
      alternatives: ['¡Té, por favor!'],
    );
    const second = Phrase(
      id: 'second',
      target: '¿CAFÉ?',
      english: 'Coffee?',
      tip: 'Ask a question.',
    );
    const third = Phrase(
      id: 'third',
      target: 'Cafe\u0301, por favor.',
      english: 'Coffee, please.',
      tip: 'Order politely.',
    );
    const fourth = Phrase(
      id: 'fourth',
      target: 'Té y café.',
      english: 'Tea and coffee.',
      tip: 'Join the two drinks.',
    );
    const fifth = Phrase(
      id: 'fifth',
      target: '¡Caña!',
      english: 'A small beer!',
      tip: 'Order a small beer.',
    );
    const sixth = Phrase(
      id: 'sixth',
      target: 'Cana.',
      english: 'A gray hair.',
      tip: 'Keep the n.',
    );
    const course = Course(
      code: 'es',
      name: 'Spanish',
      locale: 'es-ES',
      units: [
        CourseUnit(
          id: 'one',
          title: 'One',
          guide: 'Ordering drinks',
          lessons: [
            Lesson(id: 'a', title: 'Coffee', items: [first, second]),
            Lesson(id: 'b', title: 'Coffee again', items: [third]),
          ],
        ),
        CourseUnit(
          id: 'two',
          title: 'Two',
          guide: 'More vocabulary',
          lessons: [
            Lesson(id: 'c', title: 'More words', items: [fourth, fifth, sixth]),
          ],
        ),
      ],
    );

    final introductions = newWordsByItem(course);
    expect(introductions[first.id]!.keys, [1, 7, 13, 17]);
    expect(introductions[second.id], isNull);
    expect(introductions[third.id], isNull);
    expect(introductions[fourth.id], {
      0: (english: 'Tea and coffee', contextual: true),
    });
    expect(introductions[fifth.id], {
      1: (english: 'A small beer', contextual: false),
    });
    expect(introductions[sixth.id], {
      0: (english: 'A gray hair', contextual: false),
    });
  });
}
