-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Localized glass and light breakage detection for yenshu_collision_debris.
-- Groups deform-group beam endpoints by window/light, emits particles at the
-- exact glass position, and forwards one debris event per broken group.

local M = {}

local util = require("vehicle/extensions/yenshu_collision_debris/util")

local PARTICLE_SHARDS = 39
local GLASS_WINDOW_WIDTH = 0.35
local GLASS_LIGHT_WIDTH = 0.12
local GLASS_WINDOW_COUNT = 8
local GLASS_LIGHT_COUNT = 4

local glassGroupRegistry = nil
local triggeredGlassGroups = {}

local REAR_WINDOW_WORDS = { "backlight", "rearscreen", "rearwindow" }
local LIGHT_GLASS_WORDS = {
  "headlight", "taillight", "foglight", "spotlight", "lightbar", "lightglass",
  "turnsignal", "fendersignal", "signal", "indicator", "brakelight",
  "runninglight", "reverselight", "light"
}
local WINDOW_GLASS_WORDS = {
  "windshield", "windscreen", "window", "doorglass", "glass",
  "sunroof", "moonroof", "tailgateglass"
}

local function classifyGlassGroup(groupName)
  local text = string.lower(tostring(groupName or "")):gsub("[%s_%-]+", "")
  if text == "" then return nil end
  -- BeamNG uses "backlight" for the rear windshield, so it must be classified
  -- before generic light names.
  for _, word in ipairs(REAR_WINDOW_WORDS) do
    if string.find(text, word, 1, true) then return "window" end
  end
  for _, word in ipairs(LIGHT_GLASS_WORDS) do
    if string.find(text, word, 1, true) then return "light" end
  end
  for _, word in ipairs(WINDOW_GLASS_WORDS) do
    if string.find(text, word, 1, true) then return "window" end
  end
  return nil
end

local function getBeamGlassGroups(beam)
  local groups = {}
  util.collectBeamDeformGroups(groups, beam)
  return groups
end

local function buildGlassGroupRegistry()
  if glassGroupRegistry then return glassGroupRegistry end
  glassGroupRegistry = {}
  if not v or not v.data or type(v.data.beams) ~= "table" then return glassGroupRegistry end

  for beamId, beam in pairs(v.data.beams) do
    if type(beam) == "table" and beam.id1 and beam.id2 then
      for groupName in pairs(getBeamGlassGroups(beam)) do
        local kind = classifyGlassGroup(groupName)
        if kind then
          local entry = glassGroupRegistry[groupName]
          if not entry then
            entry = { kind = kind, nodes = {}, beams = {} }
            glassGroupRegistry[groupName] = entry
          end
          entry.nodes[beam.id1] = true
          entry.nodes[beam.id2] = true
          entry.beams[beamId] = true
        end
      end
    end
  end
  return glassGroupRegistry
end

local function getGlassEmitterPosition(entry)
  local nodeIds = {}
  local sum = vec3(0, 0, 0)
  local count = 0
  for nodeId in pairs(entry.nodes or {}) do
    local pos = util.getAbsoluteNodePosition(nodeId)
    if pos then
      nodeIds[#nodeIds + 1] = { id = nodeId, pos = pos }
      sum = sum + pos
      count = count + 1
    end
  end
  if count == 0 then return nil end

  local center = sum * (1 / count)
  table.sort(nodeIds, function(a, b)
    local da = a.pos - center
    local db = b.pos - center
    local da2 = da.x * da.x + da.y * da.y + da.z * da.z
    local db2 = db.x * db.x + db.y * db.y + db.z * db.z
    return da2 < db2
  end)
  local first = nodeIds[1]
  local second = nodeIds[2] or nodeIds[1]
  return center, first.id, second.id, count
end

local function queueGlassDebris(groupName, kind, center, velocity, severity)
  if not center then return end
  local vel = velocity or vec3(0, 0, 0)
  util.queueCollisionEvent(
    "onVehicleGlassBreak",
    "%d, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, \"%s\"",
    util.vehicleId(),
    center.x, center.y, center.z,
    vel.x, vel.y, vel.z,
    severity,
    tostring(kind)
  )
end

local function triggerGlassGroup(groupName, entry, triggerBeam)
  if triggeredGlassGroups[groupName] then return end
  local center, node1, node2, nodeCount = getGlassEmitterPosition(entry)
  if not center or not node1 or not node2 then return end

  triggeredGlassGroups[groupName] = true
  local nodeVelocity = util.getNodeVelocity(triggerBeam and triggerBeam.id1 or node1) or vec3(0, 0, 0)
  local speed = nodeVelocity:length()
  local isLight = entry.kind == "light"
  local width = isLight and GLASS_LIGHT_WIDTH or GLASS_WINDOW_WIDTH
  local count = isLight and GLASS_LIGHT_COUNT or GLASS_WINDOW_COUNT
  local velocity = math.max(2.5, math.min(8.0, 2.5 + speed * 0.28))
  local direction = speed > 0.5 and nodeVelocity * (1 / speed) or vec3(0, 0, 1)
  if obj.addParticle then
    -- Preferred path: emit at the exact center of this window/light rather than
    -- along whichever two neighboring nodes happen to be available.
    pcall(obj.addParticle, obj, center, direction, nodeVelocity + direction * velocity, PARTICLE_SHARDS, width, count)
  elseif obj.addParticleByNodes then
    pcall(obj.addParticleByNodes, obj, node1, node2, velocity, PARTICLE_SHARDS, width, count)
  end

  local severity = isLight and 0.35 or 0.7
  queueGlassDebris(groupName, entry.kind, center, nodeVelocity, severity)
end

function M.processBeamDamage(beamId, enabled)
  if not enabled or not v or not v.data or type(v.data.beams) ~= "table" then return end
  local beam = v.data.beams[beamId]
  if type(beam) ~= "table" then return end
  local registry = buildGlassGroupRegistry()
  for groupName in pairs(getBeamGlassGroups(beam)) do
    local entry = registry[groupName]
    if entry then
      triggerGlassGroup(groupName, entry, beam)
    end
  end
end


function M.reset()
  glassGroupRegistry = nil
  triggeredGlassGroups = {}
end

return M
