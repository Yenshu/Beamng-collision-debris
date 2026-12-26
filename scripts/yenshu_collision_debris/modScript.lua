-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Loads the Game Engine collision debris extension and marks it manual-unload
-- so it persists cleanly across level changes. Particle data must load before
-- the emitters that reference it.
if scenetree and not scenetree.findObject("yenshu_collision_debris_oil_droplet") then
  loadJsonMaterialsFile("art/shapes/particles/yenshu_collision_debris/liquidParticleData.json")
end
if scenetree and not scenetree.findObject("BNGP_4177") then
  loadJsonMaterialsFile("art/shapes/particles/yenshu_collision_debris/liquidEmitterData.json")
end
setExtensionUnloadMode("yenshu_collision_debris", "manual")
extensions.load("yenshu_collision_debris")
