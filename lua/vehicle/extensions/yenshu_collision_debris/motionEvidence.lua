-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Reusable vehicle-motion evidence for post-impact placement decisions.
-- Captures a component anchor near an impact and later reports where that same
-- anchor moved, without making any fluid- or decal-specific decisions.

local M = {}

local util = require("vehicle/extensions/yenshu_collision_debris/util")

local SAMPLE_INTERVAL_SECONDS = 0.10
local MAX_PATH_SAMPLES = 24

local copyVector = util.copyVector

local validWorldPos = util.validWorldPos

local function currentVehiclePosition()
  if obj and obj.getPosition then
    local ok, pos = pcall(obj.getPosition, obj)
    if ok then return copyVector(pos) end
  end
  return nil
end

local function appendEngineNodeIds(target)
  local function addNodeId(rawNodeId)
    local nodeId = util.normalizeNodeId(rawNodeId)
    if nodeId then target[nodeId] = true end
  end

  for _, engine in ipairs(util.collectCombustionEngines()) do
    if type(engine.engineBlockNodes) == "table" then
      for key, value in pairs(engine.engineBlockNodes) do
        addNodeId(util.nodeIdFromListEntry(key, value))
      end
    end
    addNodeId(engine.engineNodeID)
  end
end

function M.engineNodeIds()
  local nodeIds = {}
  appendEngineNodeIds(nodeIds)
  return nodeIds
end

function M.nearestEngineNodeId(referencePos)
  return util.nearestNodeId(referencePos, M.engineNodeIds())
end

function M.captureNodeAnchor(referencePos, nodeIds, options)
  if not validWorldPos(referencePos) then return nil end
  local nodeId = util.nearestNodeId(referencePos, nodeIds)
  local startPos = nil
  local useVehicleFallback = false

  if nodeId then
    startPos = copyVector(util.getAbsoluteNodePosition(nodeId))
  elseif options and options.allowVehicleFallback then
    startPos = currentVehiclePosition()
    useVehicleFallback = startPos ~= nil
  end
  if not startPos then return nil end

  return {
    nodeId = nodeId,
    startPos = startPos,
    pathSamples = { copyVector(startPos) },
    sampleTimer = 0,
    useVehicleFallback = useVehicleFallback,
  }
end

function M.captureEngineAnchor(referencePos)
  return M.captureNodeAnchor(referencePos, M.engineNodeIds(), { allowVehicleFallback = false })
end

local function resolveAnchorPosition(anchor)
  if anchor.nodeId then
    local nodePos = copyVector(util.getAbsoluteNodePosition(anchor.nodeId))
    if nodePos then return nodePos, false end
    if not anchor.useVehicleFallback then return nil, false end
  end
  if anchor.useVehicleFallback then
    local vehiclePos = currentVehiclePosition()
    if vehiclePos then return vehiclePos, true end
  end
  return nil, false
end

function M.recordAnchorSample(anchor, dt, force)
  if type(anchor) ~= "table" or not validWorldPos(anchor.startPos) then return end
  anchor.sampleTimer = (anchor.sampleTimer or 0) + (dt or 0)
  if not force and anchor.sampleTimer < SAMPLE_INTERVAL_SECONDS then return end
  anchor.sampleTimer = 0

  local pos = resolveAnchorPosition(anchor)
  if not pos then return end
  anchor.pathSamples = anchor.pathSamples or { copyVector(anchor.startPos) }
  local lastPos = anchor.pathSamples[#anchor.pathSamples]
  local dx = pos.x - lastPos.x
  local dy = pos.y - lastPos.y
  local dz = pos.z - lastPos.z
  local minimumDistanceSq = force and 0.00000001 or 0.0025
  if dx * dx + dy * dy + dz * dz < minimumDistanceSq then return end

  anchor.pathSamples[#anchor.pathSamples + 1] = copyVector(pos)
  if #anchor.pathSamples > MAX_PATH_SAMPLES then
    table.remove(anchor.pathSamples, 2)
  end
end

function M.representativePathPositions(anchor, count)
  if type(anchor) ~= "table" then return {} end
  local samples = anchor.pathSamples
  if type(samples) ~= "table" or #samples == 0 then
    samples = { anchor.startPos }
  end
  count = math.max(1, math.floor(count or 1))
  local positions = {}
  if count == 1 or #samples == 1 then
    positions[1] = copyVector(samples[#samples])
    return positions
  end

  for index = 1, count do
    local fraction = (index - 1) / (count - 1)
    local scaledIndex = 1 + fraction * (#samples - 1)
    local lowerIndex = math.floor(scaledIndex)
    local upperIndex = math.min(#samples, lowerIndex + 1)
    local blend = scaledIndex - lowerIndex
    local lower = samples[lowerIndex]
    local upper = samples[upperIndex]
    positions[index] = vec3(
      lower.x + (upper.x - lower.x) * blend,
      lower.y + (upper.y - lower.y) * blend,
      lower.z + (upper.z - lower.z) * blend
    )
  end
  positions[1] = copyVector(samples[1])
  positions[count] = copyVector(samples[#samples])
  return positions
end

function M.sampleAnchor(anchor)
  if type(anchor) ~= "table" or not validWorldPos(anchor.startPos) then return nil end

  local endPos, usedVehicleFallback = resolveAnchorPosition(anchor)
  if not endPos then
    local samples = anchor.pathSamples
    if type(samples) == "table" and validWorldPos(samples[#samples]) then
      endPos = copyVector(samples[#samples])
    else
      endPos = copyVector(anchor.startPos)
    end
  end
  if not endPos then return nil end

  local displacement = vec3(
    endPos.x - anchor.startPos.x,
    endPos.y - anchor.startPos.y,
    endPos.z - anchor.startPos.z
  )
  return {
    nodeId = anchor.nodeId,
    startPos = copyVector(anchor.startPos),
    endPos = endPos,
    displacement = displacement,
    planarDistance = math.sqrt(displacement.x * displacement.x + displacement.y * displacement.y),
    usedVehicleFallback = usedVehicleFallback,
  }
end

return M
