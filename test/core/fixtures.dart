import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:senda/core/model.dart';

Map<String, dynamic> courseJson({int units = 9}) => {
  'code': 'es',
  'name': 'Spanish',
  'locale': 'es-ES',
  'units': [
    for (var unit = 0; unit < units; unit++)
      {
        'title': 'Unit $unit',
        'guide': 'A useful guide.',
        'lessons': [
          for (var lesson = 0; lesson < 2; lesson++)
            {
              'title': 'Lesson $lesson',
              'items': [
                {
                  'target': 'Café',
                  'english': 'Coffee',
                  'tip': 'Keep the accent.',
                  'alternatives': ['Un café'],
                },
                {'target': 'Té', 'english': 'Tea', 'tip': 'Use a short vowel.'},
              ],
            },
        ],
      },
  ],
};

class CourseBundle extends CachingAssetBundle {
  CourseBundle({this.units = 9});
  final int units;

  @override
  Future<ByteData> load(String key) async {
    if (key != 'assets/course/es.json') {
      throw StateError('Unexpected asset $key');
    }
    return ByteData.sublistView(
      utf8.encode(jsonEncode(courseJson(units: units))),
    );
  }
}

LearningState fresh(DateTime Function() now) =>
    LearningState.inMemory(courses: [Course.fromJson(courseJson())], now: now);

Future<void> finish(LearningState state, {int xp = 10}) {
  final lesson = state.currentLesson;
  return state.complete(
    lesson,
    correct: lesson.items.map((item) => item.id).toSet(),
    missed: {},
    xp: xp,
  );
}

Future<void> earnChests(LearningState state) async {
  for (final unit in state.course.units) {
    for (final _ in unit.lessons) {
      await finish(state);
    }
    await state.claimChest(unit.id);
  }
}
