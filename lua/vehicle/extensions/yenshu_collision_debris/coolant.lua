-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Coolant leak state machine and Vehicle Lua command signaling. Radiator
-- evidence collection lives in radiatorStatus.lua; radiator positioning lives
-- in radiatorPosition.lua.

local M = {}

local util = require("vehicle/extensions/yenshu_collision_debris/util")
local radiatorStatus = require("vehicle/extensions/yenshu_collision_debris/radiatorStatus")
local radiatorPosition = require("vehicle/extensions/yenshu_collision_debris/radiatorPosition")

local clampUnitRange = util.clampUnitRange
local queueCollisionEvent = util.queueCollisionEvent

local RADIATOR_SCAN_INTERVAL = 0.1
local RADIATOR_STOP_SPEED = 0.35
local RADIATOR_STOP_DELAY = 2.0
local RADIATOR_POOL_UPDATE_INTERVAL = 0.5
local RECENT_IMPACT_WINDOW = 0.75

local radiatorScanTimer = 0
local radiatorTimingAccumulator = 0
local radiatorMonitorInitialized = false
local radiatorWasBroken = false
local radiatorFirstBreakDone = false
local radiatorStoppedTime = 0
local radiatorPoolEpisode = 0
local radiatorPoolActive = false
local radiatorPoolUpdateTimer = 0
local radiatorInitialCoolantMass = nil
local radiatorLastHasCoolant = true
local radiatorLastSeverity = 0
local radiatorImpactSplashCooldown = 0
local recentImpactIntensity = 0
local recentImpactTimer = 0

local function queueCoolantBreak(pos, vel, severity, impactIntensity)
  local speed = vel and vel:length() or 0
  local damageSeverity = clampUnitRange(severity or 0)
  local crashIntensity
  if impactIntensity ~= nil then
    crashIntensity = clampUnitRange(impactIntensity)
  else
    crashIntensity = clampUnitRange(speed / 25.0)
  end
  local impactSeverity = clampUnitRange(damageSeverity + crashIntensity * (1.0 - damageSeverity) * 0.5)
  local queued = queueCollisionEvent(
    "onVehicleCoolantBreak",
    "%d, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f",
    util.vehicleId(), pos.x, pos.y, pos.z, vel.x, vel.y, vel.z, impactSeverity
  )
  if queued then
    radiatorImpactSplashCooldown = 2.0
  end
  return queued
end

local function radiatorHasCoolant(coolantMass)
  if not coolantMass or not radiatorInitialCoolantMass then return true end
  return coolantMass > math.max(0.05, radiatorInitialCoolantMass * 0.03)
end

local function queueCoolantPool(pos, severity)
  return queueCollisionEvent(
    "onVehicleCoolantPool",
    "%d, %d, %.3f, %.3f, %.3f, %.3f",
    util.vehicleId(), radiatorPoolEpisode, pos.x, pos.y, pos.z, severity
  )
end

local function queueCoolantPoolStop(reset)
  return queueCollisionEvent("onVehicleCoolantPoolStop", reset and "%d, true" or "%d", util.vehicleId())
end

