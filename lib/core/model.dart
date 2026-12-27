import 'dart:collection';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:senda/core/text_asset.dart';
import 'package:senda/perf/perf.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'course.dart';
part 'progress.dart';
part 'roleplay_recap.dart';
part 'storage.dart';

typedef StreakRepair = ({DateTime missedDay, int restoredStreak});

class LearningState extends ChangeNotifier {
  LearningState._(Course course, this._now, this._learners, this.learnerId)
    : courses = List.unmodifiable([course]),
      _progress = _CourseProgress(course),
      _lastSeen = _dayNumber(_now()) {
    if (_progress.lessons.isEmpty) {
      throw ArgumentError('Provide a course with at least one lesson.');
    }
  }

  factory LearningState.inMemory({
    required List<Course> courses,
    DateTime Function()? now,
  }) {
    final learners = _Learners(null);
    return learners.active = LearningState._(
      courses.single,
      now ?? DateTime.now,
      learners,
      0,
    );
  }

  static Future<LearningState> load({
    AssetBundle? bundle,
    DateTime Function()? now,
    Future<SharedPreferences> Function()? openPreferences,
  }) async {
    final spanish = Perf.read(
      PerfOp.courseLoad,
      () => _loadCourse(bundle ?? rootBundle),
    );
    return _loadProfile(
      spanish,
      now ?? DateTime.now,
      openPreferences ?? SharedPreferences.getInstance,
      reload: openPreferences == null,
    );
  }

  static const int freezeCost = 50;
  static const int maxFreezes = 2;
  static const int chestReward = 20;
  static const int goalReward = 10;
  static const int maxLearners = 6;

  final List<Course> courses;
  final _CourseProgress _progress;
  final DateTime Function() _now;
  final _days = SplayTreeMap<int, _Day>();
  final _freezePurchases = <int>[];
  // Claim month -> missed day. Real study after a clock change counts, but
  // never refunds a freeze or makes a spent repair available again.
  final _repairs = <(int, int), int>{};
  int _lastSeen;

  final _Learners _learners;
  final int learnerId;
  Future<void>? _writes;
  int _revision = 0;
  int _activation = 0;
  bool _switching = false;
  bool _saveFailed = false;
  bool _replaceBackup = false;
  bool _disposed = false;

  String _name = 'Learner';
  int _goal = 20;
  int _gems = 0;
  bool _sound = true;
  bool _dark = false;
  bool _onboarded = false;

  String get name => _name;
  int get goal => _goal;
  int get gems => _gems;
  bool get sound => _sound;
  bool get dark => _dark;
  bool get onboarded => _onboarded;
  bool get saveFailed => _saveFailed;

  LearningState get activeLearner => _learners.active;
  Map<int, String?> get learners => Map.unmodifiable({
    for (final entry in _learners.saved.entries) entry.key: entry.value?.name,
    learnerId: name,
  });

  // A session belongs to one visit, even when we later return to the same ID.
  bool get _canEdit => !_disposed && !_switching && activeLearner == this;

  bool nameTaken(String name, {bool includeCurrent = true}) =>
      learners.entries.any(
        (entry) =>
            (includeCurrent || entry.key != learnerId) &&
            entry.value?.toLowerCase() == name.trim().toLowerCase(),
      );

  Future<bool> addLearner(String name) async {
    if (!_canEdit || name.trim().isEmpty || nameTaken(name)) return false;
    for (var id = 1; id < maxLearners; id++) {
      if (!_learners.saved.containsKey(id)) return _activate(id, name.trim());
    }
    return false;
  }

  Future<bool> switchLearner(int id) async {
    if (!_canEdit) return false;
    if (id == learnerId) return true;
    if (_learners.saved[id] == null) return false;
    return _activate(id, null);
  }

