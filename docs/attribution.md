# Senda attribution

## Fluento learning controls

Senda adapts four Dart components and the path calculation from
[taezeem14/fluento-english-app](https://github.com/taezeem14/fluento-english-app)
at commit [`266d4b286913f955dbdce413910bc422d9d421fa`](https://github.com/taezeem14/fluento-english-app/commit/266d4b286913f955dbdce413910bc422d9d421fa).
Copyright (c) 2026 Muhammad Taezeem Tariq and Fluento Contributors.

The original [MIT license](https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/LICENSE)
is included unchanged as [assets/licenses/fluento.txt](../assets/licenses/fluento.txt).
Its SHA-256 is `7756616d13e96fc016c2c3f915d95b0a9171cd33e22742f2b3eb3e3c3e997f54`.

| Pinned upstream file | Senda implementation and changes |
| --- | --- |
| [lesson_node.dart](https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/design_system/components/lesson_node.dart) | [LessonNode](../lib/ui/src/lesson_node.dart) adapts the layered cap, pressed offset, locked palette and rounded progress arc. A shallow oval, caller-supplied glyph and changing progress replace the badge and continuous pulse. |
| [unit_header.dart](https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/design_system/components/unit_header.dart) | [UnitHeader](../lib/ui/src/unit_header.dart) keeps the raised banner, stacked type and independent guidebook action. The two-line layout can grow with text scaling. A drawn notebook fills the end segment. |
| [progress_bar.dart](https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/design_system/components/progress_bar.dart) | [LessonProgress](../lib/ui/src/progress_bar.dart) retains the clipped track, directional fractional fill, percentage semantics and gloss. The fill uses Senda colors, a 16 dp track and reduced-motion support. |
| [exercise_card.dart](https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/design_system/components/exercise_card.dart) | [WordTile and AnswerOption](../lib/ui/src/exercise_card.dart) adapt the bordered faces, selection state and word-bank sizing. The lesson owns grading. Choices accept leading artwork and adapt to light and dark backgrounds. |
| [home_path_screen.dart, lines 374–393](https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/features/home/presentation/home_path_screen.dart#L374-L393) | [pathOffset](../lib/ui/src/lesson_node.dart) adapts the sine translation to an eight-row cadence. The path starts left, pulls the intermediate steps inward and limits travel on narrow screens. Callers mirror it for RTL. |

The ports share [press and focus behavior](../lib/ui/src/depth_button.dart)
and [Senda theme tokens](../lib/ui/src/foundation.dart). The public entry
point is [kit.dart](../lib/ui/kit.dart). No other Fluento code, assets,
course data or services are included.

## Nunito

Copyright 2014 The Nunito Project Authors. The bundled upright variable
font is distributed under the [SIL Open Font License 1.1](../assets/fonts/OFL.txt).
See the [font provenance](../assets/fonts/README.md) for the pinned revision,
file names and checksums.

## Pronunciation

The [voice credits](../assets/licenses/voices.txt) document the synthesis
models and source recordings used for locally generated speech. The app
lists these credits under Senda voices when the file is bundled.

## Offline speech recognition

The [speech recognition notices](../assets/licenses/offline-speech.txt)
cover Vosk Android 0.3.75, the small Spanish model 0.42, Java Native Access
5.18.1 and native dependencies. The app lists these separately from the
pronunciation recordings. See [offline speech](offline-speech.md) for the
model source and verification steps.

## Senda artwork

Senda draws its original [fox in seven poses](../lib/art/fox.dart),
[icons and Spanish flag](../lib/art/icons.dart) in Dart.

## Visual references

The [Android store listing](https://play.google.com/store/apps/details?id=com.duolingo)
and [Duolingo's path overview](https://blog.duolingo.com/new-duolingo-home-screen-design/)
informed layout comparisons. Senda does not bundle these reference images.
