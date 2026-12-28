-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Game Engine Lua extension entry point for Collision Debris.
-- Loaded persistently by scripts/yenshuCollisionDebris/modScript.lua.

local M = {}

local config = require("ge/extensions/yenshuCollisionDebris/config")
local debrisPool = require("ge/extensions/yenshuCollisionDebris/debrisPool")
local groundDecals = require("ge/extensions/yenshuCollisionDebris/groundDecals")
local coolantDrips = require("ge/extensions/yenshuCollisionDebris/coolantDrips")
local roofTracks = require("ge/extensions/yenshuCollisionDebris/roofTracks")
local materials = require("ge/extensions/yenshuCollisionDebris/materials")
local settings = require("ge/extensions/yenshuCollisionDebris/settings")
local vehiclePaint = require("ge/extensions/yenshuCollisionDebris/vehiclePaint")

local levelReady = false
local MOD_VERSION = "0.4.10"

local function impactVectors(px, py, pz, vx, vy, vz)
  return vec3(px, py, pz), vec3(vx, vy, vz)
end

local function clampedUnit(value, default, minimum)
  return math.max(minimum, math.min(1.0, value or default))
end

local function ensureInitialized()
  if not levelReady then
    materials.ensureRegistered()
    debrisPool.init(config.debris)
    groundDecals.init(config.decals)
    coolantDrips.init(config.coolantDrips)
    roofTracks.init(config.roofTracks)
    levelReady = true
  end
end

local function resetLevelState()
  debrisPool.destroy()
  groundDecals.destroy()
  coolantDrips.destroy()
  roofTracks.destroy()
  levelReady = false
end

local function prepareLevel()
  resetLevelState()
  if config.enabled then
    ensureInitialized()
  end
end

-- Called from Vehicle Lua via obj:queueGameEngineLua(...)
local function onVehicleImpact(vehId, px, py, pz, vx, vy, vz, intensity, brokenCount)
  if not config.enabled then return end
  ensureInitialized()

  local pos, vel = impactVectors(px, py, pz, vx, vy, vz)
  local clampedIntensity = clampedUnit(intensity, 0.5, 0.1)
  local paintColor = vehiclePaint.getVehiclePaintColor(vehId)
  debrisPool.spawnBurst(pos, vel, clampedIntensity, paintColor)
  groundDecals.addImpactDecal(pos, vel, clampedIntensity, brokenCount or 0)
end


-- Delayed engine-damage oil evaluation from Vehicle Lua. This is deliberately
-- separate from the immediate impact burst so undamaged engines leave no oil.
local function onVehicleFluidDamage(vehId, px, py, pz, vx, vy, vz, intensity, engineDamage, p1x, p1y, p1z, p2x, p2y, p2z, p3x, p3y, p3z)
  if not config.enabled then return end
  ensureInitialized()

  local pos, vel = impactVectors(px, py, pz, vx, vy, vz)
  local clampedIntensity = clampedUnit(intensity, 0.5, 0.1)
  local clampedDamage = clampedUnit(engineDamage, 0, 0)
  if clampedDamage <= 0.03 then
    return
  end

  if tonumber(p1x) and tonumber(p1y) and tonumber(p1z) and tonumber(p2x) and tonumber(p2y) and tonumber(p2z) and tonumber(p3x) and tonumber(p3y) and tonumber(p3z) then
    local leakPathPositions = {
      vec3(p1x, p1y, p1z),
      vec3(p2x, p2y, p2z),
      vec3(p3x, p3y, p3z),
    }
    groundDecals.addOilImpactDecal(pos, vel, clampedIntensity, clampedDamage, leakPathPositions)
  else
    groundDecals.addOilImpactDecal(pos, vel, clampedIntensity, clampedDamage)
  end
end



-- Called from Vehicle Lua the first time a real window or light-glass deformGroup breaks.
local function onVehicleGlassBreak(vehId, px, py, pz, vx, vy, vz, severity, kind)
  if not config.enabled then return end
  ensureInitialized()

  local pos, vel = impactVectors(px, py, pz, vx, vy, vz)
  local clampedSeverity = clampedUnit(severity, 0.5, 0.15)
  debrisPool.spawnGlassBurst(pos, vel, clampedSeverity, kind)
end



-- First radiator break: immediate coolant loss under the radiator after a crash.
local function onVehicleCoolantBreak(vehId, px, py, pz, vx, vy, vz, severity)
  if not config.enabled then return end
  ensureInitialized()

  local pos, vel = impactVectors(px, py, pz, vx, vy, vz)
  local clampedSeverity = clampedUnit(severity, 0.4, 0.1)
  groundDecals.addCoolantImpactDecal(pos, vel, clampedSeverity)
end

