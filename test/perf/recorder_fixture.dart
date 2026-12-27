// Pure Dart fixture consumed by test_trace.py. No binding or device required.
import 'dart:io';

import 'package:senda/perf/src/recorder.dart';

void main(List<String> args) {
  const entry = 123456789000;
  var now = entry + 400;
  final pending = <void Function(int)>[];
  final log = TraceRecorder(entry, () => now, pending.add, stdout.writeln);

  void paint(int number) {
    for (final callback in pending) {
      callback(number);
    }
    pending.clear();
  }

  List<int> frame(int number) {
    final start = entry + (number - 10) * 10000;
    return [number, start, 1500, start + 6000, 2100, 7000];
  }

  log.frames([frame(10)]);
  if (args.contains('--fail')) {
    log.ready.finish(success: false);
    for (final op in PerfOp.values) {
      log.start(op).finish(success: false);
    }
    log.start(PerfOp.lessonCheck).finish();
    log.scroll()
      ..update()
      ..finish();
    return; // No paint callback for either pending update.
  }

  now = entry + 8800;
  final read = log.start(PerfOp.storageRead);
  now = entry + 12000;
  read.finish();
  log.ready.finish();
  paint(12);

  now = entry + 27800;
  final check = log.start(PerfOp.lessonCheck);
  now = entry + 28500;
  check.finish();
  check.finish(success: false);
  paint(13);

  now = entry + 37000;
  final scroll = log.scroll();
  for (var number = 14; number <= 80; number++) {
    now = entry + (number - 10) * 10000 - 500;
    scroll.update();
    scroll.update();
    if (number == 80) scroll.finish();
    paint(number);
  }

  // Send an entire release-sized batch after all the interactions.
  now = entry + 1200000;
  log.frames(List.generate(100, (i) => frame(11 + i)));
}
