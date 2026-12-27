# Flutter apps for an offline Android lesson path

[Fluento][fl] is the closest Flutter match for Senda's lesson flow. Its [winding path][fl-path] opens [English lessons][fl-route] with [12 exercise types][fl-ex]. The [lesson controller][fl-controller] records completion and unlocks the next lesson. [Drift writes to SQLite][fl-db] on the device. A [widget test][fl-test] checks that a learner can resume, earn XP, and unlock the next lesson.

## What a full Fluento fork would require

The [Android release workflow][fl-build] uses [Flutter 3.41.3][fl-version] and Java 17. A fresh checkout lacks fonts, some lesson data, and the Gradle wrapper JAR. The workflow runs `tools/ensure_assets.py`, generates the pack with `--offline-seed`, restores the wrapper, and runs code generation.

The [speech provider][fl-tts] enables [cloud voices][fl-cloud] by default. A fully offline fork would need local audio and changes to the [online lesson generator][fl-gen], [cloud tutor][fl-tutor], and [remote dictionary][fl-dict]. The [asset credits][fl-credits] list separate terms for fonts and lesson sources. [Senda limits reuse to the learning controls and path calculation](README.md).

## Android evidence at each revision

This December 27, 2026 comparison covers public source and upstream builds. A [separate local check](build-fluento.md) built Fluento and ran selected tests. Neither review verified Galaxy S24 appearance or progress after a cold restart.

| Project and 2026 commit date | App license | Android evidence and test files | Fit and limitations |
| --- | --- | --- | --- |
| [Fluento `266d4b28`][fl] · Dec 8 | [MIT][fl-license] | [APK build and tests][fl-ci] · 26 | The [integration suite][fl-journey] uses an in-memory database and fake audio. |
| [Portulingo `dc491a52`][port] · Dec 27 | [MIT][port-license] | [v2.8.0 APK][port-apk] · 21 | [Checkpoints][port-home], [local preferences][port-store], and a [first-lesson unlock test][port-test]. [Startup attempts Firebase initialization][port-start] but allows signed-out use if it fails. The [home screen checks for APK updates][port-update]. [Release builds][port-build] need Android SDK 37 and a signing key. The [speech model][port-voice] uses CC BY-SA. |
| [GapLingo `53cc1ed6`][gap] · Dec 25 | [MIT][gap-license] | [APK build and tests][gap-ci] · 51 | [Drift saves sessions][gap-save] for [reading exercises][gap-lib]. A gated path would require a new screen. [Text licenses vary][gap-notice]. |
| [Stufe `3c061792`][stufe] · Dec 14 | [GPLv3][stufe-license] | [ARM64 APK build and tests][stufe-ci] · 101 | [Local study records][stufe-store] and [topic guides][stufe-topics]. The [speech recognizer][stufe-speech] retries without requiring on-device recognition. |
| [Language Duels `1061f803`][duels] · Sep 7 | [AGPL-3.0-only][duels-license] | [v1.0.3 APK][duels-apk] and [CI tests][duels-ci] · 18 | [Bundled lessons and Hive progress][duels-store] need no account. [Original content shares the code license][duels-terms]. The [lesson list][duels-list] lacks a winding path. |

The table counts Dart test files. Reproduce each count at the linked commit with `git ls-tree -r --name-only HEAD -- test integration_test | grep -c '_test\.dart$'`.

## Why the closer clones fell short

