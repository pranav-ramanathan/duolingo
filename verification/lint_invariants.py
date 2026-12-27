#!/usr/bin/env python3
"""Fast regression-lint checks for repository invariants."""

from __future__ import annotations

import argparse
from pathlib import Path
import re
import sys

_DART_COMMENT_RE = re.compile(r"//[^\n]*|/\*.*?\*/", re.DOTALL)
_XML_COMMENT_RE = re.compile(r"<!--.*?-->", re.DOTALL)
_SYSTEM_BARS_RE = re.compile(r"\bSystemUiOverlayStyle\s*(?:\.(?:light|dark)\b|\()")
_LOAD_STRING_RE = re.compile(r"\brootBundle\s*\.\s*loadString\s*\(([^)]*)\)", re.DOTALL)
_LARGE_ASSET_RE = re.compile(r"""['"]assets/(?:conversations|course)/[^'"]*['"]""")
_CONST_ASSET_RE = re.compile(
    r"""(?:const|final)\s+(?:String\s+)?([A-Za-z_]\w*)\s*=\s*['"](assets/(?:conversations|course)/[^'"]*)['"]"""
)
_SETUP_ALL_RE = re.compile(r"\bsetUpAll\s*\(")
_SENDA_PERF_RE = re.compile(r"\bSENDA_PERF\b")
_RELEASE_GUARD_RE = re.compile(
    r"\bdart\.vm\.product\b|\bkReleaseMode\b|\bkDebugMode\b|\bkProfileMode\b"
    r"|bool\.fromEnvironment\s*\(\s*['\"]SENDA_PERF['\"]\s*\)"
)
_PERF_RECORDER_PATH = "lib/perf/src/recorder.dart"


def _strip_preserving_lines(text: str, pattern: re.Pattern[str]) -> str:
    return pattern.sub(
        lambda m: "".join("\n" if ch == "\n" else " " for ch in m.group(0)),
        text,
    )


def _line_number(text: str, offset: int) -> int:
    return text.count("\n", 0, offset) + 1


def _iter_dart_files(root: Path, *subdirs: str) -> list[Path]:
    files: list[Path] = []
    for subdir in subdirs:
        base = root / subdir
        if base.is_dir():
            files.extend(sorted(base.rglob("*.dart")))
    return files


def check_system_bars(root: Path) -> list[str]:
    """Reject direct SystemUiOverlayStyle presets or constructors outside system_bars.dart."""
    violations: list[str] = []
    allowed = Path("lib/app/system_bars.dart")
    for path in _iter_dart_files(root, "lib", "test"):
        rel = path.relative_to(root)
        if rel == allowed:
            continue
        cleaned = _strip_preserving_lines(path.read_text(encoding="utf-8"), _DART_COMMENT_RE)
        for match in _SYSTEM_BARS_RE.finditer(cleaned):
            line = _line_number(cleaned, match.start())
            violations.append(
                f"{rel.as_posix()}:{line}: direct SystemUiOverlayStyle usage outside "
                f"{allowed.as_posix()}; use systemBarsFor(...)"
            )
    return violations


def check_offline_manifest(root: Path) -> list[str]:
    """Reject android.permission.INTERNET in AndroidManifest.xml."""
    manifest = root / "android/app/src/main/AndroidManifest.xml"
    if not manifest.is_file():
        return ["android/app/src/main/AndroidManifest.xml: missing manifest file"]
    cleaned = _strip_preserving_lines(manifest.read_text(encoding="utf-8"), _XML_COMMENT_RE)
    violations: list[str] = []
    for match in re.finditer(r"android\.permission\.INTERNET", cleaned):
        line = _line_number(cleaned, match.start())
        violations.append(
            f"android/app/src/main/AndroidManifest.xml:{line}: "
            "android.permission.INTERNET is forbidden (app must remain offline-only)"
        )
    return violations


def check_format_enforced(root: Path) -> list[str]:
    """Verify scripts/check-app enforces dart format on lib and test."""
    script = root / "scripts/check-app"
    if not script.is_file():
        return ["scripts/check-app: missing check-app script"]
    lines = [
        line.strip()
        for line in script.read_text(encoding="utf-8").splitlines()
        if line.strip() and not line.strip().startswith("#")
    ]
    expected = "dart format --output=none --set-exit-if-changed lib test"
    if not any(expected in line for line in lines):
        return [f"scripts/check-app: missing '{expected}' enforcement"]
    return []


