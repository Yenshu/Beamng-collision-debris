---
name: researched-incremental-feature-workflow
description: Use for non-trivial feature development, refactoring, optimization, fixes, or behavior-sensitive game/engine work that must preserve correctness; enforces research-first planning, incremental implementation, validation, and concise final reporting.
---

# Researched Incremental Feature Workflow

Use this workflow for non-trivial features, cleanup/refactor passes, optimization passes, fixes, or behavior-sensitive engine/game changes. Do not use it to inflate trivial narrowly scoped requests.

## Procedure

1. **Research before designing.** Check official documentation, engine/source behavior, reference implementations, repository conventions, and existing project code when external behavior is involved. Separate verified facts from inference.
2. **Present a concrete numbered plan.** Name the exact behavior, constraints, major files/systems affected, validation method, and what will not change. Ask only about real decisions or genuinely ambiguous requirements.
3. **Implement in small increments.** Do one coherent step at a time rather than a single large rewrite. After each step, validate it and revisit the plan before continuing; adjust the plan explicitly if evidence changes.
4. **Preserve behavior unless asked otherwise.** For refactors/optimizations, use regression tests, deterministic output comparisons, hashes, snapshots, mocks, or exact behavioral checks whenever available.
5. **Give interval updates during longer work.** State the current step, meaningful findings, and any change in plan without narrating every command.
6. **Finish concisely.** Lead with the result and deliverable/PR link, then validation evidence and remaining untested risks or required user-side verification. Include exact diff/result statistics only when the user asks or when they are necessary to understand the result.

## Scope discipline

Keep narrowly scoped requests precise: modify exactly the target the user names and nothing surrounding it. If an apparently necessary change crosses into unrequested visuals, behavior, tuning, architecture, APIs, or implementation details, stop and ask instead of bundling it silently.
