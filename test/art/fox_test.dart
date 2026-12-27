import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/art/fox.dart';

const _capture = ValueKey('fox capture');

Widget _scene(SendaFox fox, {bool reduceMotion = false, bool tickers = true}) =>
    MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: TickerMode(
        enabled: tickers,
        child: Center(
          child: RepaintBoundary(key: _capture, child: fox),
        ),
      ),
    );

Future<Uint8List> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_capture),
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    try {
      final bytes = await image.toByteData();
      return bytes!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }))!;
}

void _checkBounds(Uint8List pixels, int size, FoxPose pose) {
  var visible = 0;
  var touchesEdge = false;
  for (var i = 0; i < size * size; i++) {
    if (pixels[i * 4 + 3] == 0) continue;
    visible++;
    final x = i % size;
    final y = i ~/ size;
    if (x == 0 || y == 0 || x == size - 1 || y == size - 1) {
      touchesEdge = true;
    }
  }
  expect(touchesEdge, isFalse, reason: '$pose touches a crop edge at $size');
  expect(visible, greaterThan(size * size / 4), reason: '$pose at $size');
}

void main() {
  testWidgets('defaults to the waving fox in a 128 dp square', (tester) async {
    await tester.pumpWidget(_scene(const SendaFox()));
    expect(tester.getSize(find.byType(SendaFox)), const Size.square(128));
    final first = await _pixels(tester);
    await tester.pumpWidget(
      _scene(const SendaFox(pose: FoxPose.wave, animate: false)),
    );
    expect(listEquals(first, await _pixels(tester)), isTrue);
  });

  for (final size in [48, 168]) {
    testWidgets('each pose has a distinct, uncropped picture at $size dp', (
      tester,
    ) async {
      final frames = <Uint8List>[];
      for (final pose in FoxPose.values) {
        await tester.pumpWidget(
          _scene(SendaFox(size: size.toDouble(), pose: pose, animate: false)),
        );
        final frame = await _pixels(tester);
        _checkBounds(frame, size, pose);
        expect(
          frames.any((other) => listEquals(frame, other)),
          isFalse,
          reason: '$pose repeated a previous pose',
        );
        frames.add(frame);
      }
    });
  }

  testWidgets('motion pauses between gestures and stays in bounds', (
    tester,
  ) async {
    for (final pose in FoxPose.values) {
      await tester.pumpWidget(_scene(SendaFox(pose: pose)));
      final start = await _pixels(tester);
      await tester.pump(const Duration(milliseconds: 760));
      final moving = await _pixels(tester);
      expect(listEquals(start, moving), isFalse, reason: pose.name);
      _checkBounds(moving, 128, pose);
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 3),
      );
      expect(
        listEquals(start, await _pixels(tester)),
        isTrue,
        reason: pose.name,
      );
    }
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('static, reduced motion and muted subtrees stop active motion', (
    tester,
  ) async {
    const fox = SendaFox();
    await tester.pumpWidget(_scene(const SendaFox(animate: false)));
    final still = await _pixels(tester);
    for (final quiet in [
      _scene(const SendaFox(animate: false)),
      _scene(fox, reduceMotion: true),
      _scene(fox, tickers: false),
    ]) {
      await tester.pumpWidget(_scene(fox));
      await tester.pump(const Duration(milliseconds: 600));
      expect(listEquals(still, await _pixels(tester)), isFalse);
      await tester.pumpWidget(quiet);
      await tester.pump(const Duration(seconds: 5));
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(listEquals(still, await _pixels(tester)), isTrue);
    }
  });
}
