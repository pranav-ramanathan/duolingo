part of 'model.dart';

class _CourseProgress {
  _CourseProgress(this.course)
    : lessons = course.lessons,
      phrases = {
        for (final unit in course.units)
          for (final lesson in unit.lessons)
            for (final item in lesson.items) item.id: item,
      };

  final Course course;
  final List<Lesson> lessons;
  final Map<String, Phrase> phrases;
  late final unitByLesson = {
    for (final (index, unit) in course.units.indexed)
      for (final lesson in unit.lessons) lesson.id: index,
  };
  int startingUnit = 0;
  String? _unknownStartingUnit;
  final completed = <String>{};
  final legendary = <String>{};
  final chests = <String>{};
  final roleplays = <String>{};
  final roleplayRecaps = <String, RoleplayRecap>{};
  final cards = <String, _Card>{};
  // Preserve well-formed IDs from a newer/larger course bundle across saves.
  final _extraCompleted = <String>{};
  final _extraLegendary = <String>{};
  final _extraChests = <String>{};
  final _extraCards = <String, _Card>{};

  static final _unitId = RegExp(r'^[a-z]+/\d+$');
  static final _lessonId = RegExp(r'^[a-z]+/\d+/\d+$');
  static final _phraseId = RegExp(r'^[a-z]+/\d+/\d+/\d+$');

  // Earlier lessons stay playable without counting as completed.
  Lesson get current => course.units
      .skip(startingUnit)
      .expand((unit) => unit.lessons)
      .firstWhere(
        (lesson) => !completed.contains(lesson.id),
        orElse: () => lessons.last,
      );

  bool rememberRoleplay(String id, RoleplayRecap? recap) {
    if (recap == null ||
        !recap._valid ||
        !roleplays.contains(id) ||
        id.startsWith('library/')) {
      return false;
    }
    roleplayRecaps.remove(id);
    roleplayRecaps[id] = recap;
    if (roleplayRecaps.length > 36) {
      roleplayRecaps.remove(roleplayRecaps.keys.first);
    }
    return true;
  }

  List<Phrase> review(int? dueBy) {
    final ids = cards.keys
        .where(
          (id) => dueBy == null || cards[id]!.missed || cards[id]!.due <= dueBy,
        )
        .toList();
    ids.sort((left, right) {
      final a = cards[left]!;
      final b = cards[right]!;
      if (a.missed != b.missed) return a.missed ? -1 : 1;
      final byDate = a.due.compareTo(b.due);
      return byDate != 0 ? byDate : left.compareTo(right);
    });
    return List.unmodifiable(ids.map((id) => phrases[id]!));
  }

  Map<String, Object> toJson() => {
    if (startingUnit > 0)
      'startingUnit': course.units[startingUnit].id
    else if (_unknownStartingUnit != null)
      'startingUnit': _unknownStartingUnit!,
    'completed': [...completed, ..._extraCompleted],
    'legendary': [...legendary, ..._extraLegendary],
    'chests': [...chests, ..._extraChests],
    'roleplays': roleplays.toList(),
    if (roleplayRecaps.isNotEmpty) 'roleplayRecaps': roleplayRecaps,
    'cards': {...cards, ..._extraCards},
  };

