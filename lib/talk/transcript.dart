import 'package:flutter/material.dart';
import 'package:senda/art/fox.dart';
import 'package:senda/art/icons.dart';
import 'package:senda/core/model.dart';
import 'package:senda/ui/kit.dart';

import 'dialogue.dart';

/// Chat, call history and the end-of-session review share the learner's
/// original wording, including attempts that needed clarification.
class Transcript extends StatelessWidget {
  const Transcript({
    super.key,
    required this.dialogue,
    required this.onReplay,
    this.review = false,
    this.summary,
    this.scrollController,
  });

  final Dialogue dialogue;
  final ValueChanged<String> onReplay;
  final bool review;
  final Widget? summary;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final history = dialogue.history;
    final reverse = summary == null;
    return Align(
      alignment: Alignment.topCenter,
      child: ListView.builder(
        shrinkWrap: reverse,
        controller: scrollController,
        reverse: reverse,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        itemCount: history.length + 1,
        itemBuilder: (context, index) {
          final i = reverse ? history.length - index : index;
          if (i == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (summary != null) summary!,
                _Goal(goal: dialogue.scene.goal, compact: review),
              ],
            );
          }
          final exchange = history[i - 1];
          final active = !review && exchange == dialogue.current;
          return Column(
            key: ObjectKey(exchange),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Prompt(
                turn: exchange.turn,
                review: review,
                active: active,
                onReplay: () => onReplay(exchange.turn.prompt),
              ),
              for (final reply in exchange.attempts) _ReplyLine(reply: reply),
              if (exchange.answered)
                _Feedback(message: exchange.turn.tip, success: true)
              else if (exchange.attempts.isNotEmpty)
                _Feedback(message: exchange.clarification, success: false),
            ],
          );
        },
      ),
    );
  }
}

/// Rebuild both sides from the bundled scene. A legacy completion has no
/// personal answer choices, so it uses the first example for each turn.
class RecapTranscript extends StatelessWidget {
  const RecapTranscript({
    super.key,
    required this.scene,
    required this.recap,
    required this.onReplay,
  });

  final Scene scene;
  final RoleplayRecap? recap;
  final ValueChanged<String> onReplay;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final details = recap;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      children: [
        Text(scene.title, style: text.headlineMedium),
        const SizedBox(height: 4),
        Text(
          details == null
              ? 'Model dialogue'
              : details.call
              ? 'Last call'
              : 'Last roleplay',
          style: text.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          details == null
              ? 'No reply details are saved. Here’s one way to complete the scene.'
              : '${details.firstTry} of ${details.turns.length} replies accepted on the first try.',
          style: text.bodySmall?.copyWith(color: InkColors.muted(context)),
        ),
        const SizedBox(height: 16),
        _Goal(goal: scene.goal, compact: true),
        for (final (index, turn) in scene.turns.indexed) ...[
          _Prompt(
            turn: turn,
            review: true,
            active: false,
            onReplay: () => onReplay(turn.prompt),
          ),
          _RecapReply(
            turn: turn,
            answer: details?.turns[index],
            onReplay: onReplay,
          ),
          _Feedback(message: turn.tip, success: true),
        ],
      ],
    );
  }
}

class _RecapReply extends StatelessWidget {
  const _RecapReply({
    required this.turn,
    required this.answer,
    required this.onReplay,
  });

  final Turn turn;
  final RecapTurn? answer;
  final ValueChanged<String> onReplay;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final choice = answer;
    final reply = turn.replyFor(choice);
    final labels = [
      if (choice == null)
        'Model reply'
      else if (choice.corrected)
        'Model correction'
      else
        'Accepted reply',
      if (choice?.retried ?? false) 'Retried',
      if (choice?.assisted ?? false) 'With help',
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 12, left: 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            labels.join(' • '),
            textAlign: TextAlign.end,
            style: text.titleSmall?.copyWith(color: InkColors.muted(context)),
          ),
          const SizedBox(height: 4),
          _ReplyBubble(
            text: reply,
            accepted: true,
            trailing: IconButton(
              tooltip: 'Replay reply',
              icon: const Icon(Icons.volume_up_rounded),
              onPressed: () => onReplay(reply),
            ),
          ),
        ],
      ),
    );
  }
}

