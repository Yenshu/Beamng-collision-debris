# Collision Debris

[![Release workflow](https://github.com/gimmick423/beamng-collision-debris/actions/workflows/release.yml/badge.svg)](https://github.com/gimmick423/beamng-collision-debris/actions/workflows/release.yml)
[![Latest release](https://img.shields.io/github/v/release/gimmick423/beamng-collision-debris)](https://github.com/gimmick423/beamng-collision-debris/releases)
[![License: MPL 2.0](https://img.shields.io/badge/license-MPL--2.0-blue.svg)](LICENSE)

Crash-aftermath effects for BeamNG.drive. Impacts can throw persistent glass, plastic, metal, and paint-tinted body fragments; severe crashes leave ground-impact damage marks; damaged engines, radiators, and brake hardware leave fluid spills; sliding bodywork leaves scrape marks; and inverted vehicles leave surface-aware roof-slide tracks. An optional experimental liquid-impact spray can emit visible oil and coolant droplets during strong collisions.

## Get started

1. Download the latest [release](../../releases), or [build from source](docs/development.md).
2. Copy `yenshu_collision_debris.zip` into your BeamNG.drive user folder's `mods` directory.
3. Remove older copies of the mod before testing a replacement zip.
4. Fully restart BeamNG.drive after replacing the zip.

Windows users normally use:

```text
%LOCALAPPDATA%\BeamNG.drive\<version>\mods\yenshu_collision_debris.zip
```

## Use

Crash a vehicle in freeroam. Standard effects appear only when the mod detects relevant damage or surface contact.

Open the pause menu's **Mods** tab to adjust effect lifetimes, reset settings, or manage experimental features. Experimental features are disabled by default. Enable **Liquid impact spray** there to try the current spray prototype; unlike the damage-driven fluid decals, it currently uses physical collision evidence and can emit both oil and coolant.

To clear active effects manually, bind **Collision Debris: Clear All** in **Options → Controls → Gameplay**.

Useful Game Engine Lua console commands:

```lua
yenshu_collision_debris.spawnTestImpact()
yenshu_collision_debris.clearAll()
yenshu_collision_debris.setEnabled(false)
```

## Documentation

- [Development, packaging, and releases](docs/development.md)
- [Collision test harness](dev/collision_test/docs/two-car-crash-tests.md)

## License

MPL-2.0 — see [LICENSE](LICENSE) and [NOTICE](NOTICE). Copyright (c) 2026 Yenshu. Original source code and generated art assets are licensed to the extent protected by applicable law.
