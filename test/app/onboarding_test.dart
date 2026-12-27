import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/app/onboarding.dart';
import 'package:senda/core/model.dart';
import 'package:senda/ui/kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late LearningState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = await LearningState.load();
  });
  tearDown(() => state.dispose());

  for (final brightness in Brightness.values) {
    testWidgets('large text keeps setup usable in ${brightness.name} mode', (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 3
        ..physicalSize = const Size(1080, 2340)
        ..viewPadding = const FakeViewPadding(top: 72, bottom: 144)
        ..padding = const FakeViewPadding(top: 72, bottom: 144);
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          theme: sendaTheme(brightness),
          home: Onboarding(state: state),
        ),
      );

      final quick = find.text('TRY SPANISH');
      expect(tester.getBottomLeft(quick).dy, lessThan(732));
      await tester.tap(find.text('GET STARTED'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('30 XP a day'));
      await tester.tap(find.text('30 XP a day'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'Alex');
      tester.view
        ..padding = const FakeViewPadding(top: 72)
        ..viewInsets = const FakeViewPadding(bottom: 900);
      await tester.pumpAndSettle();
      final submit = find.text('START LEARNING');
      expect(tester.getBottomLeft(submit).dy, lessThan(480));
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(state.onboarded, isTrue);
      expect(state.goal, 30);
      expect(state.name, 'Alex');
    });
  }
}
