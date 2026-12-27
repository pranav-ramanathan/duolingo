# Offline Spanish speech recognition

Senda tries Android's on-device recognizer first. If the service or Spanish
language pack is unavailable before listening starts, Senda can use Vosk.
The fallback requires a foreground listening request, microphone permission
and audio focus. It stops on pause, cancellation or loss of focus. Denial,
silence and errors leave the learner free to retry or type.

The fallback captures up to 12 seconds of 16 kHz mono PCM in memory while
the model loads. The 20-second listening deadline includes setup. First use
extracts about 57.5 MiB to app-private storage excluded from backup. Later
requests reuse the extracted model. The app neither saves microphone audio
nor downloads the model at runtime.

## Build and cache

Follow the [Android setup](android-build.md) from the repository root.
Gradle resolves Vosk Android 0.3.75 and JNA 5.18.1 from Maven Central.
The `:app:prepareSpanishModel` task fetches the
[Spanish model archive](https://alphacephei.com/vosk/models/vosk-model-small-es-0.42.zip)
at build time and checks SHA-256
`09b239888f633ef2f0b4e09736e3d9936acfd810bc65d53fad45261762c6511f`
before packaging it. Keep the ZIP out of Git.

To seed a build without network access, restore the original archive at
`build/speech-model/vosk-model-small-es-0.42.zip` after any clean step.
Restore the usual Flutter, Gradle and test dependency caches too. Run
`(cd android && ./gradlew --offline :app:prepareSpanishModel)` to verify
the seed. A missing or incorrect archive fails offline. Online builds
replace a bad cache entry only after checking the new download.

## Test without a microphone

After bootstrap, run these commands from the repository root with JDK 21
and FFmpeg on `PATH`.

```sh
flutter test test/audio/speech_test.dart test/app/licenses_test.dart
(cd android && ./gradlew --max-workers=2 :app:testDebugUnitTest :app:verifyRecordedSpanish)
```

The optional recording task uses desktop Vosk 0.3.38 to exercise the same
model installer and decoder on 12 bundled clips, a pause and silence.
The desktop library and test entry point stay out of the APK. These checks
cannot establish microphone routing or native execution on Android hardware.
The [in-app notices](../assets/licenses/offline-speech.txt) include licenses
and sources for the Android libraries and model.
