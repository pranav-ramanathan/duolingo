import 'package:flutter/material.dart';

import '../art/icons.dart';
import '../core/model.dart';
import '../lesson/lesson_screen.dart';
import '../perf/perf.dart';
import '../placement/placement_flow.dart';
import '../ui/kit.dart';

Future<void> showCourseOverview(
  BuildContext context,
  LearningState state,
) async {
  final unit = await showModalBottomSheet<int>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) => _SpanishOverview(state: state),
  );
  if (unit == null || !context.mounted) return;
  if (unit != state.currentUnit) {
    await showCheckpoint(context, state, unit);
    return;
  }

  final lesson = state.currentLesson;
  final review = state.completed.contains(lesson.id);
  final trace = Perf.start(PerfOp.lessonOpen);
  final route = Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => LessonScreen(
        state: state,
        lesson: lesson,
        mode: review ? LessonMode.review : LessonMode.normal,
      ),
    ),
  );
  trace?.finish();
  await route;
}

class _SpanishOverview extends StatelessWidget {
  const _SpanishOverview({required this.state});

  final LearningState state;

  static const _unitsPerSection = Course.unitsPerSection;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final units = state.course.units;
    final completed = state.completed;
    final current = state.currentLesson;
    final index = state.currentUnit;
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
              label: completed.contains(current.id)
                  ? 'Review Spanish'
                  : completed.isEmpty && index == 0
                  ? 'Start Spanish'
                  : 'Continue Spanish',
              onPressed: () => Navigator.pop(context, index),
            ),
            if (index + 1 < units.length) ...[
              const SizedBox(height: 12),
              ExpansionTile(
                leading: const SendaIcon(Glyph.target),
                title: Text('Jump ahead', style: text.titleLarge),
                subtitle: const Text(
                  'Pass a checkpoint to unlock a later unit.',
                ),
                children: [
                  for (var i = index + 1; i < units.length; i++)
                    ListTile(
                      key: ValueKey('checkpoint-${units[i].id}'),
                      title: Text(units[i].title),
                      subtitle: Text(
                        'Section ${i ~/ _unitsPerSection + 1}, Unit ${i % _unitsPerSection + 1}',
                      ),
                      trailing: const Icon(Icons.lock_rounded),
                      onTap: () => Navigator.pop(context, i),
                    ),
                ],
              ),
            ],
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
