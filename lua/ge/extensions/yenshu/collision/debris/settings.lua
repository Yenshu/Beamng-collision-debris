-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- User settings persistence for collision debris. Keeps built-in defaults in
-- code and stores validated overrides in the BeamNG userfolder.

local M = {}

local SETTINGS_DIR = "/settings/yenshu_collision_debris"
local SETTINGS_FILE = SETTINGS_DIR .. "/config.json"
local SETTINGS_VERSION = 1

local configRef = nil
local loaded = false
local definitions = {}
local values = {}
local experimentalDefinitions = {}
local experimentalValues = {}
local settingsRevision = 0

local function configureDefinitions()
  definitions = {}
  values = {}
  experimentalDefinitions = {}
  experimentalValues = {}
  for key, definition in pairs((configRef and configRef.lifetimeSettings) or {}) do
    definitions[key] = definition
    values[key] = tonumber(definition.default) or 0
  end
  for key, definition in pairs((configRef and configRef.experimentalFeatures) or {}) do
    experimentalDefinitions[key] = definition
    experimentalValues[key] = definition.default == true
  end
end

local function coerceSeconds(value, definition)
  local numericValue = tonumber(value)
  if not numericValue or numericValue ~= numericValue or numericValue == math.huge or numericValue == -math.huge then
    return nil
  end
  return math.max(definition.min, math.min(definition.max, numericValue))
end

local function coerceBoolean(value)
  if type(value) == "boolean" then return value end
  if value == 1 or value == "1" or value == "true" then return true end
  if value == 0 or value == "0" or value == "false" then return false end
  return nil
end

local function resolveTarget(definition)
  local target = configRef
  for _, pathKey in ipairs(definition.target or {}) do
    if type(target) ~= "table" then return nil end
    target = target[pathKey]
  end
  if type(target) ~= "table" then return nil end
  return target, definition.field or "lifetimeSeconds"
end

local function applyRuntimeValues()
  for key, definition in pairs(definitions) do
    local target, field = resolveTarget(definition)
    if target then
      target[field] = values[key]
    end
  end
  for key, definition in pairs(experimentalDefinitions) do
    definition.enabled = experimentalValues[key] == true
  end
end

local function ensureSettingsDirectory()
  if not FS or type(FS.directoryCreate) ~= "function" then return end
  pcall(function() FS:directoryCreate(SETTINGS_DIR, true) end)
end

local function writeSettings()
  local write = rawget(_G, "jsonWriteFile")
  if type(write) ~= "function" then return false end
  ensureSettingsDirectory()

  local output = { version = SETTINGS_VERSION, experimentalFeatures = {} }
  for key, value in pairs(values) do
    output[key] = value
  end
  for key, value in pairs(experimentalValues) do
    output.experimentalFeatures[key] = value
  end

  local ok, result = pcall(write, SETTINGS_FILE, output, true, nil, true)
  return ok and result ~= false and result ~= nil
end

local function publicState(success, saved, reason)
  local publicSettings = {}
  local publicMeta = {}
  local categories = (configRef and configRef.lifetimeCategories) or {}
  for key, definition in pairs(definitions) do
    local category = categories[definition.category] or {}
    publicSettings[key] = values[key]
    publicMeta[key] = {
      default = definition.default,
      min = definition.min,
      max = definition.max,
      step = definition.step,
      order = definition.order or 0,
      unit = definition.unit,
      label = definition.label or key,
      description = definition.description or "",
      category = definition.category or "other",
      categoryLabel = category.label or "Other",
      categoryOrder = category.order or 999,
    }
  end

  local publicExperimentalFeatures = {}
  local publicExperimentalMeta = {}
  for key, definition in pairs(experimentalDefinitions) do
    publicExperimentalFeatures[key] = experimentalValues[key]
    publicExperimentalMeta[key] = {
      default = definition.default == true,
      order = definition.order or 0,
      label = definition.label or key,
      description = definition.description or "",
    }
  end

  return {
    success = success == true,
    saved = saved == true,
    reason = reason or "",
    settings = publicSettings,
    meta = publicMeta,
    experimentalFeatures = publicExperimentalFeatures,
    experimentalFeatureMeta = publicExperimentalMeta,
    settingsRevision = settingsRevision,
  }
end

function M.init(cfg)
  configRef = cfg
  if loaded then
    applyRuntimeValues()
    return
  end

  configureDefinitions()

  local stored = nil
  local read = rawget(_G, "jsonReadFile")
  if type(read) == "function" then
    local ok, data = pcall(read, SETTINGS_FILE)
    if ok and type(data) == "table" then
      stored = data
    end
  end

  if stored then
    for key, definition in pairs(definitions) do
      values[key] = coerceSeconds(stored[key], definition) or definition.default
    end
    local storedExperimental = type(stored.experimentalFeatures) == "table" and stored.experimentalFeatures or {}
    for key, definition in pairs(experimentalDefinitions) do
      local coerced = coerceBoolean(storedExperimental[key])
      if coerced ~= nil then
        experimentalValues[key] = coerced
      else
        experimentalValues[key] = definition.default == true
      end
    end
  end

  loaded = true
  applyRuntimeValues()
end

function M.uiState()
  return publicState(true, true, "")
end

function M.uiSet(key, value, expectedRevision)
  local definition = definitions[key]
  local experimentalDefinition = experimentalDefinitions[key]
  if not definition and not experimentalDefinition then
    return publicState(false, false, "unknown_setting")
  end

  if expectedRevision ~= nil and tonumber(expectedRevision) ~= settingsRevision then
    return publicState(false, false, "settings_reset")
  end

  if experimentalDefinition then
    local coercedValue = coerceBoolean(value)
    if coercedValue == nil then
      return publicState(false, false, "invalid_value")
    end
    experimentalValues[key] = coercedValue
  else
    local coercedValue = coerceSeconds(value, definition)
    if not coercedValue then
      return publicState(false, false, "invalid_value")
    end
    values[key] = coercedValue
  end
  applyRuntimeValues()

  local saved = writeSettings()
  return publicState(true, saved, saved and "" or "save_failed")
end

function M.uiSetLifetimes(updates, expectedRevision)
  if tonumber(expectedRevision) ~= settingsRevision then
    return publicState(false, false, "settings_reset")
  end
  if type(updates) ~= "table" or next(updates) == nil then
    return publicState(false, false, "invalid_value")
  end

  local validated = {}
  for key, value in pairs(updates) do
    local definition = definitions[key]
    if not definition then return publicState(false, false, "unknown_setting") end
    local seconds = coerceSeconds(value, definition)
    if not seconds then return publicState(false, false, "invalid_value") end
    validated[key] = seconds
  end

  for key, seconds in pairs(validated) do
    values[key] = seconds
  end
  applyRuntimeValues()

  local saved = writeSettings()
  return publicState(true, saved, saved and "" or "save_failed")
end

function M.uiResetDefaults()
  settingsRevision = settingsRevision + 1
  for key, definition in pairs(definitions) do
    values[key] = tonumber(definition.default) or 0
  end
  for key, definition in pairs(experimentalDefinitions) do
    experimentalValues[key] = definition.default == true
  end
  applyRuntimeValues()

  local saved = writeSettings()
  return publicState(true, saved, saved and "" or "save_failed")
end

return M