local function updateCoolantMonitor(dt, damageSnapshot)
  dt = dt or 0
  radiatorTimingAccumulator = radiatorTimingAccumulator + dt
  radiatorScanTimer = radiatorScanTimer - dt
  if radiatorScanTimer > 0 then return end
  radiatorScanTimer = RADIATOR_SCAN_INTERVAL

  local elapsed = radiatorTimingAccumulator
  radiatorTimingAccumulator = 0

  local severity, broken, coolantMass, _, rawDamage, authoritative = radiatorStatus.get(damageSnapshot)
  radiatorLastSeverity = severity
  if coolantMass and not radiatorInitialCoolantMass then
    radiatorInitialCoolantMass = coolantMass
  end
  local coolantMassDrop = (coolantMass and radiatorInitialCoolantMass) and math.max(0, radiatorInitialCoolantMass - coolantMass) or 0
  local leaking = broken or (authoritative and rawDamage > 0.004 and coolantMassDrop > 0.005)
  local hasCoolant = radiatorHasCoolant(coolantMass)
  radiatorLastHasCoolant = hasCoolant

  local vx, vy, vz = obj:getVelocityXYZ()
  local speedSquared = vx * vx + vy * vy + vz * vz

  if not radiatorMonitorInitialized then
    radiatorMonitorInitialized = true
    radiatorWasBroken = leaking
  elseif leaking and not radiatorWasBroken and not radiatorFirstBreakDone then
    radiatorFirstBreakDone = true
    local pos = radiatorPosition.getWorldPosition()
    if pos and hasCoolant then
      local impactIntensity = recentImpactTimer > 0 and recentImpactIntensity or nil
      queueCoolantBreak(pos, vec3(vx, vy, vz), severity, impactIntensity)
    end
  end
  radiatorWasBroken = leaking

  local speed = math.sqrt(speedSquared)
  if not leaking or speed >= RADIATOR_STOP_SPEED then
    if radiatorPoolActive then
      queueCoolantPoolStop()
    end
    radiatorStoppedTime = 0
    radiatorPoolActive = false
    return
  end

  radiatorStoppedTime = radiatorStoppedTime + elapsed
  if radiatorStoppedTime < RADIATOR_STOP_DELAY then return end

  if not hasCoolant then
    if radiatorPoolActive then
      queueCoolantPoolStop()
    end
    radiatorPoolActive = false
    return
  end

  if not radiatorPoolActive then
    radiatorPoolActive = true
    radiatorPoolEpisode = radiatorPoolEpisode + 1
    radiatorPoolUpdateTimer = 0
  end

  radiatorPoolUpdateTimer = radiatorPoolUpdateTimer - elapsed
  if radiatorPoolUpdateTimer > 0 then return end
  radiatorPoolUpdateTimer = RADIATOR_POOL_UPDATE_INTERVAL

  local pos = radiatorPosition.getWorldPosition()
  if not pos then return end
  queueCoolantPool(pos, severity)
end



M.getWorldPosition = radiatorPosition.getWorldPosition

M.queueBreak = queueCoolantBreak

function M.recordImpact(intensity)
  local clampedIntensity = clampUnitRange(intensity or 0)
  recentImpactIntensity = recentImpactTimer > 0 and math.max(recentImpactIntensity, clampedIntensity) or clampedIntensity
  recentImpactTimer = RECENT_IMPACT_WINDOW
end

function M.update(dt, damageSnapshot)
  dt = dt or 0
  radiatorImpactSplashCooldown = math.max(0, radiatorImpactSplashCooldown - dt)
  if recentImpactTimer > 0 then
    recentImpactTimer = math.max(0, recentImpactTimer - dt)
    if recentImpactTimer == 0 then
      recentImpactIntensity = 0
    end
  end
  updateCoolantMonitor(dt, damageSnapshot)
end

function M.getState()
  return {
    wasBroken = radiatorWasBroken,
    lastHasCoolant = radiatorLastHasCoolant,
    impactSplashCooldown = radiatorImpactSplashCooldown,
    lastSeverity = radiatorLastSeverity,
  }
end

function M.reset()
  queueCoolantPoolStop(true)
  radiatorScanTimer = 0
  radiatorTimingAccumulator = 0
  radiatorMonitorInitialized = false
  radiatorWasBroken = false
  radiatorFirstBreakDone = false
  radiatorStoppedTime = 0
  radiatorPoolEpisode = 0
  radiatorPoolActive = false
  radiatorPoolUpdateTimer = 0
  radiatorInitialCoolantMass = nil
  radiatorLastHasCoolant = true
  radiatorLastSeverity = 0
  radiatorImpactSplashCooldown = 0
  recentImpactIntensity = 0
  recentImpactTimer = 0
end

return M
