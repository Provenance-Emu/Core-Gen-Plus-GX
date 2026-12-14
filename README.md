# Core-Gen-Plus-GX

Static [Genesis Plus GX](https://github.com/ekeeke/Genesis-Plus-GX) engine for
Apple platforms, built for [Provenance](https://provenance-emu.com), the
multi-system emulator for iPhone, iPad and Apple TV
([App Store](https://apps.apple.com/us/app/provenance-app/id1596862805),
[source](https://github.com/Provenance-Emu/Provenance)). It plays Mega Drive /
Genesis, Sega CD / Mega CD, Master System, Game Gear and SG-1000 games.

Provenance's Swift and Objective-C wrappers live in the Provenance repository.
This repository builds only the emulator engine.

## Use

Add `https://github.com/Provenance-Emu/Core-Gen-Plus-GX.git` at an exact
version and depend on the `libgenesisplus` product. The module exports the
libretro API and the engine headers Provenance's bridge reads
(`shared.h` and what it includes). `genesisplus_config.h` holds the build
defines; it is part of the module, so consumers see the same structure layouts
as the engine.

| Platform | Minimum OS | Architectures |
| --- | --- | --- |
| iOS | 17 | arm64 device, arm64 and x86_64 simulator |
| tvOS | 17 | arm64 device, arm64 and x86_64 simulator |
| macOS | 14 | arm64 and x86_64 |
| Mac Catalyst | 17 | arm64 and x86_64 |
| visionOS | 1 | arm64 device and simulator |
| watchOS | 9 | arm64_32 device, arm64 and x86_64 simulator |

## Layout

- `Genesis-Plus-GX/`: submodule, Provenance's fork of the engine, pinned in
  `engine.json`.
- `provenance/`: the libretro front end Provenance maintains (`libretro.c`,
  `osd.h`) and the build configuration header.
- `engine.json`: source allowlist, compiler flags, exported headers.
- `smoke/main.m`: test program. It boots a generated Mega Drive ROM through the
  libretro API, directly and through relative and absolute M3U playlists. It
  checks the pixel format and row pitch of every frame, that blank backup RAM
  reports its full size rather than the system RAM's, and that editing the disc list keeps a valid
  selection.

Hosts must accept `RETRO_ENVIRONMENT_SET_PIXEL_FORMAT` with XRGB8888: the
engine renders 32-bit pixels, and `retro_load_game` fails rather than hand out
frames the host would misread. Provenance's bridge accepts it.

The engine's settings are the `config` global, which the host sets before
loading a game. The libretro core options are not advertised, because this
build doesn't read them.

## Build and release

The build and release tooling is shared by every `Core-*` repository and lives
in [Provenance-Emu/.github](https://github.com/Provenance-Emu/.github/tree/main/scripts/core), at the commit
pinned in `.github/workflows/package.yml`.

1. Update the submodule and `engine.json` together.
2. Merge to `master`. **Package XCFramework** builds every slice, links the
   test program for every architecture, runs it on macOS and again as a SwiftPM
   consumer, then releases that exact ZIP as the next patch version.

The release waits five minutes after the merge; a second merge in that time
cancels it and releases both together. A merge that changes only CI, docs or
`smoke/` releases nothing. For a minor or major version, run **Package
XCFramework** by hand with the tag (`vMAJOR.MINOR.PATCH`); later merges count
up from it. The first release, v0.1.0, needs this once.

The release commit points `Package.swift` at the new archive and carries the
tag. It sits on no branch, so `Package.swift` on `master` keeps naming an older
release; depend on a version tag, not on the branch.

## License

Genesis Plus GX is distributed under its own non-commercial license; see
`Genesis-Plus-GX/LICENSE.txt`, which also ships inside the XCFramework.
