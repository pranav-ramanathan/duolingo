import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:senda/app/system_bars.dart';
import 'package:senda/art/fox.dart';
import 'package:senda/art/icons.dart';
import 'package:senda/audio/speech.dart';
import 'package:senda/core/model.dart';
import 'package:senda/lesson/answer.dart' show Answer, answerKey;
import 'package:senda/lesson/lesson_screen.dart';
import 'package:senda/library/library_screen.dart';
import 'package:senda/perf/perf.dart';
import 'package:senda/ui/kit.dart';
import 'package:senda/ui/src/depth_button.dart';
import 'package:senda/ui/src/foundation.dart'
    show accentLabel, controlLine, labelEdge, linkInk, lipFor, nunito;

import 'pair_round.dart';

part 'collections.dart';
part 'flashcards.dart';
part 'match_pairs.dart';

/// The shell owns the navigation bar and system back handling.
class PracticeScreen extends StatelessWidget {
  const PracticeScreen({super.key, required this.state});

  final LearningState state;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final review = state.reviewItems;
      final items = review.isEmpty ? state.currentLesson.items : review;
      final count = state.mistakes.length;
      final wordsDue = state.dueItems.length - count;

      void start(LessonMode mode) => _start(context, state, items, mode);

      return ListView(
        key: PageStorageKey('practice-${state.course.code}'),
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _FeaturedReview(onTap: () => start(LessonMode.review)),
          const _Section('Skills'),
          _LibraryButtons(state),
          _Skill('Speak', Glyph.microphone, () => start(LessonMode.speaking)),
          _Skill('Listen', Glyph.headphones, () => start(LessonMode.listening)),
          _Skill(
            'Mistakes',
            Glyph.mistake,
            () => _push(context, _CollectionScreen.mistakes(state)),
            count: count,
          ),
          _Skill(
            'Words',
            Glyph.words,
            () => _push(context, _CollectionScreen.words(state)),
            count: wordsDue,
          ),
          _Skill(
            'Match Pairs',
            Glyph.target,
            () => _push(context, _MatchPairsScreen(state)),
          ),
          const _Section('More practice'),
          _Skill('Timed practice', Glyph.timer, () => start(LessonMode.timed)),
          _Skill(
            'Unlimited practice',
            Glyph.infinity,
            () => _unlimited(context, state, items),
          ),
        ],
      );
    },
  );
}

Future<void> _push(BuildContext context, Widget page) {
  return Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => page));
}

Future<void> _start(
  BuildContext context,
  LearningState state,
  List<Phrase> items,
  LessonMode mode,
) {
  final trace = Perf.start(PerfOp.lessonOpen);
  final route = _push(
    context,
    LessonScreen(state: state, items: items, mode: mode),
  );
  trace?.finish();
  return route;
}

Future<void> _unlimited(
  BuildContext context,
  LearningState state,
  List<Phrase> items,
) async {
  // LessonScreen runs at most ten prompts. Finish the shuffled deck before
  // repeating any of them, and only offer a new round after earning credit.
  final deck = <Phrase>[];
  while (true) {
    if (!context.mounted) return;
    if (deck.isEmpty) {
      deck.addAll(items);
      deck.shuffle();
    }
    final round = deck.take(10).toList();
    deck.removeRange(0, round.length);
    final before = state.xp;
    await _start(context, state, round, LessonMode.review);
    if (!context.mounted || state.xp == before) return;
    final again = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              ActionButton(
                label: 'Another round',
                onPressed: () => Navigator.pop(context, true),
              ),
              const SizedBox(height: 8),
              ActionButton(
                label: 'Done',
                outlined: true,
                onPressed: () => Navigator.pop(context, false),
              ),
            ],
          ),
        ),
      ),
    );
    if (again != true) return;
  }
}

class _FeaturedReview extends StatelessWidget {
  const _FeaturedReview({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final header = Container(
      color: InkColors.blue,
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top,
        16,
        12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              const PositionedDirectional(
                end: 14,
                bottom: -40,
                child: SendaFox(size: 112, pose: FoxPose.listen),
              ),
              Container(
                constraints: const BoxConstraints(minHeight: 74),
                alignment: AlignmentDirectional.centerStart,
                padding: const EdgeInsetsDirectional.only(end: 120),
                child: Semantics(
                  header: true,
                  child: Text(
                    'Practice',
                    style: text.headlineMedium?.copyWith(
                      fontSize: 26,
                      color: accentLabel(context, InkColors.blue),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 9),
            decoration: BoxDecoration(
              color: InkColors.surface(context),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: lipFor(InkColors.blue),
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Personalized review',
                  style: text.titleLarge?.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 10),
                _ReviewButton(onTap: onTap),
              ],
            ),
          ),
        ],
      ),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemBarsFor(Brightness.dark),
      child: header,
    );
  }
}

