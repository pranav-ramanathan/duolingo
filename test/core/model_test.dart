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

  test(
    'reviews reach a 60-day interval and a later miss restarts at one day',
    () async {
      final id = state.currentLesson.items.first.id;
      for (final interval in [1, 3, 7, 14, 30, 60, 60]) {
        await state.complete(null, correct: {id}, missed: {}, xp: 5);
        final due = DateTime(now.year, now.month, now.day + interval);
        now = due.subtract(const Duration(minutes: 1));
        expect(state.dueItems, isEmpty);
        now = due;
        expect(state.dueItems.single.id, id);
      }
      await state.complete(null, correct: {}, missed: {id}, xp: 0);
      now = DateTime(now.year, now.month, now.day - 1);
      expect(state.dueItems.single.id, id);
      await state.complete(null, correct: {id}, missed: {}, xp: 5);
      expect(state.dueItems, isEmpty);
      now = DateTime(now.year, now.month, now.day + 1);
      expect(state.dueItems.single.id, id);
      expect(state.completed, isEmpty);
    },
  );

  test('course paths identify repeated phrases across units', () {
    final es = state.course;
    expect(es.code, 'es');
    expect(es.name, 'Spanish');
    expect(es.locale, 'es-ES');
    expect(es.units[1].id, 'es/1');
    expect(es.lessons[3].id, 'es/1/1');
    expect(es.lessons[3].items.last.id, 'es/1/1/1');
    expect(es.lessons.first.items.first.alternatives, ['Un café']);
    expect(es.lessons.first.items.last.alternatives, isEmpty);
    expect(state.courses.single, same(es));
    expect(() => es.units.clear(), throwsUnsupportedError);
    expect(
      () => Course.fromJson({...courseJson(), 'units': []}),
      throwsFormatException,
    );
  });

  test(
    'a new profile has no activity and cannot skip lessons or claim rewards',
    () async {
      expect(state.onboarded, isFalse);
      expect(state.completed, isEmpty);
      expect(state.learnedWords, isEmpty);
      expect(state.reviewItems, isEmpty);
      expect(state.mistakes, isEmpty);
      expect(state.isUnlocked(state.currentLesson), isTrue);
      final locked = state.course.lessons[1];
      expect(state.isUnlocked(locked), isFalse);
      await state.complete(
        locked,
        correct: {locked.items.first.id},
        missed: {},
        xp: 40,
      );
      await state.complete(
        null,
        correct: {},
        missed: {'unknown/0/0/0'},
        xp: 40,
      );
      await state.complete(
        state.currentLesson,
        correct: {},
        missed: {},
        xp: 40,
      );
      expect(await state.claimChest('es/0'), isFalse);
      expect(await state.claimGoal(), isFalse);
      expect(await state.claimQuest('xp'), isFalse);
      expect(await state.buyFreeze(), isFalse);
      expect(
        [state.xp, state.streak, state.gems, state.lessonsToday],
        [0, 0, 0, 0],
      );
      expect(state.completed, isEmpty);
      expect(state.streakFreezes, 0);
    },
  );

  test(
    'roleplay rewards are independent of lesson progress and mistakes',
    () async {
      final first = state.currentLesson;
      await state.complete(
        first,
        correct: {'es/0/0/0'},
        missed: {'es/0/0/1'},
        xp: 10,
      );
      expect(state.currentLesson.id, 'es/0/1');
      expect(state.isUnlocked(first), isTrue);
      expect(state.perfectToday, 0);
      await state.completeRoleplay('cafe');
      await state.completeRoleplay('cafe');
      expect(state.xp, 20);
      expect(state.lessonsToday, 1);
      expect(state.perfectToday, 0);
      expect(state.completed, {'es/0/0'});
      expect(state.completedRoleplays, {'cafe'});
      expect(state.mistakes, {'es/0/0/1'});
      expect(state.todayXp, 20);
      expect(state.course.code, 'es');
      expect(() => state.completed.clear(), throwsUnsupportedError);
    },
  );

  test(
    'a miss takes priority, a correction clears it and early drills keep the due date',
    () async {
      const coffee = 'es/0/0/0';
      const tea = 'es/0/0/1';
      await state.complete(
        state.currentLesson,
        correct: {coffee, tea},
        missed: {tea},
        xp: 10,
      );
      expect(state.mistakes, {tea});
      expect(state.reviewItems.map((item) => item.id), [tea, coffee]);
      expect(state.dueItems.single.id, tea);
      expect(state.learnedWords.single.id, coffee);
      await state.complete(null, correct: {tea, coffee}, missed: {}, xp: 5);
      expect(state.dueItems, isEmpty);
      expect(state.mistakes, isEmpty);
      expect(state.learnedWords.length, 2);
      expect(state.lessonsToday, 1);
      expect(state.perfectToday, 0);
      now = DateTime(2026, 3, 9, 0, 1);
      expect(state.dueItems.length, 2);
      await state.complete(null, correct: {coffee}, missed: {tea}, xp: 5);
      expect(state.dueItems.single.id, tea);
      expect(state.learnedWords.length, 2);
      now = DateTime(2026, 3, 11, 23, 59);
      expect(state.dueItems.single.id, tea);
      now = DateTime(2026, 3, 12);
      expect(state.dueItems.map((item) => item.id), [tea, coffee]);
    },
  );

  test(
    'lesson replays earn XP and legendary status without advancing twice',
    () async {
      final lesson = state.currentLesson;
      await finish(state);
      await state.complete(
        lesson,
        correct: lesson.items.map((item) => item.id).toSet(),
        missed: {},
        xp: 25,
        legendary: true,
      );
      expect(state.legendary, {lesson.id});
      expect(state.completed, {lesson.id});
      expect(state.currentLesson.id, 'es/0/1');
      expect(state.todayXp, 35);
      expect(state.lessonsToday, 2);
      expect(state.perfectToday, 2);
      expect(await state.claimChest('es/0'), isFalse);
    },
  );

  test(
    'same-day goal and quest claims cannot pay twice, even on rapid taps',
    () async {
      await finish(state, xp: 10);
      expect(state.goalProgress, 0.5);
      await finish(state, xp: 25);
      expect(state.goalProgress, 1);
      expect(state.quests.every((quest) => quest.isComplete), isTrue);
      expect(await Future.wait([state.claimGoal(), state.claimGoal()]), [
        true,
        false,
      ]);
      expect(
        await Future.wait([state.claimChest('es/0'), state.claimChest('es/0')]),
        [true, false],
      );
      for (final quest in state.quests) {
        expect(
          await Future.wait([
            state.claimQuest(quest.id),
            state.claimQuest(quest.id),
          ]),
          [true, false],
        );
      }
      expect(state.gems, 45);
      expect(state.goalClaimed, isTrue);
      expect(state.quests.every((quest) => quest.claimed), isTrue);
      await state.configure(goal: 15);
      expect(await state.claimGoal(), isFalse);
      expect(await state.claimQuest('goal'), isFalse);
      now = DateTime(2026, 3, 9, 0, 1);
      expect(
        state.quests.every((quest) => !quest.claimed && quest.progress == 0),
        isTrue,
      );
      expect(state.goalClaimed, isFalse);
      expect(state.lessonsToday, 0);
      expect(state.perfectToday, 0);
      expect(state.goalProgress, 0);
      expect(await state.claimChest('es/0'), isFalse);
      await finish(state, xp: 15);
      expect(await state.claimGoal(), isTrue);
      expect(state.gems, 55);
    },
  );
}
