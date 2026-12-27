import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/fixtures.dart';

void main() {
  testWidgets('the release opt-in traces the app without learner text', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 3
      ..physicalSize = const Size(1080, 2340);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    // Use two prompts and one scene so both loads stay on the widget test clock.
    final scenes = jsonDecode(
      File('assets/conversations/es.json').readAsStringSync(),
    );
    final assets = {
      'assets/course/es.json': courseJson(),
      'assets/conversations/es.json': {
        'scenes': [scenes['scenes'].first],
      },
    };
    tester.binding.defaultBinaryMessenger.setMockMessageHandler(
      'flutter/assets',
      (data) async {
        final key = const StringCodec().decodeMessage(data);
        final asset = assets[key];
        return asset == null
            ? null
            : ByteData.sublistView(utf8.encode(jsonEncode(asset)));
      },
    );
    final events = <Map<String, dynamic>>[];
    final capture = ZoneSpecification(
      print: (_, parent, zone, line) {
        const tag = 'SENDA_PERF ';
        if (line.startsWith(tag)) {
          events.add(jsonDecode(line.substring(tag.length)));
        } else {
          parent.print(zone, line);
        }
      },
    );

    Future<void> advance() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
    }

    Future<void> tap(String text) async {
      await tester.tap(find.text(text).hitTestable());
      await advance();
    }

    await runZoned(() async {
      app.main();
      await advance();
      await tap('GET STARTED');
      await tester.enterText(find.byType(TextField), 'Private learner');
      await tap('START LEARNING');
      for (final tab in [
        'Learn',
        'Quests',
        'League',
        'Talk',
        'Practice',
        'Profile',
        'Learn',
      ]) {
        await tester.tap(find.byTooltip(tab));
        await advance();
      }
      await tap('START');
      await tap('START +15 XP');
      for (final answer in ['Coffee', 'Té']) {
        await tap(answer);
        await tap('CHECK');
        await tap('CONTINUE');
      }
      expect(find.text('100%'), findsOneWidget);
      await tap('CONTINUE');
      await tester.drag(find.byType(ListView).first, const Offset(0, -240));
      await advance();
      await tester.pumpWidget(const SizedBox.shrink());
    }, zoneSpecification: capture);

    if (!const bool.fromEnvironment('SENDA_PERF')) {
      expect(events, isEmpty);
      return;
    }
    final starts = events.where((e) => e.containsKey('op'));
    final names = starts.map((e) => e['op']);
    expect(
      names,
      containsAll([
        'startup.dart.binding',
        'startup.dart.first_frame',
        'startup.dart.ready',
        'model.load',
        'model.save',
        'course.load',
        'course.read',
        'course.parse',
        'storage.read',
        'storage.open',
        'storage.restore',
        'storage.encode',
        'storage.write',
        'talk.read',
        'talk.parse',
        'lesson.open',
        'lesson.check',
        'lesson.next',
        'lesson.complete',
        'scroll',
      ]),
    );
    final course = starts.singleWhere((event) => event['op'] == 'course.load');
    final courseEnd = events.singleWhere(
      (event) => event['end'] == course['seq'],
    );
    final open = starts.singleWhere((event) => event['op'] == 'storage.open');
    final restore = starts.singleWhere(
      (event) => event['op'] == 'storage.restore',
    );
    expect(open['seq'], lessThan(courseEnd['seq']));
    expect(restore['seq'], greaterThan(courseEnd['seq']));
    expect(names.where((name) => name.startsWith('tab.')), [
      'tab.quests',
      'tab.league',
      'tab.talk',
      'tab.practice',
      'tab.profile',
      'tab.learn',
    ]);
    expect(names.where((name) => name == 'lesson.check'), hasLength(2));
    expect(names.where((name) => name == 'model.save'), hasLength(2));
    expect(names.where((name) => name == 'storage.write'), hasLength(2));
    expect(events.where((e) => e['failed'] == true), isEmpty);
    expect(
      events.where((e) => e.containsKey('end')).map((e) => e['end']),
      unorderedEquals(starts.map((e) => e['seq'])),
    );
    expect(events.any((e) => e.containsKey('targets')), isTrue);
    for (final text in ['Private learner', 'Coffee', 'Té', 'Café']) {
      expect(jsonEncode(events), isNot(contains(text)));
    }
  });
}
