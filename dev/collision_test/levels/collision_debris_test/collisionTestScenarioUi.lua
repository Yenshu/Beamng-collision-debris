-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

local M = {}

local UI_APP_NAME = "collisionDebrisScenario"
local MAX_ATTEMPTS = 5

local UI_PLACEMENT = {
  position = "absolute",
  right = "10px",
  top = "50%",
  marginTop = "-88px",
  width = "270px",
  height = "176px",
}

local state = {
  timer = 0,
  attempts = 0,
  done = false,
}

local function scenarioAppIndex(layout)
  for index, app in ipairs(layout and layout.apps or {}) do
    if app.appName == UI_APP_NAME then return index end
  end
  return nil
end

local function ensureScenarioUiApp()
  if state.done then return true end
  if extensions and extensions.load and not rawget(_G, "ui_appLayouts") then
    pcall(extensions.load, "ui_appLayouts")
  end
  local layouts = rawget(_G, "ui_appLayouts")
  if not (layouts and layouts.getCurrentLayout and layouts.addApp) then return false end

  local layout = layouts.getCurrentLayout()
  if not (layout and layout.filename) then return false end
  local appIndex = scenarioAppIndex(layout)
  if appIndex then
    if layouts.applyPlacementPatch then
      pcall(layouts.applyPlacementPatch, layout.filename, appIndex - 1, UI_PLACEMENT)
    end
    if layouts.setCurrentLayout then
      pcall(layouts.setCurrentLayout, layout.filename)
    end
    state.done = true
    return true
  end

  local ok, added = pcall(layouts.addApp, layout.filename, UI_APP_NAME, UI_PLACEMENT)
  if ok and added then
    if layouts.setCurrentLayout then
      pcall(layouts.setCurrentLayout, layout.filename)
    end
    state.done = true
    return true
  end
  return false
end

function M.update(dt)
  if state.done then return end
  state.timer = state.timer + dt
  if state.timer < 1 then return end
  state.timer = 0
  state.attempts = state.attempts + 1
  if ensureScenarioUiApp() then return end
  if state.attempts >= MAX_ATTEMPTS then
    state.done = true
  end
end

function M.reset()
  state.timer = 0
  state.attempts = 0
  state.done = false
end

return M
