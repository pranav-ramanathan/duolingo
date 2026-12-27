import 'dart:convert';
import 'dart:io';

import 'package:senda/core/model.dart';

final _spanish =
    jsonDecode(File('assets/course/es.json').readAsStringSync())
        as Map<String, dynamic>;

/// Use real units whenever available. To exercise longer paths with a
/// shorter bundle, split its units at lesson boundaries, preserving order
/// and using each course phrase exactly once.
Course spanishCourse(int length) {
  final bundled = (_spanish['units'] as List).cast<Map<String, dynamic>>();
  final units = <Map<String, dynamic>>[];
  for (final (i, unit) in bundled.indexed) {
    final parts =
        length ~/ bundled.length + (i < length % bundled.length ? 1 : 0);
    final lessons = unit['lessons'] as List;
    int boundary(int part) => (part * lessons.length / parts).ceil();
    for (var j = 0; j < parts; j++) {
      units.add({
        ...unit,
        'lessons': lessons.sublist(boundary(j), boundary(j + 1)),
      });
    }
  }
  return Course.fromJson({..._spanish, 'units': units});
}
