import 'dart:collection';
import 'dart:convert';

import 'package:senda/core/model.dart';
import 'package:senda/core/spanish_numbers.dart';

part 'spanish_phrases.dart';

class Scene {
  Scene._(this.title, this.goal, this.turns);

  final String title;
  final String goal;
  final List<Turn> turns;

  // LearningState scopes these keys to the course. Reordering scenes is safe.
  String get id => title;

  RoleplayRecap? recapFrom(Map<String, RoleplayRecap> recaps) {
    final recap = recaps[id];
    if (recap == null || recap.turns.length != turns.length) return null;
    for (final (i, answer) in recap.turns.indexed) {
      if (answer.reply < 0 || answer.reply >= turns[i].replies.length) {
        return null;
      }
    }
    return recap;
  }

  static List<Scene> parse(String source) {
    final data = jsonDecode(source);
    final scenes = [
      for (final item in _items(data, 'scenes'))
        Scene._(_text(item, 'title'), _text(item, 'goal'), [
          for (final turn in _items(item, 'turns')) Turn._(turn),
        ]),
    ];
    if (scenes.map((scene) => scene.id).toSet().length != scenes.length) {
      throw const FormatException('Scene titles must be unique.');
    }
    return scenes;
  }
}

List<dynamic> _items(Object? value, String key) {
  final items = value is Map ? value[key] : null;
  if (items is List && items.isNotEmpty) return items;
  throw FormatException('Missing $key.');
}

String _text(Object? value, String key) {
  final text = value is Map ? value[key] : null;
  if (text is String && text.trim().isNotEmpty) return text.trim();
  throw FormatException('Missing $key.');
}

class Turn {
  Turn._(Object? data)
    : prompt = _text(data, 'prompt'),
      translation = _text(data, 'translation'),
      hint = _text(data, 'hint'),
      tip = _text(data, 'tip'),
      replies = [
        for (final reply in _items(data, 'replies'))
          if (reply is String && _words(reply).isNotEmpty)
            reply.trim()
          else
            throw const FormatException('Invalid reply.'),
      ];

  final String prompt;
  final String translation;
  final String hint;
  final String tip;
  final List<String> replies;

  late final _models = [for (final reply in replies) _Form(reply, this)];
  late final _thanking = _models.every(
    (m) => m.words.split(' ').contains('gracias'),
  );
  late final _allowsOrders = _models.any((m) => m.plain.endsWith(' por favor'));
  late final _allowsGroupOrders = _models.any(
    (m) => m.plain.contains('queremos ') || m.plain.contains('para los dos'),
  );

  String replyFor(RecapTurn? answer) => replies[answer?.reply ?? 0];
}

class Reply {
  const Reply._(this.text, this._choice, [this.correction]);

  final String text;
  final int? _choice;
  bool get accepted => _choice != null;
  final String? correction;
}

class Exchange {
  Exchange._(this.turn);
  final Turn turn;
  final _attempts = <Reply>[];
  bool _assisted = false;
  List<Reply> get attempts => UnmodifiableListView(_attempts);
  bool get answered => _attempts.lastOrNull?.accepted ?? false;

  String get clarification => _attempts.length < 2
      ? 'Could you try that again? ${turn.hint}'
      : 'Try saying “${turn.replies.first}”';
}

/// Chat and call share one transcript. A retry stays with its original prompt.
class Dialogue {
  Dialogue(this.scene) : _history = [Exchange._(scene.turns.first)];

  final Scene scene;
  final List<Exchange> _history;

  List<Exchange> get history => UnmodifiableListView(_history);
  Exchange get current => _history.last;
  bool get finished => current.answered;
  int get completed => _history.length - (finished ? 0 : 1);

  void requestHelp() => current._assisted = true;

  RoleplayRecap? recap({required bool call}) {
    if (!finished) return null;
    return RoleplayRecap(
      call: call,
      turns: [
        for (final exchange in _history)
          (
            reply: exchange._attempts.last._choice!,
            retried: exchange._attempts.length > 1,
            assisted: exchange._assisted,
            corrected: exchange._attempts.last.correction != null,
          ),
      ],
    );
  }

