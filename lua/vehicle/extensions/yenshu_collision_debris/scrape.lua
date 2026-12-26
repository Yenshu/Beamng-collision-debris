-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Post-crash ground scrape detection.
-- Builds non-wheel front/rear node candidates once, then emits bounded scrape
-- decals only while the post-impact scrape window is active.

local M = {}

local util = require("vehicle/extensions/yenshu_collision_debris/util")

local vehicleId = util.vehicleId

local SCRAPE_WINDOW_SECONDS = 6.0
local SCRAPE_SCAN_INTERVAL = 0.12
local SCRAPE_MIN_SPEED = 2.0
local SCRAPE_CONTACT_HEIGHT = 0.075
local SCRAPE_STAMP_COOLDOWN = 0.45
local SCRAPE_MIN_STAMP_DISTANCE = 0.55
local SCRAPE_MAX_STAMPS = 10

local scrapeWindow = 0
local scrapeScanTimer = 0
local scrapeStampCooldown = 0
local scrapeStampCount = 0
local scrapeIntensity = 0.5
local lastScrapePos = nil
local scrapeCandidates = nil

local function buildScrapeCandidates()
  if scrapeCandidates then return end
  scrapeCandidates = {}
  if not obj or not v or not v.data or type(v.data.nodes) ~= "table" then return end
  if not obj.getNodePosition or not obj.getDirectionVector then return end

  local wheelNodes = {}
  util.collectWheelNodeIds(wheelNodes)

  local forward = obj:getDirectionVector()
  local entries = {}
  local minLong, maxLong = math.huge, -math.huge
  for key, node in pairs(v.data.nodes) do
    local nodeId = type(node) == "table" and util.normalizeNodeId(node.cid) or nil
    if not nodeId then nodeId = util.normalizeNodeId(key) end
    if nodeId and not wheelNodes[nodeId] then
      local relPos = obj:getNodePosition(nodeId)
      if relPos then
        local longitudinal = relPos.x * forward.x + relPos.y * forward.y + relPos.z * forward.z
        entries[#entries + 1] = { id = nodeId, longitudinal = longitudinal }
        minLong = math.min(minLong, longitudinal)
        maxLong = math.max(maxLong, longitudinal)
      end
    end
  end

  local length = maxLong - minLong
  if length < 1.0 then return end
  local frontCut = maxLong - length * 0.28
  local rearCut = minLong + length * 0.28
  local frontOuter = {}
  local rearOuter = {}
  for _, entry in ipairs(entries) do
    if entry.longitudinal >= frontCut then
      frontOuter[#frontOuter + 1] = entry
    elseif entry.longitudinal <= rearCut then
      rearOuter[#rearOuter + 1] = entry
    end
  end
  table.sort(frontOuter, function(a, b) return a.longitudinal > b.longitudinal end)
  table.sort(rearOuter, function(a, b) return a.longitudinal < b.longitudinal end)
  for i = 1, math.min(16, #frontOuter) do
    scrapeCandidates[#scrapeCandidates + 1] = frontOuter[i].id
  end
  for i = 1, math.min(16, #rearOuter) do
    scrapeCandidates[#scrapeCandidates + 1] = rearOuter[i].id
  end

end

local function getSurfaceHeightBelow(pos)
  if not obj or not obj.getSurfaceHeightBelow then return nil end
  local ok, groundZ = pcall(obj.getSurfaceHeightBelow, obj, pos)
  if ok and type(groundZ) == "number" and groundZ > -1e9 then
    return groundZ
  end
  return nil
end

local function scanForGroundScrape()
  buildScrapeCandidates()
  if not scrapeCandidates or #scrapeCandidates == 0 then return end
  if scrapeStampCount >= SCRAPE_MAX_STAMPS then
    scrapeWindow = 0
    return
  end

  local vehPos = obj:getPosition()
  local vel = obj:getVelocity()
  if not vehPos or not vel then return end
  local horizontalSpeed = math.sqrt(vel.x * vel.x + vel.y * vel.y)
  if horizontalSpeed < SCRAPE_MIN_SPEED then return end

  local best = nil
  for _, nodeId in ipairs(scrapeCandidates) do
    local relPos = obj:getNodePosition(nodeId)
    if relPos then
      local wx = vehPos.x + relPos.x
      local wy = vehPos.y + relPos.y
      local wz = vehPos.z + relPos.z
      local groundZ = getSurfaceHeightBelow(vec3(wx, wy, wz + 0.1))
      if groundZ then
        local clearance = wz - groundZ
        if clearance >= -0.12 and clearance <= SCRAPE_CONTACT_HEIGHT then
          if not best or clearance < best.clearance then
            best = { x = wx, y = wy, z = wz, nodeId = nodeId, clearance = clearance }
          end
        end
      end
    end
  end
  if not best or scrapeStampCooldown > 0 then return end

  if lastScrapePos then
    local dx = best.x - lastScrapePos.x
    local dy = best.y - lastScrapePos.y
    if dx * dx + dy * dy < SCRAPE_MIN_STAMP_DISTANCE * SCRAPE_MIN_STAMP_DISTANCE then
      return
    end
  end

  local speedFactor = math.max(0, math.min(1, horizontalSpeed / 12.0))
  local intensity = math.max(0.25, math.min(1.0, scrapeIntensity * (0.55 + speedFactor * 0.45)))
  util.queueCollisionEvent(
    "onVehicleScrape",
    "%d, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f",
    vehicleId(), best.x, best.y, best.z, vel.x, vel.y, vel.z, intensity
  )

  scrapeStampCount = scrapeStampCount + 1
  scrapeStampCooldown = SCRAPE_STAMP_COOLDOWN
  lastScrapePos = { x = best.x, y = best.y }
end

local function updateScrapeDetection(dt)
  if scrapeWindow <= 0 then return end
  scrapeWindow = math.max(0, scrapeWindow - dt)
  scrapeStampCooldown = math.max(0, scrapeStampCooldown - dt)
  scrapeScanTimer = scrapeScanTimer - dt
  if scrapeScanTimer <= 0 then
    scrapeScanTimer = SCRAPE_SCAN_INTERVAL
    scanForGroundScrape()
  end
end



function M.onImpact(intensity)
  if scrapeWindow <= 0 then
    scrapeScanTimer = 0.35
    scrapeStampCooldown = 0.35
    scrapeStampCount = 0
    scrapeIntensity = intensity
    lastScrapePos = nil
  else
    scrapeIntensity = math.max(scrapeIntensity, intensity)
  end
  scrapeWindow = SCRAPE_WINDOW_SECONDS
end

M.update = updateScrapeDetection

function M.resetDetection()
  scrapeWindow = 0
  scrapeScanTimer = 0
  scrapeStampCooldown = 0
  scrapeStampCount = 0
  lastScrapePos = nil
end

function M.resetAll()
  M.resetDetection()
  scrapeCandidates = nil
end

return M
