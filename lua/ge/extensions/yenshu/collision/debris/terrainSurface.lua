-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Physical surface classification used by surface-sensitive dynamic decals.
-- Collision material IDs cover terrain and mesh/static collision; painted-terrain
-- material names are the fallback and aliases resolve through loaded ground models.

local M = {}

local terrainId = nil
local materialNameCache = {}
local queryPos = vec3(0, 0, 0)

local collisionMaterialCategories = {
  [10] = "asphalt", [11] = "asphalt", [29] = "asphalt", [30] = "asphalt",
  [13] = "gravel", [19] = "gravel",
  [14] = "dirt", [15] = "dirt", [17] = "dirt",
  [16] = "sand",
  [18] = "mud",
  [7] = "grass", [20] = "grass", [31] = "grass",
  [12] = "ice", [21] = "ice",
  [22] = "snow",
}

local function upperName(value)
  if type(value) ~= "string" or value == "" then return nil end
  return string.upper(value)
end

local function getTerrain()
  if core_terrain and core_terrain.getTerrain then
    local ok, terrain = pcall(core_terrain.getTerrain)
    if ok and terrain then return terrain end
  end
  if not scenetree then return nil end

  local terrain = terrainId and scenetree.findObjectById and scenetree.findObjectById(terrainId)
  if terrain then return terrain end
  terrainId = nil

  if not scenetree.findClassObjects or not scenetree.findObject then return nil end
  local terrains = scenetree.findClassObjects("TerrainBlock")
  if not terrains or not next(terrains) then return nil end

  terrain = scenetree.findObject(terrains[1])
  if terrain and terrain.getId then
    terrainId = terrain:getId()
  end
  return terrain
end

local function getMaterialNames(terrain, materialIndex)
  if type(materialIndex) ~= "number" or materialIndex < 0 then return nil end

  local cacheKey = tostring(terrainId or 0) .. ":" .. tostring(materialIndex)
  local cached = materialNameCache[cacheKey]
  if cached ~= nil then
    if cached == false then return nil end
    return cached.groundModelName, cached.internalName
  end

  if not terrain.getMaterial then return nil end
  local ok, material = pcall(function()
    return terrain:getMaterial(materialIndex)
  end)
  if not ok or not material then
    materialNameCache[cacheKey] = false
    return nil
  end

  local groundModelName = nil
  if material.getGroundmodelName then
    local nameOk, value = pcall(function() return material:getGroundmodelName() end)
    if nameOk then groundModelName = upperName(value) end
  end

  local internalName = nil
  if material.getInternalName then
    local nameOk, value = pcall(function() return material:getInternalName() end)
    if nameOk then internalName = upperName(value) end
  end

  if not groundModelName then
    groundModelName = internalName
  end
  if not groundModelName then
    materialNameCache[cacheKey] = false
    return nil
  end

  materialNameCache[cacheKey] = {
    groundModelName = groundModelName,
    internalName = internalName,
  }
  return groundModelName, internalName
end

local function resolveGroundModel(name)
  local requested = upperName(name)
  if not requested then return nil end

  local models = core_environment and core_environment.groundModels
  local groundModel = models and models[requested]
  if groundModel and groundModel.isAlias and type(groundModel.parent) == "string" then
    return string.upper(groundModel.parent)
  end
  return requested
end

local function collisionTypeOfGroundModel(name)
  local resolved = resolveGroundModel(name)
  local models = core_environment and core_environment.groundModels
  local entry = resolved and models and models[resolved]
  if entry and entry.cdata and type(entry.cdata.collisiontype) == "number" then
    return entry.cdata.collisiontype
  end
  if not name or not be or not be.getGroundModelIDByName or not be.getGroundModelByID then return nil end
  local okId, id = pcall(function() return be:getGroundModelIDByName(resolved or name) end)
  if not okId or type(id) ~= "number" or id < 0 then return nil end
  local okGm, groundModel = pcall(function() return be:getGroundModelByID(id) end)
  if not okGm or not groundModel then return nil end
  local okType, collisionType = pcall(function() return groundModel.data and groundModel.data.collisiontype end)
  if okType and type(collisionType) == "number" then return collisionType end
  return nil
end

local function classifyGroundModelName(name)
  local resolved = resolveGroundModel(name)
  if not resolved then return nil end

  local category = nil
  if resolved:find("SNOW", 1, true) then
    category = "snow"
  elseif resolved:find("ICE", 1, true) then
    category = "ice"
  elseif resolved:find("SAND", 1, true) or resolved:find("DESERT", 1, true) or resolved:find("DUNE", 1, true) or resolved:find("BEACH", 1, true) then
    category = "sand"
  elseif resolved:find("GRASS", 1, true) or resolved:find("FOREST", 1, true) or resolved:find("MEADOW", 1, true) or resolved:find("FIELD", 1, true) then
    category = "grass"
  elseif resolved:find("ASPHALT", 1, true) or resolved:find("CONCRETE", 1, true) or resolved:find("COBBLE", 1, true) or resolved:find("PAVEMENT", 1, true) or resolved:find("ROAD", 1, true) or resolved:find("GRID", 1, true) or resolved:find("RUMBLE", 1, true) then
    category = "asphalt"
  elseif resolved:find("GRAVEL", 1, true) or resolved:find("ROCK", 1, true) or resolved:find("STONE", 1, true) or resolved:find("PEBBLE", 1, true) then
    category = "gravel"
  elseif resolved:find("MUD", 1, true) then
    category = "mud"
  elseif resolved:find("DIRT", 1, true) or resolved:find("DUST", 1, true) or resolved:find("SOIL", 1, true) or resolved:find("CLAY", 1, true) or resolved:find("EARTH", 1, true) or resolved:find("LOAM", 1, true) then
    category = "dirt"
  end
  return category, resolved
end

function M.getSurfaceInfo(pos, collisionMaterialId1, collisionMaterialId2)
  local collisionCategory = collisionMaterialCategories[collisionMaterialId1] or collisionMaterialCategories[collisionMaterialId2]
  if collisionCategory then
    return collisionCategory, "COLLISION_" .. tostring(collisionMaterialCategories[collisionMaterialId1] and collisionMaterialId1 or collisionMaterialId2), nil
  end
  local posType = type(pos)
  if (posType ~= "table" and posType ~= "cdata" and posType ~= "userdata") or type(pos.x) ~= "number" then return nil end
  local terrain = getTerrain()
  if not terrain or not terrain.getMaterialIdxWs then return nil end

  queryPos:set(pos.x or 0, pos.y or 0, 0)
  local ok, materialIndex = pcall(function()
    return terrain:getMaterialIdxWs(queryPos)
  end)
  if not ok then return nil end

  local groundModelName, internalName = getMaterialNames(terrain, materialIndex)
  if not groundModelName then return nil end

  local resolvedCollisionType = collisionTypeOfGroundModel(groundModelName)
  local category = resolvedCollisionType and collisionMaterialCategories[resolvedCollisionType] or nil
  local fallbackCategory, resolvedName = classifyGroundModelName(groundModelName)
  category = category or fallbackCategory
  return category, resolvedName or upperName(groundModelName), internalName
end

function M.getCollisionMaterialCategory(materialId)
  return collisionMaterialCategories[materialId]
end

M.classifyGroundModelName = classifyGroundModelName

function M.reset()
  terrainId = nil
  materialNameCache = {}
end

return M
