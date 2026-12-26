-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Ballistic debris integration, ground bounce/slide handling, settling, and
-- temporary-piece expiry.

local M = {}

local state = require("ge/extensions/yenshu/collision/debris/debrisState")
local objects = require("ge/extensions/yenshu/collision/debris/debrisObjects")
local util = require("ge/extensions/yenshu/collision/debris/geUtils")

local randRange = util.randRange
local spinDelta = quat(0, 0, 0, 1)

local function settleOnGround(entry)
  entry.vel:set(0, 0, 0)
  entry.angVel:set(0, 0, 0)
  entry.sliding = false
  local flatYaw = math.random() * math.pi * 2
  local maxTilt = entry.settleTilt or 0.18
  entry.rot = quatFromEuler(randRange(-maxTilt, maxTilt), randRange(-maxTilt, maxTilt), flatYaw)
  entry.settled = true
  state.activeMoving[entry] = nil
end

function M.update(dt)
  if not state.initialized or not dt or dt <= 0 then return end
  local stepDt = math.min(dt, 0.05)

  for entry in pairs(state.activeMoving) do
    entry.flightTime = entry.flightTime + stepDt

    local dragFactor = math.max(0, 1 - state.cfg.airDrag * stepDt)
    entry.vel.x = entry.vel.x * dragFactor
    entry.vel.y = entry.vel.y * dragFactor
    entry.vel.z = entry.vel.z + state.cfg.gravity * stepDt

    local prevZ = entry.pos.z
    entry.pos.x = entry.pos.x + entry.vel.x * stepDt
    entry.pos.y = entry.pos.y + entry.vel.y * stepDt
    entry.pos.z = entry.pos.z + entry.vel.z * stepDt

    spinDelta:setFromEuler(
      entry.angVel.x * stepDt,
      entry.angVel.y * stepDt,
      entry.angVel.z * stepDt
    )
    entry.rot:setMul2(entry.rot, spinDelta)
    entry.rot:normalize()

    local groundZ = util.getGroundHeight(entry.pos, prevZ)
    if groundZ then
      local floorZ = groundZ + entry.groundOffset * entry.scale
      if entry.pos.z <= floorZ then
        entry.pos.z = floorZ
        entry.bounces = entry.bounces + 1

        if entry.sliding then
          entry.vel.z = 0
          local slideFriction = math.max(0, 1 - 1.9 * stepDt)
          entry.vel.x = entry.vel.x * slideFriction
          entry.vel.y = entry.vel.y * slideFriction
          entry.angVel:setScaled(math.max(0, 1 - 2.8 * stepDt))
          local horizontalSpeedSq = entry.vel.x * entry.vel.x + entry.vel.y * entry.vel.y
          if horizontalSpeedSq < 0.64 then
            settleOnGround(entry)
          end
        elseif entry.bounces > entry.maxBounces or math.abs(entry.vel.z) < 0.8 then
          local horizontalSpeedSq = entry.vel.x * entry.vel.x + entry.vel.y * entry.vel.y
          if entry.slide and horizontalSpeedSq > 1.44 then
            entry.vel.z = 0
            entry.vel.x = entry.vel.x * 0.78
            entry.vel.y = entry.vel.y * 0.78
            entry.angVel:setScaled(0.25)
            entry.sliding = true
          else
            settleOnGround(entry)
          end
        else
          entry.vel.z = math.abs(entry.vel.z) * entry.bounceRestitution
          entry.vel.x = entry.vel.x * entry.bounceFriction
          entry.vel.y = entry.vel.y * entry.bounceFriction
          entry.angVel:setScaled(0.55)
        end
      end
    end

    if not entry.settled and entry.flightTime >= (entry.maxFlightSeconds or state.cfg.maxFlightSeconds) then
      objects.hideEntry(entry)
    elseif entry.obj then
      entry.obj:setPosRot(
        entry.pos.x, entry.pos.y, entry.pos.z,
        entry.rot.x, entry.rot.y, entry.rot.z, entry.rot.w
      )
    end
  end

  -- Expire configured timed debris after their lifetimes
  for entry in pairs(state.timedEntries) do
    entry.age = entry.age + dt
    local lifetime = entry.lifetime
    if entry.lifetimeSource and entry.lifetimeSource.lifetimeSeconds then
      lifetime = entry.lifetimeSource.lifetimeSeconds
    end
    if lifetime and entry.age >= lifetime then
      objects.hideEntry(entry)
    end
  end
end


return M
