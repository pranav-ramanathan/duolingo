import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/practice/pair_round.dart';

const _bread = Phrase(id: 'bread', target: 'Pan', english: 'Bread', tip: '');
const _milk = Phrase(id: 'milk', target: 'Leche', english: 'Milk', tip: '');
const _water = Phrase(id: 'water', target: 'Agua', english: 'Water', tip: '');

void main() {
  test('a board cannot contain ambiguous targets or translations', () {
    final round = PairRound([
      _bread,
      _milk,
      const Phrase(id: 'pan', target: '¡PAN!', english: 'Loaf', tip: ''),
      const Phrase(id: 'dairy', target: 'Lácteo', english: 'milk', tip: ''),
      _water,
    ]);
    expect(round.targets, unorderedEquals([_bread, _milk, _water]));
    expect(round.translations, unorderedEquals(round.targets));
    expect(round.translations, isNot(orderedEquals(round.targets)));
  });

  test('reselect, deselect and tap either column first without a penalty', () {
    final round = PairRound([_bread, _milk, _water]);
    round.pick(_bread, target: true);
    round.pick(_milk, target: true);
    round.pick(_milk, target: true);
    expect(round.selection, isNull);
    round.pick(_water, target: false);
    round.pick(_water, target: true);
    round.pick(_water, target: true);
    round.pick(_water, target: false);
    expect(round.matched, {'water'});
    expect(round.missed, isEmpty);
    expect(round.xp, 2);
    expect(round.streak, 1);
  });

  test('a retry does not erase the original miss or inflate the streak', () {
    final round = PairRound([_bread, _milk, _water]);
    round.pick(_water, target: false);
    round.pick(_water, target: true);
    round.pick(_bread, target: true);
    round.pick(_milk, target: false);
    expect(round.streak, 0);
    expect(round.best, 1);
    expect(round.missed, {'bread'});
    expect(round.xp, 2);
    for (final phrase in [_bread, _milk]) {
      round.pick(phrase, target: true);
      round.pick(phrase, target: false);
    }
    expect(round.missed, {'bread'});
    expect(round.done, isTrue);
    expect(round.best, 2);
    expect(round.xp, 6);
  });

  test('a second board keeps the streak and never presents just one pair', () {
    for (final size in [6, 7, 8, 9, 10, 14]) {
      final input = List.generate(
        size,
        (i) =>
            Phrase(id: 'phrase-$i', target: 'A $i', english: 'B $i', tip: ''),
      );
      final round = PairRound(input);
      final seen = <String>{};
      for (var board = 0; board < 2; board++) {
        if (board == 1) round.deal();
        expect(round.targets.length, inInclusiveRange(2, 5));
        expect(round.translations, unorderedEquals(round.targets));
        for (final item in round.targets) {
          expect(seen.add(item.id), isTrue);
          round.pick(item, target: true);
          round.pick(item, target: false);
        }
        expect(round.boardCleared, isTrue);
        expect(round.done, board == 1);
      }
      expect(seen, input.take(10).map((p) => p.id).toSet());
      expect(round.best, seen.length);
      expect(round.xp, seen.length * 2);
    }
  });
}
