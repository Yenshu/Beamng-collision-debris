---
name: beamng-collision-debris-project
description: BeamNG Collision Debris architecture, packaging, validation, assets, and runtime conventions; use when modifying this repository.
---

# Collision Debris Agent Context

Use this reference before changing runtime behavior, generated assets, packaging, tests, publication metadata, or module structure. Keep user requests narrowly scoped and ask before changing visuals, tuning, behavior, architecture, or APIs not required for the requested result.

## Non-negotiable project conventions

- Runtime namespace: `yenshuCollisionDebris`.
- Game Engine extension entry point: `lua/ge/extensions/yenshuCollisionDebris.lua`.
- The project GE extension name `yenshuCollisionDebris` resolves directly to that root-level lowerCamelCase file under the engine-level namespace rule documented in `beamng-game-engine-api-specialist`.
- Vehicle auto-entry point: `lua/vehicle/extensions/auto/yenshuCollisionDebris.lua`; the exact filename matters under the engine-level auto-loader rule documented in `beamng-game-engine-api-specialist`.
- Release package basename: `dist/yenshuCollisionDebris.zip` exactly.
- Update `MOD_VERSION` for packaged revision builds using lowercase revision versions such as `0.4.6-r1`; final releases must not carry revision suffixes, and `test` labels are obsolete.
- Test harness basename: `dist/yenshuCollisionDebrisTestHarness.zip` exactly.
- Do not add version numbers to distributed zip filenames.
- Do not include the development test harness in the release zip.
- Preserve generated asset bytes unless the user explicitly asks for visual/asset changes.
- New Lua, Python, JavaScript, and Vue source files must carry:
  - `Copyright (c) 2026 Yenshu`
  - `SPDX-License-Identifier: MPL-2.0`

## BeamNG engine/runtime reference

Generic BeamNG VM boundaries and communication, canonical vehicle coordinates, `vec3` FFI type validation, extension resolution, hot-path allocation/GC guidance, shape-identifier restrictions, and reload/remount behavior live in `.devin/skills/beamng-game-engine-api-specialist/SKILL.md`. Consult that skill for engine facts; this project skill keeps only Collision Debris consequences and architecture.

## Runtime architecture

- `scripts/yenshuCollisionDebris/modScript.lua` registers the GE extension with manual unload mode so it persists across map changes.
- `lua/vehicle/extensions/auto/yenshuCollisionDebris.lua` is the auto-loaded Vehicle Lua listener. It orchestrates impact, glass, fluid, scrape, and roof-slide detection, then bridges events to GE Lua.
- Vehicle helper modules live under `lua/vehicle/extensions/yenshuCollisionDebris/`:
  - `impacts.lua` — beam break/deform impact evidence and burst coalescing.
  - `glass.lua` — confirmed window/light-glass deform-group localization.
  - `coolant.lua` / `radiatorStatus.lua` / `radiatorPosition.lua` — radiator damage and coolant episode evidence.
  - `brakeFluid.lua` / `brakeFluidDamage.lua` / `wheelIdentity.lua` — wheel/brake damage evidence.
  - `scrape.lua` — post-impact ground-contact scrape detection.
  - `roofSlide.lua` / `roofNodes.lua` / `surfaceEvidence.lua` — inverted roof-slide lanes, node probing, and collision-material evidence.
  - `liquidSpray.lua` — opt-in experimental collision liquid droplets; damage-evidence integration is intentionally unfinished.
  - `fluidProbe.lua`, `engineDamage.lua`, `util.lua` — shared diagnostics and helpers.
- GE helper modules live under `lua/ge/extensions/yenshuCollisionDebris/`:
  - `config.lua` — tunables, user-facing lifetime metadata, paths, pools, physics values.
  - `settings.lua` — validated userfolder-backed settings persistence and the small GE API consumed by Vue.
  - `debrisPool.lua` / `debrisObjects.lua` / `debrisPhysics.lua` — pooled TSStatic debris lifecycle.
  - `debrisEmitters.lua` — debris/glass/scatter event routing.
  - `groundDecals.lua` / `groundDecalCore.lua` / `groundSurface.lua` — pooled surface-aligned impact/scratch/fluid decals; spacing is group-local so different evidence types may overlap while same-type duplicates do not stack.
  - `roofTracks.lua` — length-matched continuous dynamic-decal roof-slide renderer.
  - `terrainSurface.lua` — collision-material and painted-terrain surface classification.
  - `materials.lua` — BeamNG v1.5 runtime material registration before shape use.
  - `vehiclePaint.lua` — vehicle paint discovery and tolerant color-shape parsing.
  - `debrisState.lua`, `geUtils.lua`, `coolantDrips.lua` — shared state/utilities and coolant drip rendering.