class _Goal extends StatelessWidget {
  const _Goal({required this.goal, required this.compact});
  final String goal;
  final bool compact;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: compact ? null : const EdgeInsets.all(16),
    decoration: compact
        ? null
        : BoxDecoration(
            color: InkColors.blue.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(18),
          ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SendaIcon(Glyph.target, size: compact ? 32 : 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!compact)
                Text(
                  'Your goal',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              Text(goal, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Prompt extends StatefulWidget {
  const _Prompt({
    required this.turn,
    required this.review,
    required this.active,
    required this.onReplay,
  });

  final Turn turn;
  final bool review;
  final bool active;
  final VoidCallback onReplay;

  @override
  State<_Prompt> createState() => _PromptState();
}

class _PromptState extends State<_Prompt> {
  bool _translated = false;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SendaFox(
          size: 48,
          animate: widget.active,
          pose: widget.active ? FoxPose.speak : FoxPose.read,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.all(
                Radius.circular(18),
              ).copyWith(topLeft: Radius.zero),
              border: Border.all(color: InkColors.line(context), width: 2),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    liveRegion: widget.active,
                    child: Text(widget.turn.prompt, style: text.titleMedium),
                  ),
                  if (widget.review || _translated)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        widget.turn.translation,
                        style: text.bodySmall?.copyWith(
                          color: InkColors.muted(context),
                        ),
                      ),
                    ),
                  Wrap(
                    children: [
                      IconButton(
                        onPressed: widget.onReplay,
                        tooltip: 'Replay prompt',
                        icon: const Icon(Icons.volume_up_rounded),
                      ),
                      if (!widget.review)
                        TextButton(
                          onPressed: () =>
                              setState(() => _translated = !_translated),
                          child: Text(
                            _translated ? 'Hide translation' : 'Translate',
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReplyLine extends StatelessWidget {
  const _ReplyLine({required this.reply});

  final Reply reply;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12, left: 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _ReplyBubble(
            text: reply.text,
            accepted: reply.accepted,
            trailing: Icon(
              reply.accepted ? Icons.check_rounded : Icons.refresh_rounded,
              semanticLabel: reply.accepted ? 'Understood' : 'Try again',
              size: 18,
            ),
          ),
          if (reply.correction != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Model reply • ${reply.correction}',
                style: text.bodySmall,
                textAlign: TextAlign.end,
              ),
            ),
        ],
      ),
    );
  }
}

class _ReplyBubble extends StatelessWidget {
  const _ReplyBubble({
    required this.text,
    required this.accepted,
    required this.trailing,
  });

  final String text;
  final bool accepted;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final color = accepted ? InkColors.blue : InkColors.orange;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .15),
        borderRadius: const BorderRadius.all(
          Radius.circular(18),
        ).copyWith(topRight: Radius.zero),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(text, style: Theme.of(context).textTheme.titleMedium),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );
  }
}

class _Feedback extends StatelessWidget {
  const _Feedback({required this.message, required this.success});
  final String message;
  final bool success;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            success ? Icons.lightbulb_rounded : Icons.help_rounded,
            size: 22,
            color: success ? InkColors.yellow : InkColors.orange,
            semanticLabel: success ? 'Language tip' : 'Clarification',
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    ),
  );
}

class ConversationSummary extends StatelessWidget {
  const ConversationSummary({
    super.key,
    required this.dialogue,
    required this.earned,
    required this.alreadyCompleted,
    this.saving = false,
    this.saveFailed = false,
  });
  final Dialogue dialogue;
  final int earned;
  final bool alreadyCompleted;
  final bool saving;
  final bool saveFailed;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final result = switch ((dialogue.finished, alreadyCompleted)) {
      (true, _) when saving => 'Saving…',
      (true, _) when earned > 0 =>
        saveFailed ? '+$earned XP (in memory)' : '+$earned XP',
      (true, _) => 'Practiced again',
      (false, true) => 'Already completed',
      (false, false) => 'Finish the scene to earn XP',
    };
    return Column(
      children: [
        SendaFox(
          size: 112,
          pose: dialogue.finished ? FoxPose.cheer : FoxPose.wave,
        ),
        Text(
          dialogue.finished ? 'Scene complete!' : 'Practice paused',
          style: text.headlineMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          '${dialogue.completed}/${dialogue.scene.turns.length} turns • $result',
          textAlign: TextAlign.center,
          style: text.titleMedium,
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}
