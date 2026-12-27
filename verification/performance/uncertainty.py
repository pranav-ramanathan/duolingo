"""Estimate uncertainty in the difference between two benchmark medians."""

import argparse
from math import isfinite
from random import Random
from statistics import median, quantiles

if __package__:
    from .benchmark import load_series
else:
    from benchmark import load_series


RESAMPLES = 2_000
GUIDANCE = (
    "Compare independent trials under matching conditions. Exclude correlated frame samples. "
    "The interval cannot establish causality."
)


def bootstrap_median_delta(baseline, after, *, seed=0):
    """Return (delta, low, high) in ms for median(after) - median(baseline).

    Bounds are the 95% percentile bootstrap interval.
    Return None if either independent sample has fewer than five trials.
    """
    if len(baseline) < 5 or len(after) < 5:
        return None

    rng = Random(seed)

    def draw(samples):
        return median(rng.choices(samples, k=len(samples)))

    differences = [draw(after) - draw(baseline) for _ in range(RESAMPLES)]
    # Dividing into 40 intervals gives cuts at the 2.5th and 97.5th percentiles.
    cuts = quantiles(differences, n=40, method="inclusive")
    result = median(after) - median(baseline), cuts[0], cuts[-1]
    if not all(map(isfinite, differences)) or not all(map(isfinite, result)):
        raise ValueError("numeric overflow in bootstrap calculation")
    return result


def comparison_lines(baseline, after, *, seed=0):
    """List the longest baseline medians first, then cases without a baseline time."""
    if not baseline and not after:
        yield "inconclusive (no series)"
        return

    def order(name):
        samples = baseline.get(name, {}).get("samples_ms", [])
        return (-median(samples) if samples else float("inf"), name)

    for name in sorted(baseline.keys() | after.keys(), key=order):
        if name not in baseline or name not in after:
            missing = "baseline" if name not in baseline else "after"
            yield f"{name}: inconclusive (missing {missing} run)"
            continue

        old, new = baseline[name], after[name]
        before_ms, after_ms = old["samples_ms"], new["samples_ms"]
        label = f"{name} (n={len(before_ms)}/{len(after_ms)})"
        if old.get("failures") or new.get("failures"):
            yield f"{label}: inconclusive (trial failures)"
            continue

        result = bootstrap_median_delta(before_ms, after_ms, seed=seed)
        if result is None:
            yield f"{label}: inconclusive (need at least 5 trials per run)"
            continue

        delta, low, high = result
        if low <= 0 <= high:
            status = "inconclusive"
        else:
            status = "faster" if high < 0 else "slower"
        yield (
            f"{label}: delta {delta:+g} ms, "
            f"95% interval [{low:g}, {high:g}] ms  {status}"
        )


def main(argv=None):
    parser = argparse.ArgumentParser(description=f"{__doc__} {GUIDANCE}")
    parser.add_argument("baseline", help="baseline benchmark JSON file")
    parser.add_argument("after", help="second benchmark JSON file")
    parser.add_argument("--seed", type=int, default=0, help="resampling seed (default 0)")
    args = parser.parse_args(argv)

    try:
        baseline = load_series([args.baseline])
        after = load_series([args.after])
        lines = list(comparison_lines(baseline, after, seed=args.seed))
    except (OSError, ValueError, OverflowError) as exc:
        parser.error(str(exc))

    print(GUIDANCE)
    print(f"95% percentile bootstrap ({RESAMPLES} resamples, seed={args.seed}).")
    print("Median delta = after - baseline. Trial counts = baseline/after.")
    print(*lines, sep="\n")
    return int(any(r.get("failures") for run in (baseline, after) for r in run.values()))


if __name__ == "__main__":
    raise SystemExit(main())
