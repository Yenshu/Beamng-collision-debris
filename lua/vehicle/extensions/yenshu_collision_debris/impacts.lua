-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Structural impact coalescing and immediate crash effects.
-- Owns the short impact cooldown, combines same-crash beam events, emits
-- impact particles/telemetry, and fans the result out to fluid/scrape systems.

local M = {}

local util = require("vehicle/extensions/yenshu_collision_debris/util")
local coolant = require("vehicle/extensions/yenshu_collision_debris/coolant")
local brakeFluid = require("vehicle/extensions/yenshu_collision_debris/brakeFluid")
local fluidProbe = require("vehicle/extensions/yenshu_collision_debris/fluidProbe")
local scrape = require("vehicle/extensions/yenshu_collision_debris/scrape")

local vehicleId = util.vehicleId
local getNodeWorldPosition = util.getNodeWorldPosition
local getNodeVelocity = util.getNodeVelocity

local COOLDOWN_SECONDS = 0.22
local MIN_IMPACT_SPEED = 4.0 -- m/s (~14 km/h)
local MAX_INTENSITY = 1.0
local ENERGY_FOR_MAX_INTENSITY = 120000
local PARTICLE_SPARKS = 1
local PARTICLE_DUST = 12

local cooldown = 0
local pending = nil

local function resetPending()
  pending = nil
end

local function emitImpactParticles(id1, id2, speed, intensity)
  if not obj or not obj.addParticleByNodes or not id1 or not id2 then return end

  local sparkCount = math.max(1, math.floor(2 + intensity * 6))
  local vel = math.min(25, math.max(3, speed * 0.6))

  pcall(obj.addParticleByNodes, obj, id1, id2, vel, PARTICLE_SPARKS, 0.25, sparkCount)
  if intensity >= 0.35 then
    pcall(obj.addParticleByNodes, obj, id1, id2, vel * 0.25, PARTICLE_DUST, 0.6, math.floor(1 + intensity * 3))
  end
end


local function recordWheelImpactDamage(beam, isBreak)
  if type(beam) ~= "table" then return end
  local key = brakeFluid.getBeamWheelKey(beam)
  if key == nil then return end

  local impactWheelDamage = isBreak and 0.8 or 0.45
  if pending then
    pending.wheelDamage = pending.wheelDamage or {}
    pending.wheelDamage[key] = math.max(pending.wheelDamage[key] or 0, impactWheelDamage)
  else
    fluidProbe.recordWheelImpact(key, impactWheelDamage)
  end
end

local function recordBeamImpact(beamId, weightEnergy, isBreak)
  if not v or not v.data or not v.data.beams then return false, "no_beam_data" end

  local beam = v.data.beams[beamId]
  if not beam or not beam.id1 or not beam.id2 then return false, "invalid_beam" end

  if cooldown > 0 then
    recordWheelImpactDamage(beam, isBreak)
    return false, "cooldown"
  end

  local pos = getNodeWorldPosition(beam.id1)
  if not pos then return false, "no_node_position" end

  local vel = getNodeVelocity(beam.id1)
  local speed = vel:length()
  if speed < MIN_IMPACT_SPEED and not isBreak then return false, "below_speed" end

  if not pending then
    pending = {
      posSum = vec3(pos.x, pos.y, pos.z),
      velSum = vec3(vel.x, vel.y, vel.z),
      count = 1,
      brokenCount = isBreak and 1 or 0,
      totalEnergy = weightEnergy,
      peakEnergy = weightEnergy,
      peakNode1 = beam.id1,
      peakNode2 = beam.id2,
      peakSpeed = speed,
      wheelDamage = {}
    }
  else
    pending.posSum = pending.posSum + pos
    pending.velSum = pending.velSum + vel
    pending.count = pending.count + 1
    if isBreak then
      pending.brokenCount = pending.brokenCount + 1
    end
    pending.totalEnergy = pending.totalEnergy + weightEnergy
    if weightEnergy > pending.peakEnergy then
      pending.peakEnergy = weightEnergy
      pending.peakNode1 = beam.id1
      pending.peakNode2 = beam.id2
    end
    if speed > pending.peakSpeed then
      pending.peakSpeed = speed
    end
  end
  recordWheelImpactDamage(beam, isBreak)

  return true, "recorded"
end

local function flushPendingImpact()
  if not pending then return end
  local invCount = 1 / pending.count
  local avgPos = pending.posSum * invCount
  local avgVel = pending.velSum * invCount
  local energyIntensity = pending.totalEnergy / ENERGY_FOR_MAX_INTENSITY
  local speedIntensity = math.max(0, math.min(1, (pending.peakSpeed - MIN_IMPACT_SPEED) / 18.0))
  local intensity = math.min(MAX_INTENSITY, math.max(0.15, energyIntensity, speedIntensity))

  emitImpactParticles(pending.peakNode1, pending.peakNode2, pending.peakSpeed, intensity)

  util.queueCollisionEvent(
    "onVehicleImpact",
    "%d, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %d",
    vehicleId(),
    avgPos.x, avgPos.y, avgPos.z,
    avgVel.x, avgVel.y, avgVel.z,
    intensity,
    pending.brokenCount
  )

  coolant.recordImpact(intensity)
  local coolantState = coolant.getState()
  if coolantState.wasBroken and coolantState.lastHasCoolant and coolantState.impactSplashCooldown <= 0 then
    local radiatorPos = coolant.getWorldPosition()
    if radiatorPos then
      coolant.queueBreak(radiatorPos, avgVel, coolantState.lastSeverity, intensity)
    end
  end

  fluidProbe.handleImpact(avgPos, avgVel, intensity, pending.wheelDamage)

  scrape.onImpact(intensity)

  cooldown = COOLDOWN_SECONDS
  resetPending()
end


M.recordBeamImpact = recordBeamImpact

function M.update(dt)
  dt = dt or 0
  if cooldown > 0 then
    cooldown = math.max(0, cooldown - dt)
  end
  if pending and cooldown <= 0 then
    flushPendingImpact()
  end
end

M.clearPending = resetPending

function M.reset()
  cooldown = 0
  resetPending()
end

return M
