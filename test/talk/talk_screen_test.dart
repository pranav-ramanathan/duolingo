import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/art/fox.dart';
import 'package:senda/core/model.dart';
import 'package:senda/talk/call_stage.dart';
import 'package:senda/talk/dialogue.dart';
import 'package:senda/talk/talk_screen.dart';
import 'package:senda/ui/kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/fixtures.dart';

const _channel = MethodChannel('dev.pranavr.senda/speech');
const _prompt = '¡Buenos días! ¿Qué le pongo?';
const _second = '¿Solo o con leche?';

// Load the real catalogue outside the widget test's fake clock. Flutter
// decodes assets of 50 KiB or more on a separate isolate.
const _catalogue = 'assets/conversations/es.json';
late final _TalkBundle _assets;

class _TalkBundle extends CachingAssetBundle {
  _TalkBundle(this.source);
  final String source;

  @override
  Future<ByteData> load(String key) async {
    if (key == _catalogue) return ByteData.sublistView(utf8.encode(source));
    return rootBundle.load(key);
  }
}

void audio(Future<Object?> Function(MethodCall) handler) {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_channel, handler);
  addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
}

Future<LearningState> showTalk(
  WidgetTester tester, {
  Brightness brightness = Brightness.light,
  double scale = 1,
  bool sound = true,
  LearningState? learner,
}) async {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.padding = const FakeViewPadding(top: 72, bottom: 72);
  addTearDown(tester.view.reset);
  final state =
      learner ??
      LearningState.inMemory(
        courses: [
          Course.fromJson(
            jsonDecode(File('assets/course/es.json').readAsStringSync()),
          ),
        ],
      );
  if (learner == null) await state.configure(sound: sound);
  addTearDown(state.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: sendaTheme(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: true,
          textScaler: TextScaler.linear(scale),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: DefaultAssetBundle(
          bundle: _assets,
          child: SafeArea(child: TalkScreen(state: state)),
        ),
        bottomNavigationBar: const SizedBox(height: 72),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return state;
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> send(WidgetTester tester, String answer) async {
  await tester.enterText(find.byType(TextField), answer);
  await tester.pump();
  await tap(tester, find.byTooltip('Send reply'));
}

Future<void> finishScene(LearningState state, Scene scene) async {
  final dialogue = Dialogue(scene);
  for (final turn in scene.turns) {
    dialogue.submit(turn.replies.last);
  }
  await state.completeRoleplay(scene.id, recap: dialogue.recap(call: false));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    _assets = _TalkBundle(await rootBundle.loadString(_catalogue));
    final font = FontLoader('Nunito')
      ..addFont(rootBundle.load('assets/fonts/Nunito-Variable.ttf'));
    await font.load();
  });

  testWidgets('Free Talk badge follows Nano readiness and fallback', (
    tester,
  ) async {
    const channel = MethodChannel('dev.pranavr.senda/on_device_llm');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isAvailable') return true;
      return 'invalid';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    SharedPreferences.setMockInitialValues({});
    final state = await LearningState.load(bundle: CourseBundle());
    await showTalk(tester, learner: state);
    await tap(tester, find.text('Free Talk'));
    await tap(tester, find.text('Café & Food'));
    expect(find.text('On-device AI'), findsOneWidget);
    await send(tester, 'Un café.');
    expect(find.text('Offline Tutor'), findsOneWidget);
    expect(find.text('Un café.'), findsOneWidget);
  });

  testWidgets('Free Talk edits hints, toggles notes and saves only XP', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await LearningState.load(bundle: CourseBundle());
    await showTalk(tester, learner: state);
    await tap(tester, find.text('Free Talk'));
    await tap(tester, find.text('Café & Food'));
    await tap(tester, find.text('Un café con leche.'));
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Un café con leche.',
    );
    const message = 'Quisiera un cafe con canela.';
    await send(tester, message);
    expect(find.text(message), findsOneWidget);
    expect(find.textContaining('“café”'), findsOneWidget);
    await tap(tester, find.byTooltip('Hide coaching'));
    expect(find.textContaining('“café”'), findsNothing);
    await tap(tester, find.byTooltip('Show coaching'));
    await tap(tester, find.text('Para llevar, gracias.'));
    await tap(tester, find.byTooltip('Send reply'));
    expect(find.textContaining('prefieres pagar'), findsOneWidget);
    await tap(tester, find.text('End'));
    expect(find.text('2 replies · +4 XP'), findsOneWidget);
    await tap(tester, find.text('Done'));
    expect(state.completedRoleplays, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    for (final key in prefs.getKeys()) {
      expect(prefs.get(key).toString(), isNot(contains(message)));
    }
    final reopened = await LearningState.load(bundle: CourseBundle());
    addTearDown(reopened.dispose);
    expect(reopened.xp, 4);
  });

  testWidgets(
    'Free Talk supports playback, dictation and keyboard fallback in dark mode',
    (tester) async {
      var heard = '';
      var attempts = 0;
      audio((call) async {
        if (call.method == 'speak') {
          heard = (call.arguments as Map)['text'] as String;
        }
        if (call.method == 'listen') {
          return attempts++ == 0 ? null : 'Viajo en tren';
        }
        return true;
      });
      await showTalk(tester, brightness: Brightness.dark);
      await tap(tester, find.text('Free Talk'));
      await tap(tester, find.text('Intermediate'));
      await tap(tester, find.text('Travel & Directions'));
      await tap(tester, find.byTooltip('Hear Spanish'));
      expect(heard, '¿Adónde quieres viajar?');
      await tap(tester, find.byTooltip('Speak Spanish'));
      expect(find.textContaining('No speech detected'), findsOneWidget);
      await tap(tester, find.byTooltip('Speak Spanish'));
      expect(find.text('Viajo en tren'), findsOneWidget);
      await tap(tester, find.byTooltip('Send reply'));
      expect(find.textContaining('Con quién'), findsOneWidget);
    },
  );

  testWidgets('older completions open as model dialogues without extra XP', (
    tester,
  ) async {
    final state = await showTalk(tester);
    await state.completeRoleplay('library/story');
    await tester.pumpAndSettle();
    expect(find.text('History'), findsNothing);
    await state.completeRoleplay('Coffee to go');
    await tester.pumpAndSettle();
    expect(find.text('History'), findsOneWidget);
    await tap(tester, find.text('History'));
    expect(find.text('library/story'), findsNothing);
    expect(find.text('Model dialogue'), findsOneWidget);
    await tap(tester, find.text('Model dialogue'));
    expect(find.text('Model dialogue'), findsOneWidget);
    expect(find.text(_prompt), findsOneWidget);
    expect(find.text('Un café, por favor.'), findsOneWidget);
    expect(find.text('Accepted reply'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(state.xp, 20);
  });

  testWidgets(
    'whole dialogue playback follows saved choices and stops on cue',
    (tester) async {
      final spoken = <String>[];
      final pending = Completer<bool>();
      var interrupted = false;
      var stops = 0;
      audio((call) async {
        if (call.method == 'stop') {
          stops++;
          return null;
        }
        expect(call.method, 'speak');
        expect(call.arguments['locale'], 'es-ES');
        spoken.add(call.arguments['text']);
        if (interrupted) return pending.future;
        return true;
      });
      final state = await showTalk(tester, sound: false);
      final scene = Scene.parse(_assets.source).first;
      await finishScene(state, scene);
      await tester.pumpAndSettle();
      await tap(tester, find.text('History'));
      await tap(tester, find.text(scene.title));
      expect(find.byTooltip('Play conversation'), findsOneWidget);
      await tap(tester, find.byTooltip('Play conversation'));
      expect(spoken, [
        for (final turn in scene.turns) ...[turn.prompt, turn.replies.last],
      ]);
      interrupted = true;
      spoken.clear();
      await tap(tester, find.byTooltip('Play conversation'));
      await tap(tester, find.byTooltip('Stop playback'));
      pending.complete(true);
      await tester.pumpAndSettle();
      expect(spoken, [scene.turns.first.prompt]);
      expect(stops, 1);
      expect(state.xp, 10);
    },
  );

  testWidgets(
    'a call survives restart as approved Spanish and can be retried in chat',
    (tester) async {
      const mistake = 'No soy de aquí, mi número es 5550123';
      const dictation = 'QUISIERA UN CAFE!!!';
      final responses = [
        mistake,
        dictation,
        'No, gracias',
        'Para llevar',
        'Con tarjeta',
      ];
      final spoken = <Map>[];
      audio((call) async {
        if (call.method == 'listen') return responses.removeAt(0);
        if (call.method == 'speak') spoken.add(call.arguments as Map);
        return true;
      });
      SharedPreferences.setMockInitialValues({});
      final learner = await LearningState.load(bundle: CourseBundle());
      await learner.configure(sound: false);
      await showTalk(tester, learner: learner);
      await tap(tester, find.text('CALL SENDA'));
      await tap(tester, find.text('TAP TO SPEAK'));
      await tap(tester, find.text('TAP TO SPEAK'));
      await tap(tester, find.text('Replies'));
      await tap(tester, find.text('Con leche.'));
      for (var i = 0; i < 3; i++) {
        await tap(tester, find.text('TAP TO SPEAK'));
      }
      expect(find.text('Scene complete!'), findsOneWidget);
      expect(find.text(mistake), findsOneWidget);
      await tap(tester, find.text('DONE'));
      await tester.pumpWidget(const SizedBox.shrink());
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      for (final key in prefs.getKeys()) {
        final raw = prefs.getString(key)!;
        expect(raw, isNot(contains(mistake)));
        expect(raw, isNot(contains(dictation)));
        expect(raw, isNot(contains('Con leche.')));
      }

      final reopened = await LearningState.load(bundle: CourseBundle());
      await showTalk(tester, learner: reopened);
      await tap(tester, find.text('History'));
      expect(find.text('Call • 4/5 on first try'), findsOneWidget);
      await tap(tester, find.text('Coffee to go'));
      expect(find.text('Last call'), findsOneWidget);
      expect(find.text('Model correction • Retried'), findsOneWidget);
      expect(find.text('Quisiera un café.'), findsOneWidget);
      expect(find.text(mistake), findsNothing);
      expect(find.text(dictation), findsNothing);
      expect(find.textContaining("At a counter, 'poner'"), findsOneWidget);
      expect(find.text('Good morning! What can I get you?'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(spoken, isEmpty);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await tap(tester, find.byTooltip('Replay prompt').first);
      await tap(tester, find.byTooltip('Replay reply').first);
      expect(spoken.map((args) => args['text']), [
        _prompt,
        'Quisiera un café.',
      ]);
      expect(spoken.map((args) => args['locale']), everyElement('es-ES'));
      await tester.drag(find.byType(ListView).last, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(find.text('Accepted reply • With help'), findsOneWidget);
      expect(find.text('Con leche.'), findsOneWidget);
      await tap(tester, find.text('CHAT AGAIN'));
      for (final answer in [
        'Por favor, un café.',
        'Con leche',
        'No, gracias',
        'Para llevar',
        'Con tarjeta',
      ]) {
        await send(tester, answer);
      }
      expect(find.textContaining('Practiced again'), findsOneWidget);
      expect(reopened.xp, 10);
      await tap(tester, find.text('DONE'));
      expect(find.text('Roleplay • 5/5 on first try'), findsOneWidget);
      await tap(tester, find.text('Coffee to go'));
      expect(find.text('Por favor, un café.'), findsOneWidget);
      expect(find.text('Last roleplay'), findsOneWidget);
      expect(find.textContaining('Retried'), findsNothing);
    },
  );

  testWidgets('history orders by last practice and confirms clearing details', (
    tester,
  ) async {
    final state = await showTalk(tester);
    final scenes = Scene.parse(_assets.source);
    await finishScene(state, scenes.first);
    await finishScene(state, scenes.last);
    await finishScene(state, scenes.first);
    await tester.pumpAndSettle();
    await tap(tester, find.text('History'));
    expect(
      tester.getTopLeft(find.text(scenes.first.title)).dy,
      lessThan(tester.getTopLeft(find.text(scenes.last.title)).dy),
    );
    await tap(tester, find.text(scenes.last.title));
    expect(find.text(scenes.last.turns.first.replies.last), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Clear recap details'));
    await tap(tester, find.text('Cancel'));
    expect(state.roleplayRecaps, hasLength(2));
    await tap(tester, find.byTooltip('Clear recap details'));
    await tap(tester, find.text('Clear details'));
    expect(state.roleplayRecaps, isEmpty);
    expect(state.xp, 20);
    expect(state.completedRoleplays, hasLength(2));
    expect(find.text('Model dialogue'), findsNWidgets(2));
    expect(find.byTooltip('Clear recap details'), findsNothing);
  });

  testWidgets('switching learners closes history and stops a pending replay', (
    tester,
  ) async {
    final pending = Completer<bool>();
    var stops = 0;
    audio((call) async {
      if (call.method == 'speak') return pending.future;
      if (call.method == 'stop') stops++;
      return null;
    });
    final first = await showTalk(tester);
    await finishScene(first, Scene.parse(_assets.source).first);
    await tester.pumpAndSettle();
    await tap(tester, find.text('History'));
    await tap(tester, find.text('Coffee to go'));
    await tap(tester, find.byTooltip('Replay reply').first);
    final second = await showTalk(tester);
    pending.complete(false);
    await tester.pumpAndSettle();
    expect(stops, 1);
    expect(find.text('Talk'), findsOneWidget);
    expect(find.text('History'), findsNothing);
    expect(find.text('Last roleplay'), findsNothing);
    expect(find.textContaining('Audio unavailable'), findsNothing);
    expect(second.roleplayRecaps, isEmpty);
    expect(first.roleplayRecaps, hasLength(1));
  });

  testWidgets('pausing a retry keeps the recap and promises no second payout', (
    tester,
  ) async {
    final state = await showTalk(tester);
    await finishScene(state, Scene.parse(_assets.source).first);
    await tester.pumpAndSettle();
    final original = state.roleplayRecaps['Coffee to go'];
    await tap(tester, find.text('History'));
    await tap(tester, find.text('Coffee to go'));
    await tap(tester, find.text('CHAT AGAIN'));
    await send(tester, 'Quisiera un café.');
    await tap(tester, find.byTooltip('End roleplay'));
    expect(find.textContaining('Finish the scene to earn XP'), findsNothing);
    expect(find.textContaining('Already completed'), findsOneWidget);
    await tap(tester, find.text('DONE'));
    expect(state.roleplayRecaps['Coffee to go'], same(original));
    expect(state.xp, 10);
  });

  testWidgets('switching learners also dismisses private recent turns', (
    tester,
  ) async {
    const private = 'Private speech in an unfinished retry';
    audio((call) async => call.method == 'listen' ? private : true);
    final first = await showTalk(tester, sound: false);
    await finishScene(first, Scene.parse(_assets.source).first);
    await tester.pumpAndSettle();
    await tap(tester, find.text('History'));
    await tap(tester, find.text('Coffee to go'));
    await tap(tester, find.text('CALL AGAIN'));
    await tap(tester, find.text('TAP TO SPEAK'));
    await tap(tester, find.byTooltip('Recent turns'));
    expect(find.text(private), findsWidgets);
    await showTalk(tester);
    expect(find.text(private), findsNothing);
    expect(find.text('Recent turns'), findsNothing);
    expect(find.text('Talk'), findsOneWidget);
  });

  testWidgets(
    'chat offers hints and accepts typed answers, then reviews every turn',
    (tester) async {
      final state = await showTalk(tester);
      await tap(tester, find.text('Coffee to go').last);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      expect(find.text(_prompt), findsOneWidget);
      await tap(tester, find.text('Translate'));
      expect(find.text('Good morning! What can I get you?'), findsOneWidget);
      await send(tester, 'Una jirafa enorme.');
      expect(find.textContaining('Could you try that again?'), findsOneWidget);
      expect(find.text(_second), findsNothing);
      expect(state.xp, 0);
      await tap(tester, find.text('Hint'));
      expect(find.text('Ask for a coffee politely.'), findsOneWidget);
      await tap(tester, find.text('SHOW REPLIES'));
      await tap(tester, find.text('Quisiera un café.'));
      expect(find.text(_second), findsOneWidget);
      expect(find.textContaining("At a counter, 'poner'"), findsOneWidget);
      for (final reply in [
        'Con leche',
        'No, gracias.',
        'Para llevar',
        'Con tarjeta',
      ]) {
        await send(tester, reply);
      }
      expect(find.text('Scene complete!'), findsOneWidget);
      expect(find.textContaining('+10 XP'), findsOneWidget);
      expect(state.xp, 10);
      expect(state.completedRoleplays, contains('Coffee to go'));
      expect(find.text('Una jirafa enorme.'), findsOneWidget);
      expect(find.text('Quisiera un café.'), findsOneWidget);
      await tester.drag(find.byType(ListView).last, const Offset(0, -1800));
      await tester.pumpAndSettle();
      expect(find.text('Con tarjeta'), findsOneWidget);
      await tap(tester, find.text('DONE'));
      expect(find.text('Roleplay'), findsOneWidget);
      expect(find.textContaining('1/'), findsOneWidget);
    },
  );

  testWidgets(
    'a guided call uses Spanish audio, mutes, retries, and reviews partial progress',
    (tester) async {
      final spoken = <Map>[];
      final responses = ['Un coche rojo', 'Quiero un café', 'Con leche'];
      audio((call) async {
        if (call.method == 'speak') {
          spoken.add(call.arguments as Map);
          return true;
        }
        if (call.method == 'listen') {
          expect(call.arguments['locale'], 'es-ES');
          return responses.removeAt(0);
        }
        return null;
      });
      final state = await showTalk(tester, brightness: Brightness.dark);
      await tap(tester, find.text('CALL SENDA'));
      final stage = tester.getRect(find.byType(CallStage));
      final greeting = tester.getRect(find.byType(SendaFox));
      expect(stage.intersect(greeting), greeting);
      expect(spoken.single['text'], _prompt);
      expect(spoken.single['locale'], 'es-ES');
      await tap(tester, find.byTooltip('Hide captions'));
      expect(find.text(_prompt), findsNothing);
      await tap(tester, find.byTooltip('Show captions'));
      expect(find.text(_prompt), findsOneWidget);
      await tap(tester, find.byTooltip('Play slowly'));
      expect(spoken.last['rate'], lessThan(1.0));
      await tap(tester, find.text('TAP TO SPEAK'));
      expect(find.textContaining('Could you try that again?'), findsOneWidget);
      expect(spoken.last['text'], _prompt);
      expect(spoken.last['rate'], lessThan(1.0));
      expect(
        tester.widget<SendaFox>(find.byType(SendaFox)).pose,
        FoxPose.think,
      );
      final retry = tester.getRect(find.byType(SendaFox));
      expect(
        stage.intersect(retry),
        retry,
        reason: 'The question mark must fit on screen after a wrong reply.',
      );
      await tap(tester, find.text('TAP TO SPEAK'));
      expect(spoken.last['text'], _second);
      expect(find.text('Quiero un café'), findsOneWidget);
      await tap(tester, find.byTooltip('Mute Senda'));
      await tap(tester, find.text('TAP TO SPEAK'));
      expect(spoken, hasLength(4));
      expect(find.text('¿Le pongo azúcar?'), findsOneWidget);
      await tap(tester, find.byTooltip('Recent turns'));
      expect(find.text('Un coche rojo'), findsOneWidget);
      expect(find.text('Black or with milk?'), findsOneWidget);
      await tap(tester, find.byType(CloseButton));
      await tap(tester, find.byTooltip('End call'));
      expect(find.text('Practice paused'), findsOneWidget);
      expect(state.xp, 0);
      await tap(tester, find.text('Resume practice'));
      expect(find.text('¿Le pongo azúcar?'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(tester, find.text('DONE'));
      expect(state.completedRoleplays, isEmpty);
    },
  );

  testWidgets(
    'missing speech stays usable with the keyboard and a long reply',
    (tester) async {
      audio((_) async => null);
      final state = await showTalk(tester);
      await tap(tester, find.text('CALL SENDA'));
      expect(find.textContaining('Audio unavailable'), findsOneWidget);
      await tap(tester, find.text('TAP TO SPEAK'));
      expect(find.textContaining('No speech detected'), findsOneWidget);
      await tap(tester, find.byTooltip('Type a reply'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 990);
      await tester.pumpAndSettle();
      await send(tester, 'palabra ' * 30);
      expect(find.textContaining('Could you try that again?'), findsOneWidget);
      await send(tester, 'Un cafe');
      expect(find.text(_second), findsOneWidget);
      expect(state.xp, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a stopped microphone cannot submit late speech or award XP', (
    tester,
  ) async {
    final pending = Completer<String?>();
    var stops = 0;
    audio((call) async {
      if (call.method == 'listen') return pending.future;
      if (call.method == 'stop') stops++;
      return true;
    });
    final state = await showTalk(tester, sound: false);
    await tap(tester, find.text('CALL SENDA'));
    final bars = tester.widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.ancestor(
        of: find.byTooltip('End call'),
        matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
      ),
    );
    expect(
      bars.first.value.systemNavigationBarIconBrightness,
      Brightness.light,
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    expect(find.byTooltip('Unmute Senda'), findsOneWidget);
    await tap(tester, find.text('TAP TO SPEAK'));
    expect(tester.widget<SendaFox>(find.byType(SendaFox)).pose, FoxPose.listen);
    await tap(tester, find.text('LISTENING…'));
    pending.complete('Un café');
    await tester.pumpAndSettle();
    expect(stops, 1);
    expect(find.text(_prompt), findsOneWidget);
    await tap(tester, find.byTooltip('End call'));
    expect(find.text('Talk'), findsOneWidget);
    expect(state.xp, 0);
  });

  testWidgets(
    'call and chat share progress and credit the same scene only once',
    (tester) async {
      const lines = [
        'Un café',
        'Con leche',
        'No, gracias',
        'Para llevar',
        'Con tarjeta',
      ];
      var index = 0;
      audio((call) async {
        if (call.method == 'listen') return lines[index++];
        return true;
      });
      final state = await showTalk(tester);
      await tap(tester, find.text('CALL SENDA'));
      await tap(tester, find.text('TAP TO SPEAK'));
      await tap(tester, find.byTooltip('Recent turns'));
      await tap(tester, find.text('Continue in chat'));
      expect(find.text(_second), findsOneWidget);
      expect(find.text('Un café'), findsOneWidget);
      await tap(tester, find.byTooltip('Speak a reply'));
      expect(find.text('¿Le pongo azúcar?'), findsOneWidget);
      for (final answer in lines.skip(2)) {
        await send(tester, answer);
      }
      expect(state.xp, 10);
      await tap(tester, find.text('DONE'));
      index = 0;
      await tap(tester, find.byTooltip('Call Senda · Coffee to go'));
      for (final _ in lines) {
        await tap(tester, find.text('TAP TO SPEAK'));
      }
      expect(state.xp, 10);
      expect(find.textContaining('Practiced again'), findsOneWidget);
      expect(find.textContaining('+10 XP'), findsNothing);
      await tap(tester, find.text('DONE'));
      await tap(tester, find.text('CALL SENDA'));
      expect(find.text('The book club'), findsOneWidget);
    },
  );

  testWidgets(
    'leaving during playback stops the platform and discards a late result',
    (tester) async {
      final pending = Completer<bool>();
      var stops = 0;
      audio((call) async {
        if (call.method == 'speak') return pending.future;
        if (call.method == 'stop') stops++;
        return null;
      });
      await showTalk(tester);
      await tap(tester, find.text('CALL SENDA'));
      expect(
        tester.widget<SendaFox>(find.byType(SendaFox)).pose,
        FoxPose.speak,
      );
      await tap(tester, find.byTooltip('End call'));
      expect(stops, 1);
      pending.complete(false);
      await tester.pumpAndSettle();
      expect(find.text('Talk'), findsOneWidget);
      expect(find.textContaining('Audio unavailable'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'backgrounding releases a listening microphone and ignores late speech',
    (tester) async {
      final recording = Completer<String?>();
      var stops = 0;
      audio((call) async {
        if (call.method == 'listen') return recording.future;
        if (call.method == 'stop') stops++;
        return null;
      });
      final state = await showTalk(tester, sound: false);
      await tap(tester, find.text('CALL SENDA'));
      await tap(tester, find.text('TAP TO SPEAK'));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      recording.complete('Un café');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(stops, 1);
      expect(find.text(_prompt), findsOneWidget);
      expect(find.text('TAP TO SPEAK'), findsOneWidget);
      expect(state.xp, 0);
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets(
      '$brightness history supports 200% text, offline review and call retry',
      (tester) async {
        audio((_) async => null);
        final state = await showTalk(
          tester,
          brightness: brightness,
          scale: 2,
          sound: false,
        );
        final scene = Scene.parse(_assets.source).last;
        await finishScene(state, scene);
        await tester.pumpAndSettle();
        await tap(tester, find.text('History'));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await tap(tester, find.byTooltip('Clear recap details'));
        await tap(tester, find.text('Cancel'));
        await tester.ensureVisible(find.text(scene.title));
        await tap(tester, find.text(scene.title));
        expect(find.text('Last roleplay'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text(scene.turns.first.replies.last),
          180,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .last,
        );
        await tester.pumpAndSettle();
        await tap(tester, find.byTooltip('Replay reply').first);
        expect(find.textContaining('Audio unavailable'), findsOneWidget);
        await tester.drag(find.byType(ListView).last, const Offset(0, -12000));
        await tester.pumpAndSettle();
        expect(find.text(scene.turns.last.tip), findsOneWidget);
        expect(find.text(scene.turns.last.replies.last), findsOneWidget);
        await tap(tester, find.text('CALL AGAIN'));
        expect(find.byType(CallStage), findsOneWidget);
        expect(find.byTooltip('Unmute Senda'), findsOneWidget);
        await tap(tester, find.byTooltip('End call'));
        expect(find.text('Past conversations'), findsOneWidget);
        expect(state.xp, 10);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '$brightness large text can switch from chat to call with the keyboard up',
      (tester) async {
        await showTalk(
          tester,
          brightness: brightness,
          scale: 1.6,
          sound: false,
        );
        final entry = find.textContaining('Order a coffee with milk');
        await tester.scrollUntilVisible(entry, 140);
        await tester.pumpAndSettle();
        await tap(tester, entry);
        tester.view.viewInsets = const FakeViewPadding(bottom: 960);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Quisiera un café');
        await tap(tester, find.byTooltip('Switch to call'));
        expect(find.text('Quisiera un café'), findsOneWidget);
        await tap(tester, find.byTooltip('Send reply'));
        expect(find.text(_second), findsOneWidget);
        await tap(tester, find.byTooltip('Back to voice'));
        await tap(tester, find.byTooltip('Replies'));
        expect(find.text('Suggested replies'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
