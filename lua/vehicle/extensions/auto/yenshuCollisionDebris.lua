-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Vehicle Lua extension (auto-loaded for every spawned vehicle).
-- Listens for structural crash events (beam breaks and severe deformations),
-- emits immediate impact particles, coalesces per-frame bursts, and forwards
-- impact telemetry to the Game Engine `yenshuCollisionDebris` extension.

local M = {}

local MIN_BEAM_BREAK_ENERGY = 1500
local MIN_DEFORM_RATIO = 0.08

-- Built-in BeamNG particle IDs: sparks (1), dust/smoke puff (12), glass shards (39).
-- Glass shards are reserved for confirmed glass/light breakage only.

local enabled = true
local damageSnapshot = {}
local experimentalFeatureStates = {}

local glass = require("vehicle/extensions/yenshuCollisionDebris/glass")
local coolant = require("vehicle/extensions/yenshuCollisionDebris/coolant")
local brakeFluid = require("vehicle/extensions/yenshuCollisionDebris/brakeFluid")
local scrape = require("vehicle/extensions/yenshuCollisionDebris/scrape")
local roofSlide = require("vehicle/extensions/yenshuCollisionDebris/roofSlide")
local fluidProbe = require("vehicle/extensions/yenshuCollisionDebris/fluidProbe")
local nodeCollisionEvents = require("vehicle/extensions/yenshuCollisionDebris/nodeCollisionEvents")
local liquidSpray = require("vehicle/extensions/yenshuCollisionDebris/liquidSpray")
local impacts = require("vehicle/extensions/yenshuCollisionDebris/impacts")


local function syncLiquidSprayEnabled()
  liquidSpray.setEnabled(enabled and experimentalFeatureStates.liquidImpactSpray == true)
end

local function syncRoofSlideEnabled()
  roofSlide.setEnabled(enabled and experimentalFeatureStates.roofSlideTracks == true)
end

local experimentalFeatureHandlers = {
  liquidImpactSpray = syncLiquidSprayEnabled,
  roofSlideTracks = syncRoofSlideEnabled,
}

local function setExperimentalFeatures(features)
  for key, state in pairs(features or {}) do
    experimentalFeatureStates[key] = state == true
    local handler = experimentalFeatureHandlers[key]
    if handler then handler() end
  end
end

local function setEnabled(state)
  enabled = state and true or false
  nodeCollisionEvents.setEnabled(enabled)
  syncLiquidSprayEnabled()
  syncRoofSlideEnabled()
  if not enabled then
    impacts.clearPending()
    fluidProbe.cancelPending()
    liquidSpray.reset()
    scrape.resetDetection()
  end
end

local function registerDamageTrackerUpdates()
  if not damageTracker or not damageTracker.registerDamageUpdateCallback then return end
  damageTracker.registerDamageUpdateCallback(function(damageData)
    damageSnapshot = damageData or {}
  end)
end

local function onBeamBroke(id, energy)
  if not enabled then return end
  glass.processBeamBreak(id, enabled)
  local e = energy or 0
  if e < MIN_BEAM_BREAK_ENERGY then return end
  impacts.recordBeamImpact(id, e, true)
end

local function onBeamDeformed(id, ratio)
  if not enabled then return end
  local r = ratio or 0
  if r < MIN_DEFORM_RATIO then return end
  local syntheticEnergy = r * 18000
  impacts.recordBeamImpact(id, syntheticEnergy, false)
end

local function updateGFX(dt)
  if not enabled then return end
  impacts.update(dt or 0)
  liquidSpray.update(dt or 0)
  coolant.update(dt or 0, damageSnapshot)
  fluidProbe.update(dt or 0, damageSnapshot)
  scrape.update(dt or 0)
  roofSlide.update(dt or 0)
end

local function resetFeatureState()
  impacts.reset()
  liquidSpray.reset()
  scrape.resetAll()
  roofSlide.resetAll()
  fluidProbe.reset()
  brakeFluid.reset()
  damageSnapshot = {}
  glass.reset()
  coolant.reset()
end

local function onReset()
  resetFeatureState()
end

local function onExtensionLoaded()
  resetFeatureState()
  nodeCollisionEvents.install()
  registerDamageTrackerUpdates()
end

local function onExtensionUnloaded()
  nodeCollisionEvents.uninstall()
end

M.onExtensionLoaded = onExtensionLoaded
M.onExtensionUnloaded = onExtensionUnloaded
M.onReset = onReset
M.onBeamBroke = onBeamBroke
M.onBeamDeformed = onBeamDeformed
M.updateGFX = updateGFX
M.setEnabled = setEnabled
M.setExperimentalFeatures = setExperimentalFeatures

return M
