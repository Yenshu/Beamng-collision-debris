-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Automated collision scenario harness for the Collision Debris test level.
local M = {}

local MODEL = "pickup"
local CONFIG = "d15_4wd_A"
local MISSION_DELAY = 1.0
local SETTLE_TIME = 4.0
local DRIVE_TIME = 5.0
local BRAKE_TIME = 1.5
local START_SPEED = 90 / 3.6

local SCENARIOS = {
  frontal = {
    label = "Frontal driver-side",
    contactDistance = 5.4,
    player = { pos = { x = 0.65, y = -35, z = 1.0 }, dir = { x = 0, y = 1 } },
    opponent = { pos = { x = -0.65, y = 35, z = 1.0 }, dir = { x = 0, y = -1 } },
  },
  tbone = {
    label = "T-bone driver-side",
    contactDistance = 3.8,
    driveTime = 7.0,
    opponentDrives = false,
    player = { pos = { x = 0, y = -35, z = 1.0 }, dir = { x = 0, y = 1 } },
    -- The target faces across the player's straight +Y path with its left side toward the player.
    opponent = { pos = { x = 0.8, y = 0, z = 1.0 }, dir = { x = -1, y = 0 } },
  },
}

local scenarioUi
if extensions and extensions.loadAtRoot then
  local _, loadedUi = extensions.loadAtRoot("levels/collision_debris_test/collisionTestScenarioUi", "")
  scenarioUi = loadedUi
end

local state = {
  phase = "idle",
  timer = 0,
  scenarioKey = "frontal",
  playerVehicle = nil,
  opponentVehicle = nil,
  collisionLogged = false,
  probeTimer = 0,
  startRequested = false,
}

local function resetRuntime()
  state.phase = "idle"
  state.timer = 0
  state.playerVehicle = nil
  state.opponentVehicle = nil
  state.collisionLogged = false
  state.probeTimer = 0
  state.startRequested = false
end

local function rotationForDirection(direction)
  return quatFromDir(vec3(direction.x, direction.y, 0), vec3(0, 0, 1))
end

local function spawnOptions(spawn, vehicleName, licenseText)
  return {
    config = CONFIG,
    pos = vec3(spawn.pos.x, spawn.pos.y, spawn.pos.z),
    rot = rotationForDirection(spawn.dir),
    cling = true,
    additionalVehicleData = { spawnWithEngineRunning = true },
    canSpawnAnotherVehicleCheck = false,
    vehicleName = vehicleName,
    licenseText = licenseText,
  }
end

local function controlCommand(throttle, brake, parkingbrake)
  return string.format(
    "if controller and controller.mainController then controller.mainController.setGearboxMode('arcade') end; "
      .. "input.event('steering', 0, 'FILTER_AI', nil, nil, nil, 'ai'); "
      .. "input.event('throttle', %.2f, 'FILTER_AI', nil, nil, nil, 'ai'); "
      .. "input.event('brake', %.2f, 'FILTER_AI', nil, nil, nil, 'ai'); "
      .. "input.event('parkingbrake', %.2f, 'FILTER_AI', nil, nil, nil, 'ai')",
    throttle,
    brake,
    parkingbrake
  )
end

local function setControls(vehicle, throttle, brake, parkingbrake)
  if vehicle and vehicle.queueLuaCommand then
    vehicle:queueLuaCommand(controlCommand(throttle, brake, parkingbrake))
  end
end

local function setBothControls(throttle, brake, parkingbrake)
  setControls(state.playerVehicle, throttle, brake, parkingbrake)
  setControls(state.opponentVehicle, throttle, brake, parkingbrake)
end

local function deleteVehicle(vehicle)
  if vehicle and vehicle.delete then
    pcall(function() vehicle:delete() end)
  end
end

local function vehicleId(vehicle)
  return vehicle and vehicle:getID() or -1
end

local function spawnScenarioVehicles(scenario)
  if not (core_vehicles and core_vehicles.spawnNewVehicle) then
    log("E", "collisionDebrisTest", "core_vehicles spawn API is unavailable")
    state.phase = "failed"
    return false
  end

  local playerId = be:getPlayerVehicleID(0)
  local oldPlayerVehicle = playerId >= 0 and be:getObjectByID(playerId) or nil
  deleteVehicle(state.opponentVehicle)
  state.playerVehicle = nil
  state.opponentVehicle = nil

  local playerOptions = spawnOptions(scenario.player, "collision_test_player", "TEST-A")
  playerOptions.autoEnterVehicle = true
  local playerOk, playerVehicle = pcall(core_vehicles.spawnNewVehicle, MODEL, playerOptions)
  if not playerOk or not playerVehicle then
    state.phase = "failed"
    log("E", "collisionDebrisTest", "could not spawn the player truck: " .. tostring(playerVehicle))
    return false
  end

  pcall(function() be:enterVehicle(0, playerVehicle) end)
  if oldPlayerVehicle and vehicleId(oldPlayerVehicle) ~= vehicleId(playerVehicle) then
    deleteVehicle(oldPlayerVehicle)
  end

  local opponentOptions = spawnOptions(scenario.opponent, "collision_test_opponent", "TEST-B")
  opponentOptions.autoEnterVehicle = false
  local opponentOk, opponentVehicle = pcall(core_vehicles.spawnNewVehicle, MODEL, opponentOptions)
  if not opponentOk or not opponentVehicle then
    state.phase = "failed"
    log("E", "collisionDebrisTest", "could not spawn the opposing truck: " .. tostring(opponentVehicle))
    return false
  end

  state.playerVehicle = playerVehicle
  state.opponentVehicle = opponentVehicle
  setBothControls(0, 0, 1)
  state.phase = "staged"
  state.timer = 0
  return true
