# Spanish placement

Push the screen on the root navigator. Omit `targetUnit` for an adaptive
placement or pass the zero-based index of the requested unit for a checkpoint.

```dart
import 'package:senda/placement/placement_screen.dart';

final unit = await Navigator.of(context, rootNavigator: true).push<int>(
  MaterialPageRoute<int>(
    builder: (_) => PlacementScreen(state: state, targetUnit: targetUnit),
  ),
);
if (!context.mounted || unit == null) return;
```

Only an explicit confirmation returns an index. Zero is a valid result.
The caller owns saving the chosen starting unit and refreshing the path.
The screen only reads `state.course`. It never completes lessons, awards XP,
records mistakes or changes onboarding.

- Placement asks up to ten reading questions. It ends early after three
  unfamiliar opening phrases. The suggested unit is a conservative estimate
  for this course and says nothing about speaking or listening fluency.
- A jump requires four of five correct answers from earlier material. At
  least two questions cover the immediately preceding unit. Failure offers
  review, retry or dismissal. There is no fallback jump.
- Unit 1 has no prerequisites, so index 0 goes directly to confirmation.
  An invalid target or insufficient distinct material offers only a way back.

Run `flutter test --no-pub test/placement` for the scoring and screen tests.
The longer test paths use the bundled units when available and otherwise
split the same Spanish lessons into smaller units, preserving course order.
