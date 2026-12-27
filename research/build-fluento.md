# Fluento Android build verification

On December 27, 2026, [Fluento at `266d4b2`][revision] built a signed ARM64 debug APK. All 224 tracked files matched the checkout after the build. A separate test found incorrect feedback for four languages. No device or emulator ran the app. See [what Senda will reuse](README.md).

## Results

| Check | Result | Wall time |
| --- | --- | ---: |
| Offline pack generation and validation | Passed both checks | 0.55 s + 0.88 s |
| Font download and asset generation | 14 fonts, 5 sounds, launcher icons | 2.47 s + 4.43 s |
| Flutter dependencies and Dart code generation | 187 dependencies, generated Drift database | 13.13 s + 34.11 s |
| Strict Flutter analysis | No issues | 16.08 s |
| Selected upstream Flutter tests | 88 passed across 15 files | 34.56 s |
| First ARM64 debug build | Passed | 345.29 s |
| APK inspection and 16 KiB alignment | Passed | 0.69 s + 0.12 s |
| Additional check of all 300 lessons | Found 600 corrections that grading would reject | 7.03 s |

Android tools verified the v2 signature, package `com.fluento.fluento` version `1.1.0+2`, minimum API 24, and target API 36. Only ARM64 had `libflutter.so`. Archive checks found DEX and the Dart debug kernel. All 35 JSON, font, and sound files matched the build inputs byte for byte.

The APK measured 119,678,401 bytes. Its SHA-256 was `2a9056f0f4410979ef3575acf5df48d1acf194d84d2ebb6ad23bb776b116edda`. This identifies one debug build. Local signing keys and dependency resolution can change the result.

## Repeat the build and selected tests

The checkout lacks the Gradle wrapper scripts and JAR, `app_database.g.dart`, a lockfile, and some assets. The [upstream workflow][workflow] generates the missing files and copies the wrapper from a Flutter template. The original run prefetched the fonts, used isolated caches, and limited tests to loopback networking. Code generation warned about the analyzer library's Dart 3.11 support. Strict analysis still passed.

The run used Flutter 3.41.3, Dart 3.11.1, Python 3.11, JBR 21.0.7, Gradle 8.14, Android Gradle Plugin 8.11.1, and Kotlin 2.2.20 on macOS ARM64. The Android SDK supplied API 34 through 36, Build Tools 35.0.0, NDK 28.2.13676358, and CMake 3.22.1.

Start in a fresh checkout of [the pinned revision][revision] with a Python virtual environment active. Put the Android SDK Build Tools on `PATH`. Setup downloads fonts and dependencies. The `--offline-seed` flag applies only to course generation.

```sh
python3 -m pip install -r tools/content_pipeline/requirements.txt
python3 tools/content_pipeline/build_pack.py --pack-id core_en_ur_v1 --offline-seed
python3 tools/content_pipeline/validate_packs.py
python3 tools/ensure_assets.py
template="$(mktemp -d)/template_app"
flutter create --platforms=android --no-pub "$template"
cp "$template/android/gradlew" "$template/android/gradlew.bat" android/
cp "$template/android/gradle/wrapper/gradle-wrapper.jar" android/gradle/wrapper/
chmod +x android/gradlew
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze --no-pub --fatal-infos
flutter test --no-pub -j 1 -r expanded \
	test/core/database/bundled_pack_seed_test.dart test/core/database/app_database_test.dart \
	test/features/onboarding_and_home_test.dart test/features/lesson/all_12_exercises_test.dart \
	test/features/lesson/lesson_player_test.dart test/domain
flutter build apk --debug --target-platform android-arm64 --no-pub
apk=build/app/outputs/flutter-apk/app-debug.apk
apksigner verify --verbose "$apk"
aapt dump badging "$apk"
zipalign -c -P 16 4 "$apk"
git diff --exit-code HEAD
```

## Lesson flow and correction checks

The selected tests covered repeat imports, right-to-left onboarding, profile switching, and 12 exercise widgets. The [lesson player test][player] used an in-memory database, fake speech, and silent audio services. It checked mistake retries, session restoration, XP, and the next lesson unlock. The run covered neither a release build nor a cold restart.

The additional test seeded Drift from the generated pack and decoded 2,100 exercises. For each of the 150 translations into a learner's language, it compared `expectedAnswerDisplay()` with the localized accepted answers using [`matchesAcceptedAnswer`][matcher].

[Grading][grading] selects the learner's language. The [correction screen][feedback] uses the [first base answer][base], which was Urdu in all 150 cases. Urdu passed. Hindi, Arabic, Pashto, and Bengali each failed 150 times. Grading and feedback need to use the same language.

This independent check of the generated JSON reproduces the counts by exact text comparison. It skips the database and Dart's answer normalization.

```sh
python3 - <<'PY'
import json
from pathlib import Path

misses = dict.fromkeys(["ur", "hi", "ar", "ps", "bn"], 0)
translations = 0
root = Path("assets/content/packs/core_en_ur_v1/lessons")
for path in root.glob("*.json"):
	for lesson in json.loads(path.read_bytes())["lessons"]:
		for exercise in lesson["exercises"]:
			if exercise["type"] != "translate_to_native":
				continue
			translations += 1
			data = exercise["payload"]
			answer = data["accepted_answers"][0]
			for language in misses:
				misses[language] += answer not in data["accepted_answers_by_lang"][language]
assert translations == 150, translations
print(misses)
PY
```

## Other findings

- The [root license](https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/LICENSE) is MIT. The [pack manifest](https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/assets/content/packs/core_en_ur_v1/manifest.json#L26-L28) separately says `CC-BY-SA-4.0 / MIT`. The [attributions](https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/ATTRIBUTIONS.md) omit Fredoka. All 14 font files reference the Open Font License. No candidate assets or course data entered this project through this check.
- The pack contains 10 units, 50 skills, 300 lessons, 2,100 exercises, 1,400 vocabulary rows, 2,800 sentences, and 6 roleplays.
- In 19 of 150 matching exercises, at least one language repeats a translated label. Emoji distinguish the tiles visually. The [accessibility label](https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/features/lesson/presentation/exercises/match_pairs_exercise.dart#L271-L301) omits the emoji.
- The APK requests internet, camera, and microphone access. [Cloud speech defaults to enabled](https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/core/audio/audio_providers.dart#L25-L48). The tests did not contact a speech service.

[revision]: https://github.com/taezeem14/fluento-english-app/tree/266d4b286913f955dbdce413910bc422d9d421fa
[workflow]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/.github/workflows/build-apk.yml#L75-L103
[player]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/test/features/lesson/lesson_player_test.dart#L176-L340
[matcher]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/features/lesson/domain/exercise_models.dart#L755-L778
[grading]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/features/lesson/presentation/exercises/translate_to_native_exercise.dart#L29-L40
[feedback]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/features/lesson/presentation/lesson_player_screen.dart#L378-L385
[base]: https://github.com/taezeem14/fluento-english-app/blob/266d4b286913f955dbdce413910bc422d9d421fa/lib/features/lesson/domain/exercise_models.dart#L363-L405
