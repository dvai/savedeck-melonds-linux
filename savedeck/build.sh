#!/usr/bin/env bash
# Build an optional, independently replaceable Libretro core on macOS or Linux.
set -euo pipefail
cd "$(dirname "$0")/../.."
root="$PWD"
rev=4081e8358e66f1ea11879560be6b813dfeaab75a
sha=99950fba5385d03581f4416320ff1ba11f9f5675a1bfbca6605ff0e695b6c60a
mkdir -p build/nds
src=$(mktemp -d "$root/build/nds/work.XXXXXXXX")
archive="$root/build/nds/melonDS-$rev.tar.gz"
if [[ ! -f "$archive" ]]; then
    curl -fsSL --retry 2 "https://codeload.github.com/libretro/melonDS/tar.gz/$rev" -o "$src/upstream.tar.gz"
    mv "$src/upstream.tar.gz" "$archive"
fi
python3 -c 'import hashlib,sys
if hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest()!=sys.argv[2]: sys.exit("melonDS checksum mismatch")' "$archive" "$sha"
tar -xzf "$archive" -C "$src" --strip-components=1
patch -d "$src" -p1 < packaging/nds/frames.patch
if [[ -x build/nds-tools/ziglang/zig ]]; then
    export PATH="$root/build/nds-tools/ziglang:$PATH"
fi
export ZIG_GLOBAL_CACHE_DIR="$root/build/zig-cache" ZIG_LOCAL_CACHE_DIR="$root/build/zig-local"
[[ $(zig version) == 0.13.0 ]] || { echo "Requires Zig 0.13.0" >&2; exit 1; }
# Upstream's Unix makefile checks arm64, while uname on Linux reports aarch64.
# Explicitly include the ARM JIT.
cp packaging/nds/finalize.c "$src/"
cd "$src"
cat > tuned.mk <<'MK'
include Makefile
OBJECTS += finalize.o
$(TARGET): finalize.o
CFLAGS += -O3 -DNDEBUG -flto=thin -fno-math-errno
# Override upstream's -fno-tree-vectorize so ARM64 NEON auto-vectorization stays active
# for software 2D/3D rendering and audio mixing while keeping baseline ARMv8-A compatibility.
CXXFLAGS += -O3 -DNDEBUG -flto=thin -ftree-vectorize -fno-math-errno
LDFLAGS += -flto=thin -s
MK
# The cloud entry is shared with Cortex-A53 handhelds. Tune scheduling
# for A55 without requiring ARMv8.2 instructions.
target="-target aarch64-linux-gnu.2.31 -mcpu=generic -Xclang -tune-cpu -Xclang cortex-a55"
make -s -f tuned.mk -j"${NDS_JOBS:-4}" platform=unix ARCH=arm64 JIT_ARCH=aarch64 \
    GIT_VERSION='" 4081e83"' CC="zig cc $target" CXX="zig c++ $target"
test -s src/ARMJIT_A64/ARMJIT_Compiler.o
python3 "$root/packaging/nds/package_core.py" "$src" "$archive"
