-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Generic ground sampling, surface orientation, and planar direction helpers
-- used by the ground-decal object pool.

local M = {}

local geUtils = require("ge/extensions/yenshu/collision/debris/geUtils")

local randRange = geUtils.randRange

local function jitterPlanarDirection(velocity, maxRadians)
  if not velocity then return velocity end
  local planarLength = math.sqrt(velocity.x * velocity.x + velocity.y * velocity.y)
  if planarLength < 0.5 then return velocity end

  local angle = (math.random() * 2.0 - 1.0) * maxRadians
  local c = math.cos(angle)
  local s = math.sin(angle)
  return vec3(
    velocity.x * c - velocity.y * s,
    velocity.x * s + velocity.y * c,
    velocity.z or 0
  )
end

local function sampleGroundPoint(pos, groundOffset)
  local groundZ = geUtils.probeGroundHeight(pos.x, pos.y, pos.z + 0.2, 15.0)
  if not groundZ then return nil, nil end

  -- Estimate local surface normal for sloped roads/hills
  local eps = 0.35
  local normal = vec3(0, 0, 1)
  if be and be.getSurfaceHeightBelow then
    local neighborProbeZ = groundZ + 0.35
    local zx = be:getSurfaceHeightBelow(vec3(pos.x + eps, pos.y, neighborProbeZ))
    local zy = be:getSurfaceHeightBelow(vec3(pos.x, pos.y + eps, neighborProbeZ))
    if zx and zy and zx > -1e10 and zy > -1e10 and zx <= neighborProbeZ and zy <= neighborProbeZ then
      local tx = vec3(eps, 0, zx - groundZ)
      local ty = vec3(0, eps, zy - groundZ)
      local n = tx:cross(ty)
      if n:length() > 1e-4 then
        normal = n:normalized()
        if normal.z < 0 then normal = -normal end
      end
    end
  end

  return vec3(pos.x, pos.y, groundZ + groundOffset), normal
end

local function buildSurfaceQuat(normal, velocity, useRandomYaw)
  local dir = nil
  if not useRandomYaw and velocity then
    dir = vec3(velocity.x, velocity.y, 0)
    if dir:length() < 0.5 then
      dir = nil
    else
      dir:normalize()
    end
  end

  if not dir then
    local angle = math.random() * math.pi * 2
    dir = vec3(math.cos(angle), math.sin(angle), 0)
  end

  -- Project forward direction onto the surface plane
  local forward = dir - normal * dir:dot(normal)
  if forward:length() < 1e-4 then
    forward = vec3(1, 0, 0)
  else
    forward:normalize()
  end

  if quatFromDir then
    return quatFromDir(forward, normal)
  end
  return quatFromEuler(0, 0, math.atan2(forward.y, forward.x) - math.pi * 0.5)
end


M.randRange = randRange
M.jitterPlanarDirection = jitterPlanarDirection
M.sampleGroundPoint = sampleGroundPoint
M.buildSurfaceQuat = buildSurfaceQuat

return M
