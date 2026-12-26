-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Shared mutable state for the debris object pools. Kept narrow so object
-- lifecycle, emission, physics, and public burst composition can be separated
-- without duplicating ring-buffer state.

local M = {
  mediumPool = {},
  largePool = {},
  smallPool = {},
  glassPool = {},
  activeMoving = {},
  timedEntries = {},
  nextMedium = 1,
  nextLarge = 1,
  nextSmall = 1,
  nextGlass = 1,
  initialized = false,
  cfg = nil,
}

return M
