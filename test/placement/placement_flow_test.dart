import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/learn/learn_screen.dart';
import 'package:senda/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'placement_driver.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('placement can be declined without losing the setup draft', (
    tester,
  ) async {
    final state = await _load();
    await _launch(tester, state);
    await tap(tester, 'GET STARTED');
    await tap(tester, '30 XP a day');
    await tester.enterText(find.byType(TextField), 'Luna');
    await tap(tester, 'TAKE A PLACEMENT TEST');
    expect(find.text('Find your starting unit'), findsOneWidget);
    await tap(tester, 'NOT NOW');
    expect(state.onboarded, isFalse);
    expect(state.name, 'Learner');
    expect(state.goal, 20);
    expect(find.text('Luna'), findsOneWidget);
    await tap(tester, 'TAKE A PLACEMENT TEST');
    await tap(tester, 'START PLACEMENT');
    for (var i = 0; i < 3; i++) {
      await tap(tester, 'I’m not sure');
      await tap(tester, i == 2 ? 'SEE RESULT' : 'CONTINUE');
    }
    expect(state.onboarded, isFalse);
    await tap(tester, 'START AT UNIT 1');
    expect(find.byType(LearnScreen), findsOneWidget);
    expect(state.name, 'Luna');
    expect(state.goal, 30);
    expect(state.currentLesson.id, 'es/0/0');
    expect(state.completed, isEmpty);
  });

  testWidgets('accepting placement starts at Unit 36 after a fresh launch', (
    tester,
  ) async {
    final state = await _load();
    await _launch(tester, state);
    await tap(tester, 'GET STARTED');
    await tap(tester, 'TAKE A PLACEMENT TEST');
    await tap(tester, 'START PLACEMENT');
    for (var i = 0; i < 10; i++) {
      await answer(tester, state.course);
    }
    expect(state.onboarded, isFalse);
    expect(state.currentLesson.id, 'es/0/0');
    _expectNoCredit(state);
    await tap(tester, 'START AT SECTION 3, UNIT 12');
    expect(find.text('SECTION 3, UNIT 12'), findsOneWidget);
    expect(_key('lesson-es/35/0').hitTestable(), findsOneWidget);
    expect(state.currentLesson.id, 'es/35/0');
    _expectNoCredit(state);

    await tester.pumpWidget(const SizedBox.shrink());
    final restored = await _load();
    await _launch(tester, restored);
    expect(find.text('SECTION 3, UNIT 12'), findsOneWidget);
    expect(restored.currentLesson.id, 'es/35/0');
    expect(restored.isUnlocked(restored.course.lessons.last), isFalse);
    expect(await restored.claimChest('es/34'), isFalse);
    _expectNoCredit(restored);
    await _tapKey(tester, 'learn-course');
    expect(find.text('0 of 36 units complete'), findsOneWidget);
    expect(find.text('0 of 48 lessons'), findsNWidgets(3));
    expect(find.text('Jump ahead'), findsNothing);
    expect(find.text('CONTINUE SPANISH'), findsOneWidget);
  });

  testWidgets(
    'overview only jumps after a passing checkpoint and confirmation',
    (tester) async {
      final state = await _load();
      await state.configure(onboarded: true, dark: true);
      final first = state.currentLesson;
      await state.complete(
        first,
        correct: {},
        missed: {first.items.first.id},
        xp: 15,
      );
      await _launch(tester, state);

      Future<void> choose() async {
        await _tapKey(tester, 'learn-course');
        await tap(tester, 'Jump ahead');
        expect(_key('checkpoint-es/0'), findsNothing);
        await _tapKey(tester, 'checkpoint-es/12');
        expect(find.text('Ready for Section 2, Unit 1?'), findsOneWidget);
        await tap(tester, 'START CHECKPOINT');
      }

      await choose();
      for (var i = 0; i < 5; i++) {
        await answer(tester, state.course, correct: i < 3);
      }
      expect(find.text('JUMP TO SECTION 2, UNIT 1'), findsNothing);
      expect(state.currentLesson.id, 'es/0/1');
      await tap(tester, 'START OVER');
      for (var i = 0; i < 5; i++) {
        await answer(tester, state.course, correct: i < 4);
      }
      expect(find.text('Checkpoint passed!'), findsOneWidget);
      await tap(tester, 'NOT NOW');
      expect(state.currentLesson.id, 'es/0/1');
      expect(state.isUnlocked(state.course.units[12].lessons.first), isFalse);
      await choose();
      for (var i = 0; i < 5; i++) {
        await answer(tester, state.course);
      }
      expect(state.currentLesson.id, 'es/0/1');
      await tap(tester, 'JUMP TO SECTION 2, UNIT 1');
      expect(find.text('SECTION 2, UNIT 1'), findsOneWidget);
      expect(_key('lesson-es/12/0').hitTestable(), findsOneWidget);
      final restored = await _load();
      addTearDown(restored.dispose);
      expect(restored.currentLesson.id, 'es/12/0');
      expect(restored.completed, {first.id});
      expect(restored.mistakes, {first.items.first.id});
      expect(restored.xp, 15);
      expect(restored.lessonsToday, 1);
      expect(restored.perfectToday, 0);
      expect(restored.gems, 0);
      expect(restored.legendary, isEmpty);
      expect(restored.claimedChests, isEmpty);
    },
  );

  testWidgets('a checkpoint brings a partially visible unit up to its banner', (
    tester,
  ) async {
    final state = await _load();
    await state.configure(onboarded: true);
    await _launch(tester, state);
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    scroll.position.jumpTo(440);
    await tester.pumpAndSettle();
    expect(find.text('SECTION 1, UNIT 1'), findsOneWidget);
    expect(_key('lesson-es/1/0').hitTestable(), findsOneWidget);
    await _tapKey(tester, 'lesson-es/1/0');
    await tap(tester, 'TAKE CHECKPOINT');
    await tap(tester, 'START CHECKPOINT');
    for (var i = 0; i < 5; i++) {
      await answer(tester, state.course);
    }
    await tap(tester, 'JUMP TO UNIT 2');
    expect(state.currentLesson.id, 'es/1/0');
    expect(find.text('SECTION 1, UNIT 2'), findsOneWidget);
    expect(find.text('START').hitTestable(), findsOneWidget);
  });

  testWidgets('a locked path node starts at the first lesson in its unit', (
    tester,
  ) async {
    final state = await _load();
    await state.configure(onboarded: true);
    await _launch(tester, state);
    await _tapKey(tester, 'learn-units');
    await tap(tester, 'Section 1');
    await tap(tester, 'Section 3');
    await _tapKey(tester, 'browse-es/24');
    await _tapKey(tester, 'lesson-es/24/2');
    await tap(tester, 'TAKE CHECKPOINT');
    expect(find.text('Ready for Section 3, Unit 1?'), findsOneWidget);
    await tap(tester, 'START CHECKPOINT');
    for (var i = 0; i < 5; i++) {
      await answer(tester, state.course);
    }
    expect(state.currentLesson.id, 'es/0/0');
    await tap(tester, 'JUMP TO SECTION 3, UNIT 1');
    expect(state.currentLesson.id, 'es/24/0');
    expect(find.text('SECTION 3, UNIT 1'), findsOneWidget);
    expect(_key('lesson-es/24/0').hitTestable(), findsOneWidget);
    expect(state.isUnlocked(state.course.units[24].lessons[2]), isFalse);
    expect(state.isUnlocked(state.course.units[25].lessons.first), isFalse);
    await _tapKey(tester, 'lesson-es/24/2');
    expect(find.text('TAKE CHECKPOINT'), findsNothing);
    await tap(tester, 'GO TO CURRENT LESSON');

    await _tapKey(tester, 'learn-units');
    await tap(tester, 'Section 3');
    await tap(tester, 'Section 1');
    final earlier = _key('browse-es/0');
    expect(
      find.descendant(of: earlier, matching: find.text('0 of 4 lessons')),
      findsOneWidget,
    );
    await _tapKey(tester, 'browse-es/0');
    expect(
      tester.getSemantics(_key('lesson-es/0/0')).label,
      contains('Available'),
    );
    await _tapKey(tester, 'lesson-es/0/0');
    expect(find.text('START +15 XP'), findsOneWidget);
    expect(find.text('LEGENDARY +40 XP'), findsNothing);
    _expectNoCredit(state);
  });
}

