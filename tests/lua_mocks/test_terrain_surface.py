# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE
lua=LuaRuntime(unpack_returned_tuples=True)
lua.execute(BASE_LUA_PRELUDE + r'''
material={}
function material:getGroundmodelName() return self.gm end
function material:getInternalName() return self.internal end
terrain={materials={}}
function terrain:getMaterialIdxWs(pos) return self.index end
function terrain:getMaterial(i) return self.materials[i+1] end
function terrain:getId() return 77 end
scenetree={
 findObjectById=function(id) if id==77 then return terrain end end,
 findClassObjects=function(cls) return {'theTerrain'} end,
 findObject=function(name) if name=='theTerrain' then return terrain end end,
}
be={
 getGroundModelIDByName=function(self,name) if string.upper(name)=='CUSTOM_CT' then return 5 end return -1 end,
 getGroundModelByID=function(self,id) if id==5 then return {data={collisiontype=19}} end end,
}
core_environment={groundModels={
 DIRT_ROCKY={isAlias=true,parent='GRAVEL'},
 GRAVEL={isAlias=false,parent='none'},
 FOREST={isAlias=true,parent='GRASS'},
 GRASS={isAlias=false,parent='none'},
 ASPHALT_WET={isAlias=false,parent='none'},
}}
''')
mod=lua.eval('require("ge/extensions/yenshu/collision/debris/terrainSurface")')[0]

def setmat(gm, internal, index=0):
    lua.eval('material').gm=gm
    lua.eval('material').internal=internal
    lua.eval('terrain').index=index
    lua.execute('terrain.materials[1]=material')

setmat('DIRT_ROCKY','dirt_visual')
out=mod.getSurfaceInfo(lua.eval('vec3(1,2,3)'))
print(tuple(out[i-1] for i in range(1,4)))
assert out[0]=='gravel'
assert out[1]=='GRAVEL'
mod.reset()
setmat('ASPHALT_WET','asphalt_visual')
out=mod.getSurfaceInfo(lua.eval('vec3(1,2,3)'))
print(tuple(out[i-1] for i in range(1,4)))
assert out[0]=='asphalt'
# cached material means same index doesn't pick changed material; reset before checking fallback
mod.reset()
lua.eval('material').gm=''
lua.eval('material').internal='forest'
out=mod.getSurfaceInfo(lua.eval('vec3(1,2,3)'))
print(tuple(out[i-1] for i in range(1,4)))
assert out[0]=='grass'

# Terrain material index 255 is the engine's terrain-hole sentinel and must not classify.
mod.reset()
lua.eval('terrain').index=255
out=mod.getSurfaceInfo(lua.eval('vec3(1,2,3)'))
assert out is None


# BeamNG vec3 values are FFI cdata in the real game, not Lua tables; accept any object with numeric x/y/z.
class ExternalVec:
    def __init__(self, x, y, z):
        self.x=x; self.y=y; self.z=z
mod.reset()
lua.eval('terrain').index=0
lua.eval('material').gm='GRASS'
out=mod.getSurfaceInfo(ExternalVec(1,2,3))
assert out[0]=='grass',out

# Ground-model collisiontype is authoritative for unknown/custom names when available.
mod.reset()
setmat('CUSTOM_CT','custom_visual')
out=mod.getSurfaceInfo(lua.eval('vec3(1,2,3)'))
assert out[0]=='gravel',out

# The surface taxonomy is user-visible functionality: it selects the roof-track texture family.
category_cases={
 'ASPHALT':'asphalt','ASPHALT_OLD':'asphalt','ASPHALT_WET':'asphalt','CONCRETE':'asphalt','COBBLESTONE':'asphalt',
 'DIRT':'dirt','DIRT_DUSTY':'dirt','DIRT_DUSTY_LOOSE':'dirt','SOIL':'dirt',
 'MUD':'mud','GRAVEL':'gravel','ROCK':'gravel','DIRT_ROCKY':'gravel',
 'GRASS':'grass','FOREST':'grass','SAND':'sand','SNOW':'snow','ICE':'ice',
}
for name,expected in category_cases.items():
 out=mod.classifyGroundModelName(name)
 got=out[0] if type(out) is not str else out
 assert got==expected,(name,got,expected)
out=mod.classifyGroundModelName('WATER')
assert out[0] is None and out[1]=='WATER'
collision_cases={10:'asphalt',11:'asphalt',29:'asphalt',30:'asphalt',13:'gravel',19:'gravel',14:'dirt',15:'dirt',17:'dirt',16:'sand',18:'mud',20:'grass',12:'ice',21:'ice',22:'snow'}
for material,expected in collision_cases.items():
 assert mod.getCollisionMaterialCategory(material)==expected,(material,expected)
assert mod.getCollisionMaterialCategory(2) is None

print('PASS')
