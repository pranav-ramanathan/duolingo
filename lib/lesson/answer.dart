import 'package:senda/core/spanish_numbers.dart';

// Keep elisions and hyphenated words on one tile, including curly quotes.
final _word = RegExp(
  r"[\p{L}\p{N}][\p{L}\p{N}\p{M}]*(?:['‘’ʼ＇‐‑-][\p{L}\p{N}\p{M}]+)*",
  unicode: true,
);

List<String> wordsOf(String text) => [
  for (final match in _word.allMatches(text)) match[0]!,
];

final _quotes = RegExp('[‘’ʼ＇]');
final _accentedVowels = RegExp('[áéíóúü]');

// Spanish keyboards may submit decomposed characters. Ñ is a letter in its
// own right, so fold only vowel accents for the second, lenient comparison.
String _plain(String word) => word
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u')
    .replaceAll('ü', 'u');

// "No, como carne" answers no, then says I eat meat. "No como carne"
// negates the verb. Leave punctuation optional in replies like "No, gracias".
final _pauseAfterNo = RegExp(
  r'\s*[,.;:!?¡¿…—–][^\p{L}\p{N}]*(?=\p{L})(?!(?:gracias|sin|por|pero)\b)',
  unicode: true,
  caseSensitive: false,
);

String _normalize(String text, {bool markNegation = false}) => _word
    .allMatches(text)
    .map((match) {
      final word = match[0]!;
      if (markNegation &&
          word.toLowerCase() == 'no' &&
          _pauseAfterNo.matchAsPrefix(text, match.end) != null) {
        return 'no,';
      }
      return word;
    })
    .join(' ')
    .toLowerCase()
    .replaceAll('a\u0301', 'á')
    .replaceAll('e\u0301', 'é')
    .replaceAll('i\u0301', 'í')
    .replaceAll('o\u0301', 'ó')
    .replaceAll('u\u0301', 'ú')
    .replaceAll('u\u0308', 'ü')
    .replaceAll('n\u0303', 'ñ')
    .replaceAll(_quotes, "'")
    .replaceAll(RegExp('[‐‑]'), '-');

String _fold(String normalized) => _plain(normalized).replaceAll("'", '');

/// A loose comparison for search, distractors and word alignment.
String answerKey(String text) => _fold(_normalize(text));

// Read one unsigned quantity before punctuation is stripped. A sign, a
// decimal separator, a second number or a unit symbol must not disappear.
final _quantity = RegExp(
  r'^(?:[\p{L}\p{M}\s¿¡!?.,]*[\s¿¡])?([0-9]{1,3})(?:[\s.,!?][\p{L}\p{M}\s¿¡!?.,]*)?$',
  unicode: true,
);
const _cardinals = {
  'dos': '2',
  'tres': '3',
  'cuatro': '4',
  'cinco': '5',
  'seis': '6',
  'siete': '7',
  'ocho': '8',
  'nueve': '9',
  'diez': '10',
  'once': '11',
  'doce': '12',
  'quince': '15',
  'veinte': '20',
  'treinta': '30',
  'cincuenta': '50',
  'sesenta': '60',
  'setenta': '70',
  'ochenta': '80',
  'cien': '100',
  'doscientos cincuenta': '250',
  'ochocientos': '800',
};
final _cardinal = RegExp(
  r'\b(?:' + _cardinals.keys.join('|') + r')\b',
  caseSensitive: false,
);

// Whole words only. A suffix rule for voseo would also excuse accents on
// nouns or change the person of an unrelated verb.
const _regionalForms = {
  'chofer': 'chófer',
  'choferes': 'chóferes',
  'icono': 'ícono',
  'iconos': 'íconos',
  'tú': 'vos',
  'acuérdate': 'acordate',
  'avísame': 'avisame',
  'bájate': 'bajate',
  'fíjate': 'fijate',
  'llévate': 'llevate',
  'acuerdas': 'acordás',
  'andas': 'andás',
  'animas': 'animás',
  'apuntas': 'apuntás',
  'cambias': 'cambiás',
  'cierres': 'cerrés',
  'confirmas': 'confirmás',
  'dices': 'decís',
  'encargas': 'encargás',
  'envías': 'enviás',
  'eres': 'sos',
  'escuchas': 'escuchás',
  'guardas': 'guardás',
  'hablas': 'hablás',
  'haces': 'hacés',
  'llamas': 'llamás',
  'llevas': 'llevás',
  'mandas': 'mandás',
  'necesitas': 'necesitás',
  'olvides': 'olvidés',
  'opinas': 'opinás',
  'oyes': 'oís',
  'pareces': 'parecés',
  'pasas': 'pasás',
  'piensas': 'pensás',
  'prestas': 'prestás',
  'puedes': 'podés',
  'quieres': 'querés',
  'recomiendas': 'recomendás',
  'recuerdas': 'recordás',
  'sumas': 'sumás',
  'tienes': 'tenés',
  'tocas': 'tocás',
  'usas': 'usás',
  'vienes': 'venís',
  'vives': 'vivís',
};

