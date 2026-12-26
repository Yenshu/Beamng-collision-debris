-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Kind-specific ground collision decal placement (oil, coolant, brake fluid,
-- micro-debris, pure impact damage, scratches). Pool storage and TSStatic
-- lifetime management live in groundDecalCore.lua.

local M = {}

local core = require("ge/extensions/yenshu/collision/debris/groundDecalCore")
local geUtils = require("ge/extensions/yenshu/collision/debris/geUtils")

local randRange = core.randRange
local jitterPlanarDirection = core.jitterPlanarDirection
local sampleGroundPoint = core.sampleGroundPoint
local hasNearbyDecalInSameGroup = core.hasNearbyDecalInSameGroup
local setDecalScale = core.setDecalScale
local placeDecal = core.placeDecal
local sampleScatteredGroundPoint = core.sampleScatteredGroundPoint

local cfg = nil
local activeCoolantPools = {}

local OIL_SIZE_SCALE = { oil_a = 0.65, oil_b = 0.85, oil_medium = 0.95, oil_c = 1.05, oil_d = 1.25 }

local function oilSplatCount(intensity)
  if intensity >= 0.78 then return 3 end
  if intensity >= 0.52 then return 3 end
  if intensity >= 0.28 then return 2 end
  return 1
end


local function oilKindsForIntensity(intensity)
  if intensity >= 0.78 then
    return { "oil_d", "oil_medium", "oil_a" }
  end
  if intensity >= 0.52 then
    return { "oil_medium", "oil_a", "oil_b" }
  end
  if intensity >= 0.28 then
    return { "oil_medium", "oil_a" }
  end
  return { "oil_a", "oil_a", "oil_b" }
end

