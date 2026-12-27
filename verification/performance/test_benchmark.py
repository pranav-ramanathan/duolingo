"""CLI contract tests. All app-like timings here are synthetic test inputs."""

import json
import os
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch


HERE = Path(__file__).resolve().parent


class BenchmarkTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(dir=HERE)
        self.addCleanup(temp.cleanup)
        self.directory = Path(temp.name)

    def fixture(self, filename, series):
        path = self.directory / filename
        path.write_text(json.dumps({"series": series}), encoding="utf-8")
        return path

    def cli(self, *args, status=0):
        result = subprocess.run(
            [sys.executable, "-B", HERE / "benchmark.py", *args],
            capture_output=True, text=True, timeout=10, cwd=self.directory,
        )
        self.assertEqual(result.returncode, status, result.stderr)
        if status == 2:
            self.assertFalse(result.stdout)
            self.assertNotIn("Traceback", result.stderr)
            return result.stderr
        return json.loads(result.stdout)

    def test_run_keeps_stdout_json_and_separates_warmups(self):
        data = self.cli("run", "--repeat", "3", "--warmup", "1", "host", "--",
                        sys.executable, "-c", "print('child output')")
        self.assertTrue(data["ok"])
        series = data["series"]["host"]
        self.assertEqual(len(series["samples_ms"]), 3)
        self.assertEqual(len(series["warmups_ms"]), 1)
        self.assertTrue(all(t >= 0 for t in series["samples_ms"]))
        self.assertEqual(data["ranking"][0]["after"]["n"], 3)
        path = self.directory / "run.json"
        path.write_text(json.dumps(data), encoding="utf-8")
        self.assertEqual(self.cli("report", path), data)

    def test_failed_attempts_are_kept_and_do_not_count_as_samples(self):
        data = self.cli("run", "--repeat", "2", "--warmup", "1", "broken", "--",
                        sys.executable, "-c", "raise SystemExit(7)", status=1)
        failures = data["series"]["broken"]["failures"]
        self.assertEqual([(f["phase"], f["attempt"]) for f in failures],
                         [("warmup", 1), ("sample", 1), ("sample", 2)])
        self.assertTrue(all(f["exit_code"] == 7 and f["elapsed_ms"] >= 0 for f in failures))
        self.assertIsNone(data["ranking"][0]["after"]["median_ms"])
        self.assertEqual(data["ranking"][0]["after"]["failures"], 3)

    def test_failed_warmup_survives_successful_measurements(self):
        script = """from pathlib import Path
marker = Path('started')
if not marker.exists():
    marker.touch()
    raise SystemExit(3)
"""
        data = self.cli("run", "--repeat", "2", "--warmup", "1", "partial", "--",
                        sys.executable, "-c", script, status=1)
        self.assertFalse(data["ok"])
        self.assertEqual(data["ranking"][0]["after"]["n"], 2)
        self.assertEqual(data["series"]["partial"]["failures"][0]["phase"], "warmup")

    def test_launch_error_and_timeout(self):
        for command in (["./no-such-program"], [sys.executable, "-c", "import time; time.sleep(1)"]):
            data = self.cli("run", "--repeat", "1", "--timeout", "0.05", "error", "--",
                            *command, status=1)
            self.assertTrue(data["series"]["error"]["failures"][0]["error"])

    def test_timeout_does_not_add_polling_sleeps(self):
        measure = runpy.run_path(str(HERE / "benchmark.py"))["measure"]
        command = [sys.executable, "-c", "import time; time.sleep(0.017)"]
        # Only the child should sleep. A wall-clock threshold would depend on CI load.
        with patch("time.sleep", side_effect=AssertionError("parent polled for exit")):
            record = measure(command, repeat=1, warmup=0, timeout=2)
        self.assertEqual(record["failures"], [])
        self.assertEqual(len(record["samples_ms"]), 1)

    def test_large_finite_timeout_allows_a_short_command(self):
        data = self.cli("run", "--repeat", "1", "--timeout", "1e10", "host", "--",
                        sys.executable, "-c", "pass")
        self.assertTrue(data["ok"])

    @unittest.skipUnless(os.name == "posix", "signal zero probes a PID on POSIX")
    def test_timeout_reaps_child_before_next_attempt(self):
        script = """import os, time
from pathlib import Path
pid = Path("warmup.pid")
if not pid.exists():
    pid.write_text(str(os.getpid()))
    time.sleep(3)
    pid.unlink()
    raise SystemExit("warmup was not killed")
try:
    os.kill(int(pid.read_text()), 0)
except ProcessLookupError:
    pass
else:
    raise SystemExit("warmup still running or unreaped")
"""
        data = self.cli("run", "--repeat", "1", "--warmup", "1", "--timeout", "0.5",
                        "host", "--", sys.executable, "-c", script, status=1)
        record = data["series"]["host"]
        failure, = record["failures"]
        self.assertEqual(failure["phase"], "warmup")
        self.assertEqual(failure["error"], "timed out after 0.5 s")
        self.assertEqual(len(record["samples_ms"]), 1)

    def test_longest_first_nearest_rank_and_merge(self):
        a = self.fixture("a.json", {"frame": {"samples_ms": list(range(20, 0, -1))},
                                   "storage": {"samples_ms": [10, 11]}})
        b = self.fixture("b.json", {"startup": {"samples_ms": [12]}})
        rows = self.cli("report", a, b)["ranking"]
        self.assertEqual([r["name"] for r in rows], ["startup", "frame", "storage"])
        self.assertEqual(rows[1]["after"], {"n": 20, "median_ms": 10.5, "p95_ms": 19, "failures": 0})
        self.assertEqual(self.cli("report", "--sort", "p95", a, b)["ranking"][0]["name"], "frame")
        self.cli("report", a, a, status=2)

    def test_compare_by_name_with_zero_and_missing_baselines(self):
        before = self.fixture("before.json", {"route": {"samples_ms": [10, 20, 40]},
                                             "zero": {"samples_ms": [0]},
                                             "removed": {"samples_ms": [5]}})
        after = self.fixture("after.json", {"new": {"samples_ms": [15]},
                                           "route": {"samples_ms": [5, 10, 60]},
                                           "zero": {"samples_ms": [1]}})
        rows = {r["name"]: r for r in self.cli("report", after, "--baseline", before)["ranking"]}
        self.assertEqual(rows["route"]["delta"], {"median_ms": -10, "median_pct": -50,
                                                  "p95_ms": 20, "p95_pct": 50})
        self.assertIsNone(rows["zero"]["delta"]["median_pct"])
        self.assertIsNone(rows["removed"]["after"])
        self.assertIsNone(rows["new"]["baseline"])
        self.assertIsNone(rows["new"]["delta"])

    def test_imported_failures_in_either_file_surface_and_prevent_deltas(self):
        failed = self.fixture("failed.json", {"route": {"samples_ms": [9],
                                                      "failures": [{"error": "interrupted"}]}})
        good = self.fixture("ok.json", {"route": {"samples_ms": [10]}})
        for a, b in [(failed, good), (good, failed)]:
            data = self.cli("report", a, "--baseline", b, status=1)
            self.assertIsNone(data["ranking"][0]["delta"])
            self.assertIn("interrupted", json.dumps(data))

    def test_reject_invalid_series_and_run_options(self):
        for invalid in ([], [True], [-1], ["8"], [None], [float("nan")], [float("inf")]):
            path = self.fixture("bad.json", {"x": {"samples_ms": invalid}})
            self.cli("report", path, status=2)
        for option, value in [("--repeat", "0"), ("--warmup", "-1"), ("--timeout", "nan")]:
            self.cli("run", option, value, "x", "--", sys.executable, "-V", status=2)

    def test_reject_ambiguous_or_invalid_failure_data(self):
        path = self.directory / "duplicate.json"
        path.write_text('{"series":{"a":{"samples_ms":[1],"failures":[{"error":"lost"}],'
                        '"failures":[]}}}', encoding="utf-8")
        self.assertIn("duplicate", self.cli("report", path, status=2))
        for bad in (None, {}, [{"error": ""}], ["broken"]):
            path = self.fixture("bad.json", {"a": {"samples_ms": [1], "failures": bad}})
            self.assertIn("failures", self.cli("report", path, status=2))


if __name__ == "__main__":
    unittest.main()
