"""Package the RG DS addon with the matching source archive and build instructions."""
import hashlib
from pathlib import Path
import struct
import sys
import zipfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
DEST = ROOT / "build/nds/SaveDeck-RGDS-melonDS.zip"
PREFIX = "savedeck_app/cores/rgds/"
CORE = PREFIX + "melonds_libretro.so"


def verify(data):
    if data[:7] != b"\x7fELF\x02\x01\x01" or struct.unpack_from("<HH", data, 16) != (3, 183):
        raise ValueError("Expected a Linux AArch64 shared library")
    # Verify exported functions via .dynsym, not debug strings.
    table = struct.unpack_from("<Q", data, 40)[0]
    stride, count = struct.unpack_from("<HH", data, 58)
    sections = [struct.unpack_from("<IIQQQQIIQQ", data, table+i*stride) for i in range(count)]
    dyn, = (s for s in sections if s[1] == 11)
    strings = sections[dyn[6]][4]
    exports = set()
    for offset in range(dyn[4], dyn[4]+dyn[5], dyn[9]):
        idx, info, visibility, section = struct.unpack_from("<IBBH", data, offset)
        if section and info >> 4 and visibility == 0:
            exports.add(data[strings+idx:data.index(b"\0", strings+idx)])
    for fn in (b"retro_init", b"retro_run", b"retro_load_game", b"retro_get_memory_data",
               b"retro_serialize", b"retro_unserialize", b"retro_set_environment"):
        if fn not in exports:
            raise ValueError("Missing export " + fn.decode())
    if not any(s[1] == 15 and s[5] >= 8 for s in sections) or b"__cxa_finalize\0" not in data:
        raise ValueError("Missing unload finalizer for C++ destructors")
    for option in (b"melonds_jit_enable", b"melonds_threaded_renderer"):
        if option not in data:
            raise ValueError("Missing option " + option.decode())


def package(src, archive):
    data = (src / "melonds_libretro.so").read_bytes()
    verify(data)
    temp = src / DEST.name
    with zipfile.ZipFile(temp, "w", zipfile.ZIP_DEFLATED) as out:
        out.writestr(CORE, data)
        out.write(src / "LICENSE", PREFIX + "LICENSE")
        out.write(archive, PREFIX + "source/" + archive.name)
        for name in ("build.sh", "package_core.py", "frames.patch", "finalize.c", "README.md"):
            out.write(HERE/name, PREFIX + "source/" + name)
    temp.replace(DEST)
    print(DEST, len(data), hashlib.sha256(data).hexdigest())


if __name__ == "__main__":
    package(*(Path(p) for p in sys.argv[1:]))