  Future<bool> _activate(int id, String? newName) async {
    _switching = true;
    try {
      await _writes;
      if (_disposed || (_saveFailed && _learners.preferences == null)) {
        return false;
      }
      if (_saveFailed || _revision == 0 || _learners.preferences == null) {
        await _persist(this);
        if (_saveFailed || _disposed) return false;
      }

      final next = LearningState._(course, _now, _learners, id);
      if (newName == null) {
        _restore(next, _object(jsonDecode(_learners.saved[id]!.data)));
      } else {
        next._name = newName;
      }
      next._activation = _activation + 1;
      next._applyFreezes(next._today);
      await _persist(next);
      if (next.saveFailed) return false;
      _learners.active = next;
      if (!_disposed) notifyListeners();
      return true;
    } finally {
      _switching = false;
    }
  }

  Course get course => _progress.course;
  Lesson get currentLesson => _progress.current;
  int get currentUnit => _progress.unitByLesson[currentLesson.id]!;
  Set<String> get completed => Set.unmodifiable(_progress.completed);
  Set<String> get legendary => Set.unmodifiable(_progress.legendary);
  Set<String> get claimedChests => Set.unmodifiable(_progress.chests);
  Set<String> get completedRoleplays => Set.unmodifiable(_progress.roleplays);
  Map<String, RoleplayRecap> get roleplayRecaps =>
      Map.unmodifiable(_progress.roleplayRecaps);
  Set<String> get mistakes => Set.unmodifiable(
    _progress.cards.keys.where((id) => _progress.cards[id]!.missed),
  );
  List<Phrase> get learnedWords => List.unmodifiable(
    _progress.phrases.values.where(
      (item) => _progress.cards[item.id]?.learned == true,
    ),
  );
  List<Phrase> get reviewItems => _progress.review(null);
  List<Phrase> get dueItems => _progress.review(_today);

  int get _today => _dayNumber(_now());
  int get xp => _days.values.fold(0, (sum, day) => sum + day.xp);
  int xpOn(DateTime date) => _days[_dayNumber(date)]?.xp ?? 0;
  int get todayXp => _days[_today]?.xp ?? 0;
  bool get studiedToday => _days[_today]?.frozen == false;
  int get lessonsToday => _days[_today]?.lessons ?? 0;
  int get perfectToday => _days[_today]?.perfect ?? 0;
  double get goalProgress => min(1.0, todayXp / goal);
  bool get goalClaimed => _days[_today]?.claims.contains('goal') ?? false;

  bool isUnlocked(Lesson lesson) {
    final unit = _progress.unitByLesson[lesson.id];
    return unit != null &&
        (unit < _progress.startingUnit ||
            _progress.completed.contains(lesson.id) ||
            lesson.id == currentLesson.id);
  }

  Future<void> configure({
    String? name,
    int? goal,
    bool? sound,
    bool? dark,
    bool? onboarded,
    int? startingUnit,
  }) {
    if (!_canEdit) return Future.value();
    if (name != null &&
        name.trim().isNotEmpty &&
        !nameTaken(name, includeCurrent: false)) {
      _name = name.trim();
    }
    if (goal != null && goal > 0) _goal = goal;
    _sound = sound ?? _sound;
    _dark = dark ?? _dark;
    _onboarded = onboarded ?? _onboarded;
    if (startingUnit != null &&
        startingUnit > currentUnit &&
        startingUnit < course.units.length) {
      _progress.startingUnit = startingUnit;
    }
    return _commit();
  }

  Future<void> complete(
    Lesson? lesson, {
    required Set<String> correct,
    required Set<String> missed,
    required int xp,
    bool legendary = false,
  }) async {
    if (!_canEdit || (lesson != null && !isUnlocked(lesson))) return;
    final answered = correct.union(missed);
    if (lesson == null) {
      answered.retainWhere(_progress.phrases.containsKey);
    } else {
      final current = _progress.lessons.firstWhere((l) => l.id == lesson.id);
      answered.retainAll(current.items.map((item) => item.id));
    }
    if (answered.isEmpty) return;

    final today = _today;
    for (final id in answered) {
      _progress.cards[id] = _Card.answer(
        _progress.cards[id],
        today,
        missed: missed.contains(id),
      );
    }
    final day = _record(today, xp);
    if (lesson != null) {
      _progress.completed.add(lesson.id);
      if (legendary) _progress.legendary.add(lesson.id);
      day.lessons++;
      if (!answered.any(missed.contains)) day.perfect++;
    }
    await _commit();
  }

