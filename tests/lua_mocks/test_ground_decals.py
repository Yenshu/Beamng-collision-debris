# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE
lua=LuaRuntime(unpack_returned_tuples=True)
code=open('lua/ge/extensions/yenshu/collision/debris/groundDecals.lua').read()
prelude=r'''
function quatFromEuler(x,y,z) return {x=0,y=0,z=0,w=1} end
function quatFromDir(dir,up) return {x=dir.x,y=dir.y,z=up and up.z or 1,w=1} end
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

cfg={
 "maxActive":40,"microDebrisMinDistance":.1,"impactDamageMinDistance":.05,"impactScatterRadius":1,"lifetimeSeconds":180,"scratchLifetimeSeconds":75,"scratchMinDistance":.4,"fluidClusterMinDistance":.05,"oilImpactMinimumFactor":.5,
 "poolSizes":{"oil_a":2,"oil_b":2,"oil_c":2,"oil_d":2,"oil_medium":2,"coolant_pool":2,"coolant_a":2,"coolant_b":2,"coolant_c":2,"coolant_d":2,"coolant_e":2,"coolant_medium":2,"brake":2,"micro_debris":2,"impact_chipped":2,"impact_crushed":2,"impact_spall":2,"scratch_a":2,"scratch_b":2,"scratch_c":2},
 "minRadius":1,"maxRadius":2,"groundOffset":.025,"hiddenPosition":{"x":0,"y":0,"z":-10000},
 "shapes":{"oil_a":"a","oil_b":"b","oil_c":"c","oil_d":"d","oil_medium":"om","coolant_pool":"cp","coolant_a":"ca","coolant_b":"cb","coolant_c":"cc","coolant_d":"cd","coolant_e":"ce","coolant_medium":"cm","brake":"br","micro_debris":"md","impact_chipped":"ic","impact_crushed":"iru","impact_spall":"is","scratch_a":"sa","scratch_b":"sb","scratch_c":"sc"}
}
mod.init(cfg)
lua.execute('math.randomseed(1234)')
v=lua.eval('vec3')(1,2,.3)
pos=lua.eval('vec3')(11,20,.7)
for name,call in [
 ('oil',lambda:mod.addOilImpactDecal(pos,v,.8,.9)),
 ('coolant',lambda:mod.addCoolantImpactDecal(lua.eval('vec3')(21,20,.7),v,.8)),
 ('brake',lambda:mod.addBrakeFluidDecal(lua.eval('vec3')(31,20,.7),v,.6)),
 ('pool',lambda:mod.addCoolantPoolDrop(42,1,lua.eval('vec3')(41,20,.7),.5)),
 ('scratch',lambda:mod.addScratchDecal(lua.eval('vec3')(51,20,.7),v,.7)),
 ('impact',lambda:mod.addImpactDecal(lua.eval('vec3')(61,20,.7),v,.7,2)),
]:
 out=call()
 assert out[0], (name, out)
 print(name,tuple((round(x,8) if isinstance(x,float) else (round(x.x,6),round(x.y,6),round(x.z,6)) if hasattr(x,'x') else x) for x in out))
created=lua.globals().created
for i in range(1,len(created)+1):
 o=created[i]
 if o.posrot:
  print('obj',i,o.name,tuple(round(o.posrot[j],6) for j in range(1,4)),tuple(round(o.scale[j],6) for j in range(1,4)) if o.scale else None)
def placed_object(kind):
 for i in range(1,len(created)+1):
  o=created[i]
  if o.name and ('yenshu_collision_debris_decal_'+kind+'_') in o.name and o.posrot and o.posrot[3] > -1000:
   return o
 return None

crushed_obj=placed_object('impact_crushed')
micro_obj=placed_object('micro_debris')
assert crushed_obj is not None,'missing severe pure-impact decal'
assert micro_obj is not None,'missing placed micro-debris decal'
for required_oil_kind in ('oil_d','oil_medium','oil_a'):
 assert placed_object(required_oil_kind) is not None,'missing severe '+required_oil_kind
assert placed_object('oil_c') is None,'severe oil should use only one large decal'
assert placed_object('oil_b') is None,'severe oil should use only one small decal'
speed=(1**2+2**2)**0.5
assert abs(micro_obj.posrot[4]-1/speed)<1e-5,micro_obj.posrot
assert abs(micro_obj.posrot[5]-2/speed)<1e-5,micro_obj.posrot

light=mod.addImpactDecal(lua.eval('vec3')(71,20,.7),v,.2,0)
moderate=mod.addImpactDecal(lua.eval('vec3')(81,20,.7),v,.45,0)
severe=mod.addImpactDecal(lua.eval('vec3')(91,20,.7),v,.7,0)
extreme=mod.addImpactDecal(lua.eval('vec3')(101,20,.7),v,.9,0)
structural=mod.addImpactDecal(lua.eval('vec3')(111,20,.7),v,.56,4)
assert light[0] and light[1]=='micro_debris',light
assert moderate[0] and 'impact_chipped' in moderate[1],moderate
assert severe[0] and 'impact_crushed' in severe[1],severe
assert extreme[0] and 'impact_spall' in extreme[1],extreme
assert structural[0] and 'impact_spall' in structural[1],structural

# Different spacing groups may overlap, while same-group duplicates still cannot.
cross_group_scratch=mod.addScratchDecal(lua.eval('vec3')(101,20,.7),v,.7)
same_group_scratch=mod.addScratchDecal(lua.eval('vec3')(101,20,.7),v,.7)
assert cross_group_scratch[0],cross_group_scratch
assert not same_group_scratch[0] and same_group_scratch[1]=='too_close_to_existing',same_group_scratch

path_positions=lua.eval('({})')
path_positions[1]=lua.eval('vec3')(201,20,.7)
path_positions[2]=lua.eval('vec3')(203,21,.7)
path_positions[3]=lua.eval('vec3')(205,22,.7)
path=mod.addOilImpactDecal(pos,v,.8,.9,path_positions)
assert path[0] and path[1].startswith('oil_path_x3('),path
def placed_object_after(kind,x_min):
 for i in range(1,len(created)+1):
  o=created[i]
  if o.name and ('yenshu_collision_debris_decal_'+kind+'_') in o.name and o.posrot and o.posrot[1]>=x_min and o.posrot[3] > -1000:
   return o
 return None
path_large=placed_object_after('oil_d',190)
path_medium=placed_object_after('oil_medium',190)
path_small=placed_object_after('oil_a',190)
assert path_large is not None and path_medium is not None and path_small is not None,path
dir_x=2/(5**0.5)
dir_y=1/(5**0.5)
lat_x=-dir_y
lat_y=dir_x
def fan_coordinates(o):
 dx=o.posrot[1]-201
 dy=o.posrot[2]-20
 return dx*dir_x+dy*dir_y,dx*lat_x+dy*lat_y
fan_coords=[fan_coordinates(o) for o in [path_large,path_medium,path_small]]
for forward,lateral in fan_coords:
 assert 0.1 <= forward <= 4.4,(forward,lateral)
 assert abs(lateral) <= forward*0.33+0.02,(forward,lateral)
forwards=[x[0] for x in fan_coords]
assert max(forwards)-min(forwards)>1.2,(fan_coords,path_large.posrot,path_medium.posrot,path_small.posrot)
print('path',path[1],fan_coords)

stationary_positions=lua.eval('({})')
stationary_positions[1]=lua.eval('vec3')(301,20,.7)
stationary_positions[2]=lua.eval('vec3')(301,20,.7)
stationary_positions[3]=lua.eval('vec3')(301,20,.7)
stationary=mod.addOilImpactDecal(pos,v,.8,.9,stationary_positions)
assert stationary[0] and stationary[1].startswith('oil_x'),stationary
print('stationary fallback',stationary[1])

turning_positions=lua.eval('({})')
turning_positions[1]=lua.eval('vec3')(401,20,.7)
turning_positions[2]=lua.eval('vec3')(401.3,20,.7)
turning_positions[3]=lua.eval('vec3')(401,21,.7)
turning=mod.addOilImpactDecal(pos,v,.8,.9,turning_positions)
assert turning[0] and turning[1].startswith('oil_path_x3('),turning
turning_large=placed_object_after('oil_d',390)
turning_medium=placed_object_after('oil_medium',390)
turning_small=placed_object_after('oil_a',390)
assert turning_large is not None and turning_medium is not None and turning_small is not None,turning
for obj in [turning_large,turning_medium,turning_small]:
 assert 19.9 < obj.posrot[2] < 21.1 and abs(obj.posrot[1]-401) < 0.5,(obj.name,obj.posrot)
print('turning path',turning[1],turning_large.posrot,turning_medium.posrot,turning_small.posrot)

corner_positions=lua.eval('({vec3(501,20,.7),vec3(511,20,.7),vec3(511,30,.7)})')
corner=mod.addOilImpactDecal(pos,v,.8,.9,corner_positions)
assert corner[0] and corner[1].startswith('oil_path_x3('),corner
corner_objects=[placed_object_after(kind,490) for kind in ['oil_d','oil_medium','oil_a']]
assert all(obj is not None for obj in corner_objects),corner
assert any(501 < obj.posrot[1] < 507 and abs(obj.posrot[2]-20) < 2 for obj in corner_objects)
assert any(abs(obj.posrot[1]-511) < 6.4 and 24 < obj.posrot[2] < 30 for obj in corner_objects)

invalid_positions=lua.eval('({[2]=vec3(601,20,.7)})')
invalid=mod.addOilImpactDecal(lua.eval('vec3')(601,20,.7),v,.8,.9,invalid_positions)
assert invalid[0] and invalid[1].startswith('oil_x'),invalid
print('PASS')
