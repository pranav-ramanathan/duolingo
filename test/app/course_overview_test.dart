import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/app/course_overview.dart';
import 'package:senda/core/model.dart';
import 'package:senda/lesson/lesson_screen.dart';
import 'package:senda/ui/kit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map<String, dynamic> spanish;
  setUpAll(() async {
    spanish =
        jsonDecode(await rootBundle.loadString('assets/course/es.json'))
            as Map<String, dynamic>;
  });

  for (final size in [12, 24, 36]) {
    testWidgets('Spanish overview covers $size units in 12-unit sections', (
      tester,
    ) async {
      // Repeat a real bundled unit to test each course length independently.
      final course = Course.fromJson({
        ...spanish,
        'units': List.filled(size, (spanish['units'] as List).first),
      });
      final state = LearningState.inMemory(courses: [course]);
      addTearDown(state.dispose);
      final section = size ~/ 12;
      Future<void> finish(Lesson lesson) => state.complete(
        lesson,
        correct: {lesson.items.first.id},
        missed: {},
        xp: 10,
      );

      final lastSection = (size - 12) * 4;
      for (final lesson in course.lessons.take(lastSection + 1)) {
        await finish(lesson);
      }
      tester.view
        ..devicePixelRatio = 3
        ..physicalSize = const Size(1080, 2340)
        ..viewPadding = const FakeViewPadding(top: 72, bottom: 144)
        ..padding = const FakeViewPadding(top: 72, bottom: 144);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: sendaTheme(Brightness.light),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showCourseOverview(context, state),
                child: const Text('Progress'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Progress'));
      await tester.pumpAndSettle();
      expect(find.text('SECTION $section, UNIT 1'), findsOneWidget);
      expect(find.text('48 of 48 lessons'), findsNWidgets(section - 1));
      expect(find.text('1 of 48 lessons'), findsOneWidget);
      expect(find.text('CONTINUE SPANISH').hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      for (final lesson in course.lessons.skip(lastSection + 1)) {
        await finish(lesson);
      }
      await tester.tap(find.text('Progress'));
      await tester.pumpAndSettle();
      expect(find.text('$size of $size units complete'), findsOneWidget);
      expect(find.text('48 of 48 lessons'), findsNWidgets(section));
      await tester.tap(find.text('REVIEW SPANISH'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final lesson = tester.widget<LessonScreen>(find.byType(LessonScreen));
      expect(lesson.mode, LessonMode.review);
      expect(lesson.lesson?.id, course.lessons.last.id);
    });
  }
}
