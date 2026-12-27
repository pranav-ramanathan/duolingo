import 'package:flutter/material.dart';
import 'package:senda/core/model.dart';
import 'package:senda/ui/kit.dart';

import 'dialogue.dart';

class ConversationHistory extends StatelessWidget {
  const ConversationHistory({
    super.key,
    required this.state,
    required this.scenes,
    required this.onReview,
  });

  final LearningState state;
  final List<Scene> scenes;
  final ValueChanged<Scene> onReview;

  Future<void> _clear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      routeSettings: RouteSettings(arguments: ModalRoute.of(context)),
      builder: (context) => AlertDialog(
        scrollable: true,
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
        title: const Text('Clear recaps?'),
        content: const Text(
          'Remove all saved reply details for this profile. '
          'You keep your XP and completed scenes.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear details'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await state.clearRoleplayRecaps();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final recaps = state.roleplayRecaps;
      final byId = {for (final scene in scenes) scene.id: scene};
      final ordered = {
        ...recaps.keys.toList().reversed,
        ...state.completedRoleplays.toList().reversed,
      };
      final text = Theme.of(context).textTheme;
      return Scaffold(
        appBar: AppBar(
          leading: const BackButton(),
          title: const Text('History'),
          actions: [
            if (recaps.isNotEmpty)
              IconButton(
                tooltip: 'Clear recap details',
                onPressed: () => _clear(context),
                icon: const Icon(Icons.delete_outline_rounded),
              ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                children: [
                  Text('Past conversations', style: text.headlineMedium),
                  const SizedBox(height: 6),
                  Text(
                    'Your latest practice in each scene. '
                    'Senda never saves recordings or original messages.',
                    style: text.bodySmall?.copyWith(
                      color: InkColors.muted(context),
                    ),
                  ),
                  if (state.saveFailed)
                    Semantics(
                      liveRegion: true,
                      child: const Text(
                        'Changes couldn’t be saved on this device.',
                      ),
                    ),
                  const SizedBox(height: 16),
                  for (final id in ordered)
                    if (byId[id] case final scene?)
                      _HistoryTile(
                        scene: scene,
                        recap: scene.recapFrom(recaps),
                        onTap: () => onReview(scene),
                      ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({
    required this.scene,
    required this.recap,
    required this.onTap,
  });

  final Scene scene;
  final RoleplayRecap? recap;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (icon, color, label) = switch (recap?.call) {
      null => (Icons.menu_book_rounded, InkColors.orange, 'Model dialogue'),
      true => (Icons.call_rounded, InkColors.purple, 'Call'),
      false => (Icons.chat_bubble_outline_rounded, InkColors.blue, 'Roleplay'),
    };
    final details = recap;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: InkColors.line(context), width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: .16),
          child: Icon(icon, color: InkColors.text(context)),
        ),
        title: Text(scene.title, style: text.titleMedium),
        subtitle: Text(
          details == null
              ? label
              : '$label • ${details.firstTry}/${details.turns.length} on first try',
          style: text.bodySmall?.copyWith(color: InkColors.muted(context)),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}
