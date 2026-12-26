# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE
lua=LuaRuntime(unpack_returned_tuples=True)
code=open('lua/ge/extensions/yenshu/collision/debris/coolantDrips.lua').read()
prelude=r'''
function log() end
created={}
function createObject(t)
 local o={fields={},positions={},scalev=nil,deleted=false}
 function o:setField(a,b,v) self.fields[a]=v end
 function o:setPosRot(...) self.positions={...} end
 function o:registerObject(n) self.name=n end
 function o:setScale(v) self.scalev={v.x,v.y,v.z} end
 function o:updateInstanceRenderData() end
 function o:delete() self.deleted=true end
 table.insert(created,o)
 return o
end
scenetree={MissionGroup={addObject=function(self,o) end}}
be={getSurfaceHeightBelow=function(self,p) return 0 end}
castRayStatic=nil
'''
mod=lua.execute(BASE_LUA_PRELUDE + prelude+'\n'+code)
cfg={"poolSize":4,"gravity":-9.81,"groundOffset":.025,"hiddenPosition":{"x":0,"y":0,"z":-10000},"shape":"shape"}
assert mod.init(cfg)==4
pos=lua.eval('vec3')(1,2,.7)
mod.heartbeat(42,1,pos,.5)
# step until first spawn visible
spawned=False
for _ in range(30):
 mod.update(.02)
 created=lua.globals().created
 for i in range(1,len(created)+1):
  p=created[i].positions
  if p and abs((p[3] or -10000)+10000)>.1:
   spawned=True
print('spawned',spawned)
assert spawned
# keep heartbeating while stepping; droplet should eventually hit ground and hide again
for step in range(80):
 mod.heartbeat(42,1,pos,.5)
 mod.update(.02)
visible=False
created=lua.globals().created
for i in range(1,len(created)+1):
 p=created[i].positions
 if p and abs((p[3] or -10000)+10000)>.1: visible=True
print('visible_after_time',visible)
# stop heartbeats; after expiry there should be no visible active drop eventually
for step in range(120): mod.update(.02)
visible=False
for i in range(1,len(created)+1):
 p=created[i].positions
 if p and abs((p[3] or -10000)+10000)>.1: visible=True
print('visible_after_stop',visible)
assert not visible

hits=[]
lua.globals().recordHit=lambda vehId: hits.append(vehId)
mod.setDropHitHandler(lua.eval('function(vehId) recordHit(vehId) end'))
for vehId in (42,43):
 mod.heartbeat(vehId,1,lua.eval('vec3')(1,2,10),.5)
mod.update(.17)
mod.stopVehicle(42,True)
mod.stopVehicle(43)
for step in range(120): mod.update(.02)
assert hits==[43],hits
print('PASS')