end

local function stageCollisionScenario(scenarioKey, startWhenReady)
  scenarioKey = scenarioKey or state.scenarioKey
  local scenario = SCENARIOS[scenarioKey]
  if not scenario then
    log("E", "collisionDebrisTest", "unknown collision scenario: " .. tostring(scenarioKey))
    return false
  end

  state.scenarioKey = scenarioKey
  state.collisionLogged = false
  state.probeTimer = 0
  state.startRequested = startWhenReady == true

  if state.phase == "waitingForMission" or be:getPlayerVehicleID(0) < 0 then
    state.phase = "waitingForMission"
    state.timer = 0
    return true
  end

  return spawnScenarioVehicles(scenario)
end

local function applyStartVelocity(vehicle, direction)
  if vehicle and vehicle.applyClusterVelocityScaleAdd then
    vehicle:applyClusterVelocityScaleAdd(-1, 0, direction.x * START_SPEED, direction.y * START_SPEED, 0)
  end
end

local function startDriving()
  local scenario = SCENARIOS[state.scenarioKey]
  if scenario then
    applyStartVelocity(state.playerVehicle, scenario.player.dir)
    if scenario.opponentDrives ~= false then
      applyStartVelocity(state.opponentVehicle, scenario.opponent.dir)
    end
  end
  setControls(state.playerVehicle, 1, 0, 0)
  if scenario and scenario.opponentDrives == false then
    setControls(state.opponentVehicle, 0, 0, 1)
  else
    setControls(state.opponentVehicle, 1, 0, 0)
  end
  state.phase = "driving"
  state.timer = 0
  state.startRequested = false
end

local function startCollisionTest()
  if state.phase == "staged" then
    state.startRequested = true
    return true
  end
  if state.phase == "driving" or state.phase == "braking" then
    return false
  end
  return stageCollisionScenario(state.scenarioKey, true)
end

local function restartCollisionTest()
  return stageCollisionScenario(state.scenarioKey, true)
end

local function probeCollision(dt, scenario)
  if state.collisionLogged then return end
  state.probeTimer = state.probeTimer + dt
  if state.probeTimer < 0.02 then return end
  state.probeTimer = 0

  if not (state.playerVehicle and state.opponentVehicle) then return end
  local playerPos = vec3(state.playerVehicle:getPosition())
  local opponentPos = vec3(state.opponentVehicle:getPosition())
  if not (playerPos and opponentPos) then return end

  if playerPos:distance(opponentPos) < scenario.contactDistance then
    state.collisionLogged = true
    setBothControls(0, 0.25, 0)
    state.phase = "braking"
    state.timer = 0
  end
end

local function getCollisionTestState()
  local scenario = SCENARIOS[state.scenarioKey]
  return {
    scenario = state.scenarioKey,
    scenarioLabel = scenario and scenario.label or state.scenarioKey,
    phase = state.phase,
    startRequested = state.startRequested,
  }
end

local function onClientStartMission()
  resetRuntime()
  state.scenarioKey = "frontal"
  state.phase = "waitingForMission"
  if scenarioUi and scenarioUi.reset then scenarioUi.reset() end
end

local function onUpdate(dtReal, dtSim)
  local dt = dtSim or dtReal or 0
  if dt <= 0 then return end

  if scenarioUi and scenarioUi.update then scenarioUi.update(dt) end
  if state.phase == "idle" or state.phase == "failed" or state.phase == "complete" then
    return
  end

  state.timer = state.timer + dt

  if state.phase == "waitingForMission" then
    if state.timer >= MISSION_DELAY and be:getPlayerVehicleID(0) >= 0 then
      spawnScenarioVehicles(SCENARIOS[state.scenarioKey])
    elseif state.timer > 15 then
      state.phase = "failed"
      log("E", "collisionDebrisTest", "timed out waiting for the initial player vehicle")
    end
    return
  end

  if state.phase == "staged" then
    if state.startRequested and state.timer >= SETTLE_TIME then
      startDriving()
    end
    return
  end

  if state.phase == "driving" then
    probeCollision(dt, SCENARIOS[state.scenarioKey])
    if state.phase == "driving" and state.timer >= (SCENARIOS[state.scenarioKey].driveTime or DRIVE_TIME) then
      setBothControls(0, 0.7, 0)
      state.phase = "braking"
      state.timer = 0
    end
    return
  end

  if state.phase == "braking" and state.timer >= BRAKE_TIME then
    setBothControls(0, 0, 1)
    state.phase = "complete"
    state.timer = 0
  end
end

local function onClientEndMission()
  resetRuntime()
  if extensions and extensions.unload then
    extensions.unload("collisionTestScenarioUi")
  end
end

M.stageCollisionScenario = function(scenarioKey) return stageCollisionScenario(scenarioKey, false) end
M.startCollisionTest = startCollisionTest
M.restartCollisionTest = restartCollisionTest
M.getCollisionTestState = getCollisionTestState
M.onClientStartMission = onClientStartMission
M.onUpdate = onUpdate
M.onClientEndMission = onClientEndMission

return M
