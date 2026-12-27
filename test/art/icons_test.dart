import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/art/icons.dart';

const _columns = 8;
const _gap = 8;

Widget _grid(double size, {bool muted = false, bool dark = false}) => Theme(
  data: dark ? ThemeData.dark() : ThemeData.light(),
  child: SizedBox(
    width: _columns * (size + _gap),
    child: Wrap(
      children: [
        for (final glyph in Glyph.values)
          Padding(
            padding: const EdgeInsets.all(_gap / 2),
            child: SendaIcon(glyph, size: size, muted: muted),
          ),
        Padding(
          padding: const EdgeInsets.all(_gap / 2),
          child: CourseFlag('es', size: size),
        ),
      ],
    ),
  ),
);

Future<Uint8List> _render(WidgetTester tester, Widget child) async {
  const key = ValueKey('artwork');
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: RepaintBoundary(key: key, child: child),
      ),
    ),
  );
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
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

void main() {
  for (final size in [24, 32, 34, 36, 40]) {
    testWidgets(
      'glyphs and the flag are distinct and fit their $size dp slots',
      (tester) async {
        final cell = size + _gap;
        final pixels = await _render(tester, _grid(size.toDouble()));
        final signatures = <int>{};
        final names = [...Glyph.values.map((g) => g.name), 'es'];
        for (final (index, name) in names.indexed) {
          final colors = <int>{};
          final raster = <int>[];
          for (var y = 0; y < cell; y++) {
            for (var x = 0; x < cell; x++) {
              final row = (index ~/ _columns) * cell + y;
              final column = (index % _columns) * cell + x;
              final offset = (row * cell * _columns + column) * 4;
              final alpha = pixels[offset + 3];
              if (alpha == 0) continue;
              final inside =
                  x >= _gap ~/ 2 &&
                  x < cell - _gap ~/ 2 &&
                  y >= _gap ~/ 2 &&
                  y < cell - _gap ~/ 2;
              if (!inside) fail('$name spills outside its slot at ($x, $y)');
              final color =
                  pixels[offset] << 16 |
                  pixels[offset + 1] << 8 |
                  pixels[offset + 2];
              if (alpha == 255) colors.add(color);
              raster.addAll([x, y, color, alpha]);
            }
          }
          expect(
            colors.length,
            greaterThan(2),
            reason: '$name needs layered color',
          );
          expect(
            signatures.add(Object.hashAll(raster)),
            isTrue,
            reason: '$name duplicates another icon',
          );
        }
      },
    );
  }

  testWidgets('the default icon and flag share a 32 dp square', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Row(children: [SendaIcon(Glyph.home), CourseFlag('es')]),
      ),
    );
    expect(tester.getSize(find.byType(SendaIcon)), const Size.square(32));
    expect(tester.getSize(find.byType(CourseFlag)), const Size.square(32));
  });

  testWidgets('the Spanish flag has horizontal red, yellow and red stripes', (
    tester,
  ) async {
    final pixels = await _render(tester, const CourseFlag('es'));

    // Sample to the right of the crest, away from the rim and highlights.
    String stripe(int y) {
      final offset = (y * 32 + 19) * 4;
      final r = pixels[offset];
      final g = pixels[offset + 1];
      final b = pixels[offset + 2];
      if (r > 200 && g > 200 && b < 100) return 'yellow';
      if (r > 200 && g < 100 && b < 100) return 'red';
      return 'other';
    }

    expect([stripe(8), stripe(15), stripe(22)], ['red', 'yellow', 'red']);
  });

  testWidgets('reused slots repaint when rewards and themes change', (
    tester,
  ) async {
    Future<Uint8List> show(Widget art, {bool dark = false}) => _render(
      tester,
      Theme(data: dark ? ThemeData.dark() : ThemeData.light(), child: art),
    );

    final closed = await show(const SendaIcon(Glyph.chest));
    final open = await show(const SendaIcon(Glyph.chestOpen));
    expect(open, isNot(equals(closed)));

    const locked = SendaIcon(Glyph.chestOpen, muted: true);
    final muted = await show(locked);
    expect(muted, isNot(equals(open)));
    expect(await show(locked, dark: true), isNot(equals(muted)));

    const flag = CourseFlag('es');
    final light = await show(flag);
    expect(await show(flag, dark: true), isNot(equals(light)));
  });

  testWidgets('muted artwork preserves silhouettes in both themes', (
    tester,
  ) async {
    for (final dark in [false, true]) {
      final normal = await _render(tester, _grid(32, dark: dark));
      final muted = await _render(tester, _grid(32, dark: dark, muted: true));
      expect(muted, isNot(equals(normal)));
      for (var i = 3; i < normal.length; i += 4) {
        if (normal[i] != muted[i]) {
          fail('Muting changed the silhouette at pixel ${i ~/ 4}');
        }
      }
    }
  });
}
