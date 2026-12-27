import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'fixtures.dart';

class _FaultStore extends InMemorySharedPreferencesStore {
  _FaultStore() : super.empty();
  bool fail = false;

  @override
  Future<bool> setValue(String type, String key, Object value) async {
    if (fail) return false;
    return super.setValue(type, key, value);
  }
}

class _ControlledPreferences extends Fake implements SharedPreferences {
  final Map<String, String> _saved = {};
  final Map<String, String> _cache = {};
  Future<bool> Function()? beforeWrite;

  @override
  Object? get(String key) => _cache[key];

  @override
  Future<void> reload() async {
    _cache
      ..clear()
      ..addAll(_saved);
  }

  @override
  Future<bool> setString(String key, String value) async {
    // The real plugin publishes the cache entry before the platform replies.
    _cache[key] = value;
    if (await beforeWrite?.call() == false) return false;
    _saved[key] = value;
    return true;
  }
}

void main() {
  late _ControlledPreferences preferences;
  late CourseBundle bundle;

  setUp(() {
    preferences = _ControlledPreferences();
    bundle = CourseBundle();
  });

  Future<LearningState> open() async {
    final state = await LearningState.load(
      bundle: bundle,
      openPreferences: () async => preferences,
    );
    addTearDown(state.dispose);
    return state;
  }

  for (final failure in [1, 2]) {
    test(
      'resume finishes clearing recaps after write $failure fails',
      () async {
        final state = await open();
        await state.completeRoleplay(
          'Coffee to go',
          recap: RoleplayRecap(
            call: true,
            turns: [
              (reply: 0, retried: false, assisted: true, corrected: false),
            ],
          ),
        );
        await state.configure(sound: false);
        var writes = 0;
        preferences.beforeWrite = () async => ++writes != failure;
        await state.clearRoleplayRecaps();
        expect(state.saveFailed, isTrue);
        expect(state.roleplayRecaps, isEmpty);
        await state.refreshDay();
        expect(state.saveFailed, isFalse);
        for (final value in preferences._saved.values) {
          expect(value, isNot(contains('roleplayRecaps')));
        }
        final saved = await open();
        expect(saved.completedRoleplays, {'Coffee to go'});
        expect(saved.xp, 10);
      },
    );
  }

  test(
    'failed creation or selection leaves the previous learner active',
    () async {
      final first = await open();
      await first.configure(name: 'Ana');
      preferences.beforeWrite = () async => false;
      expect(await first.addLearner('Leo'), isFalse);
      expect(first.activeLearner, same(first));
      expect((await open()).learners, {0: 'Ana'});

      preferences.beforeWrite = null;
      expect(await first.addLearner('Leo'), isTrue);
      final leo = first.activeLearner;
      preferences.beforeWrite = () async =>
          throw PlatformException(code: 'full');
      expect(await leo.switchLearner(0), isFalse);
      expect(leo.activeLearner, same(leo));
      expect((await open()).name, 'Leo');
      await finish(leo);
      expect(leo.saveFailed, isTrue);
      expect(await leo.switchLearner(0), isFalse);
      expect(leo.xp, 10);
      preferences.beforeWrite = null;
      expect(await leo.switchLearner(0), isTrue);
      final restored = await open();
      expect(restored.name, 'Ana');
      expect(await restored.switchLearner(1), isTrue);
      expect(restored.activeLearner.xp, 10);
    },
  );

  test(
    'reopening during an interrupted switch keeps the last confirmed learner',
    () async {
      final first = await open();
      await first.configure(name: 'Ana', dark: true);
      await finish(first);
      await first.addLearner('Leo');
      final leo = first.activeLearner;
      await leo.completeRoleplay('Coffee to go');
      final started = Completer<void>();
      final release = Completer<bool>();
      preferences.beforeWrite = () {
        started.complete();
        return release.future;
      };
      final switching = leo.switchLearner(0);
      await started.future;
      final during = await open();
      expect(during.name, 'Leo');
      expect(during.dark, isFalse);
      expect(during.completedRoleplays, {'Coffee to go'});
      release.complete(false);
      expect(await switching, isFalse);
      expect((await open()).name, 'Leo');
      await preferences.reload();
      expect((await open()).name, 'Leo');
      preferences.beforeWrite = null;
      expect(await leo.switchLearner(0), isTrue);
      await preferences.reload();
      final confirmed = await open();
      expect(confirmed.name, 'Ana');
      expect(confirmed.dark, isTrue);
      expect(confirmed.completed, {'es/0/0'});
      expect(confirmed.completedRoleplays, isEmpty);
    },
  );

  test(
    'a switch waits for pending progress and retires old callbacks',
    () async {
      final first = await open();
      await first.configure(name: 'Ana');
      final started = Completer<void>();
      final release = Completer<bool>();
      preferences.beforeWrite = () {
        preferences.beforeWrite = null;
        started.complete();
        return release.future;
      };
      final pending = finish(first, xp: 30);
      await started.future;
      final switching = first.addLearner('Leo');
      expect(await first.addLearner('Other'), isFalse);
      expect((await open()).learners, {0: 'Ana'});
      release.complete(true);
      await pending;
      expect(await switching, isTrue);
      final leo = first.activeLearner;
      await first.completeRoleplay('late');
      expect(leo.xp, 0);
      expect(await leo.switchLearner(0), isTrue);
      await first.configure(name: 'Stale');
      await finish(first);
      expect(await first.claimGoal(), isFalse);
      expect(await first.switchLearner(1), isFalse);
      await first.refreshDay();
      final restored = await open();
      expect(restored.name, 'Ana');
      expect(restored.xp, 30);
      expect(restored.completedRoleplays, isEmpty);
      expect(restored.gems, 0);
    },
  );

  test(
    'a failed write stays playable and a resume retries the whole profile',
    () async {
      final state = await open();
      await finish(state);
      preferences.beforeWrite = () async => false;
      await finish(state);
      expect(state.saveFailed, isTrue);
      expect(state.xp, 20);
      expect((await open()).xp, 10);

      preferences.beforeWrite = () async =>
          throw PlatformException(code: 'unavailable');
      expect(await state.claimChest('es/0'), isTrue);
      expect(state.saveFailed, isTrue);
      expect(state.gems, 20);
      expect((await open()).gems, 0);

      preferences.beforeWrite = null;
      await state.refreshDay();
      expect(state.saveFailed, isFalse);
      final restored = await open();
      expect(restored.xp, 20);
      expect(restored.gems, 20);
      expect(await restored.claimChest('es/0'), isFalse);
    },
  );

  test(
    'a slow earlier write cannot overwrite later settings and lessons',
    () async {
      final state = await open();
      final started = Completer<void>();
      final release = Completer<bool>();
      preferences.beforeWrite = () {
        preferences.beforeWrite = null;
        started.complete();
        return release.future;
      };
      final first = finish(state);
      await started.future;
      final next = state.configure(name: 'Eva');
      final last = finish(state, xp: 15);
      await Future<void>.delayed(Duration.zero);
      expect((await open()).xp, 0);
      release.complete(true);
      await Future.wait([first, next, last]);
      final saved = await open();
      expect(saved.name, 'Eva');
      expect(saved.completed, {'es/0/0', 'es/0/1'});
      expect(saved.xp, 25);
    },
  );

  test(
    'unavailable preferences preserve the existing device profile',
    () async {
      final saved = await open();
      await saved.configure(name: 'Existing learner');
      await finish(saved);

      final session = await LearningState.load(
        bundle: bundle,
        openPreferences: () async =>
            throw PlatformException(code: 'unavailable'),
      );
      addTearDown(session.dispose);
      expect(session.saveFailed, isTrue);
      expect(await session.addLearner('Unavailable'), isFalse);
      await finish(session, xp: 15);
      expect(session.xp, 15);
      await session.refreshDay();
      expect(session.saveFailed, isTrue);
      final restored = await open();
      expect(restored.xp, 10);
      expect(restored.name, 'Existing learner');
    },
  );

  test(
    'refreshDay waits for an in-flight write and retries once if it fails',
    () async {
      final state = await open();
      await state.configure(name: 'Ana');
      final gate = Completer<bool>();
      final started = Completer<void>();
      preferences.beforeWrite = () {
        preferences.beforeWrite = null;
        started.complete();
        return gate.future;
      };
      final finishing = finish(state, xp: 15);
      await started.future;
      final refresh = state.refreshDay();
      gate.complete(false);
      await Future.wait([finishing, refresh]);
      expect(state.saveFailed, isFalse);
      expect((await open()).xp, 15);
    },
  );

  test(
    'same-process load reloads persisted SharedPreferences after a failed write',
    () async {
      SharedPreferences.setMockInitialValues({});
      final platform = _FaultStore();
      SharedPreferencesStorePlatform.instance = platform;
      final first = await LearningState.load(
        bundle: bundle,
        now: () => DateTime(2026, 3, 8),
      );
      addTearDown(first.dispose);
      await first.configure(name: 'Inés', onboarded: true);
      platform.fail = true;
      await finish(first, xp: 15);
      expect(first.saveFailed, isTrue);
      expect(first.xp, 15);

      platform.fail = false;
      final reloaded = await LearningState.load(
        bundle: bundle,
        now: () => DateTime(2026, 3, 8),
      );
      addTearDown(reloaded.dispose);
      expect(reloaded.name, 'Inés');
      expect(reloaded.xp, 0);
      expect(reloaded.completed, isEmpty);
      expect(reloaded.saveFailed, isFalse);
    },
  );
}