The review found no explicit app license in [ollinmagno][ollin] or [m0rp43us][morp]. [Galingo][gal-license] restricts commercial use. [Lunalingo's MIT license][luna-license] supplies no separate permission for the [Duolingo-labeled animations][luna-art]. [Word Wolf][wolf-license] calls a [server for lessons and saves][wolf-net]. [Varnamala][var-license] requires [Firebase at startup][var-start] and [separates artwork rights][var-art].

[fl]: https://github.com/taezeem14/fluento-english-app/tree/266d4b286913f955dbdce413910bc422d9d421fa
[fl-license]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/LICENSE
[fl-path]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/features/home/presentation/home_path_screen.dart#L237-L297
[fl-ex]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/features/lesson/presentation/exercises/exercise_dispatcher.dart#L46-L138
[fl-controller]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/features/lesson/presentation/lesson_controller.dart#L997-L1027
[fl-db]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/core/database/connection/connection_io.dart#L10-L24
[fl-test]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/test/features/lesson/lesson_player_test.dart#L176-L333
[fl-build]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/.github/workflows/build-apk.yml#L62-L102
[fl-version]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/.flutter-version
[fl-tts]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/core/audio/audio_providers.dart#L25-L48
[fl-cloud]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/core/audio/neural_tts_client.dart#L62-L70
[fl-gen]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/features/lesson/data/hybrid_lesson_generator.dart#L507-L571
[fl-tutor]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/features/tutor/data/ai_tutor_repository.dart#L467-L521
[fl-dict]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/features/translator/data/dictionary_and_translator_repository.dart#L305-L364
[fl-credits]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/ATTRIBUTIONS.md#L5-L27
[fl-ci]: https://github.com/taezeem14/fluento-english-app/actions/runs/48066321141
[fl-journey]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/integration_test/app_journey_test.dart#L53-L80
[fl-route]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/features/home/presentation/home_path_screen.dart#L396-L415
[port]: https://github.com/Aras1907/portulingo/tree/dc491a52ab2ea0855569497829471adbfd9b3f1f
[port-license]: https://github.com/Aras1907/portulingo/blob/dc491a52ab2ea0855569497829471adbfd9b3f1f/LICENSE
[port-apk]: https://github.com/Aras1907/portulingo/releases/tag/v2.8.0
[port-home]: https://github.com/Aras1907/portulingo/blob/dc491a52ab2ea0855569497829471adbfd9b3f1f/lib/screens/home.dart#L480-L510
[port-store]: https://github.com/Aras1907/portulingo/blob/dc491a52ab2ea0855569497829471adbfd9b3f1f/lib/state/app_state.dart#L179-L201
[port-test]: https://github.com/Aras1907/portulingo/blob/dc491a52ab2ea0855569497829471adbfd9b3f1f/test/lesson_flow_test.dart#L36-L100
[port-start]: https://github.com/Aras1907/portulingo/blob/dc491a52ab2ea0855569497829471adbfd9b3f1f/lib/main.dart#L40-L51
[port-update]: https://github.com/Aras1907/portulingo/blob/dc491a52ab2ea0855569497829471adbfd9b3f1f/lib/screens/home.dart#L58-L74
[port-build]: https://github.com/Aras1907/portulingo/blob/dc491a52ab2ea0855569497829471adbfd9b3f1f/android/app/build.gradle.kts#L19-L85
[port-voice]: https://github.com/Aras1907/portulingo/blob/dc491a52ab2ea0855569497829471adbfd9b3f1f/lib/licences.dart#L3-L7
[gap]: https://github.com/AntoninSlejska/gaplingo/tree/53cc1ed6f55f62454a43e0c6264048b4eb588bee
[gap-license]: https://github.com/AntoninSlejska/gaplingo/blob/53cc1ed6f55f62454a43e0c6264048b4eb588bee/LICENSE
[gap-ci]: https://github.com/AntoninSlejska/gaplingo/actions/runs/51765463363
[gap-save]: https://github.com/AntoninSlejska/gaplingo/blob/53cc1ed6f55f62454a43e0c6264048b4eb588bee/lib/core/database/app_database.dart#L1228-L1308
[gap-lib]: https://github.com/AntoninSlejska/gaplingo/blob/53cc1ed6f55f62454a43e0c6264048b4eb588bee/lib/features/library/presentation/library_screen.dart
[gap-notice]: https://github.com/AntoninSlejska/gaplingo/blob/53cc1ed6f55f62454a43e0c6264048b4eb588bee/NOTICE.md
[stufe]: https://github.com/YYN192/german/tree/3c061792dcd3ecea4ff62bf1738ac70a62cb147f
[stufe-license]: https://github.com/YYN192/german/blob/3c061792dcd3ecea4ff62bf1738ac70a62cb147f/LICENSE
[stufe-ci]: https://github.com/YYN192/german/actions/runs/50802501773
[stufe-store]: https://github.com/YYN192/german/blob/3c061792dcd3ecea4ff62bf1738ac70a62cb147f/lib/features/srs/data/study_repository_impl.dart#L99-L151
[stufe-topics]: https://github.com/YYN192/german/blob/3c061792dcd3ecea4ff62bf1738ac70a62cb147f/lib/features/learn/presentation/pages/topic_page.dart
[stufe-speech]: https://github.com/YYN192/german/blob/3c061792dcd3ecea4ff62bf1738ac70a62cb147f/lib/features/speech/data/speech_to_text_service.dart#L64-L78
[duels]: https://github.com/mgialousis/language_duels/tree/1061f80351e579b21ca7589d6b8ecfbeb1ddd63a
[duels-license]: https://github.com/mgialousis/language_duels/blob/1061f80351e579b21ca7589d6b8ecfbeb1ddd63a/LICENSE
[duels-apk]: https://github.com/mgialousis/language_duels/releases/tag/v1.0.3
[duels-ci]: https://github.com/mgialousis/language_duels/actions/runs/34131600315
[duels-store]: https://github.com/mgialousis/language_duels/blob/1061f80351e579b21ca7589d6b8ecfbeb1ddd63a/lib/data/repositories/grammar_repository.dart#L10-L79
[duels-terms]: https://github.com/mgialousis/language_duels/blob/1061f80351e579b21ca7589d6b8ecfbeb1ddd63a/README.md#L140-L153
[duels-list]: https://github.com/mgialousis/language_duels/blob/1061f80351e579b21ca7589d6b8ecfbeb1ddd63a/lib/features/grammar/lesson_list_screen.dart#L33-L68
[ollin]: https://github.com/ollinmagno/duolingo-flutter/tree/cb81d000e2ddbaf40973e9304a2c8e821c0d3dba
[morp]: https://github.com/m0rp43us/flutter-duolingo/tree/d63b7a8fbd03bfab2d10926c8216ac4224698f60
[gal-license]: https://github.com/Retselfernandez/Galingo/blob/cf3ebf46888439af8d422b59ea80c3d97b38a906/LICENSE
[luna-license]: https://github.com/alexeirojas87/Lunalingo/blob/b8433e20aa00528827c84e3e13327ad945192c7d/LICENSE
[luna-art]: https://github.com/alexeirojas87/Lunalingo/tree/b8433e20aa00528827c84e3e13327ad945192c7d/assets/rive
[wolf-license]: https://github.com/seyed0123/word-wolf/blob/18c8fb80572fa810c77c12e7081643a02228bcc4/LICENSE
[wolf-net]: https://github.com/seyed0123/word-wolf/blob/18c8fb80572fa810c77c12e7081643a02228bcc4/lib/lesson/lesson_page.dart#L30-L68
[var-license]: https://github.com/rshrc/Varnamala/blob/3f2815f14ac838599aae12353d438dcac674e191/LICENSE
[var-start]: https://github.com/rshrc/Varnamala/blob/3f2815f14ac838599aae12353d438dcac674e191/lib/main.dart#L22-L39
[var-art]: https://github.com/rshrc/Varnamala/blob/3f2815f14ac838599aae12353d438dcac674e191/README.md#L179
