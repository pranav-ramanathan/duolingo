"""Report selected native Android layout measurements. Never score pixel parity."""

import argparse
import hashlib
import io
import json
import re
from dataclasses import dataclass, replace
from pathlib import Path

from PIL import Image, ImageChops

SIZE = (1080, 2340)
BASELINES = Path(__file__).with_name("references.json")


def screenshot(path):
    if not path.is_file():
        raise ValueError(f"expected a regular file: {path}")
    raw = path.read_bytes()
    with Image.open(io.BytesIO(raw), formats=["PNG", "WEBP"]) as image:
        if image.size != SIZE or image.n_frames != 1:
            raise ValueError("expected one 1080x2340 portrait frame")
        if image.format == "PNG":
            if raw[24] == 16 or not raw.endswith(b"\0\0\0\0IEND\xae\x42\x60\x82"):
                raise ValueError("expected a complete PNG with at most 8 bits per channel")
        elif int.from_bytes(raw[4:8], "little") + 8 != len(raw):
            raise ValueError("invalid WebP length")
        image.verify()
    with Image.open(io.BytesIO(raw)) as image:
        rgba = image.convert("RGBA")
        if rgba.getchannel("A").getextrema()[0] != 255:
            raise ValueError("expected a fully opaque screenshot")
        return rgba.convert("RGB"), hashlib.sha256(raw).hexdigest()


@dataclass(eq=False)
class Box:
    left: int
    top: int
    right: int
    bottom: int
    area: int

    def include(self, other):
        self.left = min(self.left, other.left)
        self.top = min(self.top, other.top)
        self.right = max(self.right, other.right)
        self.bottom = max(self.bottom, other.bottom)
        self.area += other.area

    @property
    def width(self):
        return self.right - self.left

    @property
    def height(self):
        return self.bottom - self.top

    @property
    def density(self):
        return self.area / (self.width * self.height)

    def bounds(self):
        return {"left": self.left, "top": self.top, "width": self.width, "height": self.height}

    def center(self):
        return {"cx": (self.left + self.right) / 2, "cy": (self.top + self.bottom) / 2}

    def fill(self, image):
        region = image.crop((self.left, self.top, self.right, self.bottom))
        _, (r, g, b) = max(region.getcolors(region.width * region.height))
        return {"r": r, "g": g, "b": b}


def components(mask):
    """Join overlapping runs on adjacent rows. Ignore horizontal specks under 3 px."""
    pixels = mask.tobytes()
    previous = {}
    for y in range(mask.height):
        start = y * mask.width
        row = {}
        for run in re.finditer(b"\xff{3,}", pixels[start : start + mask.width]):
            x, end = run.span()
            touching = {box for (left, right), box in previous.items() if left < end and x < right}
            box = Box(x, y, end, y + 1, end - x)
            if touching:
                target = touching.pop()
                target.include(box)
                box = target
            # A new row may connect pieces that previously appeared separate.
            for old in touching:
                box.include(old)
                for runs in (previous, row):
                    for span, part in runs.items():
                        if part is old:
                            runs[span] = box
            row[x, end] = box
        yield from set(previous.values()) - set(row.values())
        previous = row
    yield from set(previous.values())


def divider_rows(ink):
    # A clipped disc can touch the separator, so measure uninterrupted rows.
    rows = ink.crop((0, 1750, ink.width, 2150)).tobytes()
    flags = bytes(
        rows[i : i + ink.width].count(255) >= 0.95 * ink.width
        for i in range(0, len(rows), ink.width)
    )
    return [
        {"top": 1750 + m.start(), "height": len(m[0])}
        for m in re.finditer(b"\x01+", flags)
        if len(m[0]) <= 24
    ]


def is_disc(box, mask):
    if not (
        120 <= box.width <= 290
        and 0.96 <= box.width / box.height <= 1.36
        and 0.42 <= box.density <= 0.87
    ):
        return False

    def filled(x, y):
        location = box.left + int(x * box.width), box.top + int(y * box.height)
        return mask.getpixel(location) != 0

    # Discs have empty corners and a solid rim. A callout can cover part of it.
    corners = sum(filled(x, y) for x in (0.07, 0.93) for y in (0.07, 0.93))
    rim = [
        (0.5, 0.1),
        (0.5, 0.9),
        (0.05, 0.5),
        (0.95, 0.5),
        (0.2, 0.2),
        (0.8, 0.2),
        (0.2, 0.8),
        (0.8, 0.8),
    ]
    return corners <= 1 and sum(filled(x, y) for x, y in rim) >= 6


