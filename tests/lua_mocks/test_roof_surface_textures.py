# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE
lua=LuaRuntime(unpack_returned_tuples=True)
lua.execute(BASE_LUA_PRELUDE + r'''
function ColorF(r,g,b,a) return {r=r,g=g,b=b,a=a} end
submitted=nil
Engine={Render={DynamicDecalMgr={addDecals=function(tbl,count) submitted={tbl=tbl,count=count} end}}}
be={getSurfaceHeightBelow=function(self,p) return 0 end}
castRayStatic=nil
material={gm='GRASS',internal='grass_visual'}
function material:getGroundmodelName() return self.gm end
function material:getInternalName() return self.internal end
terrain={materials={material},index=0}
function terrain:getMaterialIdxWs(pos) return self.index end
function terrain:getMaterial(i) return self.materials[i+1] end
function terrain:getId() return 77 end
scenetree={
 findObjectById=function(id) if id==77 then return terrain end end,
 findClassObjects=function(cls) return {'theTerrain'} end,
 findObject=function(name) if name=='theTerrain' then return terrain end end,
}
core_environment={groundModels={GRASS={isAlias=false,parent='none'},DIRT_ROCKY={isAlias=true,parent='GRAVEL'},GRAVEL={isAlias=false,parent='none'}}}
''')
mod=lua.eval('require("ge/extensions/yenshu/collision/debris/roofTracks")')[0]
config=lua.eval(r'''{
 maxSegments=10,lifetimeSeconds=60,fadeOutSeconds=8,groundOffset=0.025,segmentOverlap=0.010,maxSegmentLength=8.0,projectionDepth=0.75,fadeStart=140,fadeEnd=210,
 texture='fallback.png',
 surfaceTextures={grass='grass.png',gravel='gravel.png',asphalt='asphalt.png'}
}''')
mod.init(config)
assert mod.addSegment(0,0,.45,1.2,0,.45,.22,.8,lua.eval('{r=1,g=0,b=0}'))[0]
mod.onPreRender()
first=lua.eval('submitted.tbl[1]')
print('grass texture',first['texture'])
assert first['texture']=='grass.png'
mod.reset if False else None
# Change the terrain material and clear the module cache through destroy/init.
mod.destroy()
lua.eval('material').gm='DIRT_ROCKY'
mod.init(config)
assert mod.addSegment(0,0,.45,1.2,0,.45,.22,.8,lua.eval('{r=1,g=0,b=0}'))[0]
mod.onPreRender()
first=lua.eval('submitted.tbl[1]')
print('alias texture',first['texture'])
assert first['texture']=='gravel.png'
# Unknown/custom surfaces use fallback.
mod.destroy()
lua.eval('material').gm='CUSTOM_UNKNOWN'
mod.init(config)
assert mod.addSegment(0,0,.45,1.2,0,.45,.22,.8,lua.eval('{r=1,g=0,b=0}'))[0]
mod.onPreRender()
first=lua.eval('submitted.tbl[1]')
print('fallback texture',first['texture'])
assert first['texture']=='fallback.png'
# Physical collision-material evidence takes precedence over painted-terrain fallback.
mod.destroy()
mod.init(config)
assert mod.addSegment(0,0,.45,1.2,0,.45,.22,.8,lua.eval('{r=1,g=0,b=0}'),2,20)[0]
mod.onPreRender()
first=lua.eval('submitted.tbl[1]')
print('collision grass texture',first['texture'])
assert first['texture']=='grass.png'
# Material pair order is not assumed; the ground id is recognized in either slot.
mod.destroy()
mod.init(config)
assert mod.addSegment(0,0,.45,1.2,0,.45,.22,.8,lua.eval('{r=1,g=0,b=0}'),20,2)[0]
mod.onPreRender()
first=lua.eval('submitted.tbl[1]')
print('reverse-order grass texture',first['texture'])
assert first['texture']=='grass.png'
print('PASS')
