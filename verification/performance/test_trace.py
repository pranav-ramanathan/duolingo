"""Synthetic logcat contracts. No device, build or app launch."""

import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]


def log(*events, run=1000):
    return "".join(
        f"I/flutter ( 4401): SENDA_PERF {json.dumps(dict(run=run, seq=i, **event))}\n"
        for i, event in enumerate(events, 1)
    )


def start(name="lesson.check", kind="frame", t=1000):
    return {"op": name, "kind": kind, "t": t}


class TraceTests(unittest.TestCase):
    def command(self, script, *args, stdin="", status=0):
        result = subprocess.run(
            [sys.executable, "-B", HERE / script, *args], input=stdin,
            text=True, capture_output=True, timeout=10,
        )
        self.assertEqual(result.returncode, status, result.stderr)
        if status == 2:
            self.assertFalse(result.stdout)
            self.assertNotIn("Traceback", result.stderr)
            return result.stderr
        output = json.loads(result.stdout)
        self.assertEqual(output["ok"], status == 0)
        return output

    def trace(self, lines, *args, status=0):
        return self.command("trace.py", *args, stdin=lines, status=status)

    def test_exact_frame_in_late_batch_and_independent_android_startup(self):
        lines = log(
            start("startup.dart.first_frame"), {"end": 1, "t": 1000, "frame": -1},
            start("startup.dart.ready"), start(t=2100),
            {"end": 4, "t": 2200, "frame": 8},
            {"end": 3, "t": 4000, "frame": 9},
            {"frames": [[7, 1100, 700, 3100, 1100, 2100],
                        [8, 2400, 900, 4800, 1000, 2500],
                        [9, 4100, 800, 6200, 600, 2200]]},
        )
        lines += (
            "I/ActivityTaskManager( 602): Displayed dev.pranavr.senda/.MainActivity: +1s002ms\n"
            "12-25 10:01:11.100 11 12 I ActivityTaskManager: Displayed "
            "dev.pranavr.senda/.MainActivity for user 0: +231ms (total +1s331ms)\n"
            "I/ActivityManager(12): Displayed dev.pranavr.senda.other/.MainActivity: +1ms\n"
            "I/flutter (12): Displayed dev.pranavr.senda/.MainActivity: +4ms\n"
        )
        report = self.trace(lines)
        samples = {k: v["samples_ms"] for k, v in report["series"].items()}
        self.assertEqual(samples["startup.dart.first_frame"], [2.1])
        self.assertEqual(samples["startup.dart.ready"], [5.2])
        self.assertEqual(samples["lesson.check"], [2.7])
        self.assertEqual(samples["frame.build"], [0.9, 0.8, 0.7])
        self.assertEqual(samples["frame.raster"], [1.1, 1, 0.6])
        self.assertEqual(samples["frame.total"], [2.5, 2.2, 2.1])
        self.assertEqual(samples["startup.android.displayed"], [1002, 231])
        self.assertEqual(report["ranking"][0]["name"], "startup.android.displayed")

    def test_startup_ready_frame_before_first_reported_timing_resolves(self):
        lines = log(
            start("startup.dart.first_frame"), {"end": 1, "t": 1000, "frame": -1},
            start("startup.dart.ready"), {"end": 3, "t": 2100, "frame": 1},
            {"frames": [[2, 2400, 900, 4800, 1000, 2500]]},
        )
        report = self.trace(lines)
        samples = {k: v["samples_ms"] for k, v in report["series"].items()}
        self.assertEqual(samples["startup.dart.first_frame"], [3.8])
        self.assertEqual(samples["startup.dart.ready"], [3.8])

    def test_overlapping_spans_and_restarts_use_distinct_ids(self):
        lines = log(
            start("storage.read", "span"), start("storage.read", "span", 2000),
            {"end": 2, "t": 2500}, {"end": 1, "t": 7200},
        ) + log(start("storage.read", "span", 10000), {"end": 1, "t": 11000}, run=10000)
        lines = lines.replace("I/flutter ( 4401):", "12-25 10:01:11.100 11 12 I flutter :")
        series = self.trace(lines)["series"]
        self.assertEqual(series["storage.read"]["samples_ms"], [6.2, 1, 0.5])

    def test_timed_out_or_missing_frames_never_take_the_next_frame(self):
        lines = log(
            start(), {"end": 1, "t": 1500, "frame": 1},
            start(), {"end": 3, "t": 3000, "frame": 2},
            start(), {"end": 5, "t": 1500, "frame": 3},
            start(), {"end": 7, "t": 1500},
            start(), {"end": 9, "t": 1500, "failed": True},
            start(),
            {"frames": [[2, 2500, 500, 3500, 500, 1500],
                        [3, 4000, 500, 6001, 500, 2100]]},
        )
        series = self.trace(lines, "--timeout-ms", "5", status=1)["series"]
        self.assertEqual(series["lesson.check"]["samples_ms"], [])
        failures = series["lesson.check"]["failures"]
        self.assertEqual([f["error"] for f in failures], [
            "missing frame", "stale frame", "timeout", "missing frame",
            "operation failed", "unfinished trace",
        ])
        self.assertEqual(failures[-1]["trace"], "1000.11")
        self.assertTrue(series["frame.raster"]["failures"])

    def test_partial_and_empty_scroll_produce_no_fast_subset(self):
        lines = log(
            start("scroll", "scroll"),
            {"frames": [[12, 2500, 500, 3500, 500, 1500]]},
            {"scroll": 1, "targets": [12, 13]}, {"end": 1, "t": 3800},
            start("scroll", "scroll"), {"end": 5, "t": 4000},
        )
        series = self.trace(lines, status=1)["series"]
        for metric in ("first_frame", "build", "raster", "total"):
            record = series["scroll." + metric]
            self.assertEqual(record["samples_ms"], [])
            self.assertEqual(len(record["failures"]), 2)

    def test_report_round_trip_and_failure_suppresses_comparison(self):
        good = log(start("storage.write", "span"), {"end": 1, "t": 11000})
        bad = log(
            start("storage.write", "span"), {"end": 1, "t": 1200},
            start("storage.write", "span"), {"end": 3, "t": 11001},
        )
        with tempfile.TemporaryDirectory() as d:
            source, before, after = [Path(d) / name for name in ("log", "base", "after")]
            source.write_text(good, encoding="utf-8")
            before.write_text(json.dumps(self.trace("", source)), encoding="utf-8")
            failed = self.trace(bad, "--timeout-ms", "10", status=1)
            after.write_text(json.dumps(failed), encoding="utf-8")
            report = self.command("benchmark.py", "report", after, "--baseline", before, status=1)
            self.assertIsNone(report["ranking"][0]["delta"])
            self.assertEqual(failed["series"]["storage.write"]["samples_ms"], [0.2])

    def test_displayed_timeout_is_not_a_dart_sample(self):
        report = self.trace("Displayed dev.pranavr.senda/.MainActivity: +1m1s123ms\n", status=1)
        self.assertEqual(list(report["series"]), ["startup.android.displayed"])
        self.assertEqual(report["ranking"][0]["after"]["n"], 0)

    def test_bad_input_fails_closed_without_echoing_logcat(self):
        for text in (
            "no traces", "SENDA_PERF {private", log({"end": 1, "t": 1}),
            log(start()).replace('"seq": 1', '"seq": 2'),
            log(start(t=True)), log({"frames": [[1, 100, 4, 99, 3, 8]]}),
            log(start(), {"end": 1, "t": 999, "frame": 1}),
            log(start(), {"end": 1, "t": 1200}, {"end": 1, "t": 1300}),
            log(start("private.learner")), log(start("lesson.check", "span")),
        ):
            with self.subTest(text=text):
                self.assertNotIn("private", self.trace(text, status=2))

    def recorder(self, *args, status=0):
        if not shutil.which("dart") or not (ROOT / ".dart_tool/package_config.json").exists():
            self.skipTest("Dart SDK and resolved local packages required for recorder fixture")
        result = subprocess.run(
            ["dart", ROOT / "test/perf/recorder_fixture.dart", *args], cwd=ROOT,
            text=True, capture_output=True, check=True, timeout=30,
        )
        self.assertTrue(all(len(line) < 4000 for line in result.stdout.splitlines()))
        return self.trace(result.stdout, status=status)["series"]

    def test_dart_recorder_round_trip_including_batched_scroll(self):
        series = self.recorder()
        self.assertEqual(series["startup.dart.binding"]["samples_ms"], [0.4])
        self.assertEqual(series["startup.dart.first_frame"]["samples_ms"], [6])
        self.assertEqual(series["startup.dart.ready"]["samples_ms"], [26])
        self.assertEqual(series["lesson.check"]["samples_ms"], [8.2])
        self.assertEqual(series["storage.read"]["samples_ms"], [3.2])
        self.assertEqual(series["scroll.first_frame"]["samples_ms"], [9])
        self.assertEqual(series["scroll.raster"]["samples_ms"], [2.1] * 67)
        self.assertEqual(series["frame.build"]["samples_ms"], [1.5] * 101)

    def test_every_dart_operation_supports_failure_and_no_paint_stays_failed(self):
        series = self.recorder("--fail", status=1)
        for name, record in series.items():
            if name.startswith(("frame.", "scroll.")) or name in (
                "startup.dart.binding", "startup.dart.first_frame",
            ):
                continue
            self.assertFalse(record["samples_ms"])
            self.assertEqual(record["failures"][0]["error"], "operation failed")
        for name in ("lesson.check", "scroll.first_frame"):
            self.assertEqual(series[name]["failures"][-1]["error"], "unfinished trace")


if __name__ == "__main__":
    unittest.main()
