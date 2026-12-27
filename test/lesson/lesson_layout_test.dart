import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/lesson/lesson_screen.dart';
import 'package:senda/ui/kit.dart';

const _bars = FakeViewPadding(top: 72, bottom: 144);
const _keyboard = 330.0;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final course = Course.fromJson(
    jsonDecode(File('assets/course/es.json').readAsStringSync()),
  );
  final phrases = course.lessons.expand((lesson) => lesson.items);

  setUpAll(() async {
    await (FontLoader(
      'Nunito',
    )..addFont(rootBundle.load('assets/fonts/Nunito-Variable.ttf'))).load();
  });

  Future<void> open(
    WidgetTester tester,
    Phrase phrase, {
    LessonMode mode = LessonMode.review,
    double scale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    final state = LearningState.inMemory(courses: [course]);
    await state.configure(sound: false);
    addTearDown(state.dispose);
    tester.view
      ..devicePixelRatio = 3
      ..physicalSize = const Size(1080, 2340)
      ..viewPadding = _bars
      ..padding = _bars;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: sendaTheme(brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: LessonScreen(
          key: ValueKey(phrase.id),
          state: state,
          mode: mode,
          items: [phrase],
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    expect(finder.hitTestable(), findsOneWidget);
  }

  void expectTarget(WidgetTester tester, Finder finder, {double bottom = 732}) {
    final rect = tester.getRect(finder);
    expect(rect.width, greaterThanOrEqualTo(48), reason: '$finder');
    expect(rect.height, greaterThanOrEqualTo(48), reason: '$finder');
    expect(rect.left, greaterThanOrEqualTo(0), reason: '$finder');
    expect(rect.right, lessThanOrEqualTo(360), reason: '$finder');
    expect(rect.top, greaterThanOrEqualTo(24), reason: '$finder');
    expect(rect.bottom, lessThanOrEqualTo(bottom), reason: '$finder');
    expect(finder.hitTestable(), findsOneWidget);
  }

  testWidgets('a long correction and both sheets stay above a closing IME', (
    tester,
  ) async {
    final phrase = phrases.firstWhere(
      (p) => p.target.startsWith('Mientras yo sujetaba'),
    );
    await open(tester, phrase, scale: 2, brightness: Brightness.dark);
    await tester.tap(find.byTooltip('Use keyboard'));
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    await reveal(tester, field);
    await tester.enterText(field, 'Otro resultado');
    tester.view
      ..padding = const FakeViewPadding(top: 72)
      ..viewInsets = const FakeViewPadding(bottom: _keyboard * 3);
    await tester.pumpAndSettle();

    const bottom = 780 - _keyboard;
    final check = find.widgetWithText(ActionButton, 'CHECK');
    expectTarget(tester, check, bottom: bottom);
    final lastKey = find.widgetWithText(WordTile, 'ü');
    await reveal(tester, lastKey);
    expectTarget(tester, lastKey, bottom: bottom);

    await tester.tap(find.byTooltip('Exit lesson'));
    await tester.pumpAndSettle();
    final leave = find.widgetWithText(ActionButton, 'END LESSON');
    await reveal(tester, leave);
    expectTarget(tester, leave, bottom: bottom);
    await tester.tap(find.text('KEEP LEARNING'));
    await tester.pumpAndSettle();

    await tester.tap(check);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).readOnly, isTrue);
    final next = find.widgetWithText(ActionButton, 'CONTINUE');
    expectTarget(tester, next, bottom: bottom);
    await reveal(tester, find.text(phrase.target, findRichText: true));
    final explain = find.text('EXPLAIN MY ANSWER');
    await reveal(tester, explain);
    expect(
      tester.getBottomRight(explain).dy,
      lessThanOrEqualTo(tester.getTopLeft(next).dy),
    );
    await tester.tap(explain);
    await tester.pumpAndSettle();
    expectTarget(
      tester,
      find.ancestor(
        of: find.byTooltip('Close explanation'),
        matching: find.byType(IconButton),
      ),
      bottom: bottom,
    );
    await reveal(tester, find.text(phrase.tip));
    final gotIt = find.widgetWithText(ActionButton, 'GOT IT');
    await reveal(tester, gotIt);
    expectTarget(tester, gotIt, bottom: bottom);
    await tester.tap(gotIt);
    await tester.pumpAndSettle();
    expect(explain.hitTestable(), findsOneWidget);
    expectTarget(tester, next, bottom: bottom);
    tester.view
      ..padding = _bars
      ..resetViewInsets();
    await tester.pumpAndSettle();
    expectTarget(tester, next);
  });
}