def path_anchors(image, ink):
    r, g, b = image.split()
    high = ImageChops.lighter(r, ImageChops.lighter(g, b))
    low = ImageChops.darker(r, ImageChops.darker(g, b))
    chroma = ImageChops.subtract(high, low)
    saturated = chroma.point(lambda c: 255 if c >= 64 else 0)
    colors = sorted(components(saturated), key=lambda b: (b.top, b.left))
    neutral = ImageChops.multiply(ink, chroma.point(lambda c: 255 if c <= 30 else 0))
    banners = [
        b
        for b in colors
        if 75 < b.top < 500 and b.width >= 650 and 95 <= b.height <= 360 and b.density > 0.55
    ]
    dividers = divider_rows(ink)
    start = banners[0].bottom if len(banners) == 1 else 355
    end = dividers[0]["top"] if len(dividers) == 1 else 1950

    discs = [
        b
        for mask, shapes in [(saturated, colors), (neutral, components(neutral))]
        for b in shapes
        if start <= b.top and b.bottom <= end and is_disc(b, mask)
    ]
    discs.sort(key=lambda b: (b.top, b.left))
    buttons = [
        {
            "diameter": b.width,
            "height": b.height,
            "cy": b.center()["cy"],
            "offset_x": b.center()["cx"] - image.width / 2,
        }
        for b in discs[:5]
    ]

    tabs = [b for b in colors if end <= b.top and b.bottom <= 2240 and b.area >= 60]
    frames = [
        b
        for b in tabs
        if 100 <= b.width <= 190
        and 100 <= b.height <= 190
        and 0.85 <= b.width / b.height <= 1.15
        and b.density < 0.38
    ]
    icons = []
    for slot in range(6):
        # Include detached details within each of the six equal-width slots.
        parts = [b for b in tabs if b not in frames and b.center()["cx"] // 180 == slot]
        if parts:
            icon = replace(parts[0])
            for part in parts[1:]:
                icon.include(part)
            if 28 <= icon.width <= 155 and 28 <= icon.height <= 155:
                icons.append(icon.center())
    return {
        "banner": [b.bounds() | b.fill(image) for b in banners],
        "buttons": buttons,
        "divider": dividers,
        "tabs": icons,
        "selected_cell": [b.bounds() | {"slot": int(b.center()["cx"] // 180) + 1} for b in frames],
    }


def matching_anchors(image, ink):
    shapes = sorted(components(ink), key=lambda b: (b.top, b.left))
    tiles = [
        b
        for b in shapes
        if b.top >= 325
        and b.bottom <= 2090
        and 290 <= b.width <= 530
        and 95 <= b.height <= 330
        and 0.025 <= b.density <= 0.35
    ]
    return {
        "progress_track": [
            b.bounds()
            for b in shapes
            if 60 <= b.top <= 325
            and 350 <= b.width <= 900
            and 18 <= b.height <= 95
            and b.density > 0.60
        ],
        "left_tiles": [b.bounds() for b in tiles if b.center()["cx"] < 540],
        "right_tiles": [b.bounds() for b in tiles if b.center()["cx"] >= 540],
        "check_button": [
            b.bounds() | b.fill(image)
            for b in shapes
            if b.top >= 1750 and b.width >= 650 and 75 <= b.height <= 255 and b.density > 0.55
        ],
    }


def measure(screen, image):
    ink = image.convert("L").point(lambda p: 255 if p <= 241 else 0)
    return {"path": path_anchors, "matching": matching_anchors}[screen](image, ink)


def compare(screen, path):
    image, digest = screenshot(path)
    reference = json.loads(BASELINES.read_text(encoding="utf-8"))[screen]
    observed = measure(screen, image)
    deltas, unresolved = {}, {}
    for group, expected in reference["anchors"].items():
        found = observed[group]
        if len(found) != len(expected):
            # Never shift the remaining rows up after a missing button or tile.
            unresolved[group] = {"expected": len(expected), "found": len(found)}
            continue
        differences = [{k: a[k] - v for k, v in e.items()} for a, e in zip(found, expected)]
        if any(any(d.values()) for d in differences):
            deltas[group] = differences
    status = "incomplete" if unresolved else "differences" if deltas else "no_anchor_deltas"
    return {
        "screen": screen,
        "scope": "selected_anchors_only",
        "status": status,
        "input_sha256": digest,
        "reference_sha256": reference["sha256"],
        "observed": observed,
        "deltas": deltas,
        "unresolved": unresolved,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("screen", choices=("path", "matching"))
    parser.add_argument("image", type=Path, help="opaque 1080x2340 PNG or WebP")
    args = parser.parse_args()
    try:
        report = compare(args.screen, args.image)
    except (ValueError, OSError, SyntaxError, Image.DecompressionBombError) as exc:
        parser.error(str(exc))
    print(json.dumps(report, indent=2))
    return {"no_anchor_deltas": 0, "differences": 1, "incomplete": 3}[report["status"]]


if __name__ == "__main__":
    raise SystemExit(main())
