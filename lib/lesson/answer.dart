// Keep elisions and hyphenated words on one tile, including curly quotes.
final _word = RegExp(
  r"[\p{L}\p{N}][\p{L}\p{N}\p{M}]*(?:['‘’ʼ＇‐‑-][\p{L}\p{N}\p{M}]+)*",
  unicode: true,
);

List<String> wordsOf(String text) => [
  for (final match in _word.allMatches(text)) match[0]!,
];

final _quotes = RegExp('[‘’ʼ＇]');
// Spanish keyboards may submit decomposed characters. Ñ is a letter in its
// own right, so fold only vowel accents for the second, lenient comparison.
String _plain(String word) => word
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u')
    .replaceAll('ü', 'u');

String _normalize(String text) => wordsOf(text)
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

/// Use the same identity for filtering distractors and comparing answers.
String answerKey(String text) => _plain(_normalize(text)).replaceAll("'", '');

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
  late final _changes = _align(
    _typed.map(correct ? _normalize : answerKey).toList(),
    _target.map(correct ? _normalize : answerKey).toList(),
  );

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
  }) {
    final typed = _normalize(submitted);
    final plain = _plain(typed);
    final spellings = [expected, ...alternatives];
    Answer? close;
    for (final spelling in spellings) {
      final standard = _normalize(spelling);
      if (standard.isEmpty) continue;
      if (typed == standard) {
        return Answer._(submitted, spelling, true, null);
      }
      final target = _plain(standard);
      if (plain == target) {
        close = Answer._(submitted, spelling, true, 'Watch the accents');
      } else if (plain.replaceAll("'", '') == target.replaceAll("'", '') ||
          plain == target.replaceAll("'", ' ')) {
        close ??= Answer._(submitted, spelling, true, 'Watch the apostrophe');
      }
    }
    return close ??
        Answer._(submitted, expected, false, null, spanish: spanish);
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
