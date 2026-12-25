# SaveDeck RG DS melonDS

Based on https://github.com/libretro/melonDS commit 4081e8358e66f1ea11879560be6b813dfeaab75a.
SaveDeck changes add cooperative video skipping and Libretro software framebuffer output.
finalize.c provides DSO-local destructor cleanup for the pinned Zig/glibc toolchain.
The core license is included in LICENSE. To rebuild from the addon, copy the contents of
source/ to packaging/nds/ in an empty directory and copy the supplied tar.gz to build/nds/.
From the directory containing packaging/ run the following commands with Python 3,
GNU Make, patch, tar and Zig 0.13.0. Without the local archive, curl fetches the pinned source.

```sh
python3 -m pip install --target build/nds-tools ziglang==0.13.0
bash packaging/nds/build.sh
```

Extract build/nds/SaveDeck-RGDS-melonDS.zip into roms/ports/ alongside SaveDeck.sh.
The cloud build uses the baseline ARM64 instruction set with Cortex-A55 tuning.
Use the in-game save when switching versions. The downloadable core uses the normal
linux-aarch64/melonds_libretro.so mirror entry. The standalone addon is optional.
