"""Unit tests for verification/lint_invariants.py."""

from __future__ import annotations

from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import lint_invariants as lint


def _write(root: Path, rel: str, content: str) -> Path:
    path = root / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")
    return path


def _seed_valid_repo(root: Path) -> None:
    _write(
        root,
        "lib/app/system_bars.dart",
        """
import 'package:flutter/services.dart';

SystemUiOverlayStyle systemBarsFor(Brightness surface) {
  return const SystemUiOverlayStyle();
}
""".lstrip(),
    )
    _write(
        root,
        "lib/main.dart",
        """
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

Widget buildBars() => AnnotatedRegion<SystemUiOverlayStyle>(
  value: systemBarsFor(Brightness.light),
  child: const SizedBox(),
);
""".lstrip(),
    )
    _write(
        root,
        "android/app/src/main/AndroidManifest.xml",
        """
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.RECORD_AUDIO" />
    <application android:label="Senda" />
</manifest>
""".lstrip(),
    )
    _write(
        root,
        "scripts/check-app",
        """#!/usr/bin/env bash
set -euo pipefail
python3 -B verification/lint_invariants.py
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-pub
flutter test --no-pub --concurrency=2
""",
    )
    _write(
        root,
        "scripts/verify",
        """#!/usr/bin/env python3
run("node", "tools/verify/vendor.mjs")
run(sys.executable, "verification/lint_invariants.py")
run(sys.executable, "-m", "unittest", "verification/test_lint_invariants.py", "-v")
""",
    )
    _write(
        root,
        ".github/workflows/verify.yml",
        "jobs:\n  host:\n    steps:\n      - run: ./scripts/verify\n",
    )
    _write(
        root,
        ".github/workflows/android.yml",
        "jobs:\n  app:\n    steps:\n      - run: ./scripts/check-app\n",
    )
    _write(
        root,
        "pubspec.yaml",
        """
name: senda
flutter:
  assets:
    - assets/course/es.json
    - assets/licenses/
""".lstrip(),
    )
    _write(root, "assets/course/es.json", "{}\n")
    _write(root, "assets/licenses/fluento.txt", "MIT\n")
    _write(
        root,
        "analysis_options.yaml",
        """
include: package:flutter_lints/flutter.yaml

linter:
  rules:
    unawaited_futures: true
    discarded_futures: true
""".lstrip(),
    )


