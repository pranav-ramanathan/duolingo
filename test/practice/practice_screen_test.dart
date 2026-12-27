import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/lesson/lesson_screen.dart';
import 'package:senda/practice/practice_screen.dart';
import 'package:senda/ui/kit.dart';

const _items = [
  Phrase(id: 'es/0/0/0', target: 'Café', english: 'Coffee', tip: 'A drink'),
  Phrase(id: 'es/0/0/1', target: 'Pan', english: 'Bread', tip: 'A food'),
  Phrase(id: 'es/0/0/2', target: 'Agua', english: 'Water', tip: 'A liquid'),
];

const _course = Course(
  code: 'es',
  name: 'Spanish',
  locale: 'es-ES',
  units: [
    CourseUnit(
      id: 'es/0',
      title: 'At a café',
      guide: 'Order in Spanish.',
      lessons: [
        Lesson(id: 'es/0/0', title: 'Drinks', items: _items),
        Lesson(
          id: 'es/0/1',
          title: 'Dessert',
          items: [
            Phrase(
              id: 'es/0/1/0',
              target: 'Helado',
              english: 'Ice cream',
              tip: 'Cold',
            ),
          ],
        ),
      ],
    ),
  ],
);

Future<void> _show(
  WidgetTester tester,
  LearningState state, {
  Brightness brightness = Brightness.light,
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = const Size(1080, 2340);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: sendaTheme(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          padding: const EdgeInsets.only(top: 24, bottom: 24),
          textScaler: TextScaler.linear(scale),
          disableAnimations: true,
        ),
        child: child!,
      ),
      home: Scaffold(
        bottomNavigationBar: const SizedBox(height: 88),
        body: SafeArea(child: PracticeScreen(state: state)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label);
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      target,
      220,
      scrollable: find.byType(Scrollable).first,
    );
  }
  if (target.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('a new learner can practice in ${brightness.name} mode', (
      tester,
    ) async {
      final state = LearningState.inMemory(courses: [_course]);
      addTearDown(state.dispose);
      await _show(tester, state, brightness: brightness);
      expect(find.text('Practice'), findsOneWidget);
      expect(find.text('Personalized review'), findsOneWidget);
      for (final label in [
        'Speak',
        'Listen',
        'Mistakes',
        'Words',
        'Match Pairs',
      ]) {
        expect(find.text(label).hitTestable(), findsOneWidget);
      }
      await _tap(tester, 'Mistakes');
      expect(find.text('No mistakes to review'), findsOneWidget);
      expect(find.text('Café'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _tap(tester, 'Words');
      expect(find.text('Starter set'), findsOneWidget);
      expect(find.text('Café'), findsOneWidget);
      expect(find.text('Helado'), findsNothing);
      expect(state.learnedWords, isEmpty);
      expect(state.completed, isEmpty);
    });
  }

  testWidgets('only the actual missed phrases enter a mistakes session', (
    tester,
  ) async {
    final state = LearningState.inMemory(courses: [_course]);
    addTearDown(state.dispose);
    await state.complete(
      null,
      correct: {_items[0].id},
      missed: {_items[1].id},
      xp: 1,
    );
    await _show(tester, state);
    await _tap(tester, 'Mistakes');
    expect(find.text('Pan'), findsOneWidget);
    expect(find.text('Bread'), findsOneWidget);
    expect(find.text('Café'), findsNothing);
    await _tap(tester, 'START +10 XP');
    final session = tester.widget<LessonScreen>(find.byType(LessonScreen));
    expect(session.mode, LessonMode.mistakes);
    expect(session.items!.map((item) => item.id), [_items[1].id]);
    await _tap(tester, 'Pan');
    await _tap(tester, 'CHECK');
    await _tap(tester, 'CONTINUE');
    expect(state.xp, 11);
    expect(state.mistakes, isEmpty);
    expect(state.completed, isEmpty);
    await _tap(tester, 'CONTINUE');
    expect(find.text('No mistakes to review'), findsOneWidget);
  });

  testWidgets('search either language, play a phrase and flip filtered cards', (
    tester,
  ) async {
    final state = LearningState.inMemory(courses: [_course]);
    addTearDown(state.dispose);
    await state.complete(
      null,
      correct: {_items[0].id, _items[2].id},
      missed: {_items[1].id},
      xp: 2,
    );
    const channel = MethodChannel('dev.pranavr.senda/speech');
    final calls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'speak' ? true : null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await _show(tester, state);
    await _tap(tester, 'Words');
    expect(find.text('Pan'), findsNothing);
    await tester.tap(find.byTooltip('Search words'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'wAter');
    await tester.pumpAndSettle();
    expect(find.text('Agua'), findsOneWidget);
    expect(find.text('Café'), findsNothing);
    await tester.enterText(find.byType(TextField), 'cafe');
    await tester.pumpAndSettle();
    expect(find.text('Café'), findsOneWidget);
    expect(find.text('Agua'), findsNothing);
    await tester.tap(find.byTooltip('Play Café'));
    await tester.pumpAndSettle();
    final request = calls.singleWhere((call) => call.method == 'speak');
    expect(request.arguments, {'text': 'Café', 'locale': 'es-ES', 'rate': 1.0});
    await _tap(tester, 'FLASHCARDS');
    expect(find.text('1 of 1'), findsOneWidget);
    expect(find.text('Coffee'), findsNothing);
    await _tap(tester, 'Café');
    expect(find.text('Coffee'), findsOneWidget);
    await _tap(tester, 'DONE');
    expect(state.xp, 2);
    expect(state.completed, isEmpty);
  });

  testWidgets(
    'matching records a streak, XP and mistakes without path progress',
    (tester) async {
      final state = LearningState.inMemory(courses: [_course]);
      addTearDown(state.dispose);
      await _show(tester, state);
      await _tap(tester, 'Match Pairs');
      await _tap(tester, 'Café');
      await _tap(tester, 'Coffee');
      expect(find.text('1 in a row'), findsOneWidget);
      await _tap(tester, 'Pan');
      await _tap(tester, 'Water');
      expect(find.text('Try again'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await _tap(tester, 'Bread');
      await _tap(tester, 'Pan');
      await _tap(tester, 'Water');
      await _tap(tester, 'Agua');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Round complete!'), findsOneWidget);
      expect(find.text('2 in a row'), findsOneWidget);
      expect(state.mistakes, {_items[1].id});
      expect(state.xp, 6);
      expect(state.completed, isEmpty);
      expect(state.isUnlocked(_course.lessons.last), isFalse);
      expect(state.lessonsToday, 0);
      await _tap(tester, 'REVIEW MISTAKES');
      final review = tester.widget<LessonScreen>(find.byType(LessonScreen));
      expect(review.mode, LessonMode.mistakes);
      expect(review.items!.map((item) => item.id), [_items[1].id]);
    },
  );

  for (final mode in {
    'START +10 XP': LessonMode.review,
    'Listen': LessonMode.listening,
    'Speak': LessonMode.speaking,
    'Timed practice': LessonMode.timed,
    'Unlimited practice': LessonMode.review,
  }.entries) {
    testWidgets('${mode.key} opens an unlocked starter set without progress', (
      tester,
    ) async {
      final state = LearningState.inMemory(courses: [_course]);
      addTearDown(state.dispose);
      await _show(tester, state);
      await _tap(tester, mode.key);
      final session = tester.widget<LessonScreen>(find.byType(LessonScreen));
      expect(session.mode, mode.value);
      expect(session.lesson, isNull);
      expect(session.items, unorderedEquals(_items));
      expect(state.completed, isEmpty);
    });
  }

  testWidgets('review puts missed phrases first and omits unseen ones', (
    tester,
  ) async {
    final state = LearningState.inMemory(courses: [_course]);
    addTearDown(state.dispose);
    await state.complete(
      null,
      correct: {_items[0].id},
      missed: {_items[1].id},
      xp: 3,
    );
    await _show(tester, state);
    await _tap(tester, 'START +10 XP');
    final session = tester.widget<LessonScreen>(find.byType(LessonScreen));
    expect(session.mode, LessonMode.review);
    expect(session.items, [_items[1], _items[0]]);
    expect(session.lesson, isNull);
  });

  testWidgets(
    'word search handles empty results, clearing and unavailable audio',
    (tester) async {
      final state = LearningState.inMemory(courses: [_course]);
      addTearDown(state.dispose);
      await _show(tester, state);
      await _tap(tester, 'Words');
      const audio = MethodChannel('dev.pranavr.senda/speech');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(audio, (call) async => false);
      addTearDown(() => messenger.setMockMethodCallHandler(audio, null));
      await tester.tap(find.byTooltip('Search words'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'missing');
      await tester.pumpAndSettle();
      expect(find.text('No matching words'), findsOneWidget);
      expect(find.text('START +10 XP'), findsNothing);
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Play Café'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Couldn’t play audio'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'bread');
      await tester.pumpAndSettle();
      await _tap(tester, 'START +10 XP');
      final session = tester.widget<LessonScreen>(find.byType(LessonScreen));
      expect(session.mode, LessonMode.words);
      expect(session.items, [_items[1]]);
      expect(session.lesson, isNull);
    },
  );

  testWidgets(
    'the first tap starts the clock and expiry only credits matched pairs',
    (tester) async {
      final state = LearningState.inMemory(courses: [_course]);
      addTearDown(state.dispose);
      await _show(tester, state, brightness: Brightness.dark);
      await _tap(tester, 'Match Pairs');
      await tester.pump(const Duration(seconds: 62));
      expect(find.text('1:00'), findsOneWidget);
      await _tap(tester, 'Café');
      await _tap(tester, 'Coffee');
      await tester.pump(const Duration(seconds: 62));
      await tester.pumpAndSettle();
      expect(find.text('Time’s up!'), findsOneWidget);
      expect(find.text('+2 XP'), findsOneWidget);
      expect(state.xp, 2);
      expect(state.learnedWords, [_items.first]);
      expect(state.mistakes, isEmpty);
      await _tap(tester, 'PLAY AGAIN');
      expect(find.text('1:00'), findsOneWidget);
      expect(find.text('0 of 3 pairs  ·  0 XP'), findsOneWidget);
      await _tap(tester, 'Pan');
      await tester.tap(find.byTooltip('Close challenge'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 65));
      expect(state.xp, 2);
      expect(state.mistakes, isEmpty);
      expect(state.completed, isEmpty);
    },
  );

  testWidgets('large text can reach the collection without overflowing', (
    tester,
  ) async {
    final state = LearningState.inMemory(courses: [_course]);
    addTearDown(state.dispose);
    await _show(tester, state, brightness: Brightness.dark, scale: 2);
    await _tap(tester, 'Words');
    expect(find.text('Starter set'), findsOneWidget);
    await tester.tap(find.byTooltip('Flashcards'));
    await tester.pumpAndSettle();
    await _tap(tester, 'Café');
    expect(find.text('Coffee'), findsOneWidget);
    await _tap(tester, 'NEXT');
    expect(find.text('Pan'), findsOneWidget);
    expect(find.text('Bread'), findsNothing);
    await tester.tap(find.byTooltip('Previous card'));
    await tester.pumpAndSettle();
    expect(find.text('Café'), findsOneWidget);
  });

  testWidgets('sorting words also orders the flashcards', (tester) async {
    final state = LearningState.inMemory(courses: [_course]);
    addTearDown(state.dispose);
    await _show(tester, state);
    await _tap(tester, 'Words');
    await _tap(tester, 'SORT');
    await _tap(tester, 'A to Z');
    expect(
      tester.getTopLeft(find.text('Agua')).dy,
      lessThan(tester.getTopLeft(find.text('Café')).dy),
    );
    await _tap(tester, 'FLASHCARDS');
    expect(find.text('Agua'), findsOneWidget);
    expect(find.text('Water'), findsNothing);
    await _tap(tester, 'Agua');
    expect(find.text('Water'), findsOneWidget);
  });

  testWidgets('recall checks typed and spoken Spanish with replay and retry', (
    tester,
  ) async {
    final state = LearningState.inMemory(courses: [_course]);
    addTearDown(state.dispose);
    const channel = MethodChannel('dev.pranavr.senda/speech');
    final calls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'listen' => 'Café',
        'speak' => true,
        _ => null,
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await _show(tester, state);
    await _tap(tester, 'Words');
    await _tap(tester, 'FLASHCARDS');
    await _tap(tester, 'Try recall');
    expect(find.text('Coffee'), findsOneWidget);
    expect(find.text('Café'), findsNothing);
    await tester.enterText(find.byType(TextField), 'Leche');
    await tester.pumpAndSettle();
    await _tap(tester, 'CHECK');
    expect(find.text('Café'), findsOneWidget);
    await tester.tap(find.byTooltip('Play Café'));
    await tester.pumpAndSettle();
    expect(
      calls.singleWhere((call) => call.method == 'speak').arguments['text'],
      'Café',
    );
    await _tap(tester, 'TRY AGAIN');
    expect(find.text('Café'), findsNothing);
    await tester.tap(find.byTooltip('Speak answer'));
    await tester.pumpAndSettle();
    expect(
      calls.singleWhere((call) => call.method == 'listen').arguments['locale'],
      'es-ES',
    );
    await _tap(tester, 'CHECK');
    expect(find.text('Correct!'), findsOneWidget);
    await _tap(tester, 'NEXT');
    expect(find.text('Bread'), findsOneWidget);
    expect(state.completed, isEmpty);
    expect(state.xp, 0);
  });

  testWidgets('backgrounding cancels recall speech and preserves the draft', (
    tester,
  ) async {
    final state = LearningState.inMemory(courses: [_course]);
    addTearDown(state.dispose);
    const channel = MethodChannel('dev.pranavr.senda/speech');
    final messenger = tester.binding.defaultBinaryMessenger;
    final response = Completer<String?>();
    var stops = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'listen') return response.future;
      if (call.method == 'stop') stops++;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await _show(tester, state);
    await _tap(tester, 'Words');
    await _tap(tester, 'FLASHCARDS');
    await _tap(tester, 'Try recall');
    await tester.enterText(find.byType(TextField), 'Café');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Speak answer'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Stop listening'), findsOneWidget);
    for (final lifecycle in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(lifecycle);
    }
    await tester.pumpAndSettle();
    expect(stops, 1);
    expect(find.byTooltip('Speak answer'), findsOneWidget);
    response.complete('Pan');
    await tester.pumpAndSettle();
    expect(find.text('Café'), findsOneWidget);
    await _tap(tester, 'CHECK');
    expect(find.text('Correct!'), findsOneWidget);
    expect(state.xp, 0);
  });

  testWidgets('recall with no microphone falls back to typing', (tester) async {
    final state = LearningState.inMemory(courses: [_course]);
    addTearDown(state.dispose);
    const channel = MethodChannel('dev.pranavr.senda/speech');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await _show(tester, state, brightness: Brightness.dark);
    await _tap(tester, 'Words');
    await _tap(tester, 'FLASHCARDS');
    await _tap(tester, 'Try recall');
    await tester.tap(find.byTooltip('Speak answer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Type your answer'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'cafe');
    await tester.pumpAndSettle();
    await _tap(tester, 'CHECK');
    expect(find.text('Watch the accents'), findsOneWidget);
    await _tap(tester, 'Back to cards');
    expect(find.text('Café'), findsOneWidget);
  });

  testWidgets(
    'switching apps pauses matching and each finished round pays once',
    (tester) async {
      final state = LearningState.inMemory(courses: [_course]);
      addTearDown(state.dispose);
      await _show(tester, state);
      await _tap(tester, 'Match Pairs');
      await _tap(tester, 'Bread');
      await _tap(tester, 'Pan');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 65));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('1 in a row'), findsOneWidget);
      expect(state.xp, 0);
      await _tap(tester, 'Coffee');
      await _tap(tester, 'Café');
      await _tap(tester, 'Water');
      await _tap(tester, 'Agua');
      await tester.pump(const Duration(minutes: 2));
      expect(state.xp, 6);
      expect(state.learnedWords, unorderedEquals(_items));
      expect(state.mistakes, isEmpty);
      expect(state.lessonsToday, 0);
      await _tap(tester, 'PLAY AGAIN');
      await _tap(tester, 'Café');
      await tester.pump(const Duration(seconds: 65));
      await tester.pumpAndSettle();
      expect(find.text('+0 XP'), findsOneWidget);
      expect(state.xp, 6);
      expect(state.completed, isEmpty);
      expect(state.mistakes, isEmpty);
    },
  );

  testWidgets(
    'unlimited review offers another round after a finish, never on exit',
    (tester) async {
      final state = LearningState.inMemory(courses: [_course]);
      addTearDown(state.dispose);
      await state.complete(null, correct: {_items[1].id}, missed: {}, xp: 1);
      await _show(tester, state);
      await _tap(tester, 'Unlimited practice');
      await _tap(tester, 'Pan');
      await _tap(tester, 'CHECK');
      await _tap(tester, 'CONTINUE');
      expect(state.xp, 11);
      await _tap(tester, 'CONTINUE');
      await _tap(tester, 'ANOTHER ROUND');
      expect(find.byType(LessonScreen), findsOneWidget);
      expect(find.text('Pan'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, 'END LESSON');
      expect(find.text('ANOTHER ROUND'), findsNothing);
      expect(find.byType(PracticeScreen), findsOneWidget);
      expect(state.xp, 11);
      expect(state.completed, isEmpty);
    },
  );
}
