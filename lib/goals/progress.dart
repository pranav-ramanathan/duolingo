/// Local calendar windows, independent of the selected course. Construct each
/// date by its civil components so that a daylight-saving change cannot repeat
/// or skip a day.
class Activity {
  Activity.read(this.now, int Function(DateTime) xpOn) {
    DateTime day(int offset) => DateTime(now.year, now.month, now.day + offset);
    final monday = DateTime.monday - now.weekday;
    dailyXp = List.unmodifiable([
      for (var i = monday; i < monday + 7; i++)
        if (i <= 0) xpOn(day(i)) else null,
    ]);
    var previous = 0;
    for (var i = monday - 7; i < monday; i++) {
      previous += xpOn(day(i));
    }
    lastWeekXp = previous;
    var practiced = 0;
    for (var i = 1; i <= now.day; i++) {
      if (xpOn(DateTime(now.year, now.month, i)) > 0) practiced++;
    }
    monthDays = practiced;
    nextMonday = day(monday + 7);
  }

  static const monthTargets = [3, 7, 14, 21, 28];
  final DateTime now;
  late final List<int?> dailyXp;
  late final DateTime nextMonday;
  late final int lastWeekXp;
  late final int monthDays;
  late final int weekXp = dailyXp.fold(0, (sum, xp) => sum + (xp ?? 0));

  DateTime get tomorrow => DateTime(now.year, now.month, now.day + 1);
  DateTime get nextMonth => DateTime(now.year, now.month + 1);
  League get league => League.forXp(lastWeekXp);
  League get projectedLeague => League.forXp(weekXp);
  int get monthTarget => monthTargets.firstWhere(
    (days) => days > monthDays,
    orElse: () => monthTargets.last,
  );
}

enum League {
  bronze('Bronze', 0),
  silver('Silver', 60),
  gold('Gold', 120),
  sapphire('Sapphire', 200),
  emerald('Emerald', 320);

  const League(this.name, this.minimum);
  final String name;
  final int minimum;

  static League forXp(int xp) => values.lastWhere((tier) => tier.minimum <= xp);
  League? get next => this == emerald ? null : values[index + 1];
  int get target => next?.minimum ?? 500;

  /// Fixed offline scores. Winning ties keeps the advertised promotion target
  /// and the top three on the board in agreement, including after a restart.
  List<Standing> standings(int xp) {
    final scores = [
      target * 2,
      target * 3 ~/ 2,
      target,
      target * 2 ~/ 3,
      target ~/ 3,
      target ~/ 6,
    ];
    final rows = [
      for (final rival in Rival.values) Standing(scores[rival.index], rival),
    ];
    rows.insert(scores.takeWhile((score) => score > xp).length, Standing(xp));
    return rows;
  }
}

enum Rival {
  cat('Mochi'),
  rabbit('Clover'),
  penguin('Nori'),
  frog('Kiwi'),
  chick('Pip'),
  bear('Maple');

  const Rival(this.name);
  final String name;
}

class Standing {
  const Standing(this.xp, [this.rival]);
  final int xp;
  final Rival? rival;
  bool get isPlayer => rival == null;
}

String countdown(Duration remaining) {
  if (remaining.inDays > 0) {
    return '${remaining.inDays}d ${remaining.inHours % 24}h';
  }
  if (remaining.inHours > 0) {
    return '${remaining.inHours}h ${remaining.inMinutes % 60}m';
  }
  return remaining.inMinutes > 0 ? '${remaining.inMinutes}m' : '<1m';
}
