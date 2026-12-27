import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DateTime now;
  late CourseBundle bundle;
  late SharedPreferences prefs;

  setUp(() async {
    now = DateTime(2026, 3, 8, 0, 30);
    bundle = CourseBundle();
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Future<LearningState> open() async {
    await prefs.reload();
    final state = await LearningState.load(bundle: bundle, now: () => now);
    addTearDown(state.dispose);
    return state;
  }

  test(
    'adding a learner preserves a pre-family save and isolates progress',
    () async {
      const legacy = '''
      {"revision":1,"name":"Ana","goal":30,"gems":10,"sound":false,"dark":true,
       "onboarded":true,"freezes":[20520],"days":{"20520":{"frozen":false,
       "xp":35,"lessons":1,"perfect":0,"claims":["goal"]}},"courses":{"es":{
       "completed":["es/0/0"],"legendary":["es/0/0"],"chests":[],
       "roleplays":["cafe"],"cards":{"es/0/0/0":{"level":0,"due":20520,"learned":false}}}}}
    ''';
      await prefs.setString('senda.progress.v1.1', legacy);
      final ana = await open();
      expect(ana.learners, {0: 'Ana'});
      expect(await ana.addLearner('  Leo  '), isTrue);
      final leo = ana.activeLearner;
      expect(leo.course, same(ana.course));
      expect(leo.learners, {0: 'Ana', 1: 'Leo'});
      expect(leo.onboarded, isFalse);
      expect(leo.goal, 20);
      expect(leo.sound, isTrue);
      expect(leo.dark, isFalse);
      expect(leo.completed, isEmpty);
      expect(leo.legendary, isEmpty);
      expect(leo.mistakes, isEmpty);
      expect(leo.completedRoleplays, isEmpty);
      expect(leo.streakFreezes, 0);
      expect(leo.gems, 0);
      expect(leo.xp, 0);
      await leo.configure(name: 'Leon', goal: 10, onboarded: true);
      await leo.completeRoleplay('cafe');
      expect(await leo.claimGoal(), isTrue);
      expect(prefs.getString('senda.progress.v1.1'), legacy);

      final reopened = await open();
      expect(reopened.name, 'Leon');
      expect(reopened.goal, 10);
      expect(reopened.xp, 10);
      expect(reopened.completedRoleplays, {'cafe'});
      expect(await reopened.switchLearner(0), isTrue);
      final restored = await open();
      expect(restored.learners, {0: 'Ana', 1: 'Leon'});
      expect(restored.name, 'Ana');
      expect(restored.goal, 30);
      expect(restored.sound, isFalse);
      expect(restored.dark, isTrue);
      expect(restored.xp, 35);
      expect(restored.gems, 10);
      expect(restored.streakFreezes, 1);
      expect(restored.completed, {'es/0/0'});
      expect(restored.legendary, {'es/0/0'});
      expect(restored.mistakes, {'es/0/0/0'});
      expect(restored.completedRoleplays, {'cafe'});
      expect(await restored.claimGoal(), isFalse);
    },
  );

  test(
    'six learners retain separate names, placement and library progress',
    () async {
      var current = await open();
      expect(await current.addLearner(' '), isFalse);
      expect(await current.addLearner(' learner '), isFalse);
      const names = ['Learner', 'Mar', 'Roy', 'Sal', 'Zoe', 'Kim'];
      await current.completeRoleplay('Coffee to go');
      for (final (index, name) in names.indexed.skip(1)) {
        expect(await current.addLearner(name), isTrue);
        current = current.activeLearner;
        await current.configure(startingUnit: index);
        await current.completeRoleplay('Coffee to go');
        await current.completeRoleplay('library/story-0$index');
        await current.completeRoleplay('library/radio-0$index');
        await finish(current, xp: index);
      }
      expect(await current.addLearner('Sam'), isFalse);
      expect(await current.switchLearner(6), isFalse);
      await current.configure(name: ' MAR ');
      final restored = await open();
      expect(restored.name, 'Kim');
      expect(restored.learners.values, names);
      for (final (id, name) in names.indexed) {
        expect(await restored.activeLearner.switchLearner(id), isTrue);
        final selected = restored.activeLearner;
        expect(selected.name, name);
        expect(selected.currentUnit, id);
        expect(selected.completedRoleplays, {
          'Coffee to go',
          if (id > 0) 'library/story-0$id',
          if (id > 0) 'library/radio-0$id',
        });
        await selected.completeRoleplay('Coffee to go');
        expect(selected.xp, id == 0 ? 10 : 30 + id);
      }
    },
  );

  test('a pending streak repair belongs to its active learner', () async {
    final ana = await open();
    await finish(ana);
    now = DateTime(2026, 3, 10);
    final offer = ana.streakRepair!;
    await ana.addLearner('Leo');
    final leo = ana.activeLearner;
    expect(await ana.repairStreak(offer), isFalse);
    expect(leo.streakRepairUsedThisMonth, isFalse);
    await leo.switchLearner(0);
    expect(await leo.activeLearner.repairStreak(offer), isTrue);
    final restored = await open();
    expect(restored.streakRepairUsedThisMonth, isTrue);
    await restored.switchLearner(1);
    expect(restored.activeLearner.streakRepairUsedThisMonth, isFalse);
  });

  test(
    'a damaged or misplaced save recovers only that learner’s previous revision',
    () async {
      final first = await open();
      await first.configure(name: 'Ana');
      await first.addLearner('Bo');
      final bo = first.activeLearner;
      await finish(bo);
      await bo.configure(name: 'Latest');
      final slot = prefs.getKeys().singleWhere(
        (k) => prefs.getString(k)!.contains('Latest'),
      );
      final misplaced =
          jsonDecode(prefs.getString('senda.progress.v1.1')!) as Map;
      for (final damage in [
        '{',
        jsonEncode({...misplaced, 'revision': 3, 'activation': 10}),
      ]) {
        await prefs.setString(slot, damage);
        final restored = await open();
        expect(restored.name, 'Bo');
        expect(restored.xp, 10);
        expect(restored.learners, {0: 'Ana', 1: 'Bo'});
      }
      final recovered = await open();
      await finish(recovered);
      expect((await open()).xp, 20);
    },
  );

  test('an unreadable learner is never reused for a new profile', () async {
    final first = await open();
    await first.configure(name: 'Ana');
    await first.addLearner('Bo');
    final damaged = prefs.getKeys().singleWhere(
      (k) => prefs.getString(k)!.contains('Bo'),
    );
    await prefs.setString(damaged, '{');
    final restored = await open();
    expect(restored.name, 'Ana');
    expect(await restored.switchLearner(1), isFalse);
    expect(await restored.addLearner('Max'), isTrue);
    expect((await open()).learners, {0: 'Ana', 1: null, 2: 'Max'});
    expect(prefs.getString(damaged), '{');
  });

  test(
    'an unfinished unit stays active when more Spanish units arrive',
    () async {
      bundle = CourseBundle(units: 12);
      final initial = await open();
      for (var i = 0; i < 23; i++) {
        await finish(initial);
      }
      expect(await initial.claimChest('es/0'), isTrue);
      await initial.completeRoleplay('cafe');
      await initial.complete(null, correct: {}, missed: {'es/11/0/1'}, xp: 0);
      expect(initial.currentLesson.id, 'es/11/1');

      for (final count in [24, 36]) {
        bundle = CourseBundle(units: count);
        final expanded = await open();
        expect(expanded.currentLesson.id, 'es/11/1');
        expect(
          expanded.isUnlocked(expanded.course.units[12].lessons.first),
          isFalse,
        );
        expect(expanded.completed.length, 23);
        expect(expanded.mistakes, {'es/11/0/1'});
        expect(expanded.completedRoleplays, {'cafe'});
        expect(expanded.claimedChests, {'es/0'});
        expect(expanded.todayXp, 240);
        await expanded.configure(goal: count);
      }
      final latest = await open();
      await finish(latest);
      expect(latest.currentLesson.id, 'es/12/0');
      expect(await latest.claimChest('es/11'), isTrue);
    },
  );

  test(
    'reload preserves progress, review history, settings and reward claims',
    () async {
      final state = await open();
      await state.configure(
        name: '  Sofía  ',
        goal: 15,
        sound: false,
        dark: true,
        onboarded: true,
      );
      await state.complete(
        state.currentLesson,
        correct: {'es/0/0/0'},
        missed: {'es/0/0/1'},
        xp: 10,
      );
      await finish(state, xp: 20);
      await state.claimChest('es/0');
      await state.claimGoal();
      await state.claimQuest('xp');
      await state.completeRoleplay('cafe');
      await finish(state);
      final replay = state.course.lessons[2];
      await state.complete(
        replay,
        correct: replay.items.map((item) => item.id).toSet(),
        missed: {},
        xp: 15,
        legendary: true,
      );
      final saved = await open();
      expect(saved.saveFailed, isFalse);
      expect(saved.name, 'Sofía');
      expect(saved.goal, 15);
      expect(saved.sound, isFalse);
      expect(saved.dark, isTrue);
      expect(saved.onboarded, isTrue);
      expect(saved.course.code, 'es');
      expect(saved.currentLesson.id, 'es/1/1');
      expect(saved.legendary, {'es/1/0'});
      expect(saved.xp, 65);
      expect(saved.todayXp, 65);
      expect(saved.streak, 1);
      expect(saved.lessonsToday, 4);
      expect(saved.perfectToday, 3);
      expect(saved.gems, 35);
      expect(await saved.claimGoal(), isFalse);
      expect(await saved.claimQuest('xp'), isFalse);
      expect(saved.completed, {'es/0/0', 'es/0/1', 'es/1/0'});
      expect(saved.claimedChests, {'es/0'});
      expect(await saved.claimChest('es/0'), isFalse);
      expect(saved.completedRoleplays, {'cafe'});
      expect(saved.mistakes, {'es/0/0/1'});
      expect(saved.dueItems.single.id, 'es/0/0/1');
      expect(saved.learnedWords.length, 5);
      now = DateTime(2026, 3, 9);
      final tomorrow = await open();
      expect(tomorrow.dueItems.length, 6);
      expect(tomorrow.todayXp, 0);
      expect(tomorrow.streak, 1);
      expect(tomorrow.goalClaimed, isFalse);
      expect(tomorrow.xpOn(DateTime(2026, 3, 8)), 65);
    },
  );

  test(
    'overlapping saves keep the newest settings and all earned XP',
    () async {
      final state = await open();
      await Future.wait([
        state.configure(name: 'First'),
        finish(state, xp: 15),
        state.configure(name: 'Second', dark: true),
        finish(state, xp: 20),
        state.configure(name: 'Last', goal: 40),
      ]);
      final claims = await Future.wait([
        state.claimChest('es/0'),
        state.claimChest('es/0'),
      ]);
      expect(claims, [true, false]);
      final saved = await open();
      expect(saved.name, 'Last');
      expect(saved.dark, isTrue);
      expect(saved.goal, 40);
      expect(saved.completed, {'es/0/0', 'es/0/1'});
      expect(saved.xp, 35);
      expect(saved.gems, 20);
      expect(await saved.claimChest('es/0'), isFalse);
    },
  );

  test(
    'reopening after a skipped day consumes a freeze exactly once',
    () async {
      final state = await open();
      await earnChests(state);
      await state.buyFreeze();
      await state.buyFreeze();
      now = DateTime(2026, 3, 10);
      final reopened = await open();
      expect(reopened.streakFreezes, 1);
      expect(reopened.streak, 1);
      expect(reopened.todayXp, 0);
      final again = await open();
      expect(again.streakFreezes, 1);
      expect(again.streak, 1);
      expect(again.gems, 80);
      await finish(again);
      expect((await open()).streak, 2);
    },
  );

  test(
    'an older save can repair a gap and keeps the claim across launches',
    () async {
      now = DateTime(2026, 12, 30);
      final initial = await open();
      await finish(initial, xp: 30);
      final key = prefs.getKeys().single;
      final legacy = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
      legacy.remove('repairedDays');
      await prefs.setString(key, jsonEncode(legacy));

      now = DateTime(2027);
      final state = await open();
      expect(state.xp, 30);
      final offer = state.streakRepair!;
      expect(
        await Future.wait([
          state.repairStreak(offer),
          state.repairStreak(offer),
        ]),
        [true, false],
      );
      final restored = await open();
      expect(restored.streak, 1);
      expect(restored.streakRepairUsedThisMonth, isTrue);
      expect(restored.streakRepair, isNull);
      expect(restored.xpOn(DateTime(2026, 12, 31)), 0);
      expect(restored.todayXp, 0);
      expect(restored.completed, {'es/0/0'});
      await finish(restored);
      expect((await open()).streak, 2);
      now = DateTime(2027, 1, 3);
      final later = await open();
      expect(later.streakRepair, isNull);
      expect(await later.repairStreak(offer), isFalse);
      expect(later.xp, 40);
    },
  );

  test(
    'paid protection and an adjacent repair survive reload together',
    () async {
      final state = await open();
      await earnChests(state);
      await state.buyFreeze();
      now = DateTime(2026, 3, 11);
      final reopened = await open();
      await finish(reopened);
      expect(await reopened.repairStreak(reopened.streakRepair!), isTrue);
      expect(await reopened.buyFreeze(), isTrue);
      final saved = await open();
      expect(saved.streak, 2);
      expect(saved.streakFreezes, 1);
      expect(saved.gems, 80);
      expect(saved.xp, 190);
      expect(saved.streakRepairUsedThisMonth, isTrue);
      now = DateTime(2026, 3, 13);
      final protected = await open();
      expect(protected.streak, 2);
      expect(protected.streakFreezes, 0);
      expect(protected.streakRepair, isNull);
    },
  );

  test(
    'appending Spanish units retains the path and unlocks the new batch',
    () async {
      var previous = 0;
      for (final total in [12, 24, 36]) {
        bundle = CourseBundle(units: total);
        final state = await open();
        expect(state.currentLesson.id, 'es/$previous/0');
        expect(state.completed.length, previous * 2);
        expect(state.learnedWords.length, previous * 4);
        expect(state.claimedChests.length, previous);
        expect(state.gems, previous * 20);
        expect(state.todayXp, previous * 20);
        if (previous > 0) {
          expect(await state.claimChest('es/0'), isFalse);
          expect(state.mistakes, {'es/0/0/0'});
        }
        for (final unit in state.course.units.skip(previous)) {
          await finish(state);
          await finish(state);
          expect(await state.claimChest(unit.id), isTrue);
        }
        await state.complete(null, correct: {}, missed: {'es/0/0/0'}, xp: 0);
        previous = total;
      }
      final saved = await open();
      expect(saved.completed.length, 72);
      expect(saved.claimedChests.length, 36);
      expect(saved.mistakes, {'es/0/0/0'});
      expect(saved.gems, 720);
    },
  );

  for (final damage in [
    'truncated',
    'wrong type',
    'invalid repair date',
    'duplicate repair month',
    'missing Spanish progress',
    'null Spanish progress',
    'malformed chest ID',
    'malformed daily claim ID',
  ]) {
    test(
      'a $damage save recovers the last complete profile and remains writable',
      () async {
        final state = await open();
        await finish(state);
        await finish(state);
        expect(await state.claimChest('es/0'), isTrue);
        expect(await state.claimGoal(), isTrue);
        await state.configure(name: 'Earlier');
        await state.configure(name: 'Newest');
        final key = prefs.getKeys().singleWhere(
          (key) => prefs.getString(key)!.contains('Newest'),
        );
        final raw = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
        final broken = switch (damage) {
          'truncated' => '{"',
          'wrong type' => jsonEncode({...raw, 'days': false}),
          'invalid repair date' => jsonEncode({
            ...raw,
            'repairedDays': [100000000],
          }),
          'duplicate repair month' => jsonEncode({
            ...raw,
            'repairedDays': [1, 3],
          }),
          'missing Spanish progress' => jsonEncode({...raw, 'courses': {}}),
          'null Spanish progress' => jsonEncode({
            ...raw,
            'courses': {'es': null},
          }),
          'malformed chest ID' => jsonEncode({
            ...raw,
            'courses': {
              'es': {
                ...(raw['courses'] as Map<String, dynamic>)['es']
                    as Map<String, dynamic>,
                'chests': ['es/x'],
              },
            },
          }),
          'malformed daily claim ID' => jsonEncode({
            ...raw,
            'days': {
              for (final entry in (raw['days'] as Map<String, dynamic>).entries)
                entry.key: {
                  ...entry.value as Map<String, dynamic>,
                  'claims': ['goa1'],
                },
            },
          }),
          _ => throw StateError(damage),
        };
        await prefs.setString(key, broken);
        final recovered = await open();
        expect(recovered.name, 'Earlier');
        expect(recovered.xp, 20);
        expect(recovered.completed, {'es/0/0', 'es/0/1'});
        expect(recovered.learnedWords.length, 4);
        expect(recovered.claimedChests, {'es/0'});
        expect(recovered.goalClaimed, isTrue);
        expect(await recovered.claimChest('es/0'), isFalse);
        expect(await recovered.claimGoal(), isFalse);
        await finish(recovered);
        final saved = await open();
        expect(saved.name, 'Earlier');
        expect(saved.xp, 30);
        expect(saved.gems, 30);
        expect(saved.completed, {'es/0/0', 'es/0/1', 'es/1/0'});
      },
    );
  }

  test(
    'writing with a shorter course bundle preserves later valid progress',
    () async {
      bundle = CourseBundle(units: 14);
      final full = await open();
      for (final unit in full.course.units.take(13)) {
        await finish(full);
        await finish(full);
        expect(await full.claimChest(unit.id), isTrue);
      }
      expect(full.completed.length, 26);
      expect(full.learnedWords.length, 52);
      expect(full.gems, 260);

      bundle = CourseBundle(units: 12);
      final shorter = await open();
      await shorter.configure(sound: false);

      bundle = CourseBundle(units: 14);
      final restored = await open();
      expect(restored.sound, isFalse);
      expect(restored.completed.length, 26);
      expect(restored.learnedWords.length, 52);
      expect(restored.currentLesson.id, 'es/13/0');
      expect(restored.claimedChests.length, 13);
      expect(restored.gems, 260);
      expect(await restored.claimChest('es/12'), isFalse);
    },
  );

  test(
    'unusable saves open a clean profile without touching unrelated keys',
    () async {
      final state = await open();
      await finish(state);
      await finish(state);
      for (final key in prefs.getKeys()) {
        await prefs.setString(key, 'invalid');
      }
      await prefs.setString('unrelated', 'keep me');
      final fresh = await open();
      expect(fresh.xp, 0);
      expect(fresh.streak, 0);
      expect(fresh.completed, isEmpty);
      await finish(fresh);
      expect((await open()).xp, 10);
      expect(prefs.getString('unrelated'), 'keep me');
    },
  );
}
