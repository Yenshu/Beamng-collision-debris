-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Owns pooled TSStatic ground-decal objects, placement, spacing, and lifetime
-- cleanup. Generic surface geometry helpers live in groundSurface.lua.

local M = {}

local pools = {}
local activeEntries = {}
local initialized = false
local cfg = nil

local surface = require("ge/extensions/yenshu/collision/debris/groundSurface")
local geUtils = require("ge/extensions/yenshu/collision/debris/geUtils")

local randRange = surface.randRange
local jitterPlanarDirection = surface.jitterPlanarDirection
local buildSurfaceQuat = surface.buildSurfaceQuat

local function sampleGroundPoint(pos)
  return surface.sampleGroundPoint(pos, cfg.groundOffset)
end

local KINDS = { "oil_a", "oil_b", "oil_c", "oil_d", "oil_medium", "coolant_pool", "coolant_a", "coolant_b", "coolant_c", "coolant_d", "coolant_e", "coolant_medium", "brake", "micro_debris", "impact_chipped", "impact_crushed", "impact_spall", "scratch_a", "scratch_b", "scratch_c" }

local KIND_SPACING_GROUPS = {
  oil_a = "oil",
  oil_b = "oil",
  oil_c = "oil",
  oil_d = "oil",
  oil_medium = "oil",
  coolant_a = "coolant_splash",
  coolant_b = "coolant_splash",
  coolant_c = "coolant_splash",
  coolant_d = "coolant_splash",
  coolant_e = "coolant_splash",
  coolant_medium = "coolant_splash",
  impact_chipped = "impact_damage",
  impact_crushed = "impact_damage",
  impact_spall = "impact_damage",
  scratch_a = "scrape_marks",
  scratch_b = "scrape_marks",
  scratch_c = "scrape_marks",
}

local function spacingGroupForKind(kind)
  return KIND_SPACING_GROUPS[kind] or kind
end

-- Variants of the same evidence share a spacing group; other evidence may overlap.
local function hasNearbyDecalInSameGroup(pos, minDistance, kind)
  local minSq = minDistance * minDistance
  local spacingGroup = spacingGroupForKind(kind)
  for entry in pairs(activeEntries) do
    if spacingGroupForKind(entry.kind) == spacingGroup then
      local d = entry.pos
      local dx = d.x - pos.x
      local dy = d.y - pos.y
      local dz = d.z - pos.z
      if (dx * dx + dy * dy + dz * dz) < minSq then
        return true
      end
    end
  end
  return false
end

local function hideEntry(entry)
  entry.active = false
  entry.age = 0
  entry.lifetime = nil
  activeEntries[entry] = nil
  geUtils.hideTSStatic(entry.obj, cfg.hiddenPosition)
end

local function setDecalScale(entry, width, length)
  if not entry or not entry.obj then return end
  local scale = vec3(width, length or width, 1.0)
  if entry.obj.setScale then
    entry.obj:setScale(scale)
  else
    entry.obj.scale = scale
  end
  if entry.obj.updateInstanceRenderData then
    entry.obj:updateInstanceRenderData()
  end
end

local function createDecalObject(shapePath, kind, index)
  return geUtils.createHiddenTSStatic(
    shapePath,
    "yenshu_collision_debris_decal_" .. kind .. "_" .. tostring(index),
    cfg.hiddenPosition,
    "yenshu_collision_debris.groundDecals"
  )
end

local function countPooledObjects()
  local count = 0
  for _, bucket in pairs(pools) do
    count = count + #bucket.list
  end
  return count
end

