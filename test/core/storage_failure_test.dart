import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/core/model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

class _ControlledPreferences extends Fake implements SharedPreferences {
  final Map<String, String> _saved = {};
  Future<bool> Function()? beforeWrite;

  @override
  Object? get(String key) => _saved[key];

  @override
  Future<bool> setString(String key, String value) async {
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
      await finish(session, xp: 15);
      expect(session.xp, 15);
      await session.refreshDay();
      expect(session.saveFailed, isTrue);
      final restored = await open();
      expect(restored.xp, 10);
      expect(restored.name, 'Existing learner');
    },
  );
}
