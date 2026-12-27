"""Check the Spanish voice assets in a Flutter APK without extracting files."""

import hashlib
import json
import re
import sys
from zipfile import BadZipFile, ZIP_STORED, ZipFile


ROOT = "assets/flutter_assets/assets/"
COURSE = ROOT + "course/es.json"
CONVERSATIONS = ROOT + "conversations/es.json"
LIBRARY = ROOT + "library/es.json"
SOURCES = (COURSE, CONVERSATIONS, LIBRARY)
VOICE = "assets/voice/es/"


def unique_object(pairs):
    obj = dict(pairs)
    if len(obj) != len(pairs):
        raise ValueError
    return obj


def rows(obj, *keys):
    children = obj[keys[0]]
    if not isinstance(children, list):
        raise ValueError
    if len(keys) == 1:
        yield from children
    else:
        for child in children:
            yield from rows(child, *keys[1:])


def strings(source, doc):
    if source == COURSE:
        for item in rows(doc, "units", "lessons", "items"):
            yield item["target"]
    elif source == CONVERSATIONS:
        for turn in rows(doc, "scenes", "turns"):
            yield turn["prompt"]
            yield from rows(turn, "replies")
    else:
        for line in rows(doc, "episodes", "lines"):
            yield line["text"]


def clip(text):
    if not isinstance(text, str):
        raise ValueError
    return VOICE + hashlib.sha256(text.encode("utf-8")).hexdigest() + ".ogg"


def vorbis(stream):
    # Follow Ogg page boundaries through end-of-stream. Each page is < 66 KiB.
    packets = 0
    continued = False
    while True:
        header = stream.read(27)
        if len(header) != 27 or not header.startswith(b"OggS\x00"):
            return False
        flags = header[5]
        if (flags & 1) != continued:
            return False
        sizes = stream.read(header[26])
        if len(sizes) != header[26]:
            return False
        size = sum(sizes)
        body = stream.read(size)
        if len(body) != size:
            return False
        if not packets:
            # The 30-byte Vorbis identification packet occupies the first page.
            if flags != 2 or sizes != bytes([30]) or not body.startswith(b"\x01vorbis"):
                return False
        if sizes:
            continued = sizes[-1] == 255
            packets += sum(n < 255 for n in sizes)
        if flags & 4:
            # Three header packets and at least one complete audio packet.
            return packets >= 4 and not continued and not stream.read(1)


def report(**errors):
    print(" ".join(f"{kind}={len(paths)}" for kind, paths in errors.items()))
    for kind, paths in errors.items():
        for path in sorted(paths):
            # Arbitrary ZIP names can contain private text or terminal escapes.
            if path in SOURCES or re.fullmatch(VOICE + r"[0-9a-f]{64}\.ogg", path):
                print(kind, path)
    return int(any(errors.values()))


def verify(apk):
    entries = {}
    duplicates = set()
    for entry in apk.infolist():
        name = entry.filename
        if name != entry.orig_filename:  # Includes NUL-truncated names.
            return report(invalid={name})
        if name in entries:
            duplicates.add(name)
        entries[name] = entry
    if duplicates:
        return report(duplicate=duplicates)

    expected = set()
    for source in SOURCES:
        if source not in entries:
            if source == LIBRARY:
                continue
            return report(missing={source})
        try:
            raw = apk.read(entries[source]).decode("utf-8")
            doc = json.loads(raw, object_pairs_hook=unique_object)
            expected.update(clip(s) for s in strings(source, doc))
        except (BadZipFile, ValueError, TypeError, KeyError, RecursionError):
            return report(invalid={source})

    actual = {n for n in entries if n.startswith(VOICE) and n.lower().endswith(".ogg")}
    invalid, compressed = set(), set()
    for name in actual:
        entry = entries[name]
        if entry.compress_type != ZIP_STORED:
            compressed.add(name)
            continue
        try:
            with apk.open(entry) as stream:
                if entry.compress_size != entry.file_size or not vorbis(stream):
                    invalid.add(name)
        except (BadZipFile, EOFError, RuntimeError):
            invalid.add(name)
    print(f"expected={len(expected)} packaged={len(actual)}")
    return report(missing=expected - actual, stale=actual - expected,
                  invalid=invalid, compressed=compressed)


def main(args):
    if len(args) != 1:
        print("usage: python3 verification/audio/pack.py path/to/app.apk", file=sys.stderr)
        return 2
    try:
        with ZipFile(args[0]) as apk:
            return verify(apk)
    except Exception:
        # Never echo archive paths, codec exceptions or JSON data to logs.
        print("invalid_apk=1")
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
