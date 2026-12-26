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
function qmt:setFromEuler(x,y,z) end
function qmt:setMul2(a,b) end
function qmt:normalize() end
function qmt:set(x,y,z,w) if type(x)=='table' then self.x,self.y,self.z,self.w=x.x,x.y,x.z,x.w else self.x,self.y,self.z,self.w=x,y,z,w end end
function log() end
created={}
function createObject(t)
 local o={scale=nil,posrot=nil,fields={},deleted=false}
 function o:setField(a,b,v) self.fields[a]=v end
 function o:setPosRot(...) self.posrot={...} end
 function o:registerObject(n) self.name=n end
 function o:delete() self.deleted=true end
 function o:updateInstanceRenderData() self.updated=true end
 table.insert(created,o)
 return o
end
scenetree={MissionGroup={addObject=function(self,o) end}}
be={getSurfaceHeightBelow=function(self,p) return 0 end}
castRayStatic=nil
'''
lua.execute(BASE_LUA_PRELUDE + prelude)
def one(x): return x[0] if isinstance(x, tuple) else x
config=one(lua.execute('return require("ge/extensions/yenshu/collision/debris/config")'))
mod=one(lua.execute('return require("ge/extensions/yenshu/collision/debris/debrisPool")'))
emitters=one(lua.execute('return require("ge/extensions/yenshu/collision/debris/debrisEmitters")'))
state=one(lua.execute('return require("ge/extensions/yenshu/collision/debris/debrisState")'))
counts=mod.init(config.debris)
print('init counts',counts)
assert list(counts)==[56,12,220,48],counts
shape_presence=lua.eval('''(function(s)
 local found={metal=false,plastic=false,scrap=false}
 for _,e in ipairs(s.mediumPool) do
  local shape=e.obj and e.obj.fields and e.obj.fields.shapeName or ''
  if shape:find('shard_metal') then found.metal=true end
  if shape:find('shard_plastic') then found.plastic=true end
  if shape:find('chunk_scrap') then found.scrap=true end
 end
 return found
end)''')(state)
print('medium merged shard shapes',shape_presence.metal,shape_presence.plastic,shape_presence.scrap)
assert shape_presence.metal is True and shape_presence.plastic is True and shape_presence.scrap is True,shape_presence
assert lua.eval('function(s) return s.normalPool == nil and s.nextNormal == nil end')(state) is True
v=lua.eval('vec3')
impact=v(1,2,0.2); vel=v(4,1,2)
res=mod.spawnBurst(impact,vel,1.0,lua.eval("{r=0.5,g=0.2,b=0.1}"))
print('burst',res)
assert res[0] > 0 and res[2] > 0 and res[3] > 0
forward_scale=1/(4*4+1*1)**0.5
scatter=lua.eval('''(function(s,ix,iy,fx,fy)
 local count=0
 local alongSum=0
 local maxLateral=0
 local paint=0
 local tinted=0
 for _,e in ipairs(s.smallPool) do
  if e.active then
   count=count+1
   local dx=e.pos.x-ix
   local dy=e.pos.y-iy
   alongSum=alongSum+dx*fx+dy*fy
   local lateral=math.abs(dx*(-fy)+dy*fx)
   if lateral>maxLateral then maxLateral=lateral end
   if e.paintTinted then
    paint=paint+1
    if e.obj and e.obj.fields.instanceColor then tinted=tinted+1 end
   end
  end
 end
 return {count=count,meanAlong=alongSum/math.max(count,1),maxLateral=maxLateral,paint=paint,tinted=tinted}
end)''')(state,1,2,4*forward_scale,1*forward_scale)
print('small scatter',scatter.count,scatter.meanAlong,scatter.maxLateral,scatter.paint,scatter.tinted)
assert scatter.count == res[2],scatter
assert scatter.meanAlong > 0.7,scatter
assert scatter.maxLateral <= 0.86,scatter
assert scatter.paint > 0 and scatter.tinted == scatter.paint,scatter
moving=lua.eval('(function(s) local n=0; for e in pairs(s.activeMoving) do n=n+1 end; return n end)')(state)
print('moving',moving)
assert moving > 0
mod.update(0.016)
lifetime_result=lua.eval('''(function(s,mod)
 local e=nil
 for candidate in pairs(s.timedEntries) do
  if candidate.lifetimeSource==s.cfg.medium then e=candidate break end
 end
 if not e then return {missing=true} end
 local base=e.lifetime
 local usesMediumSource=(e.lifetimeSource==s.cfg.medium)
 e.age=base*0.75
 mod.update(0.01)
 local before=e.active
 s.cfg.medium.lifetimeSeconds=base*0.5
 mod.update(0.01)
 return {before=before,after=e.active,base=base,usesMediumSource=usesMediumSource}
end)''')(state,mod)
print('medium lifetime override',lifetime_result.before,lifetime_result.after,lifetime_result.base,lifetime_result.usesMediumSource)
assert lifetime_result.before is True and lifetime_result.after is False and lifetime_result.usesMediumSource is True,lifetime_result
mod.clear()
config.debris.smallScatter.lifetimeSeconds=600.0
assert emitters.scatterSmallBits(impact,vel,1.0,lua.eval("{r=0.5,g=0.2,b=0.1}")) > 0
small_lifetime_result=lua.eval('''(function(s,mod)
 local e=nil
 for candidate in pairs(s.timedEntries) do
  if candidate.lifetimeSource==s.cfg.smallScatter then e=candidate break end
 end
 if not e then return {missing=true} end
 local base=e.lifetime
 e.age=base*0.75
 mod.update(0.01)
 local before=e.active
 s.cfg.smallScatter.lifetimeSeconds=base*0.5
 mod.update(0.01)
 return {before=before,after=e.active,base=base}
end)''')(state,mod)
print('small scatter lifetime override',small_lifetime_result.before,small_lifetime_result.after,small_lifetime_result.base)
assert small_lifetime_result.before is True and small_lifetime_result.after is False and small_lifetime_result.base == 600.0,small_lifetime_result
config.debris.glass.lifetimeSeconds=600.0
wcount=mod.spawnGlassBurst(impact,vel,1.0,'window')
lcount=mod.spawnGlassBurst(impact,vel,1.0,'light')
print('glass counts',wcount,lcount)
assert wcount == 12, wcount
assert lcount == 6, lcount
glass_lifetime_result=lua.eval('''(function(s,mod)
 local e=nil
 for candidate in pairs(s.timedEntries) do
  if candidate.lifetimeSource==s.cfg.glass then e=candidate break end
 end
 if not e then return {missing=true} end
 local base=e.lifetime
 e.age=base*0.75
 mod.update(0.01)
 local before=e.active
 s.cfg.glass.lifetimeSeconds=base*0.5
 mod.update(0.01)
 return {before=before,after=e.active,base=base}
end)''')(state,mod)
print('glass lifetime override',glass_lifetime_result.before,glass_lifetime_result.after,glass_lifetime_result.base)
assert glass_lifetime_result.before is True and glass_lifetime_result.after is False and glass_lifetime_result.base == 600.0,glass_lifetime_result
mod.clear()
moving=lua.eval('(function(s) local n=0; for e in pairs(s.activeMoving) do n=n+1 end; return n end)')(state)
assert moving == 0
lua.execute('math.randomseed(1)')
lowCount=emitters.scatterSmallBits(impact,vel,0.2,lua.eval("{r=0.5,g=0.2,b=0.1}"))
lowMetal=lua.eval('''(function(s)
 local count=0
 local metal=0
 for _,e in ipairs(s.smallPool) do
  if e.active then
   count=count+1
   if e.debrisKind=='metal' then metal=metal+1 end
  end
 end
 return {count=count,metal=metal}
end)''')(state)
print('low-impact scatter metal',lowCount,lowMetal.count,lowMetal.metal)
assert lowCount == 17,lowCount
assert lowMetal.count == lowCount,lowMetal
assert lowMetal.metal <= 2,lowMetal
mod.destroy()
assert mod.spawnGlassBurst(impact,vel,1.0,'window') == 0
print('PASS')
