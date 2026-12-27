# Choosing an Android foundation for Senda

Build Senda as an independent Flutter app. [Fluento at `266d4b2`][fluento]
already connects a winding path to graded lessons and progress feedback.
Adapt its path calculation and four controls. Keep the [MIT notice][mit]
with the adapted code.

| Upstream source | Change for Senda |
| --- | --- |
| [Lesson node][node] | Show lesson progress on the ring and remove the continuous pulse. |
| [Unit header][header] | Let the banner grow when the learner increases text size. |
| [Progress bar][bar] | Respect reduced motion when the fill changes. |
| [Exercise card][card] | Reuse the word tiles and answer choices. Let the lesson grade each answer. |

The [path calculation][path] moves nodes sideways along a sine wave. Repeat
the pattern every eight rows, limit the offset on narrow screens, and mirror
it for right-to-left layouts.

## Why stop at the controls?

Fluento enables cloud speech by default. Its lesson pack has separate terms,
and its corrections can disagree with grading. Leave the upstream client,
dataset, and assets out of Senda. Write original courses and build Senda's
own local progress storage and offline audio.

## How the lesson flow was tested

The [Fluento build check](build-fluento.md) produced an ARM64 debug APK.
All 88 selected tests passed. A widget test used fake speech and an in-memory
database to check retries, lesson resume, XP, and access to the next lesson.
A separate check found 600 cases where grading would reject the suggested
answer across four languages. No device ran the app, so audio playback and
progress after a cold restart remain unverified.

## Alternatives

The [native Android review](android.md) favors maxwell1500's OpenLingo for
its lesson map and local progress. Its Kotlin curriculum and audio would
need replacement. The [Flutter review](flutter.md) also found Portulingo,
which supports checkpoints and signed-out use. It tries to initialize
Firebase at startup and checks for APK updates on the home screen.
Senda can omit both integrations.

[fluento]: https://github.com/taezeem14/fluento-english-app/tree/266d4b286913f955dbdce413910bc422d9d421fa
[mit]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/LICENSE
[node]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/design_system/components/lesson_node.dart
[header]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/design_system/components/unit_header.dart
[bar]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/design_system/components/progress_bar.dart
[card]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/design_system/components/exercise_card.dart
[path]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/features/home/presentation/home_path_screen.dart#L374-L393
