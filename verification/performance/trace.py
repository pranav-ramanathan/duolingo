"""Import Senda logcat traces and rank millisecond samples with benchmark.py."""

import argparse
from collections import defaultdict
from dataclasses import dataclass, field
import json
import re
import sys
from typing import NamedTuple, Optional

import benchmark


TAG = re.compile(r"(?:^|flutter\s*(?:\(\s*\d+\))?\s*:\s*)SENDA_PERF\s+(.*)$")
DISPLAYED = re.compile(
    r"(?:^|Activity(?:Task)?Manager\s*(?:\(\s*\d+\))?\s*:\s*)"
    r"Displayed dev\.pranavr\.senda/\.MainActivity(?: for user \d+)?:\s*\+(\S+)"
)
ANDROID = "startup.android.displayed"
FIRST = "startup.dart.first_frame"
READY = "startup.dart.ready"
OPERATIONS = {
    "frame": {FIRST, READY, "tab.learn", "tab.practice", "tab.talk", "tab.league",
              "tab.quests", "tab.profile", "lesson.open", "lesson.check",
              "lesson.next", "lesson.complete"},
    "span": {"startup.dart.binding", "model.load", "model.save", "course.load", "course.read",
             "course.parse", "talk.read", "talk.parse", "storage.read",
             "storage.open", "storage.restore", "storage.encode", "storage.write"},
    "scroll": {"scroll"},
}


def number(value):
    if type(value) is not int or not 0 <= value < 2**63:
        raise ValueError("expected a nonnegative integer")
    return value


def frame_id(value):
    # The platform reports -1 before receiving a frame number.
    return -1 if type(value) is int and value == -1 else number(value)


def displayed_us(value):
    match = re.fullmatch(r"(?:(\d+)m)?(?:(\d+)s)?(?:(\d+)ms)?", value)
    if not match:
        raise ValueError("bad Displayed duration")
    minutes, seconds, millis = (int(part or 0) for part in match.groups())
    return number(((minutes * 60 + seconds) * 1000 + millis) * 1000)


class Frame(NamedTuple):
    number: int
    start: int
    build: int
    finish: int
    raster: int
    total: int


@dataclass
class Attempt:
    name: str
    kind: str
    start: int
    end: Optional[int] = None
    failed: bool = False
    targets: list = field(default_factory=list)

    def resolve(self, frames, limit):
        if self.end is None:
            return "unfinished trace"
        if self.failed:
            return "operation failed"
        if self.end - self.start > limit:
            return "timeout"
        if self.kind == "span":
            return None
        # A warm-up or initial frame (e.g. -1 or 1) can precede the first
        # FrameTiming emitted by the engine after Perf.install registers.
        if self.name in (FIRST, READY) and frames and len(self.targets) == 1:
            earliest = min(frames)
            if self.targets[0] < earliest:
                self.targets = [earliest]
        if not self.targets or any(n not in frames for n in self.targets):
            return "missing frame"
        first = frames[self.targets[0]]
        if first.finish < self.start or (self.kind == "frame" and first.start < self.end):
            return "stale frame"
        if any(frames[n].finish - self.start > limit for n in self.targets):
            return "timeout"
        return None


