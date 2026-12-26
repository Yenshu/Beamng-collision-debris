-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Radiator node discovery and world-position estimation for coolant effects.

local M = {}

local util = require("vehicle/extensions/yenshu_collision_debris/util")

local getAbsoluteNodePosition = util.getAbsoluteNodePosition
local addNodeIdToSet = util.addNodeIdToSet

local function radiatorGroupValueMatches(value)
  if type(value) ~= "string" then return false end
  return string.lower(value) == "radiator"
end

local function isRadiatorEngineGroup(value)
  if radiatorGroupValueMatches(value) then return true end
  if type(value) == "table" then
    local found = false
    for key, entry in pairs(value) do
      if radiatorGroupValueMatches(entry) or (entry == true and radiatorGroupValueMatches(key)) then
        found = true
      end
    end
    return found
  end
  return false
end

local function beamUsesRadiatorDeformGroup(beam)
  if type(beam) ~= "table" then return false end
  local groups = {}
  util.collectBeamDeformGroups(groups, beam)
  for name in pairs(groups) do
    if string.find(string.lower(name), "radiator", 1, true) then return true end
  end
  return false
end

local cachedNodeIds = nil

local function discoverRadiatorNodeIds()
  local nodeIds = {}
  if v and v.data and type(v.data.nodes) == "table" then
    for key, node in pairs(v.data.nodes) do
      if type(node) == "table" then
        if isRadiatorEngineGroup(node.engineGroup) then
          addNodeIdToSet(nodeIds, node.cid or key)
        end
      end
    end
  end

  local hasDirectNode = false
  for _ in pairs(nodeIds) do hasDirectNode = true break end

  if not hasDirectNode and beamstate and type(beamstate.deformGroupsTriggerBeam) == "table" and v and v.data and type(v.data.beams) == "table" then
    for groupName, beamId in pairs(beamstate.deformGroupsTriggerBeam) do
      if string.find(string.lower(tostring(groupName)), "radiator", 1, true) then
        local beam = v.data.beams[beamId]
        if type(beam) == "table" then
          addNodeIdToSet(nodeIds, beam.id1)
          addNodeIdToSet(nodeIds, beam.id2)
          break
        end
      end
    end
  end

  hasDirectNode = false
  for _ in pairs(nodeIds) do hasDirectNode = true break end

  if not hasDirectNode and v and v.data and type(v.data.beams) == "table" then
    for _, beam in pairs(v.data.beams) do
      if beamUsesRadiatorDeformGroup(beam) then
        addNodeIdToSet(nodeIds, beam.id1)
        addNodeIdToSet(nodeIds, beam.id2)
      end
    end
  end

  local hasAnyNode = false
  for _ in pairs(nodeIds) do hasAnyNode = true break end
  if hasAnyNode then
    cachedNodeIds = nodeIds
  end
  return nodeIds
end

local function getNearestRadiatorNodeId(referencePos)
  if not referencePos or not tonumber(referencePos.x) or not tonumber(referencePos.y) or not tonumber(referencePos.z) then return nil end
  local nodeIds = cachedNodeIds or discoverRadiatorNodeIds()
  local bestNodeId = nil
  local bestDistanceSq = math.huge
  for nodeId in pairs(nodeIds) do
    local pos = getAbsoluteNodePosition(nodeId)
    if pos and tonumber(pos.x) and tonumber(pos.y) and tonumber(pos.z) then
      local dx = pos.x - referencePos.x
      local dy = pos.y - referencePos.y
      local dz = pos.z - referencePos.z
      local distanceSq = dx * dx + dy * dy + dz * dz
      if distanceSq < bestDistanceSq then
        bestDistanceSq = distanceSq
        bestNodeId = nodeId
      end
    end
  end
  return bestNodeId
end

local function getRadiatorWorldPosition()
  local nodeIds = cachedNodeIds or discoverRadiatorNodeIds()

  local sum = vec3(0, 0, 0)
  local count = 0
  for nodeId in pairs(nodeIds) do
    local pos = getAbsoluteNodePosition(nodeId)
    if pos then
      sum = sum + pos
      count = count + 1
    end
  end
  if count > 0 then
    return sum * (1 / count), count
  end

  if obj and obj.getPosition and obj.getDirectionVector then
    local pos = obj:getPosition()
    local forward = obj:getDirectionVector()
    if pos and forward then
      return pos + forward * 1.8, 0
    end
  end
  return nil, 0
end


M.getWorldPosition = getRadiatorWorldPosition
M.getNearestNodeId = getNearestRadiatorNodeId

return M