  Future<void> completeFreeTalk(int turns) async {
    if (!_canEdit || course.code != 'es' || turns < 1) return;
    _record(_today, min(10, turns * 2));
    await _commit();
  }

  Future<void> completeRoleplay(
    String id, {
    int xp = 10,
    RoleplayRecap? recap,
  }) async {
    final key = id.trim();
    if (!_canEdit || key.isEmpty) return;
    final first = _progress.roleplays.add(key);
    if (first) _record(_today, xp);
    final updated = _progress.rememberRoleplay(key, recap);
    if (!first && !updated) return;
    await _commit();
  }

  Future<void> clearRoleplayRecaps() async {
    if (!_canEdit || _progress.roleplayRecaps.isEmpty) return;
    _progress.roleplayRecaps.clear();
    await _commit(replaceBackup: true);
  }

  _Day _record(int today, int points) {
    _applyFreezes(today);
    if (_days[today]?.frozen == true) {
      // Travel can move the local date back to a day we already protected.
      // Replace the freeze with actual study and return its value only once.
      _days[today] = _Day();
      if (_freezePurchases.length < maxFreezes) {
        _freezePurchases
          ..add(today)
          ..sort();
      } else {
        _gems += freezeCost;
      }
    }
    final day = _days.putIfAbsent(today, _Day.new);
    day.xp += max(0, points);
    return day;
  }

  Future<bool> claimChest(String unitId) async {
    if (!_canEdit) return false;
    final unit = course.units.where((unit) => unit.id == unitId).firstOrNull;
    if (unit == null ||
        unit.lessons.isEmpty ||
        !unit.lessons.every(
          (lesson) => _progress.completed.contains(lesson.id),
        ) ||
        !_progress.chests.add(unitId)) {
      return false;
    }
    _gems += chestReward;
    await _commit();
    return true;
  }

  List<DailyQuest> _questsFor(_Day? day) {
    DailyQuest quest(String id, String title, int progress, int target) =>
        DailyQuest(
          id: id,
          title: title,
          progress: min(target, progress),
          target: target,
          reward: 5,
          claimed: day?.claims.contains(id) ?? false,
        );
    return [
      quest('xp', 'Earn 30 XP', day?.xp ?? 0, 30),
      quest('lessons', 'Finish 2 lessons', day?.lessons ?? 0, 2),
      quest(
        'perfect',
        'Finish a lesson without mistakes',
        day?.perfect ?? 0,
        1,
      ),
    ];
  }

  List<DailyQuest> get quests => _questsFor(_days[_today]);

  Future<bool> claimQuest(String id) async {
    if (!_canEdit) return false;
    final day = _days[_today];
    if (day == null) return false;
    final quest = _questsFor(day).where((q) => q.id == id).firstOrNull;
    if (quest == null || !quest.isComplete || !day.claims.add(id)) return false;
    _gems += quest.reward;
    await _commit();
    return true;
  }

  Future<bool> claimGoal() async {
    if (!_canEdit) return false;
    final day = _days[_today];
    if (day == null || day.xp < goal || !day.claims.add('goal')) return false;
    _gems += goalReward;
    await _commit();
    return true;
  }

