"""Checks for the Spanish recording pack. No model downloads or synthesis."""

import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile

import numpy as np
import soundfile as sf

import voices


class VoiceTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        for directory in ("course", "conversations", "voice/es"):
            (self.root / directory).mkdir(parents=True)
        item = {"target": "Un café, por favor.", "alternatives": ["Por favor, un café."]}
        course = {"code": "es", "locale": "es-ES", "units": [{"lessons": [{"items": [item]}]}]}
        turn = {"prompt": "¿Solo o con leche?", "replies": ["Con leche.", item["target"]]}
        (self.root / "course/es.json").write_text(json.dumps(course))
        (self.root / "conversations/es.json").write_text(json.dumps({"scenes": [{"turns": [turn]}]}))
        self.pack = self.root / "voice"
        self.sums = self.root / "SHA256SUMS"
        self.enterContext(patch.object(voices, "PACK", self.pack))
        self.enterContext(patch.object(voices, "SUMS", self.sums))

    def write_clip(self, name, seed=0):
        path = self.pack / name
        samples = np.random.default_rng(seed).uniform(-0.2, 0.2, voices.RATE // 2)
        sf.write(path, samples, voices.RATE, subtype="VORBIS")
        return path

    def test_nondefault_bitrate_cannot_reuse_existing_clips(self):
        self.assertEqual(voices.encoder_args("ffmpeg")[voices.encoder_args("ffmpeg").index("-b:a") + 1], "48k")
        self.assertEqual(voices.encoder_args("ffmpeg", "32k")[voices.encoder_args("ffmpeg").index("-b:a") + 1], "32k")
        with self.assertRaisesRegex(ValueError, "default 48k"):
            voices.render({}, self.root, True, "32k")

    def test_exact_utf8_and_all_replies(self):
        stories = self.root / "stories.json"
        radio = self.root / "radio.json"
        stories.write_text(json.dumps(["Un cafe\u0301, por favor.", "Con leche."]))
        radio.write_text(json.dumps(["Con leche. "]))
        expected = [
            "Un café, por favor.", "¿Solo o con leche?", "Con leche.",
            "Un cafe\u0301, por favor.", "Con leche. ",
        ]
        self.assertEqual(voices.targets(self.root, [stories, radio]), {
            f"es/{hashlib.sha256(s.encode('utf-8')).hexdigest()}.ogg": s for s in expected
        })

    def test_rejects_non_text_or_missing_text(self):
        extra = self.root / "extra.json"
        for value in ({"en": ["translation"]}, ["  "], [None], [123]):
            with self.subTest(value=value), self.assertRaises(ValueError):
                extra.write_text(json.dumps(value))
                voices.targets(self.root, [extra])

    def test_optional_library_includes_every_line_only_once(self):
        (self.root / "library").mkdir()
        library = {"episodes": [
            {"lines": [{"text": "Con leche."}, {"text": "¡Buenos días!"}]},
            {"lines": [{"text": "Sin azúcar.", "translation": "Without sugar."}]},
        ]}
        (self.root / "library/es.json").write_text(json.dumps(library))
        self.assertCountEqual(voices.targets(self.root, []).values(), [
            "Un café, por favor.", "¿Solo o con leche?", "Con leche.",
            "¡Buenos días!", "Sin azúcar.",
        ])

    def test_missing_and_extra_files(self):
        (self.root / "voice/es/unexpected.ogg").touch()
        with self.assertRaisesRegex(ValueError, "Missing 3 clips .*unexpected 1"):
            voices.audit(self.root / "voice", voices.targets(self.root, []))

    def test_rejects_silence_and_wrong_format(self):
        path = self.root / "clip.ogg"
        sf.write(path, np.zeros(voices.RATE), voices.RATE, subtype="VORBIS")
        with self.assertRaisesRegex(ValueError, "Silent"):
            voices.decode(path)
        sf.write(path, np.zeros(voices.RATE), voices.RATE, format="WAV")
        with self.assertRaisesRegex(ValueError, "Vorbis"):
            voices.decode(path)

    def test_fails_if_model_bytes_change(self):
        (self.root / voices.MODEL).write_bytes(b"wrong revision")
        with self.assertRaisesRegex(ValueError, "Model checksum mismatch"):
            voices.fetch_models(self.root)

    def test_reuse_only_copies_unchanged_clips(self):
        lines = voices.targets(self.root, [])
        good, damaged, missing = lines
        for name in lines:
            self.write_clip(name)
        self.sums.write_text(voices.audit(self.pack, lines))
        (self.pack / damaged).write_bytes(b"changed")
        (self.pack / missing).unlink()
        target = self.root / "stage/voice"
        (target / "es").mkdir(parents=True)
        pending = voices.reuse_clips(lines, target)
        self.assertCountEqual(pending, [damaged, missing])
        self.assertEqual([p.name for p in (target / "es").iterdir()], [Path(good).name])
        self.assertEqual((target / good).read_bytes(), (self.pack / good).read_bytes())

    def test_install_preserves_other_languages_and_saves_previous_pack(self):
        old = self.write_clip("es/old.ogg")
        self.sums.write_text(voices.audit(self.pack, ["es/old.ogg"]))
        other = self.pack / "fr/other.ogg"
        other.parent.mkdir()
        other.write_bytes(b"unchanged")
        work = self.root / "stage"
        new = work / "voice/es/new.ogg"
        new.parent.mkdir(parents=True)
        new.write_bytes(old.read_bytes())
        lines = {"es/new.ogg": "fixture"}
        (work / "SHA256SUMS").write_text(voices.audit(work / "voice", lines))
        voices.install(work, lines)
        self.assertEqual(other.read_bytes(), b"unchanged")
        self.assertFalse(old.exists())
        self.assertTrue((work / "previous/voice/es/old.ogg").exists())
        self.assertIn("es/old.ogg", (work / "previous/SHA256SUMS").read_text())
        self.assertIn("es/new.ogg", self.sums.read_text())

    def test_allow_unused_still_requires_coverage_and_verifies_extra_clips(self):
        self.write_clip("es/required.ogg")
        self.write_clip("es/future.ogg")
        current = {"es/required.ogg": "fixture"}
        self.sums.write_text(voices.audit(self.pack, [*current, "es/future.ogg"]))
        with self.assertRaisesRegex(ValueError, "unexpected 1"):
            voices.verify(self.pack, current, self.sums)
        voices.verify(self.pack, current, self.sums, allow_unused=True)
        with self.assertRaisesRegex(ValueError, "Missing 1"):
            voices.verify(self.pack, ["es/missing.ogg"], self.sums, allow_unused=True)
        self.write_clip("es/future.ogg", seed=1)
        with self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
            voices.verify(self.pack, current, self.sums, allow_unused=True)

    def test_swapped_clip_and_compressed_apk(self):
        name = "es/fixture.ogg"
        source = self.write_clip(name)
        lines = {name: "fixture"}
        self.sums.write_text(voices.audit(self.pack, lines))
        apk = self.root / "test.apk"
        for mode in (ZIP_STORED, ZIP_DEFLATED):
            with ZipFile(apk, "w", compression=mode) as archive:
                archive.write(source, f"assets/voice/{name}")
                archive.writestr("assets/voice/fr/other.ogg", b"unrelated")
            if mode == ZIP_STORED:
                voices.verify(self.pack, lines, self.sums, apk)
            else:
                with self.assertRaisesRegex(ValueError, "uncompressed"):
                    voices.verify(self.pack, lines, self.sums, apk)
        self.write_clip(name, seed=1)
        with self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
            voices.verify(self.pack, lines, self.sums)


if __name__ == "__main__":
    unittest.main()