// The course also uses some of these words as nouns and third-person
// verbs, e.g. "el recibo de compra" and "la piscina abre".
const _initialCommands = {
  'abre': 'abrí',
  'atraviesa': 'atravesá',
  'baja': 'bajá',
  'busca': 'buscá',
  'compra': 'comprá',
  'cruza': 'cruzá',
  'detente': 'detenete',
  'disculpa': 'disculpá',
  'dobla': 'doblá',
  'gira': 'girá',
  'haz': 'hacé',
  'localiza': 'localizá',
  'perdona': 'perdoná',
  'pulsa': 'pulsá',
  'sigue': 'seguí',
  'toma': 'tomá',
  'trae': 'traé',
  'tuerce': 'torcé',
};

// Preserve the learner's valid regional words in a correction, even when
// another word in the same answer really is missing an accent.
String _regionalSpelling(String spelling, List<String> input) {
  var index = 0;
  return spelling.replaceAllMapped(_word, (match) {
    final word = match[0]!;
    final i = index++;
    if (i >= input.length) return word;
    final typed = input[i];
    final target = word.toLowerCase();
    if (_regionalForms[target] == typed ||
        _regionalForms[typed] == target ||
        (i == 0 &&
            !spelling.contains('?') &&
            (_initialCommands[target] == typed ||
                _initialCommands[typed] == target))) {
      return word[0] == target[0]
          ? typed
          : typed[0].toUpperCase() + typed.substring(1);
    }
    return word;
  });
}

typedef _Change = ({int from, int until, int target, int end});

/// Align whole words by longest common subsequence. A replacement can span
/// several words on either side. Shared words keep their original positions.
List<_Change> _align(List<String> input, List<String> expected) {
  final n = input.length;
  final m = expected.length;
  final lengths = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      final skip = lengths[i + 1][j];
      final add = lengths[i][j + 1];
      lengths[i][j] = input[i] == expected[j]
          ? 1 + lengths[i + 1][j + 1]
          : skip > add
          ? skip
          : add;
    }
  }
  final changes = <_Change>[];
  var i = 0;
  var j = 0;
  while (i < n || j < m) {
    if (i < n && j < m && input[i] == expected[j]) {
      i++;
      j++;
      continue;
    }
    final from = i;
    final target = j;
    while ((i < n || j < m) && (i == n || j == m || input[i] != expected[j])) {
      if (j == m || (i < n && lengths[i + 1][j] >= lengths[i][j + 1])) {
        i++;
      } else {
        j++;
      }
    }
    changes.add((from: from, until: i, target: target, end: j));
  }
  return changes;
}

class Answer {
  Answer._(
    this.submitted,
    this.expected,
    this.correct,
    this.note, {
    this.spanish = true,
  });

  final String submitted;
  final String expected;
  final bool correct;
  final String? note;
  final bool spanish;

  late final _typed = wordsOf(submitted);
  late final _target = wordsOf(expected);
  late final _changes = _wordChanges();

  List<_Change> _wordChanges() {
    final input = _normalize(submitted, markNegation: spanish);
    final model = _normalize(expected, markNegation: spanish);
    // Ignore a missing accent when explaining a vocabulary error, but
    // keep the accent visible when it is the only difference.
    final fold = !correct && _fold(input) != _fold(model);
    List<String> keys(String text) =>
        text.isEmpty ? const [] : (fold ? _fold(text) : text).split(' ');
    return _align(keys(input), keys(model));
  }

  late final Set<int> changedWords = {
    for (final change in _changes)
      for (var i = change.from; i < change.until; i++) i,
  };

  /// Underline the replacement phrase, never a word after an extra token.
  ({int start, int end})? get correction {
    final first = _changes.firstOrNull;
    if (first == null || first.target == first.end) return null;
    final matches = _word.allMatches(expected).toList();
    return (
      start: matches[first.target].start,
      end: matches[first.end - 1].end,
    );
  }

