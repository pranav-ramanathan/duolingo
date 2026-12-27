import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:senda/talk/dialogue.dart';

final _scenes = Scene.parse(
  File('assets/conversations/es.json').readAsStringSync(),
);

Dialogue _at(String title, int number) {
  final scene = _scenes.singleWhere((s) => s.title == title);
  final dialogue = Dialogue(scene);
  for (final turn in scene.turns.take(number - 1)) {
    dialogue.submit(turn.replies.first);
  }
  return dialogue;
}

// Each pair changes something the learner must actually say.
const _pairs = <(String, int, String, String)>[
  ('The first bike ride', 1, 'Tenía ocho an\u0303os.', 'Tenía ocho anos.'),
  ('An autumn walk', 1, '¡En OTOÑO!', 'En otono.'),
  ('A ticket to Seville', 3, 'Mañana por la mañana', 'Manana por la manana'),
  ('The book club', 2, 'Yo me llamo Alex.', 'Me llamó Alex.'),
  ('A walk before work', 1, 'Me levanto a las 7.', 'Me levanto\u0301 a las 7.'),
  ('Coffee to go', 5, 'Pago con tarjeta.', 'Pagó con tarjeta.'),
  ('The old mill road', 4, 'La arregló mi hermana.', 'La arreglo mi hermana.'),
  ('The first bike ride', 4, 'Mi papá me ayudó.', 'Mi papa me ayudó.'),
  ('An octopus by the rocks', 3, 'No. Vi un pulpo.', 'No vi un pulpo.'),
  ("Where's the cat?", 4, 'No, está bajo la mesa.', 'No está bajo la mesa.'),
  ('Two more for dinner', 3, 'No, es vegetariana.', 'No es vegetariana.'),
  ('An autumn walk', 4, 'No, solo por la mañana.', 'No solo por la mañana.'),
  ('Coffee to go', 3, 'No, sin azúcar.', 'No sin azúcar.'),
  (
    'A room with a problem',
    1,
    'No hay agua caliente.',
    'No, hay agua caliente.',
  ),
  (
    'A silent video call',
    1,
    'Te veo, pero no te oigo.',
    'Te veo, pero te oigo.',
  ),
];

void main() {
  test('only shared replies work on another turn in the catalogue', () {
    const shared = [
      {'Sí, por favor.', 'Sí, muchas gracias.', 'Sí, gracias.'},
      {
        'Muchas gracias.',
        '¡Muchas gracias!',
        '¡Gracias!',
        '¡Muchas gracias por tu ayuda!',
        'Gracias por tu ayuda.',
        'Gracias por su ayuda.',
        'Gracias por ayudarme.',
      },
    ];
    final turns = _scenes.expand((scene) => scene.turns).toList();
    final unexpected = <String>[];
    for (final scene in _scenes) {
      for (final (index, target) in scene.turns.indexed) {
        var dialogue = _at(scene.title, index + 1);
        for (final other in turns) {
          if (target == other) continue;
          for (final text in other.replies) {
            if (!dialogue.submit(text)!.accepted) continue;
            if (!target.replies.contains(text) &&
                !shared.any(
                  (group) =>
                      group.contains(text) &&
                      target.replies.any(group.contains),
                )) {
              unexpected.add('${target.prompt} → $text');
            }
            dialogue = _at(scene.title, index + 1);
          }
        }
      }
    }
    expect(unexpected, isEmpty);
  });

  for (final (title, number, correct, incorrect) in _pairs) {
    test('$title · $number · $correct / $incorrect', () {
      final dialogue = _at(title, number);
      final exchange = dialogue.current;
      final retry = dialogue.submit(incorrect)!;
      expect(retry.accepted, isFalse, reason: incorrect);
      expect(retry.correction, isNull);
      expect(dialogue.current, same(exchange));
      final reply = dialogue.submit(correct)!;
      expect(reply.accepted, isTrue, reason: correct);
      expect(reply.text, correct);
      expect(exchange.attempts, [retry, reply]);
      expect(dialogue.completed, number);
    });
  }
}
