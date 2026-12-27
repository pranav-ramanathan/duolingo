# Compare Senda on the Galaxy S24 AVD

## Build both versions

Use the [Android signing setup](../../docs/android-build.md) and the same
Flutter version for both revisions. In each checkout, run

```sh
scripts/android-build release --perf
```

Keep the verified `build/qa/app-perf.apk` for local QA only. Record its commit
and SHA-256. The wrapper builds in a temporary project with
`--dart-define=SENDA_PERF=true`. It checks the signing certificate before
replacing the QA file. A regular `scripts/android-build release` leaves tracing
off. That build reads no trace clock and registers no trace listeners.

## Capture one trial

Only the QA tester drives the existing `Duolingo_Galaxy_S24` AVD. Use T3
Device tools and the session's bound controls for every interaction. Keep the
same portrait size, refresh rate, animation settings, sound, data and host
load. Avoid concurrent builds and screen recordings. Start with a dedicated
Spanish test profile on Learn, with the first lesson unlocked and unfinished.

1. Collect logs before opening the app. Retain only `flutter` lines with
   `SENDA_PERF` and `ActivityTaskManager` lines with
   `Displayed dev.pranavr.senda/.MainActivity`. Keep the order and full lines.
   A process-only log filter can miss the Android line.
2. With the app process stopped and data intact, open Senda. Wait for Learn
   to accept input. Confirm a new trace run beginning at sequence 1. Keep
   first install, onboarding and warm resumes out of the cold-start series.
3. Tap Quests, League, Talk, Practice, Profile, then Learn. Wait for each
   screen to settle, including the Talk catalogue. Tapping the selected tab
   does not count.
4. Tap **Start**, then **Start +15 XP**. Choose the correct first answer,
   tap **Check**, then **Continue**. Use Back and **End lesson** at the
   second prompt to keep progress unchanged.
5. On Learn, drag straight up at the center of the path from 70% to 30% of
   the screen height over 400 ms. Let the fling stop. Keep one gesture per
   trial so its frame distribution can be inspected separately.
6. Keep logging for at least two idle seconds after the last frame. Save one
   log per trial. Release builds can deliver frame timings about a second late.

Warm up each build once outside the sample. Alternate baseline and candidate
for at least five measured cold starts each. Use the same delay between
actions. Record the observed range across trials and any failed attempts.
Report an inconclusive result if the change is smaller than the variation.

For a **save** comparison, use a separate series. Replay the same completed
lesson on both sides, finish with the same correct answers and speech
opt-outs, and wait for the XP summary. Match starting progress on both sides.
Keep Practice's **Start +10 XP** and the course overview in separate trials
if comparing lesson entry points. They share the `lesson.open` label.

## Compare saved logs

The importer uses Python 3.9+ and [benchmark.py](benchmark.py). It reads
files or stdin and never interacts with the AVD. Put logs in the ignored
`verification/performance/out` directory. Run from the project root.

```sh
cd verification/performance
python3 -B trace.py out/before-01.log > out/trial.json
python3 -B trace.py out/before-*.log > out/before.json
python3 -B trace.py out/after-*.log > out/after.json
python3 -B benchmark.py report out/after.json --baseline out/before.json --sort p95
```

Check each trial for one Android display, one Dart first frame, one ready
frame, six distinct tab switches, one open, one check, one advance and one
`scroll.first_frame`. Check the save series separately for `lesson.complete`,
`model.save` and `storage.write`. The importer cannot detect an entirely
absent attempt. A missing Android line leaves Android startup unmeasured.

Report the sample count, failures, median and nearest-rank p95 in milliseconds.
For each gesture, use `scroll.build`, `scroll.raster` and `scroll.total` in
the single-trial report. The combined report weights longer gestures by
their frame counts. Compare `scroll.first_frame` across trials. Keep the
same tracing mode on both sides because writing records adds work.

## Timing boundaries

| Series | Interval |
| --- | --- |
| `startup.android.displayed` | Android's reported time to display the activity |
| `startup.dart.binding` | Dart entry through Flutter binding initialization |
| `startup.dart.first_frame`, `startup.dart.ready` | Dart entry to the first raster finish and to the first shell or onboarding raster finish |
| `model.load` | App loader through the returned learning state |
| `course.load`, `course.read`, `course.parse` | Spanish course load, asset string read, and JSON decoding plus validation |
| `storage.read`, `storage.open`, `storage.restore` | Profile read through restoration, preferences opening, and slot decoding before day refresh |
| `model.save`, `storage.write`, `storage.encode` | Queued save, active encoding through the preferences write, and encoding alone |
| `talk.read`, `talk.parse` | Scene asset read and parsing on first visit or retry |
| `tab.*`, `lesson.open`, `lesson.check`, `lesson.next` | Accepted action to raster finish of the first updated frame |
| `lesson.complete` | Final save through raster finish of the summary |
| `frame.*`, `scroll.*` | Engine build, raster and total durations for all frames or unique drag and fling update frames |
| `scroll.first_frame` | Drag start to raster finish of the first scroll update |

UI operations target the frame number captured after paint. The importer
uses its engine raster timestamp, independent of callback delivery time.
Course loading and preferences opening start concurrently. `storage.read`
includes any wait for the course before `storage.restore`. Use `storage.open`
to isolate preferences opening and avoid summing overlapping spans.

The first tab frame may show a loader. Opening a lesson ends before the
route returns. The stages overlap, so do not add their durations.

An unfinished operation, failed save, fallback, missing target or timeout
exits 1. The default `--timeout-ms 10000` covers a whole attempt, including
a complete scroll. Partial scrolls yield no scroll samples. Corrupt or
discontinuous records exit 2. Keep failed attempts in the report.

## Check without a device

```sh
python3 -B -m unittest discover -s verification/performance
flutter test --concurrency=1 test/perf
flutter test --concurrency=1 --dart-define=SENDA_PERF=true test/perf
```

Two Python tests use Dart when the SDK and resolved packages are available.
The widget test runs the app in both modes. Trace messages contain fixed
operation names, sequence numbers, frame data, times and failure flags.
They exclude learner names, answers, transcripts and exception text.
