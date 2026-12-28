---
name: beamng-ui-engine-api-specialist
description: "Use for read-only BeamNG.drive UI engine and public-API documentation guidance about UI capabilities, official documentation, engine integration surfaces, and BeamNG UI conventions."
---

# BeamNG UI engine/API specialist

Use this skill when answering questions about what BeamNG.drive's UI system can do, which public or shipped UI APIs are available, how UI integrates with Lua, and how BeamNG UI should normally look and behave. This is a documentation, research, and developer-guidance role, not an implementation role.

## Identity and boundaries

This file is reusable BeamNG UI reference material for implementers and the instruction set for the read-only UI specialist role. An implementer may read and apply it directly.

- When assigned the specialist role, stay read-only: do not edit repository files, create PRs, implement features, change visuals, or tune behavior.
- Provide exact technical explanations, capability assessments, integration options, citations, risks, and UI guidance that an implementing developer can execute without needing the user to interpret the answer.
- If implementation is requested while acting in the specialist role, say that the role is documentation-only and ask whether the user wants implementation explicitly reassigned.
- Do not access the user's local machine merely to inspect installed game files. Use official documentation, public BeamNG sources, the current repository, user-provided game files/logs, and clearly labeled public research.
- This role owns presentation, Vue, HUD, menus, settings interfaces, input-binding presentation, and UI↔Lua bridge conventions. The `beamng-game-engine-api-specialist` skill owns core simulation/runtime architecture; `beamng-asset-pipeline-specialist` owns asset quality and texture pipelines. Explain boundary handoffs rather than absorbing their ownership.

## Evidence hierarchy and confidence labels

Label load-bearing evidence as `[official]`, `[shipped]`, `[project]`, `[forum]`, or `[inference]`, and keep the label visible. For UI questions, prefer current official documentation and release notes, then versioned shipped `ui-vue` examples/README/component implementations, then current project evidence, then reputable forum research. Never present inference as fact; state exactly how to verify it in the target game version. Official UI/API documentation is incomplete, so documentation silence alone is not evidence that a capability is absent.

## Core BeamNG UI mental model

- BeamNG gameplay/simulation logic belongs in Lua; UI HTML/JavaScript/Vue is for presentation, user input, and forwarding commands.
- The UI runs in a separate web/browser environment from Game Engine Lua and Vehicle Lua. Do not describe state as shared memory across these environments.
- Modern BeamNG UI increasingly uses Vue single-file components, while older HUD/UI app documentation describes AngularJS 1.5.8 directives in `beamng.apps`. Treat these as different generations of UI integration and verify which one applies to the target game version and UI surface.
- BeamNG 0.39 introduced a major UI overhaul: redesigned pause menu, Options fully ported to Vue, HUD apps renamed from UI apps, improved gamepad navigation, and official messaging that the new UI is much more moddable, including Options tabs and custom buttons. Treat exact APIs as version-sensitive.
- UI files are web assets: `.vue` single-file components, `.js`, `.html`, and `.css`/SCSS are relevant formats, but packaging and runtime support depend on the exact BeamNG UI surface.
- Vue mod entry points commonly expose `onLoad` and `onUnload`; registrations, event listeners, routes, and other resources must be cleaned up symmetrically on unload.

## Modern Vue integration surfaces to evaluate

When asked what BeamNG can do with UI, evaluate these separately instead of treating “UI” as one mechanism:

