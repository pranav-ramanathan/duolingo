"""Check Senda APK filenames and 16 KiB ZIP alignment. No signing or manifest checks."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import struct
import zipfile


ASSETS = "assets/flutter_assets/assets"
COURSE = f"{ASSETS}/course"
REQUIRED = {
    "lib/arm64-v8a/libflutter.so",
    "lib/arm64-v8a/libapp.so",
    f"{COURSE}/es.json",
    f"{ASSETS}/conversations/es.json",
    f"{ASSETS}/licenses/fluento.txt",
    f"{ASSETS}/fonts/OFL.txt",
}
FORBIDDEN_NAMES = {
    "keystore", "key.properties", "keystore.properties", "private_key",
    "id_rsa", "id_dsa", "id_ecdsa", "id_ed25519",
    "kernel_blob.bin", "vm_snapshot_data", "isolate_snapshot_data",
    "vm_snapshot_instr", "isolate_snapshot_instr",
}
FORBIDDEN_SUFFIXES = (
    ".jks", ".jceks", ".keystore", ".ks", ".bks", ".p12", ".pfx", ".pkcs12",
    ".key", ".pem", ".pk8", ".p8", ".pkcs8", ".ppk", ".env", ".dill",
)
ALIGNMENT = 16 * 1024
# Local file header magic, compression method, filename and extra field lengths.
LOCAL_HEADER = struct.Struct("<4s4xH16xHH")


def data_offset(stream, info):
    # ZIP alignment padding may be absent from the central directory's extra field.
    stream.seek(info.header_offset)
    header = stream.read(LOCAL_HEADER.size)
    magic, method, name_len, extra_len = LOCAL_HEADER.unpack(header)
    if magic != b"PK\x03\x04" or method != info.compress_type:
        raise zipfile.BadZipFile(f"Inconsistent local header for {info.filename}")
    return stream.tell() + name_len + extra_len


def check_members(archive, stream, counts, failures):
    seen = set()
    members = archive.infolist()
    counts["entries"] = len(members)
    for info in members:
        name = info.filename
        if name in seen:
            failures.append(f"Duplicate entry: {name}")
        seen.add(name)
        if info.is_dir():
            continue
        # Validate local names and bounds without decompressing payloads.
        with archive.open(info):
            pass
        parent, _, leaf = name.rpartition("/")
        lower = leaf.casefold()
        if (
            lower in FORBIDDEN_NAMES
            or lower.endswith(FORBIDDEN_SUFFIXES)
            or lower.startswith(".env.")
        ):
            failures.append(f"Forbidden file: {name}")
        if parent == COURSE and lower.endswith(".json") and leaf != "es.json":
            failures.append(f"Unexpected course: {name}")
        if not lower.endswith(".so"):
            continue
        counts["native_libraries"] += 1
        offset = data_offset(stream, info)
        if info.compress_type != zipfile.ZIP_STORED:
            continue
        counts["stored_libraries"] += 1
        if offset % ALIGNMENT:
            failures.append(f"Unaligned library: {name} at byte {offset} (need 16 KiB)")
        else:
            counts["aligned_libraries"] += 1

    for name in sorted(REQUIRED - seen):
        failures.append(f"Missing entry: {name}")


def check_apk(path: Path) -> dict:
    counts = {
        "entries": 0,
        "native_libraries": 0,
        "stored_libraries": 0,
        "aligned_libraries": 0,
    }
    failures = []
    report = {
        "size_bytes": None, "sha256": None, "counts": counts, "failures": failures,
    }
    try:
        with path.open("rb") as stream:
            report["size_bytes"] = os.fstat(stream.fileno()).st_size
            report["sha256"] = hashlib.file_digest(stream, "sha256").hexdigest()
            with zipfile.ZipFile(stream) as archive:
                check_members(archive, stream, counts, failures)
    except (OSError, ValueError, RuntimeError, struct.error, zipfile.BadZipFile) as exc:
        failures.append(f"Cannot inspect APK: {exc}")
    report["ok"] = not failures
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    report = check_apk(parser.parse_args().apk)
    print(json.dumps(report, sort_keys=True))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