def _setup_all_ranges(cleaned: str) -> list[tuple[int, int]]:
    """Return (start, end) character ranges for setUpAll(...) blocks."""
    ranges: list[tuple[int, int]] = []
    for match in _SETUP_ALL_RE.finditer(cleaned):
        depth = 0
        started = False
        idx = match.end() - 1
        while idx < len(cleaned):
            ch = cleaned[idx]
            if ch in "({":
                depth += 1
                started = True
            elif ch in ")}":
                depth -= 1
                if started and depth == 0:
                    ranges.append((match.start(), idx + 1))
                    break
            idx += 1
    return ranges


def _inside_any(offset: int, ranges: list[tuple[int, int]]) -> bool:
    return any(start <= offset < end for start, end in ranges)


def check_widget_test_assets(root: Path) -> list[str]:
    """Flag rootBundle.loadString on large assets in tests unless preloaded or bundled."""
    violations: list[str] = []
    for path in _iter_dart_files(root, "test"):
        rel = path.relative_to(root)
        cleaned = _strip_preserving_lines(path.read_text(encoding="utf-8"), _DART_COMMENT_RE)
        if "DefaultAssetBundle" in cleaned:
            continue
        setup_ranges = _setup_all_ranges(cleaned)
        large_vars = {m.group(1) for m in _CONST_ASSET_RE.finditer(cleaned)}
        for match in _LOAD_STRING_RE.finditer(cleaned):
            if _inside_any(match.start(), setup_ranges):
                continue
            arg_text = match.group(1)
            has_literal = bool(_LARGE_ASSET_RE.search(arg_text))
            has_var = any(re.search(rf"\b{re.escape(var)}\b", arg_text) for var in large_vars)
            if has_literal or has_var:
                line = _line_number(cleaned, match.start())
                violations.append(
                    f"{rel.as_posix()}:{line}: rootBundle.loadString on large asset "
                    "outside setUpAll or DefaultAssetBundle"
                )
    return violations


def check_release_and_lint_guards(root: Path) -> list[str]:
    """Verify analysis_options.yaml lints and release guards for SENDA_PERF markers."""
    violations: list[str] = []
    analysis = root / "analysis_options.yaml"
    if not analysis.is_file():
        violations.append("analysis_options.yaml: missing analysis_options.yaml")
    else:
        content = analysis.read_text(encoding="utf-8")
        if not re.search(r"^\s*unawaited_futures:\s*true\s*$", content, re.MULTILINE):
            violations.append(
                "analysis_options.yaml: expected 'unawaited_futures: true' lint rule"
            )

    for path in _iter_dart_files(root, "lib"):
        rel = path.relative_to(root)
        if rel.as_posix() == _PERF_RECORDER_PATH:
            continue
        cleaned = _strip_preserving_lines(path.read_text(encoding="utf-8"), _DART_COMMENT_RE)
        match = _SENDA_PERF_RE.search(cleaned)
        if match and not _RELEASE_GUARD_RE.search(cleaned):
            line = _line_number(cleaned, match.start())
            violations.append(
                f"{rel.as_posix()}:{line}: SENDA_PERF marker without release guard "
                "(dart.vm.product, kReleaseMode, kDebugMode, kProfileMode, or "
                "bool.fromEnvironment('SENDA_PERF'))"
            )
    return violations


def check_repo(root: Path) -> list[str]:
    """Run all regression-lint checks against root and return violation messages."""
    violations: list[str] = []
    violations.extend(check_system_bars(root))
    violations.extend(check_offline_manifest(root))
    violations.extend(check_format_enforced(root))
    violations.extend(check_widget_test_assets(root))
    violations.extend(check_release_and_lint_guards(root))
    return violations


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--root",
        type=Path,
        default=Path(__file__).resolve().parents[1],
        help="Repository root to check (defaults to parent of verification/).",
    )
    args = parser.parse_args(argv)
    violations = check_repo(args.root.resolve())
    if violations:
        for item in violations:
            print(f"ERROR: {item}", file=sys.stderr)
        return 1
    print("Regression invariant lints passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
