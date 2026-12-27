# Check a release APK

Run all three commands from the repository root with Python 3.12 or later.
Each takes one path to a local APK and uses only the standard library.
Replace the example path with the APK you plan to ship.

```sh
apk=build/app/outputs/flutter-apk/app-release.apk
python3 -B verification/release/check_apk.py "$apk"
python3 -B verification/release/check_elf.py "$apk"
python3 -B verification/audio/pack.py "$apk"
```

Each command exits with status 0 on success, 1 for a failed check or
unreadable APK, and 2 for incorrect arguments. The commands inspect the APK
without installing the app or writing extracted files. `scripts/verify` runs
their tests with synthetic archives, so CI needs no APK.

## APK contents and ZIP alignment

`check_apk.py` prints a JSON report with `ok`, `failures`, `size_bytes`,
`sha256`, and entry and library counts. It requires ARM64 `libapp.so` and
`libflutter.so`. Under `assets/flutter_assets/assets/` it also requires
`course/es.json`, `conversations/es.json`, `licenses/fluento.txt`, and
`fonts/OFL.txt`.

The check rejects duplicate entries, other JSON files directly under
`course/`, and filenames associated with signing keys, environment files,
or Flutter debug builds. It checks the data offset of every uncompressed
`.so` for 16 KiB ZIP alignment. Compressed libraries count toward the total
but skip the alignment check.

The filename checks cannot detect secrets inside files. Verify the signature
and Android manifest separately.

## ARM64 ELF alignment

`check_elf.py` reads each `lib/arm64-v8a/*.so` inside the APK, including
compressed libraries. It prints the number of `PT_LOAD` segments and the
smallest alignment for each library. Every load segment needs a power-of-two
alignment of at least 16 KiB. Its file offset and virtual address must have
the same remainder modulo that alignment.

The check fails if it finds no ARM64 libraries, a malformed ELF header,
invalid segment bounds, or a library with no load segments. Other ABIs are
outside its scope. Passing both alignment checks does not verify runtime
behavior on a device with 16 KiB pages.

## Offline Spanish audio

`pack.py` derives the expected recordings from the **APK's own JSON**.
It reads course item targets, conversation prompts and replies, and episode
line text when `library/es.json` is present. Identical strings share a clip.
Each filename is the lowercase SHA-256 digest of the exact UTF-8 text under
`assets/voice/es/`, with the extension `.ogg`. Whitespace and Unicode
normalization affect the digest.

The report counts expected and packaged clips and lists missing, stale,
invalid, or ZIP-compressed clips. Duplicate archive entries and unreadable
source data also fail the check. The checker inspects Ogg page framing and
Vorbis identification. It does not decode audio or verify spoken words.
An older APK can pass with fewer clips if they cover its bundled content.
