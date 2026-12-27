enum TalkTopic {
  food('Café & Food', '¿Qué te apetece tomar?', [
    'Un café con leche.',
    'Prefiero algo frío.',
  ]),
  travel('Travel & Directions', '¿Adónde quieres viajar?', [
    'Quiero ir a Perú.',
    'Me gustaría conocer Madrid.',
  ]),
  work('Work & Daily Routine', '¿Cómo empieza tu día?', [
    'Trabajo desde casa.',
    'Me levanto temprano.',
  ]),
  hobbies('Hobbies & Weekend', '¿Qué haces en tu tiempo libre?', [
    'Me gusta bailar.',
    'Juego al fútbol.',
  ]),
  free('Free Topic', '¿De qué quieres hablar hoy?', [
    'De mis amigos.',
    'Quiero hablar de música.',
  ]);

  const TalkTopic(this.label, this.opening, this.hints);
  final String label;
  final String opening;
  final List<String> hints;
}

enum LearnerLevel { beginner, intermediate }

class TutorReply {
  const TutorReply(this.text, {this.note, this.hints = const []});
  final String text;
  final String? note;
  final List<String> hints;
}

typedef TalkTurn = ({String learner, TutorReply tutor});

/// History contains completed exchanges in chronological order. The topic
/// supplies the opening prompt. An on-device model can implement this off the UI isolate.
abstract interface class OpenEndedTutorBackend {
  Future<TutorReply> respond({
    required List<TalkTurn> history,
    required TalkTopic topic,
    required LearnerLevel level,
    required String message,
  });
}

String _fold(String input) {
  var text = input.toLowerCase();
  for (final entry in const {
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
  }.entries) {
    text = text.replaceAll(entry.key, entry.value);
  }
  return text.replaceAll(RegExp('[^a-zñ0-9]+'), ' ').trim();
}

TalkTopic? _subject(String words) {
  for (final entry in const {
    TalkTopic.food:
        'cafe|te con leche|un te|pan|comer|comi|cena|desayuno|restaurante|agua|tacos|pizza|comida|tomar|leche|hambre|queso|helado|chocolate',
    TalkTopic.travel:
        'tren|metro|autobus|bus|estacion|hotel|aeropuerto|viajar|viaje|viajo|viajare|viajamos|visitar|playa|vuelo|billete|turismo|quiero ir a|centro historico|viajes|avion|en coche',
    TalkTopic.work:
        'trabajo|trabajar|trabaje|oficina|estudio|escuela|clases|rutina|me levanto|me despierto|jefe|reunion',
    TalkTopic.hobbies:
        'musica|futbol|bailar|jugar|juego|cine|leer|libros|series|peliculas|deporte|correr|guitarra|fin de semana|sabado|domingo',
  }.entries) {
    if (RegExp('\\b(${entry.value})\\b').hasMatch(words)) return entry.key;
  }
  return null;
}

class OfflineSpanishTutorBackend implements OpenEndedTutorBackend {
  const OfflineSpanishTutorBackend();

