"""Render and verify Senda's Spanish Android pronunciation clips."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
from urllib.request import urlopen
from zipfile import ZIP_STORED, ZipFile

os.environ.update(OMP_NUM_THREADS="2", OPENBLAS_NUM_THREADS="1", VECLIB_MAXIMUM_THREADS="1")

import numpy as np
import soundfile as sf

TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parents[1]
PACK = ROOT / "android/app/src/main/assets/voice"
SUMS = TOOLS / "SHA256SUMS"
REVISION = "6992629d6fdfcf57cbf19cae34e747a532a390f6"
URL = f"https://huggingface.co/rhasspy/piper-voices/resolve/{REVISION}/es/es_ES/davefx/medium"
MODEL = "es_ES-davefx-medium.onnx"
PINS = {
    MODEL: "d2c9224e122321aac3c33343957fff4d0f465226cb74c66b0f520ca3f8c0dd07",
    MODEL + ".json": "7d82d069eccca0f87963bd23c33166fe1ef6d24a6b231543931bfe692397f256",
}
RATE = 22050


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def targets(assets, extras):
    course = read_json(assets / "course/es.json")
    scenes = read_json(assets / "conversations/es.json")["scenes"]
    if course["code"] != "es" or course["locale"] != "es-ES":
        raise ValueError("Expected an es-ES course")

    lines = [
        item["target"]
        for unit in course["units"]
        for lesson in unit["lessons"]
        for item in lesson["items"]
    ]
    for scene in scenes:
        for turn in scene["turns"]:
            if not isinstance(turn["replies"], list):
                raise ValueError("Expected an array of Spanish replies")
            lines.append(turn["prompt"])
            lines.extend(turn["replies"])
    library = assets / "library/es.json"
    if library.is_file():
        for episode in read_json(library)["episodes"]:
            lines.extend(line["text"] for line in episode["lines"])
    for path in extras:
        extra = read_json(path)
        if not isinstance(extra, list):
            raise ValueError(f"{path} must contain a JSON array of Spanish strings")
        lines.extend(extra)
    if not lines or any(not isinstance(s, str) or not s.strip() for s in lines):
        raise ValueError("Expected nonblank Spanish text")
    return {f"es/{hashlib.sha256(s.encode('utf-8')).hexdigest()}.ogg": s for s in lines}


def fetch_models(directory):
    directory.mkdir(parents=True, exist_ok=True)
    for name, expected in PINS.items():
        path = directory / name
        if path.exists():
            data = path.read_bytes()
        else:
            with urlopen(f"{URL}/{name}", timeout=120) as response:
                data = response.read()
        if hashlib.sha256(data).hexdigest() != expected:
            raise ValueError(f"Model checksum mismatch for {path}")
        if not path.exists():
            path.write_bytes(data)


def read_manifest(path):
    checksums = {}
    for row in path.read_text(encoding="ascii").splitlines():
        checksum, name = row.split("  ", 1)
        checksums[name] = checksum
    return checksums


def reuse_clips(lines, pack):
    saved = read_manifest(SUMS) if SUMS.is_file() else {}
    pending = lines.copy()
    for name in lines.keys() & saved.keys():
        source = PACK / name
        if source.is_file() and hashlib.sha256(source.read_bytes()).hexdigest() == saved[name]:
            shutil.copyfile(source, pack / name)
            del pending[name]
    print(f"Reused {len(lines) - len(pending)} clips, rendering {len(pending)}")
    return pending


def encoder_args(ffmpeg, bitrate="48k"):
    return [
        ffmpeg, "-v", "error", "-threads", "1",
        "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "pipe:0",
        "-c:a", "libvorbis", "-b:a", bitrate, "-fflags", "+bitexact",
        "-flags:a", "+bitexact", "-map_metadata", "-1", "-threads", "1",
        "-f", "ogg", "pipe:1",
    ]


def render(lines, work, reuse, bitrate="48k"):
    if reuse and bitrate != "48k":
        raise ValueError("--reuse is only supported with the default 48k bitrate")
    pack = work / "voice"
    (pack / "es").mkdir(parents=True, exist_ok=True)
    if reuse:
        lines = reuse_clips(lines, pack)
        if not lines:
            return

    from imageio_ffmpeg import get_ffmpeg_exe
    import onnxruntime as ort
    from piper_tts import PiperVoice, SynthesisConfig
    from piper_tts.config import PiperConfig

    models = work / "models"
    fetch_models(models)
    config = PiperConfig.from_dict(read_json(models / (MODEL + ".json")))
    options = ort.SessionOptions()
    options.intra_op_num_threads = 2
    options.inter_op_num_threads = 1
    settings = SynthesisConfig(volume=0.78, length_scale=1.03, sentence_silence=0.14)
    encode = encoder_args(get_ffmpeg_exe(), bitrate)
    for i, (name, text) in enumerate(sorted(lines.items()), 1):
        # Piper's random operators take their seed when ONNX creates the session.
        ort.set_seed(int(Path(name).stem[:7], 16))
        session = ort.InferenceSession(
            str(models / MODEL), sess_options=options, providers=["CPUExecutionProvider"]
        )
        voice = PiperVoice(session=session, config=config)
        pcm = np.concatenate([c.audio_float_array for c in voice.synthesize(text, settings)])
        result = subprocess.run(
            encode, input=pcm.astype("<f4").tobytes(), stdout=subprocess.PIPE, check=True
        )
        (pack / name).write_bytes(result.stdout)
        if i % 25 == 0 or i == len(lines):
            print(f"Rendered {i}/{len(lines)}", flush=True)


def decode(path):
    with sf.SoundFile(path) as stream:
        if (stream.format, stream.subtype, stream.samplerate, stream.channels) != (
            "OGG", "VORBIS", RATE, 1
        ):
            raise ValueError(f"Expected 22,050 Hz mono Ogg Vorbis in {path}")
        audio = stream.read(dtype="float32")
        if len(audio) != stream.frames or not np.isfinite(audio).all():
            raise ValueError(f"Incomplete or invalid samples in {path}")
    if len(audio) < RATE // 5 or np.count_nonzero(np.abs(audio) > 0.01) < RATE // 20:
        raise ValueError(f"Silent or too short: {path}")
    return len(audio), float(np.max(np.abs(audio))), float(np.sqrt(np.mean(audio**2)))


def audit(pack, lines):
    files = {p.relative_to(pack).as_posix() for p in (pack / "es").rglob("*") if not p.is_dir()}
    missing = set(lines) - files
    stale = files - set(lines)
    if missing or stale:
        raise ValueError(
            f"Missing {len(missing)} clips {sorted(missing)[:2]}, "
            f"unexpected {len(stale)} files {sorted(stale)[:2]}"
        )
    checksums = []
    frames, peaks, levels = [], [], []
    size = 0
    for name in sorted(lines):
        path = pack / name
        length, peak, rms = decode(path)
        frames.append(length)
        peaks.append(peak)
        levels.append(rms)
        data = path.read_bytes()
        size += len(data)
        checksums.append(f"{hashlib.sha256(data).hexdigest()}  {name}\n")
    print(
        f"Decoded {len(frames)} clips, {size:,} bytes, {sum(frames)/RATE:.2f} s, "
        f"range {min(frames)/RATE:.2f} to {max(frames)/RATE:.2f} s, "
        f"max peak {max(peaks):.3f}, min RMS {min(levels):.4f}"
    )
    return "".join(checksums)


def verify(pack, lines, sums, apk=None, *, allow_unused=False):
    names = set(lines)
    if allow_unused:
        names.update(read_manifest(sums))
        print(f"Checking {len(names) - len(lines)} additional clips from the manifest")
    actual = audit(pack, names)
    expected = sums.read_text(encoding="ascii")
    if actual != expected:
        changed = set(actual.splitlines()) ^ set(expected.splitlines())
        raise ValueError(f"Clip SHA-256 mismatch against {sums}: {sorted(changed)[:2]}")
    print(f"Verified {sums}")
    if apk:
        with ZipFile(apk) as archive:
            clips = [
                p.filename.removeprefix("assets/voice/")
                for p in archive.infolist()
                if p.filename.startswith("assets/voice/es/") and not p.is_dir()
            ]
            if sorted(clips) != sorted(names):
                raise ValueError(f"Native voice entries in {apk} differ from the source pack")
            for name in names:
                entry = archive.getinfo(f"assets/voice/{name}")
                if entry.compress_type != ZIP_STORED:
                    raise ValueError(f"Expected uncompressed audio for openFd: {entry.filename}")
                if archive.read(entry) != (pack / name).read_bytes():
                    raise ValueError(f"Stale audio in {entry.filename}")
        print(f"Verified {len(names)} uncompressed clips in {apk}")


def install(work, lines):
    stage = work / "voice"
    sums = work / SUMS.name
    verify(stage, lines, sums)
    if (PACK / "es").exists() or SUMS.exists():
        previous = work / "previous"
        previous.mkdir()
        if SUMS.exists():
            shutil.copyfile(SUMS, previous / SUMS.name)
        if (PACK / "es").exists():
            (previous / "voice").mkdir()
            shutil.move(PACK / "es", previous / "voice/es")
    shutil.copytree(stage / "es", PACK / "es")
    shutil.copyfile(sums, SUMS)
    verify(PACK, lines, SUMS)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["render", "verify", "install"])
    parser.add_argument(
        "--assets", type=Path, default=ROOT / "assets",
        help="directory containing Spanish course, conversations and optional library sources",
    )
    parser.add_argument("--work", type=Path, help="staging directory outside the checkout")
    parser.add_argument("--apk", type=Path, help="also verify native assets in a built APK")
    parser.add_argument(
        "--allow-unused", action="store_true",
        help="also verify manifest clips for content absent from this checkout",
    )
    parser.add_argument("--reuse", action="store_true", help="reuse verified installed clips")
    parser.add_argument(
        "--extra", type=Path, action="append", default=[],
        help="JSON array of exact Spanish strings, repeatable",
    )
    parser.add_argument("--bitrate", default="48k", choices=["32k", "48k"], help="Vorbis bitrate for rendering (default: 48k)")
    args = parser.parse_args()
    work = args.work.resolve() if args.work else None
    if not work and args.action != "verify":
        parser.error("--work is required for render and install")
    if args.apk and args.action != "verify":
        parser.error("--apk requires verify")
    if args.allow_unused and args.action != "verify":
        parser.error("--allow-unused requires verify")
    if args.reuse and args.action != "render":
        parser.error("--reuse requires render")
    if work and work.is_relative_to(ROOT):
        parser.error("--work must be outside the checkout")
    lines = targets(args.assets, args.extra)
    if args.action == "render":
        render(lines, work, args.reuse, args.bitrate)
        sums = audit(work / "voice", lines)
        (work / SUMS.name).write_text(sums, encoding="ascii")
    elif args.action == "install":
        install(work, lines)
    else:
        pack = work / "voice" if work else PACK
        sums = work / SUMS.name if work else SUMS
        verify(pack, lines, sums, args.apk, allow_unused=args.allow_unused)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, sf.LibsndfileError) as error:
        sys.exit(str(error))
