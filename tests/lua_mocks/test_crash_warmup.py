# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE
lua=LuaRuntime(unpack_returned_tuples=True)
prelude=r'''
local qmt={}
qmt.__index=qmt
function quat(x,y,z,w) return setmetatable({x=x or 0,y=y or 0,z=z or 0,w=w or 1},qmt) end
function quatFromEuler(x,y,z) return quat(0,0,0,1) end
function qmt.__mul(a,b) return quat(0,0,0,1) end
function qmt:normalized() return self end
function log() end
function ColorF(r,g,b,a) return {r=r,g=g,b=b,a=a} end
Engine={Render={DynamicDecalMgr={addDecals=function() end}}}
created={}
registry={}
function createObject(t)
 local o={type=t,scale=nil,posrot=nil,fields={},deleted=false,hidden=false}
 function o:setField(a,b,v) self.fields[a]=v end
 function o:setPosRot(...) self.posrot={...} end
 function o:registerObject(n) self.name=n; registry[n]=self end
 function o:delete() self.deleted=true end
 function o:updateInstanceRenderData() self.updated=true end
 function o:setScale(v) self.scale={v.x,v.y,v.z} end
 function o:setHidden(h) self.hidden=h and true or false end
 table.insert(created,o)
 return o
end
scenetree={
 MissionGroup={addObject=function(self,o) end},
 findObject=function(name) return registry[name] end,
}
be={
 getSurfaceHeightBelow=function(self,p) return 0 end,
 getObjectByID=function(self,id) return nil end,
}
castRayStatic=nil
local paintComponents={x=1,y=0.75,z=0,w=1}
local point4fStyleColor=setmetatable({}, {__index=function(_, key)
 if key == 'r' or key == 'g' or key == 'b' then error('unsupported color component') end
 return paintComponents[key]
end})
function getObjectByID(id)
 if id == 1 then return {color=point4fStyleColor} end
 return nil
end
'''
lua.execute(BASE_LUA_PRELUDE + prelude)
mod=lua.execute(open('lua/ge/extensions/yenshuCollisionDebris.lua').read())
if isinstance(mod,tuple): mod=mod[0]
mod.onClientPostStartMission('/levels/test')
mod.onVehicleRoofSlide(1,2, 0,0,0.45,1,0,0.45,0.5,0.8,-1,-1, 0,1,0.45,1,1,0.45,0.5,0.8,-1,-1)
stats=mod.getStats()
print('roof batch validation before opt-in',stats.activeRoofTrackSegments)
assert stats.activeRoofTrackSegments==0,stats.activeRoofTrackSegments
lua.execute('require("ge/extensions/yenshuCollisionDebris/config").experimentalFeatures.roofSlideTracks.enabled=true')
mod.onVehicleRoofSlide(1,2, 0,0,0.45,1,0,0.45,0.5,0.8,-1,-1, 0,1,0.45,1,1,0.45,0.5,0.8,-1,-1)
stats=mod.getStats()
print('roof batch validation after opt-in',stats.activeRoofTrackSegments)
assert stats.activeRoofTrackSegments==2,stats.activeRoofTrackSegments
created=lua.globals().created
counts={'TSStatic':0,'Material':0}
hidden=0
for i in range(1,len(created)+1):
 o=created[i]
 if o.type in counts: counts[o.type]+=1
 if o.type=='TSStatic' and o.hidden: hidden+=1
print('created after mission load',counts,'hidden TSStatic',hidden)
assert counts['TSStatic']==458,counts
assert counts['Material']==30,counts
assert hidden==458,hidden
before=len(created)
mod.onVehicleImpact(1,0,0,0.5,1,0,0,0.9,2)
after=len(created)
visible=0
for i in range(1,len(created)+1):
 o=created[i]
 if o.type=='TSStatic' and not o.hidden and not o.deleted: visible+=1
print('creation delta on first impact',after-before,'visible after impact',visible)
assert after==before
assert visible>0
yellowTintCount=0
for i in range(1,len(created)+1):
 o=created[i]
 tint=getattr(o.fields,'instanceColor',None)
 if tint and tint.startswith('1.000 0.750 0.000'):
  yellowTintCount+=1
print('yellow tinted objects',yellowTintCount)
assert yellowTintCount>0,'vehicle Point4F-style x/y/z paint color was not applied'
mod.onClientEndMission('/levels/test')
deleted=sum(1 for i in range(1,len(created)+1) if created[i].type=='TSStatic' and created[i].deleted)
print('deleted TSStatic',deleted)
assert deleted==458,deleted
print('PASS')
