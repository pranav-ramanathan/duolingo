"""Exercise the CLI using tiny, synthetic APKs only."""

import hashlib
import json
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import unittest
import zipfile


CLI = Path(__file__).with_name("check_apk.py")
ASSETS = "assets/flutter_assets/assets"
REQUIRED = (
    "lib/arm64-v8a/libflutter.so",
    "lib/arm64-v8a/libapp.so",
    f"{ASSETS}/course/es.json",
    f"{ASSETS}/conversations/es.json",
    f"{ASSETS}/licenses/fluento.txt",
    f"{ASSETS}/fonts/OFL.txt",
)


class CheckApkTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.path = Path(directory.name) / "test release.apk"

    def write_apk(self, extra=(), omit=None, misaligned=None, compressed=None):
        with self.path.open("wb") as stream, zipfile.ZipFile(stream, "w") as apk:
            for name in (*REQUIRED, *extra):
                if name == omit:
                    continue
                info = zipfile.ZipInfo(name)
                if name.endswith(".so"):
                    # Give bad or compressed members 4 KiB but not 16 KiB alignment.
                    target = 4096 if name in (misaligned, compressed) else 0
                    start = stream.tell() + 30 + len(name.encode()) + 4
                    padding = (target - start) % 16384
                    info.extra = struct.pack("<HH", 0xCAFE, padding) + bytes(padding)
                if name == compressed:
                    info.compress_type = zipfile.ZIP_DEFLATED
                apk.writestr(info, b"test")
                info.extra = b""  # Keep padding local, out of the central directory.

    def run_cli(self, success=False):
        result = subprocess.run(
            [sys.executable, str(CLI), str(self.path)], text=True, capture_output=True
        )
        self.assertEqual(result.returncode, 0 if success else 1, result)
        report = json.loads(result.stdout)
        self.assertIs(report["ok"], success)
        self.assertEqual(bool(report["failures"]), not success)
        return report

    def test_minimal_release_and_identity(self):
        self.write_apk()
        report = self.run_cli(success=True)
        data = self.path.read_bytes()
        self.assertEqual(report["sha256"], hashlib.sha256(data).hexdigest())
        self.assertEqual(report["size_bytes"], len(data))
        self.assertEqual(report["counts"], {
            "entries": 6, "native_libraries": 2,
            "stored_libraries": 2, "aligned_libraries": 2,
        })

    def test_optional_abis_compressed_library_and_pack(self):
        plugin = "lib/x86_64/libplugin.so"
        extra = (plugin, "lib/armeabi-v7a/libapp.so", f"{ASSETS}/packs/course/fr.json")
        self.write_apk(extra=extra, compressed=plugin)
        counts = self.run_cli(success=True)["counts"]
        self.assertEqual(counts["native_libraries"], 4)
        self.assertEqual(counts["aligned_libraries"], 3)

    def test_each_required_file(self):
        for name in REQUIRED:
            with self.subTest(name=name):
                self.write_apk(omit=name, extra=("lib/x86_64/libapp.so",))
                self.assertEqual(self.run_cli()["failures"], [f"Missing entry: {name}"])

    def test_restricted_files_and_course(self):
        names = [
            "upload.JKS", "debug.keystore", "keys/signing.p12", "private.key",
            "secret.pem", ".env", ".env.local", "kernel_blob.bin",
            "vm_snapshot_data", "isolate_snapshot_data",
        ]
        forbidden = [f"assets/flutter_assets/{name}" for name in names]
        other = f"{ASSETS}/course/de.json"
        self.write_apk(extra=forbidden + [other])
        expected = [f"Forbidden file: {name}" for name in forbidden]
        expected.append(f"Unexpected course: {other}")
        self.assertCountEqual(self.run_cli()["failures"], expected)

    def test_duplicate_unrelated_entry(self):
        with self.assertWarns(UserWarning):
            self.write_apk(extra=("extra", "extra"))
        self.assertEqual(self.run_cli()["failures"], ["Duplicate entry: extra"])

    def test_misaligned_additional_library(self):
        name = "lib/x86/libother.so"
        self.write_apk(extra=(name,), misaligned=name)
        report = self.run_cli()
        self.assertIn(f"Unaligned library: {name} at byte ", report["failures"][0])
        self.assertEqual(report["counts"]["stored_libraries"], 3)
        self.assertEqual(report["counts"]["aligned_libraries"], 2)

    def test_conflicting_local_compression_method(self):
        self.write_apk(compressed=REQUIRED[0])
        with self.path.open("r+b") as stream:
            stream.seek(8)  # First local header's compression method.
            stream.write(struct.pack("<H", zipfile.ZIP_STORED))
        self.assertIn("Inconsistent local header", self.run_cli()["failures"][0])

    def test_invalid_zip_and_missing_file(self):
        self.assertIsNone(self.run_cli()["sha256"])
        self.path.write_bytes(b"bad")
        self.assertEqual(self.run_cli()["size_bytes"], 3)


if __name__ == "__main__":
    unittest.main()
