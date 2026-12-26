-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Pure radiator damage/evidence collection. No leak timing or pooled-decal
-- state lives here; coolant.lua owns the state machine.

local M = {}

local util = require("vehicle/extensions/yenshu_collision_debris/util")

local clampUnitRange = util.clampUnitRange
local addEvidence = util.addEvidence
local containsToken = util.containsToken
local collectCombustionEngines = util.collectCombustionEngines

local RADIATOR_LEAK_THRESHOLD = 0.015

local RADIATOR_PART_EXCLUSIONS = { "support", "bracket", "mount", "frame", "brace", "shroud", "fan" }
local evidenceScratch = {}

local function getPhysicalRadiatorPartDamage(evidence)
  return util.scanPhysicalPartDamage(evidence, RADIATOR_PART_EXCLUSIONS, function(text)
    return containsToken(text, "radiator")
  end)
end

local function scanRadiatorDamageTrackerEvidence(evidence, damageSnapshot)
  local severity = 0
  if type(damageSnapshot) ~= "table" then return severity end
  for groupName, entries in pairs(damageSnapshot) do
    if type(entries) == "table" then
      for key, value in pairs(entries) do
        local lowerKey = string.lower(tostring(key))
        if string.find(lowerKey, "radiator", 1, true) then
          local valid = value ~= nil and value ~= false
          local numeric = type(value) == "number" and value or nil
          if numeric ~= nil and numeric <= 0 then valid = false end
          if valid then
            local entrySeverity = numeric and clampUnitRange(math.max(0.35, numeric)) or 0.5
            severity = math.max(severity, entrySeverity)
            addEvidence(evidence, "tracker." .. tostring(groupName) .. "." .. tostring(key) .. "=" .. tostring(value))
          end
        end
      end
    end
  end
  return severity
end

local function getRadiatorStatus(damageSnapshot)
  local severity = 0
  local rawDamage = 0
  local coolantMass = nil
  local authoritative = false
  local leakRate = 0
  local evidence = evidenceScratch
  for i = #evidence, 1, -1 do evidence[i] = nil end

  for index, engine in ipairs(collectCombustionEngines()) do
    if engine.getPartCondition then
      local ok, integrity, state = pcall(engine.getPartCondition, engine, "radiator")
      if ok then
        if type(state) == "table" then
          authoritative = true
          local stateDamage = tonumber(state.radiatorDamage) or 0
          rawDamage = math.max(rawDamage, stateDamage)
          if stateDamage > 0 then
            severity = math.max(severity, clampUnitRange(stateDamage * 6.0))
            addEvidence(evidence, "radiator" .. tostring(index) .. ".damage=" .. string.format("%.4f", stateDamage))
          end
          local mass = tonumber(state.coolantMass)
          if mass then
            coolantMass = coolantMass and math.min(coolantMass, mass) or mass
          end
        end
        if type(integrity) == "number" then
          local integritySeverity = clampUnitRange(1.0 - integrity)
          severity = math.max(severity, integritySeverity)
          if integritySeverity >= 0.03 then
            addEvidence(evidence, "radiator" .. tostring(index) .. ".integrity=" .. string.format("%.2f", integrity))
          end
        end
      end
    end

    local thermals = engine.thermals
    local thermalData = type(thermals) == "table" and type(thermals.debugData) == "table" and thermals.debugData.engineThermalData or nil
    if type(thermalData) == "table" then
      local rate = tonumber(thermalData.coolantLeakRateRadiator) or 0
      leakRate = math.max(leakRate, rate)
      if rate > 0.001 then
        severity = math.max(severity, clampUnitRange(rate / 0.6))
        addEvidence(evidence, "radiator" .. tostring(index) .. ".leakRate=" .. string.format("%.3f", rate))
      end
    end
  end

  local radiatorLeakSignaled = false
  if damageTracker and damageTracker.getDamage then
    local ok, leaked = pcall(damageTracker.getDamage, "engine", "radiatorLeak")
    if ok and leaked then
      radiatorLeakSignaled = true
      severity = math.max(severity, 0.35)
      addEvidence(evidence, "tracker.engine.radiatorLeak=" .. tostring(leaked))
    end
  end

  -- Physical-part and tracker names are fallback evidence only. When BeamNG's
  -- authoritative radiator state exists, nearby radiator-support deformation must
  -- not be mistaken for an actual coolant leak.
  if not authoritative then
    severity = math.max(severity, getPhysicalRadiatorPartDamage(evidence))
    severity = math.max(severity, scanRadiatorDamageTrackerEvidence(evidence, damageSnapshot))
  end

  local broken = leakRate > 0.001 or radiatorLeakSignaled or (authoritative and rawDamage >= RADIATOR_LEAK_THRESHOLD) or (not authoritative and severity >= 0.05)
  local evidenceText = #evidence == 0 and "none" or table.concat(evidence, ",")
  return clampUnitRange(severity), broken, coolantMass, evidenceText, rawDamage, authoritative
end


M.get = getRadiatorStatus

return M
