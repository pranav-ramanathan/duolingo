import 'package:flutter/material.dart';
import 'package:senda/app/course_overview.dart';
import 'package:senda/art/icons.dart';
import 'package:senda/core/model.dart';
import 'package:senda/ui/kit.dart';

import 'achievements.dart';
import 'profile_banner.dart';
import 'settings_screen.dart';
import 'streak_calendar.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.state});

  final LearningState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => SingleChildScrollView(
        restorationId: 'profile-scroll',
        child: Column(
          children: [
            RepaintBoundary(
              child: ProfileBanner(
                openSettings: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SettingsScreen(state: state),
                  ),
                ),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Identity(state: state),
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Statistics(state: state),
                        const SizedBox(height: 12),
                        Achievements(state: state),
                      ],
                    ),
                  ),
                  StreakCalendar(state: state),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Identity extends StatelessWidget {
  const _Identity({required this.state});

  final LearningState state;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Semantics(
                  header: true,
                  child: Text(state.name, style: text.headlineMedium),
                ),
              ),
              IconButton(
                tooltip: 'Edit name',
                onPressed: () => editName(context, state),
                icon: Icon(
                  Icons.edit_rounded,
                  color: InkColors.muted(context),
                  size: 20,
                ),
              ),
            ],
          ),
          Tooltip(
            message: 'Course progress',
            child: Material(
              shape: RoundedRectangleBorder(
                side: BorderSide(width: 2, color: InkColors.line(context)),
                borderRadius: BorderRadius.circular(16),
              ),
              clipBehavior: Clip.antiAlias,
              color: InkColors.surface(context),
              child: InkWell(
                onTap: () => showCourseOverview(context, state),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CourseFlag(state.course.code, size: 28),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(state.course.name, style: text.titleMedium),
                            Text(
                              '${state.completed.length}/${state.course.lessons.length} lessons',
                              style: text.labelSmall?.copyWith(
                                color: InkColors.muted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Statistics extends StatelessWidget {
  const _Statistics({required this.state});

  final LearningState state;

  @override
  Widget build(BuildContext context) {
    final stats = [
      (Glyph.flame, 'Day streak', state.streak),
      (Glyph.bolt, 'Total XP', state.xp),
      (Glyph.book, 'Lessons', state.completed.length),
      (Glyph.words, 'Phrases', state.learnedWords.length),
    ];
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Statistics', style: text.headlineSmall),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final twoAcross =
                width >= 296 * MediaQuery.textScalerOf(context).scale(14) / 14;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final (icon, label, count) in stats)
                  SizedBox(
                    width: twoAcross ? (width - 12) / 2 : width,
                    child: _Stat(icon: icon, label: label, count: count),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label, required this.count});

  final Glyph icon;
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final value = MaterialLocalizations.of(context).formatDecimal(count);
    final line = InkColors.line(context);
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: label,
      value: value,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: InkColors.surface(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: line, width: 2),
          boxShadow: [BoxShadow(color: line, offset: const Offset(0, 2))],
        ),
        child: Row(
          children: [
            SendaIcon(icon),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(value, style: text.headlineSmall),
                  ),
                  Text(
                    label,
                    style: text.titleSmall?.copyWith(
                      color: InkColors.muted(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