-- Repeated while the vehicle remains stopped: keep the sparse drip episode alive.
local function onVehicleCoolantPool(vehId, episode, px, py, pz, severity)
  if not config.enabled then return end
  ensureInitialized()

  local pos = vec3(px, py, pz)
  local clampedSeverity = clampedUnit(severity, 0.4, 0.1)
  coolantDrips.heartbeat(vehId, episode, pos, clampedSeverity)
end

local function onCoolantDropHit(vehId, episode, pos, severity)
  if not config.enabled then return end
  ensureInitialized()
  groundDecals.addCoolantPoolDrop(vehId, episode, pos, severity)
end

coolantDrips.setDropHitHandler(onCoolantDropHit)


-- Vehicle Lua sends this when movement, repair, or coolant exhaustion ends a drip episode.
local function onVehicleCoolantPoolStop(vehId, reset)
  coolantDrips.stopVehicle(vehId, reset)
  if reset then groundDecals.forgetCoolantPool(vehId) end
end

-- Called from Vehicle Lua when the delayed probe finds a damaged wheel corner.
local function onVehicleBrakeFluid(vehId, px, py, pz, vx, vy, vz, severity)
  if not config.enabled then return end
  ensureInitialized()

  local pos, vel = impactVectors(px, py, pz, vx, vy, vz)
  local clampedSeverity = clampedUnit(severity, 0.4, 0.1)
  groundDecals.addBrakeFluidDecal(pos, vel, clampedSeverity)
end


-- Called from Vehicle Lua when an outer non-wheel body node remains close to the ground
-- during the short post-crash scrape window.
local function onVehicleScrape(vehId, px, py, pz, vx, vy, vz, intensity)
  if not config.enabled then return end
  ensureInitialized()

  local pos, vel = impactVectors(px, py, pz, vx, vy, vz)
  local clampedIntensity = clampedUnit(intensity, 0.5, 0.15)
  groundDecals.addScratchDecal(pos, vel, clampedIntensity)
end

-- Continuous roof-slide segments from Vehicle Lua. The segment endpoints are
-- real roof-node contact positions; GE converts each scan interval into one
-- length-matched projected dynamic decal.
local function onVehicleRoofSlide(vehId, segmentCount, ...)
  if not config.enabled or config.experimentalFeatures.roofSlideTracks.enabled ~= true then return end
  ensureInitialized()
  local paintColor = vehiclePaint.getVehiclePaintColor(vehId)
  for segmentIndex = 1, segmentCount or 0 do
    local offset = (segmentIndex - 1) * 10
    local sx, sy, sz, ex, ey, ez, width, intensity, collisionMaterialId1, collisionMaterialId2 = select(offset + 1, ...)
    roofTracks.addSegment(sx, sy, sz, ex, ey, ez, width, intensity, paintColor, collisionMaterialId1, collisionMaterialId2)
  end
end

local function onPreRender(dtReal, dtSim, dtRaw)
  if levelReady then
    roofTracks.onPreRender()
  end
end

local function onUpdate(dtReal, dtSim, dtRaw)
  if not levelReady then return end
  local dt = dtSim or dtReal or 0
  if dt <= 0 then return end

  debrisPool.update(dt)
  groundDecals.update(dt)
  coolantDrips.update(dt)
  roofTracks.update(dt)
end

local function onClientPreStartMission()
  resetLevelState()
end

local function onClientPostStartMission()
  prepareLevel()
end

local function onWorldReadyState(state)
  if state == 2 and config.enabled and not levelReady then
    ensureInitialized()
  end
end

local function onClientEndMission()
  resetLevelState()
end

local function syncEnabledToVehicle(veh)
  if not veh or not veh.queueLuaCommand then return end
  veh:queueLuaCommand(string.format(
    "if yenshuCollisionDebris and yenshuCollisionDebris.setEnabled then yenshuCollisionDebris.setEnabled(%s) end",
    tostring(config.enabled)
  ))
end

local function syncEnabledToAllVehicles(state)
  local targetState = state
  if targetState == nil then
    targetState = config.enabled
  end
  if be and be.queueAllObjectLua then
    be:queueAllObjectLua(string.format(
      "if yenshuCollisionDebris and yenshuCollisionDebris.setEnabled then yenshuCollisionDebris.setEnabled(%s) end",
      tostring(targetState)
    ))
  end
end

