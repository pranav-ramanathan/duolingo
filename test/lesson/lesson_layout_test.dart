import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/lesson/answer.dart' show wordsOf;
import 'package:senda/lesson/lesson_screen.dart';
import 'package:senda/ui/kit.dart';

const _bars = FakeViewPadding(top: 72, bottom: 144);
const _keyboard = 330.0;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final course = Course.fromJson(
    jsonDecode(File('assets/course/es.json').readAsStringSync()),
  );
  final phrases = course.lessons.expand((lesson) => lesson.items);

  setUpAll(() async {
    await (FontLoader(
      'Nunito',
    )..addFont(rootBundle.load('assets/fonts/Nunito-Variable.ttf'))).load();
  });

  Future<void> open(
    WidgetTester tester,
    Phrase phrase, {
    LessonMode mode = LessonMode.review,
    double scale = 1,
    Brightness brightness = Brightness.light,
    bool highContrast = false,
  }) async {
    final state = LearningState.inMemory(courses: [course]);
    await state.configure(sound: false);
    addTearDown(state.dispose);
    tester.view
      ..devicePixelRatio = 3
      ..physicalSize = const Size(1080, 2340)
      ..viewPadding = _bars
      ..padding = _bars;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: sendaTheme(brightness, highContrast: highContrast),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            highContrast: highContrast,
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: LessonScreen(
          key: UniqueKey(),
          state: state,
          mode: mode,
          items: [phrase],
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    expect(finder.hitTestable(), findsOneWidget);
  }

  void expectWholeWords(WidgetTester tester, String text) {
    final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
    expect(paragraph.didExceedMaxLines, isFalse, reason: text);
    for (final word in RegExp(r'\S+').allMatches(text)) {
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: word.start, extentOffset: word.end),
      );
      expect(
        boxes.map((box) => box.top).toSet(),
        hasLength(1),
        reason: 'Split or missing "${word[0]}" in "$text"',
      );
    }
  }

  void expectTarget(WidgetTester tester, Finder finder, {double bottom = 732}) {
    final rect = tester.getRect(finder);
    expect(rect.width, greaterThanOrEqualTo(48), reason: '$finder');
    expect(rect.height, greaterThanOrEqualTo(48), reason: '$finder');
    expect(rect.left, greaterThanOrEqualTo(0), reason: '$finder');
    expect(rect.right, lessThanOrEqualTo(360), reason: '$finder');
    expect(rect.top, greaterThanOrEqualTo(24), reason: '$finder');
    expect(rect.bottom, lessThanOrEqualTo(bottom), reason: '$finder');
    expect(finder.hitTestable(), findsOneWidget);
  }

  // Match the lesson text budgets in verification/content/validate.py.
  for (final scale in [1.0, 1.5, 2.0]) {
    testWidgets('long Spanish course text wraps at ${scale}x', (tester) async {
      bool long(String text) => text.runes.length > 48;
      for (final phrase in phrases) {
        final alternatives = phrase.alternatives.where(long);
        if (long(phrase.english) || alternatives.isNotEmpty) {
          await open(tester, phrase, scale: scale);
          expectWholeWords(tester, phrase.english);
          final hint = find.text(phrase.english);
          await reveal(tester, hint);
          if (alternatives.isNotEmpty) {
            await tester.tap(hint);
            await tester.pumpAndSettle();
            for (final answer in alternatives) {
              expectWholeWords(tester, answer);
              await reveal(tester, find.text(answer));
            }
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
          }
        }
        if (long(phrase.target) ||
            long(phrase.english) ||
            phrase.target.contains('disponibilidad')) {
          await open(tester, phrase, mode: LessonMode.normal, scale: scale);
          expectWholeWords(tester, phrase.target);
          expectWholeWords(tester, phrase.english);
          final choice = find.widgetWithText(AnswerOption, phrase.english);
          await reveal(tester, choice);
          expectTarget(tester, choice);
        }
      }
    });
  }

  testWidgets('choices stay near the prompt and hints underline words only', (
    tester,
  ) async {
    final phrase = course.lessons.first.items.first;
    await open(tester, phrase, mode: LessonMode.normal);
    final prompt = find.text('Un café, por favor.');
    final choices = find.byType(AnswerOption);
    expect(choices.first.hitTestable(), findsOneWidget);
    expect(
      tester.getTopLeft(choices.first).dy - tester.getBottomLeft(prompt).dy,
      lessThanOrEqualTo(105),
    );

    final underlined = <String>[];
    final plain = <String>[];
    final span = tester.widget<Text>(prompt).textSpan!;
    expect(span.toPlainText(), phrase.target);
    span.visitChildren((part) {
      if (part case TextSpan(:final text?, :final style)) {
        (style?.decoration == TextDecoration.underline ? underlined : plain)
            .add(text);
      }
      return true;
    });
    expect(underlined, ['Un', 'café', 'por', 'favor']);
    expect(plain.join(), ' ,  .');
  });

  for (final brightness in Brightness.values) {
    for (final highContrast in [false, true]) {
      testWidgets(
        'new words peek at 360 dp in $brightness, high contrast $highContrast',
        (tester) async {
          final phrase = course.lessons.first.items.first;
          await open(
            tester,
            phrase,
            mode: LessonMode.normal,
            brightness: brightness,
            highContrast: highContrast,
            scale: highContrast ? 2 : 1,
          );
          final badge = find.text('NEW WORD');
          final heading = find.text('Choose the translation');
          expect(
            tester.getBottomLeft(badge).dy,
            lessThanOrEqualTo(tester.getTopLeft(heading).dy),
          );

          final prompt = find.text(phrase.target);
          final highlights = <String>[];
          final ink = tester.widget<Text>(badge).style!.color!;
          final paper = sendaTheme(brightness).colorScheme.surface;
          final luminances = [ink.computeLuminance(), paper.computeLuminance()]
            ..sort();
          expect(
            (luminances.last + .05) / (luminances.first + .05),
            greaterThanOrEqualTo(highContrast ? 7 : 4.5),
          );
          tester.widget<Text>(prompt).textSpan!.visitChildren((part) {
            if (part case TextSpan(:final text?, :final style?)) {
              if (style.decorationStyle == TextDecorationStyle.dotted) {
                highlights.add(text);
                expect(style.color, ink);
                expect(style.decorationColor, ink);
              }
            }
            return true;
          });
          expect(highlights, ['café', 'por', 'favor']);

          await reveal(tester, prompt);
          final paragraph = tester.renderObject<RenderParagraph>(prompt);
          Future<Rect> tapWord(String word) async {
            final start = phrase.target.indexOf(word);
            final box = paragraph
                .getBoxesForSelection(
                  TextSelection(
                    baseOffset: start,
                    extentOffset: start + word.length,
                  ),
                )
                .single
                .toRect();
            final rect = box.shift(paragraph.localToGlobal(Offset.zero));
            await tester.tapAt(rect.center);
            await tester.pumpAndSettle();
            return rect;
          }

          final anchor = await tapWord('café');
          final gloss = find.text('coffee');
          expect(gloss, findsOneWidget);
          expect(tester.getTopLeft(gloss).dy, greaterThan(anchor.bottom));
          expect(tester.getTopLeft(gloss).dy - anchor.bottom, lessThan(48));
          await tester.tapAt(const Offset(24, 36));
          await tester.pumpAndSettle();
          expect(gloss, findsNothing);

          await tapWord('favor');
          expect(find.text('please'), findsOneWidget);
          expect(find.text('Phrase hint'), findsNothing);
        },
      );
    }
  }

  testWidgets('a later exercise highlights toast and leaves please familiar', (
    tester,
  ) async {
    final phrase = course.lessons[1].items.first;
    await open(tester, phrase, mode: LessonMode.normal);
    final dotted = <String>[];
    tester.widget<Text>(find.text(phrase.target)).textSpan!.visitChildren((
      span,
    ) {
      if (span case TextSpan(
        :final text?,
        :final style?,
      ) when style.decorationStyle == TextDecorationStyle.dotted) {
        dotted.add(text);
      }
      return true;
    });
    expect(dotted, ['tostada']);
  });

  testWidgets(
    'the progress rail, word bank and input switch fit above navigation',
    (tester) async {
      await open(tester, course.lessons.first.items[1]);
      final progress = find.byType(LessonProgress);
      final exit = find.widgetWithIcon(IconButton, Icons.close_rounded);
      expectTarget(tester, exit);
      expect(tester.getRect(exit), const Rect.fromLTWH(6, 35.5, 48, 48));
      expect(tester.getRect(progress), const Rect.fromLTWH(60, 52, 216, 15));
      expect(tester.getSemantics(progress).value, '0%');

      final keyboard = find.byTooltip('Use keyboard');
      final check = find.widgetWithText(ActionButton, 'CHECK');
      expectTarget(tester, keyboard);
      final action = tester.getRect(check);
      expect(tester.getRect(keyboard).width, 74);
      expect(tester.getTopRight(keyboard).dx + 16, action.left);
      expect(action.right, 344);
      expect(action.bottom, 732 - 16);
      final tiles = find.byType(WordTile);
      await reveal(tester, tiles.last);
      final rows = <double>{};
      for (var i = 0; i < tiles.evaluate().length; i++) {
        final tile = tiles.at(i);
        expectTarget(tester, tile);
        final rect = tester.getRect(tile);
        expect(rect.height, 49);
        expect(rect.left, greaterThanOrEqualTo(16));
        expect(rect.right, lessThanOrEqualTo(344));
        rows.add(rect.top);
      }
      expect(rows.length, greaterThanOrEqualTo(2));
      expect(rows.elementAt(1) - rows.first, 57);
      expect(action.top - (rows.last + 49), 40);

      for (final word in ['Buenos', 'días']) {
        await tester.tap(find.text(word));
        await tester.pumpAndSettle();
      }
      await tester.tap(check);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(progress).value, '100%');
      expectTarget(tester, find.widgetWithText(ActionButton, 'CONTINUE'));
    },
  );

  testWidgets('a ten-word answer wraps and stays editable at 200% text', (
    tester,
  ) async {
    final phrase = phrases.firstWhere((p) => wordsOf(p.target).length >= 10);
    final words = wordsOf(phrase.target);
    await open(tester, phrase, scale: 2);

    Finder tile(String word) => find.widgetWithText(WordTile, word).first;
    Future<void> tapWord(String word) async {
      final target = tile(word);
      await reveal(tester, target);
      expectTarget(tester, target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    for (final word in words) {
      await tapWord(word);
    }
    final response = words.map((w) => tester.getRect(tile(w))).toList();
    expect(response.map((rect) => rect.top).toSet().length, greaterThan(2));
    for (var i = 1; i < response.length; i++) {
      final previous = response[i - 1];
      final current = response[i];
      expect(
        current.top >= previous.bottom + 8 ||
            (current.top == previous.top && current.left >= previous.right + 8),
        isTrue,
        reason: '${words[i]} overlaps ${words[i - 1]} in ${phrase.id}',
      );
    }
    await tapWord(words.last);
    await tapWord(words.last);
    final check = find.widgetWithText(ActionButton, 'CHECK');
    expectTarget(tester, check);
    await tester.tap(check);
    await tester.pumpAndSettle();
    expect(find.text('Excellent!'), findsOneWidget);
    expectTarget(tester, find.widgetWithText(ActionButton, 'CONTINUE'));
  });

  testWidgets(
    'long speech keeps whole words, playback and recording reachable',
    (tester) async {
      final phrase = phrases.firstWhere((p) => p.target.length >= 50);
      const speech = MethodChannel('dev.pranavr.senda/speech');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(speech, (call) async {
        if (call.method == 'listen') return phrase.target;
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(speech, null));
      await open(tester, phrase, mode: LessonMode.speaking, scale: 2);
      expectWholeWords(tester, phrase.target);
      final play = find.byTooltip('Play audio');
      expectTarget(tester, play);
      await tester.tap(play);
      await tester.pumpAndSettle();
      await tester.tap(find.text(phrase.target));
      await tester.pumpAndSettle();
      expect(find.text('Phrase hint'), findsOneWidget);
      await tester.tap(find.byTooltip('Close explanation'));
      await tester.pumpAndSettle();
      expectTarget(tester, find.widgetWithText(TextButton, "CAN'T SPEAK NOW"));
      final recorder = find.widgetWithText(TextButton, 'TAP TO SPEAK');
      expectTarget(tester, recorder);
      expect(
        tester.getBottomRight(find.text(phrase.target)).dy,
        lessThanOrEqualTo(tester.getTopLeft(recorder).dy),
      );
      await tester.tap(recorder);
      await tester.pumpAndSettle();
      await reveal(tester, find.text(phrase.target).last);
      final check = find.widgetWithText(ActionButton, 'CHECK');
      expectTarget(tester, check);
      await tester.tap(check);
      await tester.pumpAndSettle();
      expect(find.text(phrase.target), findsNWidgets(2));
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.text(phrase.english), findsOneWidget);
      expectTarget(tester, find.widgetWithText(ActionButton, 'CONTINUE'));
    },
  );

  testWidgets(
    'the countdown and both playback speeds leave 48 dp tap targets',
    (tester) async {
      final phrase = course.lessons.first.items.first;
      await open(tester, phrase, mode: LessonMode.timed, scale: 2);
      final timer = find.text('1:00');
      final track = tester.getRect(find.byType(LessonProgress));
      expect(track.width, greaterThan(100));
      expect(track.right, lessThan(tester.getTopLeft(timer).dx));
      expect(tester.getTopRight(timer).dx, lessThanOrEqualTo(344));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('0:59'), findsOneWidget);

      await open(
        tester,
        course.lessons.first.items[2],
        mode: LessonMode.listening,
        scale: 2,
      );
      expectTarget(tester, find.byTooltip('Play audio'));
      expectTarget(tester, find.byTooltip('Play slowly'));
      expectTarget(tester, find.widgetWithText(TextButton, "CAN'T LISTEN NOW"));
    },
  );

  testWidgets('a long correction and both sheets stay above a closing IME', (
    tester,
  ) async {
    final phrase = phrases.firstWhere(
      (p) => p.target.startsWith('Mientras yo sujetaba'),
    );
    await open(tester, phrase, scale: 2, brightness: Brightness.dark);
    await tester.tap(find.byTooltip('Use keyboard'));
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    await reveal(tester, field);
    await tester.enterText(field, 'Otro resultado');
    tester.view
      ..padding = const FakeViewPadding(top: 72)
      ..viewInsets = const FakeViewPadding(bottom: _keyboard * 3);
    await tester.pumpAndSettle();

    const bottom = 780 - _keyboard;
    final check = find.widgetWithText(ActionButton, 'CHECK');
    expectTarget(tester, check, bottom: bottom);
    final lastKey = find.widgetWithText(WordTile, 'ü');
    await reveal(tester, lastKey);
    expectTarget(tester, lastKey, bottom: bottom);

    await tester.tap(find.byTooltip('Exit lesson'));
    await tester.pumpAndSettle();
    final leave = find.widgetWithText(ActionButton, 'END LESSON');
    await reveal(tester, leave);
    expectTarget(tester, leave, bottom: bottom);
    await tester.tap(find.text('KEEP LEARNING'));
    await tester.pumpAndSettle();

    await tester.tap(check);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).readOnly, isTrue);
    final next = find.widgetWithText(ActionButton, 'CONTINUE');
    expectTarget(tester, next, bottom: bottom);
    await reveal(tester, find.text(phrase.target, findRichText: true));
    final explain = find.text('EXPLAIN MY ANSWER');
    await reveal(tester, explain);
    expect(
      tester.getBottomRight(explain).dy,
      lessThanOrEqualTo(tester.getTopLeft(next).dy),
    );
    await tester.tap(explain);
    await tester.pumpAndSettle();
    expectTarget(
      tester,
      find.ancestor(
        of: find.byTooltip('Close explanation'),
        matching: find.byType(IconButton),
      ),
      bottom: bottom,
    );
    await reveal(tester, find.text(phrase.tip));
    final gotIt = find.widgetWithText(ActionButton, 'GOT IT');
    await reveal(tester, gotIt);
    expectTarget(tester, gotIt, bottom: bottom);
    await tester.tap(gotIt);
    await tester.pumpAndSettle();
    expect(explain.hitTestable(), findsOneWidget);
    expectTarget(tester, next, bottom: bottom);
    tester.view
      ..padding = _bars
      ..resetViewInsets();
    await tester.pumpAndSettle();
    expectTarget(tester, next);
  });
}
