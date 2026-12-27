import 'package:flutter_test/flutter_test.dart';
import 'package:senda/talk/open_ended_tutor.dart';

Future<TutorReply> ask(
  String message, {
  List<TalkTurn> history = const [],
  TalkTopic topic = TalkTopic.free,
  LearnerLevel level = LearnerLevel.beginner,
}) => const OfflineSpanishTutorBackend().respond(
  history: history,
  topic: topic,
  level: level,
  message: message,
);

void main() {
  test('a short answer keeps the order context across turns', () async {
    const order = 'Quisiera un café con leche.';
    final first = await ask(order);
    expect(first.text, contains('llevar'));
    final second = await ask(
      first.hints.first,
      history: [(learner: order, tutor: first)],
    );
    expect(second.text, contains('pagar'));
    expect(second.hints, contains('Con tarjeta.'));
  });
  test(
    'a new subject overrides both old context and the selected topic',
    () async {
      const job = 'Trabajo desde casa.';
      final first = await ask(job);
      expect(first.text, contains('hora'));
      final next = await ask(
        'En tren.',
        topic: TalkTopic.food,
        history: [(learner: job, tutor: first)],
      );
      expect(next.text, contains('Con quién'));
      final follow = await ask(
        'Con mi hermana.',
        history: [(learner: 'En tren.', tutor: next)],
      );
      expect(follow.text, contains('visitar'));
    },
  );
  test(
    'carries a destination into an answer without treating verbs as places',
    () async {
      const plan = 'Quiero viajar a San José.';
      final start = await ask(plan);
      final next = await ask(
        start.hints.first,
        history: [(learner: plan, tutor: start)],
      );
      expect(next.text, contains('tiempo piensas pasar en San José'));
      expect((await ask('Fui a correr.')).text, isNot(contains('de correr')));
    },
  );
  test('uses open vocabulary and distinguishes plans from memories', () async {
    expect(
      (await ask('Me gusta coleccionar sellos.')).text,
      contains('coleccionar sellos'),
    );
    expect(
      (await ask('Ayer fui a Valparaíso.')).text,
      contains('gustó más de Valparaíso'),
    );
    expect(
      (await ask('Quiero viajar a San José.')).text,
      contains('hacer en San José'),
    );
    expect((await ask('Mañana voy a trabajar.')).text, contains('preparado'));
    expect((await ask('Anoche vi una película.')).text, contains('te fue'));
  });
  test('does not affirm disliked activities or invent local facts', () async {
    for (final input in [
      'No me gusta el fútbol.',
      'Nunca tomo café.',
      'Tampoco quiero viajar.',
    ]) {
      expect((await ask(input)).text, contains('preferirías'));
    }
    expect(
      (await ask('¿Dónde está la estación?')).text,
      contains('No conozco la ruta'),
    );
    expect(
      (await ask('¿Cuánto cuesta el café?')).text,
      contains('No sé el precio'),
    );
    expect((await ask('¿Cómo estás?')).text, contains('Muy bien'));
    expect(
      (await ask('¿Y vos?', topic: TalkTopic.food)).text,
      contains('chocolate'),
    );
    expect((await ask('¿De dónde eres?')).text, contains('virtual'));
    expect(
      (await ask('¿Cuánto tiempo tarda el tren?')).text,
      isNot(contains('precio')),
    );
    expect((await ask('No entiendo.')).text, contains('paso a paso'));
    expect((await ask('...')).text, contains('otras palabras'));
  });
  test(
    'level and history vary prompts and every topic offers continuations',
    () async {
      for (final topic in TalkTopic.values) {
        final reply = await ask('Cuéntame más.', topic: topic);
        expect(reply.hints.length, inInclusiveRange(2, 3));
        expect(reply.hints.toSet(), hasLength(reply.hints.length));
        expect(
          (await ask(
            'Cuéntame más.',
            topic: topic,
            level: LearnerLevel.intermediate,
          )).text,
          isNot(reply.text),
        );
        expect(
          (await ask(
            'Otra cosa.',
            topic: topic,
            history: [(learner: 'Cuéntame más.', tutor: reply)],
          )).text,
          isNot(reply.text),
        );
      }
    },
  );
  test('coaching targets only the affected phrase', () async {
    for (final entry in const {
      'Quiero un cafe.': 'café',
      'Me gusta la musica.': 'música',
      'Soy cansada.': 'estoy cansada',
      'Tengo una problema.': 'un problema',
      'Leo los libro.': 'los libros',
      'Donde esta la estación?': 'dónde',
      'Cómo estás?': '¿…?',
      'Hola!': '¡',
    }.entries) {
      expect(
        (await ask(entry.key)).note,
        contains(entry.value),
        reason: entry.key,
      );
    }
  });
  test(
    'leaves correct accents, regional forms and ambiguous words alone',
    () async {
      for (final input in [
        '¿Vos querés un mate?',
        'Tomo el colectivo.',
        'Me gusta la guagua.',
        'Ustedes trabajan acá.',
        'Voy al café.',
        'Me siento en el banco.',
        'Soy de Chile.',
        'Estoy en casa.',
        'El agua está fría.',
        'Los libro del peligro.',
        'Si tengo tiempo, te llamo.',
        'Como estas frutas todos los días.',
        '¿Dónde está el baño?',
      ]) {
        expect((await ask(input)).note, isNull, reason: input);
      }
    },
  );
}
