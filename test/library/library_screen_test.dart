import 'dart:convert';
import 'dart:ui' show LocaleStringAttribute, SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/library/episode.dart';
import 'package:senda/ui/kit.dart';

import 'fixtures.dart';

void main() {
  test('rejects ambiguous completion IDs and invalid zero-based questions', () {
    final lines = story['lines'] as List;
    final line = lines[1] as Map;
    final question = line['question'] as Map;
    for (final data in [
      [story, story],
      [
        {...story, 'level': 'C2'},
      ],
      [
        {...story, 'lines': []},
      ],
      [
        {
          ...story,
          'lines': [
            {...line, 'translation': ''},
          ],
        },
      ],
      for (final index in [-1, 3, 1.5])
        [
          {
            ...story,
            'lines': [
              {
                ...line,
                'question': {...question, 'answer': index},
              },
            ],
          },
        ],
    ]) {
      expect(
        () => Episode.parse(jsonEncode({'episodes': data})),
        throwsFormatException,
      );
    }
  });

  testWidgets('broken asset can be retried without leaving Stories', (
    tester,
  ) async {
    final bundle = LibraryBundle('{');
    await openLibrary(tester, bundle: bundle);
    expect(find.text('We couldn’t open the stories.'), findsOneWidget);
    bundle.source = null;
    await tapText(tester, 'Try again');
    expect(bundle.loads, 2);
    expect(find.text('El bolso azul'), findsOneWidget);
    expect(find.text('El tiempo'), findsNothing);
    expect(find.text('B1 · Intermediate'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Open library'), findsOneWidget);
  });

  testWidgets(
    'keyboard users can open a story, translate, advance and choose an answer',
    (tester) async {
      AudioHost(tester, immediate: true);
      await openLibrary(tester);
      Future<void> activate(String label, LogicalKeyboardKey key) async {
        final target = find.text(label);
        await tester.ensureVisible(target);
        Focus.of(tester.element(target)).requestFocus();
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }

      await activate('El bolso azul', LogicalKeyboardKey.enter);
      await activate('¿Qué buscas, Lía?', LogicalKeyboardKey.space);
      expect(find.text('What are you looking for, Lía?'), findsOneWidget);
      await activate('CONTINUE', LogicalKeyboardKey.enter);
      await activate('CONTINUE', LogicalKeyboardKey.space);
      await activate('Blue', LogicalKeyboardKey.enter);
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Blue'))
            .flagsCollection
            .isSelected,
        isTrue,
      );
      await activate('CHECK', LogicalKeyboardKey.enter);
      expect(find.text('Correct!'), findsOneWidget);
    },
  );

  testWidgets(
    'stories reveal a turn at a time, explain misses and award real XP',
    (tester) async {
      final host = AudioHost(tester, immediate: true);
      final state = await openLibrary(tester);
      expect(find.text('0 of 2 complete'), findsOneWidget);
      await tapText(tester, 'El bolso azul');
      expect(host.requests.single, {
        'text': '¿Qué buscas, Lía?',
        'locale': 'es-ES',
        'rate': 1.0,
      });
      expect(find.text('Mi bolso azul.'), findsNothing);
      expect(find.text('What are you looking for, Lía?'), findsNothing);
      final spanish = tester.getSemantics(
        find.bySemanticsLabel('¿Qué buscas, Lía?'),
      );
      expect(spanish.flagsCollection.isButton, isTrue);
      expect(spanish.hint, 'Show English translation');
      expect(
        (spanish.attributedLabel.attributes.single as LocaleStringAttribute)
            .locale
            .toLanguageTag(),
        'es-ES',
      );
      await tapText(tester, '¿Qué buscas, Lía?');
      expect(find.text('What are you looking for, Lía?'), findsOneWidget);
      await tapText(tester, '¿Qué buscas, Lía?');
      expect(find.text('What are you looking for, Lía?'), findsNothing);
      await tapIcon(tester, 'Play line 1 slowly');
      expect(host.requests.last['rate'], .7);
      await tapText(tester, 'CONTINUE');
      expect(find.text('Mi bolso azul.'), findsOneWidget);
      expect(find.text('¿Qué buscas, Lía?'), findsOneWidget);
      await tapIcon(tester, 'Replay line 1');
      expect(host.requests.last['text'], '¿Qué buscas, Lía?');
      expect(host.requests.last['rate'], 1.0);
      await tapText(tester, 'CONTINUE');
      expect(find.text('What color is the bag?'), findsOneWidget);
      final check = tester.getSemantics(find.bySemanticsLabel('Check'));
      expect(check.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
      await tapText(tester, 'Red');
      await tapText(tester, 'CHECK');
      expect(find.text('Correct answer'), findsOneWidget);
      expect(find.text('Blue'), findsNWidgets(2));
      expect(find.text('Azul means blue.'), findsOneWidget);
      expect(
        tester
            .widgetList<AnswerOption>(find.byType(AnswerOption))
            .every((a) => a.onTap == null),
        isTrue,
      );
      expect(state.xp, 0);
      await tapText(tester, 'CONTINUE');
      await tapText(tester, 'CONTINUE');
      await tapText(tester, 'Under the chair');
      await tapText(tester, 'CHECK');
      expect(find.text('Correct!'), findsOneWidget);
      expect(find.text('Debajo de means under.'), findsOneWidget);
      await tapText(tester, 'FINISH');
      expect(find.text('1 of 2 correct'), findsOneWidget);
      expect(find.text('+10 XP'), findsOneWidget);
      expect(state.completedRoleplays, {'library/story-01'});
      expect(state.todayXp, 10);
      expect(state.completed, isEmpty);
      expect(state.lessonsToday, 0);
      expect(state.isUnlocked(course.lessons.last), isFalse);
      await tapText(tester, 'DONE');
      expect(find.text('1 of 2 complete'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('reading twice does not award duplicate XP or invent a score', (
    tester,
  ) async {
    final host = AudioHost(tester);
    final state = await openLibrary(tester, sound: false);
    await tapText(tester, 'Un viaje en tren');
    await tapText(tester, 'FINISH');
    expect(find.textContaining('correct'), findsNothing);
    expect(find.text('+10 XP'), findsOneWidget);
    await tapText(tester, 'READ AGAIN');
    await tapText(tester, 'FINISH');
    expect(find.text('XP already earned'), findsOneWidget);
    expect(state.xp, 10);
    expect(state.completedRoleplays, {'library/story-02'});
    expect(host.requests, isEmpty);
    await tapText(tester, 'DONE');
    await tapText(tester, 'Un viaje en tren');
    await tapText(tester, 'FINISH');
    expect(state.xp, 10);
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'accessible story controls in ${brightness.name} at 360 × 780',
      (tester) async {
        AudioHost(tester, immediate: true);
        await openLibrary(tester, brightness: brightness, highContrast: true);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await tapText(tester, 'El bolso azul');
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        expect(find.bySemanticsLabel('Line 1 of 3'), findsOneWidget);
        await tapIcon(tester, 'Close story');
        expect(find.text('0 of 2 complete'), findsOneWidget);
      },
    );
  }
}
