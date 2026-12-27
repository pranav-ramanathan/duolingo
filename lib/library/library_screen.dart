import 'dart:async';

import 'package:flutter/material.dart';
import 'package:senda/art/fox.dart';
import 'package:senda/art/icons.dart';
import 'package:senda/core/model.dart';
import 'package:senda/core/text_asset.dart';
import 'package:senda/ui/kit.dart';
import 'package:senda/ui/src/depth_button.dart';

import 'episode.dart';
import 'player.dart';

/// Push this page above the app's tabs. Both catalogues use the Spanish asset.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.state, required this.type})
    : assert(type == 'story' || type == 'radio');

  final LearningState state;
  final String type;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  AssetBundle? _bundle;
  late Future<List<Episode>> _episodes;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bundle = DefaultAssetBundle.of(context);
    if (_bundle != bundle) {
      _bundle = bundle;
      _load();
    }
  }

  void _load() {
    _episodes = readTextAsset(
      _bundle!,
      'assets/library/es.json',
    ).then(Episode.parse);
  }

  bool get _radio => widget.type == 'radio';

  void _open(Episode episode) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => EpisodePlayer(episode: episode, state: widget.state),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_radio ? 'Radio' : 'Stories'),
      actions: const [
        Padding(
          padding: EdgeInsetsDirectional.only(end: 16),
          child: CourseFlag('es', size: 30),
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: FutureBuilder<List<Episode>>(
            future: _episodes,
            builder: _catalogue,
          ),
        ),
      ),
    ),
  );

  Widget _catalogue(
    BuildContext context,
    AsyncSnapshot<List<Episode>> snapshot,
  ) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const CircularProgressIndicator(
        semanticsLabel: 'Loading Spanish library',
      );
    }
    final episodes = snapshot.data
        ?.where((e) => e.type == widget.type)
        .toList();
    if (episodes == null || episodes.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const SendaFox(size: 112, pose: FoxPose.think),
            Text(
              _radio
                  ? 'We couldn’t open the radio episodes.'
                  : 'We couldn’t open the stories.',
              textAlign: TextAlign.center,
            ),
            TextButton(
              onPressed: () => setState(_load),
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final done = widget.state.completedRoleplays;
        final count = episodes.where((e) => done.contains(e.progressId)).length;
        final rows = <Widget>[
          _LibraryHeader(radio: _radio, count: count, total: episodes.length),
        ];
        for (final level in Episode.levels.entries) {
          final group = episodes.where((e) => e.level == level.key);
          if (group.isEmpty) continue;
          rows.add(
            Padding(
              padding: const EdgeInsets.only(top: 22, bottom: 12),
              child: Semantics(
                header: true,
                child: Text(
                  '${level.key} · ${level.value}',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
            ),
          );
          for (final episode in group) {
            rows.add(
              _EpisodeTile(
                episode: episode,
                done: done.contains(episode.progressId),
                onOpen: () => _open(episode),
              ),
            );
          }
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
          children: rows,
        );
      },
    );
  }
}

class _LibraryHeader extends StatelessWidget {
  const _LibraryHeader({
    required this.radio,
    required this.count,
    required this.total,
  });

  final bool radio;
  final int count;
  final int total;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: (radio ? InkColors.orange : InkColors.purple).withValues(
          alpha: .16,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    radio ? 'Listen in Spanish' : 'Read in Spanish',
                    style: text.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text('$count of $total complete', style: text.titleSmall),
                  const SizedBox(height: 6),
                  ExcludeSemantics(
                    child: LessonProgress(progress: count / total),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SendaFox(size: 98, pose: radio ? FoxPose.listen : FoxPose.read),
          ],
        ),
      ),
    );
  }
}

class _EpisodeTile extends StatelessWidget {
  const _EpisodeTile({
    required this.episode,
    required this.done,
    required this.onOpen,
  });

  final Episode episode;
  final bool done;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final line = MediaQuery.highContrastOf(context)
        ? InkColors.muted(context)
        : InkColors.line(context);
    final reward = done ? 'Completed' : '+${Episode.xp} XP';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DepthButton(
        label:
            '${episode.title}. ${episode.subtitle}. ${episode.level}. $reward',
        onTap: onOpen,
        fill: InkColors.surface(context),
        border: line,
        lip: line,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            SendaIcon(episode.isRadio ? Glyph.radio : Glyph.book, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(episode.title, style: text.titleLarge),
                  const SizedBox(height: 2),
                  Text(
                    episode.subtitle,
                    style: text.bodySmall?.copyWith(
                      color: InkColors.muted(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(reward, style: text.labelMedium),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              done ? Icons.check_circle_rounded : Icons.chevron_right_rounded,
              color: done ? InkColors.green : InkColors.muted(context),
              size: 26,
            ),
          ],
        ),
      ),
    );
  }
}
