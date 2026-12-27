"""Exercise the CLI with synthetic APKs and small, framed Ogg test packets."""

import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import warnings
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile


SCRIPT = Path(__file__).resolve().with_name("pack.py")
ROOT = "assets/flutter_assets/assets/"
COURSE = ROOT + "course/es.json"
TALK = ROOT + "conversations/es.json"
LIBRARY = ROOT + "library/es.json"
WORDS = ("sí", "si\u0301", " sí ", "privado")


def clip(word):
    return "assets/voice/es/" + hashlib.sha256(word.encode()).hexdigest() + ".ogg"


def page(flags, *packets):
    header = b"OggS\0" + bytes([flags]) + bytes(20) + bytes([len(packets)])
    return header + bytes(map(len, packets)) + b"".join(packets)


ID = page(2, b"\x01vorbis" + bytes(23))
HEADERS = ID + page(0, b"\x03vorbis", b"\x05vorbis")
OGG = HEADERS + page(4, b"\x00audio")


class PackTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.apk = Path(tmp.name) / "privado.apk"
        self.files = {clip(word): OGG for word in WORDS}
        lesson = {"items": [{"target": WORDS[0]}, {"target": WORDS[0]}]}
        self.files[COURSE] = json.dumps({"units": [{"lessons": [lesson]}]})
        turn = {"prompt": WORDS[1], "replies": WORDS[2:]}
        self.files[TALK] = json.dumps({"scenes": [{"turns": [turn]}]})

    def check(self, *messages, status=1, duplicate=None, deflate=None, corrupt=False):
        if corrupt:
            self.apk.write_bytes(b"privado")
        else:
            with ZipFile(self.apk, "w") as apk:
                if duplicate:
                    apk.writestr(duplicate, b"privado")
                with warnings.catch_warnings():
                    warnings.simplefilter("ignore", UserWarning)
                    for name, data in self.files.items():
                        mode = ZIP_DEFLATED if name == deflate else ZIP_STORED
                        apk.writestr(name, data, mode)
        result = subprocess.run([sys.executable, SCRIPT, self.apk], cwd=self.apk.parent,
                                capture_output=True, text=True)
        self.assertEqual(result.stderr, "")
        self.assertEqual(result.returncode, status, result.stdout)
        for word in WORDS:
            self.assertNotIn(word, result.stdout)
        for message in messages:
            self.assertIn(message, result.stdout)
        self.assertEqual(list(self.apk.parent.iterdir()), [self.apk])

    def test_exact_strings_reuse_and_optional_library(self):
        self.files["assets/voice/en/other.ogg"] = b""
        self.check("expected=4 packaged=4", status=0, deflate=COURSE)
        self.files[LIBRARY] = json.dumps({"episodes": [{"lines": [{"text": "ñ"}]}]})
        self.check("missing=1", clip("ñ"))
        self.files[clip("ñ")] = OGG
        self.check("expected=5 packaged=5", status=0)

    def test_combined_failures(self):
        missing, compressed, invalid, _ = map(clip, WORDS)
        del self.files[missing]
        self.files[clip("extra")] = OGG
        self.files[invalid] = b""
        self.check("missing=1 stale=1 invalid=1 compressed=1", "missing " + missing,
                   "stale " + clip("extra"), "invalid " + invalid,
                   "compressed " + compressed, deflate=compressed)

    def test_bad_pages_and_truncation(self):
        name = clip(WORDS[-1])
        for bad in (b"OggS", ID[:27], ID, OGG[:-1], b"nope" + OGG[4:],
                    ID[:5] + b"\x06" + ID[6:], HEADERS + page(4),
                    HEADERS + page(4, b"x", bytes(255)),
                    OGG.replace(b"vorbis", b"xxxxxx", 1)):
            with self.subTest(length=len(bad)):
                self.files[name] = bad
                self.check("invalid=1", name)
        self.files[name] = HEADERS + page(0, bytes(255)) + page(5, b"x")
        self.check(status=0)

    def test_duplicates_cannot_hide_behind_valid_entries(self):
        for name in (COURSE, TALK, clip(WORDS[0])):
            with self.subTest(name=name):
                self.check("duplicate=1", name, duplicate=name)

    def test_required_sources(self):
        for name in (COURSE, TALK):
            original = self.files.pop(name)
            self.check("missing=1", name)
            self.files[name] = original

    def test_private_names(self):
        self.check("invalid_apk=1", corrupt=True)
        self.files["assets/voice/es/privado.ogg"] = OGG
        self.check("stale=1")

    def test_malformed_sources(self):
        for name, data in ((LIBRARY, b"\xff"), (LIBRARY, '{"privado":'),
                           (COURSE, '{"units":[],"units":[]}'),
                           (TALK, '{"scenes":[{"turns":[{"prompt":0,"replies":[]}]}]}'),
                           (TALK, '{"scenes":[{"turns":[{"prompt":"x","replies":"y"}]}]}')):
            with self.subTest(name=name), patch.dict(self.files, {name: data}):
                self.check("invalid=1", name)


if __name__ == "__main__":
    unittest.main()