class Launch:
    def __init__(self):
        self.seq = 0
        self.frames = {}
        self.attempts = {}

    def accept(self, event):
        self.seq += 1
        if number(event["seq"]) != self.seq:
            raise ValueError("lost, duplicated or reordered trace records")
        if "frames" in event:
            for row in event["frames"]:
                frame = Frame(*map(number, row))
                span = frame.finish - frame.start
                if (frame.number in self.frames
                        or not frame.build + frame.raster <= span <= frame.total):
                    raise ValueError("invalid or duplicate frame")
                self.frames[frame.number] = frame
        elif "op" in event:
            name, kind = event["op"], event["kind"]
            if name not in OPERATIONS[kind] or number(event["t"]) < event["run"]:
                raise ValueError("bad operation")
            self.attempts[self.seq] = Attempt(name, kind, event["t"])
        elif "scroll" in event:
            attempt = self.attempts[number(event["scroll"])]
            if attempt.kind != "scroll" or attempt.end is not None:
                raise ValueError("unexpected scroll updates")
            for target in map(frame_id, event["targets"]):
                if attempt.targets and target <= attempt.targets[-1]:
                    raise ValueError("repeated or unordered scroll frame")
                attempt.targets.append(target)
        else:
            attempt = self.attempts[number(event["end"])]
            end = number(event["t"])
            if attempt.end is not None or end < attempt.start:
                raise ValueError("bad end record")
            attempt.end = end
            attempt.failed = event.get("failed", False)
            if type(attempt.failed) is not bool:
                raise ValueError("bad failure flag")
            if attempt.kind == "frame" and "frame" in event:
                attempt.targets = [frame_id(event["frame"])]

    def collect(self, run, series, limit):
        for frame in self.frames.values():
            add_frame(series, "frame", frame)
        for seq, attempt in self.attempts.items():
            name = "scroll.first_frame" if attempt.kind == "scroll" else attempt.name
            error = attempt.resolve(self.frames, limit)
            if error:
                failure = {"error": error, "trace": f"{run}.{seq}"}
                series[name]["failures"].append(failure)
                if attempt.kind != "span":
                    add_frame(series, "frame", failure=failure)
                if attempt.kind == "scroll":
                    add_frame(series, "scroll", failure=failure)
                continue
            finish = attempt.end
            if attempt.targets:
                finish = self.frames[attempt.targets[0]].finish
            series[name]["samples_ms"].append((finish - attempt.start) / 1000)
            if attempt.kind == "scroll":
                for target in attempt.targets:
                    add_frame(series, "scroll", self.frames[target])


def add_frame(series, prefix, frame=None, failure=None):
    for metric in ("build", "raster", "total"):
        record = series[f"{prefix}.{metric}"]
        if failure:
            record["failures"].append(failure)
        else:
            record["samples_ms"].append(getattr(frame, metric) / 1000)


def read_trace(lines, limit):
    launches = defaultdict(Launch)
    series = defaultdict(lambda: {"samples_ms": [], "failures": []})
    for line_number, line in enumerate(lines, 1):
        try:
            if match := TAG.search(line):
                event = json.loads(match[1], object_pairs_hook=benchmark.unique_keys)
                launches[number(event["run"])].accept(event)
            elif match := DISPLAYED.search(line):
                value = displayed_us(match[1])
                if value > limit:
                    series[ANDROID]["failures"].append({"error": "timeout", "line": line_number})
                else:
                    series[ANDROID]["samples_ms"].append(value / 1000)
        except (KeyError, TypeError, ValueError) as exc:
            raise ValueError(f"invalid trace at line {line_number}") from exc

    for run, launch in launches.items():
        launch.collect(run, series, limit)
    if not series:
        raise ValueError("no Senda traces or Displayed records found")
    for record in series.values():
        record["samples_ms"].sort(reverse=True)
        benchmark.validate(record)
    return series


def log_lines(paths):
    for path in paths or ["-"]:
        if path == "-":
            yield from sys.stdin
        else:
            with open(path, encoding="utf-8") as stream:
                yield from stream


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("logs", nargs="*", help="logcat files (default stdin)")
    parser.add_argument("--timeout-ms", type=int, default=10000, help="per attempt (default 10000)")
    parser.add_argument("--sort", choices=("median", "p95"), default="median")
    args = parser.parse_args()
    if args.timeout_ms <= 0:
        parser.error("--timeout-ms must be positive")
    try:
        series = read_trace(log_lines(args.logs), args.timeout_ms * 1000)
        report, failed = benchmark.report(series, {}, args.sort)
        print(json.dumps(report, allow_nan=False, indent=2))
        return int(failed)
    except (OSError, ValueError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    sys.exit(main())
