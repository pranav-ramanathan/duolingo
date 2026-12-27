import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final date = DateTime(2026, 3, 8);
  Future<LearningState> open(int units, {DateTime? today}) async {
    final state = await LearningState.load(
      bundle: CourseBundle(units: units),
      now: () => today ?? date,
    );
    addTearDown(state.dispose);
    return state;
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'placement preserves a monthly repair without adding a study day',
    () async {
      final earlier = await open(36, today: DateTime(2026, 3, 6));
      await finish(earlier);
      final state = await open(36);
      expect(await state.repairStreak(state.streakRepair!), isTrue);
      await state.configure(startingUnit: 12);
      final restored = await open(36);
      expect(restored.currentLesson.id, 'es/12/0');
      expect(restored.streakRepairUsedThisMonth, isTrue);
      expect(restored.studiedToday, isFalse);
      expect(restored.streak, 1);
      expect(restored.todayXp, 0);
      expect(restored.completed, {'es/0/0'});
    },
  );

  test(
    'a confirmed start opens earlier material without paying for it',
    () async {
      final state = await open(36);
      final units = state.course.units;
      await state.configure(startingUnit: 24);
      expect(state.currentLesson.id, 'es/24/0');
      expect(state.isUnlocked(units[0].lessons.first), isTrue);
      expect(state.isUnlocked(units[23].lessons.last), isTrue);
      expect(state.isUnlocked(units[24].lessons.first), isTrue);
      expect(state.isUnlocked(units[24].lessons.last), isFalse);
      expect(state.isUnlocked(units[25].lessons.first), isFalse);
      expect(await state.claimChest('es/23'), isFalse);
      expect(await state.claimGoal(), isFalse);
      for (final quest in state.quests) {
        expect(quest.progress, 0);
        expect(await state.claimQuest(quest.id), isFalse);
      }
      final locked = units[25].lessons.first;
      await state.complete(
        locked,
        correct: {locked.items.first.id},
        missed: {},
        xp: 40,
        legendary: true,
      );
      expect(state.completed, isEmpty);
      expect(state.legendary, isEmpty);
      expect(state.reviewItems, isEmpty);
      expect(state.learnedWords, isEmpty);
      expect(state.xp, 0);
      expect(state.gems, 0);
      expect(state.streak, 0);

      // Studying skipped material is a real lesson, without moving the start back.
      final old = units.first.lessons.first;
      await state.complete(
        old,
        correct: {old.items.first.id},
        missed: {},
        xp: 15,
      );
      expect(state.currentLesson.id, 'es/24/0');
      await finish(state);
      final restored = await open(36);
      expect(restored.currentLesson.id, 'es/24/1');
      expect(restored.completed, {old.id, 'es/24/0'});
      expect(restored.xp, 25);
      expect(restored.lessonsToday, 2);
      expect(restored.streak, 1);
      expect(await restored.claimChest('es/24'), isFalse);
      await finish(restored);
      expect(restored.currentLesson.id, 'es/25/0');
      expect(await restored.claimChest('es/24'), isTrue);
      expect(restored.claimedChests, {'es/24'});
    },
  );

  test(
    'older saves keep earned progress across placement and course growth',
    () async {
      final day =
          DateTime.utc(2026, 3, 8).millisecondsSinceEpoch ~/
          Duration.millisecondsPerDay;
      SharedPreferences.setMockInitialValues({
        'senda.progress.v1.1': jsonEncode({
          'revision': 1,
          'name': 'Ana',
          'goal': 30,
          'gems': 20,
          'sound': false,
          'dark': true,
          'onboarded': true,
          'freezes': [],
          'days': {
            '$day': {
              'frozen': false,
              'xp': 35,
              'lessons': 2,
              'perfect': 1,
              'claims': [],
            },
          },
          'courses': {
            'es': {
              'completed': ['es/0/0', 'es/0/1'],
              'legendary': ['es/0/0'],
              'chests': ['es/0'],
              'roleplays': ['cafe'],
              'cards': {
                'es/0/1/0': {'level': 0, 'due': day, 'learned': false},
              },
            },
          },
        }),
      });
      final state = await open(12);
      expect(state.currentLesson.id, 'es/1/0');
      await state.configure(startingUnit: 11);
      await finish(state);
      await finish(state);
      expect(state.currentLesson.id, 'es/11/1');
      final grown = await open(24);
      expect(grown.currentLesson.id, 'es/12/0');
      await finish(grown);
      for (final earlierOrInvalid in [-1, 0, 5, 11, 12, 24, 36]) {
        await grown.configure(startingUnit: earlierOrInvalid);
      }
      final saved = await open(36);
      expect(saved.currentLesson.id, 'es/12/1');
      expect(saved.completed, {
        'es/0/0',
        'es/0/1',
        'es/11/0',
        'es/11/1',
        'es/12/0',
      });
      expect(saved.legendary, {'es/0/0'});
      expect(saved.claimedChests, {'es/0'});
      expect(await saved.claimChest('es/0'), isFalse);
      expect(saved.completedRoleplays, {'cafe'});
      expect(saved.mistakes, {'es/0/1/0'});
      expect(saved.name, 'Ana');
      expect(saved.dark, isTrue);
      expect(saved.goal, 30);
      expect(saved.xp, 65);
      expect(saved.gems, 20);
      expect(saved.streak, 1);
      expect(saved.lessonsToday, 5);
      expect(saved.perfectToday, 4);
    },
  );
}