class LintInvariantsTests(unittest.TestCase):
    def setUp(self) -> None:
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        _seed_valid_repo(self.root)

    def test_valid_synthetic_repo_passes(self) -> None:
        self.assertEqual(lint.check_repo(self.root), [])

    def test_system_bars_rejects_light_dark_and_constructor(self) -> None:
        _write(
            self.root,
            "lib/bad_light.dart",
            "final s = SystemUiOverlayStyle.light;\n",
        )
        _write(
            self.root,
            "lib/bad_dark.dart",
            "final s = SystemUiOverlayStyle.dark;\n",
        )
        _write(
            self.root,
            "lib/bad_ctor.dart",
            "const s = SystemUiOverlayStyle(statusBarColor: null);\n",
        )
        violations = lint.check_system_bars(self.root)
        self.assertEqual(len(violations), 3)
        self.assertTrue(any("lib/bad_light.dart:1:" in v for v in violations))
        self.assertTrue(any("lib/bad_dark.dart:1:" in v for v in violations))
        self.assertTrue(any("lib/bad_ctor.dart:1:" in v for v in violations))

    def test_system_bars_ignores_comments_and_type_args(self) -> None:
        _write(
            self.root,
            "lib/ok.dart",
            """
// SystemUiOverlayStyle.light in a comment
/* SystemUiOverlayStyle.dark */
final x = AnnotatedRegion<SystemUiOverlayStyle>(value: systemBarsFor(Brightness.dark));
""".lstrip(),
        )
        self.assertEqual(lint.check_system_bars(self.root), [])

    def test_offline_manifest_rejects_internet_permission(self) -> None:
        _write(
            self.root,
            "android/app/src/main/AndroidManifest.xml",
            """
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.INTERNET" />
</manifest>
""".lstrip(),
        )
        violations = lint.check_offline_manifest(self.root)
        self.assertEqual(len(violations), 1)
        self.assertIn("android.permission.INTERNET", violations[0])

    def test_offline_manifest_ignores_xml_comments(self) -> None:
        _write(
            self.root,
            "android/app/src/main/AndroidManifest.xml",
            """
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <!-- Never add android.permission.INTERNET -->
</manifest>
""".lstrip(),
        )
        self.assertEqual(lint.check_offline_manifest(self.root), [])

    def test_format_enforcement_fails_when_missing(self) -> None:
        _write(
            self.root,
            "scripts/check-app",
            "#!/usr/bin/env bash\nflutter analyze --no-pub\n",
        )
        violations = lint.check_format_enforced(self.root)
        self.assertEqual(len(violations), 1)
        self.assertIn("dart format", violations[0])

    def test_widget_test_assets_flags_direct_large_load_in_test(self) -> None:
        _write(
            self.root,
            "test/bad_course_test.dart",
            """
void main() {
  testWidgets('loads course', (tester) async {
    await rootBundle.loadString('assets/course/es.json');
  });
}
""".lstrip(),
        )
        _write(
            self.root,
            "test/bad_conv_test.dart",
            """
const _cat = 'assets/conversations/es.json';
void main() {
  testWidgets('loads conv', (tester) async {
    await rootBundle.loadString(_cat);
  });
}
""".lstrip(),
        )
        violations = lint.check_widget_test_assets(self.root)
        self.assertEqual(len(violations), 2)
        self.assertTrue(any("test/bad_course_test.dart:3:" in v for v in violations))
        self.assertTrue(any("test/bad_conv_test.dart:4:" in v for v in violations))

    def test_widget_test_assets_allows_setup_all_and_default_asset_bundle(self) -> None:
        _write(
            self.root,
            "test/setup_all_test.dart",
            """
void main() {
  setUpAll(() async {
    await rootBundle.loadString('assets/course/es.json');
  });
  testWidgets('small asset ok', (tester) async {
    await rootBundle.loadString('assets/licenses/fluento.txt');
  });
}
""".lstrip(),
        )
        _write(
            self.root,
            "test/bundle_test.dart",
            """
Widget wrap() => DefaultAssetBundle(bundle: _b, child: const SizedBox());
void main() {
  testWidgets('uses DefaultAssetBundle', (tester) async {
    await rootBundle.loadString('assets/conversations/es.json');
  });
}
""".lstrip(),
        )
        self.assertEqual(lint.check_widget_test_assets(self.root), [])

    def test_release_and_lint_guards_catch_missing_lint_and_unguarded_perf(self) -> None:
        _write(
            self.root,
            "analysis_options.yaml",
            "include: package:flutter_lints/flutter.yaml\n",
        )
        _write(
            self.root,
            "lib/perf_leak.dart",
            "const String perfFlag = 'SENDA_PERF';\n",
        )
        violations = lint.check_release_and_lint_guards(self.root)
        self.assertEqual(len(violations), 3)
        self.assertTrue(any("discarded_futures" in v for v in violations))
        self.assertTrue(any("unawaited_futures" in v for v in violations))
        self.assertTrue(any("SENDA_PERF" in v for v in violations))

    def test_discarded_futures_must_be_enabled(self) -> None:
        for value in ("false", "# true"):
            with self.subTest(value=value):
                _write(
                    self.root,
                    "analysis_options.yaml",
                    f"linter:\n  rules:\n    unawaited_futures: true\n    discarded_futures: {value}\n",
                )
                violations = lint.check_release_and_lint_guards(self.root)
                self.assertEqual(len(violations), 1)
                self.assertIn("discarded_futures", violations[0])

    def test_release_and_lint_guards_allow_guarded_perf(self) -> None:
        _write(
            self.root,
            "lib/perf_ok.dart",
            """
const bool perfEnabled =
    !bool.fromEnvironment('dart.vm.product') &&
    bool.fromEnvironment('SENDA_PERF');
""".lstrip(),
        )
        _write(
            self.root,
            "lib/perf_env_single.dart",
            "const bool perfEnabled = bool.fromEnvironment('SENDA_PERF');\n",
        )
        _write(
            self.root,
            "lib/perf_env_double.dart",
            'const bool perfEnabled = bool.fromEnvironment("SENDA_PERF");\n',
        )
        _write(
            self.root,
            "lib/perf_env_default_false.dart",
            "const bool perfEnabled = bool.fromEnvironment('SENDA_PERF', defaultValue: false);\n",
        )
        _write(
            self.root,
            "lib/perf/src/recorder.dart",
            "const String perfTag = 'SENDA_PERF';\n",
        )
        self.assertEqual(lint.check_release_and_lint_guards(self.root), [])

    def test_release_and_lint_guards_reject_default_true(self) -> None:
        _write(
            self.root,
            "lib/perf_bad_default.dart",
            "const bool perfEnabled = bool.fromEnvironment('SENDA_PERF', defaultValue: true);\n",
        )
        violations = lint.check_release_and_lint_guards(self.root)
        self.assertEqual(len(violations), 1)
        self.assertIn("default to true", violations[0])

    def test_widget_test_assets_flags_library_asset_outside_setup_all(self) -> None:
        _write(
            self.root,
            "test/bad_lib_test.dart",
            """
void main() {
  testWidgets('loads library', (tester) async {
    await rootBundle.loadString('assets/library/es.json');
  });
}
""".lstrip(),
        )
        violations = lint.check_widget_test_assets(self.root)
        self.assertEqual(len(violations), 1)
        self.assertIn("test/bad_lib_test.dart:3:", violations[0])

    def test_ci_scripts_and_workflows_catch_dropped_gates(self) -> None:
        _write(
            self.root,
            "scripts/check-app",
            "#!/usr/bin/env bash\ndart format --output=none --set-exit-if-changed lib test\n",
        )
        _write(self.root, "scripts/verify", "#!/usr/bin/env python3\npass\n")
        _write(self.root, ".github/workflows/verify.yml", "jobs: {}\n")
        violations = lint.check_ci_scripts_and_workflows(self.root)
        self.assertTrue(any("flutter analyze --no-pub" in v for v in violations))
        self.assertTrue(any("flutter test --no-pub" in v for v in violations))
        self.assertTrue(any("scripts/verify" in v and "test_lint_invariants.py" in v for v in violations))
        self.assertTrue(any("verify.yml" in v for v in violations))

    def test_pubspec_assets_rejects_missing_file_and_empty_dir(self) -> None:
        _write(
            self.root,
            "pubspec.yaml",
            """
name: senda
flutter:
  assets:
    - assets/course/missing.json
    - assets/empty_dir/
""".lstrip(),
        )
        (self.root / "assets/empty_dir").mkdir(parents=True, exist_ok=True)
        violations = lint.check_pubspec_assets(self.root)
        self.assertEqual(len(violations), 2)
        self.assertTrue(any("assets/course/missing.json" in v for v in violations))
        self.assertTrue(any("assets/empty_dir/" in v for v in violations))

    def test_offline_network_apis_rejects_http_client_and_allows_comments(self) -> None:
        _write(
            self.root,
            "lib/net_comment.dart",
            "// Never use HttpClient or Socket.connect\nfinal ok = 1;\n",
        )
        self.assertEqual(lint.check_offline_network_apis(self.root), [])

        _write(
            self.root,
            "lib/net_bad.dart",
            "import 'dart:io';\nfinal c = HttpClient();\nfinal s = Socket.connect('x', 80);\n",
        )
        violations = lint.check_offline_network_apis(self.root)
        self.assertEqual(len(violations), 2)
        self.assertTrue(any("HttpClient" in v for v in violations))
        self.assertTrue(any("Socket" in v for v in violations))

    def test_conflict_markers_rejects_unresolved_merge(self) -> None:
        conflict = ("<" * 7) + " HEAD\nfinal a = 1;\n" + ("=" * 7) + "\nfinal a = 2;\n" + (">" * 7) + " main\n"
        _write(self.root, "lib/conflicted.dart", conflict)
        violations = lint.check_conflict_markers(self.root)
        self.assertEqual(len(violations), 1)
        self.assertIn("lib/conflicted.dart:1:", violations[0])

    def test_cli_exits_nonzero_on_failure_and_zero_on_pass(self) -> None:
        cli = Path(__file__).with_name("lint_invariants.py")
        ok = subprocess.run(
            [sys.executable, str(cli), "--root", str(self.root)],
            capture_output=True,
            text=True,
        )
        self.assertEqual(ok.returncode, 0, ok.stderr)

        _write(self.root, "lib/bad.dart", "final s = SystemUiOverlayStyle.light;\n")
        bad = subprocess.run(
            [sys.executable, str(cli), "--root", str(self.root)],
            capture_output=True,
            text=True,
        )
        self.assertEqual(bad.returncode, 1)
        self.assertIn("SystemUiOverlayStyle", bad.stderr)


if __name__ == "__main__":
    unittest.main()
