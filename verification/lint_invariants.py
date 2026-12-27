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
_LARGE_ASSET_RE = re.compile(r"""['"]assets/(?:conversations|course|library)/[^'"]*['"]""")
_CONST_ASSET_RE = re.compile(
    r"""(?:const|final)\s+(?:String\s+)?([A-Za-z_]\w*)\s*=\s*['"](assets/(?:conversations|course|library)/[^'"]*)['"]"""
)
_SETUP_ALL_RE = re.compile(r"\bsetUpAll\s*\(")
_SENDA_PERF_RE = re.compile(r"\bSENDA_PERF\b")
_RELEASE_GUARD_RE = re.compile(
    r"\bdart\.vm\.product\b|\bkReleaseMode\b|\bkDebugMode\b|\bkProfileMode\b"
    r"|bool\.fromEnvironment\s*\(\s*['\"]SENDA_PERF['\"]"
    r"(?:\s*,\s*defaultValue\s*:\s*false\s*,?)?\s*\)"
)
_PERF_DEFAULT_TRUE_RE = re.compile(
    r"bool\.fromEnvironment\s*\(\s*['\"]SENDA_PERF['\"][^)]*\bdefaultValue\s*:\s*true\b",
    re.DOTALL,
)
_NETWORK_API_RE = re.compile(
    r"\b(?:HttpClient|HttpServer|WebSocket|InternetAddress)\b|\bSocket\s*\.\s*connect\b"
)
_CONFLICT_MARKER_RE = re.compile(r"^(?:<{7} |={7}$|>{7} )", re.MULTILINE)
_PUBSPEC_ASSET_LINE_RE = re.compile(r"^\s*(?:-\s*|asset:\s*)(assets/[^\s#]+)")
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
        for rule in ("unawaited_futures", "discarded_futures"):
            if not re.search(rf"^\s*{rule}:\s*true\s*$", content, re.MULTILINE):
                violations.append(
                    f"analysis_options.yaml: expected '{rule}: true' lint rule"
                )

    for path in _iter_dart_files(root, "lib"):
        rel = path.relative_to(root)
        cleaned = _strip_preserving_lines(path.read_text(encoding="utf-8"), _DART_COMMENT_RE)
        default_true = _PERF_DEFAULT_TRUE_RE.search(cleaned)
        if default_true:
            line = _line_number(cleaned, default_true.start())
            violations.append(
                f"{rel.as_posix()}:{line}: SENDA_PERF must not default to true in release builds"
            )
            continue
        if rel.as_posix() == _PERF_RECORDER_PATH:
            continue
        match = _SENDA_PERF_RE.search(cleaned)
        if match and not _RELEASE_GUARD_RE.search(cleaned):
            line = _line_number(cleaned, match.start())
            violations.append(
                f"{rel.as_posix()}:{line}: SENDA_PERF marker without release guard "
                "(dart.vm.product, kReleaseMode, kDebugMode, kProfileMode, or "
                "bool.fromEnvironment('SENDA_PERF'))"
            )
    return violations


def check_ci_scripts_and_workflows(root: Path) -> list[str]:
    """Verify CI scripts and workflows retain required lint, format, analyze, and test gates."""
    violations: list[str] = []

    check_app = root / "scripts/check-app"
    if check_app.is_file():
        lines = [
            line.strip()
            for line in check_app.read_text(encoding="utf-8").splitlines()
            if line.strip() and not line.strip().startswith("#")
        ]
        for required in (
            "verification/lint_invariants.py",
            "flutter pub get --enforce-lockfile",
            "flutter analyze --no-pub",
            "flutter test --no-pub",
        ):
            if not any(required in line for line in lines):
                violations.append(f"scripts/check-app: missing '{required}' enforcement")

    verify_script = root / "scripts/verify"
    if not verify_script.is_file():
        violations.append("scripts/verify: missing verify script")
    else:
        verify_text = verify_script.read_text(encoding="utf-8")
        for required in (
            "tools/verify/vendor.mjs",
            "verification/lint_invariants.py",
            "verification/test_lint_invariants.py",
        ):
            if required not in verify_text:
                violations.append(f"scripts/verify: missing '{required}' invocation")

    for wf_rel, expected_cmd in (
        (".github/workflows/verify.yml", "./scripts/verify"),
        (".github/workflows/android.yml", "./scripts/check-app"),
    ):
        wf = root / wf_rel
        if not wf.is_file():
            violations.append(f"{wf_rel}: missing workflow file")
        elif expected_cmd not in wf.read_text(encoding="utf-8"):
            violations.append(f"{wf_rel}: missing '{expected_cmd}' step")

    return violations


