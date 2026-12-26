-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Experimental fixed-color liquid droplet bursts from real perpendicular impacts.
-- Uses physical node collisions as instant trigger/direction evidence, while oil
-- and coolant emit from separate nearest engine-block/radiator nodes. Damage
-- gating is intentionally unfinished, so this module is opt-in only.

local M = { experimental = true }

local util = require("vehicle/extensions/yenshu_collision_debris/util")
local nodeCollisionEvents = require("vehicle/extensions/yenshu_collision_debris/nodeCollisionEvents")
local radiatorPosition = require("vehicle/extensions/yenshu_collision_debris/radiatorPosition")

local PARTICLE_OIL_SPRAY = 4177
local PARTICLE_COOLANT_SPRAY = 4178
local MIN_PERPENDICULAR_SPEED = 2.5
local IMPACT_SPEED_FOR_FULL_INTENSITY = 12.0
local COLLISION_COOLDOWN = 0.45
local PULSE_INTERVAL = 0.018

local activeBurst = nil
local nextCollisionTime = 0
local graphicsTime = 0
local enabled = false
local wheelNodeIds = nil

local function currentTime()
  if obj and obj.getSimTime then
    local simTime = obj:getSimTime()
    if tonumber(simTime) then return simTime end
  end
  return graphicsTime
end

local function copyVector(v)
  if not v or not tonumber(v.x) or not tonumber(v.y) or not tonumber(v.z) then return nil end
  return vec3(v.x, v.y, v.z)
end

local function normalizedVector(v)
  if not v or not tonumber(v.x) or not tonumber(v.y) or not tonumber(v.z) then return nil end
  local lengthSq = v.x * v.x + v.y * v.y + v.z * v.z
  if lengthSq < 0.000001 then return nil end
  local invLength = 1 / math.sqrt(lengthSq)
  return vec3(v.x * invLength, v.y * invLength, v.z * invLength)
end

local function surfaceTangentialVelocity(vel, normalDirection)
  local normalSpeed = vel.x * normalDirection.x + vel.y * normalDirection.y + vel.z * normalDirection.z
  return vec3(
    vel.x - normalDirection.x * normalSpeed,
    vel.y - normalDirection.y * normalSpeed,
    vel.z - normalDirection.z * normalSpeed
  )
end

local function emitAtNode(nodeId, direction, vel, spawnSpread, particleType, count)
  nodeId = util.normalizeNodeId(nodeId)
  if not obj or not obj.addParticleVelWidthTypeCount or not nodeId then return false end
  return pcall(obj.addParticleVelWidthTypeCount, obj, nodeId, direction, vel, 1, spawnSpread, particleType, count)
end

local function nearestEngineNodeId(referencePos)
  if not referencePos or not tonumber(referencePos.x) or not tonumber(referencePos.y) or not tonumber(referencePos.z) then return nil end
  local bestNodeId = nil
  local bestDistanceSq = math.huge

  local function considerNode(rawNodeId)
    local nodeId = util.normalizeNodeId(rawNodeId)
    if not nodeId then return end
    local pos = util.getAbsoluteNodePosition(nodeId)
    if not pos or not tonumber(pos.x) or not tonumber(pos.y) or not tonumber(pos.z) then return end
    local dx = pos.x - referencePos.x
    local dy = pos.y - referencePos.y
    local dz = pos.z - referencePos.z
    local distanceSq = dx * dx + dy * dy + dz * dz
    if distanceSq < bestDistanceSq then
      bestDistanceSq = distanceSq
      bestNodeId = nodeId
    end
  end

  for _, engine in ipairs(util.collectCombustionEngines()) do
    if type(engine.engineBlockNodes) == "table" then
      for _, nodeId in pairs(engine.engineBlockNodes) do
        considerNode(nodeId)
      end
    end
    considerNode(engine.engineNodeID)
  end
  return bestNodeId
end