class _ReviewButton extends StatelessWidget {
  const _ReviewButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DepthButton(
    label: 'Start review for 10 XP',
    fill: InkColors.blue,
    lip: lipFor(InkColors.blue),
    depth: 4,
    radius: const BorderRadius.all(Radius.circular(12)),
    onTap: onTap,
    insets: const EdgeInsets.only(bottom: 4),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    child: Center(
      heightFactor: 1,
      child: Text(
        'START +10 XP',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: accentLabel(context, InkColors.blue),
          shadows: labelEdge(
            accentLabel(context, InkColors.blue),
            lipFor(InkColors.blue),
          ),
        ),
      ),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
    child: Semantics(
      header: true,
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: InkColors.muted(context),
          fontSize: 15,
        ),
      ),
    ),
  );
}

class _LibraryButtons extends StatelessWidget {
  const _LibraryButtons(this.state);

  final LearningState state;

  @override
  Widget build(BuildContext context) {
    final surface = InkColors.surface(context);
    Widget entry({required bool radio}) {
      final title = radio ? 'Radio' : 'Stories';
      final accent = radio ? InkColors.orange : InkColors.purple;
      final edge = MediaQuery.highContrastOf(context)
          ? InkColors.muted(context)
          : Color.alphaBlend(accent.withValues(alpha: .5), surface);
      return DepthButton(
        label: title,
        value: radio ? 'Listen in Spanish' : 'Read in Spanish',
        fill: Color.alphaBlend(accent.withValues(alpha: .12), surface),
        lip: edge,
        border: edge,
        radius: const BorderRadius.all(Radius.circular(16)),
        onTap: () => _push(
          context,
          LibraryScreen(state: state, type: radio ? 'radio' : 'story'),
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 10, 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontSize: 18),
              ),
            ),
            const SizedBox(width: 6),
            SendaIcon(radio ? Glyph.radio : Glyph.book, size: 40),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 11),
      child: LayoutBuilder(
        builder: (context, bounds) {
          final stories = entry(radio: false);
          final radio = entry(radio: true);
          if (bounds.maxWidth < 310 ||
              MediaQuery.textScalerOf(context).scale(18) > 21) {
            return Column(
              children: [stories, const SizedBox(height: 11), radio],
            );
          }
          return Row(
            children: [
              Expanded(child: stories),
              const SizedBox(width: 12),
              Expanded(child: radio),
            ],
          );
        },
      ),
    );
  }
}

class _Skill extends StatelessWidget {
  const _Skill(this.title, this.glyph, this.onTap, {this.count = 0});

  final String title;
  final Glyph glyph;
  final VoidCallback onTap;
  final int count;

  @override
  Widget build(BuildContext context) {
    final line = controlLine(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 11),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          DepthButton(
            label: title,
            value: count > 0 ? '$count to review' : null,
            fill: InkColors.surface(context),
            border: line,
            lip: line,
            depth: 3,
            radius: const BorderRadius.all(Radius.circular(16)),
            onTap: onTap,
            padding: const EdgeInsetsDirectional.only(start: 26, end: 12),
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      title,
                      style: text.titleLarge?.copyWith(fontSize: 18),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ClipRect(
                  child: SizedBox(
                    height: 51,
                    width: 64,
                    child: OverflowBox(
                      alignment: Alignment.topCenter,
                      maxHeight: 64,
                      child: Transform.translate(
                        offset: const Offset(0, 2),
                        child: Transform.rotate(
                          angle: switch (glyph) {
                            Glyph.microphone => -.20,
                            Glyph.headphones => .22,
                            _ => 0,
                          },
                          child: SendaIcon(glyph, size: 64),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (count > 0)
            PositionedDirectional(
              end: -5,
              top: -6,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 24,
                      minHeight: 24,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFCC3038),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        width: 2,
                        color: InkColors.surface(context),
                      ),
                    ),
                    child: Text(
                      '$count',
                      textAlign: TextAlign.center,
                      style: text.labelSmall?.copyWith(color: Colors.white),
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
