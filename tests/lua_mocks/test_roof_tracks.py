# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE
lua=LuaRuntime(unpack_returned_tuples=True)
prelude=r'''
function ColorF(r,g,b,a) return {r=r,g=g,b=b,a=a} end
submitted=nil
Engine={Render={DynamicDecalMgr={addDecals=function(tbl,count) submitted={tbl=tbl,count=count} end}}}
be={getSurfaceHeightBelow=function(self,p) return 0 end}
castRayStatic=nil
'''
lua.execute(BASE_LUA_PRELUDE + prelude)
mod=lua.eval('require("ge/extensions/yenshu/collision/debris/roofTracks")')[0]
assert mod.init(lua.eval("{maxSegments=320,lifetimeSeconds=60,fadeOutSeconds=8,groundOffset=0.025,segmentOverlap=0.010,maxSegmentLength=8.0,projectionDepth=0.75,fadeStart=140,fadeEnd=210,texture='roof.png'}"))==320
out=mod.addSegment(0,0,.45, 1.2,0,.45, .22,.8,lua.eval("{r=1,g=0,b=0}"))
print(tuple(out[i-1] if not hasattr(out[i-1],'x') else (round(out[i-1].x,3),round(out[i-1].y,3),round(out[i-1].z,3)) for i in range(1,4)))
assert out[0] == True
assert abs(out[1]-1.21)<.01
mod.onPreRender()
sub=lua.globals().submitted
assert sub['count']==1
first=lua.eval('submitted.tbl[1]')
assert abs(first['scale']['y']-1.21)<.01
assert abs(first['scale']['x']-.22)<.01
assert first['color']['a']>.6
assert first['forwardVec']['x']>.99 and abs(first['forwardVec']['y'])<.01
mod.update(52.5)
mod.onPreRender()
assert lua.globals().submitted['count']==1
mod.update(8.0)
mod.onPreRender()
assert lua.globals().submitted['count']==1,'stale submitted count is not rewritten when zero, use getCount instead'
assert mod.getCount()==0
print('PASS')
