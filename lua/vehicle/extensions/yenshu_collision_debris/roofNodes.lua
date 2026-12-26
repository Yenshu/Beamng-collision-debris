-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Static roof-candidate classification and ground-contact node probing.

local M = {}

local util = require("vehicle/extensions/yenshu_collision_debris/util")

local ROOF_TOP_FRACTION = 0.70
local ROOF_MAX_CANDIDATES_PER_SIDE = 12

local candidates = nil
local nodeScanCache = {}
local rayStart = nil
local rayDown = nil

local function lowerText(value)
  return string.lower(tostring(value or ""))
end

local function hasRoofName(node)
  if type(node) ~= "table" then return false end
  local text = lowerText(node.name) .. " " .. lowerText(node.tag)
  if type(node.group) == "string" then text = text .. " " .. lowerText(node.group) end
  return string.find(text, "roof", 1, true) ~= nil
end

local function buildCandidates()
  if candidates then return end
  candidates = {}
  if not obj or not v or not v.data or type(v.data.nodes) ~= "table" then return end

  local wheelNodes = {}
  util.collectWheelNodeIds(wheelNodes)

  local entries = {}
  local minZ, maxZ = math.huge, -math.huge
  for key, node in pairs(v.data.nodes) do
    local nodeId = type(node) == "table" and util.normalizeNodeId(node.cid) or nil
    if not nodeId then nodeId = util.normalizeNodeId(key) end
    local pos = type(node) == "table" and node.pos or nil
    if nodeId and pos and type(pos.z) == "number" and not wheelNodes[nodeId]
      and node.collision ~= false and node.staticCollision ~= false then
      entries[#entries + 1] = {
        id = nodeId,
        x = pos.x or 0,
        z = pos.z,
        roofNamed = hasRoofName(node),
      }
      minZ = math.min(minZ, pos.z)
      maxZ = math.max(maxZ, pos.z)
    end
  end

  local height = maxZ - minZ
  if height < 0.35 then return end
  local roofCut = minZ + height * ROOF_TOP_FRACTION
  local left = {}
  local right = {}
  for _, entry in ipairs(entries) do
    if entry.roofNamed or entry.z >= roofCut then
      if entry.x > -0.12 then left[#left + 1] = entry end
      if entry.x < 0.12 then right[#right + 1] = entry end
    end
  end

  local function sortByHeight(a, b) return a.z > b.z end
  table.sort(left, sortByHeight)
  table.sort(right, sortByHeight)
  for i = 1, math.min(ROOF_MAX_CANDIDATES_PER_SIDE, #left) do
    left[i].left = true
    candidates[#candidates + 1] = left[i]
  end
  for i = 1, math.min(ROOF_MAX_CANDIDATES_PER_SIDE, #right) do
    local entry = right[i]
    local duplicate = false
    for _, existing in ipairs(candidates) do
      if existing.id == entry.id then
        existing.right = true
        duplicate = true
        break
      end
    end
    if not duplicate then
      entry.right = true
      candidates[#candidates + 1] = entry
    end
  end
end

local function probeStaticGroundHeight(x, y, z)
  if not obj or not obj.castRayStatic then return nil end
  rayStart = rayStart or vec3(0, 0, 0)
  rayDown = rayDown or vec3(0, 0, -1)
  rayStart.x = x
  rayStart.y = y
  rayStart.z = z + 0.18
  local hitDist = obj:castRayStatic(rayStart, rayDown, 0.42)
  if type(hitDist) == "number" and hitDist < 0.42 then
    return rayStart.z - hitDist
  end
  return nil
end

local function scanCandidateNode(candidate, vehPos)
  local cached = nodeScanCache[candidate.id]
  if cached ~= nil then return cached or nil end

  local result = false
  local relPos = obj:getNodePosition(candidate.id)
  if relPos then
    result = {
      x = vehPos.x + relPos.x,
      y = vehPos.y + relPos.y,
      z = vehPos.z + relPos.z,
    }
    result.groundZ = probeStaticGroundHeight(result.x, result.y, result.z)
  end
  nodeScanCache[candidate.id] = result
  return result or nil
end

M.buildCandidates = buildCandidates

function M.getCandidates()
  return candidates
end

function M.clearScanCache()
  for key in pairs(nodeScanCache) do nodeScanCache[key] = nil end
end

M.scanCandidate = scanCandidateNode

function M.reset()
  candidates = nil
  M.clearScanCache()
end

return M
