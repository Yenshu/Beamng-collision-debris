# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE
lua=LuaRuntime(unpack_returned_tuples=True)
code=open('lua/vehicle/extensions/auto/yenshu_collision_debris.lua').read()
harness=r'''
queued={}; logs={}
function log(level,tag,msg) table.insert(logs,tostring(msg)) end
currentVel=vec3(0,0,0)
obj={
 getID=function() return 42 end,
 getPosition=function() return vec3(10,20,1) end,
 getDirectionVector=function() return vec3(1,0,0) end,
 getDirectionVectorUpXYZ=function() return 0,0,1 end,
 getVelocity=function() return currentVel end,
 getVelocityXYZ=function() return currentVel.x,currentVel.y,currentVel.z end,
 getAbsNodePosition=function(self,id) return vec3(11,20,0.7) end,
 getNodePosition=function(self,id) return vec3(1,0,0) end,
 queueGameEngineLua=function(self,cmd) table.insert(queued,cmd) end,
}
engineState={radiatorDamage=0,coolantMass=12}
engineIntegrity=1
engine={getPartCondition=function(self,part)
 if part=='radiator' then return engineIntegrity,engineState end
 return 1
end}
powertrain={getDevicesByType=function(t) return {engine} end}
beamstate={getPartDamageData=function() return {} end}
damageTracker={registerDamageUpdateCallback=function(fn) end}
wheels={wheels={}}
v={data={nodes={{cid=7,engineGroup='radiator'}},beams={},wheels={}}}
v.data.beams[0]={id1=7,id2=7}
]]
'''
# oops accidental; construct carefully below
prelude=harness.split(']]')[0]
mod=lua.execute(BASE_LUA_PRELUDE + prelude+'\n'+code)
assert mod
print('loaded')
# call loaded
mod.onExtensionLoaded()
print('loadlogs',[lua.globals().logs[i] for i in range(1,len(lua.globals().logs)+1)])
# first scan baseline
mod.updateGFX(0.1)
print('baseline queued',len(lua.globals().queued))
# damage transition while moving
lua.globals().engineState.radiatorDamage=0.03
lua.globals().engineIntegrity=0.9
lua.globals().currentVel=lua.eval('vec3')(12,0,0)
mod.updateGFX(0.1)
q=[lua.globals().queued[i] for i in range(1,len(lua.globals().queued)+1)]
print('afterdamage queues',q)
assert any('onVehicleCoolantBreak' in x for x in q), 'no break queue'
# stop and advance 2.2 sec in .1 increments
lua.globals().currentVel=lua.eval('vec3')(0,0,0)
for i in range(22): mod.updateGFX(0.1)
q=[lua.globals().queued[i] for i in range(1,len(lua.globals().queued)+1)]
pools=[x for x in q if 'onVehicleCoolantPool(' in x]
print('pool queues',pools)
assert pools, 'no pool queue'
# grow 5 sec
for i in range(50): mod.updateGFX(0.1)
q=[lua.globals().queued[i] for i in range(1,len(lua.globals().queued)+1)]
pools=[x for x in q if 'onVehicleCoolantPool(' in x]
print('pool count after grow',len(pools),'last',pools[-1] if pools else None)
# movement stops new queues: count stable-ish (no new pool queues after .5)
before=len([x for x in [lua.globals().queued[i] for i in range(1,len(lua.globals().queued)+1)] if 'onVehicleCoolantPool(' in x])
lua.globals().currentVel=lua.eval('vec3')(2,0,0)
for i in range(10): mod.updateGFX(0.1)
after=len([x for x in [lua.globals().queued[i] for i in range(1,len(lua.globals().queued)+1)] if 'onVehicleCoolantPool(' in x])
print('move before/after',before,after)
stopq=[x for x in [lua.globals().queued[i] for i in range(1,len(lua.globals().queued)+1)] if 'onVehicleCoolantPoolStop(42)' in x]
print('stop queues',len(stopq))
assert stopq, 'no coolant pool stop queue'
assert after==before,'pool kept queueing while moving'
# stop again creates episode 2
lua.globals().currentVel=lua.eval('vec3')(0,0,0)
for i in range(23): mod.updateGFX(0.1)
q=[lua.globals().queued[i] for i in range(1,len(lua.globals().queued)+1)]
pools=[x for x in q if 'onVehicleCoolantPool(' in x]
print('episode2?',pools[-1] if pools else None)
assert ', 2,' in pools[-1] or '(42, 2,' in pools[-1], pools[-1]
print('logs tail')
ll=[lua.globals().logs[i] for i in range(1,len(lua.globals().logs)+1)]
for x in ll[-12:]: print(x)

# after the existing assertions, verify a later impact while already leaking splashes again
lua.globals().currentVel=lua.eval('vec3')(10,0,0)
# let the first-break splash cooldown expire
for i in range(21): mod.updateGFX(0.1)
before=len([lua.globals().queued[i] for i in range(1,len(lua.globals().queued)+1) if 'onVehicleCoolantBreak' in lua.globals().queued[i]])
mod.onBeamBroke(0,50000)
for i in range(3): mod.updateGFX(0.1)
q=[lua.globals().queued[i] for i in range(1,len(lua.globals().queued)+1)]
breaks=[x for x in q if 'onVehicleCoolantBreak' in x]
print('repeat crash breaks',len(breaks),breaks[-1] if breaks else None)
assert len(breaks)>=2,'no repeat coolant crash splash while radiator already broken'

mod.onReset()
assert 'onVehicleCoolantPoolStop(42, true)' in lua.globals().queued[len(lua.globals().queued)]

print('PASS')
