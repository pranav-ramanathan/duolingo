import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/art/fox.dart';
import 'package:senda/core/model.dart';
import 'package:senda/talk/call_stage.dart';
import 'package:senda/talk/talk_screen.dart';
import 'package:senda/ui/kit.dart';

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
  Future<ByteData> load(String key) => rootBundle.load(key);

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    if (key == _catalogue) return source;
    return rootBundle.loadString(key, cache: cache);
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
}) async {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.padding = const FakeViewPadding(top: 72, bottom: 72);
  addTearDown(tester.view.reset);
  final course = Course.fromJson(
    jsonDecode(File('assets/course/es.json').readAsStringSync()),
  );
  final state = LearningState.inMemory(courses: [course]);
  await state.configure(sound: sound);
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    _assets = _TalkBundle(await rootBundle.loadString(_catalogue));
    final font = FontLoader('Nunito')
      ..addFont(rootBundle.load('assets/fonts/Nunito-Variable.ttf'));
    await font.load();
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
