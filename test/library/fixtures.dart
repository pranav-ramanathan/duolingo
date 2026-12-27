import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/library/library_screen.dart';
import 'package:senda/ui/kit.dart';

const course = Course(
  code: 'es',
  name: 'Spanish',
  locale: 'es-ES',
  units: [
    CourseUnit(
      id: 'es/0',
      title: 'Basics',
      guide: 'Greetings',
      lessons: [
        Lesson(
          id: 'es/0/0',
          title: 'Hello',
          items: [
            Phrase(
              id: 'es/0/0/0',
              target: 'Hola',
              english: 'Hello',
              tip: 'A greeting',
            ),
          ],
        ),
        Lesson(
          id: 'es/0/1',
          title: 'Goodbye',
          items: [
            Phrase(
              id: 'es/0/1/0',
              target: 'Adiós',
              english: 'Goodbye',
              tip: 'A farewell',
            ),
          ],
        ),
      ],
    ),
  ],
);

const story = {
  'id': 'story-01',
  'type': 'story',
  'level': 'A1',
  'title': 'El bolso azul',
  'subtitle': 'A missing bag',
  'lines': [
    {
      'speaker': 'Mateo',
      'text': '¿Qué buscas, Lía?',
      'translation': 'What are you looking for, Lía?',
    },
    {
      'speaker': 'Lía',
      'text': 'Mi bolso azul.',
      'translation': 'My blue bag.',
      'question': {
        'prompt': 'What color is the bag?',
        'choices': ['Red', 'Blue', 'Yellow'],
        'answer': 1,
        'explanation': 'Azul means blue.',
      },
    },
    {
      'speaker': 'Mateo',
      'text': '¡Está debajo de la silla!',
      'translation': 'It’s under the chair!',
      'question': {
        'prompt': 'Where is the bag?',
        'choices': ['On the table', 'By the door', 'Under the chair'],
        'answer': 2,
        'explanation': 'Debajo de means under.',
      },
    },
  ],
};

const radio = {
  'id': 'radio-01',
  'type': 'radio',
  'level': 'A2',
  'title': 'El tiempo',
  'subtitle': 'The weekend forecast',
  'lines': [
    {
      'speaker': 'Mar',
      'text': 'Hoy hace sol.',
      'translation': 'It’s sunny today.',
    },
    {
      'speaker': 'Pablo',
      'text': 'Mañana va a llover.',
      'translation': 'It’s going to rain tomorrow.',
      'question': {
        'prompt': 'What will happen tomorrow?',
        'choices': ['Rain', 'Snow', 'Sunshine'],
        'answer': 0,
        'explanation': 'Llover means to rain.',
      },
    },
    {
      'speaker': 'Mar',
      'text': 'Hasta el lunes.',
      'translation': 'See you Monday.',
    },
  ],
};

const shortStory = {
  'id': 'story-02',
  'type': 'story',
  'level': 'B1',
  'title': 'Un viaje en tren',
  'subtitle': 'The last train to Barcelona',
  'lines': [
    {
      'speaker': 'Narradora',
      'text': 'Llegamos justo a tiempo.',
      'translation': 'We made it just in time.',
    },
  ],
};

class LibraryBundle extends CachingAssetBundle {
  LibraryBundle([this.source]);
  String? source;
  final otherAssets = <String, String>{};
  int loads = 0;

  @override
  Future<ByteData> load(String key) => rootBundle.load(key);

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    if (otherAssets[key] case final String asset) return asset;
    if (key != 'assets/library/es.json') {
      return super.loadString(key, cache: cache);
    }
    loads++;
    return source ??
        jsonEncode({
          'episodes': [story, radio, shortStory],
        });
  }
}

/// The platform may return a late result even after stop or a new utterance.
class AudioHost {
  AudioHost(WidgetTester tester, {this.immediate}) {
    const channel = MethodChannel('dev.pranavr.senda/speech');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'stop') {
        stops++;
        return null;
      }
      expect(call.method, 'speak');
      requests.add(call.arguments as Map);
      if (immediate != null) return immediate;
      final pending = Completer<bool>();
      playback.add(pending);
      return pending.future;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  final bool? immediate;
  final requests = <Map>[];
  final playback = <Completer<bool>>[];
  int stops = 0;

  Future<void> complete(
    WidgetTester tester,
    int index, [
    bool success = true,
  ]) async {
    playback[index].complete(success);
    await tester.pumpAndSettle();
  }
}

Future<LearningState> openLibrary(
  WidgetTester tester, {
  String type = 'story',
  bool sound = true,
  double scale = 1,
  Brightness brightness = Brightness.light,
  bool highContrast = false,
  LibraryBundle? bundle,
}) async {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = const Size(1080, 2340);
  addTearDown(tester.view.reset);
  final state = LearningState.inMemory(courses: [course]);
  addTearDown(state.dispose);
  await state.configure(sound: sound);
  final assets = bundle ?? LibraryBundle();
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: sendaTheme(brightness),
      builder: (context, child) => DefaultAssetBundle(
        bundle: assets,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: const EdgeInsets.only(top: 24, bottom: 24),
            disableAnimations: true,
            highContrast: highContrast,
            textScaler: TextScaler.linear(scale),
          ),
          child: child!,
        ),
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => LibraryScreen(state: state, type: type),
                ),
              ),
              child: const Text('Open library'),
            ),
          ),
        ),
      ),
    ),
  );
  await tapText(tester, 'Open library');
  return state;
}

Future<void> tapText(WidgetTester tester, String text) async {
  final target = find.text(text);
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      target,
      240,
      scrollable: find.byType(Scrollable).first,
    );
  }
  if (target.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> tapIcon(WidgetTester tester, String tooltip) async {
  final target = find.byTooltip(tooltip);
  if (target.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }
  await tester.tap(target);
  await tester.pumpAndSettle();
}
