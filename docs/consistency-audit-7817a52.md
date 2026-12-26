# Consistency audit — `main` at `7817a52`

Date: 2026-12-25  
Audited tree: `main` / `origin/main` at `7817a52` (`MOD_VERSION = "0.4.7"`)  
Scope: documentation-vs-implementation consistency, module boundaries, dead/speculative code, duplicated logic, asset/packaging rules, and hot-path performance risks.

This audit supersedes the earlier prototype audit. The current tree is a substantially evolved implementation and should not be evaluated against findings from the old flat `collisionDebris` prototype unless those findings reproduce here.

## Executive summary

The current implementation is much closer to the documented production architecture than the old prototype was. The major prototype defects are now resolved or mostly resolved: the mod uses the `yenshu_collision_debris` runtime namespace, has a modular Vehicle Lua/GE Lua layout, prewarms pooled objects at mission load, cooks PNG texture sources to DDS during packaging, keeps PNG texture sources out of the release zip, has `MOD_VERSION`, and has a committed Lua mock suite.

The remaining significant issue is not a simple implementation bug: **the repository and agent-facing instructions contain contradictory canonical naming/architecture rules**. Current code follows `.devin/skills/beamng-collision-debris-project/SKILL.md`, while `.agents/skills/beamng-reporter/beamng-reference.md` and the older user-level rules still describe the previous `collisionDebris`/`yenshu_debris_collision_` conventions. That conflict should be resolved before any agent or developer performs asset/module renames.

The main unresolved runtime risk is the experimental liquid-impact spray. It uses custom numeric particle emitter IDs in the global `BNGP_N` namespace and its datablock loading path is not covered by the mock suite or live validation evidence. Because the feature is experimental and disabled by default, this is not a release-blocking standard-effect defect, but it should be verified or explicitly accepted before the feature is considered stable.

## Validation performed

Environment note: `python` is not on this machine's Git Bash `PATH`; validation used an isolated temporary Python environment and its interpreter. That environment was outside the repository.

Passed:

- Lua mock regression suite: **19/19 passing**.
- Lua compile validation: **35 release Lua files compiled; 2 harness Lua files compiled; 0 errors**.
- Packaging completed successfully:
  - `dist/yenshu_collision_debris.zip`
    - 180 files
    - 2,975,498 bytes
    - SHA-256 `fc805566f15e2b273954c770b479bf5d849453b0e8c71db373f7c1ceb982c218`
    - zip roots exactly `art`, `lua`, `scripts`, `ui`
    - 0 PNG files, 89 DDS files
    - no `dev/` entries
    - namespaced license and notice present at `lua/ge/extensions/yenshu/collision/debris/licenses/`
  - `dist/yenshu_collision_debris_test_harness.zip`
    - 18 files
    - 250,754 bytes
    - SHA-256 `e6260fb88fcfa756ca7c370d0f62980f9e7cc589353465a3b064d14d4be4090f`
    - zip roots exactly `levels`, `ui`
    - no `dev/` entries
    - contains `levels/collision_debris_test/collision_debris_test_preview.png` and one cooked terrain DDS. The preview PNG is level preview metadata, not a cooker-suffix texture source, so it is not a release-texture violation.
- `git diff --check`: clean.
- Before writing this report, `git status --short --branch` was clean apart from ignored packaging/cache artifacts.
- Static asset validation:
  - all `.dae` files parsed as XML;
  - 0 generated identifier prefix violations relative to the current documented `yenshu_collision_debris` prefix;
  - 0 missing art assets referenced by `config.lua` (48 references checked);
  - 0 non-cooker-suffix PNG texture sources under `art/`;
  - `main.materials.json` parsed, with 30 materials;
  - 80 unique material texture references checked, 0 missing.

Not performed:

- No live BeamNG smoke test.
- No Lua allocation/GC measurement or `timeprobe()` profile.
- No in-game verification of particle datablock registration, material rendering, TSStatic visibility, or DynamicDecalMgr visuals.

The mock suite proves internal consistency under committed mocks; it does not prove current-engine runtime behavior.

## Confirmed findings, ordered by severity

### 1. High — authoritative naming and architecture instructions conflict with each other

The current authoritative repository skill says:

