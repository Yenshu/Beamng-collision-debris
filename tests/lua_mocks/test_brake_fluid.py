# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE
lua=LuaRuntime(unpack_returned_tuples=True)
prelude=r'''
queued={}
obj={
 getID=function() return 42 end,
 getAbsNodePosition=function(self,id) if id==1 then return vec3(1,2,0.3) else return vec3(1.2,2,0.3) end end,
 getNodePosition=function(self,id) return vec3(0,0,0) end,
 getPosition=function() return vec3(0,0,0) end,
 queueGameEngineLua=function(self,cmd) table.insert(queued,cmd) end,
}
beamstate={getPartDamageData=function() return {} end}
powertrain={getDevicesByType=function() return {} end}
wheels={wheels={}}
wheels.wheels[0]={name='wheelFL',node1=1,node2=2}
'''
lua.execute(BASE_LUA_PRELUDE + prelude)
brake=lua.eval('require("vehicle/extensions/yenshu_collision_debris/brakeFluid")')[0]
probe=lua.eval('({intensity=0.8,vel=vec3(2,0,0),wheelImpactDamage={}})')
snapshot=lua.eval('({powertrain={wheelaxleFL=true}})')
brake.scanAndQueue(probe,snapshot)
q=[lua.globals().queued[i] for i in range(1,len(lua.globals().queued)+1)]
print('first',q)
assert len(q)==1 and 'onVehicleBrakeFluid' in q[0]
brake.scanAndQueue(probe,snapshot)
assert len(lua.globals().queued)==1,'same damage queued twice'
brake.reset()
brake.scanAndQueue(probe,snapshot)
assert len(lua.globals().queued)==2,'reset did not rearm wheel leak'
key=brake.getBeamWheelKey(lua.eval('({id1=1,id2=2,wheelID=9})'))
assert key=='9',key
print('PASS')
