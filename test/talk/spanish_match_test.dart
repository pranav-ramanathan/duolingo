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
  ('Fruit for a picnic', 1, '500 g de fresas.', '250 g de fresas.'),
  (
    'Fruit for a picnic',
    1,
    'Quisiera medio kilogramo de frutillas.',
    'Quisiera un kilogramo de frutillas.',
  ),
  (
    'Fruit for a picnic',
    1,
    'Quiero 1/2 kg de fresas.',
    'Quiero 1/4 kg de fresas.',
  ),
  ('Fruit for a picnic', 1, '0,5 kg de fresas.', '0,05 kg de fresas.'),
  (
    'Fruit for a picnic',
    1,
    'Quinientos gramos de frutillas.',
    'Quinientos gramos de manzanas.',
  ),
  ('Fruit for a picnic', 3, '3 manzanas verdes.', '-3 manzanas verdes.'),
  ('Sandwiches for the hike', 1, '250g de queso.', '250 kg de queso.'),
  ('Sandwiches for the hike', 1, '¼ kg de queso.', '½ kg de queso.'),
  (
    'Sandwiches for the hike',
    5,
    '6 lonchas de jamón.',
    '6:00 lonchas de jamón.',
  ),
  (
    'A viewing after work',
    6,
    'A las 06:30 me va bien.',
    'A las 06:00 me va bien.',
  ),
  (
    'An earlier dental visit',
    2,
    'Para el martes a las 11:00.',
    'Para el martes a las 11:30.',
  ),
  (
    'An earlier dental visit',
    5,
    'El lunes a las 5 en punto está bien.',
    'El martes a las 5 en punto está bien.',
  ),
  (
    'A walk before work',
    1,
    'Me levanto a las 07:00 de la mañana.',
    'Me levanto a las 19:00 de la mañana.',
  ),
  (
    'A room with a problem',
    2,
    'Estoy en la habitación número 12.',
    'Estoy en la habitación número 21.',
  ),
  ('Two nights in Granada', 3, '100 € por persona.', '100 € en total.'),
  (
    'Two nights in Granada',
    3,
    '100 euros por persona.',
    '100 dólares por persona.',
  ),
  ('The first bike ride', 1, 'A los 8 años.', 'A los 18 años.'),
  (
    'Two cakes in the dark',
    1,
    'Mi abuela cumplía 80 años.',
    'Mi abuela cumplía 18 años.',
  ),
  (
    'An opening at the bookshop',
    6,
    'Podría empezar el 15.',
    'Podría empezar el 5.',
  ),
  (
    'Clouds over the meteor shower',
    6,
    'Pase lo que pase, voy a llamarte a las 10:00.',
    'Pase lo que pase, voy a llamarte a las 10:30.',
  ),
  ('A walk before work', 3, 'Sí, ¿a las 07:30?', 'Sí, ¿a las 7:00 y media?'),
  (
    'A walk before work',
    3,
    'Sí, ¿a las 7 y media?',
    'Sí, ¿a las 7 en punto y media?',
  ),
  ('Fruit for a picnic', 1, '0,50 kg de fresas.', '0,51 kg de fresas.'),
  (
    'Coffee to go',
    1,
    'Bueno, pues, ¿me podría poner un café, porfa?',
    'Bueno, pues, ¿me podría poner un té, porfa?',
  ),
  (
    'Coffee to go',
    1,
    'Buen día, ¿me podés dar un cafecito?',
    'Buen día, ¿me podés dar dos cafecitos?',
  ),
  (
    'Coffee to go',
    1,
    'Para mí, un café, muchas gracias.',
    'Para ella, un café, muchas gracias.',
  ),
  ('Coffee to go', 1, '¿Podrías traerme 1 café?', '¿Podrías traerme 2 cafés?'),
  (
    'Coffee to go',
    1,
    'Eh, quería un café, por favor.',
    'Eh, no quería un café, por favor.',
  ),
  (
    'Coffee to go',
    2,
    'Quisiera un café con leche.',
    'Quisiera un café sin leche.',
  ),
  (
    'Coffee to go',
    3,
    'No quiero azúcar, gracias.',
    'Sí quiero azúcar, gracias.',
  ),
  (
    'Coffee to go',
    5,
    'Me gustaría pagar con tarjeta de débito.',
    'Me gustaría pagar en efectivo.',
  ),
  (
    'A walk to the market',
    5,
    '¡Muchísimas gracias por ayudarme!',
    '¡Perfecto, por favor!',
  ),
  (
    'A change of class',
    6,
    '¿Podría confirmármelo por escrito? Mil gracias.',
    '¿Podría confirmármelo por escrito?',
  ),
  (
    'Fruit for a picnic',
    1,
    'Deme por favor 500 gramos de fresas.',
    'Deme por favor 500 gramos de uvas.',
  ),
  (
    'Fruit for a picnic',
    3,
    '¿Me puedes dar tres manzanas verdes?',
    '¿Me puedes dar tres manzanas rojas?',
  ),
  (
    'Fruit for a picnic',
    5,
    'Quisiera pagar en metálico.',
    'No quisiera pagar en metálico.',
  ),
  (
    'A ticket to Seville',
    1,
    'Me gustaría comprar un boleto para Sevilla.',
    'Me gustaría comprar un boleto para Granada.',
  ),
  (
    'A ticket to Seville',
    2,
    'Quisiera un billete de ida y vuelta.',
    'Quisiera un billete de ida.',
  ),
  (
    'A ticket to Seville',
    3,
    'Querría salir mañana por la mañana.',
    '¿Me podría dar salir mañana por la mañana?',
  ),
  (
    'Lunch on the terrace',
    3,
    '¿Nos puede traer dos ensaladas?',
    '¿Nos puede traer una ensalada?',
  ),
  (
    'Lunch on the terrace',
    5,
    'Quisiera una porción para compartir.',
    'Quisiera una porción para mí.',
  ),
  (
    'Sandwiches for the hike',
    5,
    '¿Me da seis fetas de jamón?',
    '¿Me da seis fetas de queso?',
  ),
  (
    'Lost and found',
    1,
    'Buenas, he perdido una mochila.',
    '¿Me da una mochila?',
  ),
  (
    'Two more for dinner',
    6,
    'Pues, una tarta de chocolate.',
    'Quisiera una tarta de chocolate.',
  ),
  ('The book club', 2, 'Bueno, yo soy Alex.', 'Bueno, ella es Alex.'),
  (
    'Coffee to go',
    1,
    'Buenas, a mí me gustaría un café.',
    'Buenas, yo me gustaría un café.',
  ),
  ('The guest list', 4, 'Se escribe con ve corta.', 'Se escribe con be.'),
  (
    'A walk to the market',
    1,
    'Disculpe, ¿me podría decir dónde se encuentra el mercado?',
    'Disculpe, ¿me podría decir dónde se encuentra el museo?',
  ),
  (
    'A walk to the market',
    1,
    'Estoy buscando el mercado.',
    'Estoy buscando el mercado de la plaza.',
  ),
  (
    'A walk before work',
    1,
    'A las siete me levanto.',
    'A las siete te levantas.',
  ),
  (
    'A walk before work',
    2,
    'A las 9 empiezo a trabajar.',
    'A las 9 termino de trabajar.',
  ),
  ('A ticket to Seville', 5, 'El domingo vuelvo.', 'El sábado vuelvo.'),
  (
    'Rain changes the plan',
    2,
    '¿Qué te parece si vamos al museo?',
    '¿Qué te parece si vamos al parque?',
  ),
  (
    'A room with a problem',
    5,
    '¿Podría ayudarme con la valija?',
    '¿Podría ayudarla con la valija?',
  ),
  (
    'An octopus by the rocks',
    5,
    'Sí, mañana te envío la foto.',
    'Sí, mañana te envió la foto.',
  ),
  ('The twins in the photo', 4, 'Se parece a su papá.', 'Se parece a mi papá.'),
  (
    'An autumn walk',
    3,
    'Puedes mirarlo en el móvil.',
    'Puedes mirarlo en el mapa.',
  ),
  (
    'The closed metro line',
    3,
    '¿Puedo utilizar este boleto?',
    '¿Puedo utilizar otro boleto?',
  ),
  (
    "A sweater that doesn't fit",
    1,
    'Quería cambiar este suéter.',
    'Quería cambiar esta camisa.',
  ),
  (
    'An exam during your shift',
    4,
    'El sábado puedo cubrirte.',
    'El viernes puedo cubrirte.',
  ),
  ('The first bike ride', 4, 'Mi padre me ayudó.', 'Mi madre me ayudó.'),
  (
    'Lost and found',
    2,
    'En el bus, debajo del asiento.',
    'En el bus, encima del asiento.',
  ),
  ('Where will the choir sing?', 2, 'Es gratuito.', 'No es gratuito.'),
  (
    'A backpack at the workshop',
    2,
    'Mi mochila es de color azul marino.',
    'Mi mochila es de color azul claro.',
  ),
  (
    'The empty lot next door',
    5,
    '¿Qué tal si nos turnamos?',
    '¿Qué tal si te encargas tú?',
  ),
  (
    'The empty lot next door',
    6,
    'El lunes puedo regar.',
    'El martes puedo regar.',
  ),
  (
    'A silent video call',
    1,
    'Te veo, pero no te escucho.',
    'Te escucho, pero no te veo.',
  ),
  ('The old mill road', 4, 'Mi hermana la arregló.', 'Mi hermano la arregló.'),
  (
    'The old mill road',
    6,
    'Me encantaría volver en bicicleta.',
    'Me encantaría volver a pie.',
  ),
  (
    'The unopened letter',
    5,
    'Es lenta, pero vale la pena.',
    'Es lenta, pero no vale la pena.',
  ),
  (
    'A correction on the radio',
    5,
    'Según el ayuntamiento, el bus será gratis.',
    'Según el ayuntamiento, el tren será gratis.',
  ),
  (
    'A portrait on the gallery wall',
    3,
    '¡Ojalá que lo elijan!',
    '¡Ojalá que no lo elijan!',
  ),
  (
    'Clouds over the meteor shower',
    2,
    'Si tuviese un carro, iría a la sierra.',
    'Si tengo un carro, iría a la sierra.',
  ),
  (
    'Clouds over the meteor shower',
    5,
    'Voy a llevar una manta.',
    'Vas a llevar una manta.',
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