local function serializedExperimentalFeatures()
  local parts = {}
  for key, definition in pairs(config.experimentalFeatures or {}) do
    parts[#parts + 1] = string.format("[%q]=%s", key, tostring(definition.enabled == true))
  end
  return "{" .. table.concat(parts, ",") .. "}"
end

local function experimentalFeaturesCommand()
  return string.format(
    "if yenshuCollisionDebris and yenshuCollisionDebris.setExperimentalFeatures then yenshuCollisionDebris.setExperimentalFeatures(%s) end",
    serializedExperimentalFeatures()
  )
end

local function syncExperimentalFeaturesToVehicle(veh)
  if not veh or not veh.queueLuaCommand then return end
  veh:queueLuaCommand(experimentalFeaturesCommand())
end

local function syncExperimentalFeaturesToAllVehicles()
  if be and be.queueAllObjectLua then
    be:queueAllObjectLua(experimentalFeaturesCommand())
  end
end

local function onExtensionLoaded()
  settings.init(config)
  syncEnabledToAllVehicles(config.enabled)
  syncExperimentalFeaturesToAllVehicles()
end

local function onExtensionUnloaded()
  syncEnabledToAllVehicles(false)
  resetLevelState()
end

local function onModDeactivated()
  if FS and FS.fileExists and not FS:fileExists("/lua/ge/extensions/yenshuCollisionDebris.lua") then
    onExtensionUnloaded()
    if extensions and extensions.unload then
      extensions.unload("yenshuCollisionDebris")
    end
  end
end

-- Console helpers: e.g. yenshuCollisionDebris.spawnTestImpact() / yenshuCollisionDebris.clearAll()
local function clearAll()
  debrisPool.clear()
  groundDecals.clear()
  coolantDrips.clear()
  roofTracks.clear()
end

local function onVehicleSpawned(vehId)
  local veh = getObjectByID and getObjectByID(vehId)
  syncEnabledToVehicle(veh)
  syncExperimentalFeaturesToVehicle(veh)
end

local function setEnabled(state)
  config.enabled = state and true or false
  syncEnabledToAllVehicles()
  if config.enabled then
    ensureInitialized()
  else
    clearAll()
  end
end

local function uiState()
  settings.init(config)
  return settings.uiState()
end

local function uiSet(key, value, expectedRevision)
  settings.init(config)
  local result = settings.uiSet(key, value, expectedRevision)
  if result.success and (config.experimentalFeatures or {})[key] then
    syncExperimentalFeaturesToAllVehicles()
  end
  return result
end

local function uiSetLifetimes(updates, expectedRevision)
  settings.init(config)
  return settings.uiSetLifetimes(updates, expectedRevision)
end

local function uiResetDefaults()
  settings.init(config)
  local result = settings.uiResetDefaults()
  if result.success then
    syncExperimentalFeaturesToAllVehicles()
  end
  return result
end

local function spawnTestImpact()
  local veh = getPlayerVehicle and getPlayerVehicle(0)
  if not veh then return end
  local pos = veh:getPosition()
  local vel = veh:getVelocity()
  onVehicleImpact(veh:getID(), pos.x, pos.y, pos.z + 0.5, vel.x, vel.y, vel.z, 0.85, 4)
  onVehicleFluidDamage(veh:getID(), pos.x, pos.y, pos.z + 0.5, vel.x, vel.y, vel.z, 0.85, 0.8)
  onVehicleCoolantBreak(veh:getID(), pos.x, pos.y, pos.z + 0.5, vel.x, vel.y, vel.z, 0.8)
  onVehicleCoolantPool(veh:getID(), 999, pos.x, pos.y, pos.z + 0.5, 0.8)
end

local function getStats()
  return {
    enabled = config.enabled,
    levelReady = levelReady,
    version = MOD_VERSION,
    activeDecals = groundDecals.getCount(),
    activeRoofTrackSegments = roofTracks.getCount(),
  }
end

M.onExtensionLoaded = onExtensionLoaded
M.onExtensionUnloaded = onExtensionUnloaded
M.onModDeactivated = onModDeactivated
M.onClientPreStartMission = onClientPreStartMission
M.onClientPostStartMission = onClientPostStartMission
M.onWorldReadyState = onWorldReadyState
M.onClientEndMission = onClientEndMission
M.onUpdate = onUpdate
M.onPreRender = onPreRender
M.onVehicleImpact = onVehicleImpact
M.onVehicleFluidDamage = onVehicleFluidDamage
M.onVehicleBrakeFluid = onVehicleBrakeFluid
M.onVehicleCoolantBreak = onVehicleCoolantBreak
M.onVehicleCoolantPool = onVehicleCoolantPool
M.onVehicleCoolantPoolStop = onVehicleCoolantPoolStop
M.onVehicleGlassBreak = onVehicleGlassBreak
M.onVehicleScrape = onVehicleScrape
M.onVehicleRoofSlide = onVehicleRoofSlide
M.onVehicleSpawned = onVehicleSpawned
M.clearAll = clearAll
M.setEnabled = setEnabled
M.spawnTestImpact = spawnTestImpact
M.getStats = getStats
M.uiState = uiState
M.uiSet = uiSet
M.uiSetLifetimes = uiSetLifetimes
M.uiResetDefaults = uiResetDefaults
M.config = config

return M
