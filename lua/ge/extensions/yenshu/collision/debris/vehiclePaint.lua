-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Vehicle paint color discovery and tolerant BeamNG color parsing.

local M = {}

local geUtils = require("ge/extensions/yenshu/collision/debris/geUtils")
local clampUnitRange = geUtils.clampUnitRange

local function readColorComponent(value, key1, key2)
  for _, key in ipairs({ key1, key2 }) do
    local ok, component = pcall(function() return value[key] end)
    if ok and type(component) == "number" then
      return component
    end
  end
  return nil
end

local function parseColorValue(value)
  if not value then return nil end

  local r = readColorComponent(value, "r", "x")
  local g = readColorComponent(value, "g", "y")
  local b = readColorComponent(value, "b", "z")
  if type(value) == "table" then
    r = r or value[1]
    g = g or value[2]
    b = b or value[3]
  end
  if type(r) == "number" and type(g) == "number" and type(b) == "number" then
    return { r = clampUnitRange(r), g = clampUnitRange(g), b = clampUnitRange(b) }
  end

  local numbers = {}
  for numberText in tostring(value):gmatch("[-+]?%d*%.?%d+") do
    numbers[#numbers + 1] = tonumber(numberText)
    if #numbers >= 3 then break end
  end
  if #numbers >= 3 then
    local scale = math.max(numbers[1], numbers[2], numbers[3]) > 1 and 255 or 1
    return {
      r = clampUnitRange(numbers[1] / scale),
      g = clampUnitRange(numbers[2] / scale),
      b = clampUnitRange(numbers[3] / scale),
    }
  end
  return nil
end

function M.getVehiclePaintColor(vehId)
  local fallback = { r = 0.62, g = 0.62, b = 0.62 }
  if not getObjectByID then return fallback end
  local veh = getObjectByID(vehId)
  if not veh then return fallback end

  local color = parseColorValue(veh.color)
    or parseColorValue(veh.colorPalette0)
    or parseColorValue(veh.colorPalette1)
  return color or fallback
end

return M