  Reply? submit(String input) {
    final text = input.trim();
    if (finished || text.isEmpty) return null;
    final reply = _match(text, current.turn);
    current._attempts.add(reply);
    if (reply.accepted && _history.length < scene.turns.length) {
      _history.add(Exchange._(scene.turns[_history.length]));
    }
    return reply;
  }
}

// A pause can change which clause "no" belongs to. "No, vi un pulpo"
// answers the question about fish. "No vi un pulpo" denies seeing one.
final _separator = RegExp(
  r'\b(no)\s*[,.;:!?…—][^\p{L}\p{M}\p{N}\p{Sc}]*(?=[\p{L}\p{N}])|'
  r'[^\p{L}\p{M}\p{N}\p{Sc}]+',
  unicode: true,
);
const _letters = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u'};

// On-device recognition can produce digits, abbreviations or a clock time.
const _spoken = {
  '2': 'dos',
  '3': 'tres',
  '5': 'cinco',
  '6': 'seis',
  '7': 'siete',
  '8': 'ocho',
  '9': 'nueve',
  '10': 'diez',
  '11': 'once',
  '12': 'doce',
  '15': 'quince',
  '80': 'ochenta',
  '100': 'cien',
  'v': 'uve',
  'kg': 'kilo',
  'kilogramo': 'kilo',
};

String _words(String value) => value
    .toLowerCase()
    .replaceAll('n\u0303', 'ñ')
    .replaceAll('a\u0301', 'á')
    .replaceAll('e\u0301', 'é')
    .replaceAll('i\u0301', 'í')
    .replaceAll('o\u0301', 'ó')
    .replaceAll('u\u0301', 'ú')
    .replaceAll('u\u0308', 'ü')
    .replaceAllMapped(_separator, (m) => m[1] == null ? ' ' : 'no, ')
    .trim();

final _greeting = RegExp(
  r'^(?:(?:hola|buen dia|buenos dias|buenas(?: tardes| noches)?|perdon|'
  r'disculpe|disculpa|pues|bueno|eh+|em+|mmm+|por favor|porfa) ){1,4}',
);
final _subject = RegExp(
  r'^yo (?=(quiero|queria|quisiera|querria|me llamo|me levanto|soy|vengo|'
  r'vivo|voy|pago|busco|empiezo|regreso|vuelvo|estoy|fui|me fui|lo quiero|'
  r'puedo|trabajo|tengo|llevo|prefiero|necesito) )|'
  r'^a m[ií] (?=me (?:gusta|gustan|gustaria|encanta|encantan|encantaria) )',
);
final _intenseThanks = RegExp(r'\b(?:muchas|muchisimas|mil) gracias\b');
final _courtesy = RegExp(r',?(?: por favor| porfa| porfi| gracias){1,3}$');
final _thanks = RegExp(r'^gracias( por (tu ayuda|su ayuda|ayudarme|todo))?$');

// Interpret separators while units and clock context are still present.
// A bare "6:00" must never turn into six slices of ham.
final _numeric = RegExp(r'[\d½¼]');
final _minus = RegExp(r'[-−]\s*(?=\d)');
final _clock = RegExp(r'\ba las\s+(0?[1-9]|1[0-2])[:.](00|30)\b(?!\s+y\b)');
final _weight = RegExp(
  r'(?:(500|250)\s*(?:g|gr|gramos)|'
  r'(½|¼|1/2|1/4|0[.,]50?|0[.,]25)\s*(?:kg|kilo|kilogramo))\b',
);
final _hour = RegExp(
  r'\b(a las (?:cinco|seis|siete|nueve|diez|once)) en punto\b(?! y\b)',
);
final _room = RegExp(r'\b(habitacion|cuarto) numero (?=\d+\b|doce\b)');

