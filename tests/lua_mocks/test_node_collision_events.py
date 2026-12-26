# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE

lua = LuaRuntime()
lua.execute(BASE_LUA_PRELUDE + r'''
local vehicle = require("vehicle/extensions/auto/yenshu_collision_debris")
local events = require("vehicle/extensions/yenshu_collision_debris/nodeCollisionEvents")
local heard = 0
local function stock(value)
  return value + 1
end
onNodeCollision = stock
events.registerListener(function(value) heard = heard + value end)
vehicle.onExtensionLoaded()
events.install()
assert(onNodeCollision(2) == 3 and heard == 2)
vehicle.onExtensionUnloaded()
assert(onNodeCollision == stock)

vehicle.onExtensionLoaded()
local previous = onNodeCollision
local function otherMod(value)
  return previous(value) + 2
end
onNodeCollision = otherMod
vehicle.onExtensionLoaded()
debug.sethook(function() error("wrapper recursion") end, "", 10000)
assert(onNodeCollision(3) == 6 and heard == 5)
vehicle.onExtensionUnloaded()
assert(onNodeCollision == otherMod and onNodeCollision(3) == 6 and heard == 5)

vehicle.onExtensionLoaded()
local latest = onNodeCollision
local function newerMod(value)
  return latest(value) + 4
end
onNodeCollision = newerMod
vehicle.onExtensionUnloaded()
assert(onNodeCollision == newerMod and onNodeCollision(3) == 10 and heard == 5)
debug.sethook()

onNodeCollision = nil
events.install()
events.uninstall()
assert(onNodeCollision == nil)
''')
print('PASS')
