# Build Senda for Android

Senda uses the application ID `dev.pranavr.senda`. It targets Android API 36
and runs on API 24 or newer. The commands below build an APK on macOS or
Linux without an emulator or a connected device.

## Prepare a checkout

Use Python 3.9 or newer, Flutter 3.35.3 (Dart 3.9.2) on `PATH`, JDK 21 and
the Android SDK command-line tools. Set `JAVA_HOME` and `ANDROID_HOME` if
needed. On macOS the script can find JDK 21 with `/usr/libexec/java_home`
and uses `~/Library/Android/sdk` by default. The Linux SDK default is
`~/Android/Sdk`.

From the project root, run

```sh
scripts/android-build bootstrap
flutter analyze
flutter test
```

Bootstrap installs missing platform tools, API 36, Build Tools 35.0.0 and
NDK 27.0.12077973 through `cmdline-tools/latest/bin/sdkmanager`. Review
any SDK license prompts. It then runs `flutter pub get --enforce-lockfile`,
which generates the machine-specific `android/local.properties`. With an
existing SDK, Dart analysis and tests only need the locked packages.

Both APK commands include bootstrap. The first build downloads Gradle and
Android dependencies. The checked-in wrapper verifies the Gradle 8.12 binary
distribution with its [SHA-256 checksum](https://docs.gradle.org/current/userguide/gradle_wrapper.html#sec:verification).
No separate Gradle installation is needed.

## Debug

```sh
scripts/android-build debug
```

The output is `build/app/outputs/flutter-apk/app-debug.apk`. Android supplies
the debug signing key. Debug builds and IDE sync leave the release signing
configuration unloaded, even when signing files are present. Debug and
profile builds allow internet access for Flutter tooling. The release
manifest omits that permission and disables Android backup. Speech input
uses an optional microphone and requires runtime permission. Spanish
recognition prefers the on-device service and can use the bundled
[offline recognizer](offline-speech.md). The first Android build downloads
its verified model unless the build cache is already populated.

## Free Talk with Gemini Nano

The standard APK keeps API 24 support and uses Offline Tutor. To build for
a Galaxy S24 or another AICore device, enable the ML Kit Prompt SDK
(API 26 minimum) for that build. The first such build needs Google Maven
access to populate the Gradle cache.

```sh
ORG_GRADLE_PROJECT_sendaNano=true scripts/android-build debug
ORG_GRADLE_PROJECT_sendaNano=true scripts/android-build release
```

The release command uses the signing setup below. The Nano release manifest
removes the internet permission declared by DataTransport. To inspect the
packaged permissions, run `aapt dump permissions build/app/outputs/flutter-apk/app-release.apk`.

Free Talk checks model readiness once per session. Only an already available
model enables **On-device AI**. Senda never requests a model download.
The prompt includes the topic, level, opening, up to four recent exchanges
and the current message. If the model is unavailable, times out or returns
an invalid response, **Offline Tutor** handles that turn and the rest of
the session. Reopen Free Talk to check again.

## Release

For an update to an existing distribution, restore the original signing
directory from a secure backup before building. Android checks the
[signing identity](https://developer.android.com/studio/publish/app-signing)
when installing an update. Debug and release builds share the application
ID and use different keys.

Only for a new signing identity, run

```sh
scripts/android-build init-signing
```

This creates `~/.config/senda/release/senda.p12` and a random password in
`~/.config/senda/release/password`. The key alias is `senda`. Keep the
directories at mode `0700` and the files at `0600`. Back up both files
together in encrypted storage, outside the repository. Repeating the
command checks the existing pair and leaves it intact. An incomplete pair
requires restoration.

```sh
scripts/android-build release
```

The default release targets the Galaxy S24 emulator (`arm64-v8a`).
For a comparison APK that also supports `armeabi-v7a` and `x86_64`, run
`scripts/android-build release --universal`. Both commands produce one
`app-release.apk` at the same path and keep the build number from
`pubspec.yaml`. Copy the first APK before building the other. Debug builds
keep Flutter's default targets.

A direct Gradle or Flutter release build
fails the signing check. The script validates the private files, clears
inherited signing permission and sets `SENDA_SIGN_RELEASE` only for its
release build subprocess. Keep that flag out of shell profiles and IDE
settings. It carries no password. Gradle also requires a single release
task and rejects mixed or IDE requests. The release command disables
Gradle daemon reuse and configuration caching for that build.

The script uses
[`apksigner`](https://developer.android.com/tools/apksigner) to verify the
signature and checks that the certificate matches the Senda key. The
verified APK is `build/app/outputs/flutter-apk/app-release.apk`. Set the
version and increment the build number after `+` in `pubspec.yaml` for
each published update.

## Signed performance testing

For local QA, run `scripts/android-build release --perf`. It uses the same
signing checks and application ID in an isolated build. Only this command
enables `SENDA_PERF`. Keep `build/qa/app-perf.apk` out of distribution.
See [Compare Senda on the Galaxy S24 AVD](../verification/performance/TRACING.md)
for the manual flow and log importer.

## Test signing isolation

After bootstrap, run

```sh
python3 -B android/tests/test_signing.py -v
```

The tests use a temporary home with synthetic signing files. They check
the Gradle model for debug and IDE requests, exercise the standalone
signing check, and simulate the build script's external commands. They
do not build an APK, use a device or read the developer's release key.
