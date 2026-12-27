import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/library/episode.dart';
import 'package:senda/ui/kit.dart';

import 'fixtures.dart';

void main() {
  final source = File('assets/library/es.json').readAsStringSync();
  final data = Episode.parse(source);
  for (final type in ['story', 'radio']) {
    testWidgets('every bundled $type plays end-to-end at 200% text', (
      tester,
    ) async {
      final host = AudioHost(tester);
      final state = await openLibrary(
        tester,
        type: type,
        brightness: type == 'radio' ? Brightness.light : Brightness.dark,
        scale: 2,
        highContrast: true,
        bundle: LibraryBundle(source),
      );
      var spoken = 0;
      final episodes = data.where((e) => e.type == type);
      expect(episodes, hasLength(12));
      for (final (number, episode) in episodes.indexed) {
        expect(episode.questionCount, 3);
        await tapText(tester, episode.title);
        for (final (index, line) in episode.lines.indexed) {
          expect(host.requests[spoken]['text'], line.text);
          expect(host.requests[spoken]['locale'], 'es-ES');
          expect(
            find.text(line.text),
            type == 'story' ? findsOneWidget : findsNothing,
          );
          await host.complete(tester, spoken++);
          final question = line.question;
          if (question != null) {
            if (type == 'story') await tapText(tester, 'CONTINUE');
            expect(find.text(question.prompt), findsOneWidget);
            final choice = find.byType(AnswerOption).at(question.answer);
            await tester.ensureVisible(choice);
            await tester.pumpAndSettle();
            await tester.tap(choice);
            await tester.pumpAndSettle();
            await tapText(tester, 'CHECK');
            expect(find.text('Correct!'), findsOneWidget);
            expect(find.text(question.explanation), findsOneWidget);
          }
          if (index == episode.lines.length - 1) {
            await tapText(tester, 'FINISH');
          } else if (question != null || type == 'story') {
            await tapText(tester, 'CONTINUE');
          }
        }
        final count = episode.questionCount;
        expect(find.text('$count of $count correct'), findsOneWidget);
        expect(state.completedRoleplays, contains(episode.progressId));
        expect(state.todayXp, (number + 1) * Episode.xp);
        expect(state.completed, isEmpty);
        expect(tester.takeException(), isNull);
        await tapText(tester, 'DONE');
      }
      expect(state.completedRoleplays.length, episodes.length);
      expect(host.requests.length, spoken);
    });
  }
}
