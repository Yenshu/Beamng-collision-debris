---
trigger: always_on
---

# Maintainer agent coordination

- Never request or use local-machine access for this project unless the user explicitly reverses this rule.
- Repository skills are local reference material. Reading or applying them does not count as starting a specialist session.
- Do not spawn paid child/subagent sessions unless the user explicitly authorizes that usage. Use existing external specialist sessions only when local repository skills are insufficient.
- Use only one external specialist session at a time. When its answer or PR is received, put that session to sleep; do not archive or delete it unless the user asks.
- Domain ownership references: `beamng-ui-engine-api-specialist` for UI/API guidance, `beamng-game-engine-api-specialist` for game-engine/API guidance, and `beamng-asset-pipeline-specialist` for asset-pipeline work.
- Use `beamng-lua-code-reviewer` for read-only post-merge review only: dead code, duplicated logic, module-boundary violations, and hot-path performance/GC. Do not use it for pre-merge review.
- Do not wait on CI or automated Devin Review unless the user asks. Do not re-enable or trigger automatic review.