def check_pubspec_assets(root: Path) -> list[str]:
    """Verify every asset path declared in pubspec.yaml exists on disk."""
    pubspec = root / "pubspec.yaml"
    if not pubspec.is_file():
        return ["pubspec.yaml: missing pubspec.yaml"]
    violations: list[str] = []
    for idx, raw_line in enumerate(pubspec.read_text(encoding="utf-8").splitlines(), start=1):
        stripped = raw_line.split("#", 1)[0]
        match = _PUBSPEC_ASSET_LINE_RE.match(stripped)
        if not match:
            continue
        asset_rel = match.group(1).strip("'\"")
        if asset_rel.endswith("/"):
            target_dir = root / asset_rel.rstrip("/")
            if not target_dir.is_dir() or not any(p.is_file() for p in target_dir.rglob("*")):
                violations.append(
                    f"pubspec.yaml:{idx}: asset directory '{asset_rel}' is missing or empty"
                )
        else:
            if not (root / asset_rel).is_file():
                violations.append(f"pubspec.yaml:{idx}: missing asset file '{asset_rel}'")
    return violations


def check_offline_network_apis(root: Path) -> list[str]:
    """Reject dart:io networking APIs in lib/ to preserve the offline-only guarantee."""
    violations: list[str] = []
    for path in _iter_dart_files(root, "lib"):
        rel = path.relative_to(root)
        cleaned = _strip_preserving_lines(path.read_text(encoding="utf-8"), _DART_COMMENT_RE)
        for match in _NETWORK_API_RE.finditer(cleaned):
            line = _line_number(cleaned, match.start())
            violations.append(
                f"{rel.as_posix()}:{line}: networking API '{match.group(0)}' is forbidden "
                "(app must remain offline-only)"
            )
    return violations


def check_conflict_markers(root: Path) -> list[str]:
    """Reject unresolved git merge conflict markers in source, test, and CI files."""
    violations: list[str] = []
    text_suffixes = {
        ".dart",
        ".py",
        ".sh",
        ".yml",
        ".yaml",
        ".xml",
        ".kts",
        ".gradle",
        ".properties",
        ".md",
        ".txt",
        ".json",
        "",
    }
    for subdir in ("lib", "test", "verification", "scripts", "android", ".github"):
        base = root / subdir
        if not base.is_dir():
            continue
        for path in sorted(base.rglob("*")):
            if not path.is_file() or path.suffix.lower() not in text_suffixes:
                continue
            text = path.read_text(encoding="utf-8", errors="ignore")
            match = _CONFLICT_MARKER_RE.search(text)
            if match:
                rel = path.relative_to(root)
                line = _line_number(text, match.start())
                violations.append(f"{rel.as_posix()}:{line}: unresolved git conflict marker")
    return violations


def check_repo(root: Path) -> list[str]:
    """Run all regression-lint checks against root and return violation messages."""
    violations: list[str] = []
    violations.extend(check_system_bars(root))
    violations.extend(check_offline_manifest(root))
    violations.extend(check_format_enforced(root))
    violations.extend(check_widget_test_assets(root))
    violations.extend(check_release_and_lint_guards(root))
    violations.extend(check_ci_scripts_and_workflows(root))
    violations.extend(check_pubspec_assets(root))
    violations.extend(check_offline_network_apis(root))
    violations.extend(check_conflict_markers(root))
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
