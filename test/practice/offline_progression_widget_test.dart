import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/lesson/lesson_screen.dart';
import 'package:senda/practice/practice_screen.dart';
import 'package:senda/talk/dialogue.dart';
import 'package:senda/talk/free_talk.dart';
import 'package:senda/talk/session.dart';
import 'package:senda/ui/kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ControlledPreferences extends Fake implements SharedPreferences {
  final Map<String, String> _saved = {};
  Future<bool> Function()? beforeWrite;

  @override
  Object? get(String key) => _saved[key];

  @override
  Future<bool> setString(String key, String value) async {
    if (await beforeWrite?.call() == false) return false;
    _saved[key] = value;
    return true;
  }
}

class _TestBundle extends Fake implements AssetBundle {
  _TestBundle(this.source);
  final String source;

  @override
  Future<ByteData> load(String key) async {
    final bytes = utf8.encode('!$source!');
    return ByteData.sublistView(bytes, 1, bytes.length - 1);
  }
}

final _courseSource = File('assets/course/es.json').readAsStringSync();
final _course = Course.fromJson(jsonDecode(_courseSource));
final _scenes = Scene.parse(
  File('assets/conversations/es.json').readAsStringSync(),
);

Future<LearningState> _loadState(
  _ControlledPreferences prefs, {
  DateTime Function()? now,
}) async {
  final state = await LearningState.load(
    bundle: _TestBundle(_courseSource),
    openPreferences: () async => prefs,
    now: now ?? () => DateTime(2026, 3, 8, 9),
  );
  return state;
}

