import 'package:flutter/material.dart';
import 'package:senda/art/fox.dart';
import 'package:senda/ui/kit.dart';

import 'dialogue.dart';
import 'landscape.dart';

const callBarColor = Color(0xFF131F24);
const _overlay = Color(0xE514232E);

class CallStage extends StatelessWidget {
  const CallStage({
    super.key,
    required this.dialogue,
    required this.pose,
    required this.muted,
    required this.captions,
    required this.onEnd,
    required this.onToggleSound,
    required this.onRecent,
    required this.onHelp,
    required this.onReplay,
  });

  final Dialogue dialogue;
  final FoxPose pose;
  final bool muted;
  final bool captions;
  final VoidCallback onEnd;
  final VoidCallback onToggleSound;
  final VoidCallback onRecent;
  final VoidCallback onHelp;
  final VoidCallback onReplay;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scene = dialogue.scene;
    return Landscape(
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                children: [
                  IconButton.filled(
                    tooltip: 'End call',
                    onPressed: onEnd,
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFCC3447),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.call_end_rounded),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Material(
                      color: _overlay,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: onHelp,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                          child: Column(
                            children: [
                              Text(
                                scene.title,
                                style: text.titleSmall?.copyWith(
                                  color: Colors.white,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                'Turn ${dialogue.completed + 1} of ${scene.turns.length}',
                                style: text.labelSmall?.copyWith(
                                  color: const Color(0xFFAAF1FF),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    tooltip: muted ? 'Unmute Senda' : 'Mute Senda',
                    style: IconButton.styleFrom(
                      backgroundColor: _overlay,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: onToggleSound,
                    icon: Icon(
                      muted
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded,
                    ),
                  ),
                  IconButton.filled(
                    tooltip: 'Recent turns',
                    onPressed: onRecent,
                    style: IconButton.styleFrom(
                      backgroundColor: _overlay,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.forum_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final compact = box.maxHeight < 340;
                  final first =
                      dialogue.completed == 0 &&
                      dialogue.current.attempts.isEmpty;
                  return Column(
                    children: [
                      if (first && box.maxHeight > 430)
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: box.maxHeight * .38,
                          ),
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                            child: Text(
                              scene.goal,
                              textAlign: TextAlign.center,
                              style: text.titleSmall?.copyWith(
                                color:
                                    Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? Colors.white
                                    : const Color(0xFF12395B),
                              ),
                            ),
                          ),
                        ),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, available) {
                            final size = available.biggest.shortestSide;
                            if (size < 48) return const SizedBox.shrink();
                            return Center(
                              child: TweenAnimationBuilder<double>(
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 420),
                                curve: Curves.easeOutBack,
                                tween: Tween(begin: .78, end: 1),
                                child: SendaFox(size: size, pose: pose),
                                builder: (_, scale, child) =>
                                    Transform.scale(scale: scale, child: child),
                              ),
                            );
                          },
                        ),
                      ),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: box.maxHeight * (compact ? .76 : .48),
                        ),
                        child: SingleChildScrollView(
                          reverse: true,
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                          child: _Captions(
                            dialogue: dialogue,
                            visible: captions,
                            compact: compact,
                            onRecent: onRecent,
                            onReplay: onReplay,
                          ),
                        ),
                      ),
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
}

class _Captions extends StatelessWidget {
  const _Captions({
    required this.dialogue,
    required this.visible,
    required this.compact,
    required this.onRecent,
    required this.onReplay,
  });
  final Dialogue dialogue;
  final bool visible;
  final bool compact;
  final VoidCallback onRecent;
  final VoidCallback onReplay;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final exchange = dialogue.current;
    final last =
        exchange.attempts.lastOrNull ??
        (dialogue.completed > 0
            ? dialogue.history[dialogue.completed - 1].attempts.last
            : null);
    final retry = exchange.attempts.isNotEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (last != null && !compact)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: TextButton.icon(
              onPressed: onRecent,
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: _overlay,
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              icon: Icon(
                retry ? Icons.refresh_rounded : Icons.check_rounded,
                color: retry ? InkColors.yellow : const Color(0xFF97F981),
              ),
              label: Text(
                last.text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleSmall?.copyWith(color: Colors.white),
              ),
            ),
          ),
        if (visible || retry)
          Material(
            color: _overlay,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onReplay,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.volume_up_rounded,
                      color: Colors.white,
                      size: 22,
                      semanticLabel: 'Replay prompt',
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Semantics(
                        liveRegion: true,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (visible && (!compact || !retry))
                              Text(
                                exchange.turn.prompt,
                                style: text.titleMedium?.copyWith(
                                  color: Colors.white,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            if (retry)
                              Text(
                                exchange.clarification,
                                style: text.titleSmall?.copyWith(
                                  color: const Color(0xFFFFE7A6),
                                ),
                                textAlign: TextAlign.center,
                              ),
                          ],
                        ),
                      ),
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