- The GE entry point should own lifecycle/routing/integration only. Focused modules own rendering, pools, surface logic, tunables, and effect implementation. The Vehicle entry point should orchestrate only; detection/evidence logic belongs in vehicle helper modules.

## Effect behavior details

The mod currently simulates six visual layers. Continuous roof-slide tracks and liquid-impact spray are optional experimental features disabled by default; the other layers are standard:

1. **Impact particles** — sparks and dust puffs triggered in Vehicle Lua when beams break or severely deform. Glass particles are reserved for confirmed window/light-glass deform groups and are emitted at that exact glass location.
2. **Low-poly ground debris** — pooled `TSStatic` `.dae` fragments led by temporary medium car-part chunks and small shards (bumper corners, fender panels, grille trim, taillights, mirrors, metal/plastic shards, and scrap chunks) tinted with the vehicle paint color, plus rare large body panels whose spawn chance scales with impact intensity. Large panels persist for roughly ten seconds and slide briefly after landing. Small post-impact scatter uses mostly matte dark trim/plastic clips, sparse dull metal slivers, and vehicle-tinted paint flakes; its piece count and elongated forward debris field scale with impact intensity.
3. **Ground impact decals** — surface-aligned organic oil splatters, radiator coolant leaks, brake fluid, pure impact-damage marks, and a dark micro-debris field rendered as pooled PBR `TSStatic` quads (works on every surface including Small Grid's `GroundPlane`). Pure impact damage uses three severity tiers; the separate micro-debris field aligns with vehicle travel. Oil appears only when engine damage is detected, brake fluid only for damaged wheel/brake hardware, and coolant only when the radiator is damaged. Texture morphology and art direction are owned by `beamng-asset-pipeline-specialist`.
4. **Post-crash scrape marks** — for six seconds after an impact, outer non-wheel body nodes are checked for ground contact while the vehicle slides. Three scratch decal variants are stamped along the slide direction, rate-limited by time, travel distance, and a per-crash stamp cap so a dragging bumper does not repaint the ground every frame. Oil uses four visually distinct non-circular liquid patterns across its small and large tiers. Pattern size and structure are intensity-tiered: light impacts can leave one small slick, while severe impacts place up to three larger splatters aligned with the vehicle motion.
5. **Continuous roof-slide tracks** — experimental and disabled by default. When enabled, while the vehicle is upside down and sliding, roof-candidate nodes are probed for ground contact in left/right lanes. Consecutive contacts become length-matched projected dynamic decals, producing connected scrape and paint-transfer trails similar in structure to tire tracks. Roof-contact collision materials are classified through BeamNG's physical surface IDs, covering both mesh/static surfaces and painted terrain. Painted terrain is also classified through its ground model's numeric collision type (including aliases/custom models where BeamNG exposes them) as fallback evidence, so asphalt/concrete/cobblestone, dirt, mud, gravel/rock, grass, sand, snow, and ice can use surface-specific textures; unknown custom surfaces or positions without queryable surface evidence use the asphalt fallback.
6. **Radiator coolant leaks** — the first radiator-damage transition places an immediate coolant splash beneath the radiator, scaled by radiator damage and crash intensity (with vehicle speed as fallback evidence). If the vehicle then remains stationary for two seconds, sparse droplets fall beneath the radiator. The first droplet ground hit starts a small coolant pool at that hit position, and each later hit grows that same pool with diminishing returns. Any movement stops further dripping immediately while preserving existing puddles; later stops can start additional episodes and additional pools without removing the previous ones. Crash splashes use separate light, medium, and large variant sets; stationary dripping uses a separate scalable pool decal. Coolant texture morphology and material art direction are owned by `beamng-asset-pipeline-specialist`.

**Experimental liquid-impact spray** — when explicitly enabled in settings, strong non-wheel body collisions use physical contact evidence as instant trigger/direction evidence and emit additive velocity-oriented spark-style oil/coolant flare particles from separate nearest engine-block/radiator nodes. This layer currently does not use final engine/radiator damage gating, is disabled by default, and must remain documented as experimental until that behavior is redesigned and validated.

## Settings and UI

- Settings persist at `/settings/yenshuCollisionDebris/config.json` inside the BeamNG userfolder.
- Lifetime settings are data-driven through `config.lifetimeSettings`; do not add per-group special-case runtime branches when a generic entry can represent the setting.
- Experimental feature flags are data-driven through `config.experimentalFeatures`, persist in the same settings file under `experimentalFeatures`, and are synchronized from GE Lua to Vehicle Lua; new experimental layers must default off and use this generic path.
- Vue mod files live in `ui/ui-vue/mods/yenshuCollisionDebris/`.
- `LifetimeSettingsCard.vue` owns the lifetime card shell and Lua synchronization.
- `LifetimeSettingsGroup.vue` owns each collapsible category row.
- Pure grouping helpers live in `lifetimeSettings.js`; shared Lua bridge code lives in `luaBridge.js`.
- `ClearAllBindingCard.vue` links users to BeamNG Controls; the mod must not capture or rewrite input bindings itself.
- `SettingsActionsCard.vue` resets settings through the GE extension.
- Input action file: `lua/ge/extensions/core/input/actions/yenshuCollisionDebris.json`.
- Input action name: `yenshuCollisionDebrisClearAll`; intentionally ships without a default binding.
- The Vue components are confined to BeamNG pause-menu card hosts. Do not manipulate outer pause-menu DOM.
- External SCSS is not proven in this mod ecosystem. Prefer child Vue SFCs with co-located `<style scoped lang="scss">` plus JS helpers/composables.

## Asset inventory

- `art/shapes/collisionDebris/` — low-poly `.dae` fragments, large car-part chunks, small scatter bits, decal quads (four `decal_oil_*` splatter variants plus `decal_oil_medium`, five `decal_coolant_*` impact variants plus `decal_coolant_medium` and the stationary-pool decal, `decal_brake`, `decal_micro_debris`, three `decal_impact_*` road-damage variants, three `decal_scratch_*` variants), and BeamNG v1.5 PBR `main.materials.json`.
- `art/decals/collisionDebris/` — 512×512 PBR ground decal texture sets (`oil_a/b/c/d` plus `oil_medium`, `coolant_a/b/c/d/e` plus `coolant_medium` and `coolant_pool`, `brake_fluid`, `micro_debris`, `impact_chipped/crushed/spall`, and `scratch_a/b/c` PBR texture sets, plus standalone RGBA roof-scrape dynamic-decal textures for asphalt/fallback, dirt, mud, gravel, grass, sand, snow, and ice).

## Asset texture packaging

- Generated or regenerated Collada mesh/material identifiers must keep the lowercase snake_case `yenshu_collision_debris_` prefix. This asset/art prefix intentionally remains snake_case even though the runtime namespace is camelCase.
- The repository keeps editable PNG texture sources. Packaging cooks them to BeamNG-style DDS with pinned AMD Compressonator CLI.
- Release zips contain cooked DDS textures, not PNG texture sources.
- Material and dynamic-decal definitions intentionally keep canonical `.png` references; BeamNG resolves those references to cooked DDS at runtime. Do not rewrite them to `.dds`.
- On first build, `tools/package_mod.py` downloads a pinned Compressonator CLI release into user cache. Set `COLLISION_DEBRIS_COMPRESSONATOR` to use an existing executable.

## Packaging and release rules

Build packages with:

```bash
python3 tools/package_mod.py
```

- Release inputs: `scripts`, `lua`, `art`, `ui/ui-vue`.
- Test harness inputs: `levels` and `ui/modules` beneath `dev/collision_test/`; packaging strips that development prefix so the harness zip still opens with runtime roots `levels` and `ui`.
- Release zip root folders must be exactly valid BeamNG top-level folders: currently `art`, `lua`, `scripts`, `ui`.
- Do not place README, LICENSE, NOTICE, tests, tools, docs, dev harness sources, repository metadata, or a wrapping mod folder at zip root.
- The release zip license and notice live at `lua/ge/extensions/yenshuCollisionDebris/licenses/` because that path is inside a valid top-level folder and is uniquely namespaced.
- Do not overwrite stock game files or use unnamespaced paths/identifiers that could conflict with other mods.
- BeamNG Repository-generated `mod_info` must not be hand-authored.
- The public Repository title may remain “Collision Debris” even though the package filename is `yenshuCollisionDebris.zip`.
- Before copying a replacement test zip, remove old `collision_debris*.zip`, `yenshu_collision_debris*.zip`, and `yenshuCollisionDebris*.zip` copies plus stale unpacked copies. Multiple copies can mount together and run stale Lua.
- Fully restart BeamNG before judging package changes; the engine-level zip-remount caveat is documented in `beamng-game-engine-api-specialist`.
- `repository/submission.md` is source-side metadata only and is not included in the release zip.
- `.github/workflows/release.yml` runs on `v*` tags and manual dispatch. Tagged releases fail if the tag without the leading `v` does not exactly match `MOD_VERSION`; the workflow runs tests/Lua compilation, packages, validates the release zip, and publishes only `yenshuCollisionDebris.zip` plus checksums. The development harness zip is built as a packaging byproduct but is not attached to public GitHub releases.

## Unpacked development install

For live development, copy `scripts/`, `lua/`, `art/`, and `ui/ui-vue/` into `mods/unpacked/collision_debris/`. For harness development, copy `dev/collision_test/levels/` and `dev/collision_test/ui/modules/` separately into the same unpacked mod folder or install `dist/yenshuCollisionDebrisTestHarness.zip` beside the release zip. Press `Ctrl+L` in-game to reload Lua after editing. Shape-material bindings may still require a full restart.

Linux/Proton release path shape: `<steam_compatdata>/284160/pfx/drive_c/users/steamuser/AppData/Local/BeamNG.drive/<version>/mods/yenshuCollisionDebris.zip`.

## Development/test harness

- `dev/collision_test/levels/collision_debris_test/` is a self-contained flat concrete terrain test level with daytime lighting, one spawn point, a jump ramp, and an offset one-sided roll ramp.
- `dev/collision_test/levels/collision_debris_test/mainLevel.lua` owns the two-vehicle crash scenario state machine.
- `dev/collision_test/levels/collision_debris_test/collisionTestScenarioUi.lua` owns automatic HUD layout registration.
- `dev/collision_test/ui/modules/apps/CollisionDebrisScenario/` is the test-only HUD app for frontal/T-bone scenario selection, crash start, and restaging.
- `dev/collision_test/docs/two-car-crash-tests.md` is the manual/automated crash-test matrix.
- The harness package is development-only and must remain separate from the release zip.
- Loading **Collision Debris Test** stages two D15 pickup trucks without starting them. **Frontal** creates an offset driver-side frontal collision; **T-bone** creates a straight run into the stationary opposing truck's driver side. **Start crash** applies an instant 90 km/h velocity before throttle. The script cuts throttle at contact, brakes both trucks, and applies parking brake.
- To restage/start the selected scenario without reloading the map, use Game Engine Lua console:

  ```lua
  mainLevel.restartCollisionTest()
  ```

## Validation workflow

Keep the automated suite limited to critical project functionality: runtime behavior, asset identity/safety, settings persistence, UI integration, packaging safety, and release-critical invariants. Do not add tests for wording, documentation, exact visual tuning, or every small source change; intentional tuning/text updates should not require test-only churn.

Before opening a PR for runtime, UI, packaging, or asset changes, run the relevant committed validations from the repository root:

```bash
python3 tests/run_lua_mocks.py
python3 tools/package_mod.py
git diff --check
```

Compile-check release Lua with Python Lupa when direct Lua executables are unavailable; when changing the harness, run the same compile check over `dev/collision_test`:

```bash
python3 - <<'PY'
from pathlib import Path
from lupa import LuaRuntime
lua = LuaRuntime(unpack_returned_tuples=True)
for path in sorted(Path('lua').rglob('*.lua')):
    lua.compile(path.read_text(), name=str(path))
PY
```

For packaging validation, inspect the zip and verify:

- release root folders are exactly `art`, `lua`, `scripts`, `ui`;
- no root `LICENSE`/`NOTICE` files exist;
- `lua/ge/extensions/yenshuCollisionDebris/licenses/MPL-2.0.txt` and `NOTICE.txt` exist;
- DDS/PNG counts match expectations;
- art entries are byte-identical when the change is code-only;
- harness zip root folders are exactly `levels` and `ui`, with no `dev/` entries;
- `git diff --check` is clean.

Node 24 is available in the validation environment and CI for Vue/JavaScript linting; use `npm run lint` when changing Vue/JavaScript files. Direct `luac` is unavailable; use Lupa as above.

## Licensing

- Copyright holder spelling is exactly `Yenshu`, one word.
- Root `LICENSE` is the canonical MPL-2.0 text.
- Root `NOTICE` carries the project copyright/license notice.
- Identical copies are distributed inside the release zip under `lua/ge/extensions/yenshuCollisionDebris/licenses/`.
- README wording intentionally uses cautious scope language for generated art assets: license what rights exist “to the extent they are protected by applicable law” rather than overclaiming legal certainty.
