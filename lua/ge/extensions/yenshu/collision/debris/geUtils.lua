-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Shared Game Engine math, vector, ground-probe, and object-pool helpers.

local M = {}

local function clampRange(value, minVal, maxVal)
  return math.max(minVal, math.min(maxVal, value))
end

local function clampUnitRange(value)
  return clampRange(value or 0, 0, 1)
end

local function validWorldPos(pos)
  return pos and tonumber(pos.x) and tonumber(pos.y) and tonumber(pos.z)
end

local function copyVector(value)
  if not validWorldPos(value) then return nil end
  return vec3(value.x, value.y, value.z)
end

local function randRange(minVal, maxVal)
  return minVal + math.random() * (maxVal - minVal)
end

local function randomUnitQuat()
  local rx = math.random() * math.pi * 2
  local ry = math.random() * math.pi * 2
  local rz = math.random() * math.pi * 2
  return quatFromEuler(rx, ry, rz)
end

local probeStartPos = vec3(0, 0, 0)
local probeDownDirection = vec3(0, 0, -1)

local function probeGroundHeight(x, y, probeZ, maxDist)
  probeStartPos:set(x, y, probeZ)
  if be and be.getSurfaceHeightBelow then
    local z = be:getSurfaceHeightBelow(probeStartPos)
    if z and z > -1e10 and z <= probeZ then
      return z
    end
  end
  if castRayStatic then
    local rayLength = maxDist or 20.0
    local hitDist = castRayStatic(probeStartPos, probeDownDirection, rayLength)
    if hitDist and hitDist < rayLength then
      return probeZ - hitDist
    end
  end
  return nil
end

local function getGroundHeightXYZ(x, y, z, prevZ, maxDist)
  local probeZ = math.max(z, prevZ or z) + 0.05
  return probeGroundHeight(x, y, probeZ, maxDist)
end

local function getGroundHeight(pos, prevZ, maxDist)
  return getGroundHeightXYZ(pos.x, pos.y, pos.z, prevZ, maxDist)
end

local function setHiddenState(obj, hidden)
  if obj and obj.setHidden then
    obj:setHidden(hidden)
  end
end

local function hideTSStatic(obj, hiddenPosition)
  setHiddenState(obj, true)
  if obj and obj.setPosRot then
    obj:setPosRot(hiddenPosition.x, hiddenPosition.y, hiddenPosition.z, 0, 0, 0, 1)
  end
end

local function showTSStatic(obj)
  setHiddenState(obj, false)
end

local function createHiddenTSStatic(shapePath, objectName, hiddenPosition, logTag, useInstanceRenderData, useInstanceColor)
  local staticObj = createObject("TSStatic")
  if not staticObj then
    log("E", logTag or "yenshu_collision_debris", "Failed to create TSStatic for " .. tostring(shapePath))
    return nil
  end

  staticObj:setField("shapeName", 0, shapePath)
  staticObj:setField("collisionType", 0, "None")
  staticObj:setField("decalType", 0, "None")
  if useInstanceRenderData then
    staticObj.useInstanceRenderData = true
  end
  if useInstanceColor then
    staticObj:setField("instanceColor", 0, "1 1 1 1")
  end
  staticObj.canSave = false
  hideTSStatic(staticObj, hiddenPosition)
  staticObj:registerObject(objectName)

  if scenetree and scenetree.MissionGroup then
    scenetree.MissionGroup:addObject(staticObj)
  end

  return staticObj
end

M.validWorldPos = validWorldPos
M.clampRange = clampRange
M.clampUnitRange = clampUnitRange
M.copyVector = copyVector
M.randRange = randRange
M.randomUnitQuat = randomUnitQuat
M.probeGroundHeight = probeGroundHeight
M.getGroundHeight = getGroundHeight
M.getGroundHeightXYZ = getGroundHeightXYZ
M.hideTSStatic = hideTSStatic
M.showTSStatic = showTSStatic
M.createHiddenTSStatic = createHiddenTSStatic

return M
