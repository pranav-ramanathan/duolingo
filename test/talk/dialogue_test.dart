import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/talk/dialogue.dart';

final scenes = Scene.parse(
  File('assets/conversations/es.json').readAsStringSync(),
);

Dialogue atTurn(String title, int number) {
  final scene = scenes.firstWhere((scene) => scene.title == title);
  final game = Dialogue(scene);
  for (final turn in scene.turns.take(number - 1)) {
    game.submit(turn.replies.first);
  }
  return game;
}

void main() {
  test('only finished scenes export approved indices and coaching flags', () {
    final game = Dialogue(scenes.first);
    game.submit('Private note 739');
    game.requestHelp();
    game.submit('  QUISIERA un CAFÉ!!! ');
    game.submit('Con leche');
    game.submit('Sin azucar');
    game.submit('Para llevar');
    expect(game.recap(call: true), isNull);
    game.submit('Con tarjeta');
    final recap = game.recap(call: true)!;
    expect(recap.call, isTrue);
    expect(recap.turns.first, (
      reply: 1,
      retried: true,
      assisted: true,
      corrected: false,
    ));
    expect(recap.turns[1], (
      reply: 2,
      retried: false,
      assisted: false,
      corrected: false,
    ));
    expect(recap.turns[2], (
      reply: 3,
      retried: false,
      assisted: false,
      corrected: true,
    ));
    expect(jsonEncode(recap), isNot(contains('Private note')));
    expect(jsonEncode(recap), isNot(contains('QUISIERA')));
    expect(jsonEncode(recap), isNot(contains('azucar')));
    expect(game.history.first.attempts.first.text, 'Private note 739');
  });

  test('an incompatible or incomplete recap falls back to a model', () {
    final scene = scenes.first;
    final turn = (reply: 12, retried: false, assisted: false, corrected: false);
    for (final length in [1, scene.turns.length]) {
      final stale = RoleplayRecap(
        call: false,
        turns: List.filled(length, turn),
      );
      expect(scene.recapFrom({scene.id: stale}), isNull);
    }
  });

  test(
    'Spanish accepts every published reply and finishes each scene once',
    () {
      expect(scenes.length, greaterThan(1));
      for (final scene in scenes) {
        final game = Dialogue(scene);
        for (final turn in scene.turns) {
          expect(game.finished, isFalse);
          expect(game.current.turn.prompt, turn.prompt);
          for (final reply in turn.replies) {
            final attempt = Dialogue(scene);
            for (final previous in scene.turns.take(game.completed)) {
              attempt.submit(previous.replies.first);
            }
            expect(attempt.submit(reply)?.accepted, isTrue, reason: reply);
            expect(attempt.completed, game.completed + 1);
            expect(
              attempt.history[game.completed].attempts.single.correction,
              isNull,
            );
          }
          expect(game.submit('un café spaghetti unrelated')?.accepted, isFalse);
          game.submit(turn.replies.last);
        }
        expect(game.finished, isTrue);
        expect(game.completed, scene.turns.length);
        expect(game.submit(scene.turns.last.replies.first), isNull);
        expect(game.history.last.attempts, hasLength(2));
        final recap = game.recap(call: false)!;
        expect(scene.recapFrom({scene.id: recap}), same(recap));
        for (final (index, answer) in recap.turns.indexed) {
          final choices = scene.turns[index].replies;
          expect(choices[answer.reply], choices.last);
          expect(answer.retried, isTrue);
        }
      }
    },
  );

  test(
    'unrelated replies stay in the transcript and offer more help on retry',
    () {
      final game = Dialogue(scenes.first);
      expect(game.submit('   '), isNull);
      expect(game.submit('No quiero un café')!.accepted, isFalse);
      expect(game.current.clarification, contains('Ask for a coffee'));
      expect(game.submit('Un café con un perro')!.accepted, isFalse);
      expect(game.current.clarification, contains('Un café, por favor.'));
      expect(game.completed, 0);
      expect(game.submit('  ¡ME PONE UN CAFÉ, por FAVOR!  ')!.accepted, isTrue);
      expect(game.completed, 1);
      expect(game.history.first.attempts, hasLength(3));
      expect(
        game.history.first.attempts.last.text,
        '¡ME PONE UN CAFÉ, por FAVOR!',
      );
      expect(game.current.turn.prompt, '¿Solo o con leche?');
      expect(game.submit('Un café')!.accepted, isFalse);
      expect(game.submit('Con leche')!.accepted, isTrue);
      expect(game.submit('Sí, gracias')!.accepted, isFalse);
      expect(game.submit('No')!.accepted, isTrue);
    },
  );

  test(
    'recognizes spoken variants, courtesy phrases, accents and mild typos',
    () {
      for (final text in [
        'Quiero un cafe por favor',
        'Hola. Quisiera un cafe\u0301, gracias',
        'Quiseira un café',
        '¿Me puede traer un café?',
        'Buenos días, me gustaría un café, por favor.',
        'Yo quisiera un café.',
      ]) {
        final game = Dialogue(scenes.first);
        expect(game.submit(text)?.accepted, isTrue, reason: text);
      }
      final game = Dialogue(scenes.first);
      expect(game.submit('Yo me gustaría un café')?.accepted, isFalse);
      expect(game.submit('Un cafe')?.correction, 'Un café, por favor.');
      game.submit('Con leche');
      expect(game.submit('Sin azucar')?.correction, 'Sin azúcar.');
    },
  );

  test(
    'accepts speech recognizer digits without accepting other quantities',
    () {
      final game = Dialogue(
        scenes.firstWhere((scene) => scene.title == 'Fruit for a picnic'),
      );
      game.submit('Medio kilo de fresas');
      game.submit('Son para hoy');
      expect(game.submit('2 manzanas verdes')?.accepted, isFalse);
      expect(game.submit('3 manzanas verdes')?.accepted, isTrue);
    },
  );

  test('rejects a broken dialogue at load time', () {
    for (final value in [
      '{}',
      '{"scenes":[]}',
      '{"scenes":[{"title":"Cafe","goal":"Buy coffee","turns":[]}]}',
    ]) {
      expect(() => Scene.parse(value), throwsFormatException);
    }
  });

  test('service phrases cannot introduce infinitives on the train journey', () {
    for (final (turn, invalid, valid) in [
      (1, '¿Me da ir a Sevilla?', 'Quisiera ir a Sevilla.'),
      (
        3,
        '¿Me pone salir mañana por la mañana?',
        'Me gustaría salir mañana por la mañana.',
      ),
      (5, '¿Me trae volver el domingo?', 'Quiero volver el domingo.'),
    ]) {
      final game = atTurn('A ticket to Seville', turn);
      expect(game.submit(invalid)?.accepted, isFalse, reason: invalid);
      expect(game.submit(valid)?.accepted, isTrue, reason: valid);
    }
    expect(
      atTurn('Coffee to go', 1).submit('¿Me da un café?')?.accepted,
      isTrue,
    );
    expect(
      atTurn(
        'Fruit for a picnic',
        1,
      ).submit('¿Me trae medio kilo de fresas?')?.accepted,
      isTrue,
    );
  });

  test('the directions scene requires a thank you, not just agreement', () {
    for (final reply in [
      'Gracias por tu ayuda',
      'Gracias por ayudarme',
      'Gracias',
      'Perfecto, gracias',
    ]) {
      final game = atTurn('A walk to the market', 5);
      expect(game.submit('Perfecto')?.accepted, isFalse);
      expect(game.submit(reply)?.accepted, isTrue, reason: reply);
    }
  });

  test('recognition of the exact hour and half past preserves the time', () {
    for (final (title, turn, reply) in [
      ('A walk before work', 1, 'Me levanto a las 7:00.'),
      ('A walk before work', 2, 'Empiezo a las 09:00.'),
      ('A walk before work', 3, 'Sí, ¿a las 7:30?'),
      ('A ticket to Seville', 4, 'A las 9:00 está bien.'),
      ('Rain changes the plan', 3, 'Es demasiado pronto. ¿Qué tal a las 5:00?'),
    ]) {
      final game = atTurn(title, turn);
      expect(game.submit(reply)?.accepted, isTrue, reason: reply);
    }
    final game = atTurn('A walk before work', 1);
    expect(game.submit('Me levanto a las 7:30.')?.accepted, isFalse);
    expect(game.submit('Me levanto a las 7:45.')?.accepted, isFalse);
  });

  test(
    'normalizes equivalent Spanish quantities and times across all scenes',
    () {
      for (final (number, turn, spoken, numeric) in [
        (
          14,
          1,
          'Doscientos cincuenta gramos de queso.',
          '250 gramos de queso.',
        ),
        (
          14,
          5,
          'También quiero seis lonchas de jamón.',
          'También quiero 6 lonchas de jamón.',
        ),
        (17, 6, 'A las seis y media me va bien.', 'A las 6:30 me va bien.'),
        (18, 2, 'El martes a las once.', 'El martes a las 11:00.'),
        (22, 1, 'A los ocho años.', 'A los 8 años.'),
        (24, 3, 'Cien euros por persona.', '100 euros por persona.'),
        (
          26,
          1,
          'Mi abuela cumplía ochenta años.',
          'Mi abuela cumplía 80 años.',
        ),
        (29, 6, 'Podría empezar el quince.', 'Podría empezar el 15.'),
        (
          36,
          6,
          'En cualquier caso, te llamaré a las diez.',
          'En cualquier caso, te llamaré a las 10:00.',
        ),
      ]) {
        final scene = scenes[number - 1];
        final game = Dialogue(scene);
        for (final prior in scene.turns.take(turn - 1)) {
          game.submit(prior.replies.first);
        }
        expect(game.submit(numeric)?.accepted, isTrue, reason: numeric);
        expect(game.completed, turn, reason: spoken);
      }
      final late = scenes.last;
      final wrong = Dialogue(late);
      for (final prior in late.turns.take(5)) {
        wrong.submit(prior.replies.first);
      }
      expect(
        wrong.submit('En cualquier caso, te llamaré a las 10:30.')?.accepted,
        isFalse,
      );
      expect(
        wrong.submit('En cualquier caso, te llamaré a las 11:00.')?.accepted,
        isFalse,
      );
    },
  );
}
