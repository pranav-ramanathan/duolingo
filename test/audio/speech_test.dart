import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/audio/speech.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dev.pranavr.senda/speech');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('speak preserves exact text and waits for Spanish playback', () async {
    final playback = Completer<bool>();
    final started = Completer<MethodCall>();
    messenger.setMockMethodCallHandler(channel, (call) {
      started.complete(call);
      return playback.future;
    });

    var finished = false;
    final result = Speech.speak(
      ' ¡Hola, cafe\u0301! ',
    ).whenComplete(() => finished = true);
    final call = await started.future;
    expect(call.method, 'speak');
    expect(call.arguments, {
      'text': ' ¡Hola, cafe\u0301! ',
      'locale': 'es-ES',
      'rate': 1.0,
    });
    await Future<void>.delayed(Duration.zero);
    expect(finished, isFalse);
    playback.complete(true);
    expect(await result, isTrue);
  });

  test('stop interrupts playback or listening and is idempotent', () async {
    final playback = Completer<bool>();
    final transcript = Completer<String?>();
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'speak') return playback.future;
      if (call.method == 'listen') return transcript.future;
      if (!playback.isCompleted) {
        playback.complete(false);
      } else if (!transcript.isCompleted) {
        transcript.complete(null);
      }
      return null;
    });

    final result = Speech.speak('Hola', locale: 'es-MX', rate: 0.65);
    await Speech.stop();
    expect(await result, isFalse);
    final listening = Speech.listen();
    await Speech.stop();
    expect(await listening, isNull);
    await Speech.stop();
    expect(calls.map((call) => call.method), [
      'speak',
      'stop',
      'listen',
      'stop',
      'stop',
    ]);
    expect(calls.first.arguments, {
      'text': 'Hola',
      'locale': 'es-MX',
      'rate': 0.65,
    });
  });

  test('listen returns a final transcript or null for silence', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return calls.length == 1 ? '  Buenos días  ' : '  ';
    });

    expect(await Speech.listen(), 'Buenos días');
    expect(await Speech.listen(locale: 'es-419'), isNull);
    expect(calls.map((call) => call.method), ['listen', 'listen']);
    expect(calls.map((call) => call.arguments), [
      {'locale': 'es-ES'},
      {'locale': 'es-419'},
    ]);
  });

  test(
    'invalid input does not start playback or open the microphone',
    () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => calls.add(call),
      );
      expect(await Speech.speak('  '), isFalse);
      expect(await Speech.speak('Hola', rate: double.nan), isFalse);
      expect(await Speech.speak('Hola', rate: 0), isFalse);
      expect(await Speech.speak('Hola', locale: 'en-US'), isFalse);
      expect(await Speech.listen(locale: ''), isNull);
      expect(await Speech.listen(locale: 'en-US'), isNull);
      expect(calls, isEmpty);
    },
  );

  test(
    'missing plugin, denied permission and service errors are safe',
    () async {
      Future<void> expectUnavailable() async {
        expect(await Speech.speak('Hola'), isFalse);
        expect(await Speech.listen(), isNull);
        await Speech.stop();
      }

      await expectUnavailable();
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(
          code: call.method == 'listen' ? 'denied' : 'unavailable',
        );
      });
      await expectUnavailable();
    },
  );
}
