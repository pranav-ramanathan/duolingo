import 'dart:async';

import 'package:flutter/material.dart';
import 'package:senda/art/icons.dart';
import 'package:senda/core/model.dart';
import 'package:senda/ui/kit.dart';
import 'package:senda/ui/src/foundation.dart' show accentLabel;

import 'profile_sheet.dart';

/// Only use durable milestones. A broken streak or a new day must never take
/// away an award.
class _Award {
  const _Award(
    this.title,
    this.description,
    this.icon,
    this.color,
    this.progress, {
    this.target = 1,
  });

  final String title;
  final String description;
  final Glyph icon;
  final Color color;
  final int progress;
  final int target;

  bool get earned => progress >= target;
  String get status => earned ? 'Achievement earned' : '$progress of $target';
}

class Achievements extends StatelessWidget {
  const Achievements({super.key, required this.state});

  final LearningState state;

  @override
  Widget build(BuildContext context) {
    final language = state.course.name;
    final awards = [
      _Award(
        'First steps',
        'Finish a lesson in $language.',
        Glyph.star,
        InkColors.orange,
        state.completed.length,
      ),
      _Award(
        'XP explorer',
        'Earn 50 XP.',
        Glyph.bolt,
        InkColors.blue,
        state.xp,
        target: 50,
      ),
      _Award(
        'Phrase finder',
        'Learn 10 phrases in $language.',
        Glyph.words,
        InkColors.green,
        state.learnedWords.length,
        target: 10,
      ),
      _Award(
        'Let’s talk',
        'Finish a conversation in $language.',
        Glyph.talk,
        InkColors.purple,
        state.completedRoleplays
            .where((id) => !id.startsWith('library/'))
            .length,
      ),
      _Award(
        'Treasure hunt',
        'Open a chest in $language.',
        Glyph.chestOpen,
        InkColors.yellow,
        state.claimedChests.length,
      ),
      _Award(
        'Legendary',
        'Earn Legendary on a $language lesson.',
        Glyph.crown,
        InkColors.red,
        state.legendary.length,
      ),
    ];
    final earned = awards.where((award) => award.earned).toList();
    final locked = awards.where((award) => !award.earned).toList();
    final featured = [...earned, ...locked].take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const _Heading('Achievements'),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => _AllAwards(earned: earned, locked: locked),
                ),
              ),
              child: const Text('VIEW ALL'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _Shelf(featured),
      ],
    );
  }
}

class _AllAwards extends StatelessWidget {
  const _AllAwards({required this.earned, required this.locked});

  final List<_Award> earned;
  final List<_Award> locked;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('Achievements'),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (earned.isNotEmpty) ...[
                const _Heading('Earned'),
                const SizedBox(height: 12),
                _Shelf(earned),
                const SizedBox(height: 24),
              ],
              if (locked.isNotEmpty) ...[
                const _Heading('In progress'),
                const SizedBox(height: 12),
                _Shelf(locked, showProgress: true),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(label, style: Theme.of(context).textTheme.headlineSmall),
  );
}

class _Shelf extends StatelessWidget {
  const _Shelf(this.awards, {this.showProgress = false});

  final List<_Award> awards;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    return Material(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(width: 2, color: InkColors.line(context)),
      ),
      clipBehavior: Clip.antiAlias,
      color: InkColors.surface(context),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final labelSize = MediaQuery.textScalerOf(context).scale(14);
          final columns = (constraints.maxWidth / (labelSize * 7))
              .floor()
              .clamp(1, 3);
          return Column(
            children: [
              for (var start = 0; start < awards.length; start += columns) ...[
                if (start != 0) const Divider(),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final award in awards.skip(start).take(columns)) ...[
                        if (award != awards[start])
                          const VerticalDivider(width: 2, thickness: 2),
                        Expanded(
                          child: _Badge(award, showProgress: showProgress),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.award, {required this.showProgress});

  final _Award award;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: award.title,
      value: award.status,
      child: InkWell(
        onTap: () => _details(context),
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            child: Column(
              children: [
                _Medallion(award, size: 64),
                const SizedBox(height: 8),
                Text(
                  award.title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (showProgress) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${award.progress} / ${award.target}',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: InkColors.muted(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _details(BuildContext context) {
    unawaited(
      showProfileSheet<void>(
        context,
        title: award.title,
        builder: (context) {
          final text = Theme.of(context).textTheme;
          return Column(
            children: [
              _Medallion(award, size: 112),
              const SizedBox(height: 16),
              Text(
                award.description,
                style: text.bodyLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              if (!award.earned) ...[
                LinearProgressIndicator(
                  value: award.progress / award.target,
                  borderRadius: BorderRadius.circular(8),
                  minHeight: 12,
                  color: award.color,
                  backgroundColor: InkColors.line(context),
                  semanticsLabel: 'Achievement progress',
                ),
                const SizedBox(height: 8),
              ],
              Text(
                award.status,
                style: text.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ActionButton(
                label: 'Got it',
                onPressed: () => Navigator.pop(context),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Medallion extends StatelessWidget {
  const _Medallion(this.award, {required this.size});

  final _Award award;
  final double size;

  @override
  Widget build(BuildContext context) {
    final surface = InkColors.surface(context);
    final accent = award.color;
    final rim = Color.lerp(surface, accent, award.earned ? .92 : .38)!;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Color.lerp(surface, accent, award.earned ? .32 : .12),
                shape: BoxShape.circle,
                border: Border.all(width: size * .065, color: rim),
                boxShadow: [
                  BoxShadow(
                    color: Color.lerp(rim, Colors.black, .16)!,
                    offset: Offset(0, size * .045),
                  ),
                ],
              ),
            ),
          ),
          SendaIcon(award.icon, size: size * .7),
          PositionedDirectional(
            end: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: award.earned ? InkColors.green : InkColors.line(context),
                border: Border.all(width: 2, color: surface),
              ),
              child: Padding(
                padding: EdgeInsets.all(size * .07),
                child: Icon(
                  award.earned ? Icons.check_rounded : Icons.lock_rounded,
                  size: size * .21,
                  color: award.earned
                      ? accentLabel(context, InkColors.green)
                      : InkColors.text(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
