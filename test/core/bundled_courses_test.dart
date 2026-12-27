import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'the packaged Spanish course loads offline and progress survives restart',
    () async {
      SharedPreferences.setMockInitialValues({});
      final state = await LearningState.load();
      addTearDown(state.dispose);
      final course = state.courses.single;
      expect(course.code, 'es');
      expect(course.name, 'Spanish');
      expect(course.locale, 'es-ES');
      expect(state.completed, isEmpty);
      expect(state.currentLesson, same(course.lessons.first));
      final ids = <String>{};
      for (final unit in course.units) {
        expect(ids.add(unit.id), isTrue);
        for (final lesson in unit.lessons) {
          expect(ids.add(lesson.id), isTrue);
          for (final item in lesson.items) {
            expect(ids.add(item.id), isTrue);
          }
        }
      }
      final first = state.currentLesson;
      await state.complete(
        first,
        correct: first.items.map((item) => item.id).toSet(),
        missed: {},
        xp: 10,
      );

      await (await SharedPreferences.getInstance()).reload();
      final saved = await LearningState.load();
      addTearDown(saved.dispose);
      expect(saved.course.code, 'es');
      expect(saved.xp, 10);
      expect(saved.completed, {first.id});
      expect(
        saved.learnedWords.map((item) => item.id),
        first.items.map((item) => item.id),
      );
    },
  );
}
