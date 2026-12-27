import 'package:flutter/material.dart';

import '../art/icons.dart';
import '../core/model.dart';
import '../lesson/lesson_screen.dart';
import '../ui/kit.dart';

Future<void> showCourseOverview(
  BuildContext context,
  LearningState state,
) async {
  final start = await showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) => _SpanishOverview(state: state),
  );
  if (start != true || !context.mounted) return;

  final lesson = state.currentLesson;
  final review = state.completed.contains(lesson.id);
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => LessonScreen(
        state: state,
        lesson: lesson,
        mode: review ? LessonMode.review : LessonMode.normal,
      ),
    ),
  );
}

class _SpanishOverview extends StatelessWidget {
  const _SpanishOverview({required this.state});

  final LearningState state;

  static const _unitsPerSection = 12;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final units = state.course.units;
    final completed = state.completed;
    final current = state.currentLesson;
    final index = units.indexWhere((unit) => unit.lessons.contains(current));
    final section = index ~/ _unitsPerSection + 1;
    final number = index % _unitsPerSection + 1;
    final finished = units
        .where(
          (unit) =>
              unit.lessons.every((lesson) => completed.contains(lesson.id)),
        )
        .length;
    final done = finished == units.length;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const CourseFlag('es', size: 40),
                const SizedBox(width: 12),
                Expanded(child: Text('Spanish', style: text.headlineMedium)),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '$finished of ${units.length} units complete',
              style: text.headlineSmall,
            ),
            for (var i = 0; i < units.length; i += _unitsPerSection)
              _SectionProgress(
                number: i ~/ _unitsPerSection + 1,
                units: units.skip(i).take(_unitsPerSection),
                completed: completed,
              ),
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 20),
            Row(
              children: [
                SendaIcon(done ? Glyph.trophy : Glyph.book, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        done
                            ? 'COURSE COMPLETE'
                            : 'SECTION $section, UNIT $number',
                        style: text.labelMedium?.copyWith(
                          color: InkColors.muted(context),
                        ),
                      ),
                      Text(current.title, style: text.titleLarge),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            ActionButton(
              label: done
                  ? 'Review Spanish'
                  : completed.isEmpty
                  ? 'Start Spanish'
                  : 'Continue Spanish',
              onPressed: () => Navigator.pop(context, true),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionProgress extends StatelessWidget {
  const _SectionProgress({
    required this.number,
    required this.units,
    required this.completed,
  });

  final int number;
  final Iterable<CourseUnit> units;
  final Set<String> completed;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final lessons = units.expand((unit) => unit.lessons);
    final count = lessons
        .where((lesson) => completed.contains(lesson.id))
        .length;
    final total = lessons.length;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Text('Section $number', style: text.titleMedium),
              Text(
                '$count of $total lessons',
                style: text.titleSmall?.copyWith(
                  color: InkColors.muted(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ExcludeSemantics(child: LessonProgress(progress: count / total)),
        ],
      ),
    );
  }
}
