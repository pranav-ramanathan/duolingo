"""Strict, native-resolution comparison of paired S24 portrait screenshots."""

import argparse
import json
import tempfile
from functools import reduce
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

WIDTH, HEIGHT = SIZE = (1080, 2340)
PIXELS = WIDTH * HEIGHT
PNG_END = b"\0\0\0\0IEND\xae\x42\x60\x82"


def png_names(directory):
    if not directory.is_dir():
        raise ValueError(f"missing screenshot directory: {directory}")
    names = {p.name for p in directory.iterdir() if p.suffix.lower() == ".png"}
    if not names:
        raise ValueError(f"no PNG screenshots in {directory}")
    return names


def validate_png(path):
    if not path.is_file():
        raise ValueError(f"expected a regular PNG file: {path}")
    try:
        with path.open("rb") as source, Image.open(source, formats=["PNG"]) as image:
            if image.size != SIZE:
                raise ValueError(f"expected {WIDTH}x{HEIGHT}, got {image.width}x{image.height}")
            if image.n_frames != 1:
                raise ValueError("expected one still frame")
            image.verify()
            # Pillow's verify() stops at the IEND header, before its checksum.
            source.seek(-len(PNG_END), 2)
            if source.read() != PNG_END:
                raise ValueError("missing or corrupt PNG end marker")
            # Pillow can silently downsample 16-bit truecolor during RGBA conversion.
            source.seek(24)  # IHDR bit depth
            if source.read(1) == b"\x10":
                raise ValueError("16-bit channels cannot be compared losslessly as RGBA8")
    except (OSError, SyntaxError, ValueError, Image.DecompressionBombError) as exc:
        raise ValueError(f"invalid PNG {path}: {exc}") from exc


def unique_keys(pairs):
    result = {}
    for name, regions in pairs:
        if name in result:
            raise ValueError(f"duplicate mask key: {name}")
        result[name] = regions
    return result


def read_masks(path, names, status_bar):
    common = []
    if status_bar is not None:
        if not 0 < status_bar < HEIGHT:
            raise ValueError(f"status bar must be 1 to {HEIGHT - 1} pixels high")
        common = [[0, 0, WIDTH, status_bar]]
    masks = {name: common for name in names}
    if path is None:
        return masks

    data = json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique_keys)
    if not isinstance(data, dict) or not data:
        raise ValueError("masks must be a nonempty object keyed by screenshot filename")
    for name, regions in data.items():
        if name not in names:
            raise ValueError(f"mask refers to unknown screenshot: {name}")
        if not isinstance(regions, list) or not regions:
            raise ValueError(f"{name}: expected a nonempty list of rectangles")
        for rect in regions:
            if not (
                isinstance(rect, list) and len(rect) == 4 and all(type(v) is int for v in rect)
            ):
                raise ValueError(f"{name}: expected integer [x, y, width, height], got {rect}")
            x, y, w, h = rect
            if not (0 <= x < x + w <= WIDTH and 0 <= y < y + h <= HEIGHT):
                raise ValueError(f"{name}: empty or out-of-bounds rectangle: {rect}")
        masks[name] = common + regions
        if mask_image(masks[name]).getextrema()[0] == 255:
            raise ValueError(f"{name}: masks exclude the entire screenshot")
    return masks


def mask_image(regions):
    mask = Image.new("L", SIZE)
    draw = ImageDraw.Draw(mask)
    for x, y, width, height in regions:
        # ImageDraw includes the far corner. Repainting overlaps counts them once.
        draw.rectangle((x, y, x + width - 1, y + height - 1), fill=255)
    return mask


def metrics(total, masked, different, error, maximum):
    compared = total - masked
    return {
        "total_pixels": total,
        "masked_pixels": masked,
        "compared_pixels": compared,
        "coverage": compared / total,
        "matching_pixels": compared - different,
        "different_pixels": different,
        "different_fraction": different / compared,
        "absolute_error": error,
        "mean_absolute_error": error / (4 * compared),
        "max_channel_error": maximum,
    }


def rgba(path):
    try:
        with Image.open(path, formats=["PNG"]) as image:
            return image.convert("RGBA")
    except OSError as exc:
        raise ValueError(f"could not decode {path}: {exc}") from exc