String _numbers(String text) => text
    .toLowerCase()
    .replaceAll(_minus, ' menos ')
    .replaceAll('€', ' euros ')
    .replaceAllMapped(
      _clock,
      (m) => 'a las ${int.parse(m[1]!)}${m[2] == '30' ? ' y media' : ''}',
    )
    .replaceAllMapped(
      _weight,
      (m) => switch (m[1] ?? m[2]) {
        '250' || '¼' || '1/4' || '0.25' || '0,25' => 'un cuarto de kilo',
        _ => 'medio kilo',
      },
    );

final _accent = RegExp('[áéíóúü]');
final _finalStress = RegExp(r'[áéíóú]$');
const _optionalStress = {
  'acá',
  'ahí',
  'allí',
  'aquí',
  'café',
  'está',
  'menú',
  'ojalá',
  'qué',
  'sí',
};

// Keep final stress on verbs in both directions (llamo/llamó, deje/dejé).
String _plain(String words) {
  if (!_accent.hasMatch(words)) return words;
  return words
      .split(' ')
      .map((word) {
        if (_finalStress.hasMatch(word) && !_optionalStress.contains(word)) {
          return word;
        }
        return word.replaceAllMapped(_accent, (m) => _letters[m[0]]!);
      })
      .join(' ');
}

// Match whole replies. A negation, a different quantity, or unrelated words
// must never pass just because the learner used one expected noun.
String _core(_Form form) {
  final plain = _numeric.hasMatch(form.text)
      ? _plain(_words(_numbers(form.text)))
      : form.plain;
  final words = plain
      .replaceFirst(_greeting, '')
      .replaceFirst(_subject, '')
      .replaceFirst(_intenseThanks, 'gracias');
  if (form.turn._thanking) return words.replaceFirst(_thanks, 'gracias');
  return words
      .replaceFirst(_courtesy, '')
      .replaceFirstMapped(_room, (m) => '${m[1]} ')
      .replaceFirst('quinientos gramos ', 'medio kilo ')
      .split(' ')
      .map((word) {
        final mapped = _spoken[word];
        if (mapped != null) return mapped;
        final digits = RegExp(r'^\d{1,3}$').hasMatch(word)
            ? int.tryParse(word)
            : null;
        final spoken = digits != null && digits >= 2
            ? spanishNumberWords(digits)
            : null;
        return spoken != null ? _plain(spoken) : word;
      })
      .join(' ')
      .replaceFirstMapped(_hour, (m) => m[1]!);
}

// The authored forms are shared by retries and replays. Compute only as
// far as needed, keeping an exact answer ahead of every approximation.
class _Form {
  _Form(this.text, this.turn);

  final String text;
  final Turn turn;
  late final words = _words(text);
  late final plain = _plain(words);
  late final core = _core(this);
  late final alternative = _paraphrase(core, turn);
}

Reply _match(String input, Turn turn) {
  final actual = _Form(input, turn);
  int? correction;
  int? alternative;
  for (final (index, model) in turn._models.indexed) {
    if (actual.words == model.words) return Reply._(input, index);
    if (actual.plain == model.plain) correction = index;
    if (actual.core == model.core || _transposed(actual.core, model.core)) {
      correction ??= index;
    } else if (actual.alternative == model.alternative) {
      alternative ??= index;
    }
  }
  final choice = correction ?? alternative;
  return Reply._(input, choice, choice == null ? null : turn.replies[choice]);
}

// One pair of swapped letters in a longer word, with every other word exact.
bool _transposed(String actual, String expected) {
  if (actual.length != expected.length) return false;
  final words = actual.split(' ');
  final targets = expected.split(' ');
  if (words.length != targets.length) return false;
  var swapped = false;
  for (var i = 0; i < words.length; i++) {
    final a = words[i], b = targets[i];
    if (a == b) continue;
    if (swapped || a.length < 5 || a.length != b.length) return false;
    var j = 0;
    while (a[j] == b[j]) {
      j++;
    }
    if (j + 1 >= a.length ||
        a[j] != b[j + 1] ||
        a[j + 1] != b[j] ||
        a.substring(j + 2) != b.substring(j + 2)) {
      return false;
    }
    swapped = true;
  }
  return swapped;
}