  @override
  Future<TutorReply> respond({
    required List<TalkTurn> history,
    required TalkTopic topic,
    required LearnerLevel level,
    required String message,
  }) async {
    final raw = message.trim();
    final words = _fold(raw);
    bool has(String pattern) => RegExp('\\b($pattern)\\b').hasMatch(words);
    final question =
        raw.contains(RegExp('[¿?]')) ||
        RegExp(
          r'^(donde esta|cuanto cuesta|como estas$|que te gusta|como llego|adonde vas|que hora es)\b',
        ).hasMatch(words);
    final note = _coach(raw, question);
    TutorReply say(String text, String a, String b) =>
        TutorReply(text, note: note, hints: [a, b]);
    final current = _subject(words);
    final subject =
        current ??
        history.reversed
            .map((t) => _subject(_fold(t.learner)))
            .nonNulls
            .firstOrNull ??
        topic;
    if (words.isEmpty) {
      return say(
        '¿Puedes decirlo con otras palabras?',
        'Quiero practicar español.',
        'Tengo una pregunta.',
      );
    }
    if (has('adios|hasta luego|hasta pronto')) {
      return say(
        '¡Hasta pronto! Gracias por la charla.',
        '¡Nos vemos!',
        'Una pregunta más.',
      );
    }
    if (question || words == 'y tu' || words == 'y vos') {
      if (has('como estas|que tal|como te va')) {
        return say(
          '¡Muy bien, gracias! ¿Y tú, cómo estás?',
          'Estoy bien.',
          'Tengo un poco de sueño.',
        );
      }
      if (has('como te llamas')) {
        return say(
          'Soy tu compañero de práctica. ¿Cómo te llamas?',
          'Me llamo Ana.',
          'Puedes llamarme Leo.',
        );
      }
      if (has('de donde eres|de donde sos|donde vives')) {
        return say(
          'Soy un compañero virtual. ¿Dónde vives tú?',
          'Vivo en una ciudad.',
          'Vivo en el campo.',
        );
      }
      if (has('cuanto tiempo|cuanto dura|cuanto tarda')) {
        return say(
          'La duración puede variar. ¿Cuánto tiempo tienes?',
          'Tengo una hora.',
          'No tengo prisa.',
        );
      }
      if (has(
        'donde esta|donde queda|como llego|como puedo llegar|como se llega',
      )) {
        return say(
          'No conozco la ruta exacta. ¿Desde dónde sales?',
          'Salgo del hotel.',
          'Estoy en el centro.',
        );
      }
      if (has('precio|cuesta|cuestan|cuanto vale|cuanto es')) {
        return say(
          'No sé el precio exacto. ¿Cuánto quieres gastar?',
          'Unos diez euros.',
          'No tengo un límite.',
        );
      }
      if (has('y tu|y vos|te gusta|prefieres|que haces|que haces vos')) {
        return switch (subject) {
          TalkTopic.food => say(
            'A mí me gusta el chocolate. ¿Qué postre prefieres?',
            'Prefiero el helado.',
            'No suelo comer postre.',
          ),
          TalkTopic.travel => say(
            'Me gustaría conocer Lima. ¿Qué ciudad te interesa?',
            'Me interesa Bogotá.',
            'Prefiero el campo.',
          ),
          TalkTopic.work => say(
            'Yo practico español contigo. ¿Qué parte de tu día disfrutas más?',
            'La mañana.',
            'La hora de comer.',
          ),
          _ => say(
            'A mí me gusta leer. ¿Qué te gusta hacer?',
            'Me gusta cocinar.',
            'Prefiero salir a caminar.',
          ),
        };
      }
      return say(
        'No estoy seguro. ¿Me das un poco más de contexto?',
        'Es para un viaje.',
        'Te lo explico de otra forma.',
      );
    }
    if (has('con tarjeta|en efectivo') && subject == TalkTopic.food) {
      return say(
        'Gracias. ¡Que disfrutes de tu pedido!',
        'Hasta luego.',
        'Quiero hablar de mi trabajo.',
      );
    }
    if (has('nada mas|solo eso|la cuenta|no gracias')) {
      return say(
        'De acuerdo. ¿Quieres seguir hablando de otro tema?',
        'Hablemos de música.',
        'Hasta luego.',
      );
    }
    if (has('no|nunca|tampoco|ni|jamas|sin') && !has('sin embargo')) {
      if (has('sin leche|sin azucar|sin hielo')) {
        return say(
          'De acuerdo. ¿Te apetece algo más?',
          'Nada más, gracias.',
          'También quiero pan.',
        );
      }
      if (has('no entiendo|no se|no comprendo')) {
        return say(
          'Vamos paso a paso. ¿Quieres cambiar de tema?',
          'Sí, hablemos de comida.',
          'Prefiero seguir.',
        );
      }
      return say(
        'Entiendo. ¿Qué preferirías?',
        'Prefiero otra cosa.',
        'Me gustaría descansar.',
      );
    }
    if (has('para llevar|para tomar aqui') && subject == TalkTopic.food) {
      return say(
        'Perfecto. ¿Cómo prefieres pagar?',
        'Con tarjeta.',
        'En efectivo.',
      );
    }
    if (has('triste|cansado|cansada|mal|preocupado|preocupada')) {
      return say(
        'Lo siento. ¿Quieres contarme qué pasó?',
        'Tuve un día difícil.',
        'Prefiero hablar de otra cosa.',
      );
    }
    final place = _destination(raw);
    if (place != null) {
      if (has('fui|ayer') || raw.toLowerCase().startsWith('viajé')) {
        return say(
          '¿Qué te gustó más de $place?',
          'Me encantó la comida.',
          'Disfruté mucho del paisaje.',
        );
      }
      return say(
        '¿Qué te gustaría hacer en $place?',
        'Quiero explorar el centro.',
        'Me gustaría probar la comida local.',
      );
    }
    if (raw.toLowerCase().startsWith('viajé ') ||
        has(
          'ayer|anoche|fui|hice|comi|viajamos ayer|trabaje|el fin de semana pasado|jugue|vi|estuve',
        )) {
      return say(
        '¿Cómo te fue? ¿Qué recuerdas de ese día?',
        'Lo pasé muy bien.',
        'Fue un día tranquilo.',
      );
    }
    if (has(
          'mañana voy|voy a|proxim[oa]|viajare|hare|ire|mañana por|el mes que viene',
        ) ||
        words.startsWith('mañana ')) {
      return say(
        '¿Ya tienes todo preparado para ese plan?',
        'Sí, ya está todo listo.',
        'Todavía me falta organizar algunas cosas.',
      );
    }
    final interest = RegExp(
      r'^(?:me (?:gusta|encanta)|quiero hablar de|hablemos de) ([a-záéíóúüñ ]{2,40})[.!]?$',
      caseSensitive: false,
    ).firstMatch(raw)?.group(1);
    if (interest != null && !has('que|cuando|porque|pero')) {
      return say(
        '¿Qué es lo que más te interesa de «$interest»?',
        'Me ayuda a relajarme.',
        'Me gusta aprender cosas nuevas.',
      );
    }
    if (has('hola|buenos dias|buenas tardes|buenas noches') &&
        words.split(' ').length <= 3) {
      return say(
        '¡Hola! ${subject.opening}',
        subject.hints.first,
        subject.hints.last,
      );
    }
    if (words == 'gracias' || words == 'muchas gracias') {
      return say('¡De nada! ¿Seguimos hablando?', 'Sí, claro.', 'Hasta luego.');
    }
    if (subject == TalkTopic.food &&
        (has('quiero|quisiera|me pone|dame|me da|para mi') ||
            words.startsWith('un ') ||
            words.startsWith('una '))) {
      return say(
        '¿Para llevar o para tomar aquí?',
        'Para llevar, gracias.',
        'Para tomar aquí.',
      );
    }
    if (has('me llamo|mi nombre es')) {
      return say(
        '¡Mucho gusto! ¿De dónde eres?',
        'Soy de México.',
        'Soy de España.',
      );
    }
    if (has('tengo hambre|tengo sed')) {
      return say(
        '¿Qué te apetece ahora?',
        'Un vaso de agua.',
        'Algo de fruta.',
      );
    }
    final last = history.lastOrNull;
    final destination = last == null ? null : _destination(last.learner);
    if (destination != null &&
        !RegExp(
          r'^(ayer |fui |viajé )',
          caseSensitive: false,
        ).hasMatch(last!.learner) &&
        (has('explorar|visitar|probar|ver|conocer|pasear') ||
            current == null)) {
      return say(
        '¿Cuánto tiempo piensas pasar en $destination?',
        'Solo un día.',
        'Una semana.',
      );
    }
    if (subject == TalkTopic.travel &&
        has('en tren|en autobus|en metro|en avion|en coche')) {
      return say(
        '¿Con quién vas a viajar?',
        'Con mi familia.',
        'Voy por mi cuenta.',
      );
    }
    if (subject == TalkTopic.travel && has('con mi|con mis|por mi cuenta')) {
      return say(
        '¿Qué lugar te gustaría visitar primero?',
        'El centro histórico.',
        'La playa.',
      );
    }
    if (subject == TalkTopic.work && has('a las|a la una|temprano|tarde')) {
      return say(
        '¿Qué haces después?',
        'Preparo el desayuno.',
        'Empiezo a trabajar.',
      );
    }
    if (has('bien|feliz|contento|contenta') && !has('no')) {
      return say(
        '¡Me alegro! ¿Qué ha sido lo mejor de tu día?',
        'He visto a mis amigos.',
        'He descansado un poco.',
      );
    }
    final options = switch (subject) {
      TalkTopic.food => [
        say(
          '¿Qué comida te gusta preparar en casa?',
          'Me gusta hacer pan.',
          'Prefiero comer fuera.',
        ),
        say(
          '¿Qué pedirías en un restaurante?',
          'Pediría una ensalada.',
          'Me gustaría probar algo nuevo.',
        ),
        say('¿Qué sueles desayunar?', 'Pan con queso.', 'Solo tomo café.'),
      ],
      TalkTopic.travel => [
        say(
          '¿Cómo prefieres desplazarte?',
          'Prefiero ir en tren.',
          'Me gusta caminar.',
        ),
        say(
          '¿Qué te gustaría visitar primero?',
          'El centro histórico.',
          'Un museo.',
        ),
        say(
          '¿Con quién te gustaría viajar?',
          'Con mis amigos.',
          'Con mi familia.',
        ),
      ],
      TalkTopic.work => [
        say(
          '¿A qué hora empiezas normalmente?',
          'A las ocho.',
          'Depende del día.',
        ),
        say(
          '¿Qué haces después de terminar?',
          'Vuelvo a casa.',
          'Salgo a pasear.',
        ),
        say(
          '¿Cómo es un día típico para ti?',
          'Tengo muchas reuniones.',
          'Estudio por la tarde.',
        ),
      ],
      TalkTopic.hobbies => [
        say(
          '¿Qué sueles hacer los fines de semana?',
          'Salgo con amigos.',
          'Me quedo en casa.',
        ),
        say(
          '¿Qué actividad te gustaría probar?',
          'Quiero aprender a nadar.',
          'Me interesa el baile.',
        ),
        say(
          '¿Cómo pasas el tiempo con tus amigos?',
          'Vamos al cine.',
          'Jugamos al fútbol.',
        ),
      ],
      TalkTopic.free => [
        say(
          'Cuéntame un poco más. ¿Por qué elegiste ese tema?',
          'Me parece interesante.',
          'Es parte de mi vida.',
        ),
        say(
          '¿Puedes darme un ejemplo?',
          'Por ejemplo, mi rutina.',
          'Pienso en mi familia.',
        ),
        say('¿De qué más te gustaría hablar?', 'De viajes.', 'De mi trabajo.'),
      ],
    };
    final recent = history.reversed.take(2).map((t) => t.tutor.text);
    final start = level == LearnerLevel.beginner ? 0 : 2;
    for (var i = 0; i < options.length; i++) {
      final candidate = options[(start + i) % options.length];
      if (!recent.contains(candidate.text)) return candidate;
    }
    return options.first;
  }
}

