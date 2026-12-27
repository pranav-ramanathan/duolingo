import 'dart:collection';
import 'dart:convert';

class Scene {
  Scene._(this.title, this.goal, this.turns);

  final String title;
  final String goal;
  final List<Turn> turns;

  // LearningState scopes these keys to the course. Reordering scenes is safe.
  String get id => title;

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

  late final _thanking = replies.every(
    (reply) => _words(reply).split(' ').contains('gracias'),
  );
  late final _models = [for (final reply in replies) _Form(reply, this)];
}

class Reply {
  const Reply._(this.text, this.accepted, [this.correction]);

  final String text;
  final bool accepted;
  final String? correction;
}

class Exchange {
  Exchange._(this.turn);
  final Turn turn;
  final _attempts = <Reply>[];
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
  r'\b(no)\s*[,.;:!?…—][^\p{L}\p{M}\p{N}]*(?=[\p{L}\p{N}])|'
  r'[^\p{L}\p{M}\p{N}]+',
  unicode: true,
);
const _letters = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u'};

// On-device recognition can produce digits, abbreviations or a clock time.
const _spoken = {
  '2': 'dos',
  '3': 'tres',
  '5': 'cinco',
  '7': 'siete',
  '9': 'nueve',
  '12': 'doce',
  'v': 'uve',
  'kg': 'kilo',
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
  r'^(hola |buenos dias |buenas tardes |buenas noches )+',
);
final _subject = RegExp(
  r'^yo (?=(quiero|quisiera|me llamo|me levanto|soy|vengo|vivo|voy|pago|'
  r'busco|empiezo|regreso|vuelvo|estoy|fui|me fui|lo quiero) )',
);
final _courtesy = RegExp(r',?( por favor| muchas gracias| gracias)+$');
final _thanks = RegExp(
  r'^(muchas )?gracias( por (tu ayuda|su ayuda|ayudarme))?$',
);
final _clock = RegExp(r'\b0?([579])[:.](00|30)\b');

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

// "Quisiera" can introduce a verb. At a counter "me pone" and "me
// trae" can only replace it when what follows is a thing being ordered.
final _request = RegExp(
  r'^(quiero |quisiera |me gustaria |'
  r'(me (pone|da|trae|puede (poner|dar|traer))|podria (ponerme|darme|traerme)) '
  r'(?=(un|una|unos|unas|medio|media|dos|tres) ))',
);

// Match whole replies. A negation, a different quantity, or unrelated words
// must never pass just because the learner used one expected noun.
String _core(_Form form) {
  final spoken = form.text.replaceAllMapped(
    _clock,
    (m) => '${_spoken[m[1]]}${m[2] == '30' ? ' y media' : ''}',
  );
  final plain = spoken == form.text ? form.plain : _plain(_words(spoken));
  final words = plain.replaceFirst(_greeting, '').replaceFirst(_subject, '');
  if (form.turn._thanking) return words.replaceFirst(_thanks, 'gracias');
  return words
      .replaceFirst(_courtesy, '')
      .split(' ')
      .map((word) => _spoken[word] ?? word)
      .join(' ');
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
  late final alternative = core.replaceFirst(_request, '@');
}

Reply _match(String input, Turn turn) {
  final actual = _Form(input, turn);
  String? correction;
  String? alternative;
  for (final model in turn._models) {
    if (actual.words == model.words) return Reply._(input, true);
    if (actual.plain == model.plain) correction = model.text;
    if (actual.core == model.core || _transposed(actual.core, model.core)) {
      correction ??= model.text;
    } else if (actual.alternative == model.alternative) {
      alternative ??= model.text;
    }
  }
  correction ??= alternative;
  return Reply._(input, correction != null, correction);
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
