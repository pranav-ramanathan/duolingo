part of 'model.dart';

Future<Course> _loadCourse(AssetBundle bundle) async {
  final source = await bundle.loadString('assets/course/es.json');
  final course = Course.fromJson(_object(jsonDecode(source)));
  if (course.code != 'es') throw const FormatException('Expected Spanish.');
  return course;
}

Map<String, dynamic> _object(Object? value) {
  if (value is Map<String, dynamic>) return value;
  throw const FormatException('Expected an object.');
}

Iterable<String> _strings(Object? value) {
  if (value is List) return value.cast<String>();
  throw const FormatException('Expected a list.');
}

int _count(Object? value) {
  if (value is int && value >= 0) return value;
  throw const FormatException('Expected a nonnegative count.');
}

// Alternate slots so an interrupted or malformed write leaves one complete
// profile. Each revision includes both the awarded gems and the claim markers.
String _slot(int revision) => 'senda.progress.v1.${revision % 2}';

Future<LearningState> _loadProfile(
  Course course,
  DateTime Function() now,
  Future<SharedPreferences> Function() openPreferences,
) async {
  final SharedPreferences prefs;
  try {
    prefs = await openPreferences();
  } on Exception {
    // Keep the session playable. Do not overwrite a profile we could not read.
    return LearningState.inMemory(courses: [course], now: now)
      .._saveFailed = true;
  }

  LearningState? latest;
  for (final slot in [0, 1]) {
    final raw = prefs.get(_slot(slot));
    if (raw is! String) continue;
    try {
      final json = _object(jsonDecode(raw));
      final revision = _count(json['revision']);
      if (revision <= (latest?._revision ?? 0) || revision % 2 != slot) {
        continue;
      }
      final state = LearningState._(course, now, prefs);
      _restore(state, json);
      latest = state.._revision = revision;
    } on FormatException {
      continue;
    } on TypeError {
      // A valid JSON object may still have fields of the wrong type.
      continue;
    }
  }
  final state = latest ?? LearningState._(course, now, prefs);
  await state.refreshDay();
  return state;
}

void _restore(LearningState state, Map<String, dynamic> json) {
  state._name = _text(json, 'name');
  state._goal = _count(json['goal']);
  if (state._goal == 0) throw const FormatException('Invalid goal.');
  state._gems = _count(json['gems']);
  state._sound = json['sound'] as bool;
  state._dark = json['dark'] as bool;
  state._onboarded = json['onboarded'] as bool;
  state._freezePurchases.addAll((json['freezes'] as List).cast<int>());
  if (state._freezePurchases.length > LearningState.maxFreezes) {
    throw const FormatException('Excess freezes.');
  }
  for (final entry in _object(json['days']).entries) {
    state._days[int.parse(entry.key)] = _Day.restore(_object(entry.value));
  }
  if (json.containsKey('repairedDays')) {
    for (final day in (json['repairedDays'] as List).cast<int>()) {
      // Both the missed date and the claim date must fit DateTime's range.
      if (day < -100000000 || day >= 100000000) {
        throw const FormatException('Invalid repair date.');
      }
      final month = _monthOf(day + 1);
      if (state._days[day]?.frozen == true ||
          state._repairs.containsKey(month)) {
        throw const FormatException('Invalid streak repair.');
      }
      state._repairs[month] = day;
    }
  }
  // Progress and rewards belong to one revision. Missing progress invalidates
  // the entire slot, otherwise previously paid chests could be claimed again.
  final courses = _object(json['courses']);
  state._progress.restore(_object(courses['es']));
}

Future<void> _persist(LearningState state, SharedPreferences prefs) async {
  final revision = state._revision + 1;
  final data = jsonEncode({
    'revision': revision,
    'name': state.name,
    'goal': state.goal,
    'gems': state.gems,
    'sound': state.sound,
    'dark': state.dark,
    'onboarded': state.onboarded,
    'freezes': state._freezePurchases,
    'repairedDays': state._repairs.values.toList(),
    'days': state._days.map((key, day) => MapEntry('$key', day)),
    'courses': {state.course.code: state._progress},
  });
  var saved = false;
  try {
    saved = await prefs.setString(_slot(revision), data);
  } on Exception {
    // The next write or resume will retry with the complete current profile.
  }
  if (saved) state._revision = revision;
  state._setSaveFailed(!saved);
}
