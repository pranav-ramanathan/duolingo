import 'dart:io';
import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/placement/placement_screen.dart';
import 'package:senda/ui/kit.dart';

import 'course_fixture.dart';
import 'placement_driver.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Course course;
  late LearningState state;
  final results = <int?>[];

  setUpAll(() async {
    final font = File('assets/fonts/Nunito-Variable.ttf').readAsBytesSync();
    await (FontLoader(
      'Nunito',
    )..addFont(Future.value(ByteData.sublistView(font)))).load();
  });

  Future<void> open(
    WidgetTester tester, {
    int? target,
    int length = 12,
    double scale = 1,
    bool dark = false,
    Size size = const Size(1080, 2340),
  }) async {
    results.clear();
    course = spanishCourse(length);
    state = LearningState.inMemory(courses: [course]);
    addTearDown(state.dispose);
    tester.view
      ..devicePixelRatio = 3
      ..physicalSize = size
      ..padding = FakeViewPadding(top: 96, bottom: 120);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: sendaTheme(dark ? Brightness.dark : Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            highContrast: dark,
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () async {
                  results.add(
                    await Navigator.of(context).push<int>(
                      MaterialPageRoute<int>(
                        builder: (_) =>
                            PlacementScreen(state: state, targetUnit: target),
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  void expectUnchanged() {
    expect(state.xp, 0);
    expect(state.completed, isEmpty);
    expect(state.reviewItems, isEmpty);
    expect(state.onboarded, isFalse);
    expect(state.currentLesson, same(course.lessons.first));
    expect(state.isUnlocked(course.lessons.last), isFalse);
  }

  for (final (length, destination) in const [
    (12, 'UNIT 12'),
    (24, 'SECTION 2, UNIT 12'),
    (36, 'SECTION 3, UNIT 12'),
  ]) {
    testWidgets(
      '$length units, a placement only returns a zero-based unit on confirmation',
      (tester) async {
        await open(tester, length: length);
        await tap(tester, 'START PLACEMENT');
        for (var i = 1; i <= 10; i++) {
          expect(find.text('$i / 10'), findsOneWidget);
          await answer(tester, course);
        }
        expect(find.text(course.units.last.title), findsOneWidget);
        expect(results, isEmpty);
        expectUnchanged();
        await tap(tester, 'START AT $destination');
        expect(results, [length - 1]);
        expectUnchanged();
      },
    );
  }

  testWidgets('a failed checkpoint offers a new attempt without a jump', (
    tester,
  ) async {
    await open(tester, target: 7);
    await tap(tester, 'START CHECKPOINT');
    for (var i = 0; i < 5; i++) {
      await answer(tester, course, correct: i < 3);
    }
    expect(find.text('JUMP TO UNIT 8'), findsNothing);
    expect(find.textContaining('3 of 5'), findsOneWidget);
    expect(find.text('One to review'), findsOneWidget);
    expect(results, isEmpty);
    await tap(tester, 'START OVER');
    for (var i = 0; i < 5; i++) {
      await answer(tester, course, correct: i != 2);
    }
    expect(find.text('Checkpoint passed!'), findsOneWidget);
    expect(results, isEmpty);
    await tap(tester, 'JUMP TO UNIT 8');
    expect(results, [7]);
    expectUnchanged();
  });

  testWidgets('a beginner can decline the early suggestion', (tester) async {
    await open(tester);
    await tap(tester, 'START PLACEMENT');
    for (var i = 0; i < 3; i++) {
      await tap(tester, 'I’m not sure');
      expect(find.text('Here’s the meaning'), findsOneWidget);
      await tap(tester, i == 2 ? 'SEE RESULT' : 'CONTINUE');
    }
    expect(find.text('START AT UNIT 1'), findsOneWidget);
    await tap(tester, 'NOT NOW');
    expect(results, [null]);
    expectUnchanged();
  });

  testWidgets('back and escape can resume, restart or leave in progress', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'START PLACEMENT');
    await answer(tester, course);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tap(tester, 'KEEP GOING');
    expect(find.text('2 / 10'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tap(tester, 'START OVER');
    expect(find.text('1 / 10'), findsOneWidget);
    await tester.tap(find.byTooltip('Exit placement'));
    await tester.pumpAndSettle();
    await tap(tester, 'EXIT');
    expect(results, [null]);
    expectUnchanged();
  });

  testWidgets('S24 large type, dark high contrast and keyboard navigation', (
    tester,
  ) async {
    await open(tester, target: 11, scale: 2, dark: true);
    await tap(tester, 'START CHECKPOINT');
    expect(
      tester.widget<ActionButton>(find.byType(ActionButton)).onPressed,
      isNull,
    );
    for (var i = 0; i < 2; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<AnswerOption>(find.byType(AnswerOption))
          .where((o) => o.selected),
      hasLength(1),
    );
    // Move across the remaining choices and the skip action to Check.
    for (var i = 0; i < 5; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('CONTINUE'), findsOneWidget);
    await tap(tester, 'CONTINUE');
    expect(find.text('2 / 5'), findsOneWidget);
    await answer(tester, course, correct: false);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the introductory decline changes nothing', (tester) async {
    await open(tester, target: 3);
    await tap(tester, 'NOT NOW');
    expect(results, [null]);
    expectUnchanged();
  });

  testWidgets('progress, choices and Check have usable semantics', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'START PLACEMENT');
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(find.bySemanticsLabel('Question 1 of 10'), findsOneWidget);
    expect(find.bySemanticsLabel('Lesson progress'), findsNothing);
    final check = find.bySemanticsLabel('Check');
    expect(
      tester
          .getSemantics(check)
          .getSemanticsData()
          .hasAction(SemanticsAction.tap),
      isFalse,
    );
    final answer = tester
        .widget<AnswerOption>(find.byType(AnswerOption).first)
        .label;
    await tap(tester, answer);
    final selection = tester.getSemantics(find.bySemanticsLabel(answer));
    expect(selection.flagsCollection.isSelected, isTrue);
    expect(
      tester
          .getSemantics(check)
          .getSemanticsData()
          .hasAction(SemanticsAction.tap),
      isTrue,
    );
    await tap(tester, 'CHECK');
    await tap(tester, 'CONTINUE');
    expect(find.bySemanticsLabel('Question 2 of 10'), findsOneWidget);
  });

  testWidgets('a first-unit request still requires confirmation', (
    tester,
  ) async {
    await open(tester, target: 0);
    expect(results, isEmpty);
    expect(find.text('Checkpoint passed!'), findsNothing);
    await tap(tester, 'START AT UNIT 1');
    expect(results, [0]);
    expectUnchanged();
  });

  testWidgets('invalid targets cannot authorize a different jump', (
    tester,
  ) async {
    await open(tester, target: 12);
    await tap(tester, 'GO BACK');
    expect(results, [null]);
    expectUnchanged();
  });

  testWidgets('landscape with enlarged text can reach every action', (
    tester,
  ) async {
    await open(tester, target: 1, scale: 1.5, size: const Size(2340, 1080));
    await tap(tester, 'START CHECKPOINT');
    await answer(tester, course);
    await tester.tap(find.byTooltip('Exit checkpoint'));
    await tester.pumpAndSettle();
    await tap(tester, 'EXIT');
    expect(results, [null]);
    expectUnchanged();
  });
}