Future<void> _show(WidgetTester tester, Widget child) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(420, 900);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: sendaTheme(Brightness.light),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: (_) => child)),
              child: const Text('OPEN'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('OPEN'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Free Talk waits for storage and retries without duplicate XP', (
    tester,
  ) async {
    final prefs = _ControlledPreferences();
    final state = await _loadState(prefs);
    addTearDown(state.dispose);
    await state.configure(sound: false);
    await _show(tester, FreeTalkScreen(state: state));
    await tester.tap(find.text('Café & Food'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Un té, por favor.');
    await tester.tap(find.byTooltip('Send reply'));
    await tester.pumpAndSettle();

    final gate = Completer<bool>();
    prefs.beforeWrite = () => gate.future;
    await tester.tap(find.text('End'));
    await tester.pump();
    expect(find.text('Recap'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await tester.tap(find.text('End'));
    await tester.pump();
    gate.complete(false);
    await tester.pumpAndSettle();
    expect(find.text('1 reply · +2 XP'), findsOneWidget);
    expect(state.saveFailed, isTrue);
    prefs.beforeWrite = null;
    await tester.tap(find.text('Retry save'));
    await tester.pumpAndSettle();
    expect(find.text('Retry save'), findsNothing);
    expect(state.xp, 2);
    final reopened = await _loadState(prefs);
    addTearDown(reopened.dispose);
    expect(reopened.xp, 2);
  });

  testWidgets(
    'Match Pairs waits for XP persistence and retries without duplicate credit',
    (tester) async {
      final prefs = _ControlledPreferences();
      final state = await _loadState(prefs);
      addTearDown(state.dispose);
      await state.configure(sound: false);

      await _show(tester, PracticeScreen(state: state));
      await tester.tap(find.text('Match Pairs'));
      await tester.pumpAndSettle();

      final coffee = _course.lessons.first.items.first;
      await tester.tap(find.text(coffee.target));
      await tester.pump();
      await tester.tap(find.text(coffee.english));
      await tester.pump();

      final gate = Completer<bool>();
      prefs.beforeWrite = () => gate.future;
      await tester.pump(const Duration(seconds: 60));
      await tester.pump();

      expect(find.text('SAVING…'), findsOneWidget);
      await tester.tap(find.text('SAVING…'));
      await tester.pump();
      expect(find.text('Time’s up!'), findsOneWidget);

      gate.complete(false);
      await tester.pumpAndSettle();

      expect(state.xp, 2);
      expect(state.saveFailed, isTrue);
      expect(find.text('RETRY SAVE'), findsOneWidget);
      expect(
        find.text('Progress is in memory. Saving to this device failed.'),
        findsOneWidget,
      );

      prefs.beforeWrite = null;
      await tester.tap(find.text('RETRY SAVE'));
      await tester.pumpAndSettle();

      expect(state.saveFailed, isFalse);
      expect(state.xp, 2);
      expect((await _loadState(prefs)).xp, 2);

      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();
      expect(find.text('Time’s up!'), findsNothing);
    },
  );

  testWidgets(
    'ConversationScreen waits for XP persistence and retries without duplicate credit',
    (tester) async {
      final prefs = _ControlledPreferences();
      final state = await _loadState(prefs);
      addTearDown(state.dispose);
      await state.configure(sound: false);
      final scene = _scenes.first;

      await _show(
        tester,
        ConversationScreen(scene: scene, state: state, startInCall: false),
      );

      for (final turn in scene.turns.take(scene.turns.length - 1)) {
        await tester.enterText(find.byType(TextField), turn.replies.first);
        await tester.pump();
        await tester.tap(find.byTooltip('Send reply'));
        await tester.pump();
      }

      final gate = Completer<bool>();
      prefs.beforeWrite = () => gate.future;
      await tester.enterText(
        find.byType(TextField),
        scene.turns.last.replies.first,
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Send reply'));
      await tester.pump();

      expect(find.text('SAVING…'), findsOneWidget);
      await tester.tap(find.text('SAVING…'));
      await tester.pump();
      expect(find.text('Scene complete!'), findsOneWidget);

      gate.complete(false);
      await tester.pumpAndSettle();

      expect(state.xp, 10);
      expect(state.saveFailed, isTrue);
      expect(find.text('RETRY SAVE'), findsOneWidget);
      expect(find.textContaining('in memory'), findsWidgets);

      prefs.beforeWrite = null;
      await tester.tap(find.text('RETRY SAVE'));
      await tester.pumpAndSettle();

      expect(state.saveFailed, isFalse);
      expect(state.xp, 10);
      expect((await _loadState(prefs)).xp, 10);

      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();
      expect(find.text('Scene complete!'), findsNothing);
    },
  );

  testWidgets(
    'Flashcards ignores rapid duplicate Next taps without throwing RangeError',
    (tester) async {
      final state = LearningState.inMemory(courses: [_course]);
      addTearDown(state.dispose);
      await state.configure(sound: false);

      await _show(tester, PracticeScreen(state: state));
      await tester.tap(find.text('Words'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('FLASHCARDS'));
      await tester.pumpAndSettle();

      // Advance to card 4 of 5.
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('NEXT'));
        await tester.pump();
      }
      expect(find.text('4 of 5'), findsOneWidget);

      // Tap Next twice before pumping a frame (simulating a stale tap).
      final next = find.text('NEXT');
      await tester.tap(next);
      await tester.tap(next, warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('5 of 5'), findsOneWidget);
      expect(find.text('DONE'), findsOneWidget);
    },
  );

  testWidgets(
    'Timed lesson preserves keyboard mode and typed draft on Finish untimed',
    (tester) async {
      final state = LearningState.inMemory(courses: [_course]);
      addTearDown(state.dispose);
      await state.configure(sound: false);

      final items = _course.lessons.first.items.take(2).toList();
      await _show(
        tester,
        LessonScreen(state: state, mode: LessonMode.timed, items: items),
      );

      // First prompt is multiple choice; pick the right translation and advance.
      await tester.tap(find.text(items.first.english));
      await tester.pump();
      await tester.tap(find.text('CHECK'));
      await tester.pump();
      await tester.tap(find.text('CONTINUE'));
      await tester.pumpAndSettle();

      // Switch second prompt to keyboard mode and type a partial draft.
      await tester.tap(find.byTooltip('Use keyboard'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Buenos dí');
      await tester.pump();

      // Expire the 60-second timer.
      await tester.pump(const Duration(seconds: 60));
      await tester.pumpAndSettle();
      expect(find.text('Time’s up!'), findsOneWidget);

      // Choose Finish untimed and verify draft + keyboard mode survive.
      await tester.tap(find.text('FINISH UNTIMED'));
      await tester.pumpAndSettle();

      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller?.text, 'Buenos dí');
    },
  );
}