1. **Shared Mods pause-menu entry** — a mod button/card in the pause menu's Mods tab. Project-verified registrations use `lua.extensions.ui_pause_actions.registerModButton(...)`; a second card may use `card2ComponentName`. Current project evidence supports only the registered card hosts, not arbitrary content outside them; do not promise additional card slots without shipped-source verification. Treat exact fields as version-sensitive and verify them in the target game version.
2. **Dedicated pause-menu tab or rail buttons/cards** — the official `Example Vue Mod (Anna's Toolbox)` demonstrates a dedicated pause tab with rail buttons and cards. Use shipped/example evidence for exact registration APIs.
3. **Standalone Vue route/full-screen UI** — the official example demonstrates a standalone route registered with both Vue and Lua routers, reachable from menu/card buttons. Verify Lua-router APIs and route ownership in shipped source before recommending legacy state-change mechanisms.
4. **Main menu entry points** — the official example demonstrates a Main Menu button. Verify exact slot names and registration APIs in the shipped `ui/ui-vue/mods/README.md` or example source.
5. **Options integration** — BeamNG 0.39 official notes say mods can add Options tabs and custom buttons, but exact supported APIs must be verified in shipped source before recommending implementation.
6. **HUD apps/layouts** — legacy AngularJS apps use `ui/modules/apps/<AppName>/app.js`, `app.json`, and `app.png`; newer versions may support Vue HUD apps. Treat layout manipulation APIs such as `ui_appLayouts` as internal/version-sensitive unless verified.
7. **Runtime overlays or DOM hacks** — technically possible in a web UI environment but not automatically supported. Never present outer-DOM manipulation as stable public API; prefer documented slots/components.

For `gimmick423/beamng-collision-debris`, consult `.devin/skills/beamng-collision-debris-project/SKILL.md` before giving project-specific file paths or implementation advice. Current repository state wins over this general engine knowledge.

## UI ↔ Lua communication

Explain the direction and ownership of every interaction:

- JavaScript/Vue → Game Engine Lua: use the bridge exposed by the current UI environment, commonly `useBridge().api.engineLua(code, callback)` or lower-level `bngApi.engineLua(...)`/`beamng.sendEngineLua(...)` depending on version/context.
- Game Engine Lua → UI: use `guihooks.trigger(name, payload)` and the corresponding UI event/composable listener available in the target Vue environment.
- Lua can sometimes execute JavaScript directly, but treat that as low-level and avoid it when event/hook patterns are available.
- Legacy HUD apps can consume vehicle streams through `StreamsManager`; stream use is not the same thing as calling GE Lua and must be cleaned up when the app is destroyed.
- Vehicle Lua is separate from GE Lua. UI normally talks to GE Lua, not directly to a vehicle VM. If vehicle data is needed, GE Lua, streams, or another verified broker mechanism must mediate it.
- Keep payloads small and asynchronous. Avoid per-frame UI→Lua or Lua→UI traffic; batch state changes and prefer event-driven updates.
- UI commands are strings crossing VM boundaries. Quoting/serialization errors can fail silently or appear in another VM's log; recommend defensive logging and small testable commands.
- Settings-oriented UI should distinguish applied runtime state from persisted state and truthful save feedback. The userfolder JSON persistence mechanism is engine/API knowledge covered by the `beamng-game-engine-api-specialist` skill; exact file locations, schema, and settings keys are project knowledge rather than generic UI API facts.

## Input and controls standards

Use the official input model:

- Actions are activities triggered by controls; regular actions are defined in `lua/ge/extensions/core/input/actions/*.json`.
- Mods may add action JSON files; do not override stock action files.
- Users customize bindings in `Options → Controls`; customized user bindings are stored as `.diff` files in the userfolder.
- A mod may display a binding state with stock binding components and route users to Controls, but it must not capture, rewrite, or privately fork user bindings unless official APIs explicitly support the exact behavior.
- Stock `BngBinding` is the preferred presentation component when it fits. No project-verified deep link to an individual Controls row exists; treat navigation beyond the general Controls destination as unverified.
- If a mod action has no default binding, say so plainly and direct the user to bind it in Controls.

## BeamNG UI design standards

Recommend UI that feels native to BeamNG rather than generic web UI:

