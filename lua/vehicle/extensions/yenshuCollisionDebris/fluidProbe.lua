-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Post-impact fluid damage probe.
-- Re-scans engine and wheel damage for a short window after a crash, merging
-- wheel-impact evidence while preserving the original one-leak rate limits.

local M = {}

local util = require("vehicle/extensions/yenshuCollisionDebris/util")
local brakeFluid = require("vehicle/extensions/yenshuCollisionDebris/brakeFluid")
local engineDamage = require("vehicle/extensions/yenshuCollisionDebris/engineDamage")
local motionEvidence = require("vehicle/extensions/yenshuCollisionDebris/motionEvidence")

local queueCollisionEvent = util.queueCollisionEvent

local FLUID_PROBE_DELAY = 0.45
local FLUID_PROBE_INTERVAL = 0.35
local FLUID_PROBE_SCANS = 5

local pendingFluidProbe = nil
local lastSentEngineDamage = nil

function M.recordWheelImpact(wheelKey, wheelDamage)
  if not pendingFluidProbe or wheelKey == nil then return end
  pendingFluidProbe.wheelImpactDamage = pendingFluidProbe.wheelImpactDamage or {}
  pendingFluidProbe.wheelImpactDamage[wheelKey] = math.max(pendingFluidProbe.wheelImpactDamage[wheelKey] or 0, wheelDamage)
end

function M.handleImpact(avgPos, avgVel, intensity, wheelDamage)
  if pendingFluidProbe and not pendingFluidProbe.hasSent then
    if intensity >= pendingFluidProbe.intensity then
      pendingFluidProbe.pos = util.copyVector(avgPos)
      pendingFluidProbe.vel = util.copyVector(avgVel)
      pendingFluidProbe.intensity = intensity
      pendingFluidProbe.engineAnchor = motionEvidence.captureEngineAnchor(avgPos)
    end
    pendingFluidProbe.wheelImpactDamage = pendingFluidProbe.wheelImpactDamage or {}
    for wheelKey, damage in pairs(wheelDamage or {}) do
      pendingFluidProbe.wheelImpactDamage[wheelKey] = math.max(pendingFluidProbe.wheelImpactDamage[wheelKey] or 0, damage)
    end
  else
    pendingFluidProbe = {
      pos = util.copyVector(avgPos),
      vel = util.copyVector(avgVel),
      intensity = intensity,
      timer = FLUID_PROBE_DELAY,
      scansRemaining = FLUID_PROBE_SCANS,
      scanIndex = 0,
      hasSent = false,
      wheelImpactDamage = wheelDamage or {}
    }
    pendingFluidProbe.engineAnchor = motionEvidence.captureEngineAnchor(avgPos)
  end
end

local function updatePendingFluidProbe(dt, damageSnapshot)
  if not pendingFluidProbe then return end
  motionEvidence.recordAnchorSample(pendingFluidProbe.engineAnchor, dt)
  pendingFluidProbe.timer = pendingFluidProbe.timer - dt
  if pendingFluidProbe.timer > 0 then return end

  pendingFluidProbe.scanIndex = pendingFluidProbe.scanIndex + 1
  local engineDamageSeverity = engineDamage.getSeverity(damageSnapshot)

  local shouldSend = engineDamageSeverity > 0.03 and (
    not lastSentEngineDamage or engineDamageSeverity > lastSentEngineDamage + 0.15
  )
  if shouldSend then
    local pos = pendingFluidProbe.pos
    local vel = pendingFluidProbe.vel
    motionEvidence.recordAnchorSample(pendingFluidProbe.engineAnchor, 0, true)
    local anchorEvidence = motionEvidence.sampleAnchor(pendingFluidProbe.engineAnchor)
    local anchorEndPos = anchorEvidence and anchorEvidence.endPos or pos
    local pathPositions = motionEvidence.representativePathPositions(pendingFluidProbe.engineAnchor, 3)
    local firstPathPos = pathPositions[1] or pos
    local middlePathPos = pathPositions[2] or anchorEndPos
    local finalPathPos = pathPositions[3] or anchorEndPos
    local didQueue = queueCollisionEvent(
      "onVehicleFluidDamage",
      "%d, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f",
      util.vehicleId(),
      pos.x, pos.y, pos.z,
      vel.x, vel.y, vel.z,
      pendingFluidProbe.intensity,
      engineDamageSeverity,
      firstPathPos.x, firstPathPos.y, firstPathPos.z,
      middlePathPos.x, middlePathPos.y, middlePathPos.z,
      finalPathPos.x, finalPathPos.y, finalPathPos.z
    )
    if didQueue then
      pendingFluidProbe.hasSent = true
      lastSentEngineDamage = engineDamageSeverity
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

function M.cancelPending()
  pendingFluidProbe = nil
end

function M.reset()
  M.cancelPending()
  lastSentEngineDamage = nil
end

return M
