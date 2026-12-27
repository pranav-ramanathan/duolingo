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
  ]) {
    test(
      'a $damage save recovers the last complete profile and remains writable',
      () async {
        final state = await open();
        await finish(state);
        await finish(state);
        expect(await state.claimChest('es/0'), isTrue);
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
          _ => throw StateError(damage),
        };
        await prefs.setString(key, broken);
        final recovered = await open();
        expect(recovered.name, 'Earlier');
        expect(recovered.xp, 20);
        expect(recovered.completed, {'es/0/0', 'es/0/1'});
        expect(recovered.learnedWords.length, 4);
        expect(recovered.claimedChests, {'es/0'});
        expect(await recovered.claimChest('es/0'), isFalse);
        await finish(recovered);
        final saved = await open();
        expect(saved.name, 'Earlier');
        expect(saved.xp, 30);
        expect(saved.gems, 20);
        expect(saved.completed, {'es/0/0', 'es/0/1', 'es/1/0'});
      },
    );
  }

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
