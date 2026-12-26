-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- TSStatic debris object creation, pool construction, hiding, clearing, and destruction.

local M = {}

local state = require("ge/extensions/yenshu/collision/debris/debrisState")
local geUtils = require("ge/extensions/yenshu/collision/debris/geUtils")

local function hideEntry(entry)
  entry.active = false
  entry.settled = true
  entry.flightTime = 0
  entry.age = 0
  entry.lifetime = nil
  entry.lifetimeSource = nil
  entry.bounces = 0
  entry.sliding = false
  state.activeMoving[entry] = nil
  state.timedEntries[entry] = nil
  geUtils.hideTSStatic(entry.obj, state.cfg.hiddenPosition)
end

local function createStaticObject(shapePath, prefix, index)
  local staticObj = geUtils.createHiddenTSStatic(
    shapePath,
    "yenshu_collision_debris_" .. prefix .. "_" .. tostring(index),
    state.cfg.hiddenPosition,
    "yenshu_collision_debris.debrisPool",
    true,
    true
  )
  return staticObj
end

local function buildPool(shapes, poolSize, prefix, params)
  local list = {}
  if not shapes or #shapes == 0 or not poolSize or poolSize <= 0 then
    return list
  end

  local shapeCount = #shapes
  for i = 1, poolSize do
    local shapeSpec = shapes[((i - 1) % shapeCount) + 1]
    local shapePath = type(shapeSpec) == "table" and shapeSpec.path or shapeSpec
    local staticObj = createStaticObject(shapePath, prefix, i)
    if staticObj then
      list[#list + 1] = {
        obj = staticObj,
        minScale = type(shapeSpec) == "table" and shapeSpec.minScale or nil,
        maxScale = type(shapeSpec) == "table" and shapeSpec.maxScale or nil,
        paintTinted = type(shapeSpec) == "table" and shapeSpec.paintTinted or false,
        debrisKind = type(shapeSpec) == "table" and shapeSpec.debrisKind or nil,
        pos = vec3(state.cfg.hiddenPosition.x, state.cfg.hiddenPosition.y, state.cfg.hiddenPosition.z),
        vel = vec3(0, 0, 0),
        rot = quat(0, 0, 0, 1),
        angVel = vec3(0, 0, 0),
        scale = 1.0,
        bounces = 0,
        flightTime = 0,
        age = 0,
        lifetime = nil,
        lifetimeSource = nil,
        active = false,
        settled = true,
        sliding = false,
        groundOffset = params.groundOffset,
        settleTilt = params.settleTilt or 0.18,
        bounceRestitution = params.bounceRestitution,
        bounceFriction = params.bounceFriction,
        maxBounces = params.maxBounces,
        maxFlightSeconds = params.maxFlightSeconds or state.cfg.maxFlightSeconds,
        slide = params.slide,
      }
    end
  end

  return list
end

local function applyVehicleTint(entry, tintColor)
  if not entry.obj then return end
  local color = tintColor or { r = 1, g = 1, b = 1 }
  entry.obj:setField("instanceColor", 0, string.format(
    "%.3f %.3f %.3f 1", color.r or 1, color.g or 1, color.b or 1
  ))
  pcall(function()
    entry.obj:updateInstanceRenderData()
  end)
end

function M.init(debrisConfig)
  state.cfg = debrisConfig
  if state.initialized then
    return #state.mediumPool, #state.largePool, #state.smallPool, #state.glassPool
  end

  state.activeMoving = {}
  state.timedEntries = {}
  state.nextMedium = 1
  state.nextLarge = 1
  state.nextSmall = 1
  state.nextGlass = 1

  if state.cfg.medium then
    state.mediumPool = buildPool(state.cfg.medium.shapes, state.cfg.medium.poolSize, "medium", state.cfg.medium)
  else
    state.mediumPool = {}
  end

  if state.cfg.large then
    state.largePool = buildPool(state.cfg.large.shapes, state.cfg.large.poolSize, "large", state.cfg.large)
  else
    state.largePool = {}
  end

  if state.cfg.smallScatter then
    state.smallPool = buildPool(state.cfg.smallScatter.shapes, state.cfg.smallScatter.poolSize, "bit", {
      groundOffset = state.cfg.smallScatter.groundOffset,
      bounceRestitution = 0,
      bounceFriction = 1,
      maxBounces = 0,
    })
  else
    state.smallPool = {}
  end

  if state.cfg.glass then
    state.glassPool = buildPool(state.cfg.glass.shapes, state.cfg.glass.poolSize, "glass", state.cfg.glass)
  else
    state.glassPool = {}
  end

  state.initialized = true
  return #state.mediumPool, #state.largePool, #state.smallPool, #state.glassPool
end

local function clearList(list)
  for _, entry in ipairs(list) do
    hideEntry(entry)
  end
end

local function destroyList(list)
  for _, entry in ipairs(list) do
    if entry.obj then
      pcall(function() entry.obj:delete() end)
    end
  end
end

function M.clear()
  state.activeMoving = {}
  state.timedEntries = {}
  clearList(state.mediumPool)
  clearList(state.largePool)
  clearList(state.smallPool)
  clearList(state.glassPool)
  state.nextMedium = 1
  state.nextLarge = 1
  state.nextSmall = 1
  state.nextGlass = 1
end

function M.destroy()
  state.activeMoving = {}
  state.timedEntries = {}
  destroyList(state.mediumPool)
  destroyList(state.largePool)
  destroyList(state.smallPool)
  destroyList(state.glassPool)
  state.mediumPool = {}
  state.largePool = {}
  state.smallPool = {}
  state.glassPool = {}
  state.nextMedium = 1
  state.nextLarge = 1
  state.nextSmall = 1
  state.nextGlass = 1
  state.initialized = false
end


M.hideEntry = hideEntry
M.applyVehicleTint = applyVehicleTint

return M
