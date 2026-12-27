import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/ui/kit.dart';

Future<void> tap(WidgetTester tester, String label) async {
  final finder = find.text(label);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> answer(
  WidgetTester tester,
  Course course, {
  bool correct = true,
}) async {
  final choices = tester
      .widgetList<AnswerOption>(find.byType(AnswerOption))
      .map((o) => o.label)
      .toList();
  final onScreen = tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => t.data)
      .toSet();
  final phrase = course.lessons
      .expand((l) => l.items)
      .singleWhere(
        (p) => onScreen.contains(p.target) && onScreen.contains(p.english),
      );
  final expected = choices.contains(phrase.target)
      ? phrase.target
      : phrase.english;
  await tap(
    tester,
    correct ? expected : choices.firstWhere((s) => s != expected),
  );
  await tap(tester, 'CHECK');
  expect(find.text(correct ? 'That’s right!' : 'Not quite'), findsOneWidget);
  expect(find.text(phrase.target), findsOneWidget);
  expect(find.text(phrase.english), findsOneWidget);
  expect(find.text(phrase.tip), findsOneWidget);
  await tap(
    tester,
    find.text('CONTINUE').evaluate().isEmpty ? 'SEE RESULT' : 'CONTINUE',
  );
}