- runtime namespace: `yenshu_collision_debris` (`.devin/skills/beamng-collision-debris-project/SKILL.md:34`);
- GE entry: `lua/ge/extensions/yenshu/collision/debris.lua` (`SKILL.md:35`);
- Vehicle Lua entry: `lua/vehicle/extensions/auto/yenshu_collision_debris.lua` (`SKILL.md:37`);
- generated identifiers keep the `yenshu_collision_debris` prefix (`SKILL.md:124`).

The implementation follows those rules.

However `.agents/skills/beamng-reporter/beamng-reference.md` still states:

- generated identifiers must use exact prefix `yenshu_debris_collision_` (`beamng-reference.md:136`);
- entry points are `scripts/collisionDebris/modScript.lua`, `lua/ge/extensions/collisionDebris.lua`, and `lua/vehicle/extensions/auto/collisionDebris.lua` (`beamng-reference.md:228-230`);
- GE tunables live in `lua/ge/extensions/collisionDebris/config.lua` (`beamng-reference.md:231`);
- stale-install checks should use `collisionDebris.getStats().version` (`beamng-reference.md:260`).

Those paths and names do not exist in the current implementation. The same old prefix/path conventions also exist in user-level automation rules outside the repository, so an agent can be instructed to “fix” the current tree back into an obsolete layout.

This is a high-severity documentation/instruction inconsistency, not evidence that the current implementation chose the wrong namespace. The reporter skill correctly says current repository evidence wins when the compact reference conflicts (`beamng-reporter/SKILL.md:54-56`), but the stale reference still creates avoidable ambiguity.

Required resolution: decide whether `yenshu_collision_debris` is now canonical everywhere. If yes, update or remove the old `yenshu_debris_collision_`/`collisionDebris` instructions rather than renaming implementation assets back.

### 2. Medium-high — experimental spray occupies the global numeric particle namespace without documented reservation evidence

`lua/vehicle/extensions/yenshu_collision_debris/liquidSpray.lua:15-16` uses numeric particle IDs 4177 and 4178. `art/shapes/particles/yenshu_collision_debris/liquidEmitterData.json:2` and `:31` define emitters named `BNGP_4177` and `BNGP_4178`.

The project reference warns that numeric particle types map to global stock `BNGP_N` emitters and must not be invented casually because they can conflict with future game content or other mods (`beamng-reference.md:148`, `:261`). The custom emitter names are also not namespaced with `yenshu_collision_debris`, because the numeric vehicle particle API appears to require the global `BNGP_N` form.

This may be an intentional workaround required by BeamNG's particle API, and the feature is experimental and disabled by default. Nevertheless, the repository does not contain evidence that 4177/4178 are reserved, safely unused in the target game version, or accepted as project-specific IDs. The written warning and implementation therefore remain inconsistent.

Confidence: high as a documentation/policy inconsistency; medium as a runtime conflict risk.

### 3. Medium-high — liquid particle datablock loading is unverified and untested

`scripts/yenshu_collision_debris/modScript.lua:7-12` conditionally calls `loadJsonMaterialsFile(...)` for ParticleData and ParticleEmitterData JSON files and uses `scenetree.findObject("yenshu_collision_debris_oil_droplet")` / `scenetree.findObject("BNGP_4177")` as existence checks.

No committed mock test exercises this loading path. The project reference explicitly says custom particle datablock loading for a global mod must be verified before use (`beamng-reference.md:169`).

This is not yet a confirmed implementation defect: `loadJsonMaterialsFile` may accept these datablock JSON files in BeamNG, and `scenetree.findObject` may or may not find datablocks depending on how BeamNG registers them. The problem is that the implementation depends on both behaviors without committed evidence. If either assumption is wrong, the experimental feature can silently fail or reload datablocks incorrectly.

Minimum live verification needed:

1. install the release zip;
2. enable **Liquid impact spray**;
3. inspect the console for datablock errors;
4. cause a strong non-wheel body collision;
5. confirm visible oil/coolant droplets and absence of duplicate-datablock warnings.

### 4. Medium — `groundDecals.lua` still concentrates several feature-specific decal systems in one module

`lua/ge/extensions/yenshu/collision/debris/groundDecals.lua` is 398 lines. Although object pooling, lifetime, spacing, and generic placement have been correctly extracted to `groundDecalCore.lua`, the remaining file still owns feature-specific placement logic for:

- impact damage and micro-debris decals;
- oil splatter clusters;
- brake-fluid clusters;
- coolant splashes and persistent pool growth;
- scrape decals.

