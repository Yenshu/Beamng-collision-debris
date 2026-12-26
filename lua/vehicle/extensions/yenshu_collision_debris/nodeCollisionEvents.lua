-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Shared access to stock node-collision events.
-- Stock Vehicle Lua does not forward onNodeCollision to extensions, so this
-- module chains it once and fans the event out without replacing stock logic.

local M = {}

local listeners = {}
local originalOnNodeCollision = nil
local wrappedOnNodeCollision = nil
local dispatchEnabled = true

function M.registerListener(listener)
  if type(listener) ~= "function" then return false end
  listeners[#listeners + 1] = listener
  return true
end

function M.setEnabled(state)
  dispatchEnabled = state and true or false
end

function M.install()
  if wrappedOnNodeCollision and onNodeCollision == wrappedOnNodeCollision then return end
  if type(onNodeCollision) ~= "function" then return end

  originalOnNodeCollision = onNodeCollision
  wrappedOnNodeCollision = function(...)
    if dispatchEnabled then
      for i = 1, #listeners do
        pcall(listeners[i], ...)
      end
    end
    return originalOnNodeCollision(...)
  end
  onNodeCollision = wrappedOnNodeCollision
end

return M