local function placeDecalCluster(options)
  local usedKinds = {}
  local usedList = {}
  local placed = 0
  local firstPos = nil
  local largestWidth = 0

  for _ = 1, options.count do
    local groundPos, normal = sampleScatteredGroundPoint(
      options.baseGroundPos,
      options.scatterRadius,
      options.minDistance,
      options.spacingReferenceKind
    )
    if not groundPos and options.fallbackToBase and not hasNearbyDecalInSameGroup(
      options.baseGroundPos,
      options.minDistance,
      options.spacingReferenceKind
    ) then
      groundPos, normal = options.baseGroundPos, options.baseNormal
    end
    if groundPos then
      local kind = options.chooseKind()
      local width, length = options.getSize(kind)
      local orientedVel = options.getVelocity()
      local ok = placeDecal(kind, groundPos, normal, orientedVel, width, length, false, cfg.lifetimeSeconds)
      if ok then
        placed = placed + 1
        firstPos = firstPos or groundPos
        largestWidth = math.max(largestWidth, width)
        if not usedKinds[kind] then
          usedKinds[kind] = true
          usedList[#usedList + 1] = kind
        end
      end
    end
  end

  if placed == 0 then return false, "too_close_to_existing" end
  return true, options.detailPrefix .. tostring(placed) .. "(" .. table.concat(usedList, ",") .. ")", largestWidth, firstPos
end

local function oilDecalSize(kind, intensity)
  -- Impact intensity selects both the structural pattern and its scale:
  -- compact leaks stay small, while severe crashes mix one large, one medium, and one small design.
  local patternScale = OIL_SIZE_SCALE[kind] or 1.0
  local width = (0.42 + intensity * 1.28) * patternScale * randRange(0.82, 1.15)
  local length = width * randRange(1.02, 1.22)
  return width, length
end

local function unorderedOilKinds(intensity, count)
  local kindDeck = {}
  for _, kind in ipairs(oilKindsForIntensity(intensity)) do
    kindDeck[#kindDeck + 1] = kind
  end

  local selected = {}
  for index = 1, count do
    if #kindDeck == 0 then
      for _, kind in ipairs(oilKindsForIntensity(intensity)) do
        kindDeck[#kindDeck + 1] = kind
      end
    end
    selected[index] = table.remove(kindDeck, math.random(1, #kindDeck)) or "oil_a"
  end
  return selected
end

local function addOilSplatterCluster(baseGroundPos, impactVel, intensity)
  local count = oilSplatCount(intensity)
  local scatterRadius = (cfg.impactScatterRadius or 1.0) * (0.45 + intensity * 0.55) * (1.0 + (count - 1) * 0.18)
  local availableKinds = oilKindsForIntensity(intensity)
  local uniqueKinds = {}
  for _, kind in ipairs(availableKinds) do
    local seen = false
    for _, existing in ipairs(uniqueKinds) do
      if existing == kind then seen = true break end
    end
    if not seen then uniqueKinds[#uniqueKinds + 1] = kind end
  end
  local kindDeck = {}

  return placeDecalCluster({
    count = count,
    baseGroundPos = baseGroundPos,
    scatterRadius = scatterRadius,
    minDistance = cfg.fluidClusterMinDistance or 0.35,
    spacingReferenceKind = uniqueKinds[1],
    detailPrefix = "oil_x",
    chooseKind = function()
      if #kindDeck == 0 then
        for _, kind in ipairs(uniqueKinds) do kindDeck[#kindDeck + 1] = kind end
        for i = #kindDeck, 2, -1 do
          local j = math.random(1, i)
          kindDeck[i], kindDeck[j] = kindDeck[j], kindDeck[i]
        end
      end
      return table.remove(kindDeck) or availableKinds[math.random(1, #availableKinds)]
    end,
    getSize = function(kind)
      return oilDecalSize(kind, intensity)
    end,
    getVelocity = function()
      local orientedVel = jitterPlanarDirection(impactVel, 0.55)
      if orientedVel then orientedVel = -orientedVel end
      return orientedVel
    end,
  })
end

local validWorldPos = geUtils.validWorldPos

local function oilSeverityForImpact(intensity, engineDamage)
  local minimumFactor = geUtils.clampUnitRange(cfg.oilImpactMinimumFactor or 0.5)
  local impactFactor = minimumFactor + (1.0 - minimumFactor) * geUtils.clampUnitRange(intensity)
  return geUtils.clampRange(impactFactor * (engineDamage or 0), 0.05, 1.0)
end

local function oilPathSegments(pathPositions)
  local segments = {}
  local totalLength = 0
  local previous
  for index = 1, 3 do
    local pos = pathPositions[index]
    if validWorldPos(pos) then
      if previous then
        local dx, dy = pos.x - previous.x, pos.y - previous.y
        local length = math.sqrt(dx * dx + dy * dy)
        if length > 0 then
          segments[#segments + 1] = { from = previous, to = pos, dx = dx, dy = dy, length = length }
          totalLength = totalLength + length
        end
      end
      previous = pos
    end
  end
  return segments, totalLength
end

local function addOilPathSplatter(pathPositions, intensity)
  local segments, pathLength = oilPathSegments(pathPositions)
  if pathLength < 0.5 then return false, "insufficient_motion" end

  local count = oilSplatCount(intensity)
  local fanWidthRatio = math.min(0.32, 0.10 + intensity * 0.16 + pathLength * 0.025)
  local kinds = unorderedOilKinds(intensity, count)
  local placed = 0
  local usedList = {}
  local largestWidth = 0
  local firstPlacedPos = nil

  for index = 1, count do
    local kind = kinds[index]
    local width, length = oilDecalSize(kind, intensity)
    local stratumCenter = (index - 0.5) / count
    local forwardFraction = math.max(0.04, math.min(0.96, stratumCenter + (math.random() * 2.0 - 1.0) * (0.32 / count)))
    local forwardDistance = pathLength * forwardFraction
    local lateralLimit = forwardDistance * fanWidthRatio
    local lateralOffset = (math.random() * 2.0 - 1.0) * lateralLimit
    local segment = segments[1]
    local segmentDistance = forwardDistance
    if segments[2] and segmentDistance > segment.length then
      segmentDistance = segmentDistance - segment.length
      segment = segments[2]
    end
    local fraction = segmentDistance / segment.length
    local direction = vec3(segment.dx / segment.length, segment.dy / segment.length, 0)
    local candidate = vec3(
      segment.from.x + segment.dx * fraction - direction.y * lateralOffset,
      segment.from.y + segment.dy * fraction + direction.x * lateralOffset,
      segment.from.z + (segment.to.z - segment.from.z) * fraction
    )
    local groundPos, normal = sampleGroundPoint(candidate)
    if groundPos and not hasNearbyDecalInSameGroup(groundPos, cfg.fluidClusterMinDistance or 0.35, kind) then
      local orientedDirection = jitterPlanarDirection(direction, 0.35) or direction
      local orientedVel = vec3(-orientedDirection.x, -orientedDirection.y, 0)
      local ok = placeDecal(kind, groundPos, normal, orientedVel, width, length, false, cfg.lifetimeSeconds)
      if ok then
        placed = placed + 1
        usedList[#usedList + 1] = kind
        largestWidth = math.max(largestWidth, width)
        firstPlacedPos = firstPlacedPos or groundPos
      end
    end
  end

  if placed == 0 then return false, "too_close_to_existing" end
  return true, "oil_path_x" .. tostring(placed) .. "(" .. table.concat(usedList, ",") .. ")", largestWidth, firstPlacedPos
end

function M.addOilImpactDecal(impactPos, impactVel, intensity, engineDamage, leakPathPositions)
  if not core.isInitialized() or not cfg then return false, "not_initialized" end

  local oilSeverity = oilSeverityForImpact(intensity, engineDamage)
  if type(leakPathPositions) == "table" then
    local ok, detail, width, firstPos = addOilPathSplatter(leakPathPositions, oilSeverity)
    if ok then return true, detail, width, firstPos end
  end

  local baseGroundPos = sampleGroundPoint(impactPos)
  if not baseGroundPos then return false, "no_ground_hit" end

  return addOilSplatterCluster(baseGroundPos, impactVel, oilSeverity)
end

local IMPACT_SIZE_RANGES = {
  impact_chipped = { minWidth = 1.65, maxWidth = 2.20, minSeverity = 0.30, maxSeverity = 0.65 },
  impact_crushed = { minWidth = 2.40, maxWidth = 3.10, minSeverity = 0.65, maxSeverity = 0.85 },
  impact_spall = { minWidth = 3.00, maxWidth = 3.80, minSeverity = 0.85, maxSeverity = 1.00 },
}

local function impactSeverity(intensity, brokenCount)
  local structuralBonus = math.min(0.12, math.max(0, brokenCount or 0) * 0.04)
  local severity = geUtils.clampUnitRange((intensity or 0) + structuralBonus)
  if (brokenCount or 0) >= 4 and (intensity or 0) >= 0.55 then
    severity = math.max(severity, 0.85)
  end
  return severity
end

local function impactKindForSeverity(severity)
  if severity >= 0.85 then return "impact_spall" end
  if severity >= 0.65 then return "impact_crushed" end
  if severity >= 0.30 then return "impact_chipped" end
  return nil
end

local function impactDecalSize(kind, severity)
  local range = IMPACT_SIZE_RANGES[kind]
  if not range then return nil, nil end
  local severityT = (severity - range.minSeverity) / math.max(0.001, range.maxSeverity - range.minSeverity)
  severityT = geUtils.clampUnitRange(severityT)
  local width = (range.minWidth + (range.maxWidth - range.minWidth) * severityT) * randRange(0.90, 1.08)
  return width, width * randRange(0.94, 1.08)
end

function M.addImpactDecal(impactPos, impactVel, intensity, brokenCount)
  if not core.isInitialized() or not cfg then return false, "not_initialized" end

  local baseGroundPos, baseNormal = sampleGroundPoint(impactPos)
  if not baseGroundPos then return false, "no_ground_hit" end

  local severity = impactSeverity(intensity, brokenCount)
  local impactKind = impactKindForSeverity(severity)
  local impactPlaced = false
  local impactWidth = 0
  local impactDetail = nil

  -- Pure impact damage belongs at the projected impact point. Spacing only
  -- prevents duplicate impact-damage marks; other evidence may overlap it.
  if impactKind and not hasNearbyDecalInSameGroup(
    baseGroundPos,
    cfg.impactDamageMinDistance,
    impactKind
  ) then
    local width, length = impactDecalSize(impactKind, severity)
    impactPlaced, impactDetail = placeDecal(impactKind, baseGroundPos, baseNormal, impactVel, width, length, true, cfg.lifetimeSeconds)
    if impactPlaced then impactWidth = width end
  end

  -- Preserve the existing subtle micro-debris field as a separate spacing group. It is
  -- scattered around the impact instead of being baked into the road-damage art.
  local scatterRadius = (cfg.impactScatterRadius or 1.0) * (0.45 + intensity * 0.55)
  local groundPos, normal = sampleScatteredGroundPoint(baseGroundPos, scatterRadius, cfg.microDebrisMinDistance, "micro_debris")
  local microPlaced = false
  local microWidth = 0
  local microDetail = "too_close_to_existing"
  if groundPos then
    local diameter = cfg.minRadius + intensity * (cfg.maxRadius - cfg.minRadius)
    diameter = diameter * randRange(0.78, 1.15)
    local length = diameter * randRange(0.9, 1.15)
    microPlaced, microDetail = placeDecal("micro_debris", groundPos, normal, impactVel, diameter, length, false, cfg.lifetimeSeconds)
    if microPlaced then microWidth = diameter end
  end

  if impactPlaced or microPlaced then
    local kinds = {}
    if impactPlaced then kinds[#kinds + 1] = impactKind end
    if microPlaced then kinds[#kinds + 1] = "micro_debris" end
    return true, table.concat(kinds, "+"), math.max(impactWidth, microWidth), impactPlaced and baseGroundPos or groundPos
  end
  return false, impactDetail or microDetail
end


function M.addBrakeFluidDecal(contactPos, contactVel, severity)
  if not core.isInitialized() or not cfg then return false, "not_initialized" end

  local groundPos, normal = sampleGroundPoint(contactPos)
  if not groundPos then return false, "no_ground_hit" end

  local spillPos, spillNormal = sampleScatteredGroundPoint(groundPos, 0.28, 0.22, "brake")
  if not spillPos then
    spillPos = groundPos
    spillNormal = normal
  end

  local clampedSeverity = geUtils.clampRange(severity or 0.4, 0.15, 1.0)
  local width = (0.28 + clampedSeverity * 0.42) * randRange(0.85, 1.15)
  local length = width * randRange(1.05, 1.35)
  local ok, detail = placeDecal("brake", spillPos, spillNormal, contactVel, width, length, false, cfg.lifetimeSeconds)
  if not ok then return false, detail end
  return true, "brake", width, spillPos
end



local COOLANT_SMALL_KINDS = { "coolant_a", "coolant_b", "coolant_c" }
local COOLANT_LARGE_KINDS = { "coolant_d", "coolant_e" }
local COOLANT_MEDIUM_KINDS = { "coolant_medium", "coolant_a", "coolant_b" }
local COOLANT_LENGTH_SCALE = {
  coolant_pool = 1.04,
  coolant_a = 1.08,
  coolant_b = 1.18,
  coolant_c = 1.28,
  coolant_medium = 1.12,
  coolant_d = 1.24,
  coolant_e = 1.08,
}
local COOLANT_WIDTH_SCALE = { coolant_medium = 1.0, coolant_d = 1.24, coolant_e = 1.36 }
local coolantSmallKindCursor = 0
local coolantMediumKindCursor = 0
local coolantLargeKindCursor = 0

local function nextCoolantKind(useLarge, useMedium)
  if useLarge then
    coolantLargeKindCursor = (coolantLargeKindCursor % #COOLANT_LARGE_KINDS) + 1
    return COOLANT_LARGE_KINDS[coolantLargeKindCursor]
  end
  if useMedium then
    coolantMediumKindCursor = (coolantMediumKindCursor % #COOLANT_MEDIUM_KINDS) + 1
    return COOLANT_MEDIUM_KINDS[coolantMediumKindCursor]
  end
  coolantSmallKindCursor = (coolantSmallKindCursor % #COOLANT_SMALL_KINDS) + 1
  return COOLANT_SMALL_KINDS[coolantSmallKindCursor]
end

local function coolantSplatCount(severity)
  if severity >= 0.62 then return 1 end
  if severity >= 0.42 then return 3 end
  if severity >= 0.25 then return 2 end
  return 1
end

function M.addCoolantImpactDecal(contactPos, contactVel, severity)
  if not core.isInitialized() or not cfg then return false, "not_initialized" end

  local baseGroundPos, baseNormal = sampleGroundPoint(contactPos)
  if not baseGroundPos then return false, "no_ground_hit" end

  local clampedSeverity = geUtils.clampRange(severity or 0.4, 0.15, 1.0)
  local count = coolantSplatCount(clampedSeverity)
  local useLargeKinds = clampedSeverity >= 0.62
  local useMediumKinds = not useLargeKinds and clampedSeverity >= 0.42
  local scatterRadius = (0.26 + clampedSeverity * 0.72) * (1.0 + (count - 1) * 0.12)

  return placeDecalCluster({
    count = count,
    baseGroundPos = baseGroundPos,
    baseNormal = baseNormal,
    scatterRadius = scatterRadius,
    minDistance = math.max(cfg.fluidClusterMinDistance or 0.35, 0.36 + clampedSeverity * 0.2),
    spacingReferenceKind = "coolant_a",
    fallbackToBase = true,
    detailPrefix = "coolant_x",
    chooseKind = function()
      return nextCoolantKind(useLargeKinds, useMediumKinds)
    end,
    getSize = function(kind)
      local width = (0.38 + clampedSeverity * 1.0) * (COOLANT_WIDTH_SCALE[kind] or 1.0) * randRange(0.82, 1.12)
      local length = width * (COOLANT_LENGTH_SCALE[kind] or 1.12) * randRange(0.94, 1.12)
      return width, length
    end,
    getVelocity = function()
      return jitterPlanarDirection(contactVel, 0.75)
    end,
  })
end

local POOL_DROP_GROWTH_FRACTION = 0.075

function M.addCoolantPoolDrop(vehId, episode, hitPos, severity)
  if not core.isInitialized() or not cfg then return false, "not_initialized" end
  vehId = tonumber(vehId) or -1
  episode = math.floor(tonumber(episode) or 0)

  local clampedSeverity = geUtils.clampRange(tonumber(severity) or 0.4, 0.1, 1.0)
  local baseWidth = 0.22 + clampedSeverity * 0.18
  local maxWidth = 1.25 + clampedSeverity * 1.15

  local existing = activeCoolantPools[vehId]
  if existing and existing.episode == episode and existing.entry.active and existing.generation == existing.entry.generation then
    local currentWidth = existing.width or baseWidth
    local targetWidth = math.min(maxWidth, currentWidth + math.max(0, maxWidth - currentWidth) * POOL_DROP_GROWTH_FRACTION)
    existing.width = targetWidth
    existing.severity = clampedSeverity
    setDecalScale(existing.entry, targetWidth, targetWidth * (COOLANT_LENGTH_SCALE[existing.kind] or 1.15))
    return true, existing.kind, targetWidth, existing.entry.pos
  end

  local groundPos, normal = sampleGroundPoint(hitPos)
  if not groundPos then return false, "no_ground_hit" end

  local kind = "coolant_pool"
  local length = baseWidth * (COOLANT_LENGTH_SCALE[kind] or 1.04)
  local ok, detail, entry = placeDecal(kind, groundPos, normal, nil, baseWidth, length, true, cfg.lifetimeSeconds)
  if not ok then return false, detail end
  activeCoolantPools[vehId] = { episode = episode, entry = entry, generation = entry.generation, kind = kind, severity = clampedSeverity, width = baseWidth }
  return true, kind, baseWidth, groundPos
end

function M.forgetCoolantPool(vehId)
  activeCoolantPools[tonumber(vehId) or -1] = nil
end

function M.addScratchDecal(contactPos, contactVel, intensity)
  if not core.isInitialized() or not cfg then return false, "not_initialized" end

  local groundPos, normal = sampleGroundPoint(contactPos)
  if not groundPos then return false, "no_ground_hit" end
  if hasNearbyDecalInSameGroup(groundPos, cfg.scratchMinDistance or 0.45, "scratch_a") then
    return false, "too_close_to_existing"
  end

  local kinds = { "scratch_a", "scratch_b", "scratch_c" }
  local kind = kinds[math.random(1, #kinds)]
  local clampedIntensity = geUtils.clampRange(intensity or 0.5, 0.15, 1.0)
  local width = randRange(0.18, 0.30) * (0.85 + clampedIntensity * 0.3)
  local length = randRange(0.75, 1.25) * (0.85 + clampedIntensity * 0.35)

  local ok, detail = placeDecal(kind, groundPos, normal, contactVel, width, length, false, cfg.scratchLifetimeSeconds or 75)
  if not ok then return false, detail end
  return true, kind, length, groundPos
end


function M.init(decalConfig)
  cfg = decalConfig
  local wasInitialized = core.isInitialized()
  local count = core.init(decalConfig)
  if not wasInitialized then
    activeCoolantPools = {}
  end
  return count
end

M.update = core.update

M.getCount = core.getCount

function M.clear()
  core.clear()
  activeCoolantPools = {}
end

function M.destroy()
  activeCoolantPools = {}
  return core.destroy()
end

return M
