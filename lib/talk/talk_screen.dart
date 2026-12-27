import 'dart:async';

import 'package:flutter/material.dart';
import 'package:senda/art/fox.dart';
import 'package:senda/core/model.dart';
import 'package:senda/core/text_asset.dart';
import 'package:senda/perf/perf.dart';
import 'package:senda/ui/kit.dart';
import 'package:senda/ui/src/depth_button.dart';

import 'dialogue.dart';
import 'free_talk.dart';
import 'history.dart';
import 'landscape.dart';
import 'session.dart';

/// Embedded in the shell. A practice session opens above the bottom tabs.
class TalkScreen extends StatelessWidget {
  const TalkScreen({super.key, required this.state});

  final LearningState state;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => _Catalogue(key: ObjectKey(state), state: state),
  );
}

class _Catalogue extends StatefulWidget {
  const _Catalogue({super.key, required this.state});
  final LearningState state;

  @override
  State<_Catalogue> createState() => _CatalogueState();
}

class _CatalogueState extends State<_Catalogue> {
  AssetBundle? _assets;
  late Future<List<Scene>> _scenes;
  final _pages = <Route<void>>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final assets = DefaultAssetBundle.of(context);
    if (_assets != assets) {
      _assets = assets;
      _load();
    }
  }

  void _load() {
    final code = widget.state.course.code;
    _scenes = Perf.read(
      PerfOp.talkRead,
      () => readTextAsset(_assets!, 'assets/conversations/$code.json'),
    ).then((source) => Perf.sync(PerfOp.talkParse, () => Scene.parse(source)));
  }

  // Talk opens above the tabs. Do not leave the old learner's pages on
  // the root navigator if the app replaces the active profile.
  @override
  void dispose() {
    if (_pages.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final page in _pages.toList().reversed) {
          final navigator = page.navigator;
          if (!page.isActive || navigator == null) continue;
          // A recent-turns sheet can still show transient dictation.
          // Dismiss only dialogs owned by this page, leaving other tabs alone.
          navigator.popUntil(
            (route) => !identical(route.settings.arguments, page),
          );
          navigator.removeRoute(page);
        }
      });
    }
    super.dispose();
  }

  void _push(Widget screen) {
    final page = MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => screen,
    );
    _pages.add(page);
    unawaited(
      Navigator.of(
        context,
        rootNavigator: true,
      ).push(page).whenComplete(() => _pages.remove(page)),
    );
  }

  void _open(Scene scene, {required bool call, bool recap = false}) => _push(
    ConversationScreen(
      scene: scene,
      state: widget.state,
      startInCall: call,
      openRecap: recap,
    ),
  );

  void _history(List<Scene> scenes) => _push(
    ConversationHistory(
      state: widget.state,
      scenes: scenes,
      onReview: (scene) => _open(scene, call: false, recap: true),
    ),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Scene>>(
    future: _scenes,
    builder: (context, result) {
      if (result.hasError) {
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const SendaFox(size: 108, pose: FoxPose.think),
                Text(
                  'We couldn’t open the ${widget.state.course.name} scenes.',
                  textAlign: TextAlign.center,
                ),
                TextButton(
                  onPressed: () => setState(_load),
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        );
      }
      final scenes = result.data;
      if (scenes == null) {
        return const Center(child: CircularProgressIndicator());
      }
      final done = widget.state.completedRoleplays;
      final past = [
        for (final scene in scenes)
          if (done.contains(scene.id) && !scene.id.startsWith('library/'))
            scene,
      ];
      final remaining = scenes.where((s) => !done.contains(s.id));
      final next = remaining.firstOrNull ?? scenes.first;
      final text = Theme.of(context).textTheme;
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            itemCount: scenes.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('Talk', style: text.headlineLarge),
                          if (past.isNotEmpty)
                            TextButton.icon(
                              onPressed: () => _history(past),
                              icon: const Icon(Icons.history_rounded),
                              label: const Text('History'),
                            )
                          else
                            Text(
                              widget.state.course.name,
                              style: text.titleMedium?.copyWith(
                                color: InkColors.muted(context),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _CallPreview(
                      scene: next,
                      onCall: () => _open(next, call: true),
                    ),
                    if (widget.state.course.code == 'es') ...[
                      const SizedBox(height: 12),
                      Card(
                        margin: EdgeInsets.zero,
                        child: ListTile(
                          leading: const Icon(Icons.forum_outlined),
                          title: const Text('Free Talk'),
                          subtitle: const Text('Open-ended · Spanish'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () =>
                              _push(FreeTalkScreen(state: widget.state)),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          Text('Roleplay', style: text.headlineMedium),
                          Text(
                            '${scenes.length - remaining.length}/${scenes.length} done',
                            style: text.titleSmall?.copyWith(
                              color: InkColors.muted(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pick a guided scene to chat or tap the phone to call.',
                      style: text.bodySmall?.copyWith(
                        color: InkColors.muted(context),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                );
              }
              final scene = scenes[index - 1];
              return _SceneTile(
                scene: scene,
                done: done.contains(scene.id),
                onChat: () => _open(scene, call: false),
                onCall: () => _open(scene, call: true),
              );
            },
          ),
        ),
      );
    },
  );
}

class _CallPreview extends StatelessWidget {
  const _CallPreview({required this.scene, required this.onCall});

  final Scene scene;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.brightness == Brightness.dark
        ? Colors.white
        : const Color(0xFF12395B);
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Landscape(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    flex: 6,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Video call',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: color,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          scene.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: color,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Offline • No camera',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: color,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Flexible(
                    flex: 5,
                    child: FittedBox(child: SendaFox(size: 150)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              DepthButton(
                label: 'Call Senda',
                onTap: onCall,
                fill: Colors.white,
                lip: const Color(0xFF3FA356),
                depth: 4,
                minHeight: 52,
                radius: BorderRadius.circular(16),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.call_rounded, color: Color(0xFF12395B)),
                      const SizedBox(width: 8),
                      Text(
                        'CALL SENDA',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: const Color(0xFF12395B),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SceneTile extends StatelessWidget {
  const _SceneTile({
    required this.scene,
    required this.done,
    required this.onChat,
    required this.onCall,
  });

  final Scene scene;
  final bool done;
  final VoidCallback onChat;
  final VoidCallback onCall;

  (IconData, Color) get _art {
    final title = scene.title.toLowerCase();
    bool has(String pattern) => RegExp(pattern).hasMatch(title);
    if (has('coffee|breakfast')) {
      return (Icons.local_cafe_rounded, InkColors.orange);
    }
    if (has('train|ticket|station')) {
      return (Icons.train_rounded, InkColors.blue);
    }
    if (has('fruit|apple')) return (Icons.apple_rounded, InkColors.red);
    if (has('book club')) return (Icons.menu_book_rounded, InkColors.purple);
    if (has('room|hotel')) return (Icons.hotel_rounded, InkColors.purple);
    if (has('lunch|dinner')) {
      return (Icons.restaurant_rounded, InkColors.orange);
    }
    if (has('cat')) return (Icons.pets_rounded, InkColors.purple);
    if (has('walk')) return (Icons.directions_walk_rounded, InkColors.green);
    if (has('rain')) return (Icons.umbrella_rounded, InkColors.blue);
    if (has('octopus')) return (Icons.waves_rounded, InkColors.blue);
    return (Icons.people_alt_rounded, InkColors.blue);
  }

  @override
  Widget build(BuildContext context) {
    final (icon, color) = _art;
    final text = Theme.of(context).textTheme;
    final line = InkColors.line(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: line, offset: const Offset(0, 3))],
        ),
        child: Material(
          clipBehavior: Clip.antiAlias,
          color: InkColors.surface(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: line, width: 2),
          ),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  label: done ? 'Completed. Chat about' : 'Chat about',
                  child: InkWell(
                    onTap: onChat,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 14, 4, 14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              color: color.withValues(alpha: .18),
                            ),
                            child: Icon(
                              icon,
                              size: 28,
                              color:
                                  Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? color
                                  : Color.lerp(color, Colors.black, .36),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        scene.title,
                                        style: text.titleMedium,
                                      ),
                                    ),
                                    if (done)
                                      const Padding(
                                        padding: EdgeInsets.only(left: 4),
                                        child: Icon(
                                          Icons.check_circle_rounded,
                                          color: InkColors.green,
                                          size: 20,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  scene.goal,
                                  style: text.bodySmall?.copyWith(
                                    color: InkColors.muted(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: IconButton(
                  tooltip: 'Call Senda · ${scene.title}',
                  onPressed: onCall,
                  icon: const Icon(Icons.call_rounded),
                  style: IconButton.styleFrom(
                    foregroundColor: Theme.of(
                      context,
                    ).textButtonTheme.style?.foregroundColor?.resolve({}),
                    backgroundColor: InkColors.blue.withValues(alpha: .12),
                    minimumSize: const Size.square(48),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
