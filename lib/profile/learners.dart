part of 'settings_screen.dart';

void showLearners(BuildContext context, LearningState state) {
  unawaited(
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => _LearnersScreen(state)),
    ),
  );
}

class _LearnersScreen extends StatefulWidget {
  const _LearnersScreen(this.state);

  final LearningState state;

  @override
  State<_LearnersScreen> createState() => _LearnersScreenState();
}

class _LearnersScreenState extends State<_LearnersScreen> {
  bool _saving = false;

  Future<void> _open([int? id]) async {
    if (_saving) return;
    final state = widget.state;
    String? name;
    if (id == null) {
      name = await _askName(context, state, adding: true);
      if (!mounted || name == null) return;
    }
    setState(() => _saving = true);
    final opened = id == null
        ? await state.addLearner(name!)
        : await state.switchLearner(id);
    if (opened || !mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Couldn’t save the change. Still learning as ${state.name}.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final learners = widget.state.learners;
    final text = Theme.of(context).textTheme;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !_saving,
          title: const Text('Learners'),
        ),
        body: _settingsBody(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Anyone using Senda on this device can switch learners. '
                'Progress and settings stay on this device.',
                style: text.bodyLarge?.copyWith(
                  color: InkColors.muted(context),
                ),
              ),
              const SizedBox(height: 16),
              _Group(
                title:
                    '${learners.length} of ${LearningState.maxLearners} learners',
                children: [
                  for (final learner in learners.entries)
                    _row(context, learner.key, learner.value),
                ],
              ),
              if (_saving)
                const LinearProgressIndicator(semanticsLabel: 'Opening learner')
              else if (learners.length < LearningState.maxLearners)
                ActionButton(
                  label: 'Add learner',
                  leading: const Icon(Icons.add_rounded),
                  onPressed: _open,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, int id, String? name) {
    final current = id == widget.state.learnerId;
    final theme = Theme.of(context);
    const icons = [
      Glyph.profile,
      Glyph.star,
      Glyph.heart,
      Glyph.gem,
      Glyph.book,
      Glyph.snow,
    ];
    if (name == null) {
      return ListTile(
        enabled: false,
        leading: SendaIcon(icons[id], muted: true),
        title: const Text('Learner unavailable'),
      );
    }
    final tile = ListTile(
      leading: SendaIcon(icons[id]),
      selected: current,
      selectedColor: InkColors.text(context),
      title: Wrap(
        spacing: 8,
        runSpacing: 4,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(name, semanticsLabel: current ? name : 'Switch to $name'),
          if (current)
            Badge(
              label: const Text('CURRENT', semanticsLabel: 'Current'),
              textStyle: theme.textTheme.labelSmall,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              backgroundColor: InkColors.blue,
              textColor: MediaQuery.highContrastOf(context)
                  ? theme.colorScheme.onSecondary
                  : Colors.white,
            ),
        ],
      ),
      trailing: current ? null : const Icon(Icons.chevron_right_rounded),
      onTap: current || _saving ? null : () => _open(id),
    );
    if (!current) return tile;
    final dark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Material(
        color: dark ? const Color(0xff143949) : const Color(0xffddf4ff),
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: Color(0xff84d8ff), width: 2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: tile,
      ),
    );
  }
}
