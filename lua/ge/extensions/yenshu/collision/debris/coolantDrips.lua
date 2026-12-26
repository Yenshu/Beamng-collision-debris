-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Sparse falling coolant droplets for stationary radiator leaks.
-- Uses a tiny fixed pool of TSStatic meshes instead of a continuous spray emitter:
-- usually zero or one droplet is active per leaking vehicle, so the cost is negligible.

local M = {}

local geUtils = require("ge/extensions/yenshu/collision/debris/geUtils")

local cfg = nil
local pool = {}
local activeDrops = {}
local vehicleStates = {}
local initialized = false
local nextIndex = 1
local clockTime = 0
local dropHitHandler = nil

local randRange = geUtils.randRange
local scaleVector = vec3(1, 1, 1)

local function hideEntry(entry)
  entry.active = false
  activeDrops[entry] = nil
  geUtils.hideTSStatic(entry.obj, cfg.hiddenPosition)
end

local function createDropletObject(index)
  local staticObj = geUtils.createHiddenTSStatic(
    cfg.shape,
    "yenshu_collision_debris_coolant_droplet_" .. tostring(index),
    cfg.hiddenPosition,
    "yenshu_collision_debris.coolantDrips",
    true
  )
  return staticObj
end

local function getGroundHeight(pos)
  return geUtils.getGroundHeight(pos, nil, 8.0)
end

local function spawnDroplet(vehId, state)
  if #pool == 0 then return false end

  local entry = pool[nextIndex]
  nextIndex = (nextIndex % #pool) + 1
  if not entry or not entry.obj then return false end
  if entry.active then
    hideEntry(entry)
  end

  local severity = geUtils.clampRange(state.severity or 0.4, 0.1, 1.0)
  entry.pos:set(
    state.pos.x + randRange(-0.018, 0.018),
    state.pos.y + randRange(-0.018, 0.018),
    state.pos.z - 0.025
  )
  local pos = entry.pos
  local groundZ = getGroundHeight(pos)
  if not groundZ or groundZ > pos.z - 0.045 then
    return false
  end

  entry.vel:set(randRange(-0.025, 0.025), randRange(-0.025, 0.025), -0.10 - severity * 0.08)
  entry.groundZ = groundZ
  entry.vehId = vehId
  entry.episode = state.episode or 0
  entry.severity = severity
  entry.active = true
  activeDrops[entry] = true

  local scale = 0.82 + severity * 0.28
  if entry.obj.setScale then
    scaleVector:set(scale, scale, scale)
    entry.obj:setScale(scaleVector)
    if entry.obj.updateInstanceRenderData then
      entry.obj:updateInstanceRenderData()
    end
  end
  geUtils.showTSStatic(entry.obj)
  entry.obj:setPosRot(pos.x, pos.y, pos.z, 0, 0, 0, 1)
  return true
end

function M.init(configValues)
  if initialized then return #pool end
  cfg = configValues
  if not cfg or not cfg.shape or not cfg.poolSize or cfg.poolSize <= 0 then
    log("E", "yenshu_collision_debris.coolantDrips", "Invalid coolant drip configuration")
    return 0
  end

  for i = 1, cfg.poolSize do
    local obj = createDropletObject(i)
    if obj then
      pool[#pool + 1] = {
        obj = obj,
        active = false,
        pos = geUtils.copyVector(cfg.hiddenPosition),
        vel = vec3(0, 0, 0),
        groundZ = 0,
      }
    end
  end
  initialized = #pool > 0
  return #pool
end

function M.setDropHitHandler(handler)
  dropHitHandler = type(handler) == "function" and handler or nil
end

-- Vehicle Lua heartbeats this while the stationary leak/puddle episode is active.
function M.heartbeat(vehId, episode, pos, severity)
  if not initialized or not geUtils.validWorldPos(pos) then return end
  vehId = tonumber(vehId) or -1

  local state = vehicleStates[vehId]
  if not state then
    state = { nextDrip = clockTime + randRange(0.03, 0.16) }
    vehicleStates[vehId] = state
  end
  if not state.pos then
    state.pos = geUtils.copyVector(pos)
  else
    state.pos:set(pos.x, pos.y, pos.z)
  end
  state.episode = math.floor(tonumber(episode) or 0)
  state.severity = geUtils.clampRange(severity or 0.4, 0.1, 1.0)
  state.lastSeen = clockTime
end

function M.stopVehicle(vehId, discardDrops)
  vehId = tonumber(vehId) or -1
  vehicleStates[vehId] = nil
  if discardDrops then
    for entry in pairs(activeDrops) do
      if entry.vehId == vehId then hideEntry(entry) end
    end
  end
end

function M.update(dt)
  if not initialized or not dt or dt <= 0 then return end
  clockTime = clockTime + dt

  for vehId, state in pairs(vehicleStates) do
    if clockTime - (state.lastSeen or 0) > 1.4 then
      vehicleStates[vehId] = nil
    elseif clockTime >= (state.nextDrip or 0) then
      spawnDroplet(vehId, state)
      local interval = (1.18 - state.severity * 0.52) * randRange(0.82, 1.18)
      state.nextDrip = clockTime + math.max(0.48, interval)
    end
  end

  local gravity = cfg.gravity or -9.81
  local groundOffset = cfg.groundOffset or 0.025
  for entry in pairs(activeDrops) do
    entry.vel.z = entry.vel.z + gravity * dt
    entry.pos.x = entry.pos.x + entry.vel.x * dt
    entry.pos.y = entry.pos.y + entry.vel.y * dt
    entry.pos.z = entry.pos.z + entry.vel.z * dt
    if entry.pos.z <= entry.groundZ + groundOffset then
      if dropHitHandler then
        dropHitHandler(entry.vehId, entry.episode, entry.pos, entry.severity)
      end
      hideEntry(entry)
    elseif entry.obj and entry.obj.setPosRot then
      entry.obj:setPosRot(entry.pos.x, entry.pos.y, entry.pos.z, 0, 0, 0, 1)
    end
  end
end

function M.clear()
  for entry in pairs(activeDrops) do
    hideEntry(entry)
  end
  activeDrops = {}
  vehicleStates = {}
end

function M.destroy()
  M.clear()
  for _, entry in ipairs(pool) do
    if entry.obj then
      pcall(function() entry.obj:delete() end)
    end
  end
  pool = {}
  initialized = false
end

return M
