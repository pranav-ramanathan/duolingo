import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late DateTime now;
  final bundle = CourseBundle();
  final call = RoleplayRecap(
    call: true,
    turns: [(reply: 2, retried: true, assisted: false, corrected: true)],
  );
  final chat = RoleplayRecap(
    call: false,
    turns: [(reply: 1, retried: false, assisted: true, corrected: false)],
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    now = DateTime(2026, 6, 1);
  });

  Future<LearningState> open() async {
    await prefs.reload();
    final state = await LearningState.load(bundle: bundle, now: () => now);
    addTearDown(state.dispose);
    return state;
  }

  test(
    'switching and clearing isolate the same scene across restarts',
    () async {
      final first = await open();
      await first.completeRoleplay('Coffee to go', recap: call);
      expect(await first.addLearner('Ana'), isTrue);
      final second = first.activeLearner;
      addTearDown(second.dispose);
      expect(second.roleplayRecaps, isEmpty);
      await second.completeRoleplay('Coffee to go', recap: chat);
      await first.clearRoleplayRecaps();
      await second.clearRoleplayRecaps();
      final saved = await open();
      expect(saved.roleplayRecaps, isEmpty);
      expect(saved.xp, 10);
      expect(await saved.switchLearner(0), isTrue);
      addTearDown(saved.activeLearner.dispose);
      final restored = await open();
      expect(restored.roleplayRecaps['Coffee to go']!.turns, call.turns);
      expect(restored.xp, 10);
    },
  );

  test(
    'retries replace the last recap without more XP or streak days',
    () async {
      final state = await open();
      await state.completeRoleplay('Coffee to go', recap: call);
      await state.completeRoleplay('The book club', recap: chat);
      final second = await open();
      expect(second.roleplayRecaps['Coffee to go']!.call, isTrue);
      expect(second.roleplayRecaps['Coffee to go']!.turns, call.turns);
      now = DateTime(2026, 6, 2);
      await second.completeRoleplay('Coffee to go', recap: chat);
      final third = await open();
      expect(third.roleplayRecaps.keys, ['The book club', 'Coffee to go']);
      expect(third.roleplayRecaps['Coffee to go']!.call, isFalse);
      expect(third.roleplayRecaps['Coffee to go']!.turns, chat.turns);
      expect(third.xp, 20);
      expect(third.todayXp, 0);
      expect(third.streak, 1);
      expect(third.lessonsToday, 0);
    },
  );

  test(
    'legacy and library completions never acquire fabricated details',
    () async {
      final state = await open();
      await state.completeRoleplay('Coffee to go');
      await state.completeRoleplay('library/story', recap: chat);
      final saved = await open();
      expect(saved.completedRoleplays, {'Coffee to go', 'library/story'});
      expect(saved.roleplayRecaps, isEmpty);
      await saved.completeRoleplay('Coffee to go', recap: chat);
      expect((await open()).roleplayRecaps.keys, ['Coffee to go']);
      expect(saved.xp, 20);
    },
  );

  test(
    'clearing replaces both recovery slots but keeps rewards and progress',
    () async {
      final state = await open();
      await finish(state);
      await state.completeRoleplay('Coffee to go', recap: call);
      await state.completeRoleplay('The book club', recap: chat);
      await state.clearRoleplayRecaps();
      expect(state.roleplayRecaps, isEmpty);
      expect(prefs.getKeys(), hasLength(2));
      for (final key in prefs.getKeys()) {
        final data = jsonDecode(prefs.getString(key)!);
        expect(data['courses']['es']['roleplayRecaps'], isNull);
      }
      await prefs.remove('senda.progress.v1.1');
      final recovered = await open();
      expect(recovered.roleplayRecaps, isEmpty);
      expect(recovered.completedRoleplays, {'Coffee to go', 'The book club'});
      expect(recovered.completed, {'es/0/0'});
      expect(recovered.xp, 30);
      await recovered.completeRoleplay('Coffee to go', recap: chat);
      expect((await open()).xp, 30);
    },
  );

  test(
    'corrupt optional data cannot roll back rewards or inject text',
    () async {
      final state = await open();
      await state.completeRoleplay('Coffee to go', recap: chat);
      await state.completeRoleplay('The book club', recap: call);
      await state.completeRoleplay('library/story');
      final key = prefs.getKeys().singleWhere(
        (key) => jsonDecode(prefs.getString(key)!)['revision'] == 3,
      );
      final data = jsonDecode(prefs.getString(key)!);
      final recaps = data['courses']['es']['roleplayRecaps'] as Map;
      recaps['not completed'] = recaps['Coffee to go'];
      recaps['library/story'] = recaps['Coffee to go'];
      for (final bad in [
        null,
        'private words',
        {'call': true, 'turns': []},
        {
          'call': true,
          'turns': [
            ['private words', false, true, false],
          ],
        },
        {
          'call': true,
          'turns': [
            [-1, true, true, false],
          ],
        },
        {
          'call': true,
          'turns': [
            [1000, true, true, false],
          ],
        },
        {
          'call': true,
          'turns': List.filled(100, [0, false, false, false]),
        },
      ]) {
        recaps['The book club'] = bad;
        await prefs.setString(key, jsonEncode(data));
        final reopened = await open();
        expect(reopened.roleplayRecaps.keys, ['Coffee to go']);
        expect(reopened.xp, 30);
        expect(reopened.completedRoleplays, hasLength(3));
      }
      data['courses']['es']['roleplayRecaps'] = 'bad container';
      await prefs.setString(key, jsonEncode(data));
      final reopened = await open();
      expect(reopened.xp, 30);
      expect(reopened.roleplayRecaps, isEmpty);
    },
  );

  test('recap storage is bounded and belongs to only one learner', () async {
    final first = fresh(() => now);
    final second = fresh(() => now);
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    for (var i = 0; i < 40; i++) {
      await first.completeRoleplay('Scene $i', recap: call);
    }
    expect(first.roleplayRecaps, hasLength(36));
    expect(first.roleplayRecaps.keys.first, 'Scene 4');
    expect(first.completedRoleplays, hasLength(40));
    expect(second.roleplayRecaps, isEmpty);
    await second.completeRoleplay('Scene 39', recap: chat);
    await first.clearRoleplayRecaps();
    expect(second.roleplayRecaps['Scene 39']!.turns, chat.turns);
  });
}
