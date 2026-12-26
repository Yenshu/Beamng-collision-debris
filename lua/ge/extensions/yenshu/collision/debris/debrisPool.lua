-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Composes collision debris bursts and exposes the pooled debris lifecycle.
-- Object storage lives in debrisObjects.lua, emission in debrisEmitters.lua,
-- and motion in debrisPhysics.lua.

local M = {}

local state = require("ge/extensions/yenshu/collision/debris/debrisState")
local objects = require("ge/extensions/yenshu/collision/debris/debrisObjects")
local emitters = require("ge/extensions/yenshu/collision/debris/debrisEmitters")
local physics = require("ge/extensions/yenshu/collision/debris/debrisPhysics")
local geUtils = require("ge/extensions/yenshu/collision/debris/geUtils")

M.init = objects.init

function M.spawnBurst(impactPos, impactVel, intensity, tintColor)
  if not state.initialized then return 0, 0, 0, 0 end
  local cfg = state.cfg

  -- 1. Medium car-part chunks and shards, tinted by the vehicle's main paint color
  local mediumCount = 0
  if cfg.medium and intensity >= (cfg.medium.minIntensity or 0) then
    mediumCount = emitters.launchMedium(impactPos, impactVel, intensity, tintColor)
  end

  -- 2. Rare big body panels; stronger impacts make spawning much more likely
  local largeCount = 0
  local largeChance = 0
  if cfg.large and intensity >= (cfg.large.minIntensity or 0) then
    largeChance = geUtils.clampRange(
      (cfg.large.spawnChanceBase or 0) + intensity * (cfg.large.spawnChanceIntensity or 0),
      0,
      0.95
    )
    if math.random() < largeChance then
      largeCount = emitters.launchLarge(impactPos, impactVel, intensity, tintColor)
    end
  end

  -- 3. Dense small non-glass scatter along the post-impact direction
  local smallCount = emitters.scatterSmallBits(impactPos, impactVel, intensity, tintColor)
  return mediumCount or 0, largeCount or 0, smallCount or 0, largeChance or 0
end

function M.spawnGlassBurst(impactPos, impactVel, severity, kind)
  if not state.initialized then return 0 end
  local cfg = state.cfg
  if not cfg.glass then return 0 end

  local params = {}
  for key, value in pairs(cfg.glass) do
    params[key] = value
  end

  local clampedSeverity = geUtils.clampRange(severity or 0.5, 0.15, 1.0)
  if kind == "light" then
    params.minPiecesPerImpact = 3
    params.maxPiecesPerImpact = 6
    params.minScale = 0.42
    params.maxScale = 0.78
    params.horizontalSpread = cfg.glass.horizontalSpread * 0.55
  else
    params.minPiecesPerImpact = 6
    params.maxPiecesPerImpact = 12
    params.minScale = 0.58
    params.maxScale = 1.08
  end

  return emitters.launchGlass(params, impactPos, impactVel, clampedSeverity, cfg.glass)
end

M.update = physics.update

M.clear = objects.clear

M.destroy = objects.destroy

return M
