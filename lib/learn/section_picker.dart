part of 'learn_screen.dart';

class _SectionPicker extends StatelessWidget {
  const _SectionPicker({
    required this.units,
    required this.active,
    required this.currentUnit,
    required this.completed,
  });

  final List<_UnitLayout> units;
  final _UnitLayout active;
  final int currentUnit;
  final Set<String> completed;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final sections = units.last.section;
    return SafeArea(
      top: false,
      child: FractionallySizedBox(
        heightFactor: .8,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Course sections', style: text.headlineMedium),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: sections,
                itemBuilder: (context, i) {
                  final group = units
                      .skip(i * _UnitLayout.perSection)
                      .take(_UnitLayout.perSection);
                  return ExpansionTile(
                    key: PageStorageKey('learn-section-$i'),
                    initiallyExpanded: i + 1 == active.section,
                    title: Text('Section ${i + 1}', style: text.headlineSmall),
                    children: [
                      for (final layout in group) _unit(context, layout),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _unit(BuildContext context, _UnitLayout layout) {
    final unit = layout.unit;
    final count = unit.lessons
        .where((lesson) => completed.contains(lesson.id))
        .length;
    final done = count == unit.lessons.length;
    final locked = !done && layout.index > currentUnit;
    final selected = active.index == layout.index;
    return ListTile(
      key: ValueKey('browse-${unit.id}'),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      tileColor: selected ? layout.color.withValues(alpha: .13) : null,
      leading: CircleAvatar(
        radius: 20,
        backgroundColor: locked ? InkColors.line(context) : layout.color,
        foregroundColor: locked ? InkColors.muted(context) : Colors.black87,
        child: done
            ? const Icon(Icons.check_rounded)
            : Text('${layout.number}'),
      ),
      title: Text(unit.title, style: Theme.of(context).textTheme.titleMedium),
      subtitle: Text(
        locked ? 'Locked' : '$count of ${unit.lessons.length} lessons',
      ),
      trailing: Icon(locked ? Icons.lock_rounded : Icons.chevron_right_rounded),
      onTap: () => Navigator.pop(context, layout),
    );
  }
}
