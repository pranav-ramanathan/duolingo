part of 'model.dart';

/// Only the position of the accepted Spanish reply and coaching flags can
/// cross the persistence boundary. Dictated and typed text stay in Talk.
typedef RecapTurn = ({int reply, bool retried, bool assisted, bool corrected});

@immutable
final class RoleplayRecap {
  RoleplayRecap({required this.call, required Iterable<RecapTurn> turns})
    : turns = List.unmodifiable(turns);

  final bool call;
  final List<RecapTurn> turns;
  int get firstTry => turns.where((turn) => !turn.retried).length;

  // The bundled scenes currently have up to six turns and 13 alternatives.
  static const _maxTurns = 8;
  bool get _valid =>
      turns.isNotEmpty &&
      turns.length <= _maxTurns &&
      turns.every((turn) => turn.reply >= 0 && turn.reply < 16);

  Map<String, Object> toJson() => {
    'call': call,
    'turns': [
      for (final turn in turns)
        [turn.reply, turn.retried, turn.assisted, turn.corrected],
    ],
  };

  // An optional damaged recap must never invalidate a paid completion.
  static RoleplayRecap? _restore(Object? value) {
    if (value case {
      'call': bool call,
      'turns': List items,
    } when items.length <= _maxTurns) {
      final turns = <RecapTurn>[];
      for (final item in items) {
        if (item case [
          int reply,
          bool retried,
          bool assisted,
          bool corrected,
        ]) {
          turns.add((
            reply: reply,
            retried: retried,
            assisted: assisted,
            corrected: corrected,
          ));
        } else {
          return null;
        }
      }
      return RoleplayRecap(call: call, turns: turns);
    }
    return null;
  }
}
