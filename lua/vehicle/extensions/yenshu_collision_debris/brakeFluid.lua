-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Rate-limited brake-fluid event emission for damaged wheels. Damage evidence
-- collection lives in brakeFluidDamage.lua; wheel naming/beam matching lives in
-- wheelIdentity.lua.

local M = {}

local util = require("vehicle/extensions/yenshu_collision_debris/util")
local brakeFluidDamage = require("vehicle/extensions/yenshu_collision_debris/brakeFluidDamage")
local wheelIdentity = require("vehicle/extensions/yenshu_collision_debris/wheelIdentity")

local clampUnitRange = util.clampUnitRange
local queueCollisionEvent = util.queueCollisionEvent

local brakeFluidSentWheels = {}

local function scanAndQueueBrakeFluid(probe, damageSnapshot)
  if not probe then return end
  local damaged = brakeFluidDamage.getDamagedWheels(probe, damageSnapshot)
  local queued = 0

  for _, wheelDamage in ipairs(damaged) do
    local previousWheelDamage = brakeFluidSentWheels[wheelDamage.key] or 0
    local shouldQueue = previousWheelDamage <= 0 or wheelDamage.damage > previousWheelDamage + 0.15
    if queued < 4 and shouldQueue then
      local severity = clampUnitRange(wheelDamage.damage * (0.45 + probe.intensity * 0.55))
      local pos = wheelDamage.pos
      local vel = probe.vel
      local didQueue = queueCollisionEvent(
        "onVehicleBrakeFluid",
        "%d, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f",
        util.vehicleId(),
        pos.x, pos.y, pos.z,
        vel.x, vel.y, vel.z,
        severity
      )
      if didQueue then
        brakeFluidSentWheels[wheelDamage.key] = wheelDamage.damage
        queued = queued + 1
      end
    end
  end

end



M.scanAndQueue = scanAndQueueBrakeFluid

M.getBeamWheelKey = wheelIdentity.getBeamWheelKey

function M.reset()
  brakeFluidSentWheels = {}
end

return M
