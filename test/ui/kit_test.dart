import 'dart:ui' show ImageByteFormat, SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/ui/kit.dart';

const _node = ValueKey('lesson');
const _glyph = ValueKey('glyph');
const _unit = ValueKey('unit');
const _check = ValueKey('check');

Future<void> _mount(
  WidgetTester tester,
  Widget body, {
  Brightness brightness = Brightness.light,
  double scale = 1,
  TextDirection direction = TextDirection.ltr,
  bool reduceMotion = false,
  bool highContrast = false,
}) async {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = const Size(1080, 2340);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      theme: sendaTheme(brightness),
      themeAnimationDuration: Duration.zero,
      home: MediaQuery(
        data: MediaQueryData.fromView(tester.view).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: reduceMotion,
          highContrast: highContrast,
        ),
        child: Directionality(
          textDirection: direction,
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15),
              child: body,
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _unitHeader({VoidCallback? onGuide}) => UnitHeader(
  key: _unit,
  title: 'Share experiences',
  subtitle: 'Section 4, Unit 26',
  color: InkColors.green,
  onGuide: onGuide ?? () {},
);

Widget _lesson({VoidCallback? onTap, bool locked = false}) => LessonNode(
  key: _node,
  current: true,
  locked: locked,
  color: InkColors.green,
  progress: 0.3,
  onTap: onTap ?? () {},
  child: const Icon(
    Icons.star_rounded,
    key: _glyph,
    semanticLabel: 'Greetings',
  ),
);

Widget _controls() => Column(
  mainAxisSize: MainAxisSize.min,
  children: [
    _unitHeader(),
    const SizedBox(height: 12),
    _lesson(),
    const SizedBox(height: 12),
    const LessonProgress(progress: 0.5),
    const SizedBox(height: 12),
    WordTile(label: 'Sí', onTap: () {}),
    const SizedBox(height: 12),
    AnswerOption(
      label: 'Buenos días',
      selected: true,
      onTap: () {},
      leading: const Icon(Icons.sunny),
    ),
    const SizedBox(height: 12),
    ActionButton(key: _check, label: 'Check', onPressed: () {}),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final loader = FontLoader('Nunito')
      ..addFont(rootBundle.load('assets/fonts/Nunito-Variable.ttf'));
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  test('Android path repeats the eight centers and fits narrow lanes', () {
    const expected = [0, -42, -65, -42, 0, 42, 65, 42];
    for (var i = 0; i < 40; i++) {
      expect(pathOffset(i, 360), expected[i % 8]);
      expect(pathOffset(i, 900), expected[i % 8]);
      expect(pathOffset(i, 140).abs() + 46, lessThanOrEqualTo(70));
      expect(pathOffset(i, 80), 0);
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      '360×780 geometry and real Nunito weights, ${brightness.name}',
      (tester) async {
        await _mount(tester, _controls(), brightness: brightness);
        expect(tester.getSize(find.byType(Scaffold)), const Size(360, 780));
        expect(tester.getSize(find.byKey(_unit)), const Size(330, 70));
        expect(tester.getSize(find.byKey(_node)), const Size(88, 80));
        expect(
          tester.getSize(find.byType(LessonProgress)),
          const Size(330, 15),
        );
        expect(tester.getSize(find.byType(WordTile)), const Size(48, 48));
        expect(tester.getSize(find.byType(AnswerOption)), const Size(330, 60));
        expect(tester.getSize(find.byKey(_check)), const Size(330, 56));
        expect(tester.getCenter(find.byTooltip('Guidebook')).dx, 318);
        final app = Theme.of(tester.element(find.byKey(_unit)));
        expect(app.brightness, brightness);
        expect(app.textTheme.bodyMedium!.fontFamily, 'Nunito');
        expect(app.textTheme.headlineMedium!.fontVariations, const [
          FontVariation.weight(900),
        ]);
        for (final label in [
          'Share experiences',
          'SECTION 4, UNIT 26',
          'CHECK',
        ]) {
          final style = tester.widget<Text>(find.text(label)).style!;
          expect(style.fontWeight, FontWeight.w900);
          expect(style.fontVariations, const [FontVariation.weight(900)]);
          expect(style.color, Colors.white);
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'controls have accessible Android tap targets, ${brightness.name}',
      (tester) async {
        await _mount(tester, _controls(), brightness: brightness);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        final header = tester.getSemantics(
          find.bySemanticsLabel('Section 4, Unit 26, Share experiences'),
        );
        expect(header.flagsCollection.isHeader, isTrue);
        final action = tester.getSemantics(find.bySemanticsLabel('Check'));
        expect(action.flagsCollection.isButton, isTrue);
        expect(
          action.getSemanticsData().hasAction(SemanticsAction.tap),
          isTrue,
        );
        final node = tester.getSemantics(find.bySemanticsLabel('Greetings'));
        expect(node.value, 'Current lesson, 30% complete');
        final option = tester.getSemantics(
          find.bySemanticsLabel('Buenos días'),
        );
        expect(option.flagsCollection.isSelected, isTrue);
      },
    );

    testWidgets(
      'high-contrast labels pass Android text checks, ${brightness.name}',
      (tester) async {
        await _mount(
          tester,
          _controls(),
          brightness: brightness,
          highContrast: true,
        );
        for (final label in [
          'Share experiences',
          'SECTION 4, UNIT 26',
          'CHECK',
        ]) {
          final style = tester.widget<Text>(find.text(label)).style!;
          expect(style.color, isNot(Colors.white));
          expect(
            (InkColors.green.computeLuminance() + 0.05) /
                (style.color!.computeLuminance() + 0.05),
            greaterThanOrEqualTo(4.5),
          );
        }
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      },
    );
  }

  testWidgets('press moves just the lesson face, even from the outer ring', (
    tester,
  ) async {
    var taps = 0;
    await _mount(tester, Center(child: _lesson(onTap: () => taps++)));
    final target = tester.getRect(find.byKey(_node));
    final rest = tester.getCenter(find.byKey(_glyph));
    final touch = await tester.startGesture(
      target.topLeft + const Offset(4, 4),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 35));
    final half = tester.getCenter(find.byKey(_glyph));
    expect(half.dy, greaterThan(rest.dy));
    expect(half.dy, lessThan(rest.dy + 7));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.getCenter(find.byKey(_glyph)), rest + const Offset(0, 7));
    expect(tester.getRect(find.byKey(_node)), target);
    expect(taps, 0);
    await touch.up();
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(tester.getCenter(find.byKey(_glyph)), rest);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets(
    '3× raster keeps flat edges, a 7 dp node lip and a 4 dp action lip',
    (tester) async {
      final key = GlobalKey();
      await _mount(
        tester,
        RepaintBoundary(
          key: key,
          child: ColoredBox(
            color: Colors.white,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _unitHeader(),
                const SizedBox(height: 8),
                LessonNode(
                  color: InkColors.green,
                  onTap: () {},
                  current: true,
                  child: const Icon(Icons.star_rounded, size: 36),
                ),
                const SizedBox(height: 18),
                ActionButton(key: _check, label: 'Check', onPressed: () {}),
              ],
            ),
          ),
        ),
      );
      const lip = Color(0xFF46A302);
      final at = await _sample(tester, key);
      // Sample inside the painted regions in logical pixels, away from glyphs.
      expect(at(165, 65), InkColors.green);
      expect(at(165, 68), lip);
      expect(at(165, 71), Colors.white);
      expect(at(277, 32), lip);
      expect(at(275, 32), InkColors.green);
      expect(at(279, 32), InkColors.green);
      expect(at(120, 118), const Color(0xFFE5E5E5));
      expect(at(131, 118), Colors.white);
      expect(at(134, 118), InkColors.green);
      expect(at(165, 140), InkColors.green);
      expect(at(165, 142), lip);
      expect(at(165, 148), lip);
      expect(at(165, 150), Colors.white);
      expect(at(165, 177), InkColors.green);
      expect(at(165, 227), InkColors.green);
      expect(at(165, 230), lip);
      final press = await tester.startGesture(
        tester.getCenter(find.byKey(_check)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      final down = await _sample(tester, key);
      expect(down(165, 177), Colors.white);
      expect(down(165, 230), InkColors.green);
      await press.cancel();
      await tester.pumpAndSettle();
      expect((await _sample(tester, key))(165, 230), lip);
    },
  );

  testWidgets('scroll cancels a touch and restores the button face', (
    tester,
  ) async {
    var taps = 0;
    await _mount(
      tester,
      ListView(
        children: [
          const SizedBox(height: 200),
          ActionButton(key: _check, label: 'Check', onPressed: () => taps++),
          const SizedBox(height: 1000),
        ],
      ),
    );
    double labelOffset() =>
        tester.getCenter(find.text('CHECK')).dy -
        tester.getCenter(find.byKey(_check)).dy;
    final before = labelOffset();
    await tester.drag(find.byKey(_check), const Offset(0, -60));
    await tester.pumpAndSettle();
    expect(taps, 0);
    expect(labelOffset(), closeTo(before, 0.01));
  });

  testWidgets('locked and disabled controls never activate or expose a tap', (
    tester,
  ) async {
    var taps = 0;
    await _mount(
      tester,
      Column(
        children: [
          _lesson(onTap: () => taps++, locked: true),
          const WordTile(label: 'café', onTap: null),
          const AnswerOption(label: 'tea', selected: true, onTap: null),
          const ActionButton(label: 'Check', onPressed: null),
        ],
      ),
    );
    for (final label in ['Greetings', 'café', 'tea', 'Check']) {
      final finder = find.bySemanticsLabel(label);
      final node = tester.getSemantics(finder);
      expect(node.flagsCollection.isEnabled, isFalse);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
      await tester.tap(finder, warnIfMissed: false);
    }
    expect(
      tester.getSemantics(find.bySemanticsLabel('Greetings')).value,
      'Locked',
    );
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('tea'))
          .flagsCollection
          .isSelected,
      isTrue,
    );
    expect(taps, 0);
  });

  testWidgets('one accessibility action selects an answer and enables Check', (
    tester,
  ) async {
    var taps = 0;
    var submissions = 0;
    await _mount(
      tester,
      StatefulBuilder(
        builder: (context, update) => Column(
          children: [
            AnswerOption(
              label: 'Bonjour',
              leading: const Icon(Icons.sunny, semanticLabel: 'Decorative sun'),
              selected: taps > 0,
              onTap: () => update(() => taps++),
            ),
            ActionButton(
              label: 'Check',
              onPressed: taps == 0 ? null : () => submissions++,
            ),
          ],
        ),
      ),
    );
    final answer = find.semantics.byLabel('Bonjour');
    final check = find.semantics.byLabel('Check');
    expect(answer.evaluate().single.flagsCollection.isSelected, isFalse);
    expect(check.evaluate().single.flagsCollection.isEnabled, isFalse);
    expect(find.semantics.byLabel('Decorative sun'), findsNothing);
    tester.semantics.tap(answer);
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(answer.evaluate().single.flagsCollection.isSelected, isTrue);
    expect(check.evaluate().single.flagsCollection.isEnabled, isTrue);
    tester.semantics.tap(check);
    await tester.pumpAndSettle();
    expect(submissions, 1);
  });

  testWidgets('disabling a held action cancels it and clears the press state', (
    tester,
  ) async {
    final enabled = ValueNotifier(true);
    addTearDown(enabled.dispose);
    var calls = 0;
    await _mount(
      tester,
      ValueListenableBuilder<bool>(
        valueListenable: enabled,
        builder: (context, active, _) => ActionButton(
          key: _check,
          label: 'Check',
          onPressed: active ? () => calls++ : null,
        ),
      ),
    );
    final label = find.text('CHECK');
    final rest = tester.getCenter(label);
    final touch = await tester.startGesture(rest);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(tester.getCenter(label), rest + const Offset(0, 4));
    enabled.value = false;
    await tester.pump();
    await touch.up();
    await tester.pumpAndSettle();
    expect(calls, 0);
    enabled.value = true;
    await tester.pump();
    expect(tester.getCenter(label), rest);
    await tester.tap(find.byKey(_check));
    await tester.pumpAndSettle();
    expect(calls, 1);
  });

  testWidgets('keyboard traversal skips disabled controls and activates once', (
    tester,
  ) async {
    final log = <String>[];
    await _mount(
      tester,
      Column(
        children: [
          _unitHeader(onGuide: () => log.add('guide')),
          const WordTile(label: 'off', onTap: null),
          WordTile(label: 'hola', onTap: () => log.add('word')),
          AnswerOption(label: 'hello', onTap: () => log.add('answer')),
          ActionButton(label: 'Check', onPressed: () => log.add('action')),
        ],
      ),
    );
    for (final key in [
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.numpadEnter,
      LogicalKeyboardKey.enter,
    ]) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }
    expect(log, ['guide', 'word', 'answer', 'action']);
  });

  testWidgets('RTL mirrors the guidebook and the progress fill', (
    tester,
  ) async {
    var calls = 0;
    await _mount(
      tester,
      Column(
        children: [
          _unitHeader(onGuide: () => calls++),
          const LessonProgress(progress: 0.25),
        ],
      ),
      direction: TextDirection.rtl,
    );
    final guide = find.byTooltip('Guidebook');
    expect(tester.getCenter(guide).dx, 42);
    await tester.tap(guide);
    await tester.pumpAndSettle();
    expect(calls, 1);
    final track = tester.getRect(find.byType(LessonProgress));
    final fill = tester.getRect(_progressFill());
    expect(fill.right, track.right);
    expect(fill.width, track.width / 4);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Lesson progress')).value,
      '25%',
    );
  });

  testWidgets('progress animates between updates, clamping invalid fractions', (
    tester,
  ) async {
    final progress = ValueNotifier(0.25);
    addTearDown(progress.dispose);
    await _mount(
      tester,
      ValueListenableBuilder<double>(
        valueListenable: progress,
        builder: (context, value, _) => LessonProgress(progress: value),
      ),
    );
    final track = tester.getRect(find.byType(LessonProgress));
    expect(tester.getRect(_progressFill()).left, track.left);
    expect(tester.getSize(_progressFill()).width, track.width / 4);
    progress.value = 1.8;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final partial = tester.getSize(_progressFill()).width;
    expect(partial, greaterThan(track.width / 4));
    expect(partial, lessThan(track.width));
    await tester.pumpAndSettle();
    expect(tester.getRect(_progressFill()), track);
    final label = find.bySemanticsLabel('Lesson progress');
    expect(tester.getSemantics(label).value, '100%');
    for (final value in [double.nan, -0.5, 0.0]) {
      progress.value = value;
      await tester.pumpAndSettle();
      expect(_progressFill(), findsNothing);
      expect(tester.getSemantics(label).value, '0%');
    }
  });

  testWidgets('reduced motion snaps both press depth and lesson progress', (
    tester,
  ) async {
    final progress = ValueNotifier(0.1);
    addTearDown(progress.dispose);
    await _mount(
      tester,
      Column(
        children: [
          _lesson(onTap: () => progress.value = 0.8),
          ValueListenableBuilder<double>(
            valueListenable: progress,
            builder: (context, value, _) => LessonProgress(progress: value),
          ),
        ],
      ),
      reduceMotion: true,
    );
    final glyph = find.byKey(_glyph);
    final rest = tester.getCenter(glyph);
    final touch = await tester.startGesture(rest);
    await tester.pump();
    expect(tester.getCenter(glyph), rest + const Offset(0, 7));
    await touch.up();
    await tester.pump();
    expect(tester.getCenter(glyph), rest);
    expect(tester.getSize(_progressFill()).width, closeTo(330 * 0.8, 0.01));
  });

  testWidgets('large text wraps at 200% without losing content or actions', (
    tester,
  ) async {
    const sentence = 'Buenos días, ¿cómo estás esta mañana?';
    const word = 'desafortunadamente';
    var calls = 0;
    await _mount(
      tester,
      SingleChildScrollView(
        child: Column(
          children: [
            _unitHeader(),
            WordTile(label: word, selected: true, onTap: () {}),
            AnswerOption(
              label: sentence,
              leading: const Icon(Icons.sunny),
              onTap: () {},
            ),
            ActionButton(
              label: 'Continue practicing',
              color: InkColors.purple,
              outlined: true,
              leading: const Icon(Icons.refresh_rounded),
              onPressed: () => calls++,
            ),
          ],
        ),
      ),
      scale: 2,
    );
    final action = find.byType(ActionButton);
    expect(tester.getSize(find.byKey(_unit)).height, greaterThan(70));
    expect(tester.getSize(find.byType(WordTile)).height, greaterThan(48));
    expect(tester.getSize(find.byType(AnswerOption)).height, greaterThan(60));
    expect(tester.getSize(action).height, greaterThan(56));
    expect(find.bySemanticsLabel(sentence), findsOneWidget);
    expect(find.bySemanticsLabel(word), findsOneWidget);
    await tester.ensureVisible(action);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(calls, 1);
  });
}

Finder _progressFill() => find.descendant(
  of: find.byType(LessonProgress),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).color == InkColors.green,
  ),
);

Future<Color Function(int, int)> _sample(
  WidgetTester tester,
  GlobalKey key,
) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  final ratio = tester.view.devicePixelRatio;
  return (await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: ratio);
    try {
      final width = image.width;
      final bytes = (await image.toByteData(format: ImageByteFormat.rawRgba))!;
      return (int x, int y) {
        final i = ((y * ratio).round() * width + (x * ratio).round()) * 4;
        return Color.fromARGB(
          bytes.getUint8(i + 3),
          bytes.getUint8(i),
          bytes.getUint8(i + 1),
          bytes.getUint8(i + 2),
        );
      };
    } finally {
      image.dispose();
    }
  }))!;
}
