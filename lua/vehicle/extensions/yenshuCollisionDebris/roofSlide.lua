-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Upside-down roof-slide detection.
-- Emits continuous ground segments only while the vehicle is inverted,
-- moving, and a probed roof-candidate node is in ground contact.
-- Recent stock node-collision data supplies physical surface material evidence.

local M = {}

local util = require("vehicle/extensions/yenshuCollisionDebris/util")
local roofNodes = require("vehicle/extensions/yenshuCollisionDebris/roofNodes")
local surfaceEvidence = require("vehicle/extensions/yenshuCollisionDebris/surfaceEvidence")

local ROOF_SCAN_INTERVAL = 0.05
local ROOF_MIN_SPEED = 2.0
local ROOF_UPSIDE_DOWN_Z = -0.35
local ROOF_CONTACT_MIN = -0.08
local ROOF_CONTACT_MAX = 0.11
local ROOF_LANE_TIMEOUT = 0.15
local ROOF_MIN_SEGMENT_LENGTH = 0.05
local scanTimer = 0
local enabled = false
local lanes = {
  { lastX = nil, lastY = nil, lastZ = nil, missingSeconds = 0 },
  { lastX = nil, lastY = nil, lastZ = nil, missingSeconds = 0 },
}

local function resetLanes()
  for _, lane in ipairs(lanes) do
    lane.lastX = nil
    lane.lastY = nil
    lane.lastZ = nil
    lane.missingSeconds = 0
  end
end

local function scanLane(side, vehPos, excludedNode, preferredSideOnly, preferX, preferY)
  local contacts = {}
  local bestClearance = math.huge
  for _, candidate in ipairs(roofNodes.getCandidates() or {}) do
    local inLane = side > 0 and candidate.left or candidate.right
    if preferredSideOnly and candidate.x * side <= 0.12 then inLane = false end
    if inLane and candidate.id ~= excludedNode then
      local nodeScan = roofNodes.scanCandidate(candidate, vehPos)
      if nodeScan and nodeScan.groundZ then
        local clearance = nodeScan.z - nodeScan.groundZ
        if clearance >= ROOF_CONTACT_MIN and clearance <= ROOF_CONTACT_MAX then
          local contact = { id = candidate.id, x = nodeScan.x, y = nodeScan.y, z = nodeScan.z, clearance = clearance }
          contacts[#contacts + 1] = contact
          bestClearance = math.min(bestClearance, clearance)
        end
      end
    end
  end
  if #contacts == 0 then return nil end
  if not preferX then
    local lowest = contacts[1]
    for _, contact in ipairs(contacts) do
      if contact.clearance < lowest.clearance then lowest = contact end
    end
    return lowest
  end

  local best = nil
  local bestScore = math.huge
  for _, contact in ipairs(contacts) do
    if contact.clearance <= bestClearance + 0.035 then
      local dx = contact.x - preferX
      local dy = contact.y - preferY
      local score = dx * dx + dy * dy
      if score < bestScore then
        best = contact
        bestScore = score
      end
    end
  end
  return best or contacts[1]
end

local function scanLaneContact(side, vehPos, excludedNode, preferX, preferY)
  return scanLane(side, vehPos, excludedNode, true, preferX, preferY)
    or scanLane(side, vehPos, excludedNode, false, preferX, preferY)
end

local function getUpZ()
  local _, _, z = obj:getDirectionVectorUpXYZ()
  return z or 1
end

local function getVelocity()
  local x, y, z = obj:getVelocityXYZ()
  return x or 0, y or 0, z or 0
end

local function scanRoofSlide()
  local upZ = getUpZ()
  local inverted = upZ <= ROOF_UPSIDE_DOWN_Z
  surfaceEvidence.setCollectionActive(inverted)
  if not inverted then
    resetLanes()
    return
  end

  roofNodes.buildCandidates()
  local candidates = roofNodes.getCandidates()
  if not candidates or #candidates == 0 then return end

  local vx, vy = getVelocity()
  local horizontalSpeed = util.planarSpeedXY(vx, vy)
  if horizontalSpeed < ROOF_MIN_SPEED then
    resetLanes()
    return
  end

  local vehPos = obj:getPosition()
  if not vehPos then return end

  roofNodes.clearScanCache()

  local contacts = {}
  contacts[1] = scanLaneContact(1, vehPos, nil, lanes[1].lastX, lanes[1].lastY)
  contacts[2] = scanLaneContact(-1, vehPos, nil, lanes[2].lastX, lanes[2].lastY)
  if contacts[1] and contacts[2] and contacts[1].id == contacts[2].id then
    if contacts[1].clearance <= contacts[2].clearance then
      contacts[2] = scanLaneContact(-1, vehPos, contacts[1].id, lanes[2].lastX, lanes[2].lastY)
    else
      contacts[1] = scanLaneContact(1, vehPos, contacts[2].id, lanes[1].lastX, lanes[1].lastY)
    end
  end

  local segmentArgs = {}

  for laneIndex, lane in ipairs(lanes) do
    local contact = contacts[laneIndex]
    if contact then
      lane.missingSeconds = 0
      if lane.lastX then
        local dx = contact.x - lane.lastX
        local dy = contact.y - lane.lastY
        local segmentLengthSq = dx * dx + dy * dy
        if segmentLengthSq >= ROOF_MIN_SEGMENT_LENGTH * ROOF_MIN_SEGMENT_LENGTH then
          local speedFactor = util.clampUnitRange(horizontalSpeed / 18.0)
          local pressureFactor = util.clampUnitRange((ROOF_CONTACT_MAX - contact.clearance) / (ROOF_CONTACT_MAX - ROOF_CONTACT_MIN))
          local intensity = util.clampRange(0.35 + speedFactor * 0.4 + pressureFactor * 0.25, 0.3, 1.0)
          local width = 0.42 + pressureFactor * 0.10
          local surfaceMaterialId1, surfaceMaterialId2 = surfaceEvidence.getContactSurfaceMaterial(contact)
          segmentArgs[#segmentArgs + 1] = string.format(
            "%.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %d, %d",
            lane.lastX, lane.lastY, lane.lastZ,
            contact.x, contact.y, contact.z, width, intensity, surfaceMaterialId1 or -1, surfaceMaterialId2 or -1
          )
        end
      end
      lane.lastX = contact.x
      lane.lastY = contact.y
      lane.lastZ = contact.z
    else
      lane.missingSeconds = lane.missingSeconds + ROOF_SCAN_INTERVAL
      if lane.missingSeconds >= ROOF_LANE_TIMEOUT then
        lane.lastX = nil
        lane.lastY = nil
        lane.lastZ = nil
      end
    end
  end

  if #segmentArgs > 0 then
    util.queueCollisionEvent(
      "onVehicleRoofSlide",
      "%d, %d, %s",
      util.vehicleId(), #segmentArgs, table.concat(segmentArgs, ", ")
    )
  end
end

function M.setEnabled(state)
  enabled = state == true
  if not enabled then
    scanTimer = 0
    resetLanes()
    surfaceEvidence.reset()
  end
end

function M.update(dt)
  if not enabled then return end
  surfaceEvidence.updateTime(dt)
  scanTimer = scanTimer - (dt or 0)
  if scanTimer <= 0 then
    scanTimer = ROOF_SCAN_INTERVAL
    scanRoofSlide()
  end
end

function M.resetDetection()
  scanTimer = 0
  resetLanes()
end

function M.resetAll()
  M.resetDetection()
  surfaceEvidence.reset()
  roofNodes.reset()
end

return M
