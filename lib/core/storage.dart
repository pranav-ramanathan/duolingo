part of 'model.dart';

Future<Course> _loadCourse(AssetBundle bundle) async {
  final source = await Perf.read(
    PerfOp.courseRead,
    () => readTextAsset(bundle, 'assets/course/es.json'),
  );
  return Perf.sync(PerfOp.courseParse, () {
    final course = Course.fromJson(_object(jsonDecode(source)));
    if (course.code != 'es') throw const FormatException('Expected Spanish.');
    return course;
  });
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

class _Learners {
  _Learners(this.preferences);

  final SharedPreferences? preferences;
  // A null entry reserves an unreadable profile so adding a learner cannot
  // overwrite either copy. The original learner always owns slot zero.
  final saved = <int, ({String name, String data})?>{0: null};
  late LearningState active;
}

// Keep the original learner's two slots in place. A learner's latest valid
// revision includes its activation number, so selection takes just one write.
String _slot(int id, int revision) {
  final suffix = id == 0 ? '' : '.learner.$id';
  return 'senda.progress.v1$suffix.${revision % 2}';
}

// SharedPreferences updates its shared cache before the platform replies.
// A second load in this isolate must not publish a pending or rejected switch.
final _unconfirmed = Expando<Map<String, ({Object? before, String attempt})>>();

Object? _readSlot(SharedPreferences prefs, String slot) {
  final cached = prefs.get(slot);
  final write = _unconfirmed[prefs]?[slot];
  return write != null && cached == write.attempt ? write.before : cached;
}

Future<SharedPreferences?> _readPreferences(
  Future<SharedPreferences> Function() openPreferences,
  bool reload,
) async {
  try {
    final prefs = await Perf.read(PerfOp.storageOpen, openPreferences);
    if (reload) await prefs.reload();
    return prefs;
  } on Exception {
    return null;
  }
}

Future<LearningState> _loadProfile(
  Future<Course> courseLoad,
  DateTime Function() now,
  Future<SharedPreferences> Function() openPreferences, {
  bool reload = true,
}) async {
  final trace = Perf.start(PerfOp.storageRead);
  late final Course course;
  late final SharedPreferences? loadedPreferences;
  try {
    await Future.wait<void>([
      courseLoad.then((value) {
        course = value;
      }),
      _readPreferences(openPreferences, reload).then((value) {
        loadedPreferences = value;
      }),
    ]);
  } catch (_) {
    trace?.finish(success: false);
    rethrow;
  }
  final prefs = loadedPreferences;
  if (prefs == null) {
    trace?.finish(success: false);
    // Keep the session playable. Do not overwrite a profile we could not read.
    return LearningState.inMemory(courses: [course], now: now)
      .._saveFailed = true;
  }

  final state = Perf.sync(
    PerfOp.storageRestore,
    () => _latestProfile(course, now, prefs),
  );
  trace?.finish();
  await state.refreshDay();
  return state;
}

LearningState _latestProfile(
  Course course,
  DateTime Function() now,
  SharedPreferences prefs,
) {
  final learners = _Learners(prefs);
  LearningState? active;
  for (var id = 0; id < LearningState.maxLearners; id++) {
    LearningState? latest;
    for (final slot in [0, 1]) {
      final raw = _readSlot(prefs, _slot(id, slot));
      if (raw != null) learners.saved.putIfAbsent(id, () => null);
      if (raw is! String) continue;
      try {
        final json = _object(jsonDecode(raw));
        final revision = _count(json['revision']);
        if (revision <= (latest?._revision ?? 0) || revision % 2 != slot) {
          continue;
        }
        final state = LearningState._(course, now, learners, id);
        _restore(state, json);
        latest = state;
        learners.saved[id] = (name: state.name, data: raw);
      } on FormatException {
        continue;
      } on TypeError {
        // A valid JSON object may still have fields of the wrong type.
        continue;
      }
    }
    if (latest != null &&
        (active == null || latest._activation > active._activation)) {
      active = latest;
    }
  }
  return learners.active = active ?? LearningState._(course, now, learners, 0);
}

void _restore(LearningState state, Map<String, dynamic> json) {
  state._revision = _count(json['revision']);
  if (state.learnerId != 0 ||
      json.containsKey('learner') ||
      json.containsKey('activation')) {
    if (_count(json['learner']) != state.learnerId) {
      throw const FormatException('Wrong learner.');
    }
    state._activation = _count(json['activation']);
  }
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

Future<void> _persist(LearningState state, [PerfTrace? save]) async {
  final revision = state._revision + 1;
  final name = state.name;
  final trace = Perf.start(PerfOp.storageWrite);
  final data = Perf.sync(
    PerfOp.storageEncode,
    () => jsonEncode({
      'revision': revision,
      'learner': state.learnerId,
      'activation': state._activation,
      'name': name,
      'goal': state.goal,
      'gems': state.gems,
      'sound': state.sound,
      'dark': state.dark,
      'onboarded': state.onboarded,
      'freezes': state._freezePurchases,
      'repairedDays': state._repairs.values.toList(),
      'days': state._days.map((key, day) => MapEntry('$key', day)),
      'courses': {state.course.code: state._progress},
    }),
  );
  final prefs = state._learners.preferences;
  final slot = _slot(state.learnerId, revision);
  var saved = prefs == null;
  if (prefs != null) {
    final writes = _unconfirmed[prefs] ??= {};
    writes[slot] = (before: _readSlot(prefs, slot), attempt: data);
    try {
      saved = await prefs.setString(slot, data);
    } on Exception {
      // The next write or resume will retry with the complete current profile.
    }
    if (saved) writes.remove(slot);
  }
  trace?.finish(success: saved);
  if (saved) {
    state._revision = revision;
    state._learners.saved[state.learnerId] = (name: name, data: data);
  }
  state._setSaveFailed(!saved);
  save?.finish(success: saved);
}
