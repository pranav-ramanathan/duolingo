import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';

import 'fixtures.dart';

void main() {
  late DateTime now;
  late LearningState state;

  setUp(() {
    now = DateTime(2026, 3, 7, 23, 59);
    state = fresh(() => now);
  });
  tearDown(() => state.dispose());

  test('repair bridges yesterday without creating a study day', () async {
    await finish(state);
    now = DateTime(2026, 3, 9, 0, 1);
    expect(state.streak, 0);
    final offer = state.streakRepair!;
    expect(offer.missedDay, DateTime(2026, 3, 8));
    expect(offer.restoredStreak, 1);
    expect(await state.repairStreak(offer), isTrue);
    expect(state.streak, 1);
    expect(state.xp, 10);
    expect(state.xpOn(offer.missedDay), 0);
    expect(state.studiedToday, isFalse);
    expect(state.todayXp, 0);
    expect(state.lessonsToday, 0);
    expect(state.perfectToday, 0);
    expect(state.quests.every((quest) => quest.progress == 0), isTrue);
    expect(await state.claimGoal(), isFalse);
    expect(state.gems, 0);
    await finish(state);
    expect(state.streak, 2);
    expect(state.todayXp, 10);
  });

  test(
    'repair after study keeps rewards, progress and review history',
    () async {
      await finish(state);
      now = DateTime(2026, 3, 9);
      await finish(state, xp: 30);
      await state.claimQuest('xp');
      await state.claimGoal();
      await state.claimChest('es/0');
      expect(state.streak, 1);
      final offer = state.streakRepair!;
      expect(offer.restoredStreak, 2);
      expect(await state.repairStreak(offer), isTrue);
      expect(state.streak, 2);
      expect(state.studiedToday, isTrue);
      expect(state.xp, 40);
      expect(state.todayXp, 30);
      expect(state.completed, {'es/0/0', 'es/0/1'});
      expect(state.currentLesson.id, 'es/1/0');
      expect(state.dueItems.map((item) => item.id), ['es/0/0/0', 'es/0/0/1']);
      expect(state.lessonsToday, 1);
      expect(state.perfectToday, 1);
      expect(state.quests.map((quest) => quest.progress), [30, 1, 1]);
      expect(await state.claimQuest('xp'), isFalse);
      expect(await state.claimGoal(), isFalse);
      expect(await state.claimChest('es/0'), isFalse);
      expect(state.gems, 35);
    },
  );

  test(
    'no offer without an earned streak or after two uncovered days',
    () async {
      expect(state.streakRepair, isNull);
      await finish(state);
      expect(state.streakRepair, isNull);
      now = DateTime(2026, 3, 8);
      expect(state.streakRepair, isNull);
      now = DateTime(2026, 3, 10);
      expect(state.streakRepair, isNull);
      await finish(state);
      expect(state.streakRepair, isNull);
      expect(state.streak, 1);
      expect(state.streakRepairUsedThisMonth, isFalse);
    },
  );

  test('only the current offer can be confirmed, once per month', () async {
    await finish(state);
    now = DateTime(2026, 3, 9);
    final stale = state.streakRepair!;
    await state.completeRoleplay('cafe', xp: 0);
    expect(await state.repairStreak(stale), isFalse);
    expect(state.studiedToday, isTrue);
    final offer = state.streakRepair!;
    expect(
      await Future.wait([state.repairStreak(offer), state.repairStreak(offer)]),
      [true, false],
    );
    expect(state.streak, 2);
    expect(state.streakRepairUsedThisMonth, isTrue);
    expect(state.streakRepair, isNull);
    now = DateTime(2026, 3, 11);
    expect(state.streakRepair, isNull);
    expect(await state.repairStreak(offer), isFalse);
    expect(state.streak, 0);
  });

  test(
    'a confirmation left open across midnight cannot cover another gap',
    () async {
      await finish(state);
      now = DateTime(2026, 3, 9, 23, 59);
      final stale = state.streakRepair!;
      now = DateTime(2026, 3, 10);
      expect(await state.repairStreak(stale), isFalse);
      expect(state.streakRepairUsedThisMonth, isFalse);
      expect(state.streak, 0);
    },
  );

  test(
    'a freeze covers yesterday automatically before any manual repair',
    () async {
      await earnChests(state);
      await state.buyFreeze();
      now = DateTime(2026, 3, 9);
      expect(state.streak, 1);
      expect(state.streakRepair, isNull);
      await state.refreshDay();
      expect(state.streakRepair, isNull);
      expect(state.streakFreezes, 0);
      expect(state.streakRepairUsedThisMonth, isFalse);
      await finish(state);
      expect(state.streak, 2);
      expect(state.streakRepair, isNull);
    },
  );

  test(
    'one uncovered day after pending freezes can reconnect a streak',
    () async {
      await earnChests(state);
      await state.buyFreeze();
      await state.buyFreeze();
      now = DateTime(2026, 3, 11);
      expect(state.streak, 0);
      expect(state.streakFreezes, 0);
      final offer = state.streakRepair!;
      expect(offer.missedDay, DateTime(2026, 3, 10));
      expect(await state.repairStreak(offer), isTrue);
      await state.refreshDay();
      expect(state.streak, 1);
      expect(state.streakFreezes, 0);
      expect(state.gems, 80);
      expect(state.xp, 180);
      await finish(state);
      expect(state.streak, 2);
    },
  );

  test('a freeze bought after the break still protects the next gap', () async {
    await earnChests(state);
    now = DateTime(2026, 3, 9);
    expect(await state.buyFreeze(), isTrue);
    expect(await state.repairStreak(state.streakRepair!), isTrue);
    expect(state.streakFreezes, 1);
    expect(state.gems, 130);
    await finish(state);
    now = DateTime(2026, 3, 11);
    expect(state.streak, 2);
    expect(state.streakFreezes, 0);
    await finish(state);
    expect(state.streak, 3);
  });

  test(
    'the local confirmation month owns the repair across New Year',
    () async {
      now = DateTime(2026, 12, 28);
      await finish(state);
      now = DateTime(2026, 12, 30);
      await state.repairStreak(state.streakRepair!);
      await finish(state);
      now = DateTime(2027, 1, 1, 0, 1);
      expect(state.streakRepairUsedThisMonth, isFalse);
      final january = state.streakRepair!;
      expect(january.missedDay, DateTime(2026, 12, 31));
      expect(await state.repairStreak(january), isTrue);
      await finish(state);
      expect(state.streak, 3);
      now = DateTime(2027, 1, 3);
      expect(state.streakRepair, isNull);
      now = DateTime(2027, 1, 30);
      await finish(state);
      now = DateTime(2027, 2);
      expect(state.streakRepair!.missedDay, DateTime(2027, 1, 31));
      now = DateTime(2026, 12, 30);
      expect(state.streakRepairUsedThisMonth, isTrue);
      expect(state.streak, 2);
    },
  );

  test(
    'travel onto a repaired day earns real credit without a refund',
    () async {
      await earnChests(state);
      now = DateTime(2026, 3, 9);
      await state.repairStreak(state.streakRepair!);
      await finish(state);
      now = DateTime(2026, 3, 8);
      expect(state.studiedToday, isFalse);
      expect(state.todayXp, 0);
      await finish(state, xp: 15);
      expect(state.streak, 2);
      expect(state.streakFreezes, 0);
      expect(state.gems, 180);
      now = DateTime(2026, 3, 9);
      expect(state.streak, 3);
      expect(state.streakRepairUsedThisMonth, isTrue);
      expect(state.xp, 205);
    },
  );
}
