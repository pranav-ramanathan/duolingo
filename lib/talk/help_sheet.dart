import 'package:flutter/material.dart';
import 'package:senda/art/icons.dart';
import 'package:senda/ui/kit.dart';

import 'dialogue.dart';

class HelpSheet extends StatefulWidget {
  const HelpSheet({
    super.key,
    required this.dialogue,
    required this.showReplies,
    required this.onPlay,
  });

  final Dialogue dialogue;
  final bool showReplies;
  final ValueChanged<String> onPlay;

  @override
  State<HelpSheet> createState() => _HelpSheetState();
}

class _HelpSheetState extends State<HelpSheet> {
  late bool _show = widget.showReplies;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final turn = widget.dialogue.current.turn;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const SendaIcon(Glyph.target),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.dialogue.scene.title,
                    style: text.headlineSmall,
                  ),
                ),
                CloseButton(onPressed: Navigator.of(context).pop),
              ],
            ),
            const SizedBox(height: 4),
            Text(widget.dialogue.scene.goal, style: text.bodySmall),
            const SizedBox(height: 16),
            Text(turn.prompt, style: text.titleMedium),
            Text(
              turn.translation,
              style: text.bodySmall?.copyWith(color: InkColors.muted(context)),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.lightbulb_rounded, color: InkColors.yellow),
                const SizedBox(width: 8),
                Expanded(child: Text(turn.hint, style: text.titleMedium)),
              ],
            ),
            const SizedBox(height: 16),
            if (!_show)
              ActionButton(
                label: 'Show replies',
                outlined: true,
                onPressed: () => setState(() => _show = true),
              )
            else ...[
              Text('Suggested replies', style: text.headlineSmall),
              Text(
                'Tap a reply to send it or use your own words.',
                style: text.bodySmall,
              ),
              for (final reply in turn.replies)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: AnswerOption(
                          label: reply,
                          onTap: () => Navigator.of(context).pop(reply),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Hear $reply',
                        onPressed: () => widget.onPlay(reply),
                        icon: const Icon(Icons.volume_up_rounded),
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 16),
            Text(
              'Senda checks local phrases for this guided scene. Other answers may also be correct.',
              style: text.bodySmall?.copyWith(color: InkColors.muted(context)),
            ),
          ],
        ),
      ),
    );
  }
}
