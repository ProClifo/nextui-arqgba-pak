# nextui-armgba-pak

NextUI emulator pak bundling **armGBA** as a libretro core.

[armGBA](https://github.com/MagnominusGit/armGBA) is a Game Boy Advance, Game Boy, Game Boy Color, and Mega Duck emulator built around an ARM64 recompiler for the Game Boy Advance's CPU, so games run with headroom on low-power handheld chips. Game Boy and Game Boy Color games run on armGB, armGBA's own Game Boy core.

This pak ships armGBA 2.1; see [Core Version](#core-version) for what that means for Netplay with spruce.

## Supported Platforms

| Platform | Device |
|----------|--------|
| tg5040 | TrimUI Brick / Smart Pro |
| tg5050 | TrimUI Smart Pro S |
| my355 | Miyoo Flip |
| h700 | Anbernic H700 devices |

One core build serves every platform. It is compiled with the pinned `ghcr.io/loveretro/tg5040-toolchain` image, whose glibc 2.28 sysroot is older than every supported firmware, and tuned for Cortex-A53 so it runs on both A53 and A55 devices. The build includes armGBA's A64 recompiler and NEON renderer.

### GCC 8 compatibility

The toolchain's compiler is GCC 8.3, and armGBA uses two newer compiler features: `__builtin_convertvector` (GCC 9) and the `vld1q_u8_x4` NEON intrinsic. Rather than patching armGBA, the build force-includes [`compat/gcc8-compat.h`](compat/gcc8-compat.h) into its C sources, which supplies equivalent fallbacks only when the compiler lacks them.

## Building

Requires Docker.

```sh
# Build the universal core and create build/release/armGBA.pak.zip
make package

# Build the universal core only
make universal

# Check the core's architecture, RPATH, and glibc ceiling
make verify

# Optional legacy per-platform builds, kept as regression checks
make matrix

# Clean build artifacts (preserves cached source)
make clean

# Clean everything including cached source
make distclean
```

armGBA builds with CMake. Only the `armgba_libretro` target is built, so the `armulators` submodule (used by armGBA's standalone SDL app) is not checked out.

`make package` verifies the core and asserts that `launch.sh`, `default.cfg`, `pak.json`, and `armgba_libretro.so` sit at the archive root.

## Installation

### Via Pak Store (Recommended)

1. Open **Pak Store** on your NextUI device.
2. Search for **armGBA** and tap **Install**.
3. Pak Store downloads `armGBA.pak.zip` and extracts it into `Emus/<platform>/armGBA.pak/` for your device.

### Manual Installation

1. Download `armGBA.pak.zip` from the [latest release](https://github.com/bmpriest/nextui-armgba-pak/releases).
2. Extract the contents of the archive into `Emus/<platform>/armGBA.pak/` on your SD card, replacing `<platform>` with `tg5040`, `tg5050`, `my355`, or `h700`.

   The archive has no enclosing folder, so create `armGBA.pak/` first. It contains `launch.sh`, `default.cfg`, `pak.json`, `LICENSE`, `LICENSE.armGBA`, and the stripped `armgba_libretro.so` core.

## ROMs

Place ROMs in a folder suffixed with `(armGBA)` so NextUI associates them with this pak. Example layout:

```
Roms/
├── Game Boy Advance (armGBA)/
│   └── Golden Sun.gba
├── Game Boy Color (armGBA)/
│   └── Link's Awakening DX.gbc
├── Game Boy (armGBA)/
│   └── Tetris.gb
└── Mega Duck (armGBA)/
    └── Suleiman's Treasure.bin
```

Supported ROM extensions: `.gba`, `.gb`, `.gbc`, `.bin`, `.duck`, `.md0`, `.md1`, `.md2`, `.md20s`, `.md25s`, and `.gb2` / `.gba2` link sessions.

> **BIOS note:** BIOS and boot ROM files are optional; armGBA has its own open-source BIOS and boot ROMs built in. To use Nintendo's, place `gba_bios.bin`, `gb_bios.bin`, or `gbc_bios.bin` in the `Bios/armGBA/` folder on your SD card and set the matching option (System > BIOS / Game Boy Boot ROM) to Nintendo's.

## Releasing

The **Build** workflow runs `make package` on every pull request and attaches `armGBA.pak.zip` to the run as an artifact.

To publish, bump `version` in `pak.json`, add a `changelog` entry for that version, and merge to `main`. The **Release** workflow builds the archive and, if no release with that tag exists yet, creates one with `armGBA.pak.zip` attached and the changelog entry as its notes.

## Core Version

armGBA 2.1 is pinned to the [`v2.1`](https://github.com/MagnominusGit/armGBA/releases/tag/v2.1) release, commit [`a7eb554`](https://github.com/MagnominusGit/armGBA/commit/a7eb55418099891784e04c6a62e5d6eca103ae85), for reproducible builds. To move to a newer release, change `ARMGBA_HASH` in the Makefile and bump the pak version.

[Netplay.pak](https://github.com/bmpriest/retro-netplay) pairs a NextUI device with a spruce one only when both cores report the same version and save-state size, so a spruce device needs armGBA 2.1 too.

Game Boy and Game Boy Color save states from armGBA 1.x don't load in 2.1; in-game saves carry over.

## License

The pak's scripts and build files are MIT. The armGBA core is GPL-2.0-or-later as a whole (its armGB Game Boy core is); its license ships in the pak as `LICENSE.armGBA`.
