"""Measure host commands or rank existing millisecond timing series."""

import argparse
from concurrent.futures import ThreadPoolExecutor, wait
import json
import math
from statistics import median
import subprocess
import sys
from threading import TIMEOUT_MAX
from time import monotonic_ns


def run_attempt(command, timeout):
    streams = {"stdin": subprocess.DEVNULL, "stdout": sys.stderr}
    if timeout is None:
        return subprocess.call(command, **streams)

    # Older POSIX Popen.wait(timeout) polls with increasing sleeps. Block in
    # wait() instead and put the deadline on the notification from the waiter.
    with subprocess.Popen(command, **streams) as child, ThreadPoolExecutor(max_workers=1) as waiter:
        try:
            status = waiter.submit(child.wait)
            remaining = timeout
            # Only deadlines longer than the platform's wait limit need splitting.
            while remaining > 0:
                interval = min(remaining, TIMEOUT_MAX)
                if wait([status], timeout=interval).done:
                    return status.result()
                remaining -= interval
            raise subprocess.TimeoutExpired(command, timeout)
        finally:
            # On timeout or interruption the waiter must reap the child before we retry.
            if child.returncode is None:
                child.kill()


def measure(command, repeat, warmup, timeout):
    record = {"samples_ms": [], "warmups_ms": [], "failures": []}
    for phase, count in (("warmup", warmup), ("sample", repeat)):
        for attempt in range(1, count + 1):
            start = monotonic_ns()
            try:
                code = run_attempt(command, timeout)
            except subprocess.TimeoutExpired:
                failure = {"error": f"timed out after {timeout} s"}
            except OSError as exc:
                failure = {"error": str(exc)}
            else:
                failure = {"error": f"exit {code}", "exit_code": code} if code else None
            elapsed = (monotonic_ns() - start) / 1_000_000
            if failure:
                record["failures"].append(dict(failure, phase=phase, attempt=attempt,
                                               elapsed_ms=elapsed))
            else:
                record[phase + "s_ms"].append(elapsed)
    return record


def unique_keys(pairs):
    obj = {}
    for key, value in pairs:
        if key in obj:
            raise ValueError(f"duplicate JSON key {key!r}")
        obj[key] = value
    return obj


def validate(record):
    if not isinstance(record, dict) or "samples_ms" not in record:
        raise ValueError("expected an object with samples_ms")
    for key in ("samples_ms", "warmups_ms"):
        values = record.get(key, [])
        if not isinstance(values, list) or not all(
            type(t) in (int, float) and math.isfinite(t) and t >= 0 for t in values
        ):
            raise ValueError(f"{key} must be an array of finite, nonnegative numbers")
    failures = record.get("failures", [])
    if not isinstance(failures, list) or not all(
        isinstance(f, dict) and isinstance(f.get("error"), str) and f["error"].strip()
        for f in failures
    ):
        raise ValueError("failures must be an array of objects with an error message")
    if not record["samples_ms"] and not failures:
        raise ValueError("expected at least one sample or failure")


def load_series(paths):
    merged = {}
    for path in paths:
        try:
            with open(path, encoding="utf-8") as stream:
                data = json.load(stream, object_pairs_hook=unique_keys)
            series = data.get("series") if isinstance(data, dict) else None
            if not isinstance(series, dict) or not series:
                raise ValueError("expected a nonempty series object")
            for name, record in series.items():
                if not name.strip() or name in merged:
                    raise ValueError(f"empty or duplicate series name {name!r}")
                try:
                    validate(record)
                except ValueError as exc:
                    raise ValueError(f"{name}: {exc}") from exc
                merged[name] = record
        except ValueError as exc:
            raise ValueError(f"{path}: {exc}") from exc
    return merged


def summarize(record):
    if record is None:
        return None
    values = sorted(record["samples_ms"])
    n = len(values)
    return {
        "n": n, "failures": len(record.get("failures", [])),
        "median_ms": median(values) if n else None,
        "p95_ms": values[math.ceil(0.95 * n) - 1] if n else None,
    }


def difference(after, before):
    if not after or not before or after["failures"] or before["failures"]:
        return None
    delta = {}
    for metric in ("median", "p95"):
        key = metric + "_ms"
        change = after[key] - before[key]
        delta[key] = round(change, 6)
        delta[metric + "_pct"] = round(change / before[key] * 100, 3) if before[key] else None
    return delta


def report(series, baseline, sort):
    rows = []
    for name in series.keys() | baseline.keys():
        after = summarize(series.get(name))
        before = summarize(baseline.get(name))
        row = {"name": name, "after": after}
        if baseline:
            row.update(baseline=before, delta=difference(after, before))
        rows.append(row)

    def order(row):
        stats = row["after"]
        if not stats or not stats["n"]:
            return (math.inf, math.inf, row["name"])
        other = "p95" if sort == "median" else "median"
        return (-stats[sort + "_ms"], -stats[other + "_ms"], row["name"])

    failed = any(r.get("failures") for group in (series, baseline) for r in group.values())
    output = {"ok": not failed, "ranking": sorted(rows, key=order), "series": series}
    if baseline:
        output["baseline_series"] = baseline
    return output, failed


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    run = commands.add_parser("run", help="time one command, writing JSON to stdout")
    run.add_argument("--repeat", type=int, default=5, help="measured attempts (default 5)")
    run.add_argument("--warmup", type=int, default=0, help="unranked attempts (default 0)")
    run.add_argument("--timeout", type=float, help="seconds per attempt")
    run.add_argument("name")
    run.add_argument("command", nargs=argparse.REMAINDER, help="-- PROGRAM [ARGS ...]")
    rank = commands.add_parser("report", help="rank and optionally compare JSON files")
    rank.add_argument("files", nargs="+")
    rank.add_argument("--baseline", action="append", default=[], metavar="FILE")
    rank.add_argument("--sort", choices=("median", "p95"), default="median")
    args = parser.parse_args()
    try:
        if args.action == "run":
            if not args.name.strip() or not args.command:
                run.error("expected NAME -- PROGRAM [ARGS ...]")
            if args.repeat < 1 or args.warmup < 0:
                run.error("repeat must be positive and warmup nonnegative")
            if args.timeout is not None and not (0 < args.timeout < math.inf):
                run.error("timeout must be positive and finite")
            record = measure(args.command, args.repeat, args.warmup, args.timeout)
            output, failed = report({args.name: record}, {}, "median")
        else:
            output, failed = report(load_series(args.files), load_series(args.baseline), args.sort)
        print(json.dumps(output, indent=2, allow_nan=False))
        return int(failed)
    except (OSError, ValueError, OverflowError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    sys.exit(main())
