import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:senda/perf/src/recorder.dart';

void main() {
  test('100 frames survive logcat in order and below 800 bytes per line', () {
    final lines = <String>[];
    const large = 9223372036854775807;
    final recorder = TraceRecorder(large, () => large, (_) {}, lines.add);
    lines.clear();
    final rows = List.generate(
      100,
      (i) => [large - i, large, large, large, large, large],
    );
    recorder.frames(rows);
    final decoded = <dynamic>[];
    const prefix = 'SENDA_PERF ';
    for (final line in lines) {
      expect(utf8.encode(line).length, lessThan(800));
      expect(line, startsWith(prefix));
      final event = jsonDecode(line.substring(prefix.length));
      decoded.addAll(event['frames'] as List);
    }
    expect(decoded, rows);
  });
}