That is cohesive enough to avoid being an obvious maintenance emergency, but it is still a multi-responsibility feature module under the project architecture rule that multi-responsibility monoliths should be split. The file is exactly the kind of module that will keep growing as fluid and surface-evidence behavior evolves.

This is an architecture-consistency finding, not a claim that the current code is broken.

### 5. Low-medium — mod deactivation manually duplicates the extension-unload lifecycle

`lua/ge/extensions/yenshu/collision/debris.lua:261-267` handles `onModDeactivated` by directly calling `onExtensionUnloaded()` and then calling `extensions.unload("yenshu_collision_debris")`.

BeamNG's extension lifecycle already invokes `onExtensionUnloaded` as part of unloading an extension. Therefore the cleanup path can run twice. Current cleanup is mostly idempotent, so this is unlikely to be fatal, but ownership of the lifecycle is unclear and duplicate vehicle-disable broadcasts are possible.

Confidence: high structurally; low runtime severity.

### 6. Low — speculative Vehicle Lua compatibility aliases remain

`lua/vehicle/extensions/yenshu_collision_debris/util.lua` still contains fallback branches for API aliases:

- `obj.getID` then `obj.getId` (`util.lua:156-160`);
- `obj.getNodePosition` then `obj.getNodePositionRelative` (`util.lua:171-181`).

For the audited BeamNG 0.41-oriented API surface, the primary methods exist. Since the primary branch is selected first, the fallback branches are effectively unreachable in that environment. The project architecture rule says to use verified APIs/documented variance and remove proven dead compatibility branches.

This should not be changed blindly without deciding the minimum supported BeamNG version. Some powertrain fallbacks elsewhere may represent real data-shape variance and should not be lumped into this finding.

### 7. Low — Python dependency setup is undocumented

`docs/development.md` tells developers to run asset generation, tests, and packaging (`development.md:14-42`), but no dependency installation step or lockfile is present. The repository has no `requirements.txt` or `pyproject.toml` at the root.

Direct dependencies include:

- `lupa` for `tests/run_lua_mocks.py` and the documented Lua compile check;
- Pillow (`PIL`) for `tools/assetgen/*` and `dev/collision_test/tools/generate_collision_test_level.py`.

In a fresh local Python environment the test suite fails before running the Lua tests with `ModuleNotFoundError: No module named 'lupa'`; asset generation similarly requires Pillow. This is easy to work around but is a reproducible documentation/tooling mismatch.

### 8. Risk — prewarming creates a large hidden scene-object population

Prewarming is correct and is now implemented at mission load. However the configured pools imply approximately:

- debris TSStatics: 48 glass + 28 medium + 12 large + 220 small scatter = **308**;
- ground-decal TSStatics: **106**;
- coolant droplets: **16**;

for a total of about **430 hidden registered scene objects per mission**.

This is not automatically a defect: hidden objects should not render, many are tiny, and the project explicitly requires prewarming. It is nevertheless a significant scene-object/memory/lifecycle population that deserves an in-game measurement. In particular, mission-load cost, hidden-object scene graph overhead, and behavior on low-end systems are not proven by the mock suite.

### 9. Risk — vehicle-side scan costs are bounded but still nonzero

The current implementation is substantially better than a per-frame unbounded scan:

- scrape scanning is limited to a six-second post-impact window and runs at 0.12-second intervals (`scrape.lua:14-20`);
- scrape candidates are capped to at most 32 outer nodes (`scrape.lua:71-76`);
- roof scanning runs at 0.05-second intervals and only while inverted and moving (`roofSlide.lua:15-21`, `:95-180`);
- roof candidates are statically classified and capped (`roofNodes.lua:10-12`).

Remaining structural costs:

- `scrape.lua:104-118` creates probe vectors and performs surface queries for candidate nodes while the bounded window is active;
- `roofNodes.lua:106-121` creates a small result table per scanned node per scan and performs static raycasts;
- active inverted roof sliding can therefore still produce hundreds of bounded raycasts/second across up to 24 candidates, depending on lane overlap and cache reuse.

These are not confirmed performance defects. They are plausible optimization targets if live profiling shows a problem. Do not optimize speculatively without `timeprobe()`/allocation measurements.

## Positive consistency checks

These prior prototype findings are resolved in the current tree:

