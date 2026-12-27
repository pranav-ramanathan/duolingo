import 'dart:convert';

/// The asset keeps stable episode IDs even when the catalogue is reordered.
class Episode {
  Episode._(Map<String, dynamic> data)
    : id = _text(data['id']),
      type = _text(data['type']),
      title = _text(data['title']),
      subtitle = _text(data['subtitle']),
      level = _text(data['level']),
      lines = _rows(data['lines']).map(EpisodeLine._).toList(growable: false) {
    if ((type != 'story' && type != 'radio') || !levels.containsKey(level)) {
      throw FormatException('Unknown episode type or level in $id.');
    }
  }

  static const levels = {
    'A1': 'Beginner',
    'A2': 'Elementary',
    'B1': 'Intermediate',
  };
  static const xp = 10;

  final String id;
  final String type;
  final String title;
  final String subtitle;
  final String level;
  final List<EpisodeLine> lines;

  String get progressId => 'library/$id';
  bool get isRadio => type == 'radio';
  late final int questionCount = lines.where((l) => l.question != null).length;
  late final List<String> speakers = lines
      .map((l) => l.speaker)
      .toSet()
      .toList();

  static List<Episode> parse(String source) {
    final data = jsonDecode(source);
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Expected a library.');
    }
    final episodes = _rows(
      data['episodes'],
    ).map(Episode._).toList(growable: false);
    if (episodes.map((e) => e.id).toSet().length != episodes.length) {
      throw const FormatException('Duplicate episode ID.');
    }
    return episodes;
  }
}

class EpisodeLine {
  EpisodeLine._(Map<String, dynamic> data)
    : speaker = _text(data['speaker']),
      text = _text(data['text']),
      translation = _text(data['translation']),
      question = switch (data['question']) {
        null => null,
        Map<String, dynamic> question => EpisodeQuestion._(question),
        _ => throw const FormatException('Invalid question.'),
      };

  final String speaker;
  final String text;
  final String translation;
  final EpisodeQuestion? question;
}

class EpisodeQuestion {
  EpisodeQuestion._(Map<String, dynamic> data)
    : prompt = _text(data['prompt']),
      explanation = _text(data['explanation']) {
    final options = data['choices'];
    final index = data['answer'];
    if (options is! List ||
        options.length != 3 ||
        index is! int ||
        index < 0 ||
        index >= options.length) {
      throw const FormatException(
        'Expected three choices and an answer index.',
      );
    }
    choices = options.map(_text).toList(growable: false);
    answer = index;
  }

  final String prompt;
  final String explanation;
  late final List<String> choices;
  late final int answer;
}

String _text(Object? value) {
  if (value is String && value.trim().isNotEmpty) return value.trim();
  throw const FormatException('Expected nonempty text.');
}

Iterable<Map<String, dynamic>> _rows(Object? value) sync* {
  if (value is! List || value.isEmpty) {
    throw const FormatException('Expected a nonempty list.');
  }
  for (final row in value) {
    if (row is! Map<String, dynamic>) {
      throw const FormatException('Expected an object.');
    }
    yield row;
  }
}
