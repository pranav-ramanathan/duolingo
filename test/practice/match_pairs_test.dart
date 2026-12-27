import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/practice/practice_screen.dart';
import 'package:senda/ui/kit.dart';
import 'package:senda/ui/src/depth_button.dart';

final _course = Course.fromJson(
  jsonDecode(File('assets/course/es.json').readAsStringSync()),
);

Future<void> _open(
  WidgetTester tester, {
  Iterable<Phrase> review = const [],
  Brightness brightness = Brightness.light,
  double scale = 1,
}) async {
  final state = LearningState.inMemory(courses: [_course]);
  addTearDown(state.dispose);
  if (review.isNotEmpty) {
    await state.complete(
      null,
      correct: review.map((p) => p.id).toSet(),
      missed: {},
      xp: 0,
    );
  }
  tester.view
    ..devicePixelRatio = 3
    ..physicalSize = const Size(1080, 2340)
    ..padding = FakeViewPadding(top: 72, bottom: 144)
    ..viewPadding = FakeViewPadding(top: 72, bottom: 144);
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
      home: Scaffold(
        body: SafeArea(child: PracticeScreen(state: state)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final match = find.text('Match Pairs');
  await tester.scrollUntilVisible(match, 200);
  await tester.pumpAndSettle();
  await tester.ensureVisible(match);
  await tester.pumpAndSettle();
  await tester.tap(match);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'Nunito',
    )..addFont(rootBundle.load('assets/fonts/Nunito-Variable.ttf'))).load();
  });

  testWidgets('the opening board fits the measured Android layout', (
    tester,
  ) async {
    await _open(tester);
    Rect pixels(Finder finder) {
      final rect = tester.getRect(finder);
      double px(double dp) =>
          (dp * tester.view.devicePixelRatio).roundToDouble();
      return Rect.fromLTRB(
        px(rect.left),
        px(rect.top),
        px(rect.right),
        px(rect.bottom),
      );
    }

    expect(
      pixels(find.byType(LessonProgress)),
      const Rect.fromLTWH(180, 156, 649, 45),
    );
    final tiles = find.byType(DepthButton);
    expect(tiles.hitTestable(), findsNWidgets(10));
    final positions = {
      for (final x in [45.0, 574.0])
        for (final y in [608.0, 856.0, 1104.0, 1352.0, 1600.0])
          Rect.fromLTWH(x, y, 461, 203),
    };
    expect({for (var i = 0; i < 10; i++) pixels(tiles.at(i))}, positions);
    expect(
      find.text('Your first tap starts the timer').hitTestable(),
      findsOneWidget,
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

    final coffee = _course.lessons.first.items.first;
    await tester.tap(find.text(coffee.target));
    await tester.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel('59 seconds left'), findsOneWidget);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel(coffee.target))
          .flagsCollection
          .isSelected,
      isTrue,
    );
    await tester.tap(find.text(coffee.english));
    await tester.pump();
    expect(find.text('1 of 5 pairs  ·  2 XP'), findsOneWidget);
    expect({for (var i = 0; i < 10; i++) pixels(tiles.at(i))}, positions);
    await tester.tap(find.byTooltip('Close challenge'));
    await tester.pumpAndSettle();
  });

  testWidgets('long phrases scroll between the timer and feedback at 200%', (
    tester,
  ) async {
    final review = _course.lessons.reversed.take(2).expand((l) => l.items);
    await _open(tester, review: review, brightness: Brightness.dark, scale: 2);
    final firstBoard = review
        .where((p) => find.text(p.target).evaluate().isNotEmpty)
        .toList();
    expect(firstBoard, hasLength(5));
    expect(
      find.byType(DepthButton).hitTestable().evaluate().length,
      lessThan(10),
    );
    for (final phrase in firstBoard) {
      for (final label in [phrase.english, phrase.target]) {
        final text = find.text(label);
        await tester.ensureVisible(text);
        await tester.pump();
        expect(text.hitTestable(), findsOneWidget);
        expect(find.text('1:00').hitTestable(), findsOneWidget);
        await tester.tap(text);
        await tester.pump();
      }
    }
    expect(find.text('5 in a row').hitTestable(), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Tap the matching pairs').hitTestable(), findsOneWidget);
    expect(find.text('5 of 10 pairs  ·  10 XP').hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip('Close challenge'));
    await tester.pumpAndSettle();
  });
}
