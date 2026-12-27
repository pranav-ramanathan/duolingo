"""Black-box checks using solid colors and isolated pixels, never app screenshots."""

import io
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from PIL import Image

SCRIPT = Path(__file__).with_name("compare.py")
SIZE = (1080, 2340)
PIXELS = SIZE[0] * SIZE[1]
BASE = (10, 20, 30, 255)


def fixture(*changes, size=SIZE, mode="RGBA"):
    image = Image.new(mode, size, BASE[: len(mode)])
    for point, color in changes:
        image.putpixel(point, color)
    data = io.BytesIO()
    image.save(data, format="PNG", compress_level=1)
    return data.getvalue()


class ComparisonTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.blank = fixture()

    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.refs = root / "references"
        self.actual = root / "actual"
        self.out = root / "out"
        self.masks = root / "masks.json"
        self.refs.mkdir()
        self.actual.mkdir()
        self.add_pair("one.png")

    def add_pair(self, name):
        for directory in (self.refs, self.actual):
            (directory / name).write_bytes(self.blank)

    def run_cli(self, expected, *options):
        result = subprocess.run(
            [
                sys.executable,
                str(SCRIPT),
                "--references",
                str(self.refs),
                "--actual",
                str(self.actual),
                "--output",
                str(self.out),
                *options,
            ],
            capture_output=True,
            text=True,
            timeout=20,
        )
        self.assertEqual(result.returncode, expected, result.stdout + result.stderr)
        if expected == 2:
            self.assertIn("error:", result.stderr)
            self.assertNotIn("Traceback", result.stderr)
            self.assertFalse((self.out / "report.json").exists())
            return result.stderr
        return json.loads((self.out / "report.json").read_text())

    def test_exact_opaque_rgb_and_rgba(self):
        (self.refs / "one.png").write_bytes(fixture(mode="RGB"))
        report = self.run_cli(0)
        self.assertTrue(report["passed"])
        (screen,) = report["screens"]
        self.assertEqual(screen["total_pixels"], PIXELS)
        self.assertEqual(screen["compared_pixels"], PIXELS)
        self.assertEqual(screen["matching_pixels"], PIXELS)
        self.assertEqual(screen["masked_pixels"], 0)
        self.assertEqual(screen["different_pixels"], 0)
        self.assertEqual(screen["coverage"], 1.0)
        self.assertEqual(screen["absolute_error"], 0)
        self.assertIsNone(screen["diff_bounds_xywh"])
        with Image.open(self.out / screen["diff"]) as heatmap:
            self.assertEqual(heatmap.size, SIZE)
            self.assertIsNone(heatmap.getbbox())

    def test_one_channel_one_level_at_last_pixel_fails(self):
        pixel = (1079, 2339)
        (self.actual / "one.png").write_bytes(fixture((pixel, (11, 20, 30, 255))))
        report = self.run_cli(1)
        self.assertFalse(report["passed"])
        (screen,) = report["screens"]
        self.assertEqual(screen["different_pixels"], 1)
        self.assertEqual(screen["matching_pixels"], PIXELS - 1)
        self.assertEqual(screen["absolute_error"], 1)
        self.assertEqual(screen["max_channel_error"], 1)
        self.assertEqual(screen["mean_absolute_error"], 1 / (4 * PIXELS))
        self.assertEqual(screen["diff_bounds_xywh"], [1079, 2339, 1, 1])
        with Image.open(self.out / screen["diff"]) as heatmap:
            self.assertEqual(heatmap.size, SIZE)
            self.assertEqual(heatmap.getbbox(), (1079, 2339, 1080, 2340))
            self.assertEqual(heatmap.getpixel(pixel), (255, 1, 0))

    def test_multiple_screens_include_alpha_and_hidden_rgb(self):
        self.add_pair("two.png")
        (self.refs / "one.png").write_bytes(fixture(((0, 0), (0, 0, 0, 0))))
        (self.actual / "one.png").write_bytes(
            fixture(
                ((0, 0), (3, 4, 5, 0)),
                ((7, 6), (10, 20, 30, 0)),
            )
        )
        report = self.run_cli(1)
        first, second = report["screens"]
        self.assertEqual([first["name"], second["name"]], ["one.png", "two.png"])
        self.assertFalse(first["passed"])
        self.assertTrue(second["passed"])
        self.assertEqual(first["diff_bounds_xywh"], [0, 0, 8, 7])
        self.assertTrue((self.out / second["diff"]).is_file())
        totals = report["summary"]
        self.assertEqual(totals["different_pixels"], 2)
        self.assertEqual(totals["matching_pixels"], 2 * PIXELS - 2)
        self.assertEqual(totals["absolute_error"], 267)
        self.assertEqual(totals["max_channel_error"], 255)
        self.assertEqual(totals["mean_absolute_error"], 267 / (8 * PIXELS))

    def test_opt_in_masks_overlap_once_and_apply_only_where_declared(self):
        self.add_pair("two.png")
        changes = [((1079, 0), (0, 0, 0, 0)), ((2, 2), (0, 0, 0, 0))]
        for name in ("one.png", "two.png"):
            (self.actual / name).write_bytes(fixture(*changes))
        regions = [[0, 1, 2, 2], [1, 2, 2, 1]]
        self.masks.write_text(json.dumps({"one.png": regions}))
        report = self.run_cli(1, "--mask-status-bar", "2", "--masks", str(self.masks))
        first, second = report["screens"]
        self.assertEqual(first["masked_regions_xywh"], [[0, 0, 1080, 2], *regions])
        self.assertTrue(first["passed"])
        self.assertEqual(first["masked_pixels"], 2163)
        self.assertEqual(first["matching_pixels"], PIXELS - 2163)
        self.assertEqual(first["coverage"], (PIXELS - 2163) / PIXELS)
        self.assertEqual(first["absolute_error"], 0)
        self.assertEqual(second["masked_pixels"], 2160)
        self.assertEqual(second["different_pixels"], 1)
        self.assertEqual(second["diff_bounds_xywh"], [2, 2, 1, 1])
        self.assertEqual(report["summary"]["compared_pixels"], 2 * PIXELS - 4323)
        self.assertEqual(report["summary"]["mean_absolute_error"], 315 / (4 * (2 * PIXELS - 4323)))
        with Image.open(self.out / first["diff"]) as heatmap:
            self.assertEqual(heatmap.getpixel((2, 2)), (39, 64, 94))
            self.assertEqual(heatmap.getpixel((3, 2)), (0, 0, 0))

    def test_mask_can_exclude_only_changed_pixel(self):
        (self.actual / "one.png").write_bytes(fixture(((0, 0), (0, 0, 0, 0))))
        self.assertFalse(self.run_cli(1)["passed"])
        report = self.run_cli(0, "--mask-status-bar", "1")
        self.assertTrue(report["passed"])
        self.assertEqual(report["summary"]["masked_pixels"], 1080)

    def test_missing_empty_and_unpaired_inputs(self):
        self.add_pair("extra.png")
        (self.actual / "extra.png").unlink()
        self.assertIn("extra.png", self.run_cli(2))
        (self.actual / "unexpected.png").write_bytes(self.blank)
        self.assertIn("unexpected.png", self.run_cli(2))
        for path in self.refs.iterdir():
            path.unlink()
        self.run_cli(2)
        self.refs.rmdir()
        self.run_cli(2)

    def test_dimensions_and_corrupt_inputs_fail_before_any_diff(self):
        self.add_pair("two.png")
        for bad_data in (
            fixture(size=(2340, 1080)),
            fixture(size=(1080, 2339)),
            b"not a PNG",
            self.blank[:100],
        ):
            for directory in (self.refs, self.actual):
                with self.subTest(directory=directory, length=len(bad_data)):
                    path = directory / "two.png"
                    path.write_bytes(bad_data)
                    self.assertIn("two.png", self.run_cli(2))
                    self.assertFalse(list(self.out.rglob("*.png")))
                    path.write_bytes(self.blank)

    def test_truncated_png_end_marker_is_rejected(self):
        (self.refs / "one.png").write_bytes(self.blank[:-4])
        self.assertIn("one.png", self.run_cli(2))

    def test_lossy_conversion_and_extra_frames_are_rejected(self):
        path = self.refs / "one.png"
        Image.new("I;16", SIZE, 512).save(path)
        self.assertIn("one.png", self.run_cli(2))
        Image.new("RGB", SIZE, "white").save(
            path, save_all=True, append_images=[Image.new("RGB", SIZE, "black")]
        )
        self.assertIn("one.png", self.run_cli(2))

    def test_output_must_be_distinct_from_inputs(self):
        self.out = self.refs
        self.run_cli(2)
        self.assertEqual((self.refs / "one.png").read_bytes(), self.blank)

    def test_invalid_mask_files(self):
        options = ("--masks", str(self.masks))
        self.run_cli(2, *options)
        for raw in (
            "{",
            "[]",
            "{}",
            '{"missing.png":[[1,1,1,1]]}',
            '{"one.png":[[1,1,1,1]],"one.png":[[2,2,2,2]]}',
        ):
            with self.subTest(raw=raw):
                self.masks.write_text(raw)
                self.run_cli(2, *options)

    def test_invalid_or_fully_masked_regions(self):
        for regions in (
            [],
            [0, 0, 1, 1],
            [[1, 1, 1]],
            [[False, 0, 1, 1]],
            [[1, 1, 1.5, 2]],
            [[-1, 0, 1, 1]],
            [[0, 0, 1, 0]],
            [[1079, 0, 2, 1]],
            [[0, 2339, 1, 2]],
            [[0, 0, 1080, 100], [0, 100, 1080, 2240]],
        ):
            with self.subTest(regions=regions):
                self.masks.write_text(json.dumps({"one.png": regions}))
                self.run_cli(2, "--masks", str(self.masks))
        self.masks.write_text('{"one.png":[[0,1,1080,2339]]}')
        self.run_cli(2, "--masks", str(self.masks), "--mask-status-bar", "1")

    def test_invalid_status_bar(self):
        for height in ("0", "-1", "2340", "1.5"):
            with self.subTest(height=height):
                self.run_cli(2, "--mask-status-bar", height)


if __name__ == "__main__":
    unittest.main()
