# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from pathlib import Path

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE
lua=LuaRuntime(unpack_returned_tuples=True)
prelude=r'''
particles={}; queued={}
obj={
 getID=function() return 42 end,
 getPosition=function() return vec3(10,20,1) end,
 getVelocity=function() return vec3(3,0,0) end,
 getNodeVelocityVector=function(self,id) return vec3(3,0,0) end,
 getAbsNodePosition=function(self,id) if id==1 then return vec3(1,2,3) else return vec3(2,2,3) end end,
 addParticle=function(self,center,dir,vel,ptype,width,count) table.insert(particles,{center.x,center.y,center.z,ptype,width,count}) end,
 queueGameEngineLua=function(self,cmd) table.insert(queued,cmd) end,
}
v={data={beams={}}}
v.data.beams[7]={id1=1,id2=2,deformGroup='doorglass_RR_break'}
'''
lua.execute(BASE_LUA_PRELUDE + prelude)
glass=lua.eval('require("vehicle/extensions/yenshuCollisionDebris/glass")')[0]
glass.processBeamBreak(7,True)
particles=list(lua.globals().particles.values()) if hasattr(lua.globals().particles,'values') else [lua.globals().particles[i] for i in range(1,len(lua.globals().particles)+1)]
queued=[lua.globals().queued[i] for i in range(1,len(lua.globals().queued)+1)]
print('particles',particles)
print('queued',queued)
assert len(particles)==1 and len(queued)==1
row=particles[0]
vals=[row[i] for i in range(1,7)]
assert vals[:3]==[1.5,2,3] and vals[3]==39 and vals[4]==0.35 and vals[5]==8
glass.processBeamBreak(7,True)
assert len(lua.globals().particles)==1,'duplicate glass trigger'
glass.reset()
glass.processBeamBreak(7,True)
assert len(lua.globals().particles)==2,'reset did not rearm glass group'
glass.processBeamBreak(7,False)
assert len(lua.globals().particles)==2,'disabled glass still triggered'

auto_source = Path('lua/vehicle/extensions/auto/yenshuCollisionDebris.lua').read_text()
broke_body = auto_source.split('local function onBeamBroke', 1)[1].split('local function onBeamDeformed', 1)[0]
deformed_body = auto_source.split('local function onBeamDeformed', 1)[1].split('local function updateGFX', 1)[0]
assert 'glass.processBeamBreak' in broke_body
assert 'glass.' not in deformed_body, 'deformed laminated glass must not emit physical glass debris'
print('PASS')
