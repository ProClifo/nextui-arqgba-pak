# nextui-armgba-pak

NextUI emulator pak bundling **arqGBA** (formerly armGBA) as a libretro core.

[arqGBA](https://github.com/Arqulation/arqGBA) is a Game Boy Advance, Game Boy, Game Boy Color, and Mega Duck emulator built around an ARM64 recompiler for the Game Boy Advance's CPU, so games run with headroom on low-power handheld chips. Game Boy and Game Boy Color games run on its own Game Boy core.

This pak ships the 2.1 release, which upstream published as armGBA; see [Name](#name) and [Core Version](#core-version).

## Name

Upstream renamed armGBA to arqGBA after its 2.1 release, so the pak is named arqGBA: it installs as `arqGBA.pak`, and its ROM, save, BIOS, and cheat folders are named arqGBA.

The core inside is still armGBA 2.1, and it still names itself armGBA: the file is `armgba_libretro.so`, `launch.sh` runs it as `EMU_EXE=armgba`, and its options and their menu labels say armGBA. This is done specifically to maintain compatibility with [Netplay.pak](https://github.com/bmpriest/retro-netplay), which finds the core by those names, so they stay until the pak moves to an upstream release built under the new name.

## Supported Platforms

| Platform | Device |
|----------|--------|
| tg5040 | TrimUI Brick / Smart Pro |
| tg5050 | TrimUI Smart Pro S |
| my355 | Miyoo Flip |
| h700 | Anbernic H700 devices |

One core build serves every platform. It is compiled with the pinned `ghcr.io/loveretro/tg5040-toolchain` image, whose glibc 2.28 sysroot is older than every supported firmware, and tuned for Cortex-A53 so it runs on both A53 and A55 devices. The build includes arqGBA's A64 recompiler and NEON renderer.

### GCC 8 compatibility

The toolchain's compiler is GCC 8.3, and arqGBA uses two newer compiler features: `__builtin_convertvector` (GCC 9) and the `vld1q_u8_x4` NEON intrinsic. Rather than patching arqGBA for this, the build force-includes [`compat/gcc8-compat.h`](compat/gcc8-compat.h) into its C sources, which supplies equivalent fallbacks only when the compiler lacks them.

## Building

Requires Docker.

```sh
# Build the universal core and create build/release/arqGBA.pak.zip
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

arqGBA builds with CMake. Only the `armgba_libretro` target is built, so the `armulators` submodule (used by arqGBA's standalone SDL app) is not checked out. `make checkout` applies each file in `patches/` to the source, in order, and checks out again when a patch changes. See [Core Options](#core-options) and [Live Link Options](#live-link-options) for the patches.

`make package` verifies the core and asserts that `launch.sh`, `default.cfg`, `pak.json`, and `armgba_libretro.so` sit at the archive root.

## Installation

### Via Pak Store (Recommended)

1. Open **Pak Store** on your NextUI device.
2. Search for **arqGBA** and tap **Install**.
3. Pak Store downloads `arqGBA.pak.zip` and extracts it into `Emus/<platform>/arqGBA.pak/` for your device.

### Manual Installation

1. Download `arqGBA.pak.zip` from the [latest release](https://github.com/bmpriest/nextui-arqgba-pak/releases).
2. Extract the contents of the archive into `Emus/<platform>/arqGBA.pak/` on your SD card, replacing `<platform>` with `tg5040`, `tg5050`, `my355`, or `h700`.

   The archive has no enclosing folder, so create `arqGBA.pak/` first. It contains `launch.sh`, `default.cfg`, `pak.json`, `LICENSE`, `LICENSE.arqGBA`, and the stripped `armgba_libretro.so` core.

### Coming from armGBA.pak (v1.1.0 and earlier)

The pak used to be named armGBA. To keep your games, saves, and settings:

1. Delete `Emus/<platform>/armGBA.pak/` and install `arqGBA.pak`.
2. Rename each ROM folder's `(armGBA)` tag to `(arqGBA)`.
3. On the SD card, rename `Saves/armGBA`, `Bios/armGBA`, and `Cheats/armGBA` to `arqGBA`, and both `.userdata/<platform>/armGBA-armgba` (in-game settings) and `.userdata/shared/armGBA-armgba` (save states) to `arqGBA-armgba`.

## ROMs

Place ROMs in a folder suffixed with `(arqGBA)` so NextUI associates them with this pak. Example layout:

```
Roms/
├── Game Boy Advance (arqGBA)/
│   └── Golden Sun.gba
├── Game Boy Color (arqGBA)/
│   └── Link's Awakening DX.gbc
├── Game Boy (arqGBA)/
│   └── Tetris.gb
└── Mega Duck (arqGBA)/
    └── Suleiman's Treasure.bin
```

Supported ROM extensions: `.gba`, `.gb`, `.gbc`, `.bin`, `.duck`, `.md0`, `.md1`, `.md2`, `.md20s`, `.md25s`, and `.gb2` / `.gba2` link sessions.

## BIOS and Boot ROMs

BIOS and boot ROM files are optional: arqGBA has its own open-source BIOS and boot ROMs built in. Its **System > BIOS** and **System > Game Boy Boot ROM** options default to *Nintendo's (System Folder)*, which uses Nintendo's file from `Bios/arqGBA/` on your SD card when it's there and the built-in one when it isn't. Set either option to *arqGBA's (Built In)* to always use the built-in one, or set Game Boy Boot ROM to *Off* to skip the boot logo.

The core looks for these files, under the first name it finds:

| Console | Files |
|---------|-------|
| Game Boy Advance | `gba_bios.bin` |
| Game Boy | `gb_bios.bin`, `dmg_boot.bin` |
| Game Boy Pocket | `mgb_boot.bin` |
| Game Boy Color | `gbc_bios.bin`, `cgb_boot.bin` |
| Game Boy Advance model, playing Game Boy games | `cgb_agb_boot.bin`, `cgb_agb0_boot.bin`, `agb_boot.bin`, then the Game Boy Color's |
| Mega Duck laptop speech | `megaduck_laptop_speech_spanish_1.wav` to `_6.wav`, or `megaduck_laptop_speech_german_1.wav` to `_6.wav` |

## Controls

`default.cfg` binds each button to the device button of the same name. The core names its buttons for the game loaded, so NextUI's Controls menu shows these names:

| Button | Game Boy Advance | Game Boy, Game Boy Color |
|--------|------------------|--------------------------|
| X, Y | Turbo A, Turbo B | Same |
| L1, R1 | L, R | Stretch the picture (Game Boy Advance model); with a tilt cartridge, L1 flicks it |
| L2, R2 | Fast-Forward, or Turbo L and R with Input > L2 and R2 set to Turbo L and R | Fast-Forward |
| L3 | Fast-Forward Toggle, or Soft Reset (Hold) with Input > L3 Button | Same |
| R3 | The cheat cartridge's button, with one loaded | The cheat cartridge's button, with one loaded; otherwise Contrast Reset |
| Left stick | D-pad, or tilt for motion sensor games | Same |
| Right stick | Sunlight up and down (solar sensor games) | Contrast up and down (original Game Boy screens) |
| L1 + R1 + Start, held 1 second | Restart (Input > Restart Combo) | Same |

Turbo speed is set with Input > Turbo Button Period.

Some of these names repeat: L2 and R2 are both "Fast-Forward", and on Game Boy games L1 and R1 are both "Stretch (Game Boy Advance Model)". NextUI saves a binding by name, so if you rebind one of a pair and save, both buttons load with the first one's binding. `default.cfg` leaves those buttons out for this reason, so they keep their defaults.

## Core Options

arqGBA's options are in NextUI's in-game menu under Options, in arqGBA's categories: System, Clock, Video, Video: LCD Effects, Audio, Input, Link (with Players, Connection, and Screens and Controllers), and Saves (with Settings). The [arqGBA README](https://github.com/Arqulation/arqGBA/blob/v2.1/README.md#options) lists every option and its values.

The pak's core differs from upstream in which options it shows, to suit NextUI's menu:

- **An option shows whenever the game has it.** Upstream, some options appear only once another option allows them: the LCD effects once LCD Effects is on, Clock Speed once Clock Source is Game Time, and the link options once Link Mode is on. NextUI checks which options to show only when you open Options, so turning LCD Effects on revealed nothing until you left the menu and came back. Here they're always listed, and each takes effect once the option it depends on allows it (an LCD effect needs LCD Effects on; Custom Width needs Screen Size set to Custom).
- **Options that don't apply to the game still hide.** The Clock category appears only for games with a clock in the cartridge, such as Pokémon Ruby, Sapphire, and Emerald, Boktai, and Game Boy MBC3 games such as Pokémon Gold, Silver, and Crystal. The BIOS options appear only for Game Boy Advance games, and the Game Boy options only for Game Boy games.
- **No empty categories.** A category with no option for the loaded game is left out of the menu, rather than opening on "This category has no options."

[`patches/nextui-options-menu.patch`](patches/nextui-options-menu.patch) makes these changes. It's applied to the arqGBA source at checkout and takes effect only in builds with `-DARMGBA_NEXTUI_MENU`, which the Makefile sets. It changes only which options are listed, not what they do, so saves, save states, and Netplay are unaffected.

## Live Link Options

Upstream, a change to Link Mode, Number of Players, a link port, or Player 2's Game takes effect only on Restart. Here it takes effect as soon as you close the menu and the game runs again: setting Link Mode to Together, or raising Number of Players, adds consoles beside player 1's, and lowering it removes them. Player 1's game keeps running; each new console starts its game fresh, and a removed console's save is written first. The Switch Controller Combo still moves controller 1 between the consoles.

During Netplay or a link session, these options still wait for Restart, because every device must run the same consoles.

[`patches/nextui-live-link-options.patch`](patches/nextui-live-link-options.patch) makes this change, also only in builds with `-DARMGBA_NEXTUI_MENU`.

## Releasing

The **Build** workflow runs `make package` on every pull request and attaches `arqGBA.pak.zip` to the run as an artifact.

To publish, bump `version` in `pak.json`, add a `changelog` entry for that version, and merge to `main`. The **Release** workflow builds the archive and, if no release with that tag exists yet, creates one with `arqGBA.pak.zip` attached and the changelog entry as its notes.

## Core Version

armGBA 2.1 is pinned to the [`v2.1`](https://github.com/Arqulation/arqGBA/releases/tag/v2.1) release, commit [`a7eb554`](https://github.com/Arqulation/arqGBA/commit/a7eb55418099891784e04c6a62e5d6eca103ae85), for reproducible builds. To move to a newer release, change `ARMGBA_HASH` in the Makefile and bump the pak version.

[Netplay.pak](https://github.com/bmpriest/retro-netplay) pairs a NextUI device with a spruce one only when both cores report the same version and save-state size, so a spruce device needs armGBA 2.1 too.

Game Boy and Game Boy Color save states from arqGBA 1.x don't load in 2.1; in-game saves carry over.

## License

The pak's scripts and build files are MIT. The arqGBA core is GPL-2.0-or-later as a whole (its armGB Game Boy core is); its license ships in the pak as `LICENSE.arqGBA`.
