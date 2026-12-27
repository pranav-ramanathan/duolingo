part of 'model.dart';

@immutable
class Course {
  static const unitsPerSection = 12;

  const Course({
    required this.code,
    required this.name,
    required this.locale,
    required this.units,
  });

  final String code;
  final String name;
  final String locale;
  final List<CourseUnit> units;

  List<Lesson> get lessons =>
      List.unmodifiable(units.expand((unit) => unit.lessons));

  factory Course.fromJson(Map<String, dynamic> json) {
    final code = _text(json, 'code');
    return Course(
      code: code,
      name: _text(json, 'name'),
      locale: _text(json, 'locale'),
      units: _children(json, 'units', code, (unit, unitId) {
        return CourseUnit(
          id: unitId,
          title: _text(unit, 'title'),
          guide: _text(unit, 'guide'),
          lessons: _children(unit, 'lessons', unitId, (lesson, lessonId) {
            return Lesson(
              id: lessonId,
              title: _text(lesson, 'title'),
              items: _children(lesson, 'items', lessonId, _phrase),
            );
          }),
        );
      }),
    );
  }
}

@immutable
class CourseUnit {
  const CourseUnit({
    required this.id,
    required this.title,
    required this.guide,
    required this.lessons,
  });

  final String id;
  final String title;
  final String guide;
  final List<Lesson> lessons;
}

@immutable
class Lesson {
  const Lesson({required this.id, required this.title, required this.items});

  final String id;
  final String title;
  final List<Phrase> items;
}

@immutable
class Phrase {
  const Phrase({
    required this.id,
    required this.target,
    required this.english,
    required this.tip,
    this.alternatives = const [],
    this.wordHints = const {},
  });

  final String id;
  final String target;
  final String english;
  final String tip;
  final List<String> alternatives;
  final Map<String, String> wordHints;
}

String _text(Map<String, dynamic> data, String key) {
  final value = data[key];
  if (value is String && value.trim().isNotEmpty) return value.trim();
  throw FormatException('Expected a nonempty string for $key.');
}

List<T> _children<T>(
  Map<String, dynamic> data,
  String key,
  String parent,
  T Function(Map<String, dynamic>, String) parse,
) {
  final rows = data[key];
  if (rows is! List || rows.isEmpty) {
    throw FormatException('Expected a nonempty $key list in $parent.');
  }
  return List.unmodifiable([
    for (final (index, row) in rows.indexed)
      if (row is Map<String, dynamic>)
        parse(row, '$parent/$index')
      else
        throw FormatException('Invalid $key entry in $parent/$index.'),
  ]);
}

Phrase _phrase(Map<String, dynamic> data, String id) {
  final alternatives = data['alternatives'] ?? const <String>[];
  if (alternatives is! List ||
      alternatives.any((item) => item is! String || item.trim().isEmpty)) {
    throw FormatException('Invalid alternatives for $id.');
  }
  final hints = data['wordHints'] ?? const <String, String>{};
  if (hints is! Map<String, dynamic> ||
      hints.entries.any(
        (entry) =>
            entry.key.trim().isEmpty ||
            entry.value is! String ||
            (entry.value as String).trim().isEmpty,
      )) {
    throw FormatException('Invalid word hints for $id.');
  }
  return Phrase(
    id: id,
    target: _text(data, 'target'),
    english: _text(data, 'english'),
    tip: _text(data, 'tip'),
    alternatives: List.unmodifiable(
      alternatives.cast<String>().map((s) => s.trim()),
    ),
    wordHints: Map.unmodifiable({
      for (final entry in hints.entries)
        entry.key.trim(): (entry.value as String).trim(),
    }),
  );
}
