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
zero warmups and no timeout. `--timeout SECONDS` limits each invocation. The tool
launches the argument list directly with closed stdin, sends child output to
stderr and reserves stdout for JSON. Monotonic wall time includes process startup
and exit. Successful warmups go in `warmups_ms` and never enter the ranking.

## Import app measurements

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
