-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Post-impact fluid damage probe.
-- Re-scans engine and wheel damage for a short window after a crash, merging
-- wheel-impact evidence while preserving the original one-leak rate limits.

local M = {}

local util = require("vehicle/extensions/yenshu_collision_debris/util")
local brakeFluid = require("vehicle/extensions/yenshu_collision_debris/brakeFluid")
local engineDamage = require("vehicle/extensions/yenshu_collision_debris/engineDamage")

local queueCollisionEvent = util.queueCollisionEvent

local FLUID_PROBE_DELAY = 0.45
local FLUID_PROBE_INTERVAL = 0.35
local FLUID_PROBE_SCANS = 5

local pendingFluidProbe = nil

function M.recordWheelImpact(wheelKey, wheelDamage)
  if not pendingFluidProbe or wheelKey == nil then return end
  pendingFluidProbe.wheelImpactDamage = pendingFluidProbe.wheelImpactDamage or {}
  pendingFluidProbe.wheelImpactDamage[wheelKey] = math.max(pendingFluidProbe.wheelImpactDamage[wheelKey] or 0, wheelDamage)
end

function M.handleImpact(avgPos, avgVel, intensity, wheelDamage)
  if pendingFluidProbe and not pendingFluidProbe.lastSentDamage then
    if intensity >= pendingFluidProbe.intensity then
      pendingFluidProbe.pos = vec3(avgPos.x, avgPos.y, avgPos.z)
      pendingFluidProbe.vel = vec3(avgVel.x, avgVel.y, avgVel.z)
      pendingFluidProbe.intensity = intensity
    end
    pendingFluidProbe.wheelImpactDamage = pendingFluidProbe.wheelImpactDamage or {}
    for wheelKey, damage in pairs(wheelDamage or {}) do
      pendingFluidProbe.wheelImpactDamage[wheelKey] = math.max(pendingFluidProbe.wheelImpactDamage[wheelKey] or 0, damage)
    end
  else
    pendingFluidProbe = {
      pos = vec3(avgPos.x, avgPos.y, avgPos.z),
      vel = vec3(avgVel.x, avgVel.y, avgVel.z),
      intensity = intensity,
      timer = FLUID_PROBE_DELAY,
      scansRemaining = FLUID_PROBE_SCANS,
      scanIndex = 0,
      lastSentDamage = nil,
      wheelImpactDamage = wheelDamage or {}
    }
  end
end

local function updatePendingFluidProbe(dt, damageSnapshot)
  if not pendingFluidProbe then return end
  pendingFluidProbe.timer = pendingFluidProbe.timer - dt
  if pendingFluidProbe.timer > 0 then return end

  pendingFluidProbe.scanIndex = pendingFluidProbe.scanIndex + 1
  local engineDamageSeverity = engineDamage.getSeverity(damageSnapshot)

  local shouldSend = engineDamageSeverity > 0.03 and (
    not pendingFluidProbe.lastSentDamage or engineDamageSeverity > pendingFluidProbe.lastSentDamage + 0.15
  )
  if shouldSend then
    local pos = pendingFluidProbe.pos
    local vel = pendingFluidProbe.vel
    local didQueue = queueCollisionEvent(
      "onVehicleFluidDamage",
      "%d, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f",
      util.vehicleId(),
      pos.x, pos.y, pos.z,
      vel.x, vel.y, vel.z,
      pendingFluidProbe.intensity,
      engineDamageSeverity
    )
    if didQueue then
      pendingFluidProbe.lastSentDamage = engineDamageSeverity
    end
  end

  brakeFluid.scanAndQueue(pendingFluidProbe, damageSnapshot)

  pendingFluidProbe.scansRemaining = pendingFluidProbe.scansRemaining - 1
  if pendingFluidProbe.scansRemaining <= 0 then
    pendingFluidProbe = nil
  else
    pendingFluidProbe.timer = FLUID_PROBE_INTERVAL
  end
end


M.update = updatePendingFluidProbe

function M.reset()
  pendingFluidProbe = nil
end

return M
