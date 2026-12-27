import 'dart:math' show max, min;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/goals/goals_screen.dart';
import 'package:senda/learn/learn_screen.dart';
import 'package:senda/lesson/lesson_screen.dart';
import 'package:senda/main.dart';
import 'package:senda/practice/practice_screen.dart';
import 'package:senda/profile/profile_screen.dart';
import 'package:senda/talk/talk_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/fixtures.dart' show CourseBundle;

const _tabCenters = [106, 279, 452, 626, 801, 974];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Spanish goal and name survive a fresh launch with progress', (
    tester,
  ) async {
    final state = await _load();
    await _start(tester, load: () async => state);
    expect(find.text('Senda'), findsOneWidget);
    await _tap(tester, 'GET STARTED');
    expect(state.course.code, 'es');
    await _tap(tester, '30 XP a day');
    await tester.enterText(find.byType(TextField), '  Marie  ');
    await _tap(tester, 'START LEARNING');
    expect(find.byType(LearnScreen), findsOneWidget);

    final lesson = state.currentLesson;
    await state.complete(
      lesson,
      correct: {for (final item in lesson.items) item.id},
      missed: {},
      xp: 10,
    );
    await tester.pumpWidget(const SizedBox.shrink());

    final restored = await _load();
    await _start(tester, load: () async => restored);
    expect(find.byType(LearnScreen), findsOneWidget);
    expect(restored.course.code, 'es');
    expect(restored.name, 'Marie');
    expect(restored.goal, 30);
    expect(restored.completed, contains(lesson.id));
    expect(restored.currentLesson.id, isNot(lesson.id));
    expect(restored.xp, 10);
  });

  testWidgets('back returns to welcome and a name is optional', (tester) async {
    final state = await _load();
    await _start(tester, load: () async => state);
    await _tap(tester, 'GET STARTED');
    await tester.binding.handlePopRoute();
    await _advance(tester);
    expect(state.onboarded, isFalse);
    await _tap(tester, 'GET STARTED');
    expect(state.course.code, 'es');
    await _tap(tester, '10 XP a day');
    await _tap(tester, 'START LEARNING');
    expect(find.byType(LearnScreen), findsOneWidget);
    expect(state.course.code, 'es');
    expect(state.goal, 10);
    expect(state.name, 'Learner');
  });

  testWidgets('one tap opens Spanish and all six accessible destinations', (
    tester,
  ) async {
    final state = await _load();
    await _start(tester, load: () async => state);
    await _tap(tester, 'TRY SPANISH');
    expect(state.onboarded, isTrue);
    expect(state.course.code, 'es');
    expect(find.byType(LearnScreen), findsOneWidget);

    const tabs = {
      'Learn': LearnScreen,
      'Quests': QuestsScreen,
      'League': LeagueScreen,
      'Talk': TalkScreen,
      'Practice': PracticeScreen,
      'Profile': ProfileScreen,
    };
    for (final (index, tab) in tabs.entries.indexed) {
      final control = find.byTooltip(tab.key);
      expect(tester.getSize(control).shortestSide, greaterThanOrEqualTo(48));
      final center = tester.getCenter(control) * tester.view.devicePixelRatio;
      expect(center.dx, closeTo(_tabCenters[index], 2));
      expect(center.dy, closeTo(2087, 2));
      await tester.tap(control);
      await _advance(tester);
      expect(find.byType(tab.value), findsOneWidget);
      expect(tester.getSemantics(control).flagsCollection.isSelected, isTrue);
    }
    await tester.binding.handlePopRoute();
    await _advance(tester);
    expect(find.byType(LearnScreen), findsOneWidget);
    expect(find.text('GET STARTED'), findsNothing);
    tester.view
      ..viewPadding = const FakeViewPadding(top: 72, bottom: 72)
      ..padding = const FakeViewPadding(top: 72, bottom: 72);
    await _advance(tester);
    expect(tester.getCenter(find.byTooltip('Learn')).dy, closeTo(719.5, 1));
  });

  testWidgets('S24 path divider, selection and six painted tab icons', (
    tester,
  ) async {
    final state = await _load();
    await state.configure(onboarded: true);
    _setS24View(tester);
    const key = ValueKey('path');
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: SendaApp(load: () async => state),
      ),
    );
    await _advance(tester);
    final ratio = tester.view.devicePixelRatio;
    final divider = tester.getBottomLeft(find.byType(LearnScreen)).dy * ratio;
    expect(divider, closeTo(1963, 0.5));

    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(key),
    );
    final pixels = (await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: ratio);
      try {
        return await image.toByteData();
      } finally {
        image.dispose();
      }
    }))!;

    // Use the same saturation threshold as verification/layout/measure.py.
    Rect inkBounds(int center, int radius) {
      Rect? bounds;
      for (var y = 2087 - radius; y < 2087 + radius; y++) {
        for (var x = center - radius; x < center + radius; x++) {
          final i = (y * 1080 + x) * 4;
          final r = pixels.getUint8(i);
          final g = pixels.getUint8(i + 1);
          final b = pixels.getUint8(i + 2);
          if (max(r, max(g, b)) - min(r, min(g, b)) < 64) continue;
          final pixel = Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1);
          bounds = bounds?.expandToInclude(pixel) ?? pixel;
        }
      }
      return bounds ?? Rect.zero;
    }

    expect(
      inkBounds(_tabCenters.first, 84),
      rectMoreOrLessEquals(const Rect.fromLTWH(38, 2020, 135, 135), epsilon: 1),
    );
    // The smaller windows exclude the selected tile's outline.
    const heights = [81, 73, 76, 80, 79, 80];
    final measured = <double>[];
    for (final (index, x) in _tabCenters.indexed) {
      final icon = inkBounds(x, 54);
      expect(icon.center.dx, closeTo(x, 2));
      expect(icon.center.dy, closeTo(2087, 3));
      expect(icon.height, closeTo(heights[index], 2));
      measured.add(icon.height);
    }
    measured.sort();
    expect((measured[2] + measured[3]) / 2, closeTo(79.5, 1));
  });

  testWidgets('restores a draft after Android recreates the activity', (
    tester,
  ) async {
    await _start(tester);
    await _tap(tester, 'GET STARTED');
    await _tap(tester, '30 XP a day');
    await tester.enterText(find.byType(TextField), 'Luca');
    await tester.pump();
    await tester.restartAndRestore();
    await _advance(tester);
    expect(find.text('Luca'), findsOneWidget);
    await _tap(tester, 'START LEARNING');
    final state = await _load();
    expect(state.course.code, 'es');
    expect(state.goal, 30);
    expect(state.name, 'Luca');
    state.dispose();
  });

  testWidgets('compact windows keep full touch targets and the same order', (
    tester,
  ) async {
    final state = await _load();
    await state.configure(onboarded: true);
    await _start(tester, load: () async => state);
    tester.view.physicalSize = const Size(864, 2340);
    await _advance(tester);
    const labels = ['Learn', 'Quests', 'League', 'Talk', 'Practice', 'Profile'];
    for (final dark in [false, true]) {
      await state.configure(dark: dark);
      await _advance(tester);
      for (final (index, name) in labels.indexed) {
        final button = find.byTooltip(name);
        expect(tester.getSize(button).width, greaterThanOrEqualTo(48));
        expect(tester.getCenter(button).dx, closeTo(index * 48 + 24, 1));
      }
      expect(
        SystemChrome.latestStyle!.systemNavigationBarIconBrightness,
        dark ? Brightness.light : Brightness.dark,
      );
    }
  });

  testWidgets('narrow windows can scroll to the last full-size tab', (
    tester,
  ) async {
    final state = await _load();
    await state.configure(onboarded: true);
    await _start(tester, load: () async => state);
    tester.view.physicalSize = const Size(768, 2340);
    await _advance(tester);
    final profile = find.byTooltip('Profile');
    expect(tester.getSize(profile).shortestSide, greaterThanOrEqualTo(48));
    await tester.drag(find.byTooltip('Talk'), const Offset(-100, 0));
    await _advance(tester);
    expect(tester.getTopRight(profile).dx, closeTo(256, 1));
    await tester.tapAt(tester.getBottomRight(profile) - const Offset(4, 4));
    await _advance(tester);
    expect(find.byType(ProfileScreen), findsOneWidget);
  });

  testWidgets('restores active tab, dark theme and scroll position', (
    tester,
  ) async {
    final state = await _load();
    await state.configure(onboarded: true, dark: true);
    state.dispose();
    await _start(tester);
    final path = find
        .descendant(
          of: find.byType(LearnScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    double offset() => tester.state<ScrollableState>(path).position.pixels;
    final start = offset();
    await tester.drag(path, const Offset(0, -220));
    await _advance(tester);
    expect(offset(), greaterThan(start));
    final scrolled = offset();

    await tester.tap(find.byTooltip('Quests'));
    await _advance(tester);
    await tester.tap(find.byTooltip('Learn'));
    await _advance(tester);
    expect(offset(), closeTo(scrolled, 1));

    await tester.tap(find.byTooltip('Profile'));
    await _advance(tester);
    await tester.restartAndRestore();
    await _advance(tester);
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(
      Theme.of(tester.element(find.byType(ProfileScreen))).brightness,
      Brightness.dark,
    );
  });

  testWidgets(
    'Spanish overview reflects completed units and opens the next lesson',
    (tester) async {
      final state = await _load();
      await state.configure(onboarded: true);
      await _start(tester, load: () async => state);
      await tester.tap(find.byKey(const ValueKey('learn-course')));
      await _advance(tester);
      expect(find.text('START SPANISH'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await _advance(tester);
      expect(state.completed, isEmpty);
      final first = state.course.units.first;
      for (final lesson in first.lessons) {
        await state.complete(
          lesson,
          correct: {lesson.items.first.id},
          missed: {},
          xp: 10,
        );
      }
      await _advance(tester);
      await tester.tap(find.byTooltip('Profile'));
      await _advance(tester);
      await tester.tap(find.byTooltip('Course progress'));
      await _advance(tester);
      expect(
        find.text('1 of ${state.course.units.length} units complete'),
        findsOneWidget,
      );
      expect(find.text(state.currentLesson.title), findsOneWidget);
      await _tap(tester, 'CONTINUE SPANISH');
      expect(find.byType(LessonScreen), findsOneWidget);
      expect(state.completed, hasLength(first.lessons.length));
      expect(state.xp, first.lessons.length * 10);
    },
  );

  testWidgets('unavailable storage warns once and still lets learners start', (
    tester,
  ) async {
    await _start(
      tester,
      load: () => LearningState.load(
        bundle: CourseBundle(),
        openPreferences: () async => throw Exception('Storage unavailable'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Progress isn’t saving').hitTestable(),
      findsOneWidget,
    );
    await _tap(tester, 'Dismiss');
    await _tap(tester, 'TRY SPANISH');
    expect(find.byType(LearnScreen), findsOneWidget);
    expect(find.textContaining('Progress isn’t saving'), findsNothing);
  });

  testWidgets('a failed load offers a working retry', (tester) async {
    var attempts = 0;
    await _start(
      tester,
      load: () async {
        if (++attempts == 1) throw const FormatException('Bad course');
        return _load();
      },
    );
    expect(find.text('GET STARTED'), findsNothing);
    await _tap(tester, 'RETRY');
    expect(find.text('GET STARTED'), findsOneWidget);
  });

  for (final mode in Brightness.values) {
    testWidgets('Android system icons stay visible on ${mode.name} surfaces', (
      tester,
    ) async {
      final state = await _load();
      await state.configure(dark: mode == Brightness.dark);
      await _start(tester, load: () async => state);
      await _advance(tester);
      void checkBars() {
        final icons = mode == Brightness.light
            ? Brightness.dark
            : Brightness.light;
        final style = SystemChrome.latestStyle!;
        expect(style.systemNavigationBarIconBrightness, icons);
        expect(style.statusBarIconBrightness, icons);
        expect(style.systemNavigationBarColor, Colors.transparent);
        expect(style.systemNavigationBarDividerColor, Colors.transparent);
        expect(style.statusBarColor, Colors.transparent);
        expect(style.systemNavigationBarContrastEnforced, isFalse);
        expect(style.systemStatusBarContrastEnforced, isFalse);
        expect(tester.view.padding.bottom, 144);
      }

      checkBars();
      await _tap(tester, 'GET STARTED');
      checkBars();
      await _tap(tester, 'START LEARNING');
      checkBars();
      await tester.tap(find.byTooltip('Profile'));
      await _advance(tester);
      await tester.tap(find.byTooltip('Settings'));
      await _advance(tester);
      checkBars();
      await _tap(tester, 'Course progress');
      checkBars();
      await _tap(tester, 'START SPANISH');
      expect(find.byType(LessonScreen), findsOneWidget);
      checkBars();
    });
  }
}

Future<LearningState> _load() =>
    LearningState.load(bundle: CourseBundle(units: 12));

void _setS24View(WidgetTester tester) {
  // The S24 reference uses a 24 dp status bar and a 48 dp system bar.
  tester.view
    ..devicePixelRatio = 3
    ..physicalSize = const Size(1080, 2340)
    ..viewPadding = const FakeViewPadding(top: 72, bottom: 144)
    ..padding = const FakeViewPadding(top: 72, bottom: 144);
  addTearDown(tester.view.reset);
}

Future<void> _start(
  WidgetTester tester, {
  Future<LearningState> Function()? load,
}) async {
  _setS24View(tester);
  await tester.pumpWidget(SendaApp(load: load ?? _load));
  await _advance(tester);
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await _advance(tester);
}

// Allow a navigation transition without waiting on the mascot's idle motion.
Future<void> _advance(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pump();
}
