-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Recent physical node-collision material evidence used by roof-surface classification.

local M = {}

local util = require("vehicle/extensions/yenshuCollisionDebris/util")
local nodeCollisionEvents = require("vehicle/extensions/yenshuCollisionDebris/nodeCollisionEvents")

local surfaceEvidence = {}
local graphicsTime = 0
local collectionActive = false

local function storeSurfaceEvidence(nodeId, pos, materialId1, materialId2)
  if type(nodeId) ~= "number" or not util.validWorldPos(pos) then return false end
  if type(materialId1) ~= "number" or type(materialId2) ~= "number" or materialId1 < 2 or materialId2 < 2 then return false end

  local evidence = surfaceEvidence[nodeId]
  if not evidence then
    evidence = { materialId1 = -1, materialId2 = -1, time = -1, x = 0, y = 0, z = 0 }
    surfaceEvidence[nodeId] = evidence
  end
  evidence.materialId1 = materialId1
  evidence.materialId2 = materialId2
  evidence.time = util.simulationTime(graphicsTime)
  evidence.x = pos.x or 0
  evidence.y = pos.y or 0
  evidence.z = pos.z or 0
  return true
end

local function recordSurfaceEvidence(nodeId, pos, _normal, _nodeVel, _perpendicularVel, _slipVec, _slipVel, _slipForce, _normalForce, _depth, materialId1, materialId2)
  if not collectionActive then return end
  storeSurfaceEvidence(nodeId, pos, materialId1, materialId2)
end

nodeCollisionEvents.registerListener(recordSurfaceEvidence)

function M.getContactSurfaceMaterial(contact)
  local now = util.simulationTime(graphicsTime)
  local exact = surfaceEvidence[contact.id]
  if exact and now - exact.time <= 0.15 then
    local dx = exact.x - contact.x
    local dy = exact.y - contact.y
    local dz = exact.z - contact.z
    if dx * dx + dy * dy + dz * dz <= 0.36 then return exact.materialId1, exact.materialId2 end
  end

  local bestMaterial1 = nil
  local bestMaterial2 = nil
  local bestDistanceSq = 0.16
  for _, evidence in pairs(surfaceEvidence) do
    if now - evidence.time <= 0.15 then
      local dx = evidence.x - contact.x
      local dy = evidence.y - contact.y
      local dz = evidence.z - contact.z
      local distanceSq = dx * dx + dy * dy + dz * dz
      if distanceSq < bestDistanceSq then
        bestMaterial1 = evidence.materialId1
        bestMaterial2 = evidence.materialId2
        bestDistanceSq = distanceSq
      end
    end
  end
  return bestMaterial1, bestMaterial2
end

function M.setCollectionActive(state)
  collectionActive = state and true or false
end

function M.updateTime(dt)
  graphicsTime = graphicsTime + (dt or 0)
end

function M.reset()
  collectionActive = false
  for key in pairs(surfaceEvidence) do surfaceEvidence[key] = nil end
end

return M
