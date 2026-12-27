# Spanish placement

Use `showPlacement` for an adaptive test during setup. For a later unit,
`showCheckpoint(context, state, targetUnit)` runs the test and applies only
a confirmed pass. Both helpers push the screen on the root navigator.
Unit indexes are zero-based across the course. The screen uses the same
12-unit sections as the path.

```dart
import 'package:senda/placement/placement_flow.dart';

final unit = await showPlacement(context, state);
if (!context.mounted || unit == null) return;
await state.configure(startingUnit: unit, onboarded: true);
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
