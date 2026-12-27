import 'dart:developer' show Timeline;
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/widgets.dart';

import 'src/recorder.dart';

export 'src/recorder.dart' show PerfOp, PerfTrace;

/// Opt in with --dart-define=SENDA_PERF=true. No binding, clock, listener or
/// recorder is touched by the default build.
abstract final class Perf {
  static const enabled = bool.fromEnvironment('SENDA_PERF');
  static TraceRecorder? _log;
  static ScrollTrace? _scroll;

  static int get entryUs => enabled ? Timeline.now : 0;

  static void install(int entryUs) {
    if (!enabled || _log != null) return;
    final binding = SchedulerBinding.instance;
    _log = TraceRecorder(entryUs, () => Timeline.now, (callback) {
      // Identify the painted frame here. Only the engine knows its raster end.
      binding.addPostFrameCallback((_) {
        callback(binding.platformDispatcher.frameData.frameNumber);
      });
    }, debugPrintSynchronously);
    binding.addTimingsCallback(_report);
  }

  static void _report(List<FrameTiming> timings) {
    _log!.frames(
      timings.map(
        (f) => [
          f.frameNumber,
          f.timestampInMicroseconds(FramePhase.buildStart),
          f.buildDuration.inMicroseconds,
          f.timestampInMicroseconds(FramePhase.rasterFinish),
          f.rasterDuration.inMicroseconds,
          f.totalSpan.inMicroseconds,
        ],
      ),
    );
  }

  static PerfTrace? start(PerfOp op) => enabled ? _log?.start(op) : null;

  static T sync<T>(PerfOp op, T Function() work) {
    if (!enabled) return work();
    final trace = start(op);
    try {
      final result = work();
      trace?.finish();
      return result;
    } catch (_) {
      trace?.finish(success: false);
      rethrow;
    }
  }

  static Future<T> read<T>(PerfOp op, Future<T> Function() work) {
    if (!enabled) return work();
    return _read(op, work);
  }

  static Future<T> _read<T>(PerfOp op, Future<T> Function() work) async {
    final trace = start(op);
    try {
      final result = await work();
      trace?.finish();
      return result;
    } catch (_) {
      trace?.finish(success: false);
      rethrow;
    }
  }

  static void ready({bool success = true}) {
    if (enabled) _log?.ready.finish(success: success);
  }

  /// Attach once around the shell. A drag includes the subsequent fling.
  static bool onScroll(ScrollNotification event) {
    if (!enabled || event.depth != 0) return false;
    if (event is ScrollStartNotification && event.dragDetails != null) {
      _scroll = _log?.scroll();
    } else if (event is ScrollUpdateNotification) {
      _scroll?.update();
    } else if (event is ScrollEndNotification) {
      _scroll?.finish();
      _scroll = null;
    }
    return false;
  }
}