local function emitPulse(burst)
  local spawnSpread = 0.025 + burst.intensity * 0.02
  local emittedOil = emitAtNode(burst.oilNodeId, burst.direction, burst.vel, spawnSpread, PARTICLE_OIL_SPRAY, 2)
  local emittedCoolant = emitAtNode(burst.coolantNodeId, burst.direction, burst.vel, spawnSpread, PARTICLE_COOLANT_SPRAY, 2)
  return emittedOil or emittedCoolant
end

local function startBurst(nodeId, direction, vel, intensity)
  local referencePos = util.getAbsoluteNodePosition(nodeId)
  local oilNodeId = nearestEngineNodeId(referencePos) or nodeId
  local coolantNodeId = radiatorPosition.getNearestNodeId(referencePos) or nodeId
  if oilNodeId == coolantNodeId and oilNodeId ~= nodeId then
    oilNodeId = nodeId
  end
  activeBurst = {
    oilNodeId = oilNodeId,
    coolantNodeId = coolantNodeId,
    direction = direction,
    vel = vel,
    intensity = intensity,
    pulsesRemaining = 10 + math.floor(intensity * 5 + 0.5),
    pulseTimer = 0,
  }
  emitPulse(activeBurst)
  activeBurst.pulsesRemaining = activeBurst.pulsesRemaining - 1
  activeBurst.pulseTimer = PULSE_INTERVAL
end

local function isWheelNode(nodeId)
  if not wheelNodeIds then
    wheelNodeIds = {}
    util.collectWheelNodeIds(wheelNodeIds)
  end
  return wheelNodeIds[nodeId] == true
end

local function penetrationVelocityGate(depth)
  if not tonumber(physicsDt) or physicsDt == 0 or not tonumber(depth) then return 0 end
  return depth * 0.5 / physicsDt
end

function M.recordNodeCollision(nodeId, _pos, normal, nodeVel, perpendicularVel, _slipVec, _slipVel, _slipForce, _normalForce, depth, _materialId1, _materialId2)
  if not enabled or not tonumber(nodeId) then return false end
  nodeId = util.normalizeNodeId(nodeId)
  if not nodeId or isWheelNode(nodeId) then return false end

  -- BeamNG reports contact compression with negative perpendicular velocity
  -- and contact resolution/rebound with positive velocity. Stock particles
  -- use only the positive value after compensating penetration correction.
  local impactSpeed = tonumber(perpendicularVel) or 0
  if impactSpeed < MIN_PERPENDICULAR_SPEED then return false end
  if impactSpeed <= penetrationVelocityGate(depth) then return false end
  if currentTime() < nextCollisionTime then return false end

  local direction = normalizedVector(normal)
  local vel = copyVector(nodeVel)
  if not direction or not vel then return false end
  -- Contact normals point opposite the outward liquid splash direction.
  -- Keep tangential vehicle motion, but remove inherited motion into the
  -- contact surface so the collision-normal spray controls the splash side.
  local splashVelocity = surfaceTangentialVelocity(vel, direction)
  direction = -direction

  local intensity = util.clamp01(impactSpeed / IMPACT_SPEED_FOR_FULL_INTENSITY)
  startBurst(nodeId, direction, splashVelocity, intensity)
  nextCollisionTime = currentTime() + COLLISION_COOLDOWN
  return true
end

nodeCollisionEvents.registerListener(M.recordNodeCollision)

function M.update(dt)
  dt = dt or 0
  graphicsTime = graphicsTime + dt
  if not activeBurst then return end

  activeBurst.pulseTimer = activeBurst.pulseTimer - dt
  while activeBurst and activeBurst.pulseTimer <= 0 and activeBurst.pulsesRemaining > 0 do
    emitPulse(activeBurst)
    activeBurst.pulsesRemaining = activeBurst.pulsesRemaining - 1
    activeBurst.pulseTimer = activeBurst.pulseTimer + PULSE_INTERVAL
  end
  if activeBurst and activeBurst.pulsesRemaining <= 0 then
    activeBurst = nil
  end
end

function M.setEnabled(state)
  enabled = state and true or false
  if not enabled then M.reset() end
end

function M.reset()
  activeBurst = nil
  nextCollisionTime = 0
end

return M
