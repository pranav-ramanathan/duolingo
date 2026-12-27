import 'dart:async';

import 'package:flutter/material.dart';
import 'package:senda/app/course_overview.dart';
import 'package:senda/art/fox.dart';
import 'package:senda/art/icons.dart';
import 'package:senda/audio/speech.dart';
import 'package:senda/core/model.dart';
import 'package:senda/ui/kit.dart';

import 'profile_sheet.dart';

part 'learners.dart';

Widget _settingsBody(Widget child) => SafeArea(
  child: SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 608),
        child: child,
      ),
    ),
  ),
);

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.state});

  final LearningState state;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: _settingsBody(
        ListenableBuilder(
          listenable: state,
          builder: (context, _) => _sections(context),
        ),
      ),
    );
  }

  Widget _sections(BuildContext context) => Column(
    children: [
      _Group(
        title: 'Profile',
        children: [
          ListTile(
            leading: const SendaIcon(Glyph.heart),
            title: const Text('Switch learner'),
            subtitle: const Text(
              'Up to ${LearningState.maxLearners} learners on this phone.',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => showLearners(context, state),
          ),
          ListTile(
            leading: const SendaIcon(Glyph.profile),
            title: const Text('Display name'),
            subtitle: Text(state.name),
            trailing: const Icon(Icons.edit_rounded, size: 20),
            onTap: () => editName(context, state),
          ),
          ListTile(
            leading: CourseFlag(state.course.code),
            title: const Text('Course progress'),
            subtitle: Text(
              '${state.course.name} · ${state.completed.length} of '
              '${state.course.lessons.length} lessons',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => showCourseOverview(context, state),
          ),
        ],
      ),
      _Group(
        title: 'Preferences',
        children: [
          ListTile(
            leading: const SendaIcon(Glyph.target),
            title: const Text('Daily goal'),
            subtitle: Text('${state.goal} XP'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _chooseGoal(context),
          ),
          SwitchListTile(
            secondary: const SendaIcon(Glyph.headphones),
            title: const Text('Speech and sound'),
            subtitle: const Text('Play lesson audio automatically.'),
            value: state.sound,
            onChanged: (enabled) {
              unawaited(state.configure(sound: enabled));
              if (!enabled) unawaited(Speech.stop());
            },
          ),
          SwitchListTile(
            secondary: const Icon(
              Icons.dark_mode_rounded,
              size: 32,
              color: InkColors.purple,
            ),
            title: const Text('Dark mode'),
            value: state.dark,
            onChanged: (dark) => state.configure(dark: dark),
          ),
        ],
      ),
      _Group(
        title: 'About',
        children: [
          ListTile(
            leading: const SendaIcon(Glyph.shield),
            title: const Text('Privacy'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _info(
              context,
              'Privacy',
              'Names, progress and settings stay on this device. '
                  'Anyone using Senda can open any learner’s profile. '
                  'Senda has no cloud account. Clearing app data erases all profiles.\n\n'
                  'Speaking practice uses your microphone only when you choose to speak. '
                  'Android handles recognition on the device. You can turn off microphone access in Android settings.',
            ),
          ),
          ListTile(
            leading: const SendaIcon(Glyph.heart),
            title: const Text('About Senda'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _info(
              context,
              'About Senda',
              'Senda is a free, independent language learning app. '
                  'Practice offline at your own pace, without ads or a subscription.\n\n'
                  'Duolingo does not sponsor or endorse Senda.',
            ),
          ),
          ListTile(
            leading: const SendaIcon(Glyph.guide),
            title: const Text('Open source licenses'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'Senda',
              applicationIcon: const SendaFox(size: 80, animate: false),
            ),
          ),
        ],
      ),
    ],
  );

  Future<void> _chooseGoal(BuildContext context) async {
    const options = {10: Glyph.star, 20: Glyph.bolt, 30: Glyph.trophy};
    final goals = {...options.keys, state.goal}.toList()..sort();
    final goal = await showProfileSheet<int>(
      context,
      title: 'Daily goal',
      builder: (context) => Column(
        children: [
          for (final goal in goals)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AnswerOption(
                selected: goal == state.goal,
                label: '$goal XP a day',
                leading: SendaIcon(options[goal] ?? Glyph.target),
                onTap: () => Navigator.pop(context, goal),
              ),
            ),
        ],
      ),
    );
    if (goal != null && goal != state.goal) await state.configure(goal: goal);
  }

  void _info(BuildContext context, String title, String body) {
    unawaited(
      showProfileSheet<void>(
        context,
        title: title,
        builder: (context) => Column(
          children: [
            Text(body, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 20),
            ActionButton(
              label: 'Got it',
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text(title, style: text.headlineSmall)),
        const SizedBox(height: 12),
        Material(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(width: 2, color: InkColors.line(context)),
          ),
          color: InkColors.surface(context),
          clipBehavior: Clip.antiAlias,
          child: ListTileTheme(
            data: ListTileThemeData(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 4,
              ),
              titleTextStyle: text.titleMedium,
              subtitleTextStyle: text.titleSmall?.copyWith(
                color: InkColors.muted(context),
              ),
              iconColor: InkColors.muted(context),
              horizontalTitleGap: 12,
              minLeadingWidth: 32,
            ),
            child: Column(
              children: [
                for (final (index, child) in children.indexed) ...[
                  if (index > 0) const Divider(indent: 56),
                  child,
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

Future<void> editName(BuildContext context, LearningState state) async {
  final name = await _askName(context, state);
  if (name != null && name != state.name) await state.configure(name: name);
}

Future<String?> _askName(
  BuildContext context,
  LearningState state, {
  bool adding = false,
}) {
  final initial = adding ? '' : state.name;
  var draft = initial;
  String? validate() {
    if (draft.trim().isEmpty) return 'Enter a name';
    if (state.nameTaken(draft, includeCurrent: adding)) {
      return 'Choose a different name';
    }
    return null;
  }

  return showProfileSheet<String>(
    context,
    title: adding ? 'Add learner' : 'Edit name',
    builder: (context) => StatefulBuilder(
      builder: (context, update) {
        final error = validate();
        void save() {
          if (validate() == null) Navigator.pop(context, draft.trim());
        }

        return Column(
          children: [
            TextFormField(
              initialValue: initial,
              autofocus: true,
              keyboardType: TextInputType.name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              maxLength: 24,
              decoration: InputDecoration(
                labelText: 'Display name',
                floatingLabelStyle: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: InkColors.muted(context)),
                errorText: draft.isEmpty && adding ? null : error,
              ),
              onChanged: (value) => update(() => draft = value),
              onFieldSubmitted: (_) => save(),
            ),
            const SizedBox(height: 16),
            ActionButton(
              label: adding ? 'Create learner' : 'Save',
              onPressed: error == null ? save : null,
            ),
          ],
        );
      },
    ),
  );
}
