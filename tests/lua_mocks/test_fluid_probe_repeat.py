# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE
lua=LuaRuntime(unpack_returned_tuples=True)
prelude=r'''
queued={}
nodePositions={[11]=vec3(1,2,3)}
obj={
 getID=function() return 42 end,
 getPosition=function() return vec3(0,0,0) end,
 getVelocityXYZ=function() return 0,0,0 end,
 getDirectionVectorUpXYZ=function() return 0,0,1 end,
 getAbsNodePosition=function(self,id) return nodePositions[id] end,
 queueGameEngineLua=function(self,cmd) table.insert(queued,cmd) end,
}
beamstate={getPartDamageData=function() return {} end}
engine={engineBlockNodes={[11]=true},engineNodeID=11,getPartCondition=function(self,part) if part then return 1,{} end return 0.4 end}
powertrain={getDevicesByType=function(t) if t=='combustionEngine' then return {engine} end return {} end}
wheels={wheels={}}
'''
lua.execute(BASE_LUA_PRELUDE + prelude)
probe=lua.eval('require("vehicle/extensions/yenshuCollisionDebris/fluidProbe")')[0]
pos=lua.eval('vec3')(1,2,3)
vel=lua.eval('vec3')(4,0,0)
wheelDamage=lua.eval('({})')

def fluid_count():
    return sum(1 for i in range(1,len(lua.globals().queued)+1) if 'onVehicleFluidDamage' in lua.globals().queued[i])

probe.handleImpact(pos,vel,0.8,wheelDamage)
probe.update(0.45,lua.eval('({})'))
assert fluid_count()==1,'initial engine damage did not emit oil'
for _ in range(4):
    probe.update(0.35,lua.eval('({})'))
assert fluid_count()==1,'unchanged damage repeated inside one probe'
probe.handleImpact(pos,vel,0.8,wheelDamage)
probe.update(0.45,lua.eval('({})'))
assert fluid_count()==1,'unchanged damage emitted oil again in a new probe'
vehicle=lua.eval('require("vehicle/extensions/auto/yenshuCollisionDebris")')[0]
vehicle.setEnabled(False)
vehicle.setEnabled(True)
probe.handleImpact(pos,vel,0.8,wheelDamage)
probe.update(0.45,lua.eval('({})'))
assert fluid_count()==1,'unchanged damage emitted oil again after mod re-enable'
lua.execute('engine.getPartCondition=function(self,part) if part then return 1,{} end return 0.2 end')
probe.handleImpact(pos,vel,0.8,wheelDamage)
probe.update(0.45,lua.eval('({})'))
assert fluid_count()==2,'increased engine damage did not emit updated oil evidence'
print('PASS')
