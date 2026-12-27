import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/talk/hybrid_tutor.dart';
import 'package:senda/talk/open_ended_tutor.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dev.pranavr.senda/on_device_llm');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<TutorReply> ask(OpenEndedTutorBackend backend) => backend.respond(
    history: [(learner: 'Hola', tutor: const TutorReply('¿Qué quieres?'))],
    topic: TalkTopic.food,
    level: LearnerLevel.beginner,
    message: 'Un café.',
  );

  test(
    'checks once and sends conversation context for structured coaching',
    () async {
      var probes = 0;
      final prompts = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'isAvailable') {
          probes++;
          return true;
        }
        prompts.add((call.arguments as Map)['prompt'] as String);
        return jsonEncode({
          'reply': '¿Con azúcar?',
          'coaching': 'Use con for with.',
          'hints': ['Sí.', 'Sin azúcar.'],
        });
      });
      final backend = HybridOpenEndedTutorBackend();
      final reply = await ask(backend);
      await ask(backend);
      expect(probes, 1);
      expect(prompts, hasLength(2));
      for (final text in [
        '¿Qué quieres?',
        'Un café.',
        'beginner',
        TalkTopic.food.label,
      ]) {
        expect(prompts.first, contains(text));
      }
      expect(reply.text, '¿Con azúcar?');
      expect(reply.note, 'Use con for with.');
      expect(reply.hints, ['Sí.', 'Sin azúcar.']);
    },
  );

  for (final failure in [
    'unavailable',
    'malformed',
    'invalid hints',
    'timeout',
    'error',
    'probe timeout',
  ]) {
    test('returns the offline turn on $failure', () async {
      var generations = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'isAvailable') {
          if (failure == 'probe timeout') return Completer<bool>().future;
          return failure != 'unavailable';
        }
        generations++;
        return switch (failure) {
          'malformed' => 'oops',
          'invalid hints' => '{"reply":"Hola","hints":[42]}',
          'timeout' => Completer<String>().future,
          _ => throw PlatformException(code: 'unavailable'),
        };
      });
      final backend = HybridOpenEndedTutorBackend(
        timeout: const Duration(milliseconds: 50),
      );
      final actual = await ask(backend);
      final expected = await ask(const OfflineSpanishTutorBackend());
      expect(actual.text, expected.text);
      expect(actual.note, expected.note);
      expect(actual.hints, expected.hints);
      expect(
        generations,
        ['unavailable', 'probe timeout'].contains(failure) ? 0 : 1,
      );
    });
  }
}
