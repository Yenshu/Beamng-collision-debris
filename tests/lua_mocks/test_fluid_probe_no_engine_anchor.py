# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE
lua=LuaRuntime(unpack_returned_tuples=True)
prelude=r'''
queued={}
obj={
 getID=function() return 42 end,
 getPosition=function() return vec3(50,50,2) end,
 queueGameEngineLua=function(self,cmd) table.insert(queued,cmd) end,
}
beamstate={getPartDamageData=function() return {} end}
engine={getPartCondition=function(self,part) if part then return 1,{} end return 0.4 end}
powertrain={getDevicesByType=function(t) if t=='combustionEngine' then return {engine} end return {} end}
wheels={wheels={}}
'''
lua.execute(BASE_LUA_PRELUDE+prelude)
probe=lua.eval('require("vehicle/extensions/yenshu_collision_debris/fluidProbe")')[0]
pos=lua.eval('vec3')(10,20,3)
vel=lua.eval('vec3')(0,0,0)
probe.handleImpact(pos,vel,0.8,lua.eval('({})'))
probe.update(0.45,lua.eval('({})'))
q=[lua.globals().queued[i] for i in range(1,len(lua.globals().queued)+1)]
fluids=[x for x in q if 'onVehicleFluidDamage' in x]
assert len(fluids)==1,fluids
expected_tail=', 10.000, 20.000, 3.000, 10.000, 20.000, 3.000, 10.000, 20.000, 3.000) end'
assert fluids[0].endswith(expected_tail),fluids[0]
print('PASS')
