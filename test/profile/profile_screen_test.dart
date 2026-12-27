import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/profile/profile_screen.dart';
import 'package:senda/ui/kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

late Course _spanish;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final data = await rootBundle.loadString('assets/course/es.json');
    _spanish = Course.fromJson(jsonDecode(data) as Map<String, dynamic>);
  });

  testWidgets('statistics reflect Spanish lessons and extra practice', (
    tester,
  ) async {
    final state = _learner();
    await _showProfile(tester, state);
    _expectStat(tester, 'Total XP', '0');
    _expectStat(tester, 'Day streak', '0');
    _expectStat(tester, 'Lessons', '0');
    _expectStat(tester, 'Phrases', '0');

    final lesson = state.currentLesson;
    await state.complete(
      lesson,
      correct: {lesson.items.first.id},
      missed: {lesson.items.last.id},
      xp: 17,
    );
    await state.complete(
      null,
      correct: {lesson.items.last.id},
      missed: {},
      xp: 6,
    );
    await tester.pump();
    _expectStat(tester, 'Day streak', '1');
    _expectStat(tester, 'Total XP', '23');
    _expectStat(tester, 'Lessons', '1');
    _expectStat(tester, 'Phrases', '2');

    await _tap(tester, find.byTooltip('Course progress'));
    expect(find.text(state.currentLesson.title), findsOneWidget);
    expect(find.textContaining('units complete'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Spanish'), findsOneWidget);
    _expectStat(tester, 'Lessons', '1');
    _expectStat(tester, 'Phrases', '2');
    _expectStat(tester, 'Total XP', '23');
  });

  testWidgets('edit name keeps blank or cancelled input out of the profile', (
    tester,
  ) async {
    final state = _learner();
    await _showProfile(tester, state);
    await _tap(tester, find.byTooltip('Edit name'));
    tester.view.viewInsets = const FakeViewPadding(bottom: 960);
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    await tester.enterText(field, '   ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(state.name, 'Learner');
    expect(field, findsOneWidget);

    await tester.enterText(field, '  Zoë García  ');
    await tester.pump();
    expect(tester.getBottomLeft(find.text('SAVE')).dy, lessThan(460));
    await _tap(tester, find.text('SAVE'));
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(state.name, 'Zoë García');
    expect(find.text('Zoë García'), findsOneWidget);
    await _tap(tester, find.byTooltip('Edit name'));
    await tester.enterText(field, 'Discard this');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(state.name, 'Zoë García');
  });

  testWidgets('settings update the shared theme, audio and daily XP goal', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = (await tester.runAsync(LearningState.load))!;
    addTearDown(state.dispose);
    await _showProfile(tester, state);
    await _tap(tester, find.byTooltip('Settings'));
    await _tap(tester, find.text('Course progress'));
    expect(find.text(state.currentLesson.title), findsOneWidget);
    await _tap(tester, find.byTooltip('Close'));
    await _tap(tester, find.text('Display name'));
    await tester.enterText(find.byType(TextField), 'Ana');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Ana'), findsOneWidget);
    await _tap(tester, find.text('Dark mode'));
    expect(state.dark, isTrue);
    expect(
      Theme.of(tester.element(find.text('Dark mode'))).brightness,
      Brightness.dark,
    );
    await _tap(tester, find.text('Speech and sound'));
    expect(state.sound, isFalse);
    await _tap(tester, find.text('Daily goal'));
    await _tap(tester, find.text('30 XP a day'));
    expect(state.goal, 30);
    expect(find.text('30 XP'), findsOneWidget);
    final restored = (await tester.runAsync(LearningState.load))!;
    addTearDown(restored.dispose);
    expect(restored.name, 'Ana');
    expect(restored.dark, isTrue);
    expect(restored.sound, isFalse);
    expect(restored.goal, 30);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _tap(tester, find.byTooltip('Settings'));
    await _tap(tester, find.text('Dark mode'));
    await _tap(tester, find.text('Speech and sound'));
    expect(state.dark, isFalse);
    expect(state.sound, isTrue);
    expect(state.goal, 30);
  });

  testWidgets('profile and calendar offer labeled Android touch targets', (
    tester,
  ) async {
    await _showProfile(tester, _learner());
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await tester.drag(find.byType(ProfileScreen), const Offset(0, -650));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  });

  testWidgets('achievement details distinguish real awards from progress', (
    tester,
  ) async {
    final state = _learner();
    await _showProfile(tester, state);
    await _tap(tester, find.text('First steps'));
    expect(find.text('Finish a lesson in Spanish.'), findsOneWidget);
    expect(find.text('0 of 1'), findsOneWidget);
    await _tap(tester, find.text('GOT IT'));
    await state.complete(
      state.currentLesson,
      correct: {state.currentLesson.items.first.id},
      missed: {},
      xp: 18,
    );
    await tester.pumpAndSettle();
    await _tap(tester, find.text('VIEW ALL'));
    expect(find.text('Earned'), findsOneWidget);
    expect(find.text('In progress'), findsOneWidget);
    await _tap(tester, find.text('First steps'));
    expect(find.text('Achievement earned'), findsOneWidget);
    await _tap(tester, find.text('GOT IT'));
    await _tap(tester, find.text('XP explorer'));
    expect(find.text('18 of 50'), findsOneWidget);
  });

  testWidgets('calendar reads each date, including the previous month', (
    tester,
  ) async {
    final today = DateUtils.dateOnly(DateTime.now());
    var date = DateTime(today.year, today.month, 0);
    final state = _learner(now: () => date);
    await state.completeRoleplay('station', xp: 13);
    date = today;
    await state.completeRoleplay('market', xp: 7);
    await _showProfile(tester, state);
    await tester.ensureVisible(find.text('Streak calendar'));
    await tester.pumpAndSettle();
    final strings = MaterialLocalizations.of(
      tester.element(find.text('Streak calendar')),
    );
    expect(find.text(strings.formatMonthYear(today)), findsOneWidget);
    expect(find.text('1 active day · 7 XP'), findsOneWidget);
    expect(find.text('7 XP'), findsOneWidget);
    await _tap(tester, find.byTooltip('Previous month'));
    final last = DateTime(today.year, today.month, 0);
    expect(find.text(strings.formatMonthYear(last)), findsOneWidget);
    expect(find.text('1 active day · 13 XP'), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel(strings.formatFullDate(last)));
    expect(find.text('13 XP'), findsOneWidget);
    final first = DateTime(last.year, last.month);
    await _tap(tester, find.bySemanticsLabel(strings.formatFullDate(first)));
    expect(find.text('0 XP'), findsOneWidget);
    await _tap(tester, find.byTooltip('Next month'));
    expect(find.text(strings.formatMonthYear(today)), findsOneWidget);
    expect(find.text('7 XP'), findsOneWidget);
  });

  testWidgets('completed milestones stay earned after the streak ends', (
    tester,
  ) async {
    var date = DateTime(2026, 3, 1);
    final state = _learner(now: () => date);
    final unit = state.course.units.first;
    for (final lesson in unit.lessons) {
      await state.complete(
        lesson,
        correct: {for (final phrase in lesson.items) phrase.id},
        missed: {},
        xp: 20,
      );
    }
    await state.complete(
      unit.lessons.first,
      correct: {for (final phrase in unit.lessons.first.items) phrase.id},
      missed: {},
      xp: 20,
      legendary: true,
    );
    await state.claimChest(unit.id);
    await state.completeRoleplay('cafe');
    date = DateTime(2026, 3, 7);
    await state.refreshDay();
    await _showProfile(tester, state);
    _expectStat(tester, 'Day streak', '0');
    await _tap(tester, find.text('VIEW ALL'));
    expect(find.text('In progress'), findsNothing);
    for (final name in [
      'First steps',
      'XP explorer',
      'Phrase finder',
      'Let’s talk',
      'Treasure hunt',
      'Legendary',
    ]) {
      expect(find.text(name), findsOneWidget);
    }
    await _tap(tester, find.text('Legendary'));
    expect(find.text('Achievement earned'), findsOneWidget);
  });

  testWidgets('privacy and licenses are reachable at large text sizes', (
    tester,
  ) async {
    final state = _learner();
    await state.configure(name: 'Alexandria de los Ángeles García', dark: true);
    await _showProfile(tester, state, textScale: 2);
    await _tap(tester, find.byTooltip('Settings'));
    await _tap(tester, find.text('Privacy'));
    expect(find.textContaining('on this device'), findsOneWidget);
    await _tap(tester, find.text('GOT IT'));
    await _tap(tester, find.text('About Senda'));
    expect(find.textContaining('independent'), findsOneWidget);
    await _tap(tester, find.text('GOT IT'));
    await _tap(tester, find.text('Open source licenses'));
    expect(find.byType(LicensePage), findsOneWidget);
  });
}

LearningState _learner({DateTime Function()? now}) {
  final state = LearningState.inMemory(now: now, courses: [_spanish]);
  addTearDown(state.dispose);
  return state;
}

Future<void> _showProfile(
  WidgetTester tester,
  LearningState state, {
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = const Size(1080, 2340);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ListenableBuilder(
      listenable: state,
      builder: (context, _) => MaterialApp(
        theme: sendaTheme(Brightness.light),
        darkTheme: sendaTheme(Brightness.dark),
        themeMode: state.dark ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: SafeArea(child: ProfileScreen(state: state)),
          bottomNavigationBar: const SizedBox(height: 76),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _expectStat(WidgetTester tester, String label, String value) {
  expect(tester.getSemantics(find.bySemanticsLabel(label)).value, value);
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}