  void restore(Map<String, dynamic> json) {
    final lessonIds = lessons.map((lesson) => lesson.id).toSet();
    final unitIds = course.units.map((unit) => unit.id).toSet();
    final rawStart = json['startingUnit'];
    if (rawStart != null) {
      if (rawStart is! String || !_unitId.hasMatch(rawStart)) {
        throw const FormatException('Invalid starting unit.');
      }
      final start = course.units.indexWhere((u) => u.id == rawStart);
      if (start >= 0) {
        startingUnit = start;
      } else {
        _unknownStartingUnit = rawStart;
      }
    }
    for (final id in _strings(json['completed'])) {
      if (!_lessonId.hasMatch(id)) {
        throw const FormatException('Invalid completed lesson ID.');
      }
      if (lessonIds.contains(id)) {
        completed.add(id);
      } else {
        _extraCompleted.add(id);
      }
    }
    for (final id in _strings(json['legendary'])) {
      if (!_lessonId.hasMatch(id)) {
        throw const FormatException('Invalid legendary lesson ID.');
      }
      if (completed.contains(id)) {
        legendary.add(id);
      } else if (_extraCompleted.contains(id)) {
        _extraLegendary.add(id);
      }
    }
    for (final id in _strings(json['chests'])) {
      if (!_unitId.hasMatch(id)) {
        throw const FormatException('Invalid chest ID.');
      }
      if (unitIds.contains(id)) {
        chests.add(id);
      } else {
        _extraChests.add(id);
      }
    }
    for (final id in _strings(json['roleplays'])) {
      if (id.trim().isEmpty) {
        throw const FormatException('Invalid roleplay ID.');
      }
      roleplays.add(id);
    }
    final recaps = json['roleplayRecaps'];
    if (recaps is Map<String, dynamic>) {
      for (final entry in recaps.entries) {
        rememberRoleplay(entry.key, RoleplayRecap._restore(entry.value));
      }
    }
    for (final entry in _object(json['cards']).entries) {
      if (!_phraseId.hasMatch(entry.key)) {
        throw const FormatException('Invalid card ID.');
      }
      final card = _Card.restore(_object(entry.value));
      if (phrases.containsKey(entry.key)) {
        cards[entry.key] = card;
      } else {
        _extraCards[entry.key] = card;
      }
    }
  }
}

class _Card {
  const _Card(this.level, this.due, this.learned);

  static const _intervals = [1, 3, 7, 14, 30, 60];

  final int level;
  final int due;
  final bool learned;

  bool get missed => level == 0;

  static _Card answer(_Card? previous, int day, {required bool missed}) {
    if (missed) return _Card(0, day, previous?.learned ?? false);
    // Extra practice before the due date cannot skip future review intervals.
    // Rebase impossible future dates produced before a backward clock jump.
    if (previous != null &&
        !previous.missed &&
        previous.due > day &&
        previous.due <= day + _intervals[previous.level - 1]) {
      return previous;
    }
    final level = min((previous?.level ?? 0) + 1, _intervals.length);
    return _Card(level, day + _intervals[level - 1], true);
  }

  Map<String, Object> toJson() => {
    'level': level,
    'due': due,
    'learned': learned,
  };

  factory _Card.restore(Map<String, dynamic> json) {
    final level = _count(json['level']);
    if (level > _intervals.length) throw const FormatException('Review level');
    return _Card(level, json['due'] as int, json['learned'] as bool);
  }
}

@immutable
class DailyQuest {
  const DailyQuest({
    required this.id,
    required this.title,
    required this.progress,
    required this.target,
    required this.reward,
    required this.claimed,
  });

  final String id;
  final String title;
  final int progress;
  final int target;
  final int reward;
  final bool claimed;

  bool get isComplete => progress >= target;
}

// Number civil dates in UTC to avoid 23- and 25-hour local days.
int _dayNumber(DateTime time) {
  final local = time.toLocal();
  return DateTime.utc(
        local.year,
        local.month,
        local.day,
      ).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
}

DateTime _civilDate(int day) => DateTime.fromMillisecondsSinceEpoch(
  day * Duration.millisecondsPerDay,
  isUtc: true,
);

(int, int) _monthOf(int day) {
  final date = _civilDate(day);
  return (date.year, date.month);
}

class _Day {
  _Day({this.frozen = false});

  final bool frozen;
  int xp = 0;
  int lessons = 0;
  int perfect = 0;
  final claims = <String>{};

  Map<String, Object> toJson() => {
    'frozen': frozen,
    'xp': xp,
    'lessons': lessons,
    'perfect': perfect,
    'claims': claims.toList(),
  };

  static const _validClaims = {'goal', 'xp', 'lessons', 'perfect'};

  factory _Day.restore(Map<String, dynamic> json) {
    final day = _Day(frozen: json['frozen'] as bool)
      ..xp = _count(json['xp'])
      ..lessons = _count(json['lessons'])
      ..perfect = _count(json['perfect']);
    for (final claim in _strings(json['claims'])) {
      if (!_validClaims.contains(claim)) {
        throw const FormatException('Invalid claim.');
      }
      day.claims.add(claim);
    }
    if (day.perfect > day.lessons ||
        (day.frozen &&
            (day.xp > 0 || day.lessons > 0 || day.claims.isNotEmpty))) {
      throw const FormatException('Invalid daily progress.');
    }
    return day;
  }
}