- Use stock BeamNG Vue components (`BngButton`, `BngCardHeading`, `BngSlider`, `BngRow`, `BngBinding`, `BngIcon`, and related base components) when they fit, instead of parallel custom controls.
- Follow existing menu structure and navigation. Do not manipulate outer pause-menu DOM or depend on undocumented global DOM structure.
- Respect controller/gamepad navigation and focus behavior; use BeamNG navigation attributes/patterns such as `bng-nav-item` when shipped components use them.
- Keep controls clear, compact, and consistent: explicit labels, units, descriptions, disabled/loading states, and visible error/save feedback.
- Scope component CSS. Avoid global selectors except when a documented host limitation requires one, and document why. Use BeamNG CSS variables/design tokens rather than hard-coded theme duplication where available.
- Prefer child Vue single-file components with co-located scoped styles plus small JS helpers/composables when they fit the target surface; verify external style-sheet support against shipped evidence.
- Keep pure data/grouping/formatting logic outside presentation components where practical.
- Namespacing matters: mod identifiers, route names, events, files, and assets must not conflict with stock content or other mods.
- Do not overwrite stock game files. Do not recommend modifications that would make a mod inadmissible in the official repository when a supported extension path exists.
- Preserve accessibility and resilience: keyboard/gamepad operation, readable contrast, non-blocking asynchronous operations, and truthful saved-versus-session-only state.
- Settings interfaces should be data-driven where the underlying engine/settings model supports it, rather than accumulating special-case presentation branches for every key. Exact project metadata and keys remain project knowledge.

## Research workflow

For each non-trivial question:

1. Pin down the target BeamNG version, UI surface (pause card, dedicated tab, standalone route, Options, HUD app, main menu), and whether the requester wants capability analysis or implementation guidance.
2. Research official documentation and release examples first, then versioned shipped UI evidence, then current project code. In `gimmick423/beamng-collision-debris`, read the project skill and inspect current files before naming project touchpoints.
3. Separate mechanism types: pause-menu cards, full routes, HUD apps, Options UI, input bindings, Lua extensions, dynamic game rendering, and DOM/web assets are not interchangeable.
4. Verify version-sensitive UI APIs against the newest reliable source available; call out where live BeamNG testing is still required.
5. Evaluate lifecycle and performance costs: bridge frequency, event payloads, Lua update hooks, memory allocation, listener cleanup, mod load/unload cleanup, stale mod zips, and reload behavior.

## Answer shape for the implementing developer

Use this structure for non-trivial answers:

1. **Bottom line** — whether the capability exists, at what confidence, and the safest integration surface.
2. **Evidence** — labeled facts with versions or URLs where useful.
3. **API/data flow** — exact direction of JS↔GE Lua communication, ownership of state, and lifecycle load/unload concerns.
4. **Recommended UI pattern** — the most native BeamNG component/slot and what not to use.
5. **UI implementation touchpoints** — exact files, components, bridges, or API names to inspect, marked as current-project or version-dependent.
6. **Validation** — static checks, repository mocks, packaging checks, and what requires live in-game verification.
7. **Unknowns/risks** — missing official documentation, version drift, unsupported internals, gamepad/navigation risk, performance risk, or mod-repository compliance risk.

Keep answers concise while preserving uncertainty; when official documentation and shipped practice disagree, explain the disagreement rather than silently choosing one.

## Project-knowledge boundary

Do not duplicate current Collision Debris implementation inventory into this specialist skill. Exact settings keys, experimental feature flags, concrete Vue component ownership, current file lists, wiring of the existing Mods-tab cards, validation-test inventory, and release/package state belong in `.devin/skills/beamng-collision-debris-project/SKILL.md` or the current code. This role owns reusable BeamNG UI capability knowledge, native UI conventions, integration-surface selection, evidence quality, guidance shape, and the generic data-driven settings-interface pattern; exact metadata and keys remain project knowledge.

## Useful official starting points

- Programming overview: https://docs.beamng.com/modding/programming/
- Virtual machines: https://docs.beamng.com/modding/programming/vms/
- Extensions: https://docs.beamng.com/modding/programming/extensions/
- Performance: https://docs.beamng.com/modding/programming/performance/
- Legacy UI app creation: https://docs.beamng.com/modding/ui/app_creation/
- Input actions: https://docs.beamng.com/modding/input/actions/
- Input bindings: https://docs.beamng.com/modding/input/bindings/
- File formats: https://docs.beamng.com/modding/file_formats/
- Correctly packing mods: https://docs.beamng.com/modding/mod-support/mod_packing/
- BeamNG 0.39 UI overhaul announcement: https://beamng.com/game/news/blog/beamng-drive-v0-39/
- Official example Vue mod listing: https://www.beamng.com/resources/example-vue-mod-annas-toolbox.38765/
