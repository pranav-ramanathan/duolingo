"""Exercise the command with synthetic ELF files in temporary APKs."""

import struct
import subprocess
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path


CHECKER = Path(__file__).with_name("check_elf.py")
LIB = "lib/arm64-v8a/libdemo.so"


def segment(align=16384, *, kind=1, offset=0, addr=0, filesz=176, memsz=256):
    return struct.pack("<II6Q", kind, 5, offset, addr, 0, filesz, memsz, align)


def elf(*segments, machine=183, kind=3, phoff=64, osabi=0):
    ident = b"\x7fELF\x02\x01\x01" + bytes([osabi])
    header = struct.pack(
        "<16sHHI3QI6H", ident, kind, machine, 1, 0, phoff, 0, 0,
        64, 56, len(segments), 0, 0, 0,
    )
    return (header.ljust(phoff, b"\0") + b"".join(segments)).ljust(256, b"\0")


class CheckElfTests(unittest.TestCase):
    def setUp(self):
        self.apk = Path(self.enterContext(tempfile.TemporaryDirectory())) / "app.apk"

    def run_checker(self):
        return subprocess.run(
            [sys.executable, str(CHECKER), str(self.apk)], capture_output=True, text=True
        )

    def check_apk(self, entries, compression=zipfile.ZIP_STORED):
        with zipfile.ZipFile(self.apk, "w", compression) as apk:
            for name, data in entries.items():
                apk.writestr(name, data)
        return self.run_checker()

    def test_valid_libraries(self):
        second = segment(65536, offset=192, addr=65536 + 192, filesz=64)
        other = "lib/arm64-v8a/libother.so"
        entries = {
            LIB: elf(segment(), second),
            other: elf(segment(65536), segment(8, kind=4), phoff=80, osabi=3),
            "lib/x86_64/libother.so": b"ignored",
            "lib/arm64-v8a/nested/libignored.so": b"ignored",
        }
        for method in (zipfile.ZIP_STORED, zipfile.ZIP_DEFLATED):
            with self.subTest(method=method):
                result = self.check_apk(entries, method)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(len(result.stdout.splitlines()), 2)
                self.assertIn(f"{LIB}: 2 PT_LOAD, min alignment 16 KiB", result.stdout)
                self.assertIn(f"{other}: 1 PT_LOAD, min alignment 64 KiB", result.stdout)

    def test_bad_headers(self):
        good = elf(segment())
        for label, data in {
            "truncated header": good[:63],
            "truncated table": good[:119],
            "magic": b"BAD!" + good[4:],
            "ELF32": good[:4] + b"\x01" + good[5:],
            "big endian": good[:5] + b"\x02" + good[6:],
            "wrong identification version": good[:6] + b"\x02" + good[7:],
            "wrong OS ABI": elf(segment(), osabi=9),
            "x86_64": elf(segment(), machine=62),
            "executable": elf(segment(), kind=2),
            "wrong ELF version": good[:20] + b"\x02" + good[21:],
            "table overlaps header": elf(segment(), phoff=0),
            "wrong header size": good[:52] + b"\x20" + good[53:],
            "wrong entry size": good[:54] + b"\x20" + good[55:],
            "extended count": good[:56] + b"\xff\xff" + good[58:],
        }.items():
            with self.subTest(label=label):
                result = self.check_apk({LIB: data})
                self.assertEqual(result.returncode, 1)
                self.assertIn(f"FAIL {LIB}", result.stderr)

    def test_bad_segments(self):
        for label, data in {
            "zero": elf(segment(0)),
            "4 KiB": elf(segment(4096)),
            "not power of two": elf(segment(24576)),
            "incongruent at 64 KiB": elf(segment(65536, addr=16384)),
            "past EOF": elf(segment(offset=128, addr=128)),
            "file exceeds memory": elf(segment(memsz=100)),
            "address overflow": elf(segment(addr=2**64 - 16384, memsz=16385)),
            "no headers": elf(),
            "no load": elf(segment(kind=4)),
        }.items():
            with self.subTest(label=label):
                result = self.check_apk({LIB: data})
                self.assertEqual(result.returncode, 1)
                self.assertIn("PT_LOAD", result.stderr)

    def test_bad_second_load_does_not_skip_next_library(self):
        other = "lib/arm64-v8a/libgood.so"
        result = self.check_apk({LIB: elf(segment(), segment(4096)), other: elf(segment())})
        self.assertEqual(result.returncode, 1)
        self.assertIn(f"FAIL {LIB}", result.stderr)
        self.assertIn("4096", result.stderr)
        self.assertIn(f"OK {other}", result.stdout)

    def test_corrupt_member_payload(self):
        data = elf(segment()) + bytes(8192)
        with zipfile.ZipFile(self.apk, "w") as apk:
            apk.writestr(LIB, data)
        raw = self.apk.read_bytes()
        self.apk.write_bytes(raw.replace(data, data[:-1] + b"x", 1))
        result = self.run_checker()
        self.assertEqual(result.returncode, 1)
        self.assertIn(f"FAIL {LIB}", result.stderr)
        self.assertIn("CRC", result.stderr)

    def test_corrupt_compression_header(self):
        other = "lib/arm64-v8a/libgood.so"
        with zipfile.ZipFile(self.apk, "w", zipfile.ZIP_LZMA) as apk:
            apk.writestr(LIB, elf(segment()))
            start = len(apk.getinfo(LIB).FileHeader())
            apk.writestr(other, elf(segment()))
        raw = bytearray(self.apk.read_bytes())
        raw[start + 4] = 255  # Invalid first LZMA property after the ZIP compression header.
        self.apk.write_bytes(raw)
        result = self.run_checker()
        self.assertEqual(result.returncode, 1)
        self.assertIn(f"FAIL {LIB}", result.stderr)
        self.assertNotIn("Traceback", result.stderr)
        self.assertIn(f"OK {other}", result.stdout)

    def test_no_arm64_libraries(self):
        result = self.check_apk({"lib/x86/libdemo.so": elf(segment())})
        self.assertEqual(result.returncode, 1)
        self.assertIn("no lib/arm64-v8a/*.so", result.stderr)

    def test_invalid_or_missing_apk(self):
        for data in (None, b"not a zip"):
            with self.subTest(data=data):
                if data is not None:
                    self.apk.write_bytes(data)
                result = self.run_checker()
                self.assertEqual(result.returncode, 1)
                self.assertIn(f"FAIL {self.apk}", result.stderr)


if __name__ == "__main__":
    unittest.main()
