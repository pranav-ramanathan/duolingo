# OpenLingo on Apple silicon

**[OpenLingo 1.20.0 at `8f113971`](https://github.com/maxwell1500/OpenLingo/commit/8f113971faf67727b1c89c2cdcf2b3cb6779aaf9) passed all 44 focused JVM tests and built an unsigned debug APK.** Checked 2026-12-27 in an isolated checkout with no source changes.

| Gradle task in `duo-android` | Wall time | Evidence |
| --- | ---: | --- |
| `:app:testDebugUnitTest` | 112.90 s | Includes compilation and downloads. Seven JUnit XML reports confirmed 44 passes and zero skips, failures or errors. |
| `:app:assembleDebug` | 63.65 s | Reused compiled classes. The 194.34 MiB APK passed ZIP integrity checks and contained no signature. |
| `:app:testDebugUnitTest --offline --rerun` | 12.56 s | Gradle reused cached dependencies and reran all 44 tests. |

**Compatibility.** macOS 27.2.1 arm64, OpenJDK 21.0.11 targeting JVM 17, Gradle 9.6.0 and Android Gradle Plugin 9.4.0. Platform 36 with Build Tools 35.0.0 failed configuration. Adding Build Tools 36.0.0 to a temporary SDK fixed it. Timings exclude setup and dry runs.

**Reproduction.** I inspected the scripts and verified the Gradle wrapper JAR and distribution checksums. A temporary init script set `debug.signingConfig = null` in `androidComponents.finalizeDsl` and limited tests to one 384 MiB JVM. With those settings, this command in `duo-android` passed all 44 again in 14 seconds.

```sh
./gradlew --no-daemon --max-workers=2 --no-parallel --no-build-cache -Dorg.gradle.jvmargs=-Xmx1536m \
  -Pkotlin.compiler.execution.strategy=in-process :app:testDebugUnitTest --rerun \
  --tests AnswerGraderTest --tests ExerciseGraderTest --tests ExerciseQuizRulesTest \
  --tests ExerciseSessionTest --tests FsrsSchedulerTest --tests LessonUnlockTest --tests MatchPairsTest
```

**APK and limits.** `aapt2` confirmed minimum API 26, target 36 and no `INTERNET` permission. The 24,916 Ogg files occupied 173.64 MiB (89.35%). Gradle packaged `libandroidx.graphics.path.so` unstripped. No app or emulator ran. Offline lessons, audio playback, persistence after restart, lint and the full suite remain unverified.

**For Senda.** [Unlock optional practice alongside the next core lesson](https://github.com/maxwell1500/OpenLingo/blob/8f113971faf67727b1c89c2cdcf2b3cb6779aaf9/duo-android/app/src/main/java/com/openlingo/app/ui/screens/LessonMapScreen.kt#L78-L111). [Track missed checkpoint questions by ID](https://github.com/maxwell1500/OpenLingo/blob/8f113971faf67727b1c89c2cdcf2b3cb6779aaf9/duo-android/app/src/main/java/com/openlingo/app/ui/ExerciseSession.kt#L27-L34) so a successful retry preserves the first-attempt score. For a short course, bundle only the audio its lessons use.
