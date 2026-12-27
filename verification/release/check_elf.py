"""Check 16 KiB ELF load alignment in an APK's arm64-v8a shared libraries."""

import argparse
import lzma
import re
import struct
import sys
import zipfile
import zlib


ELF_HEADER = struct.Struct("<16sHHIQQQIHHHHHH")
PROGRAM_HEADER = struct.Struct("<IIQQQQQQ")
ET_DYN = 3
EM_AARCH64 = 183
PT_LOAD = 1
MIN_ALIGN = 16 * 1024
CHECK_ERRORS = (
    ValueError, OSError, EOFError, RuntimeError, zipfile.BadZipFile, lzma.LZMAError, zlib.error,
)


def consume(stream, count):
    """Read through unused bytes so zipfile checks the CRC with bounded memory."""
    while count:
        chunk = stream.read(min(count, 1024 * 1024))
        if not chunk:
            raise ValueError("truncated ZIP member")
        count -= len(chunk)


def check_elf(stream, size):
    header = stream.read(ELF_HEADER.size)
    if len(header) < ELF_HEADER.size:
        raise ValueError("truncated ELF header")
    (ident, kind, machine, version, _, phoff, _, _, ehsize, phentsize,
     phnum, _, _, _) = ELF_HEADER.unpack(header)
    if ident[:7] != b"\x7fELF\x02\x01\x01" or version != 1:
        raise ValueError("expected little-endian ELF64 version 1")
    if ident[7] not in (0, 3):
        raise ValueError("expected System V or Linux ELF OS ABI")
    if kind != ET_DYN or machine != EM_AARCH64:
        raise ValueError("expected an EM_AARCH64 shared object (ET_DYN)")
    if ehsize != ELF_HEADER.size or phentsize != PROGRAM_HEADER.size:
        raise ValueError("invalid ELF or program header size")
    if phnum == 0xFFFF:
        raise ValueError("extended program header counts are unsupported")
    end = phoff + phnum * phentsize
    if phoff < ehsize or end > size:
        raise ValueError("program header table out of bounds")

    consume(stream, phoff - ehsize)
    table = stream.read(phnum * phentsize)
    if len(table) != phnum * phentsize:
        raise ValueError("truncated program header table")
    alignments = []
    for i, phdr in enumerate(PROGRAM_HEADER.iter_unpack(table)):
        p_type, _, offset, vaddr, _, filesz, memsz, align = phdr
        if p_type != PT_LOAD:
            continue
        if filesz > memsz or offset + filesz > size:
            raise ValueError(f"PT_LOAD at header {i} has invalid file bounds")
        if vaddr + memsz > (1 << 64):
            raise ValueError(f"PT_LOAD at header {i} exceeds the address space")
        if align < MIN_ALIGN or align & (align - 1):
            raise ValueError(
                f"PT_LOAD at header {i} has alignment {align} bytes "
                f"(expected a power of two of at least {MIN_ALIGN} bytes)"
            )
        if (vaddr - offset) % align:
            raise ValueError(f"PT_LOAD at header {i} has incongruent offset and address")
        alignments.append(align)
    if not alignments:
        raise ValueError("no PT_LOAD segments")
    consume(stream, size - end)
    return alignments


def check_apk(apk):
    libs = [
        entry for entry in apk.infolist()
        if re.fullmatch(r"lib/arm64-v8a/[^/]*\.so", entry.filename)
    ]
    if not libs:
        raise ValueError("no lib/arm64-v8a/*.so libraries")
    failed = False
    for entry in libs:
        try:
            with apk.open(entry) as stream:
                aligns = check_elf(stream, entry.file_size)
        except CHECK_ERRORS as exc:
            print(f"FAIL {entry.filename}: {exc}", file=sys.stderr)
            failed = True
        else:
            print(f"OK {entry.filename}: {len(aligns)} PT_LOAD, "
                  f"min alignment {min(aligns) // 1024} KiB")
    return int(failed)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", help="path to the APK")
    args = parser.parse_args(argv)
    try:
        with zipfile.ZipFile(args.apk) as apk:
            return check_apk(apk)
    except CHECK_ERRORS as exc:
        print(f"FAIL {args.apk}: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
