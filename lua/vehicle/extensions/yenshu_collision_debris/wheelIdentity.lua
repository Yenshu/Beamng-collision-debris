-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Wheel-corner naming and beam-to-wheel matching helpers for brake-fluid detection.

local M = {}

local util = require("vehicle/extensions/yenshu_collision_debris/util")

local WHEEL_CORNER_ALIASES = {
  fl = { "fl", "frontleft", "leftfront", "front_left", "left_front" },
  fr = { "fr", "frontright", "rightfront", "front_right", "right_front" },
  rl = { "rl", "rearleft", "leftrear", "rear_left", "left_rear" },
  rr = { "rr", "rearright", "rightrear", "rear_right", "right_rear" },
}
local WHEEL_PART_WORDS = { "wheel", "tire", "brake", "hub", "spindle", "suspension", "axle", "shaft" }

local function wheelCornerToken(text)
  text = string.lower(tostring(text or "")):gsub("[%-%s]+", "_")
  for corner, aliases in pairs(WHEEL_CORNER_ALIASES) do
    for _, alias in ipairs(aliases) do
      if text == alias or text:match("^" .. alias .. "_") or text:match("_" .. alias .. "$") or text:match("_" .. alias .. "_") then
        return corner
      end
      for _, word in ipairs(WHEEL_PART_WORDS) do
        if text == word .. alias or text:match("^" .. word .. alias .. "_") or text:match("_" .. word .. alias .. "$") or text:match("_" .. word .. alias .. "_") then
          return corner
        end
        if #text > #alias and text:sub(-#alias) == alias and string.find(text, word, 1, true) then
          return corner
        end
      end
    end
  end
  return nil
end

local function isWheelishPartName(text)
  text = string.lower(tostring(text or ""))
  for _, word in ipairs(WHEEL_PART_WORDS) do
    if string.find(text, word, 1, true) then return true end
  end
  return false
end

local function getWheelCorner(wheel, index)
  return wheelCornerToken(wheel.name) or wheelCornerToken(index)
end

local function nodeListContains(source, nodeId)
  if type(source) ~= "table" or nodeId == nil then return false end
  for key, value in pairs(source) do
    if util.nodeIdFromListEntry(key, value) == nodeId then return true end
  end
  return false
end

local function getWheelSource()
  if not wheels then return nil end
  return wheels.wheelRotators or wheels.wheels
end

local function beamWheelKey(beam)
  if type(beam) ~= "table" then return nil end
  local explicitId = beam.wheelID
  if type(explicitId) == "number" or type(explicitId) == "string" then
    return tostring(explicitId)
  end
  local source = getWheelSource()
  if type(source) ~= "table" then return nil end

  for index, wheel in pairs(source) do
    if type(wheel) == "table" then
      local touchesWheel = false
      for _, listName in ipairs({ "nodes", "treadNodes", "hubNodes", "wheelNodes" }) do
        if nodeListContains(wheel[listName], beam.id1) or nodeListContains(wheel[listName], beam.id2) then
          touchesWheel = true
          break
        end
      end
      if touchesWheel then
        return tostring(wheel.wheelID or wheel.cid or index)
      end
    end
  end
  return nil
end



M.getWheelCorner = getWheelCorner

M.isWheelishPartName = isWheelishPartName

M.wheelCornerToken = wheelCornerToken

M.getWheelSource = getWheelSource

M.getBeamWheelKey = beamWheelKey

return M
