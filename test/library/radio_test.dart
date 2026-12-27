import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  testWidgets(
    'translations hold the caption and replays can pause during a quiz',
    (tester) async {
      final host = AudioHost(tester);
      await openLibrary(tester, type: 'radio', scale: 2);
      await tapText(tester, 'El tiempo');
      expect(find.text('Hoy hace sol.'), findsNothing);
      await tapText(tester, 'Transcript');
      final caption = tester.getRect(find.text('Hoy hace sol.'));
      expect(
        caption.bottom,
        lessThan(tester.getTopLeft(find.text('Hide transcript')).dy),
      );
      await tapText(tester, 'PLAY');
      await tapText(tester, 'Hoy hace sol.');
      expect(host.stops, 2);
      await host.complete(tester, 0);
      await host.complete(tester, 1);
      expect(find.text('It’s sunny today.'), findsOneWidget);
      expect(find.text('Mañana va a llover.'), findsNothing);
      await tapText(tester, 'PLAY');
      await host.complete(tester, 2);
      await host.complete(tester, 3);
      await tapIcon(tester, 'Replay line');
      await tapIcon(tester, 'Pause replay');
      await host.complete(tester, 4, false);
      expect(host.stops, 3);
      expect(find.text('What will happen tomorrow?'), findsOneWidget);
      expect(find.textContaining('Audio unavailable'), findsNothing);
    },
  );

  testWidgets(
    'radio awaits speech, pauses at questions and never previews future lines',
    (tester) async {
      final host = AudioHost(tester);
      final state = await openLibrary(tester, type: 'radio');
      expect(find.text('Radio'), findsOneWidget);
      expect(find.text('El bolso azul'), findsNothing);
      expect(find.text('A2 · Elementary'), findsOneWidget);
      await tapText(tester, 'El tiempo');
      expect(find.text('Hoy hace sol.'), findsNothing);
      expect(find.bySemanticsLabel('Hoy hace sol.'), findsNothing);
      expect(find.text('Tap a line for English'), findsNothing);
      expect(host.requests.single, {
        'text': 'Hoy hace sol.',
        'locale': 'es-ES',
        'rate': 1.0,
      });
      await tester.pump(const Duration(minutes: 1));
      expect(host.requests, hasLength(1));
      expect(find.text('Mañana va a llover.'), findsNothing);
      await host.complete(tester, 0);
      expect(host.requests.last['text'], 'Mañana va a llover.');
      expect(find.text('What will happen tomorrow?'), findsNothing);
      await host.complete(tester, 1);
      expect(find.text('What will happen tomorrow?'), findsOneWidget);
      expect(find.text('Mañana va a llover.'), findsNothing);
      expect(find.text('Hasta el lunes.'), findsNothing);
      expect(host.requests, hasLength(2));
      await tapIcon(tester, 'Play slowly');
      expect(host.requests.last['rate'], .7);
      await host.complete(tester, 2);
      await tapText(tester, 'Transcript');
      expect(find.text('Hoy hace sol.'), findsOneWidget);
      expect(find.text('Hasta el lunes.'), findsNothing);
      await tapText(tester, 'Hoy hace sol.');
      expect(find.text('It’s sunny today.'), findsOneWidget);
      await tapText(tester, 'Hide transcript');
      expect(find.text('Hoy hace sol.'), findsNothing);
      expect(find.text('It’s sunny today.'), findsNothing);
      expect(find.text('Mañana va a llover.'), findsNothing);
      await tapText(tester, 'Rain');
      await tapText(tester, 'CHECK');
      expect(find.text('Correct!'), findsOneWidget);
      await tapText(tester, 'CONTINUE');
      expect(host.requests.last['text'], 'Hasta el lunes.');
      expect(find.text('FINISH'), findsNothing);
      await host.complete(tester, 3);
      expect(state.xp, 0);
      await tapText(tester, 'FINISH');
      expect(find.text('Episode complete!'), findsOneWidget);
      expect(find.text('1 of 1 correct'), findsOneWidget);
      expect(state.completedRoleplays, {'library/radio-01'});
      expect(state.xp, 10);
      expect(state.completed, isEmpty);
      await tapText(tester, 'LISTEN AGAIN');
      expect(host.requests.last['text'], 'Hoy hace sol.');
      await tapIcon(tester, 'Close radio');
      expect(host.stops, 1);
      await host.complete(tester, 4);
      expect(host.requests, hasLength(5));
      expect(find.text('1 of 1 complete'), findsOneWidget);
    },
  );

  testWidgets('radio speed applies to playback, replay and subsequent lines', (
    tester,
  ) async {
    final host = AudioHost(tester);
    await openLibrary(tester, type: 'radio');
    await tapText(tester, 'El tiempo');
    await tapText(tester, '1×');
    expect(host.requests.last['text'], 'Hoy hace sol.');
    expect(host.requests.last['rate'], .7);
    await host.complete(tester, 0, false);
    expect(find.textContaining('Audio unavailable'), findsNothing);
    await host.complete(tester, 1);
    expect(host.requests.last['text'], 'Mañana va a llover.');
    expect(host.requests.last['rate'], .7);
    await host.complete(tester, 2);
    await tapIcon(tester, 'Replay line');
    expect(host.requests.last['rate'], .7);
    await host.complete(tester, 3);
    await tapText(tester, '0.7×');
    expect(host.requests.last['rate'], 1.0);
    await host.complete(tester, 4);
    expect(find.text('What will happen tomorrow?'), findsOneWidget);
    expect(find.text('Mañana va a llover.'), findsNothing);
    expect(host.requests, hasLength(5));
  });

  testWidgets(
    'pause, replay, transcript and mute cancel pending automatic advancement',
    (tester) async {
      final host = AudioHost(tester);
      final state = await openLibrary(tester, type: 'radio');
      await tapText(tester, 'El tiempo');
      await tapText(tester, 'PAUSE');
      expect(host.stops, 1);
      await host.complete(tester, 0);
      expect(find.text('PLAY'), findsOneWidget);
      await tapText(tester, '1×');
      expect(host.requests, hasLength(1));
      expect(find.text('PLAY'), findsOneWidget);
      await tapText(tester, 'PLAY');
      expect(host.requests.last['rate'], .7);
      await tapIcon(tester, 'Replay line');
      await host.complete(tester, 1);
      expect(find.text('PAUSE'), findsOneWidget);
      await host.complete(tester, 2);
      expect(find.text('PLAY'), findsOneWidget);
      expect(
        host.requests.map((call) => call['text']),
        everyElement('Hoy hace sol.'),
      );
      await tapText(tester, 'PLAY');
      await tapText(tester, 'Transcript');
      await host.complete(tester, 3);
      expect(find.text('Mañana va a llover.'), findsNothing);
      expect(host.stops, 2);
      await tapText(tester, 'PLAY');
      await tapIcon(tester, 'Mute audio');
      await host.complete(tester, 4, false);
      expect(find.textContaining('Audio unavailable'), findsNothing);
      expect(find.text('CONTINUE'), findsOneWidget);
      expect(host.stops, 3);
      await tapText(tester, 'CONTINUE');
      expect(find.text('Mañana va a llover.'), findsOneWidget);
      expect(host.requests, hasLength(5));
      await tapIcon(tester, 'Turn on sound');
      await host.complete(tester, 5);
      expect(find.text('What will happen tomorrow?'), findsOneWidget);
      expect(state.sound, isTrue);
      expect(state.xp, 0);
    },
  );

  testWidgets(
    'audio failure stays on the same line and permits retry or silent completion',
    (tester) async {
      final host = AudioHost(tester);
      final state = await openLibrary(tester, type: 'radio');
      await tapText(tester, 'El tiempo');
      await host.complete(tester, 0, false);
      expect(find.textContaining('Audio unavailable'), findsOneWidget);
      expect(find.text('Hoy hace sol.'), findsOneWidget);
      expect(find.text('Mañana va a llover.'), findsNothing);
      await tapIcon(tester, 'Retry audio');
      expect(host.requests.last, host.requests.first);
      await host.complete(tester, 1);
      await host.complete(tester, 2, false);
      expect(find.text('What will happen tomorrow?'), findsNothing);
      await tapText(tester, 'CONTINUE');
      await tapText(tester, 'Snow');
      await tapText(tester, 'CHECK');
      expect(find.text('Correct answer'), findsOneWidget);
      await tapText(tester, 'CONTINUE');
      await tapText(tester, 'FINISH');
      expect(find.text('0 of 1 correct'), findsOneWidget);
      expect(state.xp, 10);
      expect(host.requests, hasLength(3));
    },
  );

  testWidgets('backgrounding and Android back stop audio without credit', (
    tester,
  ) async {
    final host = AudioHost(tester);
    final state = await openLibrary(tester, type: 'radio');
    await tapText(tester, 'El tiempo');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(host.stops, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await host.complete(tester, 0);
    expect(find.text('PLAY'), findsOneWidget);
    await tapText(tester, 'PLAY');
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(host.stops, 2);
    await host.complete(tester, 1);
    expect(find.text('Radio'), findsOneWidget);
    expect(state.xp, 0);
    expect(state.completedRoleplays, isEmpty);
    expect(host.requests, hasLength(2));
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'radio labels, tap targets and contrast in ${brightness.name}',
      (tester) async {
        AudioHost(tester);
        await openLibrary(
          tester,
          type: 'radio',
          brightness: brightness,
          highContrast: true,
        );
        await tapText(tester, 'El tiempo');
        expect(find.bySemanticsLabel('Pause'), findsOneWidget);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await tapText(tester, 'PAUSE');
        await tapIcon(tester, 'Close radio');
      },
    );

    testWidgets(
      'muted radio at 200% text fits 360 × 780 in ${brightness.name}',
      (tester) async {
        final host = AudioHost(tester);
        final state = await openLibrary(
          tester,
          type: 'radio',
          sound: false,
          brightness: brightness,
          scale: 2,
          highContrast: true,
        );
        await tapText(tester, 'El tiempo');
        expect(find.textContaining('Sound off'), findsOneWidget);
        await tapText(tester, 'Hoy hace sol.');
        await tapText(tester, 'CONTINUE');
        await tapText(tester, 'Transcript');
        await tapText(tester, 'Mañana va a llover.');
        expect(find.text('It’s going to rain tomorrow.'), findsOneWidget);
        await tapText(tester, 'CONTINUE');
        await tapText(tester, 'Sunshine');
        await tapText(tester, 'CHECK');
        expect(find.text('Correct answer'), findsOneWidget);
        await tapText(tester, 'CONTINUE');
        await tapText(tester, 'FINISH');
        await tapText(tester, 'DONE');
        expect(find.text('Completed'), findsOneWidget);
        expect(state.sound, isFalse);
        expect(host.requests, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
