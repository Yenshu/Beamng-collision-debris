-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Wheel/axle/shaft damage evidence collection for brake-fluid leaks.

local M = {}

local util = require("vehicle/extensions/yenshu_collision_debris/util")
local wheelIdentity = require("vehicle/extensions/yenshu_collision_debris/wheelIdentity")

local clampUnitRange = util.clampUnitRange
local getAbsoluteNodePosition = util.getAbsoluteNodePosition
local getWheelCorner = wheelIdentity.getWheelCorner
local wheelCornerToken = wheelIdentity.wheelCornerToken

local function getWheelCenterPosition(wheel)
  local p1 = getAbsoluteNodePosition(wheel.node1)
  local p2 = getAbsoluteNodePosition(wheel.node2)
  if p1 and p2 then
    return vec3((p1.x + p2.x) * 0.5, (p1.y + p2.y) * 0.5, (p1.z + p2.z) * 0.5)
  end
  return p1 or p2
end

local function getPhysicalWheelPartDamage(corner, evidence)
  if not corner or not beamstate or not beamstate.getPartDamageData then return 0 end
  local ok, partDamageData = pcall(beamstate.getPartDamageData)
  if not ok or type(partDamageData) ~= "table" then return 0 end

  local damage = 0
  for partPath, entry in pairs(partDamageData) do
    if type(entry) == "table" and type(entry.damage) == "number" then
      local partName = string.lower(tostring(entry.name or partPath))
      local partPathLower = string.lower(tostring(partPath))
      local partText = partName .. " " .. partPathLower
      if wheelIdentity.isWheelishPartName(partText) and wheelCornerToken(partText) == corner and entry.damage >= 0.25 then
        damage = math.max(damage, clampUnitRange(entry.damage))
        util.addEvidence(evidence, "part." .. tostring(entry.name or partPath) .. "=" .. string.format("%.2f", entry.damage))
      end
    end
  end
  return damage
end

local function addShaftDamageResult(target, key, damage, evidenceText)
  if not key or key == "" then return end
  local existing = target[key]
  if not existing then
    target[key] = { damage = clampUnitRange(damage), evidence = evidenceText }
  else
    existing.damage = math.max(existing.damage, clampUnitRange(damage))
    if evidenceText and evidenceText ~= "" and not string.find(existing.evidence, evidenceText, 1, true) then
      existing.evidence = existing.evidence .. "+" .. evidenceText
    end
  end
end

