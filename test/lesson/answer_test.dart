import 'package:flutter_test/flutter_test.dart';
import 'package:senda/lesson/answer.dart';

void main() {
  test('accepts natural punctuation, case and any supplied translation', () {
    final answer = Answer.grade(
      '  BUEN   día. ',
      '¡Buenos días!',
      alternatives: ['Buen día', 'Hola'],
    );
    expect(answer.correct, isTrue);
    expect(answer.expected, 'Buen día');
    expect(answer.note, isNull);
    expect(Answer.grade('That’s all', "That's all.").note, isNull);
  });

  test('accepts accents and elisions with a specific spelling reminder', () {
    for (final typed in ['thats all', 'that s all', 'That’ s all']) {
      final answer = Answer.grade(typed, "That's all.");
      expect(answer.correct, isTrue);
      expect(answer.note, contains('apostrophe'));
    }
    final answer = Answer.grade('Donde esta el cafe?', '¿Dónde está el café?');
    expect(answer.correct, isTrue);
    expect(answer.note, contains('accent'));
    expect(Answer.grade('cafe\u0301', 'café').correct, isTrue);
    expect(Answer.grade('cafe\u0301', 'café').note, isNull);
  });

  test('gives regional Spanish spellings and verb forms full credit', () {
    for (final (typed, expected) in [
      ('Se la entregó al chofer.', 'Se la entregó al chófer.'),
      ('¿Vos hablás inglés?', '¿Tú hablas inglés?'),
      ('¿Tú tocas la guitarra?', '¿Vos tocás la guitarra?'),
      ('Buscá el ícono del micrófono.', 'Busca el icono del micrófono.'),
      ('Localiza el icono del micrófono.', 'Localiza el ícono del micrófono.'),
      ('¿Qué talla usás?', '¿Qué talla usas?'),
      ('¿Qué talle usas?', '¿Qué talle usás?'),
      ('¿Cómo te llamás?', '¿Cómo te llamas?'),
      ('Avisame si cambia el pronóstico.', 'Avísame si cambia el pronóstico.'),
      ('Avísame si el pronóstico cambia.', 'Avisame si el pronóstico cambia.'),
      ('¿Me podés enviar la dirección?', '¿Me puedes enviar la dirección?'),
      ('¿Vivís por aquí?', '¿Vives por aquí?'),
      ('¿Me enviás la dirección?', '¿Me envías la dirección?'),
      ('Traé tu tarjeta sanitaria.', 'Trae tu tarjeta sanitaria.'),
      ('No te olvidés del cargador.', 'No te olvides del cargador.'),
      ('No cerrés la ventana todavía.', 'No cierres la ventana todavía.'),
      ('Seguí todo recto.', 'Sigue todo recto.'),
      ('Acordate del cargador.', 'Acuérdate del cargador.'),
    ]) {
      final answer = Answer.grade(typed, expected);
      expect(answer.correct, isTrue, reason: typed);
      expect(answer.note, isNull, reason: typed);
      expect(answer.changedWords, isEmpty, reason: typed);
      expect(answer.correction, isNull, reason: typed);
    }
  });

  test('only flags the missing accent alongside a valid regional form', () {
    final answer = Answer.grade(
      'BUSCA\u0301 el i\u0301cono del microfono.',
      'Busca el icono del micrófono.',
    );
    expect(answer.correct, isTrue);
    expect(answer.note, 'Watch the accents');
    expect(answer.changedWords, {4});
    final correction = answer.correction!;
    expect(
      answer.expected.substring(correction.start, correction.end),
      'micrófono',
    );
    expect(Answer.grade('Que talla usás', '¿Qué talla usas?').changedWords, {
      0,
    });
    expect(
      Answer.grade('Podes repetirlo', '¿Podés repetirlo?').note,
      'Watch the accents',
    );
  });

  test('keeps alternatives, language and verb agreement distinct', () {
    final exact = Answer.grade(
      'Vivís cerca',
      '¿Vives cerca?',
      alternatives: ['¡Vivís cerca!'],
    );
    expect(exact.expected, '¡Vivís cerca!');
    expect(Answer.grade('Vivís', 'Vives', spanish: false).correct, isFalse);
    for (final wrong in [
      '¿Me puede enviar la dirección?',
      '¿Me podés enviar las direcciones?',
      '¿No me podés enviar la dirección?',
      '¿Me podéis enviar la dirección?',
    ]) {
      expect(
        Answer.grade(wrong, '¿Me puedes enviar la dirección?').correct,
        isFalse,
        reason: wrong,
      );
    }
    expect(Answer.grade('La tienda abrí', 'La tienda abre').correct, isFalse);
    expect(Answer.grade('Vos tarjeta', 'Tu tarjeta').correct, isFalse);
    expect(
      Answer.grade('¿Abrí la tienda?', '¿Abre la tienda?').correct,
      isFalse,
    );
    final mistake = Answer.grade(
      '¿Me podés enviar las direcciones?',
      '¿Me puedes enviar la dirección?',
    );
    expect(mistake.changedWords, {3, 4});
  });

  test('distinguishes Spanish ñ and explains gender and vowel changes', () {
    final enye = Answer.grade('Manana', 'Mañana');
    expect(enye.correct, isFalse);
    expect(enye.explanation, contains('ñ'));
    expect(Answer.grade('man\u0303ana', 'mañana').correct, isTrue);
    expect(
      Answer.grade('Una café', 'Un café').explanation,
      contains('masculine'),
    );
    expect(
      Answer.grade('El mesa', 'La mesa').explanation,
      contains('feminine'),
    );
    expect(Answer.grade('casa', 'cosa').explanation, contains('vowel'));
  });

  test('keeps meaningful boundaries, repeated words and non-Latin words', () {
    expect(wordsOf('¡Sí, sí! ¿Qué tal? That’s all. 水'), [
      'Sí',
      'sí',
      'Qué',
      'tal',
      'That’s',
      'all',
      '水',
    ]);
    for (final wrong in ['.?!', 'estoybien', 'bien estoy', 'Estoy muy bien']) {
      expect(Answer.grade(wrong, 'Estoy bien').correct, isFalse);
    }
    expect(Answer.grade('sí', 'Sí, sí').correct, isFalse);
    expect(Answer.grade('水', 'お茶').correct, isFalse);
  });

  test('a separate “no” does not negate the next statement', () {
    for (final input in [
      'No, como carne.',
      '¡NO! Como carne.',
      'No. Como carne.',
      'No… como carne.',
    ]) {
      final answer = Answer.grade(input, 'No como carne.');
      expect(answer.correct, isFalse, reason: input);
      expect(answer.changedWords, {0});
      expect(answer.correction, (start: 0, end: 2));
      expect(answer.explanation, contains('negative'));
    }
    final reply = Answer.grade(
      'No está debajo de la mesa.',
      'No, está debajo de la mesa.',
    );
    expect(reply.correct, isFalse);
    expect(reply.explanation, contains('separate'));
    final later = Answer.grade(
      'Te veo, pero no, te oigo.',
      'Te veo, pero no te oigo.',
    );
    expect(later.correct, isFalse);
    expect(later.changedWords, {3});
  });

  test('keeps ordinary punctuation optional around negation', () {
    for (final (typed, expected) in [
      ('¡No como carne!', 'No como carne.'),
      ('Perdona no entiendo', 'Perdona, no entiendo.'),
      ('No gracias', 'No, gracias.'),
      ('No sin azúcar', 'No, sin azúcar.'),
      ('¡No!', 'No'),
    ]) {
      expect(Answer.grade(typed, expected).correct, isTrue, reason: typed);
    }
  });

  test('explicit changes of stress can change person, tense or meaning', () {
    for (final (typed, expected, position) in [
      ('Pagó en efectivo.', 'Pago en efectivo.', 0),
      ('¿Cómo llego\u0301 al parque?', '¿Cómo llego al parque?', 1),
      ('Sí llueve, vamos al museo.', 'Si llueve, vamos al museo.', 0),
      ('Compré un litro de leche.', 'Compre un litro de leche.', 0),
      ('Haré una tortilla de papás.', 'Haré una tortilla de papas.', 4),
      ('Publicó', 'Público', 0),
    ]) {
      final answer = Answer.grade(typed, expected);
      expect(answer.correct, isFalse, reason: typed);
      expect(answer.changedWords, {position}, reason: typed);
      expect(answer.correction, isNotNull, reason: typed);
      expect(answer.explanation, isNot(contains('“ñ”')), reason: typed);
    }
    expect(
      Answer.grade("Pa'gó en efectivo.", 'Pago en efectivo.').correct,
      isFalse,
    );
    expect(
      Answer.grade('Hacé mucho calor', 'Hace mucho calor').correct,
      isFalse,
    );
  });

  test('an omitted accent is still a spelling reminder', () {
    for (final (typed, expected) in [
      ('Si, es correcto.', 'Sí, es correcto.'),
      ('Mi papa se llama Luis.', 'Mi papá se llama Luis.'),
      ('Compre los regalos.', 'Compré los regalos.'),
      ('¿Dónde esta el cafe?', '¿Dónde está el café?'),
    ]) {
      final answer = Answer.grade(typed, expected);
      expect(answer.correct, isTrue, reason: typed);
      expect(answer.note, 'Watch the accents', reason: typed);
    }
  });

  test('accepts the same quantity in digits, including a compound number', () {
    for (final (typed, expected) in [
      ('2 vasos de agua.', 'Dos vasos de agua.'),
      ('Quiero 3 manzanas.', 'Quiero tres manzanas.'),
      ('¿Has dicho 8?', '¿Has dicho ocho?'),
      ('Tengo el asiento 12.', 'Tengo el asiento doce.'),
      ('250 gramos de queso.', 'Doscientos cincuenta gramos de queso.'),
      ('Son 800 euros mensuales.', 'Son ochocientos euros mensuales.'),
      ('Mi abuela tiene 70 años.', 'Mi abuela tiene setenta años.'),
    ]) {
      final answer = Answer.grade(typed, expected);
      expect(answer.correct, isTrue, reason: typed);
      expect(answer.note, isNull, reason: typed);
      expect(answer.changedWords, isEmpty, reason: typed);
    }
    final accent = Answer.grade(
      'La linea 2 esta cortada.',
      'La línea dos está cortada.',
    );
    expect(accent.note, 'Watch the accents');
    expect(accent.changedWords, {1, 3});
    expect(
      Answer.grade('No quiero 3 manzanas.', 'Quiero tres manzanas.').correct,
      isFalse,
    );
    expect(
      Answer.grade('2 euros', 'Two euros', spanish: false).correct,
      isFalse,
    );
  });

  test('rejects altered quantities even when punctuation hides the change', () {
    for (final quantity in [
      'tres',
      '3',
      '20',
      '02',
      '+2',
      '-2',
      '−2',
      '- 2',
      '2%',
      '2 €',
      '2,5',
      '2.0',
      '2/3',
      '2:00',
      '1+1',
      '2 2',
      '2 o 3',
    ]) {
      expect(
        Answer.grade('$quantity vasos de agua.', 'Dos vasos de agua.').correct,
        isFalse,
        reason: quantity,
      );
    }
    for (final wrong in ['2,50', '200 50', '200', 'doscientos 50', '25']) {
      expect(
        Answer.grade('$wrong gramos', 'Doscientos cincuenta gramos').correct,
        isFalse,
        reason: wrong,
      );
    }
    expect(Answer.grade('1 café', 'Un café').correct, isFalse);
    expect(Answer.grade('Tengo 2 anos', 'Tengo dos años').correct, isFalse);
  });

  test('preserves the shared English article and trailing please', () {
    final answer = Answer.grade(
      'A slice of toast, please.',
      'A coffee, please.',
    );
    expect(answer.explanation, 'Use “coffee” in place of “slice of toast”.');
    expect(answer.changedWords, {1, 2, 3});
    expect(answer.correction, (start: 2, end: 8));
  });

  test(
    'aligns accented phrases and repeated words without blaming the suffix',
    () {
      final answer = Answer.grade(
        'Un té con limón, por favor.',
        'Un café, por favor.',
      );
      expect(answer.explanation, 'Use “café” in place of “té con limón”.');
      expect(answer.changedWords, {1, 2, 3});
      final repeated = Answer.grade(
        'Un café café con leche',
        'Un café con leche',
      );
      expect(repeated.explanation, 'Leave out “café”.');
      expect(repeated.changedWords, {2});
      expect(repeated.correction, isNull);
      final missing = Answer.grade('Si, un café.', 'Sí, sí, un café.');
      expect(missing.explanation, 'Add “sí” before “un”.');
      expect(missing.changedWords, isEmpty);
      expect(missing.correction, (start: 4, end: 6));
      final accent = Answer.grade(
        'Dos cafes, por favor.',
        'Dos cafés, por favor.',
      );
      expect(accent.changedWords, {1});
    },
  );

  test('explains the first mismatch, including missing and extra words', () {
    final mistake = Answer.grade(
      'Quiero una vaso de té',
      'Quiero un vaso de café',
    );
    expect(mistake.correct, isFalse);
    expect(mistake.explanation, contains('“una”'));
    expect(mistake.explanation, contains('“un”'));
    expect(mistake.explanation, isNot(contains('“té”')));
    expect(
      Answer.grade('Yo agua', 'Yo bebo agua').explanation,
      contains('“bebo”'),
    );
    expect(Answer.grade('Un té más', 'Un té').explanation, contains('“más”'));
    expect(
      Answer.grade('Abre', 'Abre la puerta').explanation,
      contains('“la puerta”'),
    );
  });

  test('normalizes spoken Spanish numbers and times only in speech mode', () {
    expect(
      Answer.grade(
        'También quiero 6 lonchas de jamón.',
        'También quiero seis lonchas de jamón.',
        spoken: true,
      ).correct,
      isTrue,
    );
    expect(
      Answer.grade(
        'En cualquier caso, te llamaré a las 10:00.',
        'En cualquier caso, te llamaré a las diez.',
        spoken: true,
      ).correct,
      isTrue,
    );
    expect(
      Answer.grade(
        'También quiero 5 lonchas de jamón.',
        'También quiero seis lonchas de jamón.',
        spoken: true,
      ).correct,
      isFalse,
    );
    expect(
      Answer.grade(
        'En cualquier caso, te llamaré a las 10:30.',
        'En cualquier caso, te llamaré a las diez.',
        spoken: true,
      ).correct,
      isFalse,
    );
    expect(
      Answer.grade(
        'En cualquier caso, te llamaré a las 10:00.',
        'En cualquier caso, te llamaré a las diez.',
      ).correct,
      isFalse,
    );
  });
}