void _expectNoCredit(LearningState state) {
  expect(state.completed, isEmpty);
  expect(state.claimedChests, isEmpty);
  expect(state.legendary, isEmpty);
  expect(state.learnedWords, isEmpty);
  expect(state.reviewItems, isEmpty);
  expect(state.mistakes, isEmpty);
  expect(state.xp, 0);
  expect(state.streak, 0);
  expect(state.gems, 0);
  expect(state.quests.every((quest) => quest.progress == 0), isTrue);
}

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _tapKey(WidgetTester tester, String key) async {
  final target = _key(key);
  if (target.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _launch(WidgetTester tester, LearningState state) async {
  tester.view
    ..devicePixelRatio = 3
    ..physicalSize = const Size(1080, 2340)
    ..viewPadding = const FakeViewPadding(top: 72, bottom: 144)
    ..padding = const FakeViewPadding(top: 72, bottom: 144);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(SendaApp(load: () async => state));
  await tester.pumpAndSettle();
}

// Keep the real course and preference writes on the widget test clock.
class _SpanishBundle extends CachingAssetBundle {
  @override
  Future<String> loadString(String key, {bool cache = true}) async =>
      File(key).readAsStringSync();

  @override
  Future<ByteData> load(String key) => rootBundle.load(key);
}

Future<LearningState> _load() => LearningState.load(bundle: _SpanishBundle());