  factory Answer.grade(
    String submitted,
    String expected, {
    Iterable<String> alternatives = const [],
    bool spanish = true,
    bool spoken = false,
  }) {
    String normalize(String text) => _normalize(
      spanish && spoken ? normalizeSpanishSpokenNumbers(text) : text,
      markNegation: spanish,
    );
    Answer accepted(String model, [String? note]) =>
        Answer._(submitted, model, true, note, spanish: spanish);

    final typed = normalize(submitted);
    final plain = _plain(typed);
    final input = typed.split(' ');
    final digits = spanish ? _quantity.firstMatch(submitted)?.group(1) : null;
    String matchSpelling(String spelling) {
      if (!spanish) return spelling;
      if (digits != null) {
        spelling = spelling.replaceAllMapped(_cardinal, (match) {
          final word = match[0]!;
          return _cardinals[word.toLowerCase()] == digits ? digits : word;
        });
      }
      return _regionalSpelling(spelling, input);
    }

    final spellings = [expected, ...alternatives];
    Answer? equivalent;
    Answer? close;
    for (final spelling in spellings) {
      final standard = normalize(spelling);
      if (standard.isEmpty) continue;
      if (typed == standard) return accepted(spelling);
      if (equivalent != null) continue;
      final model = matchSpelling(spelling);
      final normalized = model == spelling ? standard : normalize(model);
      if (typed == normalized) {
        equivalent = accepted(model);
        continue;
      }
      final target = _plain(normalized);
      if (plain == target) {
        // Missing accents get a reminder. Adding or moving one can change
        // meaning (si / sí) or the subject and tense (pago / pagó).
        if (spanish &&
            _accentedVowels
                .allMatches(typed)
                .any((mark) => normalized[mark.start] != mark[0])) {
          continue;
        }
        close = accepted(model, 'Watch the accents');
      } else if ((!spanish || target.contains("'")) &&
          (plain.replaceAll("'", '') == target.replaceAll("'", '') ||
              plain == target.replaceAll("'", ' '))) {
        close ??= accepted(model, 'Watch the apostrophe');
      }
    }
    return equivalent ??
        close ??
        Answer._(
          submitted,
          matchSpelling(expected),
          false,
          null,
          spanish: spanish,
        );
  }

  String get explanation {
    if (correct) return note ?? 'You got it right!';
    final change = _changes.firstOrNull;
    if (change == null) return 'Check the spelling.';
    final actual = _typed.sublist(change.from, change.until).join(' ');
    final word = _target.sublist(change.target, change.end).join(' ');
    if (word.isEmpty) return 'Leave out “$actual”.';
    if (actual.isEmpty) {
      if (change.from == _typed.length) return 'Add “$word” at the end.';
      final next = _typed[change.from];
      return 'Add “$word” before “$next”.';
    }
    final correction = 'Use “$word” in place of “$actual”.';
    if (!spanish) return correction;
    final right = answerKey(word);
    final wrong = answerKey(actual);
    if (word.toLowerCase() == 'no' && actual.toLowerCase() == 'no') {
      final model = _normalize(expected, markNegation: true).split(' ');
      return model[change.target] == 'no,'
          ? 'Pause after “no” here. It is a separate reply.'
          : 'Keep “no” with the verb to make the sentence negative.';
    }
    if (right == wrong) return correction;
    if (right.replaceAll('ñ', 'n') == wrong.replaceAll('ñ', 'n')) {
      return '$correction Spanish “ñ” is a separate letter. It sounds like the “ny” in “canyon”.';
    }
    const articles = {
      'un': 'masculine singular',
      'una': 'feminine singular',
      'unos': 'masculine plural',
      'unas': 'feminine plural',
      'el': 'masculine singular',
      'la': 'feminine singular',
      'los': 'masculine plural',
      'las': 'feminine plural',
    };
    if (articles.containsKey(right) &&
        articles.containsKey(wrong) &&
        change.target + 1 < _target.length) {
      final noun = _target[change.target + 1];
      if (right == 'el' && answerKey(noun) == 'agua') {
        return '$correction “Agua” is feminine, but its stressed first “a” takes “el” in the singular.';
      }
      return '$correction Use the ${articles[right]} article here, as in “$word $noun”.';
    }
    final vowels = RegExp('[aeiou]');
    if (right.length == wrong.length &&
        right.replaceAll(vowels, '_') == wrong.replaceAll(vowels, '_')) {
      return '$correction Keep each Spanish vowel short and steady. Changing a vowel can change the meaning.';
    }
    return correction;
  }
}
