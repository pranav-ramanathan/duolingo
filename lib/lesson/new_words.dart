import 'package:senda/core/model.dart';

final vocabularyWord = RegExp(r'[\p{L}\p{M}\p{N}]+', unicode: true);
final _letter = RegExp(r'\p{L}', unicode: true);
final _edgePunctuation = RegExp(r'^\p{P}+|\p{P}+$', unicode: true);
const _functionWords = {
  'el',
  'la',
  'los',
  'las',
  'un',
  'una',
  'unos',
  'unas',
  'a',
  'de',
  'y',
  'e',
  'o',
  'u',
};

String _key(String word) => word
    .toLowerCase()
    .replaceAll('a\u0301', 'á')
    .replaceAll('e\u0301', 'é')
    .replaceAll('i\u0301', 'í')
    .replaceAll('o\u0301', 'ó')
    .replaceAll('u\u0301', 'ú')
    .replaceAll('u\u0308', 'ü')
    .replaceAll('n\u0303', 'ñ');

typedef NewWordHint = ({String english, bool contextual});

/// Maps Spanish word offsets to hints on the first curriculum item teaching
/// that vocabulary. The words in a multiword expression share one hint.
Map<String, Map<int, NewWordHint>> newWordsByItem(Course course) {
  if (course.code != 'es') return const {};

  final items = course.lessons.expand((lesson) => lesson.items);
  final hintsByItem = {
    for (final phrase in items)
      phrase.id: {
        for (final entry in phrase.wordHints.entries)
          vocabularyWord
                  .allMatches(entry.key)
                  .map((word) => _key(word[0]!))
                  .join(' '):
              entry.value,
      },
  };
  final expressions = <String, Set<int>>{};
  for (final hints in hintsByItem.values) {
    for (final target in hints.keys) {
      final words = target.split(' ');
      if (words.length > 1) {
        (expressions[words.first] ??= {}).add(words.length);
      }
    }
  }
  final expressionKeys = hintsByItem.values
      .expand((hints) => hints.keys)
      .toSet();
  final seen = <String>{};
  final result = <String, Map<int, NewWordHint>>{};
  for (final phrase in items) {
    final matches = vocabularyWord.allMatches(phrase.target).toList();
    final words = matches.map((word) => _key(word[0]!)).toList();
    final introductions = <String, NewWordHint>{};
    final offsets = <int, NewWordHint>{};
    final itemHints = hintsByItem[phrase.id]!;
    for (var i = 0; i < words.length;) {
      var count = 1;
      var target = words[i];
      for (final length in expressions[target] ?? const <int>{}) {
        if (length <= count || i + length > words.length) continue;
        final candidate = words.skip(i).take(length).join(' ');
        if (expressionKeys.contains(candidate)) {
          target = candidate;
          count = length;
        }
      }
      if (_letter.hasMatch(target) && !_functionWords.contains(target)) {
        if (seen.add(target)) {
          final hint = itemHints[target];
          final english = hint ?? phrase.english;
          introductions[target] = (
            english: english.replaceAll(_edgePunctuation, ''),
            contextual: hint == null && count != words.length,
          );
        }
        if (introductions[target] case final hint?) {
          for (final match in matches.skip(i).take(count)) {
            offsets[match.start] = hint;
          }
        }
      }
      // Once taught in an expression, a component is familiar on its own.
      seen.addAll(words.skip(i).take(count));
      i += count;
    }
    if (offsets.isNotEmpty) result[phrase.id] = Map.unmodifiable(offsets);
  }
  return Map.unmodifiable(result);
}