1. **Mission-load prewarm exists.** `onClientPostStartMission` calls `prepareLevel()` (`debris.lua:189-191`), which destroys stale state and initializes materials/pools when enabled (`debris.lua:29-52`). `onWorldReadyState` provides an additional initialization path (`debris.lua:193-197`). First-impact lazy creation is no longer the primary lifecycle path, although `ensureInitialized()` remains a useful defensive guard.
2. **Release texture packaging is now correct.** The release zip contains cooked DDS files and no PNG texture sources, while canonical material references remain `.png` cooker paths as required.
3. **The release zip layout is correct.** It opens at `art`, `lua`, `scripts`, and `ui`, not a wrapping mod folder.
4. **Harness separation is correct.** The harness zip is separate and contains only `levels` and `ui` roots.
5. **`MOD_VERSION` exists** and is `0.4.7` (`debris.lua:19`). The release workflow checks tag/version consistency.
6. **Sparks no longer use particle ID 0.** Vehicle impact particles use spark ID 1 and dust ID 12 (`impacts.lua:24-25`). Glass shards use ID 39 in the glass module according to the project mapping.
7. **Dynamic roof decals are batched.** `roofTracks.lua:141-160` groups active entries by texture and calls `Engine.Render.DynamicDecalMgr.addDecals(batch.decals, batch.count)` instead of submitting one decal at a time.
8. **Debris physics uses mutable rotation state in the moving-debris loop.** The old obvious per-frame quaternion allocation pattern has been reduced.
9. **GE ground probing is better centralized.** Height-only probing lives in `geUtils.lua`; position/normal sampling lives in `groundSurface.lua`. Vehicle-side probes are necessarily VM-local rather than forbidden cross-VM duplication.
10. **Generated identifiers and material files are internally consistent with the current project prefix.** Static validation found no missing generated art references and no material/name/`mapTo` mismatch.

## Superseded prototype findings

The following were valid findings for the old prototype snapshot but must not be reported as current defects:

- unprefixed generated mesh/material identifiers under the old expected naming scheme;
- packaging PNG texture sources directly into `collision_debris.zip`;
- missing DDS cooking;
- missing `MOD_VERSION`;
- flat/monolithic Vehicle Lua and GE Lua implementation;
- no mock test suite;
- spark particle type 0;
- one-at-a-time dynamic-decal submission in the old `groundDecals.lua` implementation;
- first-crash TSStatic pool creation as the primary initialization path.

## Items requiring live BeamNG verification

1. Whether `loadJsonMaterialsFile` correctly registers the custom `ParticleData` and `ParticleEmitterData` datablocks.
2. Whether `scenetree.findObject` is a valid existence check for those datablocks.
3. Whether `BNGP_4177`/`BNGP_4178` are safe unique IDs in the target game build.
4. Whether translucent solid materials render as intended with `translucentBlendOp = "LerpAlpha"` and factor alpha but no opacity map.
5. Whether hidden pooled TSStatics are fully render-hidden and what their scene-object overhead is.
6. Actual frame cost of moving debris, ground probes, roof scanning, and per-frame dynamic-decal resubmission.
7. Visual quality/z-fighting behavior of pooled TSStatic decal quads on varied terrain and static mesh surfaces.

## Recommended resolution order

1. Resolve the canonical naming/documentation conflict first. Do not allow future work to mix `collisionDebris`, `yenshu_debris_collision_`, and `yenshu_collision_debris` conventions unintentionally.
2. Live-test the experimental liquid spray datablock path and numeric emitter IDs, or explicitly document that the current IDs/loading mechanism are verified for the supported BeamNG version.
3. Add a small Python dependency setup section or lockfile for `lupa` and Pillow.
4. Clarify the target BeamNG version and remove or document the remaining Vehicle Lua compatibility aliases accordingly.
5. Only then consider further splitting `groundDecals.lua` or optimizing scan/object-count costs based on live measurements.

## Bottom line

The current `main` branch is internally coherent and the release/harness packaging checks pass. The most important correction needed is documentation governance, not a broad runtime rewrite: remove or update stale `collisionDebris`/`yenshu_debris_collision_` instructions so they cannot conflict with the now-canonical `yenshu_collision_debris` architecture. The only notable runtime-correctness uncertainty found is isolated to the experimental liquid spray particle datablocks and global numeric emitter IDs.
