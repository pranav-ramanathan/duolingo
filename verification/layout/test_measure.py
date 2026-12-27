"""Exercise the CLI with primitive shapes. No external images or network access."""

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from PIL import Image, ImageDraw

SCRIPT = Path(__file__).with_name("measure.py").resolve()
SIZE = (1080, 2340)
GRAY = (229, 229, 229)
GREEN = (88, 204, 11)


def path_fixture():
    image = Image.new("RGB", SIZE, "white")
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((45, 224, 1034, 431), radius=40, fill=GREEN)
    draw.ellipse((402, 1480, 678, 1750), outline=GRAY, width=21)
    for index, (left, top) in enumerate(
        [(442, 485), (316, 724), (245, 985), (316, 1246), (442, 1530)]
    ):
        bottom = top + (180 if index == 4 else 181)
        draw.ellipse((left, top, left + 196, bottom), fill=GRAY if index == 1 else GREEN)
    draw.rounded_rectangle((440, 1380, 650, 1518), 24, "white", GRAY, width=6)
    draw.rectangle((0, 1963, 1079, 1968), fill=GRAY)
    draw.rounded_rectangle((38, 2020, 172, 2154), 24, "#ddf4ff", "#84d8ff", width=6)
    # Solid squares have different content from the public icons but the same centers.
    for cx, cy in [
        (105.5, 2084.5),
        (278.5, 2088.5),
        (452, 2087),
        (625.5, 2090),
        (800, 2087.5),
        (974, 2088),
    ]:
        draw.rectangle((int(cx - 20), int(cy - 20), int(cx + 19.5), int(cy + 19.5)), fill="purple")
    return image


def matching_fixture():
    image = Image.new("RGB", SIZE, "white")
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((180, 156, 828, 200), 22, fill=GRAY)
    draw.rounded_rectangle((180, 156, 301, 200), 22, fill=GREEN)
    for top in range(608, 1801, 248):
        for left in (45, 574):
            draw.rounded_rectangle((left, top, left + 460, top + 202), 40, outline=GRAY, width=6)
    draw.rounded_rectangle((45, 2025, 1034, 2159), 40, fill=GRAY)
    return image


class LayoutTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.file = Path(directory.name) / "screen.png"

    def report(self, screen, code, image=None):
        if image is not None:
            image.save(self.file)
        result = subprocess.run(
            [sys.executable, "-B", str(SCRIPT), screen, str(self.file)],
            check=False,
            capture_output=True,
            text=True,
            cwd=self.file.parent,
        )
        self.assertEqual(result.returncode, code, result.stderr or result.stdout)
        if code == 2:
            self.assertFalse(result.stdout)
            self.assertIn("error:", result.stderr)
            self.assertNotIn("Traceback", result.stderr)
            return
        return json.loads(result.stdout)

    def test_equal_anchors_do_not_imply_equal_content(self):
        for screen, image in (("path", path_fixture()), ("matching", matching_fixture())):
            with self.subTest(screen=screen):
                report = self.report(screen, 0, image)
                self.assertEqual(report["scope"], "selected_anchors_only")
                self.assertEqual(report["status"], "no_anchor_deltas")
                self.assertNotEqual(report["input_sha256"], report["reference_sha256"])
                self.assertEqual(report["deltas"], {})
                self.assertEqual(report["unresolved"], {})

    def test_banner_position_size_and_color(self):
        image = path_fixture()
        draw = ImageDraw.Draw(image)
        draw.rectangle((45, 224, 1034, 431), fill="white")
        draw.rounded_rectangle((52, 223, 1020, 441), 32, fill=(89, 198, 2))
        result = self.report("path", 1, image)
        self.assertEqual(
            result["deltas"],
            {
                "banner": [
                    {"left": 7, "top": -1, "width": -21, "height": 11, "r": 1, "g": -6, "b": -9}
                ]
            },
        )

    def test_gray_button_size_and_offset(self):
        image = path_fixture()
        draw = ImageDraw.Draw(image)
        draw.rectangle((316, 724, 512, 905), fill="white")
        draw.ellipse((320, 720, 526, 891), fill=GRAY)
        result = self.report("path", 1, image)
        self.assertEqual(
            result["deltas"]["buttons"][1], {"diameter": 10, "height": -10, "cy": -9, "offset_x": 9}
        )

    def test_side_decoration_does_not_replace_the_fifth_disc(self):
        image = path_fixture()
        draw = ImageDraw.Draw(image)
        draw.rounded_rectangle((710, 805, 903, 979), 18, fill="orange")
        draw.rectangle((775, 850, 845, 935), fill="white")
        result = self.report("path", 0, image)
        self.assertEqual(result["observed"]["buttons"][-1]["cy"], 1620.5)

    def test_tab_position_selection_and_divider(self):
        image = path_fixture()
        draw = ImageDraw.Draw(image)
        draw.rectangle((0, 1963, 1079, 1968), fill="white")
        draw.rectangle((0, 1970, 1079, 1975), fill=GRAY)
        draw.rounded_rectangle((38, 2020, 172, 2154), 24, outline="white", width=8)
        draw.rounded_rectangle((211, 2020, 345, 2154), 24, outline="#84d8ff", width=6)
        draw.rectangle((400, 2050, 500, 2150), fill="white")
        draw.rectangle((431, 2070, 470, 2109), fill="orange")
        deltas = self.report("path", 1, image)["deltas"]
        self.assertEqual(deltas["tabs"][2], {"cx": -1, "cy": 3})
        self.assertEqual(deltas["selected_cell"][0]["slot"], 1)
        self.assertEqual(deltas["selected_cell"][0]["left"], 173)
        self.assertEqual(deltas["divider"][0]["top"], 7)

    def test_missing_anchors_do_not_shift_other_rows(self):
        image = path_fixture()
        draw = ImageDraw.Draw(image)
        for rect in [(0, 200, 1079, 440), (300, 700, 530, 915), (0, 2000, 180, 2170)]:
            draw.rectangle(rect, fill="white")
        result = self.report("path", 3, image)
        self.assertEqual(result["status"], "incomplete")
        self.assertEqual(
            result["unresolved"],
            {
                "banner": {"expected": 1, "found": 0},
                "buttons": {"expected": 5, "found": 4},
                "tabs": {"expected": 6, "found": 5},
                "selected_cell": {"expected": 1, "found": 0},
            },
        )
        self.assertNotIn("buttons", result["deltas"])
        self.assertEqual(len(result["observed"]["buttons"]), 4)

    def test_missing_tile_preserves_independent_deltas(self):
        image = matching_fixture()
        draw = ImageDraw.Draw(image)
        draw.rectangle((0, 850, 515, 1070), fill="white")
        draw.rectangle((570, 1100, 1079, 1310), fill="white")
        draw.rounded_rectangle((575, 1107, 1033, 1313), 40, outline=GRAY, width=6)
        draw.rounded_rectangle((45, 2025, 1034, 2159), 40, fill=(226, 227, 228))
        result = self.report("matching", 3, image)
        self.assertEqual(result["unresolved"], {"left_tiles": {"expected": 5, "found": 4}})
        self.assertNotIn("left_tiles", result["deltas"])
        self.assertEqual(
            result["deltas"]["right_tiles"][2], {"left": 1, "top": 3, "width": -2, "height": 4}
        )
        self.assertEqual(result["deltas"]["check_button"][0]["b"], -1)

    def test_native_webp_keeps_the_entire_grid_displacement(self):
        image = Image.new("RGB", SIZE, "white")
        image.paste(matching_fixture(), (6, -19))
        self.file = self.file.with_suffix(".webp")
        image.save(self.file, lossless=True)
        result = self.report("matching", 1)
        self.assertEqual(result["status"], "differences")
        for group in ("progress_track", "left_tiles", "right_tiles", "check_button"):
            for delta in result["deltas"][group]:
                self.assertEqual((delta["left"], delta["top"]), (6, -19))
                self.assertEqual((delta["width"], delta["height"]), (0, 0))

    def test_extra_tile_makes_one_column_ambiguous(self):
        image = matching_fixture()
        ImageDraw.Draw(image).rounded_rectangle((45, 360, 505, 562), 40, outline=GRAY, width=6)
        result = self.report("matching", 3, image)
        self.assertEqual(result["unresolved"], {"left_tiles": {"expected": 5, "found": 6}})
        self.assertNotIn("left_tiles", result["deltas"])

    def test_blank_and_wrong_screen_are_incomplete(self):
        for screen, image in [
            ("path", Image.new("RGB", SIZE, "white")),
            ("matching", path_fixture()),
            ("path", matching_fixture()),
        ]:
            with self.subTest(screen=screen):
                result = self.report(screen, 3, image)
                self.assertEqual(set(result["unresolved"]), set(result["observed"]))

    def test_invalid_inputs(self):
        self.report("path", 2)  # Missing file
        self.file.write_bytes(b"invalid")
        self.report("path", 2)
        self.report("path", 2, Image.new("RGB", (540, 1170)))
        self.report("path", 2, Image.new("RGBA", SIZE, (0, 0, 0, 254)))
        self.report("path", 2, Image.new("I;16", SIZE))
        image = path_fixture()
        image.save(self.file, save_all=True, append_images=[matching_fixture()])
        self.report("path", 2)
        image.save(self.file)
        self.file.write_bytes(self.file.read_bytes()[:-1])
        self.report("path", 2)


if __name__ == "__main__":
    unittest.main()
