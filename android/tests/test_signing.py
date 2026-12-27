"""Exercise the release gate without building an APK or using developer keys."""

import hashlib
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch


ANDROID = Path(__file__).resolve().parents[1]
SCRIPT = ANDROID.parent / "scripts/android-build"
OPT_IN = "SENDA_SIGN_RELEASE"


class SigningTests(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.home = Path(work.name).resolve()
        self.keys = self.home / ".config/senda/release"
        self.keys.mkdir(parents=True)
        self.keys.parent.chmod(0o700)
        self.keys.chmod(0o700)
        for name in ("senda.p12", "password"):
            path = self.keys / name
            path.write_text("synthetic-fixture")
            path.chmod(0o600)

    def test_script_limits_opt_in_to_release_child(self):
        # All tools are fakes, including keytool, Flutter and apksigner.
        for file in ("bin/keytool", "platform-tools/adb", "platforms/android-36/android.jar",
                     "build-tools/35.0.0/apksigner", "ndk/27.0.12077973/source.properties"):
            path = self.home / file
            path.parent.mkdir(parents=True, exist_ok=True)
            path.touch()
        certificate = b"fixture certificate"
        digest = hashlib.sha256(certificate).hexdigest()
        calls = []
        script = self.home / "project/scripts/android-build"
        root = script.parents[1]
        script.parent.mkdir(parents=True)
        shutil.copy2(SCRIPT, script)
        for file in (".metadata", "pubspec.yaml", "pubspec.lock", "android/gradlew",
                     "assets/course/es.json", "lib/main.dart"):
            path = root / file
            path.parent.mkdir(parents=True, exist_ok=True)
            path.touch()
        output = Path("build/app/outputs/flutter-apk/app-release.apk")
        qa = root / "build/qa/app-perf.apk"

        def tool(argv, **options):
            env = options.get("env", os.environ)
            calls.append((argv, env.get(OPT_IN)))
            if env.get(OPT_IN):
                self.assertEqual(env[OPT_IN], "1")
                self.assertIn("-Dorg.gradle.configuration-cache=false", env["GRADLE_OPTS"])
            self.assertNotIn("synthetic-fixture", str(argv))
            self.assertNotIn("synthetic-fixture", env.values())
            name = Path(argv[0]).name
            if name == "javac":
                return "javac 21.0.3"
            if name == "keytool":
                self.assertIn("-storepass:file", argv)
                return certificate
            if name == "apksigner":
                return f"Signer #1 certificate SHA-256 digest: {digest}"
            if "--release" in argv:
                work = options["cwd"]
                self.assertTrue((work / "lib/main.dart").is_file())
                (work / output).parent.mkdir(parents=True, exist_ok=True)
                perf = "--dart-define=SENDA_PERF=true" in argv
                (work / output).write_text("QA" if perf else "production")
            if "--version" in argv:
                return b'{"frameworkVersion":"3.35.3"}'

        self.addCleanup(os.chdir, Path.cwd())
        for command, flags in (("bootstrap", []), ("debug", []), ("release", []),
                               ("release", ["--universal"]), ("release", ["--perf"]),
                               ("release", ["--perf", "--universal"])):
            calls.clear()
            perf = "--perf" in flags
            env = dict(HOME=str(self.home), ANDROID_HOME=str(self.home),
                       JAVA_HOME=str(self.home), PATH="", SENDA_SIGN_RELEASE="1", SENDA_PERF="true")
            with self.subTest(command=command, flags=flags), patch.dict(os.environ, env, clear=True), \
                    patch.object(sys, "argv", [str(script), command, *flags]), \
                    patch("subprocess.run", tool), patch("subprocess.check_output", tool), \
                    patch("builtins.print"):
                runpy.run_path(str(script), run_name="__main__")
                flagged = [args for args, flag in calls if flag is not None]
                targets = [arg for args, _ in calls for arg in args
                           if str(arg).startswith("--target-platform")]
                arm64 = command == "release" and "--universal" not in flags
                self.assertEqual(targets, ["--target-platform=android-arm64"] if arm64 else [])
                traced = [args for args, _ in calls if "--dart-define=SENDA_PERF=true" in args]
                self.assertEqual(traced, flagged if perf else [])
                if command == "release":
                    self.assertEqual(len(flagged), 1)
                    self.assertEqual(flagged[0][:3], ["flutter", "build", "apk"])
                    self.assertIn("--release", flagged[0])
                    self.assertIn("--no-android-gradle-daemon", flagged[0])
                    self.assertNotIn("--split-per-abi", flagged[0])
                    self.assertEqual((root / output).read_text(), "production")
                    self.assertEqual(qa.exists(), perf)
                    if perf:
                        self.assertEqual(qa.read_text(), "QA")
                        self.assertEqual(list(qa.parent.iterdir()), [qa])
                else:
                    self.assertFalse(flagged)
                    self.assertFalse(any(Path(args[0]).name == "keytool" for args, _ in calls))

    def test_universal_requires_release_before_setup(self):
        for command in ("bootstrap", "debug", "init-signing"):
            with self.subTest(command=command):
                result = subprocess.run([sys.executable, SCRIPT, command, "--universal"],
                                        capture_output=True, text=True, env={"HOME": str(self.home)})
                self.assertEqual(result.returncode, 2)
                self.assertIn("--universal requires release", result.stderr)

    def test_perf_requires_explicit_release_before_any_setup(self):
        for command in ("bootstrap", "debug", "init-signing"):
            with self.subTest(command=command):
                result = subprocess.run([sys.executable, SCRIPT, command, "--perf"],
                                        capture_output=True, text=True, env={"HOME": str(self.home)})
                self.assertEqual(result.returncode, 2)
                self.assertIn("--perf requires release", result.stderr)

    def gradle(self, *tasks, opt_in=False, expect_config=False):
        # Check the Android model during configuration, before any task runs.
        probe = self.home / "probe.gradle"
        probe.write_text("""
            assert new File(System.getProperty('user.home')).canonicalPath == System.getenv('TEST_HOME')
            gradle.projectsEvaluated {
                if (gradle.parent != null) return
                def app = gradle.rootProject.project(':app')
                def allAbis = ['armeabi-v7a', 'arm64-v8a', 'x86_64'] as Set
                def arm64 = ['arm64-v8a'] as Set
                def target = app.findProperty('target-platform')
                assert app.android.buildTypes.debug.ndk.abiFilters == allAbis
                assert app.android.buildTypes.release.ndk.abiFilters == (target == 'android-arm64' ? arm64 : allAbis)
                def expected = System.getenv('EXPECT_SIGNING') == 'true'
                def config = app.android.buildTypes.release.signingConfig
                assert (config != null) == expected
                assert (app.android.signingConfigs.findByName('release') != null) == expected
                def first = app.tasks.getByName('preReleaseBuild')
                assert first.taskDependencies.getDependencies(first)*.name.contains('checkReleaseSigning')
            }
        """)
        env = os.environ.copy()
        env.setdefault("GRADLE_USER_HOME", str(Path.home() / ".gradle"))
        env.pop(OPT_IN, None)
        if opt_in:
            env[OPT_IN] = "1"
        env.update(TEST_HOME=str(self.home), EXPECT_SIGNING=str(expect_config).lower())
        result = subprocess.run(
            [ANDROID / "gradlew", "--quiet", "--no-daemon", "--no-configuration-cache",
             f"-Duser.home={self.home}", "--init-script", probe, *tasks],
            cwd=ANDROID, env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            timeout=240,
        )
        self.assertNotIn("synthetic-fixture", result.stdout)
        return result

    def test_debug_and_sync_ignore_even_an_inherited_opt_in(self):
        (self.keys / "password").chmod(0)
        for tasks in ((":app:preDebugBuild",),
                      ("help", "-Pandroid.injected.invoked.from.ide=true")):
            with self.subTest(tasks=tasks):
                result = self.gradle(*tasks, opt_in=True)
                self.assertEqual(result.returncode, 0, result.stdout)

    def test_release_gate_rejects_implicit_mixed_and_ide_requests(self):
        for extra, opt_in in (([], False), ([":app:preDebugBuild"], True),
                              (["-Pandroid.injected.invoked.from.ide=true"], True)):
            with self.subTest(extra=extra):
                result = self.gradle(":app:checkReleaseSigning", *extra, opt_in=opt_in)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("scripts/android-build release", result.stdout)

    def test_explicit_standalone_gate_checks_files(self):
        result = self.gradle(":app:checkReleaseSigning", "-Ptarget-platform=android-arm64",
                             opt_in=True, expect_config=True)
        self.assertEqual(result.returncode, 0, result.stdout)
        (self.keys / "password").unlink()
        result = self.gradle(":app:checkReleaseSigning", opt_in=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Senda release signing is missing", result.stdout)


if __name__ == "__main__":
    unittest.main()
