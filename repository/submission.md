# BeamNG Repository submission — Collision Debris 0.4.9

Copy these details into the BeamNG Repository upload form. This file is source-side metadata only; it is intentionally not included in the mod zip.

## Identity

- **Resource title:** `Collision Debris Release`
- **Version:** `0.4.9`
- **Displayed name:** `Collision Debris Release 0.4.9` — the Repository appends the version after the title, so do not duplicate `0.4.9` inside the title.
- **Zip filename:** `yenshu_collision_debris.zip` — keep this stable across updates; do not add the version to the filename.
- **Resource icon:** `repository/icon.png` — prepared at exactly 96×96 from the validated warning-sign artwork; `repository/icon_source.png` is the higher-resolution source.
- **License:** `Mozilla Public License 2.0 (MPL-2.0)` — copyright `Yenshu`; mention this in the overview/license field if the form provides one.

## Classification

- **Category:** `User Interface Apps` — the closest available category for Lua-driven gameplay/visual-effect mods; comparable crash/particle mods are listed there.
- **Tagline:** `Crash debris, fluid leaks, scrape marks, and roof-slide tracks.`
- **Suggested tags:** `crash`, `debris`, `damage`, `particles`, `decals`, `fluids`, `visual effects`, `crash aftermath`

## Overview draft

Collision Debris adds physical crash aftermath effects to BeamNG.drive. Impacts can throw small glass, plastic, metal, and car-colored body fragments onto the road; damaged engines, radiators, and brake hardware leave impact-scaled oil, coolant, and brake-fluid spills; sliding bodywork leaves temporary scrape marks; and inverted vehicles leave continuous surface-aware roof-slide tracks.

The main effect system works in normal freeroam and does not require any additional level or UI setup. An optional experimental liquid-impact spray can also emit visible oil and coolant droplets during strong collisions; it is disabled by default and can be enabled from the mod settings.

Standard effects are produced only when relevant vehicle damage or surface contact is detected. Fluid quantity and decal scale respond to impact severity and component damage. Debris, decals, coolant drips, and scrape-track objects use preallocated pools and lifetime cleanup to avoid unbounded scene growth. The experimental spray is different: it currently uses physical collision evidence rather than final engine/radiator damage evidence and can emit both oil and coolant.

License: Mozilla Public License 2.0 (MPL-2.0). Copyright (c) 2026 Yenshu.

## How to use

1. Install the zip in the BeamNG.drive `mods` folder or through the Repository.
2. Drive and crash vehicles normally; no additional setup is required.
3. Open the pause menu's **Mods** tab to adjust effect lifetimes, reset settings, or enable experimental features. Experimental features are disabled by default.
4. To clear active effects manually, bind **Collision Debris: Clear All** in **Options → Controls → Gameplay**.
5. Optional Game Engine Lua console commands:
   - `yenshu_collision_debris.spawnTestImpact()`
   - `yenshu_collision_debris.clearAll()`
   - `yenshu_collision_debris.setEnabled(false)`

## Required form assets

- Exactly one **96×96** resource icon; use the prepared `repository/icon.png`.
- At least **two real in-game images** uploaded through the Repository image uploader.
- Recommended screenshots: one debris/fluid aftermath close-up, one roof-slide or large-crash scene.

## Notes for reviewers

- The zip contains only approved BeamNG top-level folders: `art`, `lua`, `scripts`, and `ui`.
- Texture payloads are cooked DDS files; editable PNG sources remain outside the released archive.
- The mod does not overwrite stock game files and uses namespaced mesh/material identifiers.
