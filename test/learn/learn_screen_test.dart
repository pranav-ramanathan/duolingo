import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/art/fox.dart';
import 'package:senda/core/model.dart';
import 'package:senda/learn/learn_screen.dart';
import 'package:senda/lesson/lesson_screen.dart';
import 'package:senda/ui/kit.dart';

late Course _course;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final font = FontLoader('Nunito')
      ..addFont(rootBundle.load('assets/fonts/Nunito-Variable.ttf'));
    await font.load();
    final data =
        jsonDecode(await rootBundle.loadString('assets/course/es.json'))
            as Map<String, dynamic>;
    final units = data['units'] as List;
    data['units'] = List.generate(
      36,
      (i) => {
        ...units[i % units.length] as Map<String, dynamic>,
        if (i >= 12) 'title': 'Checkpoint ${i + 1}',
      },
    );
    _course = Course.fromJson(data);
  });

  for (final theme in Brightness.values) {
    testWidgets(
      'S24 $theme path matches the counter, banner and lane geometry',
      (tester) async {
        final state = _state();
        await _host(tester, state, brightness: theme);
        final header = tester.getRect(find.byType(UnitHeader));
        expect(header.left, 15);
        expect(header.width, 330);
        expect(header.top * tester.view.devicePixelRatio, closeTo(224, .01));
        expect(header.bottom * tester.view.devicePixelRatio, closeTo(432, .01));
        expect(find.text('SECTION 1, UNIT 1'), findsOneWidget);
        expect(find.text('START'), findsOneWidget);
        final first = tester.getCenter(_lesson(0, 0));
        expect(first.dx, 180);
        expect(
          tester.getTopLeft(find.text('START')).dy,
          greaterThan(header.bottom),
        );
        expect(tester.getCenter(_lesson(0, 1)), first + const Offset(-42, 80));
        expect(tester.getCenter(_lesson(0, 2)), first + const Offset(-65, 167));
        expect(tester.getCenter(_lesson(0, 3)), first + const Offset(-42, 254));
        expect(
          tester.getCenter(_key('chest-es/0')),
          first + const Offset(0, 348),
        );
        final fox = tester.getRect(find.byType(SendaFox).first);
        for (var row = 0; row < 4; row++) {
          expect(fox.overlaps(tester.getRect(_lesson(0, row))), isFalse);
        }
        expect(find.byType(LessonNode).evaluate().length, lessThan(16));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Tapping the lower edge of the previous star opens replay', (
    tester,
  ) async {
    final state = _state();
    await _complete(state, 1);
    await _host(tester, state);
    final star = tester.getCenter(_lesson(0, 0));
    await tester.tapAt(star + const Offset(-16, 24));
    await tester.pumpAndSettle();
    expect(find.text('Lesson 1 of 4 · Completed'), findsOneWidget);
    expect(find.text('REPLAY +15 XP').hitTestable(), findsOneWidget);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('Path prompts clear adjacent targets at ${scale}x text', (
      tester,
    ) async {
      final state = _state();
      await _host(tester, state, textScale: scale);
      final header = tester.getRect(find.byType(UnitHeader));
      for (var row = 0; row <= 4; row++) {
        final chest = row == 4;
        final target = chest ? _key('chest-es/0') : _lesson(0, row);
        final prompt = tester.getRect(
          find.ancestor(
            of: find.text(chest ? 'OPEN' : 'START'),
            matching: find.byType(InkWell),
          ),
        );
        expect(prompt.top, greaterThan(header.bottom));
        expect(prompt.center.dx, tester.getCenter(target).dx);
        // The lip and pointer extend below the callout body into the ring.
        // The pointer must still clear the central lesson icon.
        expect(prompt.bottom + 10, lessThan(tester.getCenter(target).dy - 18));
        if (row > 0) {
          final previous = tester.getRect(_lesson(0, row - 1));
          final pitch = tester.getCenter(target).dy - previous.center.dy;
          expect(pitch, 105);
          // The visible disc ends above the bottom of its 80 dp hit target.
          expect(
            prompt.top - (previous.center.dy + 31),
            greaterThanOrEqualTo(2),
          );
        }
        if (row < 3) {
          final next = tester.getCenter(_lesson(0, row + 1));
          expect(next.dy - tester.getCenter(target).dy, row == 0 ? 80 : 87);
        }
        if (chest) {
          final title = tester.renderObject<RenderBox>(
            find.text(_course.units[1].title),
          );
          expect(
            title.size.height,
            greaterThanOrEqualTo(title.getMinIntrinsicHeight(title.size.width)),
          );
        } else {
          await _complete(state, 1);
          await tester.pumpAndSettle();
        }
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Start opens an anchored preview. A different node replaces it and back dismisses it',
    (tester) async {
      final state = _state();
      await _host(tester, state);
      final first = tester.getCenter(_lesson(0, 0));
      await _tap(tester, find.text('START'));
      expect(find.text(state.currentLesson.title), findsOneWidget);
      expect(find.text('Lesson 1 of 4'), findsOneWidget);
      for (final text in [state.currentLesson.title, 'Lesson 1 of 4']) {
        expect(tester.widget<Text>(find.text(text)).style!.color, Colors.white);
      }
      final bubble = tester.getRect(_key('learn-bubble'));
      expect(bubble.width, 294);
      expect(bubble.center.dx, 180);
      expect(bubble.top, first.dy + 60);
      expect(bubble.bottom, lessThanOrEqualTo(654));
      await _tap(tester, _lesson(0, 3));
      expect(
        find.text(state.course.units.first.lessons.last.title),
        findsOneWidget,
      );
      expect(find.textContaining('Complete 3 more lessons'), findsOneWidget);
      expect(_key('learn-bubble'), findsOneWidget);
      expect(
        tester.getBottomLeft(_key('learn-bubble')).dy,
        lessThan(tester.getCenter(_lesson(0, 3)).dy),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_key('learn-bubble'), findsNothing);
      expect(tester.getCenter(_lesson(0, 0)), first);
      expect(state.completed, isEmpty);
      await _tap(tester, _lesson(0, 1));
      expect(
        find.textContaining('Finish “${state.currentLesson.title}”'),
        findsOneWidget,
      );
      await _tap(tester, find.text('GO TO CURRENT LESSON'));
      expect(find.text('START'), findsOneWidget);
    },
  );

  testWidgets(
    'Current lesson routes into the normal lesson with real course data',
    (tester) async {
      final state = _state();
      await _host(tester, state);
      await _tap(tester, _lesson(0, 0));
      await _tap(tester, find.text('START +15 XP'));
      final lesson = tester.widget<LessonScreen>(find.byType(LessonScreen));
      expect(lesson.lesson, state.currentLesson);
      expect(lesson.state, same(state));
      expect(lesson.mode, LessonMode.normal);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final mode in [LessonMode.normal, LessonMode.legendary]) {
    testWidgets('Completed node launches $mode without losing progress', (
      tester,
    ) async {
      final state = _state();
      await _complete(state, 1);
      await _host(tester, state, brightness: Brightness.dark);
      expect(tester.getCenter(_lesson(0, 0)).dy, closeTo(192, 1));
      await _tap(tester, _lesson(0, 0));
      await _tap(
        tester,
        find.text(
          mode == LessonMode.normal ? 'REPLAY +15 XP' : 'LEGENDARY +40 XP',
        ),
      );
      final screen = tester.widget<LessonScreen>(find.byType(LessonScreen));
      expect(screen.mode, mode);
      expect(screen.lesson, _course.lessons.first);
      expect(state.completed, hasLength(1));
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'A locked chest explains the requirement. A completed unit pays only once',
    (tester) async {
      final state = _state();
      await _host(tester, state);
      final chest = _key('chest-es/0');
      await _tap(tester, chest);
      expect(find.textContaining('Finish all 4 lessons'), findsOneWidget);
      expect(state.gems, 0);
      await _tap(tester, find.text('GO TO CURRENT LESSON'));
      await _complete(state, 4);
      await tester.pumpAndSettle();
      expect(chest.hitTestable(), findsOneWidget);
      expect(_lesson(1, 0).hitTestable(), findsOneWidget);
      await _tap(tester, find.text('OPEN'));
      expect(state.gems, LearningState.chestReward);
      expect(find.text('+${LearningState.chestReward} gems!'), findsOneWidget);
      expect(
        tester.getTopLeft(_key('learn-bubble')).dy,
        tester.getCenter(chest).dy + 60,
      );
      expect(
        tester.getCenter(chest).dy - tester.getCenter(_lesson(0, 3)).dy,
        94,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, chest);
      expect(find.text('Chest collected'), findsOneWidget);
      expect(state.gems, LearningState.chestReward);
      await _tap(tester, find.text('CONTINUE'));
      expect(find.text('SECTION 1, UNIT 2'), findsOneWidget);
    },
  );

  testWidgets(
    'The header browses three sections and the return button restores the current unit',
    (tester) async {
      final state = _state();
      await _host(tester, state);
      await _tap(tester, _key('learn-units'));
      await _tap(tester, find.text('Section 1'));
      await _tap(tester, find.text('Section 3'));
      await _tap(tester, _key('browse-es/24'));
      expect(find.text('SECTION 3, UNIT 1'), findsOneWidget);
      expect(
        tester.widget<UnitHeader>(find.byType(UnitHeader)).title,
        'Checkpoint 25',
      );
      expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
      expect(_lesson(0, 0), findsNothing);
      await _tap(tester, _lesson(24, 0));
      expect(find.textContaining('96 more lessons'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, _key('learn-return'));
      expect(find.text('SECTION 1, UNIT 1'), findsOneWidget);
      expect(_key('learn-return'), findsNothing);
      expect(find.text('START'), findsOneWidget);
    },
  );

  testWidgets(
    'A returning learner resumes in section two and can scroll back without losing position',
    (tester) async {
      final state = _state();
      await _complete(state, 48);
      await _host(tester, state, brightness: Brightness.dark);
      expect(find.text('SECTION 2, UNIT 1'), findsOneWidget);
      expect(_lesson(12, 0).hitTestable(), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, 650));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.arrow_downward_rounded), findsOneWidget);
      final previous = tester.widget<UnitHeader>(find.byType(UnitHeader));
      expect(previous.subtitle, isNot('SECTION 2, UNIT 1'));
      final path = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      final offset = path.pixels;
      await state.configure(name: 'Luisa');
      await tester.pumpAndSettle();
      expect(path.pixels, offset);
      await _tap(tester, _key('learn-return'));
      expect(find.text('SECTION 2, UNIT 1'), findsOneWidget);
      expect(_lesson(12, 0).hitTestable(), findsOneWidget);
    },
  );

  testWidgets(
    'Changing text size keeps the current section and lesson in view',
    (tester) async {
      final state = _state();
      await _complete(state, 96);
      await _host(tester, state);
      expect(find.text('SECTION 3, UNIT 1'), findsOneWidget);
      await _host(tester, state, textScale: 2);
      expect(find.text('SECTION 3, UNIT 1'), findsOneWidget);
      expect(_lesson(24, 0).hitTestable(), findsOneWidget);
      await _host(tester, state);
      expect(find.text('SECTION 3, UNIT 1'), findsOneWidget);
      expect(_lesson(24, 0).hitTestable(), findsOneWidget);
    },
  );

  testWidgets(
    'Guidebook shows real translations and tips and speaks the chosen example',
    (tester) async {
      const channel = MethodChannel('dev.pranavr.senda/speech');
      final messenger = tester.binding.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return calls.length == 1;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final state = _state();
      final unit = state.course.units.first;
      final phrase = unit.lessons.first.items.first;
      await _host(tester, state, brightness: Brightness.dark);
      await _tap(tester, find.byTooltip('Guidebook'));
      expect(find.text(unit.guide), findsOneWidget);
      expect(find.text(phrase.english), findsOneWidget);
      await _tap(tester, find.text(phrase.target));
      expect(find.text(phrase.tip), findsOneWidget);
      final audio = find.byTooltip('Listen to ${phrase.target}');
      await _tap(tester, audio);
      expect(calls.single.method, 'speak');
      expect(calls.single.arguments['text'], phrase.target);
      expect(calls.single.arguments['locale'], state.course.locale);
      await _tap(tester, audio);
      expect(find.textContaining('Audio unavailable'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('START'), findsOneWidget);
    },
  );

  testWidgets('Course progress announces zero, one and multiple lessons', (
    tester,
  ) async {
    final state = _state();
    await _host(tester, state);
    const counts = ['0 lessons', '1 lesson', '2 lessons'];
    for (final (index, label) in counts.indexed) {
      if (index > 0) {
        await _complete(state, 1);
        await tester.pumpAndSettle();
      }
      expect(
        find.bySemanticsLabel('Course overview, Spanish, $label completed'),
        findsOneWidget,
      );
    }
  });

  testWidgets(
    'Status controls show Spanish progress, protect the streak and claim a goal once',
    (tester) async {
      final state = _state();
      await _complete(state, 8);
      for (final unit in state.course.units.take(2)) {
        expect(await state.claimChest(unit.id), isTrue);
      }
      await _host(tester, state);
      await _tap(tester, _key('learn-course'));
      expect(find.text('Spanish'), findsOneWidget);
      expect(find.text('2 of 36 units complete'), findsOneWidget);
      await _tap(tester, find.byTooltip('Close'));
      await _tap(tester, _key('learn-streak'));
      expect(find.text('1 day streak'), findsOneWidget);
      expect(find.text('Daily goal · 120 / ${state.goal} XP'), findsOneWidget);
      await _tap(tester, find.text('CLAIM ${LearningState.goalReward} GEMS'));
      expect(state.goalClaimed, isTrue);
      expect(find.text('Daily reward collected!'), findsOneWidget);
      expect(
        state.gems,
        2 * LearningState.chestReward + LearningState.goalReward,
      );
      await _tap(tester, find.byTooltip('Close'));
      await _tap(tester, _key('learn-gems'));
      await _tap(tester, find.text('BUY FOR ${LearningState.freezeCost}'));
      expect(state.streakFreezes, 1);
      expect(state.gems, 0);
      expect(
        find.text('1 of ${LearningState.maxFreezes} equipped'),
        findsOneWidget,
      );
      await _tap(tester, find.byTooltip('Close'));
      await _tap(tester, _key('learn-energy'));
      expect(find.text('Unlimited energy'), findsOneWidget);
      expect(find.text('8 completed · 8 perfect'), findsOneWidget);
      expect(find.textContaining('CLAIM '), findsNothing);
      await _tap(tester, find.text('CONTINUE LEARNING'));
      expect(_lesson(2, 0).hitTestable(), findsOneWidget);
    },
  );

  testWidgets('the flame applies a free repair only after confirmation', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 30);
    final state = _state(now: () => now);
    await _complete(state, 1);
    now = DateTime(2027);
    await _host(tester, state);
    expect(
      find.bySemanticsLabel('0 day streak, free repair available'),
      findsOneWidget,
    );
    await _tap(tester, _key('learn-streak'));
    expect(find.textContaining('restore your 1-day streak'), findsOneWidget);
    expect(find.textContaining('first lesson'), findsNothing);
    await _tap(tester, find.text('REPAIR STREAK'));
    expect(find.text('Use free repair?'), findsOneWidget);
    expect(find.textContaining('Dec 31'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.textContaining('XP or a study day'),
      ),
      findsOneWidget,
    );
    expect(state.streak, 0);
    await _tap(tester, find.text('Cancel'));
    expect(state.streakRepairUsedThisMonth, isFalse);
    await _tap(tester, find.text('REPAIR STREAK'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(state.streak, 0);
    await _tap(tester, find.text('REPAIR STREAK'));
    await _tap(tester, find.text('Use repair'));
    expect(find.text('1 day streak'), findsOneWidget);
    expect(
      find.text('Practice today to keep your streak going.'),
      findsOneWidget,
    );
    expect(find.text('You’ve used this month’s free repair.'), findsOneWidget);
    expect(find.text('REPAIR STREAK'), findsNothing);
    expect(state.todayXp, 0);
    expect(state.xp, 15);
    await _tap(tester, find.byTooltip('Close'));
    expect(find.bySemanticsLabel('1 day streak'), findsOneWidget);
    await _tap(tester, _key('learn-streak'));
    expect(find.text('REPAIR STREAK'), findsNothing);
  });

  testWidgets('a repair dialog that expires overnight spends nothing', (
    tester,
  ) async {
    var now = DateTime(2026, 3, 7);
    final state = _state(now: () => now);
    await _complete(state, 1);
    now = DateTime(2026, 3, 9, 23, 59);
    await _host(tester, state);
    await _tap(tester, _key('learn-streak'));
    await _tap(tester, find.text('REPAIR STREAK'));
    now = DateTime(2026, 3, 10);
    await _tap(tester, find.text('Use repair'));
    expect(state.streak, 0);
    expect(state.streakRepairUsedThisMonth, isFalse);
    expect(find.text('REPAIR STREAK'), findsNothing);
    expect(find.text('Practice today to start a streak.'), findsOneWidget);
  });

  testWidgets('repair after study is accessible at 360 dp with double text', (
    tester,
  ) async {
    var now = DateTime(2026, 3, 7);
    final state = _state(now: () => now);
    await _complete(state, 1);
    now = DateTime(2026, 3, 9);
    await _complete(state, 1);
    await _host(
      tester,
      state,
      brightness: Brightness.dark,
      textScale: 2,
      highContrast: true,
    );
    await _tap(tester, _key('learn-streak'));
    final action = find.bySemanticsLabel('Repair streak');
    expect(tester.getSize(action).height, greaterThanOrEqualTo(48));
    await _tap(tester, action);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.textContaining('2-day streak'),
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Cancel'), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel('Use repair'));
    expect(state.streak, 2);
    expect(state.todayXp, 15);
    expect(state.lessonsToday, 1);
    expect(find.textContaining('You practiced today!'), findsOneWidget);
    await tester.ensureVisible(find.text('CONTINUE LEARNING'));
    await tester.pumpAndSettle();
    expect(find.text('CONTINUE LEARNING').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Long text stays scrollable inside the path at double text size',
    (tester) async {
      final state = _state();
      await _host(tester, state, brightness: Brightness.dark, textScale: 2);
      await _tap(tester, _lesson(0, 0));
      final bubble = tester.getRect(_key('learn-bubble'));
      expect(bubble.bottom, lessThanOrEqualTo(654));
      expect(
        bubble.top,
        greaterThan(tester.getBottomLeft(find.byType(UnitHeader)).dy),
      );
      await tester.ensureVisible(find.text('START +15 XP'));
      await tester.pumpAndSettle();
      expect(find.text('START +15 XP').hitTestable(), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, _key('learn-gems'));
      expect(find.text('Streak freeze'), findsOneWidget);
      await tester.ensureVisible(find.text('CONTINUE LEARNING'));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('CONTINUE LEARNING'));
      await _tap(tester, find.byTooltip('Guidebook'));
      await tester.drag(find.byType(ListView), const Offset(0, -480));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'A finished course has no false start prompt and its last trophy opens Legendary',
    (tester) async {
      final state = _state();
      await _complete(state, state.course.lessons.length);
      await _host(tester, state);
      expect(find.text('SECTION 3, UNIT 12'), findsOneWidget);
      expect(find.text('START'), findsNothing);
      await _tap(tester, _key('trophy-es/35'));
      await _tap(tester, find.text('TRY LEGENDARY'));
      final screen = tester.widget<LessonScreen>(find.byType(LessonScreen));
      expect(screen.mode, LessonMode.legendary);
      expect(screen.lesson, state.course.units.last.lessons.first);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Holding a node depresses its face and keyboard activation selects it',
    (tester) async {
      final state = _state();
      await _host(tester, state, disableAnimations: false);
      final first = _lesson(0, 0);
      final star = find.descendant(
        of: first,
        matching: find.byIcon(Icons.star_rounded),
      );
      final start = tester.getCenter(star);
      final gesture = await tester.startGesture(start);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getCenter(star).dy, greaterThan(start.dy + 5));
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(tester.getCenter(star), start);
      expect(_key('learn-bubble'), findsNothing);
      Focus.of(tester.element(star)).requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('START +15 XP').hitTestable(), findsOneWidget);
      await tester.tapAt(const Offset(28, 204));
      await tester.pumpAndSettle();
      expect(_key('learn-bubble'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'High contrast maintains legible action labels and accessible state names',
    (tester) async {
      final state = _state();
      await _host(tester, state, highContrast: true);
      expect(
        find.bySemanticsLabel(RegExp('Lesson 1, .*Current lesson')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('Lesson 2, .*Locked')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Unlimited energy'), findsOneWidget);
      await _tap(tester, _lesson(0, 0));
      final action = tester.widget<Text>(find.text('START +15 XP'));
      final title = tester.widget<Text>(find.text(state.currentLesson.title));
      final onWhite = 1.05 / (action.style!.color!.computeLuminance() + .05);
      final onGreen =
          (InkColors.green.computeLuminance() + .05) /
          (title.style!.color!.computeLuminance() + .05);
      expect(onWhite, greaterThanOrEqualTo(4.5));
      expect(onGreen, greaterThanOrEqualTo(4.5));
    },
  );
}

LearningState _state({DateTime Function()? now}) {
  final state = LearningState.inMemory(courses: [_course], now: now);
  addTearDown(state.dispose);
  return state;
}

Future<void> _complete(LearningState state, int count) async {
  for (var i = 0; i < count; i++) {
    final lesson = state.currentLesson;
    await state.complete(
      lesson,
      correct: {for (final item in lesson.items) item.id},
      missed: {},
      xp: 15,
    );
  }
}

Finder _key(String id) => find.byKey(ValueKey(id));
Finder _lesson(int unit, int row) => _key('lesson-es/$unit/$row');

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _host(
  WidgetTester tester,
  LearningState state, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
  bool highContrast = false,
  bool disableAnimations = true,
}) async {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.padding = const FakeViewPadding(top: 72, bottom: 144);
  tester.view.viewPadding = const FakeViewPadding(top: 72, bottom: 144);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: sendaTheme(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          highContrast: highContrast,
          disableAnimations: disableAnimations,
        ),
        child: child!,
      ),
      home: Scaffold(
        body: SafeArea(bottom: false, child: LearnScreen(state: state)),
        bottomNavigationBar: const SafeArea(
          top: false,
          child: SizedBox(height: 78),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
