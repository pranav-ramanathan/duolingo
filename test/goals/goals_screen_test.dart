import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:senda/goals/goals_screen.dart';
import 'package:senda/ui/kit.dart';

const _phrase = Phrase(
  id: 'es/0/0/0',
  target: 'Gracias',
  english: 'Thank you',
  tip: 'A polite response',
);
const _lesson = Lesson(id: 'es/0/0', title: 'Basics', items: [_phrase]);
const _course = Course(
  code: 'es',
  name: 'Spanish',
  locale: 'es',
  units: [
    CourseUnit(
      id: 'es/0',
      title: 'Greetings',
      guide: 'Say hello',
      lessons: [_lesson],
    ),
  ],
);

Future<void> _mount(
  WidgetTester tester,
  Widget screen, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
  bool disableAnimations = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 780);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: sendaTheme(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: disableAnimations,
          padding: const EdgeInsets.only(top: 24, bottom: 24),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: SafeArea(child: screen),
        bottomNavigationBar: const SizedBox(height: 102),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    final font = FontLoader('Nunito')
      ..addFont(rootBundle.load('assets/fonts/Nunito-Variable.ttf'));
    await font.load();
  });

  late DateTime now;
  late LearningState state;
  DateTime clock() => now;
  Future<void> lesson(int xp) =>
      state.complete(_lesson, correct: {_phrase.id}, missed: {}, xp: xp);
  QuestsScreen quests() => QuestsScreen(state: state, now: clock);
  LeagueScreen league() => LeagueScreen(state: state, now: clock);
  Finder reward(String id) => find.byKey(ValueKey('reward-$id'));

  void start() {
    now = DateTime(2026, 12, 27, 14);
    state = LearningState.inMemory(courses: [_course], now: clock);
    addTearDown(state.dispose);
  }

  testWidgets('locked chests explain the task and cannot pay out', (
    tester,
  ) async {
    start();
    await _mount(tester, quests());
    expect(find.text('December Quest'), findsOneWidget);
    expect(find.text('Daily Quests'), findsOneWidget);
    expect(find.text('0 / 30'), findsOneWidget);
    for (final quest in state.quests) {
      expect(find.text(quest.title).hitTestable(), findsOneWidget);
    }
    await _tap(tester, reward('xp'));
    expect(find.text('5 gems'), findsOneWidget);
    expect(find.text('CLAIM'), findsNothing);
    await _tap(tester, find.text('GOT IT'));
    expect(state.gems, 0);
    await _tap(tester, reward('goal'));
    expect(find.text('10 gems'), findsOneWidget);
    expect(find.text('CLAIM'), findsNothing);
    await _tap(tester, find.text('GOT IT'));
    expect(state.gems, 0);
  });

  testWidgets('claims are live, pay once, and reset the next day', (
    tester,
  ) async {
    start();
    await _mount(tester, quests());
    await lesson(20);
    await tester.pumpAndSettle();
    expect(find.text('20 / 30'), findsOneWidget);
    expect(find.text('CLAIM'), findsNWidgets(2)); // Goal and perfect.
    await lesson(15);
    await tester.pumpAndSettle();
    final balance = state.gems;
    for (final id in ['xp', 'lessons', 'perfect', 'goal']) {
      await _tap(tester, reward(id));
      final amount = id == 'goal' ? LearningState.goalReward : 5;
      expect(find.text('+$amount gems'), findsOneWidget);
      await _tap(tester, find.text('CONTINUE'));
    }
    expect(state.gems, balance + 15 + LearningState.goalReward);
    expect(state.quests.every((quest) => quest.claimed), isTrue);
    expect(state.goalClaimed, isTrue);
    expect(find.text('CLAIM'), findsNothing);
    await _tap(tester, reward('xp'));
    expect(find.text('Already claimed'), findsOneWidget);
    await _tap(tester, find.text('GOT IT'));
    expect(state.gems, balance + 15 + LearningState.goalReward);

    now = DateTime(2026, 12, 28);
    await state.refreshDay();
    await tester.pumpAndSettle();
    expect(find.text('0 / 30'), findsOneWidget);
    expect(state.quests.every((quest) => !quest.claimed), isTrue);
    expect(state.goalClaimed, isFalse);
    await lesson(20);
    await tester.pumpAndSettle();
    await _tap(tester, reward('goal'));
    expect(state.gems, balance + 15 + LearningState.goalReward * 2);
    await _tap(tester, find.text('CONTINUE'));
  });

  testWidgets('offline rankings and weekly details reflect earned XP', (
    tester,
  ) async {
    start();
    await _mount(tester, league());
    expect(find.text('Bronze League'), findsOneWidget);
    expect(find.text('Offline rivals'), findsOneWidget);
    final player = find.byKey(const ValueKey('standings-you'));
    expect(player.hitTestable(), findsOneWidget);
    expect(
      find.descendant(of: player, matching: find.text('7')),
      findsOneWidget,
    );
    await _tap(tester, find.text('Mochi'));
    expect(find.text('Offline rival'), findsOneWidget);
    await _tap(tester, find.text('GOT IT'));
    await lesson(50);
    await state.completeRoleplay('intro');
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: player, matching: find.text('3')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: player, matching: find.text('60 XP')),
      findsOneWidget,
    );
    await _tap(tester, player);
    expect(find.text('Your week'), findsOneWidget);
    expect(find.textContaining('Silver'), findsWidgets);
    await _tap(tester, find.text('GOT IT'));
    now = DateTime(2026, 12, 28);
    await state.refreshDay();
    await tester.pumpAndSettle();
    expect(find.text('Silver League'), findsOneWidget);
    expect(
      find.descendant(of: player, matching: find.text('0 XP')),
      findsOneWidget,
    );
  });

  testWidgets(
    'monthly badges count days with XP, weekly XP counts every session',
    (tester) async {
      start();
      for (final day in [22, 24, 27]) {
        now = DateTime(2026, 12, day);
        await lesson(10);
      }
      await lesson(5);
      await _mount(tester, quests());
      expect(find.text('3 / 7'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('monthly-progress')));
      expect(find.text('December badges'), findsOneWidget);
      await _tap(tester, find.text('GOT IT'));
      await _tap(tester, find.byKey(const ValueKey('weekly-progress')));
      expect(find.text('Your week'), findsOneWidget);
      expect(find.textContaining('35 XP'), findsWidgets);
      await _tap(tester, find.text('GOT IT'));
    },
  );

  testWidgets('dark, large text and reduced motion keep controls usable', (
    tester,
  ) async {
    start();
    await state.configure(name: 'A long name that wraps cleanly', goal: 50);
    await lesson(120);
    await _mount(
      tester,
      quests(),
      brightness: Brightness.dark,
      textScale: 2,
      disableAnimations: true,
    );
    await _tap(tester, reward('goal'));
    await _tap(tester, find.text('CONTINUE'));
    expect(state.gems, LearningState.goalReward);
    await _mount(
      tester,
      league(),
      brightness: Brightness.dark,
      textScale: 2,
      disableAnimations: true,
    );
    await _tap(tester, find.byTooltip('How leagues work'));
    await _tap(tester, find.text('GOT IT'));
    await _tap(tester, find.byKey(const ValueKey('standings-you')));
    await _tap(tester, find.text('GOT IT'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('rapid taps open one chest and pay once', (tester) async {
    start();
    await lesson(30);
    await _mount(tester, quests());
    final point = tester.getCenter(reward('xp'));
    final first = await tester.startGesture(point);
    final second = await tester.startGesture(point);
    await first.up();
    await second.up();
    await tester.pumpAndSettle();
    expect(state.gems, 5);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('+5 gems'), findsOneWidget);
    await _tap(tester, find.text('CONTINUE'));
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('the visible league rolls over at local midnight', (
    tester,
  ) async {
    start();
    now = DateTime(2026, 12, 27, 23, 59, 55);
    await lesson(60);
    await _mount(tester, league());
    expect(find.text('<1m'), findsOneWidget);
    expect(find.text('Bronze League'), findsOneWidget);
    now = DateTime(2026, 12, 28);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Silver League'), findsOneWidget);
    expect(find.text('7d 0h'), findsOneWidget);
    await _tap(tester, find.byTooltip('View XP history'));
    expect(find.text('60 XP last week'), findsOneWidget);
    expect(find.text('0 XP this week'), findsOneWidget);
    await _tap(tester, find.text('GOT IT'));
  });

  testWidgets('league and quest controls meet Android touch target sizes', (
    tester,
  ) async {
    start();
    await _mount(tester, league());
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await _mount(tester, quests());
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  });

  testWidgets('shield previews explain locked tiers without changing league', (
    tester,
  ) async {
    start();
    await lesson(25);
    await _mount(tester, league());
    await _tap(tester, find.bySemanticsLabel('Gold League, 120 XP'));
    expect(find.text('Gold League'), findsOneWidget);
    expect(find.textContaining('95 more XP'), findsOneWidget);
    await _tap(tester, find.text('GOT IT'));
    expect(find.text('Bronze League'), findsOneWidget);
    expect(state.xp, 25);
    expect(state.gems, 0);
  });

  testWidgets('highest league and final monthly badge have completed states', (
    tester,
  ) async {
    start();
    for (var day = 1; day <= 28; day++) {
      now = DateTime(2026, 12, day, 12);
      await lesson(day == 28 ? 500 : 50);
    }
    await _mount(tester, league());
    expect(find.text('Emerald League'), findsOneWidget);
    expect(find.text('PODIUM ZONE'), findsOneWidget);
    expect(find.text('PROMOTION ZONE'), findsNothing);
    await _mount(tester, quests());
    expect(find.text('All badges earned!'), findsOneWidget);
    expect(find.text('28 / 28'), findsOneWidget);
    expect(find.text('Emerald podium reached!'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('monthly-progress')));
    expect(find.bySemanticsLabel('Earned'), findsNWidgets(5));
    await _tap(tester, find.text('GOT IT'));
    expect(state.gems, 0);
  });
}
