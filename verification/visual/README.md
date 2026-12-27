# Galaxy S24 screenshot comparison

Compare two local sets of **1080 × 2340** portrait PNGs. By default, a change of
one level in any RGBA channel of any of the 2,527,200 pixels fails the screen.
The comparator never resizes, crops, aligns, or updates references.

## Install and test

Run from the repository root with Python 3.12 or 3.13. Pillow is the only
dependency. If you already installed it for the [host checks](../README.md),
run just the last command in that environment.

```sh
python3.12 -m venv verification/visual/build/venv
source verification/visual/build/venv/bin/activate
python -m pip install -r verification/visual/requirements.txt
python -B -m unittest discover -s verification/visual
```

The tests generate solid-color images and isolated pixel changes in memory,
exercise the CLI in temporary directories, and require no device or screenshots.

## Compare a capture

Keep authorized references and captures local. Use separate directories with the
same nonempty set of PNG filenames, one per screen. Only top-level PNG files
are read. Matching is case sensitive. Use still PNGs with at most 8 bits per
channel. The comparator decodes to RGBA8, treating opaque RGB as alpha 255.
It compares decoded channel values, including RGB beneath transparent pixels.
PNG compression, timestamps and color profiles do not enter the comparison.

```sh
python verification/visual/compare.py \
  --references /path/to/local/references \
  --actual /path/to/local/captures \
  --output build/visual
```

| Exit | Meaning |
| --- | --- |
| 0 | All compared pixels match on every screen. |
| 1 | One or more pixels differ. All pairs have been compared. |
| 2 | Bad inputs, masks, dimensions, or an I/O error. See stderr. |

Read `build/visual/report.json` only on exit 0 or 1. It lists the current
screens and their relative heatmap paths. Reusing an output directory replaces
those files. Older files may remain from earlier runs, including after an
invalid invocation.

## Optional exclusions

Use `--mask-status-bar 72` to exclude the first 72 rows on **every** screen.
Measure the height in the capture before choosing it. The default excludes
nothing. To exclude regions from specific screens, add `--masks /path/to/masks.json`.
The JSON keys are exact filenames, with one or more rectangles per key.
For example, this masks a 120 × 48 region starting at (24, 12) on one screen.

```json
{
  "screen.png": [[24, 12, 120, 48]]
}
```

Rectangles use integer `[x, y, width, height]` in pixels from the top left.
The right and bottom edges are exclusive. Per-screen rectangles combine with
the optional status bar. Overlaps count once. Unknown or duplicate filenames,
empty or out-of-bounds regions, and excluding an entire screen are errors.

## Read the results

Each `diffs/<filename>.png` keeps the original resolution. Black means a match,
blue-gray means excluded, and red through yellow shows increasing error.
For a changed pixel the heatmap RGB is `[255, maximum channel error, 0]`.
`diff_bounds_xywh` is the smallest rectangle enclosing all changed pixels,
or `null` for a match.

The JSON includes per-screen metrics and totals across all screens.
`coverage` is compared pixels divided by total pixels. Matching and different
pixels sum to compared pixels. `different_fraction` uses only compared pixels.
`absolute_error` sums absolute differences over all compared RGBA channels.
`mean_absolute_error` divides that sum by four times the compared pixel count.
`max_channel_error` ranges from 0 to 255. The summary uses the combined pixel
counts, so a heavily masked screen has proportionally less weight.
