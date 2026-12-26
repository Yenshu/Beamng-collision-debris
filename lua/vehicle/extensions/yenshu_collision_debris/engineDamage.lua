-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Engine damage evidence collection for oil-leak eligibility.
-- Combines damageTracker, physical part damage, powertrain state, and thermal
-- evidence without owning any post-crash probe state.

local M = {}

local util = require("vehicle/extensions/yenshu_collision_debris/util")

local clampUnitRange = util.clampUnitRange
local addEvidence = util.addEvidence
local containsToken = util.containsToken
local collectCombustionEngines = util.collectCombustionEngines

local ENGINE_PART_EXCLUSIONS = { "exhaust", "muffler", "catalytic", "intake", "mount", "cover", "bay", "support", "brace" }

local function getPhysicalEnginePartDamage(evidence)
  return util.scanPhysicalPartDamage(evidence, ENGINE_PART_EXCLUSIONS, function(_, partName)
    if partName == "" or partName == "unknown" then return false end
    return containsToken(partName, "engine") or containsToken(partName, "oilpan") or containsToken(partName, "oil pan")
  end)
end

local ENGINE_DAMAGE_WEIGHTS = {
  oilpanLeak = 0.55,
  oilPanLeak = 0.55,
  oilRadiatorLeak = 0.4,
  oilLevelCritical = 0.65,
  starvedOfOil = 0.5,
  impactDamage = 0.35,
  engineDisabled = 0.35,
  engineLockedUp = 1.0,
  engineReducedTorque = 0.3,
  engineHydrolocked = 0.9,
  mildOverrevDamage = 0.15,
  mildOverTorqueDamage = 0.15,
  catastrophicOverrevDamage = 0.8,
  catastrophicOverTorqueDamage = 0.8,
  headGasketDamaged = 0.3,
  headGasketBlown = 0.3,
  pistonRingsDamaged = 0.35,
  rodBearingsDamaged = 0.45,
  connectingRodBearingsDamaged = 0.45,
}

local function damageValueSeverity(value, weight)
  if type(value) == "number" then
    if value <= 0 then return 0 end
    return clampUnitRange(value)
  end
  if value then return weight end
  return 0
end

local function scanDamageTrackerEvidence(severity, evidence, damageSnapshot)
  local engineEntries = type(damageSnapshot) == "table" and damageSnapshot.engine or nil
  if type(engineEntries) == "table" then
    for key, value in pairs(engineEntries) do
      if value ~= false and value ~= nil then
        local weight = ENGINE_DAMAGE_WEIGHTS[key]
        local lowerKey = string.lower(tostring(key))
        if not weight and string.find(lowerKey, "oil", 1, true) and string.find(lowerKey, "leak", 1, true) then
          weight = 0.55
        end
        if weight then
          local entrySeverity = damageValueSeverity(value, weight)
          if entrySeverity > 0 then
            severity = math.max(severity, entrySeverity)
            addEvidence(evidence, "tracker." .. tostring(key) .. "=" .. tostring(value))
          end
        end
      end
    end
  end

  local powertrainEntries = type(damageSnapshot) == "table" and damageSnapshot.powertrain or nil
  if type(powertrainEntries) == "table" then
    local mainEngineDamage = powertrainEntries.mainEngine
    if type(mainEngineDamage) == "number" then
      if mainEngineDamage > 0 then
        severity = math.max(severity, clampUnitRange(mainEngineDamage))
        addEvidence(evidence, "tracker.powertrain.mainEngine=" .. string.format("%.2f", mainEngineDamage))
      end
    elseif mainEngineDamage then
      severity = math.max(severity, 0.65)
      addEvidence(evidence, "tracker.powertrain.mainEngine")
    end
  end
  return severity
end

local function getEngineDamageSeverity(damageSnapshot)
  local severity = 0
  local evidence = {}
  severity = scanDamageTrackerEvidence(severity, evidence, damageSnapshot)
  severity = math.max(severity, getPhysicalEnginePartDamage(evidence))

  for index, engine in ipairs(collectCombustionEngines()) do
    if engine.getPartCondition then
      local ok, integrity = pcall(function() return engine:getPartCondition() end)
      if ok and type(integrity) == "number" then
        local partSeverity = clampUnitRange(1.0 - integrity)
        severity = math.max(severity, partSeverity)
        if partSeverity > 0.03 then
          addEvidence(evidence, "engine" .. tostring(index) .. ".integrity=" .. string.format("%.2f", integrity))
        end
      end
    end

    if engine.isBroken then
      severity = 1.0
      addEvidence(evidence, "engine" .. tostring(index) .. ".isBroken")
    elseif engine.isDisabled then
      severity = math.max(severity, 0.35)
      addEvidence(evidence, "engine" .. tostring(index) .. ".isDisabled")
    end

    local thermals = engine.thermals
    if type(thermals) == "table" then
      if thermals.engineBlockMelted or thermals.cylinderWallsMelted then
        severity = 1.0
        addEvidence(evidence, "engine" .. tostring(index) .. ".melted")
      elseif thermals.connectingRodBearingsDamaged then
        severity = math.max(severity, 0.45)
        addEvidence(evidence, "engine" .. tostring(index) .. ".rodBearings")
      elseif thermals.pistonRingsDamaged or thermals.headGasketBlown then
        severity = math.max(severity, 0.3)
        addEvidence(evidence, "engine" .. tostring(index) .. ".gasketOrRings")
      end

      local debugData = thermals.debugData
      local thermalData = type(debugData) == "table" and debugData.engineThermalData or nil
      if type(thermalData) == "table" then
        for key, value in pairs(thermalData) do
          if type(value) == "number" then
            local keyName = string.lower(tostring(key))
            if string.find(keyName, "oil", 1, true) and string.find(keyName, "leak", 1, true) then
              local leakSeverity = clampUnitRange(value * 2.0)
              severity = math.max(severity, leakSeverity)
              if leakSeverity > 0.03 then
                addEvidence(evidence, "thermal." .. tostring(key) .. "=" .. string.format("%.3f", value))
              end
            end
          end
        end
      end
    end
  end

  if #evidence == 0 then
    evidence[1] = "none"
  end
  return clampUnitRange(severity), table.concat(evidence, ",")
end


M.getSeverity = getEngineDamageSeverity

return M
