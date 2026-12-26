# Development

## Project layout

- `lua/` — Vehicle Lua and Game Engine Lua runtime code
- `art/` — Debris meshes, materials, and generated PBR texture sources
- `ui/ui-vue/` — Pause-menu settings and binding cards
- `scripts/` — BeamNG mod loader script
- `tools/` — Asset generation, texture cooking, and packaging scripts
- `dev/collision_test/` — Development-only crash-test level, scenario UI, generator, and manual test notes
- `tests/` — Lua mock regression tests
- `repository/` — BeamNG Repository submission metadata

## Build assets

Regenerate deterministic mod assets:

```bash
python3 tools/generate_assets.py
```

Regenerate test-level terrain and ramps:

```bash
python3 dev/collision_test/tools/generate_collision_test_level.py
```

## Test

Run the regression suite:

```bash
python3 tests/run_lua_mocks.py
```

## Lint

Pull-request CI lints the packaged Lua code with Luacheck and the Vue/JavaScript UI with ESLint. Locally, after installing the respective tools, run:

```bash
luacheck lua scripts
npm ci
npm run lint
```

BeamNG-provided runtime globals are declared in `.luacheckrc`; Vue lint rules live in `eslint.config.js`.

## Package

Build the release zip and separate development test-harness zip:

```bash
python3 tools/package_mod.py
```

The release package is `dist/yenshu_collision_debris.zip`. The harness package is `dist/yenshu_collision_debris_test_harness.zip` and is only for development testing.

## GitHub releases

Push a tag like `v0.4.4` whose version matches `MOD_VERSION` in `lua/ge/extensions/yenshu/collision/debris.lua`. The release workflow runs the tests, builds `yenshu_collision_debris.zip`, validates its BeamNG folder layout, and publishes the zip with checksums.

Detailed architecture, validation, performance, and maintenance notes for coding agents live in `.devin/skills/beamng-collision-debris-project/SKILL.md`.
