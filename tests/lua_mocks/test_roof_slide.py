# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE
lua=LuaRuntime(unpack_returned_tuples=True)
prelude=r'''
queued={}
scanCount=0
collisionOriginalCalls=0
particlefilter={particleData={id1=0,pos=0,materialID1=0,materialID2=0}}
function onNodeCollision(...) collisionOriginalCalls=collisionOriginalCalls+1 end
obj={
 getID=function() return 42 end,
 getDirectionVectorUpXYZ=function() return 0,0,-1 end,
 getPosition=function() return vec3(0,0,0.45) end,
 getVelocityXYZ=function() return 5,0,0 end,
 getSimTime=function() return 10 end,
 getNodePosition=function(self,id)
   if id==10 then return vec3(scanCount*0.25,0.6,0) end
   if id==11 then return vec3(scanCount*0.25,-0.6,0) end
   return vec3(0,0,-0.5)
 end,
 castRayStatic=function(self,pos,dir,dist) scanCount=scanCount+1; return pos.z-0.4 end,
 queueGameEngineLua=function(self,cmd) table.insert(queued,cmd) end,
}
wheels={wheels={}}
v={data={nodes={},wheels={}}}
v.data.nodes[1]={cid=1,pos=vec3(0,0,0.2)}
v.data.nodes[10]={cid=10,pos=vec3(0.6,0,1.4),name='rf1l'}
v.data.nodes[11]={cid=11,pos=vec3(-0.6,0,1.4),name='rf1r'}
'''
lua.execute(BASE_LUA_PRELUDE + prelude)
mod=lua.eval('require("vehicle/extensions/yenshuCollisionDebris/roofSlide")')[0]
collision_events=lua.eval('require("vehicle/extensions/yenshuCollisionDebris/nodeCollisionEvents")')
collision_events = collision_events[0] if isinstance(collision_events, tuple) else collision_events
collision_events.install()
mod.update(0.1)
assert lua.globals().scanCount == 0, 'experimental roof-slide scanning was enabled by default'
mod.setEnabled(True)
mod.update(0.1)
assert not any('onVehicleRoofSlide' in lua.globals().queued[i] for i in range(1,len(lua.globals().queued)+1)),'first contact should establish lane without segment'
class ExternalVec:
    def __init__(self, x, y, z):
        self.x=x; self.y=y; self.z=z
lua.globals().externalPos=ExternalVec(0.5,0.6,0.45)
lua.execute('onNodeCollision(10, externalPos, nil,nil,nil,nil,nil,0,0,0,2,15)')
assert lua.globals().collisionOriginalCalls==1,'collision wrapper did not call the stock handler'
mod.update(0.1)
allq=[lua.globals().queued[i] for i in range(1,len(lua.globals().queued)+1)]
q=[x for x in allq if 'onVehicleRoofSlide' in x]
print(q)
assert len(q)==1,'expected one batched roof-slide event'
assert '(42, 2,' in q[0],'expected both roof lanes in one batch'
assert all('onVehicleRoofSlide' in x for x in q)
assert '0.540, 2, 15,' in q[0],q[0]
assert '0.540, -1, -1' in q[0],q[0]
# upright vehicle must not scan/emit more
lua.execute('obj.getDirectionVectorUpXYZ=function() return 0,0,1 end')
mod.update(0.1)
assert len([x for x in [lua.globals().queued[i] for i in range(1,len(lua.globals().queued)+1)] if 'onVehicleRoofSlide' in x])==1,'upright vehicle emitted roof segment'
# inverted again; lane continuity persists while contact remains
lua.execute('obj.getDirectionVectorUpXYZ=function() return 0,0,-1 end')
mod.update(0.1)
assert len([x for x in [lua.globals().queued[i] for i in range(1,len(lua.globals().queued)+1)] if 'onVehicleRoofSlide' in x])==1,'reset upright lane should not connect across the interruption'
mod.update(0.1)
assert len([x for x in [lua.globals().queued[i] for i in range(1,len(lua.globals().queued)+1)] if 'onVehicleRoofSlide' in x])==2,'lane continuity did not resume correctly'
mod.setEnabled(False)
scan_count = lua.globals().scanCount
mod.update(0.1)
assert lua.globals().scanCount == scan_count, 'disabled experimental roof-slide feature kept scanning'
mod.resetAll()
print('PASS')
