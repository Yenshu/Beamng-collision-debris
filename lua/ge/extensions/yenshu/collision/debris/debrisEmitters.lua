-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Cursor-managed debris emission primitives for medium, large, glass, and
-- timed small-scatter pools.

local M = {}

local state = require("ge/extensions/yenshu/collision/debris/debrisState")
local objects = require("ge/extensions/yenshu/collision/debris/debrisObjects")
local util = require("ge/extensions/yenshu/collision/debris/geUtils")

local randRange = util.randRange

local function launchBallisticBurst(pool, cursor, impactPos, impactVel, intensity, p, timed, tintColor, lifetimeSource)
  if #pool == 0 then return cursor, 0 end

  local count = math.floor(
    p.minPiecesPerImpact + intensity * (p.maxPiecesPerImpact - p.minPiecesPerImpact)
  )
  count = math.max(1, math.min(count, #pool))
  local spawned = count

  for _ = 1, count do
    local entry = pool[cursor]
    cursor = (cursor % #pool) + 1

    local angle = math.random() * math.pi * 2
    local spread = randRange(0.8, p.horizontalSpread) * (0.6 + intensity * 0.8)
    local upSpeed = randRange(p.minUpwardSpeed, p.maxUpwardSpeed) * (0.7 + intensity * 0.6)

    entry.pos:set(
      impactPos.x + math.cos(angle) * randRange(0.05, 0.45),
      impactPos.y + math.sin(angle) * randRange(0.05, 0.45),
      impactPos.z + randRange(0.1, 0.45)
    )
    entry.vel:set(
      impactVel.x * p.velocityInherit + math.cos(angle) * spread,
      impactVel.y * p.velocityInherit + math.sin(angle) * spread,
      math.max(0, impactVel.z * 0.2) + upSpeed
    )
    entry.rot = util.randomUnitQuat()
    entry.angVel:set(
      randRange(-p.spinSpeed, p.spinSpeed),
      randRange(-p.spinSpeed, p.spinSpeed),
      randRange(-p.spinSpeed, p.spinSpeed)
    )
    entry.scale = randRange(p.minScale, p.maxScale)
    entry.bounces = 0
    entry.flightTime = 0
    entry.age = 0
    entry.active = true
    entry.settled = false
    entry.sliding = false

    if tintColor then
      objects.applyVehicleTint(entry, tintColor)
    end

    if timed and p.lifetimeSeconds then
      entry.lifetime = p.lifetimeSeconds
      entry.lifetimeSource = lifetimeSource or p
      state.timedEntries[entry] = true
    else
      entry.lifetime = nil
      entry.lifetimeSource = nil
      state.timedEntries[entry] = nil
    end

    if entry.obj then
      util.showTSStatic(entry.obj)
      entry.obj.scale = vec3(entry.scale, entry.scale, entry.scale)
      entry.obj:setPosRot(
        entry.pos.x, entry.pos.y, entry.pos.z,
        entry.rot.x, entry.rot.y, entry.rot.z, entry.rot.w
      )
    end

    state.activeMoving[entry] = true
  end

  return cursor, spawned
end

local function scatterSmallBits(impactPos, impactVel, intensity, tintColor)
  local sc = state.cfg.smallScatter
  if not sc or #state.smallPool == 0 then return 0 end

  local baseZ = util.getGroundHeight(impactPos, impactPos.z + 0.25)
  if not baseZ then return 0 end

  local count = math.floor(
    sc.minPiecesPerImpact + intensity * (sc.maxPiecesPerImpact - sc.minPiecesPerImpact)
  )
  count = math.max(1, math.min(count, #state.smallPool))

  local velX = impactVel and impactVel.x or 0
  local velY = impactVel and impactVel.y or 0
  local planarSpeed = math.sqrt(velX * velX + velY * velY)
  local forwardX, forwardY
  if planarSpeed > 0.5 then
    forwardX = velX / planarSpeed
    forwardY = velY / planarSpeed
  else
    local fallbackAngle = math.random() * math.pi * 2
    forwardX = math.cos(fallbackAngle)
    forwardY = math.sin(fallbackAngle)
  end

  local forwardReach = sc.minForwardRadius + intensity * (sc.maxForwardRadius - sc.minForwardRadius)
  local lateralRadius = sc.minLateralRadius + intensity * (sc.maxLateralRadius - sc.minLateralRadius)
  local forwardFraction = sc.forwardScatterFraction or 0.72
  local metalUseChance = 1.0
  if intensity < (sc.metalLowIntensity or 0.35) then
    metalUseChance = sc.metalUseChanceLow or 0.35
  elseif intensity < (sc.metalMediumIntensity or 0.7) then
    metalUseChance = sc.metalUseChanceMedium or 0.7
  end
  local spawned = 0
  for _ = 1, count do
    local along
    if math.random() < forwardFraction then
      along = (math.random() ^ 0.72) * forwardReach
    else
      along = randRange(-0.15, 0.35) * forwardReach / 3.0
    end
    local lateral = ((math.random() + math.random() + math.random()) - 1.5) / 1.5 * lateralRadius
    local px = impactPos.x + forwardX * along - forwardY * lateral
    local py = impactPos.y + forwardY * along + forwardX * lateral
    local probeZ = baseZ + 1.2
    local pz = util.getGroundHeightXYZ(px, py, probeZ, probeZ)
    if pz then
      local entry
      for _ = 1, #state.smallPool do
        entry = state.smallPool[state.nextSmall]
        state.nextSmall = (state.nextSmall % #state.smallPool) + 1
        if entry.debrisKind ~= "metal" or math.random() < metalUseChance then
          break
        end
      end

      local scale = randRange(entry.minScale or 1.0, entry.maxScale or 1.0)
      local rot = quatFromEuler(randRange(-0.22, 0.22), randRange(-0.22, 0.22), math.random() * math.pi * 2)

      entry.pos:set(px, py, pz + sc.groundOffset * scale)
      entry.rot = rot
      entry.scale = scale
      entry.active = true
      entry.settled = true
      entry.flightTime = 0
      entry.age = 0
      entry.lifetime = sc.lifetimeSeconds
      entry.lifetimeSource = sc
      if entry.lifetime then
        state.timedEntries[entry] = true
      else
        state.timedEntries[entry] = nil
      end
      spawned = spawned + 1

      if entry.paintTinted then
        objects.applyVehicleTint(entry, tintColor)
      end

      if entry.obj then
        util.showTSStatic(entry.obj)
        entry.obj.scale = vec3(scale, scale, scale)
        entry.obj:setPosRot(
          entry.pos.x, entry.pos.y, entry.pos.z,
          rot.x, rot.y, rot.z, rot.w
        )
      end
    end
  end
  return spawned
end


function M.launchMedium(impactPos, impactVel, intensity, tintColor)
  local count
  state.nextMedium, count = launchBallisticBurst(state.mediumPool, state.nextMedium, impactPos, impactVel, intensity, state.cfg.medium, true, tintColor)
  return count or 0
end

function M.launchLarge(impactPos, impactVel, intensity, tintColor)
  local count
  state.nextLarge, count = launchBallisticBurst(state.largePool, state.nextLarge, impactPos, impactVel, intensity, state.cfg.large, true, tintColor)
  return count or 0
end

function M.launchGlass(params, impactPos, impactVel, severity, lifetimeSource)
  local count
  state.nextGlass, count = launchBallisticBurst(state.glassPool, state.nextGlass, impactPos, impactVel, severity, params, true, nil, lifetimeSource)
  return count or 0
end

M.scatterSmallBits = scatterSmallBits

return M
