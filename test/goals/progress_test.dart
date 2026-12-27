import 'package:flutter_test/flutter_test.dart';
import 'package:senda/goals/progress.dart';

void main() {
  test('weekly XP crosses a month boundary but monthly days do not', () {
    final scores = {
      DateTime(2025, 12, 28): 60, // Previous Sunday.
      DateTime(2025, 12, 29): 10, // Monday.
      DateTime(2025, 12, 31): 20,
      DateTime(2026, 1, 1): 0, // A freeze is not a day of practice.
      DateTime(2026, 1, 2): 15,
      DateTime(2026, 1, 3): 50, // A date ahead of the clock must not count.
    };
    final history = Activity.read(
      DateTime(2026, 1, 2, 23, 59),
      (day) => scores[day] ?? 0,
    );

    expect(history.dailyXp, [10, 0, 20, 0, 15, null, null]);
    expect(history.weekXp, 45);
    expect(history.lastWeekXp, 60);
    expect(history.monthDays, 1);
    expect(history.tomorrow, DateTime(2026, 1, 3));
    expect(history.nextMonday, DateTime(2026, 1, 5));
    expect(history.nextMonth, DateTime(2026, 2));
  });

  test('a new Monday applies last week’s rewards and restarts the race', () {
    final scores = {DateTime(2026, 12, 21): 10, DateTime(2026, 12, 27): 110};
    Activity read(DateTime date) =>
        Activity.read(date, (day) => scores[day] ?? 0);
    final sunday = read(DateTime(2026, 12, 27, 23, 59));
    final monday = read(DateTime(2026, 12, 28));

    expect(sunday.league, League.bronze);
    expect(sunday.projectedLeague, League.gold);
    expect(monday.league, sunday.projectedLeague);
    expect(monday.weekXp, 0);
    expect(monday.monthDays, 2);
    expect(monday.nextMonday, DateTime(2027, 1, 4));
    expect(monday.nextMonth, DateTime(2027));
  });

  test('monthly milestones move forward after earning a badge', () {
    for (final (practiced, target) in [(0, 3), (3, 7), (13, 14), (29, 28)]) {
      final history = Activity.read(
        DateTime(2024, 2, 29),
        (day) => day.month == 2 && day.day <= practiced ? 10 : 0,
      );
      expect(history.monthDays, practiced);
      expect(history.monthTarget, target);
      expect(history.nextMonth, DateTime(2024, 3));
    }
  });

  test(
    'each promotion cutoff puts the learner in the top three, ties included',
    () {
      for (final tier in League.values) {
        for (final xp in [0, tier.target - 1, tier.target, tier.target * 3]) {
          final rows = tier.standings(xp);
          final rank = rows.indexWhere((row) => row.isPlayer) + 1;
          expect(rows.where((row) => row.isPlayer), hasLength(1));
          expect(
            rows.map((row) => row.xp),
            orderedEquals(
              rows.map((row) => row.xp).toList()
                ..sort((a, b) => b.compareTo(a)),
            ),
          );
          expect(rank <= 3, xp >= tier.target);
          if (xp == tier.target) {
            expect(rank, 3);
            expect(
              League.forXp(xp),
              League.values[(tier.index + 1).clamp(
                0,
                League.values.length - 1,
              )],
            );
          }
        }
      }
    },
  );

  test('a countdown never says zero minutes before the deadline', () {
    expect(countdown(const Duration(seconds: 1)), '<1m');
    expect(countdown(const Duration(minutes: 1)), '1m');
    expect(countdown(const Duration(hours: 2, minutes: 8)), '2h 8m');
    expect(countdown(const Duration(days: 4, hours: 9)), '4d 9h');
  });
}
