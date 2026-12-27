import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';

import 'fixtures.dart';

void main() {
  late DateTime now;
  late LearningState state;
  setUp(() {
    now = DateTime(2026, 3, 8, 0, 30);
    state = fresh(() => now);
  });
  tearDown(() => state.dispose());

  for (final refill in [false, true]) {
    test(
      'studying on a formerly frozen date returns its value once (refill $refill)',
      () async {
        await earnChests(state);
        await state.buyFreeze();
        now = DateTime(2026, 3, 10);
        await state.refreshDay();
        expect(state.streakFreezes, 0);
        if (refill) {
          await state.buyFreeze();
          await state.buyFreeze();
        }

        now = DateTime(2026, 3, 9);
        await finish(state);
        await finish(state);
        expect(state.streak, 2);
        expect(state.streakFreezes, refill ? 2 : 1);
        expect(state.gems, refill ? 80 : 130);
        expect(await state.claimGoal(), isTrue);
        now = DateTime(2026, 3, 10);
        await finish(state);
        expect(state.streak, 3);
        now = DateTime(2026, 3, 9);
        expect(await state.claimGoal(), isFalse);
        expect(state.todayXp, 20);
      },
    );
  }

  test(
    'local day boundaries count activity once across short and long days',
    () async {
      await finish(state);
      final first = now;
      now = DateTime(2026, 3, 9, 0, 1);
      expect(state.streak, 1);
      expect(state.todayXp, 0);
      expect(state.xpOn(first.toUtc()), 10);
      await finish(state, xp: 15);
      expect(state.streak, 2);
      expect(state.xp, 25);
      now = DateTime(2026, 11, 1, 0, 1);
      expect(state.streak, 0);
      await finish(state);
      now = DateTime(2026, 11, 1, 23, 59);
      await finish(state);
      expect(state.streak, 1);
      expect(state.todayXp, 20);
      now = DateTime(2026, 11, 2);
      expect(state.todayXp, 0);
      expect(state.xpOn(DateTime(2026, 11, 1)), 20);
      expect(state.xp, 45);
    },
  );

  test(
    'two freezes cover two skipped days without adding streak days or XP',
    () async {
      await earnChests(state);
      expect(state.gems, 180);
      expect(await state.buyFreeze(), isTrue);
      expect(await state.buyFreeze(), isTrue);
      expect(await state.buyFreeze(), isFalse);
      expect(state.gems, 80);
      expect(state.streakFreezes, 2);
      now = DateTime(2026, 3, 9, 23, 59);
      expect(state.streakFreezes, 2);
      expect(state.streak, 1);
      now = DateTime(2026, 3, 10);
      expect(state.streakFreezes, 1);
      expect(state.streak, 1);
      var updates = 0;
      state.addListener(() => updates++);
      await state.refreshDay();
      await state.refreshDay();
      expect(updates, 1);
      expect(state.streakFreezes, 1);
      expect(state.xpOn(DateTime(2026, 3, 9)), 0);
      now = DateTime(2026, 3, 11);
      await state.completeRoleplay('at-the-park');
      expect(state.streakFreezes, 0);
      expect(state.streak, 2);
      expect(state.lessonsToday, 0);
      expect(state.xpOn(DateTime(2026, 3, 10)), 0);
      now = DateTime(2026, 3, 13);
      expect(state.streak, 0);
      await finish(state);
      expect(state.streak, 1);
    },
  );

  test(
    'a long break exhausts protection and a new freeze covers only future gaps',
    () async {
      await earnChests(state);
      await state.buyFreeze();
      now = DateTime(2026, 3, 12);
      expect(state.streak, 0);
      expect(state.streakFreezes, 0);
      expect(await state.buyFreeze(), isTrue);
      expect(state.streak, 0);
      await state.refreshDay();
      expect(state.streakFreezes, 1);
      expect(state.streak, 0);
      await finish(state);
      expect(state.streak, 1);
      now = DateTime(2026, 3, 14);
      await finish(state);
      expect(state.streak, 2);
      expect(state.streakFreezes, 0);
    },
  );

  test(
    'the year boundary resets daily claims without losing the streak',
    () async {
      now = DateTime(2026, 12, 31, 23, 59);
      await finish(state, xp: 30);
      await state.claimGoal();
      now = DateTime(2027);
      await state.refreshDay();
      expect(state.goalClaimed, isFalse);
      expect(state.todayXp, 0);
      expect(state.xpOn(DateTime(2026, 12, 31)), 30);
      await finish(state, xp: 20);
      expect(state.streak, 2);
      expect(await state.claimGoal(), isTrue);
    },
  );

  test(
    'rebases an impossible future review date after a backward clock correction',
    () async {
      now = DateTime(2027, 3, 8);
      await finish(state);
      now = DateTime(2026, 3, 8);
      final lesson = state.course.lessons.first;
      await state.complete(
        lesson,
        correct: lesson.items.map((item) => item.id).toSet(),
        missed: {},
        xp: 10,
      );
      now = DateTime(2026, 3, 11);
      expect(state.dueItems.length, lesson.items.length);
    },
  );

  test('normal early practice keeps the scheduled review interval', () async {
    now = DateTime(2026, 3, 8);
    await finish(state);
    final lesson = state.course.lessons.first;
    await state.complete(
      lesson,
      correct: lesson.items.map((item) => item.id).toSet(),
      missed: {},
      xp: 10,
    );
    expect(state.dueItems, isEmpty);
    now = DateTime(2026, 3, 9);
    expect(state.dueItems.length, lesson.items.length);
  });
}
