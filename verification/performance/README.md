# Host benchmarks

Python 3.9+ and its standard library are sufficient. From the repository root, run
the tests and try a host interpreter startup measurement.

```sh
python3 -B -m unittest discover -s verification/performance
cd verification/performance
mkdir -p out
python3 benchmark.py run --warmup 1 --repeat 10 host.python -- python3 -B -c pass > out/before.json
# Repeat after the change, keeping the command and conditions identical.
python3 benchmark.py run --warmup 1 --repeat 10 host.python -- python3 -B -c pass > out/after.json
python3 benchmark.py report out/after.json --baseline out/before.json
```

Place run options before the series name. Defaults are five measured attempts,
zero warmups and no timeout. The tool launches the argument list directly with
closed stdin, sends child output to stderr and reserves stdout for JSON.
Monotonic wall time includes process startup and exit. Successful warmups go in
`warmups_ms` and never enter the ranking.

`--timeout SECONDS` limits the wait for each direct child. A worker blocks on
process exit so the parent can enforce the deadline without polling. On timeout,
the harness kills and reaps that child before starting the next attempt.

## Compare two medians

Use independent trials under matching conditions. Exclude correlated samples
such as consecutive frames. From `verification/performance`, compare the two
files from the example above. Pass the baseline first.

```sh
python3 -B uncertainty.py out/before.json out/after.json --seed 0
```

`uncertainty.py` matches series by name and lists the longest baseline medians
first. It reports the median difference in milliseconds (after minus baseline).
For each of 2,000 resamples, it draws with replacement from each run
independently. The 2.5th and 97.5th percentiles give the 95% bootstrap
interval. The default seed is 0.

An interval entirely below zero reads `faster` and one entirely above zero
reads `slower`. These labels describe the samples. The interval cannot
establish causality. A series is `inconclusive` if the interval includes zero
or any trial failed. The same applies if either file lacks the series or has
fewer than five samples for it.

Successful warmups stay out of the samples. A failed warmup or measured trial
sets exit status 1 and keeps the report. Bad input or arguments exit 2.
Otherwise the command exits 0, even for an inconclusive comparison.

## Short-command timing check

On an Apple silicon Mac with Python 3.12.11, each round ran `/bin/sleep 0.017`
first without a timeout and then with `--timeout 1`, using the previous
(`7702a09`) and updated harnesses in turn. After one warmup round, all 100
rounds succeeded. The table gives median wall time in milliseconds with the
observed range.

| Wait method | No timeout | One-second timeout |
| --- | --- | --- |
| Previous (polling with a timeout) | 23.071 (19.780–25.584) | 38.844 (20.323–42.695) |
| Blocking wait | 23.549 (19.956–33.928) | 23.645 (19.946–30.782) |

These are host measurements. Scheduling and process startup vary, so the
regression test checks for polling sleeps without imposing a speed threshold.

## Import app measurements

For Senda, [capture and import a signed QA trace](TRACING.md). The importer
produces the same series format as the host benchmarks.

Collect app timings separately on the Galaxy S24 AVD. Keep the build mode, device
configuration, cache state and timing boundaries consistent across comparisons.
For example, an exporter with real millisecond arrays can write this payload.

```python
import json

with open("out/app.json", "w", encoding="utf-8") as stream:
    json.dump({"series": {
        "startup.cold": {"samples_ms": startup_ms},
        "route.lesson": {"samples_ms": route_ms},
        "frame.build": {"samples_ms": frame_ms},
        "storage.read": {"samples_ms": read_ms, "failures": read_failures},
    }}, stream, allow_nan=False)
```

Each named series needs a `samples_ms` array of finite, nonnegative durations.
Use the optional `failures` array for failed attempts, each with a nonempty
`error` string. Empty samples are valid only with failures. Never substitute
zero for a failed attempt. The harness does not connect to a device.

`python3 benchmark.py report out/app.json out/after.json --sort p95` combines
distinct series. Repeat `--baseline FILE` for multiple baseline files. Only the
input `series` field is read, so reports can be reused and rankings are recomputed.

- Rows rank successful samples longest first by median, then nearest-rank p95,
  then name. `--sort p95` swaps the two timing keys. Missing or empty rows come last.
- For matching names, `delta` is after minus baseline in milliseconds and percent
  of baseline. Negative means faster. A zero baseline gives a null percentage.
  Missing or failed series retain their rows with null deltas.
- Exit 0 means no failures. Exit 1 still emits JSON with `ok: false` and failure
  details, including warmup and baseline failures. Exit 2 indicates bad arguments
  or input, including duplicate names on the same side of a comparison.
