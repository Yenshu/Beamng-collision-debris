-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Shared access to stock node-collision events.
-- Stock Vehicle Lua does not forward onNodeCollision to extensions, so this
-- module chains it once and fans the event out without replacing stock logic.

local M = {}

local listeners = {}
local installation = nil
local dispatchEnabled = true

function M.registerListener(listener)
  if type(listener) ~= "function" then return false end
  listeners[#listeners + 1] = listener
  return true
end

function M.setEnabled(state)
  dispatchEnabled = state and true or false
end

function M.uninstall()
  if not installation then return end
  installation.active = false
  if onNodeCollision == installation.wrapper then
    onNodeCollision = installation.previous
  end
  installation = nil
end

function M.install()
  if installation and onNodeCollision == installation.wrapper then return end
  M.uninstall()
  local previous = onNodeCollision
  if type(previous) ~= "function" then return end

  local current = { active = true, previous = previous }
  current.wrapper = function(...)
    if current.active and dispatchEnabled then
      for i = 1, #listeners do
        pcall(listeners[i], ...)
      end
    end
    return previous(...)
  end
  installation = current
  onNodeCollision = current.wrapper
end

return M