String? _destination(String raw) {
  final place = RegExp(
    r'^(?:ayer |mañana )?(?:quiero ir a|quiero viajar a|viajé a|voy a visitar|me gustaría visitar|fui a|viajaré a) ([a-záéíóúüñ ]{2,32})[.!]?$',
    caseSensitive: false,
  ).firstMatch(raw)?.group(1);
  // Only echo likely place names. “Fui a correr” is an activity.
  if (place == null ||
      !RegExp(
        r'^[A-ZÁÉÍÓÚÑ][a-záéíóúüñ]+(?: (?:de |del |de la )?[A-ZÁÉÍÓÚÑ][a-záéíóúüñ]+)*$',
      ).hasMatch(place)) {
    return null;
  }
  return place;
}

String? _coach(String raw, bool question) {
  final lower = raw.toLowerCase();
  for (final entry in const {
    'cafe': 'café',
    'tambien': 'también',
    'musica': 'música',
    'futbol': 'fútbol',
    'estacion': 'estación',
    'autobus': 'autobús',
    'dias': 'días',
    'espanol': 'español',
    'sabado': 'sábado',
    'estoy aqui': 'estoy aquí',
    'el casa': 'la casa',
    'la libro': 'el libro',
    'la café': 'el café',
    'una café': 'un café',
    'un casa': 'una casa',
    'una libro': 'un libro',
    'un mesa': 'una mesa',
    'una problema': 'un problema',
    'el comida': 'la comida',
    'los libro': 'los libros',
    'las casa': 'las casas',
    'los tren': 'los trenes',
    'las mesa': 'las mesas',
    'los casas': 'las casas',
    'las libros': 'los libros',
    'la agua': 'el agua',
    'soy cansado': 'estoy cansado',
    'soy cansada': 'estoy cansada',
    'soy en casa': 'estoy en casa',
    'estoy estudiante': 'soy estudiante',
  }.entries) {
    // Several singular nouns are also finite verbs after an object pronoun
    // (e.g. “los libro del peligro”). Require noun context for those pairs.
    if (const {'los libro', 'las casa'}.contains(entry.key) &&
        !RegExp(
          r'\b(leo|quiero|compro|veo|tengo|busco|visito) (los libro|las casa)\b',
        ).hasMatch(lower)) {
      continue;
    }
    if (RegExp('(^|[ ¿¡,])${entry.key}([ .,!?]|\$)').hasMatch(lower)) {
      return 'Try “${entry.value}” here instead of “${entry.key}”.';
    }
  }
  if (question) {
    if (RegExp(r'^¿?cómo estas[?]?$').hasMatch(lower)) {
      return 'Use “estás” for the verb in “¿Cómo estás?”.';
    }
    final start = RegExp(
      r'^¿?(donde|como|cuanto|que) (est[aá] |est[aá]s\b|cuesta|te gusta|llego)',
    ).firstMatch(lower);
    if (start != null) {
      final accented = const {
        'donde': 'dónde',
        'como': 'cómo',
        'cuanto': 'cuánto',
        'que': 'qué',
      }[start[1]];
      return 'Use “$accented” to ask this question. Spanish questions use ¿…?';
    }
    if (!raw.contains('¿') || !raw.contains('?')) {
      return 'Frame the question with both marks, ¿…?';
    }
  }
  if (raw.endsWith('!') && !raw.contains('¡')) {
    return 'Spanish exclamations open with ¡ and close with !';
  }
  return null;
}