local function getWheelShaftDamage()
  local byName = {}
  local byCorner = {}
  if not powertrain then return byName, byCorner end

  local devices = {}
  if powertrain.getDevicesByCategory then
    local ok, categoryDevices = pcall(powertrain.getDevicesByCategory, "shaft")
    if ok and type(categoryDevices) == "table" then
      devices = categoryDevices
    end
  end
  if #devices == 0 and powertrain.getDevicesByType then
    local ok, typeDevices = pcall(powertrain.getDevicesByType, "shaft")
    if ok and type(typeDevices) == "table" then
      devices = typeDevices
    end
  end

  for _, device in pairs(devices) do
    if type(device) == "table" then
      local damage = 0
      local evidence = {}

      if device.isBroken then
        damage = 1.0
        evidence[#evidence + 1] = "shaftBroken"
      end
      if device.getPartCondition then
        local ok, integrity = pcall(function() return device:getPartCondition() end)
        if ok and type(integrity) == "number" then
          local integrityDamage = clampUnitRange(1.0 - integrity)
          if integrityDamage > damage then damage = integrityDamage end
          if integrityDamage >= 0.03 then
            evidence[#evidence + 1] = "shaftIntegrity=" .. string.format("%.2f", integrity)
          end
        end
      end
      if type(device.damageFrictionCoef) == "number" and device.damageFrictionCoef > 1.0 then
        local frictionDamage = clampUnitRange((device.damageFrictionCoef - 1.0) / 49.0)
        damage = math.max(damage, frictionDamage)
        evidence[#evidence + 1] = "shaftFriction=" .. string.format("%.2f", device.damageFrictionCoef)
      end

      if damage >= 0.03 then
        local evidenceText = table.concat(evidence, "+")
        local connectedWheel = tostring(device.connectedWheel or "")
        if connectedWheel ~= "" then
          addShaftDamageResult(byName, string.lower(connectedWheel), damage, evidenceText)
        end
        local corner = wheelCornerToken(device.connectedWheel) or wheelCornerToken(device.name)
        if corner then
          addShaftDamageResult(byCorner, corner, damage, evidenceText)
        end
      end
    end
  end

  return byName, byCorner
end

local function getDamageTrackerWheelAxleDamage(damageSnapshot)
  local byCorner = {}
  local powertrainEntries = type(damageSnapshot) == "table" and damageSnapshot.powertrain or nil
  if type(powertrainEntries) ~= "table" then return byCorner end

  for key, value in pairs(powertrainEntries) do
    if value ~= false and value ~= nil then
      local keyName = string.lower(tostring(key))
      local isWheelConnection = string.find(keyName, "wheel", 1, true) ~= nil or string.find(keyName, "axle", 1, true) ~= nil
      if isWheelConnection then
        local corner = wheelCornerToken(keyName)
        if corner then
          local damage = type(value) == "number" and clampUnitRange(value) or 1.0
          addShaftDamageResult(byCorner, corner, damage, "tracker.powertrain." .. tostring(key))
        end
      end
    end
  end
  return byCorner
end

local function getDamagedBrakeWheels(probe, damageSnapshot)
  local damaged = {}
  local source = wheelIdentity.getWheelSource()
  if type(source) ~= "table" then return damaged end
  local shaftDamageByName, shaftDamageByCorner = getWheelShaftDamage()
  local trackerAxleDamageByCorner = getDamageTrackerWheelAxleDamage(damageSnapshot)

  for index, wheel in pairs(source) do
    if type(wheel) == "table" and wheel.rotatorType ~= "rotator" then
      local damage = 0
      local evidence = {}
      if wheel.isBroken then
        damage = 1.0
        evidence[#evidence + 1] = "brokenAxle"
      end
      if wheel.isTireDeflated then
        damage = math.max(damage, 0.55)
        evidence[#evidence + 1] = "deflated"
      elseif wheel.isPunctured then
        damage = math.max(damage, 0.35)
        evidence[#evidence + 1] = "punctured"
      end

      local impactWheelDamage = 0
      if probe and type(probe.wheelImpactDamage) == "table" then
        local wheelKeys = {}
        for _, wheelKey in pairs({ wheel.wheelID, wheel.cid, index }) do
          if wheelKey ~= nil then wheelKeys[#wheelKeys + 1] = wheelKey end
        end
        for _, wheelKey in ipairs(wheelKeys) do
          impactWheelDamage = math.max(impactWheelDamage, probe.wheelImpactDamage[tostring(wheelKey)] or 0)
        end
      end
      if impactWheelDamage > 0 then
        damage = math.max(damage, impactWheelDamage)
        evidence[#evidence + 1] = "impactWheel=" .. string.format("%.2f", impactWheelDamage)
      end

      local corner = getWheelCorner(wheel, index)
      local partDamage = getPhysicalWheelPartDamage(corner, evidence)
      damage = math.max(damage, partDamage)

      local shaftInfo = shaftDamageByName[string.lower(tostring(wheel.name or ""))]
      if not shaftInfo and corner then
        shaftInfo = shaftDamageByCorner[corner]
      end
      if shaftInfo then
        damage = math.max(damage, shaftInfo.damage)
        evidence[#evidence + 1] = shaftInfo.evidence
      end

      local trackerAxleInfo = corner and trackerAxleDamageByCorner[corner] or nil
      if trackerAxleInfo then
        damage = math.max(damage, trackerAxleInfo.damage)
        evidence[#evidence + 1] = trackerAxleInfo.evidence
      end

      local pos = getWheelCenterPosition(wheel)
      if damage >= 0.05 and pos then
        damaged[#damaged + 1] = {
          key = tostring(wheel.name or wheel.cid or wheel.wheelID or index),
          name = tostring(wheel.name or index),
          pos = pos,
          damage = clampUnitRange(damage),
          evidence = table.concat(evidence, ",")
        }
      end
    end
  end

  table.sort(damaged, function(a, b) return a.damage > b.damage end)
  return damaged
end


M.getDamagedWheels = getDamagedBrakeWheels

return M
