###########################################################
# NextUI arqGBA Pak — the armGBA libretro core, renamed arqGBA upstream
###########################################################

# Core source
# Pinned to the armGBA 2.1 release (tag v2.1, a7eb554). Netplay.pak pairs a
# NextUI device with a spruce one only when both report the same
# library_version and state size, so spruce devices must run 2.1 too.
ARMGBA_REPO   := https://github.com/Arqulation/arqGBA.git
ARMGBA_HASH   := a7eb55418099891784e04c6a62e5d6eca103ae85
# The pak is named arqGBA, after upstream's new name. The core inside is still
# the 2.1 release, which names itself armGBA (armgba_libretro.so, EMU_EXE
# armgba, armgba_* options): Netplay.pak finds the core by those names, so
# they change only when the pak moves to a release built as arq_gba.
CORE_SONAME   := armgba_libretro.so

# Pak metadata
PAK_NAME         := arqGBA
RELEASE_FILENAME := $(PAK_NAME).pak.zip

# Directories
BUILD_DIR     := build
DIST_DIR      := $(BUILD_DIR)/release
UNIVERSAL_DIR := $(BUILD_DIR)/universal
PAK_DIR       := $(UNIVERSAL_DIR)/$(PAK_NAME).pak
CACHE_DIR     := .cache/armGBA
SENTINEL      := .cache/.armgba-$(ARMGBA_HASH)
PATCHES       := $(sort $(wildcard patches/*.patch))

# One pinned image builds the core for tg5040, tg5050, my355, and h700.
# Its glibc 2.28 sysroot is older than every supported firmware
# (tg5040/tg5050 2.33, h700 2.35, my355 2.36), and cortex-a53 code
# runs on both the A53 (tg5040, h700) and A55 (tg5050, my355) cores.
UNIVERSAL_TOOLCHAIN := ghcr.io/loveretro/tg5040-toolchain@sha256:f131c6af64029a8723d0ce8d3c2682642f5f091b04714f6beedda9bec18477ab
UNIVERSAL_FLAGS     := -mcpu=cortex-a53 -mtune=cortex-a53
GLIBC_CEILING       := 2.28

# Legacy per-platform toolchains, kept as regression oracles
TG5040_TOOLCHAIN := ghcr.io/loveretro/tg5040-toolchain:latest
TG5050_TOOLCHAIN := ghcr.io/loveretro/tg5050-toolchain:latest
MY355_TOOLCHAIN  := ghcr.io/loveretro/my355-toolchain:latest

TG5040_FLAGS := -mcpu=cortex-a53 -mtune=cortex-a53
TG5050_FLAGS := -mcpu=cortex-a55 -mtune=cortex-a55
MY355_FLAGS  := -mcpu=cortex-a55 -mtune=cortex-a55

# armGBA builds with CMake. Each image ships a toolchain file in
# $CMAKE_TOOLCHAIN_FILE that targets aarch64, so CMake picks the A64
# recompiler and NEON renderer. That file sets CMAKE_CXX_FLAGS as a plain
# variable, which would hide a -DCMAKE_CXX_FLAGS on the command line, so the
# CPU flags go in the Release flags (keeping CMake's default -O3 -DNDEBUG).
# armGBA is C-only since 2.1, so there are no C++ flags to set.
# Only the libretro core is built: the armulators submodule and the SDL app
# (ARMGBA_SDL) are not needed.
# ARMGBA_NEXTUI_MENU turns on patches/nextui-options-menu.patch, which fits
# armGBA's option visibility to NextUI's Options menu (see the patch).
# compat/gcc8-compat.h supplies the GCC 9+ features armGBA uses that the
# toolchain's GCC 8.3 lacks; it is force-included into C sources only.
RELEASE_CFLAGS = -O3 -DNDEBUG $(1) -fomit-frame-pointer -DARMGBA_NEXTUI_MENU
GCC8_COMPAT    := -include /workspace/compat/gcc8-compat.h
CMAKE_FLAGS    := -G Ninja -DCMAKE_BUILD_TYPE=Release -DARMGBA_JIT=ON -DARMGBA_SDL=OFF

# Parallel jobs inside container (auto-detect)
JOBS := $$(nproc)

###########################################################
# Phony targets
###########################################################

.PHONY: all universal verify package tg5040 tg5050 my355 matrix \
        checkout clean distclean help

all: package

help:
	@echo "NextUI arqGBA Pak build system"
	@echo ""
	@echo "Targets:"
	@echo "  make package          Build the universal core and create $(RELEASE_FILENAME)"
	@echo "  make universal        Build one core for tg5040, tg5050, my355, and h700"
	@echo "  make verify           Check the universal core's architecture, RPATH, and glibc ceiling"
	@echo "  make tg5040           Build core with the legacy TG5040 toolchain"
	@echo "  make tg5050           Build core with the legacy TG5050 toolchain"
	@echo "  make my355            Build core with the legacy MY355 toolchain"
	@echo "  make matrix           Build all three legacy cores as a regression check"
	@echo "  make checkout         Clone/update armGBA source"
	@echo "  make clean            Remove build artifacts"
	@echo "  make distclean        Remove build artifacts and cached source"

###########################################################
# Source checkout — pinned to ARMGBA_HASH for reproducibility, then
# patches/*.patch applied in order. Changing a patch checks out again.
###########################################################

checkout: $(SENTINEL)

$(SENTINEL): $(PATCHES)
	@echo "==> Checking out armGBA @ $(ARMGBA_HASH)"
	@mkdir -p .cache
	@if [ ! -d "$(CACHE_DIR)/.git" ]; then \
		git clone --depth 1 $(ARMGBA_REPO) $(CACHE_DIR); \
	fi
	@cd $(CACHE_DIR) && \
		git fetch --depth=1 origin $(ARMGBA_HASH) && \
		git checkout -f $(ARMGBA_HASH)
	@for patch in $(PATCHES); do \
		echo "==> Applying $$patch"; \
		git -C $(CACHE_DIR) apply --whitespace=nowarn "$(CURDIR)/$$patch" || exit 1; \
	done
	@rm -f .cache/.armgba-*
	@touch $(SENTINEL)

###########################################################
# Core builds — cross-compile inside Docker
###########################################################

# Usage: $(call docker_build,<toolchain-image>,<cpu-cflags>,<output-dir>)
# The container runs as the calling user so the CMake tree under build/ stays
# removable by make clean.
define docker_build
	@echo "==> Building $(CORE_SONAME) for $(3)"
	@rm -rf $(BUILD_DIR)/$(3)/cmake
	@mkdir -p $(BUILD_DIR)/$(3)
	docker run --rm \
		--user "$$(id -u):$$(id -g)" \
		-v "$(CURDIR)":/workspace \
		-w /workspace \
		$(1) \
		/bin/bash -c '\
			cmake -S $(CACHE_DIR) -B $(BUILD_DIR)/$(3)/cmake \
				$(CMAKE_FLAGS) \
				-DCMAKE_TOOLCHAIN_FILE="$$CMAKE_TOOLCHAIN_FILE" \
				-DCMAKE_C_FLAGS_RELEASE="$(call RELEASE_CFLAGS,$(2)) $(GCC8_COMPAT)" && \
			cmake --build $(BUILD_DIR)/$(3)/cmake --target armgba_libretro -j$(JOBS) && \
			$${CROSS_COMPILE}strip -o $(BUILD_DIR)/$(3)/$(CORE_SONAME) $(BUILD_DIR)/$(3)/cmake/$(CORE_SONAME) \
		'
	@echo "==> Built: $(BUILD_DIR)/$(3)/$(CORE_SONAME)"
endef

universal: $(SENTINEL)
	$(call docker_build,$(UNIVERSAL_TOOLCHAIN),$(UNIVERSAL_FLAGS),universal)

verify:
	@test -f "$(UNIVERSAL_DIR)/$(CORE_SONAME)" || \
		{ echo "Error: $(UNIVERSAL_DIR)/$(CORE_SONAME) is missing; run make universal."; exit 1; }
	@docker run --rm \
		-v "$(CURDIR)":/workspace \
		-w /workspace \
		$(UNIVERSAL_TOOLCHAIN) \
		/bin/sh scripts/verify-core.sh "$(UNIVERSAL_DIR)/$(CORE_SONAME)" $(GLIBC_CEILING)

tg5040: $(SENTINEL)
	$(call docker_build,$(TG5040_TOOLCHAIN),$(TG5040_FLAGS),tg5040)

tg5050: $(SENTINEL)
	$(call docker_build,$(TG5050_TOOLCHAIN),$(TG5050_FLAGS),tg5050)

my355: $(SENTINEL)
	$(call docker_build,$(MY355_TOOLCHAIN),$(MY355_FLAGS),my355)

matrix: tg5040 tg5050 my355

###########################################################
# Packaging — one platform-neutral Pak Store archive
###########################################################

# The ZIP holds the pak contents at its root. Pak Store extracts it into
# Emus/<current platform>/<pak.json name>.pak on the device.
# armGBA is GPL-2.0-or-later as a whole, so its license ships beside it.
package: universal
	@$(MAKE) --no-print-directory verify
	@grep -q '"release_filename": "$(RELEASE_FILENAME)"' pak.json || \
		{ echo "Error: pak.json release_filename is not $(RELEASE_FILENAME)."; exit 1; }
	@echo "==> Assembling $(PAK_NAME).pak"
	@rm -rf "$(PAK_DIR)"
	@mkdir -p "$(PAK_DIR)" "$(DIST_DIR)"
	@cp launch.sh default.cfg pak.json LICENSE "$(PAK_DIR)/"
	@cp "$(CACHE_DIR)/LICENSE" "$(PAK_DIR)/LICENSE.arqGBA"
	@cp "$(UNIVERSAL_DIR)/$(CORE_SONAME)" "$(PAK_DIR)/"
	@chmod 755 "$(PAK_DIR)/launch.sh"
	@rm -f "$(DIST_DIR)/$(RELEASE_FILENAME)"
	@cd "$(PAK_DIR)" && zip -9 -q -r "$(CURDIR)/$(DIST_DIR)/$(RELEASE_FILENAME)" . -x '.*'
	@for f in launch.sh default.cfg pak.json $(CORE_SONAME); do \
		unzip -Z1 "$(DIST_DIR)/$(RELEASE_FILENAME)" | grep -qx "$$f" || \
			{ echo "Error: $$f is missing from the archive root."; exit 1; }; \
	done
	@unzip -p "$(DIST_DIR)/$(RELEASE_FILENAME)" $(CORE_SONAME) | cmp -s - "$(UNIVERSAL_DIR)/$(CORE_SONAME)" || \
		{ echo "Error: archived core differs from $(UNIVERSAL_DIR)/$(CORE_SONAME)."; exit 1; }
	@echo "==> Done: $(DIST_DIR)/$(RELEASE_FILENAME)"

###########################################################
# Cleanup
###########################################################

clean:
	rm -rf $(BUILD_DIR)

distclean: clean
	rm -rf .cache
