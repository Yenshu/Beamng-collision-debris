-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Continuous roof-slide trail renderer using BeamNG's native dynamic decals.
-- Dynamic decals are render-only and must be resubmitted every frame; entries
-- are therefore pooled and compactly resubmitted while within their lifetime.

local M = {}

local surface = require("ge/extensions/yenshu/collision/debris/groundSurface")
local terrainSurface = require("ge/extensions/yenshu/collision/debris/terrainSurface")
local geUtils = require("ge/extensions/yenshu/collision/debris/geUtils")

local cfg = nil

local entries = {}
local textureBatches = {}
local textureBatchList = {}
local nextIndex = 1
local activeCount = 0
local initialized = false

local function makeEntry()
  return {
    active = false,
    age = 0,
    baseAlpha = 0,
    decal = {
      texture = cfg.texture,
      position = vec3(0, 0, 0),
      normal = vec3(0, 0, 1),
      forwardVec = vec3(0, 1, 0),
      color = ColorF(1, 1, 1, 0),
      scale = vec3(0.22, 1, 0.75),
      fadeStart = cfg.fadeStart,
      fadeEnd = cfg.fadeEnd,
    },
  }
end

local function registerTextureBatch(texture)
  if type(texture) ~= "string" or textureBatches[texture] then return end
  local batch = { decals = {}, count = 0 }
  textureBatches[texture] = batch
  textureBatchList[#textureBatchList + 1] = batch
end

function M.init(trackConfig)
  cfg = trackConfig
  if initialized then return cfg.maxSegments end
  entries = {}
  textureBatches = {}
  textureBatchList = {}
  registerTextureBatch(cfg.texture)
  local surfaceKeys = {}
  for key in pairs(cfg.surfaceTextures or {}) do surfaceKeys[#surfaceKeys + 1] = key end
  table.sort(surfaceKeys)
  for _, key in ipairs(surfaceKeys) do registerTextureBatch(cfg.surfaceTextures[key]) end
  for i = 1, cfg.maxSegments do
    entries[i] = makeEntry()
  end
  nextIndex = 1
  activeCount = 0
  initialized = true
  return cfg.maxSegments
end

local function projectForward(normal, sx, sy, sz, ex, ey, ez)
  local dx = ex - sx
  local dy = ey - sy
  local dz = ez - sz
  local dot = dx * normal.x + dy * normal.y + dz * normal.z
  local fx = dx - normal.x * dot
  local fy = dy - normal.y * dot
  local fz = dz - normal.z * dot
  local projectedLength = math.sqrt(fx * fx + fy * fy + fz * fz)
  if projectedLength < 0.05 then return nil, 0 end
  return vec3(fx / projectedLength, fy / projectedLength, fz / projectedLength), projectedLength
end

function M.addSegment(sx, sy, sz, ex, ey, ez, width, intensity, paintColor, collisionMaterialId1, collisionMaterialId2)
  if not initialized then return false, "not_initialized" end

  local midX = (sx + ex) * 0.5
  local midY = (sy + ey) * 0.5
  local midZ = (sz + ez) * 0.5
  local groundPos, normal = surface.sampleGroundPoint(vec3(midX, midY, midZ), cfg.groundOffset)
  if not groundPos then return false, "no_ground_hit" end

  local forward, travelled = projectForward(normal, sx, sy, sz, ex, ey, ez)
  if not forward then return false, "segment_too_short" end

  local entry = entries[nextIndex]
  nextIndex = (nextIndex % (cfg.maxSegments)) + 1

  local clampedIntensity = geUtils.clampRange(intensity or 0.5, 0.2, 1.0)
  local clampedWidth = geUtils.clampRange(width or 0.42, 0.22, 0.60)
  local length = math.min(cfg.maxSegmentLength, travelled + (cfg.segmentOverlap))
  local paint = paintColor or { r = 0.62, g = 0.62, b = 0.62 }

  if not entry.active then activeCount = activeCount + 1 end
  entry.active = true
  entry.age = 0
  entry.baseAlpha = 0.65 + clampedIntensity * 0.30
  entry.decal.position:set(groundPos.x, groundPos.y, groundPos.z)
  entry.decal.normal:set(normal.x, normal.y, normal.z)
  entry.decal.forwardVec:set(forward.x, forward.y, forward.z)
  local surfaceCategory = terrainSurface.getSurfaceInfo(groundPos, collisionMaterialId1, collisionMaterialId2)
  local surfaceTextures = cfg.surfaceTextures or {}
  entry.decal.texture = surfaceTextures[surfaceCategory] or cfg.texture

  entry.decal.scale:set(clampedWidth, length, cfg.projectionDepth)
  entry.decal.color = ColorF(
    0.55 + paint.r * 0.45,
    0.55 + paint.g * 0.45,
    0.55 + paint.b * 0.45,
    entry.baseAlpha
  )
  return true, length, entry.decal.position
end

function M.update(dt)
  if not initialized or activeCount == 0 or not dt or dt <= 0 then return end
  local lifetime = cfg.lifetimeSeconds
  local fadeOut = cfg.fadeOutSeconds
  for i = 1, cfg.maxSegments do
    local entry = entries[i]
    if entry.active then
      entry.age = entry.age + dt
      if entry.age >= lifetime then
        entry.active = false
        activeCount = activeCount - 1
        entry.decal.color.a = 0
      elseif entry.age > lifetime - fadeOut then
        local fade = (lifetime - entry.age) / fadeOut
        entry.decal.color.a = entry.baseAlpha * math.max(0, fade)
      end
    end
  end
end

function M.onPreRender()
  if not initialized or activeCount == 0 then return end
  if not Engine or not Engine.Render or not Engine.Render.DynamicDecalMgr then return end

  for _, batch in ipairs(textureBatchList) do batch.count = 0 end
  for i = 1, cfg.maxSegments do
    local entry = entries[i]
    if entry.active then
      local batch = textureBatches[entry.decal.texture] or textureBatches[cfg.texture]
      if batch then
        batch.count = batch.count + 1
        batch.decals[batch.count] = entry.decal
      end
    end
  end
  for _, batch in ipairs(textureBatchList) do
    if batch.count > 0 then
      Engine.Render.DynamicDecalMgr.addDecals(batch.decals, batch.count)
    end
  end
end

function M.clear()
  if not initialized then return end
  activeCount = 0
  for i = 1, cfg.maxSegments do
    entries[i].active = false
    entries[i].age = 0
    entries[i].decal.color.a = 0
  end
  nextIndex = 1
end

function M.destroy()
  M.clear()
  entries = {}
  textureBatches = {}
  textureBatchList = {}
  terrainSurface.reset()
  initialized = false
end

function M.getCount()
  return initialized and activeCount or 0
end

return M
