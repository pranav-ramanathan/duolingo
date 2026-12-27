import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late LibraryBundle bundle;

  setUpAll(() async {
    // Decode the real asset outside the widget test's fake clock.
    bundle = LibraryBundle(
      await rootBundle.loadString('assets/library/es.json'),
    );
    for (final key in [
      'assets/course/es.json',
      'assets/conversations/es.json',
    ]) {
      bundle.otherAssets[key] = await rootBundle.loadString(key);
    }
    final font = FontLoader('Nunito')
      ..addFont(rootBundle.load('assets/fonts/Nunito-Variable.ttf'));
    await font.load();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<LearningState> launch(
    WidgetTester tester, {
    bool dark = false,
    double scale = 1,
  }) async {
    final state = await LearningState.load(bundle: bundle);
    if (dark) await state.configure(dark: true);
    tester.view
      ..devicePixelRatio = 3
      ..physicalSize = const Size(1080, 2340)
      ..viewPadding = const FakeViewPadding(top: 72, bottom: 144)
      ..padding = const FakeViewPadding(top: 72, bottom: 144);
    addTearDown(tester.view.reset);
    tester.platformDispatcher
      ..textScaleFactorTestValue = scale
      ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
        highContrast: true,
      );
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: bundle,
        child: SendaApp(load: () async => state),
      ),
    );
    await tester.pumpAndSettle();
    return state;
  }

  Future<void> answerStoryQuestions(WidgetTester tester) async {
    for (final (turns, answer) in [
      (2, 'Her train leaves soon.'),
      (3, 'It has a white star.'),
      (5, 'Under Ana'),
    ]) {
      for (var i = 0; i < turns; i++) {
        await tapText(tester, 'CONTINUE');
      }
      await tapText(tester, answer);
      await tapText(tester, 'CHECK');
      expect(find.text('Correct!'), findsOneWidget);
    }
  }

  testWidgets(
    'Practice opens a story and preserves course progress on restart',
    (tester) async {
      final state = await launch(tester);
      final host = AudioHost(tester, immediate: true);
      await tapText(tester, 'GET STARTED');
      await tapText(tester, '20 XP a day');
      await tapText(tester, 'START LEARNING');
      expect(state.course.units, hasLength(36));
      final first = state.currentLesson;
      await state.complete(
        first,
        correct: {first.items.first.id},
        missed: {},
        xp: 10,
      );
      final next = state.currentLesson.id;
      await tapIcon(tester, 'Practice');
      for (final label in ['Stories', 'Radio', 'Listen']) {
        final button = find.bySemanticsLabel(label);
        expect(button.hitTestable(), findsOneWidget);
        expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(48));
        expect(tester.getSemantics(button).flagsCollection.isButton, isTrue);
      }
      expect(
        tester.getBottomLeft(find.bySemanticsLabel('Match Pairs')).dy,
        lessThan(tester.getTopLeft(find.byTooltip('Practice')).dy),
      );
      await tapText(tester, 'Stories');
      expect(find.text('0 of 12 complete'), findsOneWidget);
      expect(find.text('¿Dónde estoy?'), findsNothing);
      await tapText(tester, 'La maleta azul');
      expect(
        host.requests.single['text'],
        'Ana, el tren sale en cinco minutos.',
      );
      await tapIcon(tester, 'Play line 1 slowly');
      expect(host.requests.last['rate'], .7);
      await answerStoryQuestions(tester);
      expect(state.xp, 10);
      await tapText(tester, 'FINISH');
      expect(find.text('3 of 3 correct'), findsOneWidget);
      expect(find.text('+10 XP'), findsOneWidget);
      await tapText(tester, 'DONE');
      expect(find.text('1 of 12 complete'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Practice'), findsOneWidget);

      await tapIcon(tester, 'Talk');
      expect(find.text('0/36 done'), findsOneWidget);
      await tapIcon(tester, 'Profile');
      await tapText(tester, 'VIEW ALL');
      await tapText(tester, 'Let’s talk');
      expect(find.text('0 of 1'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await (await SharedPreferences.getInstance()).reload();
      final restored = await launch(tester);
      expect(restored.completedRoleplays, {'library/story-01'});
      await tapIcon(tester, 'Practice');
      await tapText(tester, 'Stories');
      expect(find.text('1 of 12 complete'), findsOneWidget);
      await tapText(tester, 'La maleta azul');
      await answerStoryQuestions(tester);
      await tapText(tester, 'FINISH');
      expect(find.text('XP already earned'), findsOneWidget);
      expect(restored.todayXp, 20);
      expect(restored.goalProgress, 1);
      expect(restored.onboarded, isTrue);
      expect(restored.currentLesson.id, next);
      expect(restored.completed, {first.id});
      expect(restored.lessonsToday, 1);
      expect(restored.learnedWords.single.id, first.items.first.id);
    },
  );

  testWidgets(
    'Radio at 200% text hides the script and stops for all three quizzes',
    (tester) async {
      final state = await launch(tester, dark: true, scale: 2);
      final host = AudioHost(tester);
      await tapText(tester, 'TRY SPANISH');
      await tapIcon(tester, 'Practice');
      await tapText(tester, 'Radio');
      expect(find.text('Listen in Spanish'), findsOneWidget);
      expect(find.text('La maleta azul'), findsNothing);
      await tapText(tester, '¿Dónde estoy?');
      const opening = '¡Hola, soy Mara! ¿Jugamos a adivinar dónde estoy?';
      expect(host.requests.single['text'], opening);
      expect(find.text(opening), findsNothing);
      await tapText(tester, '1×');
      await host.complete(tester, 0, false);
      var spoken = 1;
      for (final (lines, answer) in [
        (3, 'Right'),
        (2, 'A fountain'),
        (4, 'She can see her from home.'),
      ]) {
        for (var i = 0; i < lines; i++) {
          expect(host.requests[spoken]['rate'], .7);
          expect(
            find.text(host.requests[spoken]['text'] as String),
            findsNothing,
          );
          await host.complete(tester, spoken++);
        }
        expect(host.requests, hasLength(spoken));
        await tapText(tester, answer);
        await tapText(tester, 'CHECK');
        expect(find.text('Correct!'), findsOneWidget);
        if (find.text('CONTINUE').evaluate().isNotEmpty) {
          await tapText(tester, 'CONTINUE');
        }
      }
      expect(state.xp, 0);
      await tapText(tester, 'FINISH');
      expect(find.text('3 of 3 correct'), findsOneWidget);
      await tapText(tester, 'DONE');
      expect(find.text('1 of 12 complete'), findsOneWidget);
      expect(state.completedRoleplays, {'library/radio-01'});
      expect(state.todayXp, 10);
      expect(state.lessonsToday, 0);
      expect(state.completed, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}
