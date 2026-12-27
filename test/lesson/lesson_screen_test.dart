import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/lesson/lesson_screen.dart';
import 'package:senda/ui/kit.dart';

const _channel = MethodChannel('dev.pranavr.senda/speech');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final spanish = Course.fromJson(
    jsonDecode(File('assets/course/es.json').readAsStringSync()),
  );
  final lesson = spanish.lessons.first;
  late LearningState state;
  late List<MethodCall> calls;

  setUpAll(() async {
    final font = File('assets/fonts/Nunito-Variable.ttf').readAsBytesSync();
    await (FontLoader(
      'Nunito',
    )..addFont(Future.value(ByteData.sublistView(font)))).load();
  });

  setUp(() {
    calls = [];
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      if (call.method == 'listen') return 'Sin azúcar';
      if (call.method == 'speak') return true;
      return null;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(_channel, null));

  Future<void> open(
    WidgetTester tester, {
    LessonMode mode = LessonMode.normal,
    List<Phrase>? items,
    Course? course,
    double scale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    state = LearningState.inMemory(courses: [course ?? spanish]);
    tester.view
      ..devicePixelRatio = 3
      ..physicalSize = const Size(1080, 2340)
      ..padding = FakeViewPadding(top: 96, bottom: 120);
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
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => LessonScreen(
                    state: state,
                    mode: mode,
                    items: items,
                    lesson:
                        mode == LessonMode.normal ||
                            mode == LessonMode.legendary
                        ? state.currentLesson
                        : null,
                  ),
                ),
              ),
              child: const Text('Start'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final finder = find.text(label).hitTestable();
    expect(finder, findsOneWidget, reason: 'Expected an accessible "$label"');
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> accept(WidgetTester tester) async {
    await tap(tester, 'CHECK');
    await tap(tester, 'CONTINUE');
  }

  testWidgets(
    'the first café lesson teaches all five prompts, reviews a miss and saves once',
    (tester) async {
      await open(tester);
      expect(find.text('Un café, por favor.'), findsOneWidget);
      expect(
        tester.widget<ActionButton>(find.byType(ActionButton)).onPressed,
        isNull,
      );
      final choices = tester.widgetList<AnswerOption>(
        find.byType(AnswerOption),
      );
      await tap(
        tester,
        choices.firstWhere((o) => o.label != 'A coffee, please.').label,
      );
      await tap(tester, 'CHECK');
      expect(find.text('A coffee, please.'), findsWidgets);
      await tap(tester, 'EXPLAIN MY ANSWER');
      expect(find.text(lesson.items.first.tip), findsOneWidget);
      await tap(tester, 'GOT IT');
      await tap(tester, 'CONTINUE');

      await tap(tester, 'días');
      await tap(tester, 'días');
      await tap(tester, 'Buenos');
      await tap(tester, 'días');
      expect(find.text('NEW WORD'), findsOneWidget);
      expect(find.text('¡Buenos días!'), findsNothing);
      await tap(tester, 'CHECK');
      expect(find.text('¡Buenos días!'), findsOneWidget);
      await tap(tester, 'CONTINUE');

      expect(find.text('Tap what you hear'), findsOneWidget);
      await tester.tap(find.byTooltip('Play slowly'));
      await tester.pumpAndSettle();
      expect(calls.last.arguments, {
        'locale': 'es-ES',
        'text': 'Con leche.',
        'rate': 0.65,
      });
      await tap(tester, 'Con');
      await tap(tester, 'leche');
      await accept(tester);

      await tap(tester, 'TAP TO SPEAK');
      expect(find.text('Sin azúcar'), findsOneWidget);
      await accept(tester);

      await tester.enterText(find.byType(TextField), 'gracias');
      await tester.pumpAndSettle();
      await accept(tester);
      expect(state.xp, 0);
      expect(find.text('PREVIOUS MISTAKE'), findsOneWidget);
      expect(find.text('NEW WORD'), findsNothing);
      await tap(tester, 'A coffee, please.');
      await tap(tester, 'CHECK');
      await tester.tap(find.text('CONTINUE'));
      await tester.tap(find.text('CONTINUE'));
      await tester.pumpAndSettle();
      expect(find.text('80%'), findsOneWidget);
      expect(state.completed, {lesson.id});
      expect(state.lessonsToday, 1);
      expect(state.perfectToday, 0);
      expect(state.streak, 1);
      expect(state.mistakes, {lesson.items.first.id});
      final earned = state.xp;
      expect(earned, greaterThan(0));
      await tap(tester, 'CONTINUE');
      expect(find.text('Start'), findsOneWidget);
      expect(state.xp, earned);
    },
  );

  testWidgets(
    'explaining a toast choice corrects the whole phrase and shows only English answers',
    (tester) async {
      final coffee = lesson.items.first;
      final toast = spanish.lessons[1].items.first;
      final course = Course(
        code: 'es',
        name: 'Spanish',
        locale: 'es-ES',
        units: [
          CourseUnit(
            id: 'es/0',
            title: 'Café',
            guide: 'Orders',
            lessons: [
              Lesson(
                id: lesson.id,
                title: lesson.title,
                items: [coffee, toast],
              ),
            ],
          ),
        ],
      );
      await open(tester, course: course);
      await tap(tester, 'A slice of toast, please.');
      await tap(tester, 'CHECK');
      await tap(tester, 'EXPLAIN MY ANSWER');
      expect(
        find.text('Use “coffee” in place of “slice of toast”.'),
        findsOneWidget,
      );
      expect(find.text('ALSO CORRECT'), findsNothing);
      expect(find.text('Por favor, un café.'), findsNothing);
      expect(find.text(coffee.tip), findsOneWidget);
    },
  );

  testWidgets('Android back can resume or leave without an award', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'A coffee, please.');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tap(tester, 'KEEP LEARNING');
    await accept(tester);
    await tester.tap(find.byTooltip('Exit lesson'));
    await tester.pumpAndSettle();
    await tap(tester, 'END LESSON');
    expect(find.text('Start'), findsOneWidget);
    expect(state.xp, 0);
    expect(state.completed, isEmpty);
  });

  testWidgets(
    'legendary accepts variants with the keyboard open in dark mode',
    (tester) async {
      await open(
        tester,
        mode: LessonMode.legendary,
        brightness: Brightness.dark,
        scale: 1.4,
      );
      await tester.enterText(find.byType(TextField), 'por favor un cafe');
      tester.view.viewInsets = FakeViewPadding(bottom: 990);
      await tester.pumpAndSettle();
      expect(tester.getBottomRight(find.text('CHECK')).dy, lessThan(450));
      await tap(tester, 'CHECK');
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(find.textContaining('accent'), findsOneWidget);
      await tap(tester, 'EXPLAIN MY ANSWER');
      expect(find.text('ALSO CORRECT'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Por favor, un café.'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Close explanation'));
      await tester.pumpAndSettle();
      await tap(tester, 'CONTINUE');
      expect(find.text('Type what you hear'), findsOneWidget);
      await tap(tester, "CAN'T LISTEN NOW");
      expect(find.byType(TextField), findsOneWidget);
      expect(state.xp, 0);
      for (final phrase in lesson.items.skip(1)) {
        await tester.enterText(find.byType(TextField), phrase.target);
        await tester.pumpAndSettle();
        await accept(tester);
      }
      expect(state.xp, 40);
      expect(state.legendary, {lesson.id});
      expect(state.perfectToday, 1);
      expect(find.text('100%'), findsOneWidget);
    },
  );

  testWidgets(
    'typing after speech opt-out keeps Tap to speak until a transcript arrives',
    (tester) async {
      await open(tester, mode: LessonMode.speaking, items: [lesson.items[3]]);
      await tap(tester, "CAN'T SPEAK NOW");
      await tester.tap(find.byTooltip('Use keyboard'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Sin azucar');
      await tester.pumpAndSettle();
      expect(find.text('SPEAK AGAIN'), findsNothing);
      await tap(tester, 'TAP TO SPEAK');
      expect(find.text('SPEAK AGAIN'), findsOneWidget);
      expect(find.text('Sin azúcar'), findsOneWidget);
      await accept(tester);
      expect(state.xp, 10);
    },
  );

  testWidgets('Spanish keys replace the selection above the keyboard', (
    tester,
  ) async {
    final tomorrow = spanish.lessons
        .expand((lesson) => lesson.items)
        .firstWhere((item) => item.target.toLowerCase().contains('mañana'));
    await open(tester, mode: LessonMode.review, items: [tomorrow]);
    await tester.tap(find.byTooltip('Use keyboard'));
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    final index = tomorrow.target.indexOf('ñ');
    await tester.enterText(field, tomorrow.target.replaceFirst('ñ', 'n'));
    final controller = tester.widget<TextField>(field).controller!;
    controller.selection = TextSelection(
      baseOffset: index,
      extentOffset: index + 1,
    );
    tester.view.viewInsets = FakeViewPadding(bottom: 972);
    await tester.pumpAndSettle();
    await tap(tester, 'ñ');
    expect(controller.text, tomorrow.target);
    expect(controller.selection.baseOffset, index + 1);
    await tap(tester, 'CHECK');
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await tap(tester, 'CONTINUE');
    expect(state.xp, 10);
    expect(state.mistakes, isEmpty);
  });

  testWidgets(
    'timed practice pauses for feedback and allows a fresh minute or untimed finish',
    (tester) async {
      await open(
        tester,
        mode: LessonMode.timed,
        items: lesson.items.take(2).toList(),
      );
      await tester.pump(const Duration(seconds: 61));
      expect(find.text('Time’s up!'), findsOneWidget);
      expect(state.xp, 0);
      await tap(tester, 'TRY AGAIN');
      await tap(tester, 'A coffee, please.');
      await tap(tester, 'CHECK');
      await tester.pump(const Duration(seconds: 65));
      expect(find.text('Time’s up!'), findsNothing);
      await tap(tester, 'CONTINUE');
      await tester.pump(const Duration(seconds: 61));
      expect(state.xp, 0);
      await tap(tester, 'FINISH UNTIMED');
      await tap(tester, 'Buenos');
      await tap(tester, 'días');
      await accept(tester);
      expect(state.xp, 10);
      expect(state.completed, isEmpty);
      expect(state.learnedWords, containsAll(lesson.items.take(2)));
    },
  );

  testWidgets(
    'unavailable audio offers a written task and retains typed drafts',
    (tester) async {
      messenger.setMockMethodCallHandler(_channel, (call) async => null);
      await open(
        tester,
        mode: LessonMode.listening,
        items: [lesson.items.first],
      );
      expect(find.textContaining('Audio unavailable'), findsOneWidget);
      await tap(tester, "CAN'T LISTEN NOW");
      await tester.tap(find.byTooltip('Use keyboard'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Por favor, un café');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Use word bank'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      await tester.tap(find.byTooltip('Use keyboard'));
      await tester.pumpAndSettle();
      expect(find.text('Por favor, un café'), findsOneWidget);
      await accept(tester);
      expect(state.xp, 10);
      expect(state.completed, isEmpty);
      expect(state.mistakes, isEmpty);
    },
  );

  testWidgets(
    'a late speech result cannot submit or overwrite the replacement task',
    (tester) async {
      final response = Completer<String?>();
      messenger.setMockMethodCallHandler(_channel, (call) async {
        if (call.method == 'listen') return response.future;
        if (call.method == 'speak') return true;
        return null;
      });
      await open(tester, mode: LessonMode.speaking, items: [lesson.items.last]);
      await tap(tester, 'TAP TO SPEAK');
      await tap(tester, "CAN'T SPEAK NOW");
      response.complete('different phrase');
      await tester.pumpAndSettle();
      expect(find.text('different phrase'), findsNothing);
      expect(state.xp, 0);
      await tap(tester, 'Gracias');
      await accept(tester);
      expect(state.xp, 10);
      expect(state.mistakes, isEmpty);
    },
  );

  for (final background in [true, false]) {
    final interruption = background ? 'backgrounding' : 'the exit sheet';
    testWidgets('$interruption cancels speech and preserves a typed draft', (
      tester,
    ) async {
      final response = Completer<String?>();
      messenger.setMockMethodCallHandler(_channel, (call) async {
        calls.add(call);
        if (call.method == 'listen') return response.future;
        return null;
      });
      await open(tester, mode: LessonMode.review, items: [lesson.items.first]);
      await tester.tap(find.byTooltip('Use keyboard'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Un café, por favor');
      await tester.pumpAndSettle();
      await tap(tester, 'TAP TO SPEAK');
      expect(find.text('STOP'), findsOneWidget);
      if (background) {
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
      } else {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tap(tester, 'KEEP LEARNING');
      }
      expect(calls.where((call) => call.method == 'stop'), hasLength(1));
      expect(find.text('TAP TO SPEAK'), findsOneWidget);
      response.complete('Un té');
      await tester.pumpAndSettle();
      expect(find.text('Un café, por favor'), findsOneWidget);
      expect(find.text('SPEAK AGAIN'), findsNothing);
      await accept(tester);
      expect(state.mistakes, isEmpty);
      expect(state.xp, 10);
    });
  }

  testWidgets(
    'silence stays ungraded and empty mistake practice awards nothing',
    (tester) async {
      messenger.setMockMethodCallHandler(_channel, (call) async => null);
      await open(tester, mode: LessonMode.speaking, items: [lesson.items.last]);
      await tap(tester, 'TAP TO SPEAK');
      expect(find.textContaining('No speech detected'), findsOneWidget);
      expect(find.text('CONTINUE'), findsNothing);
      expect(state.mistakes, isEmpty);
      await tester.tap(find.byTooltip('Exit lesson'));
      await tester.pumpAndSettle();
      await tap(tester, 'END LESSON');
      await open(tester, mode: LessonMode.mistakes);
      expect(find.text('Nothing to review yet'), findsOneWidget);
      await tap(tester, 'CONTINUE');
      expect(state.xp, 0);
    },
  );
}