local function placeDecal(kind, groundPos, normal, velocity, width, length, useRandomYaw, lifetime)
  local bucket = pools[kind]
  if not bucket or #bucket.list == 0 then return false, "empty_pool:" .. tostring(kind) end

  local entry = bucket.list[bucket.nextIndex]
  bucket.nextIndex = (bucket.nextIndex % #bucket.list) + 1

  local rot = buildSurfaceQuat(normal, velocity, useRandomYaw)

  entry.pos:set(groundPos.x, groundPos.y, groundPos.z)
  entry.generation = (entry.generation or 0) + 1
  entry.age = 0
  entry.lifetime = lifetime
  entry.active = true
  activeEntries[entry] = true

  if entry.obj then
    geUtils.showTSStatic(entry.obj)
    setDecalScale(entry, width, length)
    entry.obj:setPosRot(
      groundPos.x, groundPos.y, groundPos.z,
      rot.x, rot.y, rot.z, rot.w
    )
  end
  return true, kind, entry
end

function M.init(decalConfig)
  cfg = decalConfig
  if initialized then return countPooledObjects() end

  pools = {}
  activeEntries = {}

  local desiredSizes = {}
  local desiredTotal = 0
  for _, kind in ipairs(KINDS) do
    local desired
    if cfg.poolSizes and cfg.poolSizes[kind] ~= nil then
      desired = math.max(0, cfg.poolSizes[kind])
    else
      desired = math.max(1, math.floor(cfg.maxActive / #KINDS))
    end
    desiredSizes[kind] = desired
    desiredTotal = desiredTotal + desired
  end
  local capacityScale = desiredTotal > cfg.maxActive and (cfg.maxActive / desiredTotal) or 1.0

  for _, kind in ipairs(KINDS) do
    local perKind = math.max(0, math.floor(desiredSizes[kind] * capacityScale))
    local shapePath = cfg.shapes and cfg.shapes[kind]
    local list = {}
    if shapePath then
      for i = 1, perKind do
        local obj = createDecalObject(shapePath, kind, i)
        if obj then
          list[#list + 1] = {
            obj = obj,
            kind = kind,
            pos = geUtils.copyVector(cfg.hiddenPosition),
            age = 0,
            lifetime = nil,
            active = false,
          }
        end
      end
    end
    pools[kind] = { list = list, nextIndex = 1 }
  end

  initialized = true
  return countPooledObjects()
end

local function sampleScatteredGroundPoint(baseGroundPos, scatterRadius, minDistance, kind)
  for _ = 1, 6 do
    local angle = math.random() * math.pi * 2
    local distance = scatterRadius * math.sqrt(math.random())
    local candidate = vec3(
      baseGroundPos.x + math.cos(angle) * distance,
      baseGroundPos.y + math.sin(angle) * distance,
      baseGroundPos.z
    )
    local sampledPos, sampledNormal = sampleGroundPoint(candidate)
    if sampledPos and math.abs(sampledPos.z - baseGroundPos.z) <= 1.0 and not hasNearbyDecalInSameGroup(sampledPos, minDistance, kind) then
      return sampledPos, sampledNormal
    end
  end
  return nil, nil
end

function M.update(dt)
  if not initialized or not cfg or not dt or dt <= 0 then return end

  for entry in pairs(activeEntries) do
    entry.age = entry.age + dt
    if entry.age >= (entry.lifetime or cfg.lifetimeSeconds) then
      hideEntry(entry)
    end
  end
end

function M.getCount()
  local count = 0
  for _ in pairs(activeEntries) do
    count = count + 1
  end
  return count
end

function M.clear()
  for _, bucket in pairs(pools) do
    for _, entry in ipairs(bucket.list) do
      hideEntry(entry)
    end
    bucket.nextIndex = 1
  end
  activeEntries = {}
end

function M.destroy()
  activeEntries = {}
  for _, bucket in pairs(pools) do
    for _, entry in ipairs(bucket.list) do
      if entry.obj then
        pcall(function() entry.obj:delete() end)
      end
    end
  end
  pools = {}
  initialized = false
end


M.randRange = randRange
M.jitterPlanarDirection = jitterPlanarDirection
M.sampleGroundPoint = sampleGroundPoint
M.hasNearbyDecalInSameGroup = hasNearbyDecalInSameGroup
M.setDecalScale = setDecalScale
M.placeDecal = placeDecal
M.sampleScatteredGroundPoint = sampleScatteredGroundPoint

function M.isInitialized()
  return initialized
end

return M