def compare_screen(reference, actual, regions, diff_path):
    delta = ImageChops.difference(rgba(reference), rgba(actual))
    mask = mask_image(regions) if regions else None
    masked = 0
    if mask is not None:
        masked = mask.histogram()[255]
        delta.paste((0, 0, 0, 0), mask=mask)

    # RGBA getbbox() alone normally checks just alpha. Count each changed pixel once.
    peak = reduce(ImageChops.lighter, delta.split())
    different = PIXELS - peak.histogram()[0]
    error = sum((i % 256) * count for i, count in enumerate(delta.histogram()))
    bounds = peak.getbbox()
    if bounds:
        left, top, right, bottom = bounds
        bounds = [left, top, right - left, bottom - top]

    # A one-level difference is bright red. Larger differences approach yellow.
    red = peak.point(lambda v: 255 if v else 0)
    heatmap = Image.merge("RGB", (red, peak, Image.new("L", SIZE)))
    if mask is not None:
        heatmap.paste((39, 64, 94), mask=mask)
    heatmap.save(diff_path, format="PNG")
    return {
        "name": reference.name,
        "passed": different == 0,
        "masked_regions_xywh": regions,
        "diff": f"diffs/{reference.name}",
        "diff_bounds_xywh": bounds,
        **metrics(PIXELS, masked, different, error, peak.getextrema()[1]),
    }


def compare(args):
    references, actual, output = args.references, args.actual, args.output
    names = png_names(references)
    candidates = png_names(actual)
    if names != candidates:
        raise ValueError(
            f"missing actual PNGs: {sorted(names - candidates)}; "
            f"unexpected actual PNGs: {sorted(candidates - names)}"
        )
    inputs = {references.resolve(), actual.resolve()}
    diffs = output / "diffs"
    if len(inputs) != 2 or output.resolve() in inputs or diffs.resolve() in inputs:
        raise ValueError("use separate reference, actual and output directories")
    if args.masks and args.masks.resolve() == (output / "report.json").resolve():
        raise ValueError("mask file would be overwritten by report.json")

    masks = read_masks(args.masks, names, args.mask_status_bar)
    for name in sorted(names):
        validate_png(references / name)
        validate_png(actual / name)

    # Stage until all pairs decode successfully. Keep only one full pair in memory.
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output) as temporary:
        stage = Path(temporary)
        screens = [
            compare_screen(references / name, actual / name, masks[name], stage / name)
            for name in sorted(names)
        ]
        summary = metrics(
            PIXELS * len(screens),
            sum(s["masked_pixels"] for s in screens),
            sum(s["different_pixels"] for s in screens),
            sum(s["absolute_error"] for s in screens),
            max(s["max_channel_error"] for s in screens),
        )
        report = {
            "passed": summary["different_pixels"] == 0,
            "width": WIDTH,
            "height": HEIGHT,
            "channels": "RGBA",
            "summary": summary,
            "screens": screens,
        }
        (stage / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
        diffs.mkdir(exist_ok=True)
        for name in names:
            (stage / name).replace(diffs / name)
        (stage / "report.json").replace(output / "report.json")
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--references", type=Path, required=True, help="reference PNG directory")
    parser.add_argument("--actual", type=Path, required=True, help="candidate PNG directory")
    parser.add_argument("--output", type=Path, required=True, help="report and diff directory")
    parser.add_argument(
        "--masks", type=Path, help="JSON file of per-screen [x, y, width, height] exclusions"
    )
    parser.add_argument(
        "--mask-status-bar", type=int, metavar="PX", help="exclude the top PX rows on all screens"
    )
    args = parser.parse_args()
    try:
        report = compare(args)
    except (OSError, ValueError, SyntaxError, Image.DecompressionBombError) as exc:
        parser.error(str(exc))
    for screen in report["screens"]:
        status = "PASS" if screen["passed"] else "FAIL"
        print(
            f"{status} {screen['name']}  {screen['different_pixels']}/{screen['compared_pixels']} "
            f"pixels differ, {screen['masked_pixels']} masked, max error {screen['max_channel_error']}"
        )
    print(f"Report: {args.output / 'report.json'}")
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
