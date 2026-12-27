import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

if __package__:
    from . import uncertainty
else:
    import uncertainty


class BootstrapTests(unittest.TestCase):
    def test_independent_draws_with_replacement(self):
        # Reusing the same indices for both runs would give [10, 10].
        baseline = [1, 2, 3, 4, 5]
        after = [11, 12, 13, 14, 15]
        result = uncertainty.bootstrap_median_delta(baseline, after, seed=17)
        self.assertEqual(result, (10, 7, 13))

    def test_unequal_sizes_and_even_median(self):
        baseline = [6, 2, 5, 1, 4, 3]
        after = [8, 10, 8, 11, 16]
        result = uncertainty.bootstrap_median_delta(baseline, after, seed=17)
        self.assertEqual(result[0], 6.5)
        self.assertLess(result[1], result[0])
        self.assertGreater(result[2], result[0])
        repeat = uncertainty.bootstrap_median_delta(baseline, after, seed=17)
        self.assertEqual(result, repeat)

    def test_minimum_on_both_sides(self):
        for n, m in [(4, 5), (5, 4), (0, 0)]:
            self.assertIsNone(uncertainty.bootstrap_median_delta([1] * n, [2] * m))


class ReportTests(unittest.TestCase):
    def test_no_usable_samples(self):
        failed = {"start": {"samples_ms": [], "failures": [{"error": "timeout"}]}}
        for run in ({}, failed):
            line, = uncertainty.comparison_lines(run, run)
            self.assertIn("inconclusive", line)

    def test_interval_crossing_or_touching_zero(self):
        baseline = {"start": {"samples_ms": [10] * 5}}
        for samples in ([9, 9, 10, 11, 11], [10, 10, 11, 11, 11], [10] * 5):
            after = {"start": {"samples_ms": samples}}
            line, = uncertainty.comparison_lines(baseline, after)
            self.assertIn("inconclusive", line)
            self.assertIn("95% interval", line)

    def test_missing_failed_and_short_runs(self):
        ok = {"samples_ms": [3] * 5}
        failed = {"samples_ms": [1] * 5, "failures": [{"error": "timeout"}]}
        baseline = {"old": ok, "a": failed, "b": ok, "short": ok}
        after = {"new": ok, "a": ok, "b": failed, "short": {"samples_ms": [1] * 4}}
        lines = list(uncertainty.comparison_lines(baseline, after))
        self.assertEqual(len(lines), 5)
        self.assertTrue(all("inconclusive" in line for line in lines))
        self.assertEqual(sum("trial failures" in line for line in lines), 2)
        self.assertIn("old: inconclusive (missing after run)", lines)
        self.assertIn("new: inconclusive (missing baseline run)", lines)
        self.assertTrue(any("at least 5" in line for line in lines))


class CommandTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.baseline = Path(temp.name) / "before.json"
        self.after = Path(temp.name) / "after.json"

    def cli(self, *args, status=0):
        result = subprocess.run(
            [sys.executable, "-B", uncertainty.__file__, self.baseline, self.after, *args],
            capture_output=True, text=True, timeout=10,
        )
        self.assertEqual(result.returncode, status, result.stderr)
        self.assertNotIn("Traceback", result.stderr)
        if status == 2:
            self.assertFalse(result.stdout)
            return result.stderr
        return result.stdout

    def write_run(self, path, series):
        path.write_text(json.dumps({"series": series}), encoding="utf-8")

    def test_loads_each_run_and_orders_by_baseline_median(self):
        self.write_run(self.baseline, {
            "a": {"samples_ms": [1] * 8 + [1000]},
            "z": {"samples_ms": [30] * 5, "warmups_ms": [1] * 6},
        })
        self.write_run(self.after, {"a": {"samples_ms": [20] * 5}, "z": {"samples_ms": [10] * 5}})
        report = self.cli("--seed", "23")
        self.assertIn("correlated", report)
        self.assertIn("cannot establish causality", report)
        self.assertIn("seed=23", report)
        first, second = report.splitlines()[-2:]
        self.assertTrue(first.startswith("z ") and first.endswith("faster"))
        self.assertIn("n=5/5", first)
        self.assertIn("delta -20 ms", first)
        self.assertTrue(second.startswith("a ") and second.endswith("slower"))
        self.assertIn("delta +19 ms", second)

    def test_trial_failures_keep_the_report_and_exit_one(self):
        ok = {"samples_ms": [10] * 5}
        failed = dict(ok, failures=[{"phase": "warmup", "error": "timeout"}])
        self.write_run(self.baseline, {"a": failed, "b": ok})
        self.write_run(self.after, {"a": ok, "b": ok})
        report = self.cli(status=1)
        self.assertIn("a (n=5/5): inconclusive (trial failures)", report)
        self.assertIn("b (n=5/5): delta +0 ms", report)

    def test_missing_or_malformed_input_is_a_usage_error(self):
        self.write_run(self.baseline, {"a": {"samples_ms": [1] * 5}})
        self.assertIn(str(self.after), self.cli(status=2))
        for data in (
            "{",
            '{"series":{"a":{"samples_ms":[2],"failures":[{}]}}}',
            '{"series":{"a":{"samples_ms":[-1]}}}',
            '{"series":{"a":{"samples_ms":[1],"samples_ms":[2]}}}',
        ):
            with self.subTest(data=data):
                self.after.write_text(data, encoding="utf-8")
                self.assertIn(str(self.after), self.cli(status=2))

    def test_overflow_cannot_report_a_speed_change(self):
        for count in (5, 6):
            with self.subTest(count=count):
                self.write_run(self.baseline, {"a": {"samples_ms": [1] * count}})
                self.write_run(self.after, {"a": {"samples_ms": [1e308] * count}})
                self.assertIn("overflow", self.cli(status=2))


if __name__ == "__main__":
    unittest.main()
