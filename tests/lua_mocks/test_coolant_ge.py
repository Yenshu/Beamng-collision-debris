# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE
lua=LuaRuntime(unpack_returned_tuples=True)
code=open('lua/ge/extensions/yenshu/collision/debris/groundDecals.lua').read()
prelude=r'''
function quatFromEuler(x,y,z) return {x=0,y=0,z=0,w=1} end
function log() end
created={}
function createObject(t)
 local o={scale=nil,posrot=nil,fields={}}
 function o:setField(a,b,v) self.fields[a]=v end
 function o:setPosRot(...) self.posrot={...} end
 function o:registerObject(n) self.name=n end
 function o:setScale(v) self.scale={v.x,v.y,v.z} end
 table.insert(created,o)
 return o
end
scenetree={MissionGroup={addObject=function(self,o) end}}
be={getSurfaceHeightBelow=function(self,p) return 0 end}
castRayStatic=nil
'''
mod=lua.execute(BASE_LUA_PRELUDE + prelude+'\n'+code)
assert mod
cfg={
 "maxActive":30,"microDebrisMinDistance":.1,"impactDamageMinDistance":.05,"impactScatterRadius":1,"lifetimeSeconds":180,"scratchLifetimeSeconds":75,"scratchMinDistance":.4,"fluidClusterMinDistance":.05,
 "poolSizes":{"oil_a":1,"oil_b":1,"oil_c":1,"oil_d":1,"oil_medium":1,"coolant_pool":2,"coolant_a":2,"coolant_b":2,"coolant_c":2,"coolant_d":2,"coolant_e":2,"coolant_medium":2,"brake":1,"micro_debris":1,"impact_chipped":1,"impact_crushed":1,"impact_spall":1,"scratch_a":1,"scratch_b":1,"scratch_c":1},
 "minRadius":1,"maxRadius":2,"groundOffset":.025,"hiddenPosition":{"x":0,"y":0,"z":-10000},
 "shapes":{"oil_a":"a","oil_b":"b","oil_c":"c","oil_d":"d","oil_medium":"om","coolant_pool":"cp","coolant_a":"ca","coolant_b":"cb","coolant_c":"cc","coolant_d":"cd","coolant_e":"ce","coolant_medium":"cm","brake":"br","micro_debris":"md","impact_chipped":"ic","impact_crushed":"iru","impact_spall":"is","scratch_a":"sa","scratch_b":"sb","scratch_c":"sc"}
}
print('init count',mod.init(cfg))
v=lua.eval('vec3')(0,0,0)
pos=lua.eval('vec3')(11,20,.7)
medium=mod.addCoolantImpactDecal(lua.eval('vec3')(5,20,.7),v,.5)
print('medium',medium)
assert medium[0]
assert medium[1].startswith('coolant_x3('),medium
assert 'coolant_medium' in medium[1],medium
impact=mod.addCoolantImpactDecal(pos,v,.8)
print('impact',impact)
assert impact[0]
assert impact[1].startswith('coolant_x1('),impact
assert 'coolant_d' in impact[1] and 'coolant_e' not in impact[1],impact
assert impact[2] > 1.19,impact
severe=mod.addCoolantImpactDecal(lua.eval('vec3')(17,20,.7),v,.9)
print('severe',severe)
assert severe[0]
assert severe[1].startswith('coolant_x1('),severe
assert 'coolant_e' in severe[1] and 'coolant_d' not in severe[1],severe
pool1=mod.addCoolantPoolDrop(42,1,pos,.5)
print('pool1',pool1)
assert pool1[0] and pool1[1]=='coolant_pool' and abs(pool1[2]-.31)<1e-4
pool2=mod.addCoolantPoolDrop(42,1,pos,.5)
print('pool update',pool2)
assert pool2[0] and pool2[2] > pool1[2], 'same-episode droplet should grow the existing pool'
pool3=mod.addCoolantPoolDrop(42,2,pos,.5)
print('pool ep2',pool3)
assert pool3[0] and abs(pool3[2]-.31)<1e-4, 'new episode should start a new base-size pool'

other_pos=lua.eval('vec3')(80,20,.7)
mod.addCoolantPoolDrop(43,1,lua.eval('vec3')(70,20,.7),.5)
mod.addCoolantPoolDrop(44,1,other_pos,.5)
after_recycle=mod.addCoolantPoolDrop(42,2,pos,.5)
assert after_recycle[0] and after_recycle[3].x==pos.x and abs(after_recycle[2]-.31)<1e-4,after_recycle
other=mod.addCoolantPoolDrop(44,1,other_pos,.5)
assert other[0] and other[3].x==other_pos.x and other[2]>.31,other

mod.forgetCoolantPool(42)
reset_pos=lua.eval('vec3')(90,20,.7)
after_reset=mod.addCoolantPoolDrop(42,2,reset_pos,.5)
assert after_reset[0] and after_reset[3].x==reset_pos.x and abs(after_reset[2]-.31)<1e-4,after_reset
print('PASS')
