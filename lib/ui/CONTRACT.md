# Senda UI contract

Use `import 'package:senda/ui/kit.dart';` for the learning path and exercises.
The kit provides tactile controls for the 360 × 780 dp viewport.
All widgets support `const` constructors and an optional `Key? key`.

## Foundation

```dart
ThemeData sendaTheme(Brightness brightness)
InkColors.green  // #58CC02
InkColors.blue   // #1CB0F6
InkColors.purple // #CE82FF
InkColors.yellow // #FFC800
InkColors.red    // #FF4B4B
InkColors.orange // #FF9600
InkColors.text(context)
InkColors.muted(context)
InkColors.line(context)
InkColors.surface(context)
```

Pass both brightnesses to MaterialApp as theme and darkTheme. Nunito is
bundled. The theme uses 12/14/16/20/24/32 sp, with 700–900 for labels and headings.
The path uses 12.5/17 sp in its compact header and exercise choices use 18 sp.
On Flutter 3.35, pair a custom font weight with a matching variable axis,
for example `fontWeight: FontWeight.w800, fontVariations: [FontVariation.weight(800)]`.
Use 16 dp page gutters, 8–12 dp gaps and adaptive neutrals for both themes.

## Controls

```dart
ActionButton({required String label, required VoidCallback? onPressed,
  Color? color, bool outlined = false, Widget? leading, Key? key})
UnitHeader({required String title, required String subtitle, required Color color,
  required VoidCallback onGuide, Key? key})
LessonNode({required Widget child, required Color color, required VoidCallback? onTap,
  double progress = 0, bool current = false, bool locked = false, Key? key})
double pathOffset(int index, double availableWidth)
LessonProgress({required double progress, Key? key})
WordTile({required String label, required VoidCallback? onTap,
  bool selected = false, Key? key})
AnswerOption({required String label, required VoidCallback? onTap,
  bool selected = false, Widget? leading, Key? key})
```

| Component | Size and behavior at 1× text scale |
| --- | --- |
| ActionButton | Fills bounded width, ≥56 dp high, 4 dp lip. Defaults to green. Pass a short verb such as `Check`. Uppercase is automatic. |
| UnitHeader | Fills width, ≥70 dp high. Subtitle is the small unit identifier above the prominent title. The guidebook occupies the last 54 dp. Use 15 dp page insets to match the Android path. |
| LessonNode | Fixed 88 × 80 dp footprint. The 92 × 88 dp current ring paints 2 dp beyond the sides and 4 dp above and below. Leave this unclipped. Supply a 28–32 dp child and a meaningful semantics label on the child or enclosing Semantics. Locked always disables taps. |
| pathOffset | Logical offset from center in dp. Pass the full available lane width. Center and translate, negating for RTL. At 360 dp the offsets repeat 0, −42, −65, −42, 0, +42, +65, +42. |
| LessonProgress | Fills bounded width, 16 dp high. Both progress inputs use 0.0–1.0. |
| WordTile | Intrinsic width, ≥48 × 48 dp. Use in a Wrap with 8 dp spacing and runSpacing. |
| AnswerOption | Fills bounded width, ≥60 dp high. Optional leading icon or artwork. |

## Accessibility and checks

Pass null callbacks for disabled controls. The primary action goes flat and
gray. Disabled choices use muted ink, while selected answers retain their
blue highlight until the caller clears selection. Locked nodes ignore taps
even when given a callback. Text wraps and controls grow vertically.
Keep sentence case for words and answers, and avoid fixed-height wrappers or
additional tap handlers. Put full-width controls in Expanded when used in rows.

Pressing moves only the face, leaving the touch target stationary. Travel is
7 dp for nodes, 4 dp for main actions and the guidebook, and 3 dp for word
tiles and answers. Press and release take 70 and 110 ms. Reduced motion makes
both immediate. Tab shows a focus outline. Enter and Space activate once.

White Nunito 900 on standard green matches the Android reference. Its 2.09:1
contrast falls below the 4.5:1 text contrast target. When `MediaQuery.highContrast`
is enabled, filled actions, unit text and guidebook artwork switch to contrasting
ink (5.77:1 on green). Selected answers and outlines also gain stronger borders.

Run `flutter test --no-pub test/ui` to check the 360 × 780 dp layout, raster
geometry at 3×, both themes, high contrast, 200% text, keyboard activation,
screen-reader actions, disabled semantics, motion and RTL progress.
