# Android layout measurements

Measure a light-theme learning path or an unanswered matching exercise at
1080 × 2340. These checks cover selected shapes only. The public screenshots
use different app content, progress, and system bars. They cannot establish
full-frame parity. Use the [strict visual comparator](../visual/README.md)
for that comparison with equivalent content and state.

## Run locally

Use Python 3.12 and the Pillow pin from [the host checks](../README.md).
Run these commands from the repository root in that environment.

```sh
python -B verification/layout/measure.py path /tmp/learn.png
python -B verification/layout/measure.py matching /tmp/matching.png
python -B -m unittest discover -s verification/layout
```

Without a virtual environment, replace `python` with
`uv run --no-project --python 3.12 --with-requirements verification/visual/requirements.txt python`.
Use an opaque, single-frame PNG or WebP. The command reads the original frame
without resizing, cropping to fit, or aligning it to the reference.

## Read the JSON

`observed` lists detections in screen order. Each changed group appears in
`deltas` with signed values computed as capture minus reference. For example,
`top: 7` means 7 px lower. Positions use the top-left origin and half-open
bounds, so centers can land on a half pixel. Colors use 8-bit RGB channel
values as decoded by Pillow. WebP compression and edge thresholds can move
colors and edges. A nonzero delta alone does not diagnose a rendering defect.

| Exit | Result | Meaning |
| --- | --- | --- |
| 0 | `no_anchor_deltas` | All selected numbers agree. Text, artwork, and other pixels can differ. |
| 1 | `differences` | At least one selected number differs. |
| 2 | Input error | The command writes the reason to stderr. |
| 3 | `incomplete` | A group has missing or extra detections. `unresolved` gives counts. Only complete groups have deltas. |

## What the detector measures

- **Path.** The banner includes its bottom lip. Its fill is the most frequent
  RGB triplet in the bounds. The first five visible disc candidates run from
  top to bottom. `diameter` is the outer horizontal span. `height` includes
  the lip. `cy` is the vertical midpoint and `offset_x` measures displacement
  from x = 540. The divider uses nearly full-width rows. Six equal horizontal
  slots group the colored marks of each tab. The selected outline has separate
  bounds and a one-based slot number.
- **Matching.** The detector measures the whole progress track, both columns
  of five outlined tiles, and the bottom button with its modal fill. It ignores
  progress length, instruction text, and the words inside the tiles.

The detector groups connected runs of at least 3 px. It separates saturated
marks from gray controls so a ring or callout can touch a colored disc.
Occlusion, decorations, unusual palettes, or a different number of controls
can hide or imitate shapes. Compare the reported positions to the capture
before attributing a delta to a particular widget.

## Reproduce the baselines

[references.json](references.json) records both public URLs, file SHA-256
digests, dimensions, and measurements. Keep downloaded originals outside the
checkout. Run the same command for each corresponding WebP. Confirm that
`input_sha256` equals `reference_sha256`, `status` is `no_anchor_deltas`, and
`unresolved` is empty. This checks extraction against the original file.
It says nothing about an app build. The tests use generated geometric shapes
and include an example with equal measurements and different content.