  // A new freeze can protect only a day after it was bought. Buying one after
  // a break cannot retroactively repair a streak.
  List<int> _pendingFreezes(int today) {
    if (_freezePurchases.isEmpty || _days.containsKey(today)) return const [];
    final last = _days.lastKeyBefore(today);
    if (last == null) return const [];
    final pending = <int>[];
    var skipped = last + 1;
    for (final purchased in _freezePurchases) {
      while (_isRepaired(skipped)) {
        skipped++;
      }
      if (skipped >= today || purchased >= skipped) break;
      pending.add(skipped++);
    }
    return pending;
  }

  int get streakFreezes =>
      _freezePurchases.length - _pendingFreezes(_today).length;

  int get streak {
    final today = _today;
    return _streakThrough(
      _days.containsKey(today) ? today : today - 1,
      _pendingFreezes(today),
    );
  }

  int _streakThrough(int cursor, List<int> pending) {
    var count = 0;
    while (true) {
      final day = _days[cursor];
      if (day != null) {
        if (!day.frozen) count++;
      } else if (!_isRepaired(cursor) && !pending.contains(cursor)) {
        return count;
      }
      cursor--;
    }
  }

  // Only yesterday can be repaired, so the claim was on the following date.
  bool _isRepaired(int day) => _repairs[_monthOf(day + 1)] == day;

  bool get streakRepairUsedThisMonth => _repairs.containsKey(_monthOf(_today));
  StreakRepair? get streakRepair => _repairFor(_today);

  StreakRepair? _repairFor(int today) {
    final yesterday = today - 1;
    if (_days.containsKey(yesterday) || _repairs.containsKey(_monthOf(today))) {
      return null;
    }
    final pending = _pendingFreezes(today);
    if (pending.contains(yesterday)) return null;
    final previous = _streakThrough(yesterday - 1, pending);
    if (previous == 0) return null;
    final date = _civilDate(yesterday);
    return (
      missedDay: DateTime(date.year, date.month, date.day),
      restoredStreak: previous + (_days[today]?.frozen == false ? 1 : 0),
    );
  }

  Future<bool> repairStreak(StreakRepair offer) async {
    if (!_canEdit) return false;
    final today = _today;
    if (_repairFor(today) != offer) return false;
    _applyFreezes(today);
    _repairs[_monthOf(today)] = today - 1;
    await _commit();
    return true;
  }

  bool _applyFreezes(int today) {
    final pending = _pendingFreezes(today);
    for (final date in pending) {
      _days[date] = _Day(frozen: true);
      _freezePurchases.removeAt(0);
    }
    return pending.isNotEmpty;
  }

  Future<bool> buyFreeze() async {
    if (!_canEdit) return false;
    final today = _today;
    if (gems < freezeCost || streakFreezes >= maxFreezes) return false;
    _applyFreezes(today);
    _freezePurchases
      ..add(today)
      ..sort();
    _gems -= freezeCost;
    await _commit();
    return true;
  }

  Future<void> refreshDay() async {
    if (!_canEdit) return;
    if (_learners.preferences != null) {
      await _writes;
    }
    if (!_canEdit) return;
    final today = _today;
    final changed = today != _lastSeen;
    _lastSeen = today;
    if (_applyFreezes(today) ||
        (_saveFailed && _learners.preferences != null)) {
      await _commit();
    } else if (changed) {
      notifyListeners();
    }
  }

  Future<void> _commit({bool replaceBackup = false}) {
    if (_learners.preferences != null) {
      final trace = Perf.start(PerfOp.modelSave);
      Future<void> save() async {
        // Clearing history must also reach the recovery slot. A failed
        // first write leaves both writes pending for the next save.
        _replaceBackup |= replaceBackup;
        await _persist(this, trace);
        if (_replaceBackup && !saveFailed) {
          _replaceBackup = false;
          await _persist(this);
        }
      }

      _writes = _writes?.then((_) => save()) ?? save();
    }
    notifyListeners();
    return _writes ?? Future.value();
  }

  void _setSaveFailed(bool failed) {
    if (_saveFailed == failed) return;
    _saveFailed = failed;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
