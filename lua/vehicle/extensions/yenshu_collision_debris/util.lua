-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Shared Vehicle Lua helpers for yenshu_collision_debris modules.

local M = {}

local function clamp01(value)
  return math.max(0, math.min(1, value or 0))
end

local function addEvidence(evidence, text)
  if #evidence < 8 then
    evidence[#evidence + 1] = text
  end
end

local function isAlphaNumeric(char)
  return char ~= "" and string.match(char, "%w") ~= nil
end

local function containsToken(text, token)
  local searchFrom = 1
  while searchFrom <= #text do
    local startPos, endPos = string.find(text, token, searchFrom, true)
    if not startPos then return false end
    local before = startPos > 1 and string.sub(text, startPos - 1, startPos - 1) or ""
    local after = endPos < #text and string.sub(text, endPos + 1, endPos + 1) or ""
    if not isAlphaNumeric(before) and not isAlphaNumeric(after) then
      return true
    end
    searchFrom = endPos + 1
  end
  return false
end

local function collectNamedGroups(target, value)
  if type(value) == "string" then
    if value ~= "" then target[value] = true end
  elseif type(value) == "table" then
    for key, entry in pairs(value) do
      if type(entry) == "string" and entry ~= "" then
        target[entry] = true
      elseif entry == true and type(key) == "string" and key ~= "" then
        target[key] = true
      end
    end
  end
end

local function collectBeamDeformGroups(target, beam)
  if type(beam) ~= "table" then return end
  collectNamedGroups(target, beam.deformGroup)
  if type(beam.deformSwitches) == "table" then
    for _, switch in pairs(beam.deformSwitches) do
      if type(switch) == "table" then
        collectNamedGroups(target, switch.deformGroup)
      end
    end
  end
end

local function normalizeNodeId(value)
  local nodeId = tonumber(value)
  if nodeId and nodeId >= 0 and nodeId % 1 == 0 then
    return nodeId
  end
  return nil
end

local function nodeIdFromListEntry(key, value)
  if type(value) == "number" then
    return normalizeNodeId(value)
  end
  if type(value) == "table" then
    return normalizeNodeId(value.cid)
  end
  if type(value) == "boolean" then
    return normalizeNodeId(key)
  end
  return nil
end

local function addNodeIdToSet(target, nodeId)
  nodeId = normalizeNodeId(nodeId)
  if nodeId then
    target[nodeId] = true
  end
end

local function addNodeIdsToSet(target, source)
  if type(source) ~= "table" then return end
  for key, value in pairs(source) do
    addNodeIdToSet(target, nodeIdFromListEntry(key, value))
  end
end

local function collectWheelNodeIds(target)
  local function collectWheel(wheel)
    if type(wheel) ~= "table" then return end
    addNodeIdsToSet(target, wheel.nodes)
    addNodeIdsToSet(target, wheel.treadNodes)
    addNodeIdsToSet(target, wheel.hubNodes)
    addNodeIdsToSet(target, wheel.wheelNodes)
  end

  local function collectCollection(collection)
    if type(collection) ~= "table" then return end
    for _, wheel in pairs(collection) do
      collectWheel(wheel)
    end
  end

  if wheels then
    collectCollection(wheels.wheelRotators)
    collectCollection(wheels.wheels)
  end
  if v and v.data then
    collectCollection(v.data.wheels)
  end
end

local function scanPhysicalPartDamage(evidence, excludedWords, matchesPart)
  if not beamstate or type(beamstate.getPartDamageData) ~= "function" then return 0 end
  local ok, parts = pcall(beamstate.getPartDamageData)
  if not ok or type(parts) ~= "table" then return 0 end

  local severity = 0
  for partPath, partData in pairs(parts) do
    local damage = type(partData) == "table" and tonumber(partData.damage) or tonumber(partData)
    if damage and damage > 0 then
      local partName = type(partData) == "table" and tostring(partData.name or "") or ""
      local text = string.lower(tostring(partPath) .. " " .. partName):gsub("[_%-]+", " ")
      local excluded = false
      for _, word in ipairs(excludedWords) do
        if string.find(text, word, 1, true) then
          excluded = true
          break
        end
      end

      if not excluded and matchesPart(text) then
        local partSeverity = clamp01(damage)
        severity = math.max(severity, partSeverity)
        if partSeverity >= 0.03 then
          local label = partName ~= "" and partName or tostring(partPath)
          if #label > 34 then label = label:sub(1, 34) end
          addEvidence(evidence, "part." .. label .. "=" .. string.format("%.2f", partSeverity))
        end
      end
    end
  end
  return severity
end

local function vehicleId()
  if obj and obj.getID then return obj:getID() end
  if obj and obj.getId then return obj:getId() end
  return -1
end

local function queueCollisionEvent(eventName, argFormat, ...)
  if not obj or not obj.queueGameEngineLua then return false end
  local args = string.format(argFormat, ...)
  local cmd = "if yenshu_collision_debris and yenshu_collision_debris." .. eventName ..
    " then yenshu_collision_debris." .. eventName .. "(" .. args .. ") end"
  obj:queueGameEngineLua(cmd)
  return true
end

local function getNodeWorldPosition(nodeId)
  if not nodeId or not obj then return nil end
  local vehPos = obj:getPosition()
  local relPos
  if obj.getNodePosition then
    relPos = obj:getNodePosition(nodeId)
  elseif obj.getNodePositionRelative then
    relPos = obj:getNodePositionRelative(nodeId)
  end
  if not vehPos or not relPos then return nil end
  return vehPos + relPos
end

local function getNodeVelocity(nodeId)
  if obj and obj.getNodeVelocityVector and nodeId then
    local vel = obj:getNodeVelocityVector(nodeId)
    if vel then return vel end
  end
  if obj and obj.getVelocity then
    return obj:getVelocity()
  end
  return vec3(0, 0, 0)
end

local function getAbsoluteNodePosition(nodeId)
  if nodeId and obj and obj.getAbsNodePosition then
    local ok, pos = pcall(obj.getAbsNodePosition, obj, nodeId)
    if ok and pos then return pos end
  end
  return getNodeWorldPosition(nodeId)
end

local cachedCombustionEngines = nil

local function collectCombustionEngines()
  if cachedCombustionEngines then return cachedCombustionEngines end

  local result = {}
  if not powertrain then return result end

  if powertrain.getDevicesByType then
    local ok, devices = pcall(powertrain.getDevicesByType, "combustionEngine")
    if ok and type(devices) == "table" then
      for _, engine in pairs(devices) do
        if type(engine) == "table" then
          result[#result + 1] = engine
        end
      end
    end
  end

  if #result == 0 and powertrain.getDevice then
    local ok, engine = pcall(powertrain.getDevice, "mainEngine")
    if ok and type(engine) == "table" then
      result[#result + 1] = engine
    end
  end

  if #result > 0 then
    cachedCombustionEngines = result
  end
  return result
end

M.collectCombustionEngines = collectCombustionEngines
M.clamp01 = clamp01
M.addEvidence = addEvidence
M.containsToken = containsToken
M.collectBeamDeformGroups = collectBeamDeformGroups
M.normalizeNodeId = normalizeNodeId
M.nodeIdFromListEntry = nodeIdFromListEntry
M.addNodeIdToSet = addNodeIdToSet
M.collectWheelNodeIds = collectWheelNodeIds
M.scanPhysicalPartDamage = scanPhysicalPartDamage
M.vehicleId = vehicleId
M.queueCollisionEvent = queueCollisionEvent
M.getNodeWorldPosition = getNodeWorldPosition
M.getNodeVelocity = getNodeVelocity
M.getAbsoluteNodePosition = getAbsoluteNodePosition

return M
