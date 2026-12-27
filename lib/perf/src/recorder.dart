import 'dart:convert';

/// Only fixed labels may enter the trace. Never include text, paths or errors.
enum PerfOp {
  learn('tab.learn'),
  practice('tab.practice'),
  talk('tab.talk'),
  league('tab.league'),
  quests('tab.quests'),
  profile('tab.profile'),
  lessonOpen('lesson.open'),
  lessonCheck('lesson.check'),
  lessonNext('lesson.next'),
  lessonComplete('lesson.complete'),
  modelLoad('model.load', frame: false),
  modelSave('model.save', frame: false),
  courseLoad('course.load', frame: false),
  courseRead('course.read', frame: false),
  courseParse('course.parse', frame: false),
  talkRead('talk.read', frame: false),
  talkParse('talk.parse', frame: false),
  storageRead('storage.read', frame: false),
  storageOpen('storage.open', frame: false),
  storageRestore('storage.restore', frame: false),
  storageEncode('storage.encode', frame: false),
  storageWrite('storage.write', frame: false);

  const PerfOp(this.label, {this.frame = true});
  final String label;
  final bool frame;
}

/// A launch has one monotonic clock and one ordered stream. A start record's
/// sequence number identifies its attempt, even with concurrent operations.
final class TraceRecorder {
  TraceRecorder(this._run, this._now, this._postFrame, this._write) {
    final initialized = _now();
    final binding = _start('startup.dart.binding', 'span', _run);
    _emit({'end': binding, 't': initialized});
    final first = _start('startup.dart.first_frame', 'frame', _run);
    _emit({'end': first, 't': _run, 'frame': -1});
    ready = PerfTrace._(
      this,
      _start('startup.dart.ready', 'frame', _run),
      true,
    );
  }

  final int _run;
  final int Function() _now;
  final void Function(void Function(int)) _postFrame;
  final void Function(String) _write;
  late final PerfTrace ready;
  int _sequence = 0;

  int _emit(Map<String, Object> fields) {
    final seq = ++_sequence;
    _write('SENDA_PERF ${jsonEncode({'run': _run, 'seq': seq, ...fields})}');
    return seq;
  }

  int _start(String op, String kind, int time) =>
      _emit({'op': op, 'kind': kind, 't': time});

  PerfTrace start(PerfOp op) => PerfTrace._(
    this,
    _start(op.label, op.frame ? 'frame' : 'span', _now()),
    op.frame,
  );

  ScrollTrace scroll() =>
      ScrollTrace._(this, _start('scroll', 'scroll', _now()));

  // Five six-int tuples fit below 800 bytes even at 20 ASCII bytes per
  // signed 64-bit value, including brackets, separators and the log prefix.
  void frames(Iterable<List<int>> rows) {
    var batch = <List<int>>[];
    for (final row in rows) {
      batch.add(row);
      if (batch.length == 5) {
        _emit({'frames': batch});
        batch = [];
      }
    }
    if (batch.isNotEmpty) _emit({'frames': batch});
  }
}

final class PerfTrace {
  PerfTrace._(this._log, this._id, this._frame);
  final TraceRecorder _log;
  final int _id;
  final bool _frame;
  bool _done = false;

  /// Call immediately after committing the visible change, before yielding.
  void finish({bool success = true}) {
    if (_done) return;
    _done = true;
    final time = _log._now();
    if (!_frame || !success) {
      _log._emit({'end': _id, 't': time, if (!success) 'failed': true});
      return;
    }
    _log._postFrame((number) {
      _log._emit({'end': _id, 't': time, 'frame': number});
    });
  }
}

/// Record a frame once per scroll update cycle, including ballistic updates.
/// The last update can still be waiting for paint when scrolling stops.
final class ScrollTrace {
  ScrollTrace._(this._log, this._id);
  final TraceRecorder _log;
  final int _id;
  final _targets = <int>[];
  bool _pending = false;
  int? _stopped;

  void update() {
    if (_pending || _stopped != null) return;
    _pending = true;
    _log._postFrame((number) {
      _pending = false;
      _targets.add(number);
      if (_targets.length == 64) _flush();
      if (_stopped != null) _close();
    });
  }

  void finish() {
    if (_stopped != null) return;
    _stopped = _log._now();
    if (!_pending) _close();
  }

  void _flush() {
    if (_targets.isEmpty) return;
    _log._emit({'scroll': _id, 'targets': _targets});
    _targets.clear();
  }

  void _close() {
    _flush();
    _log._emit({'end': _id, 't': _stopped!});
  }
}
