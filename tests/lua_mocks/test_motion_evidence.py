# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE
lua=LuaRuntime(unpack_returned_tuples=True)
prelude=r'''
obj={
 getPosition=function() return vec3(0,0,0) end,
 getAbsNodePosition=function(self,id) return nodePositions[id] end,
}
nodePositions={[7]=vec3(0,0,1),[8]=vec3(10,0,1)}
powertrain={getDevicesByType=function() return {} end}
beamstate={getPartDamageData=function() return {} end}
wheels={wheels={}}
'''
lua.execute(BASE_LUA_PRELUDE+prelude)
motion=lua.eval('require("vehicle/extensions/yenshu_collision_debris/motionEvidence")')[0]
assert motion.captureEngineAnchor(lua.eval('vec3')(1,0,1)) is None
anchor=motion.captureNodeAnchor(lua.eval('vec3')(1,0,1),lua.eval('({[7]=true,[8]=true})'))
assert anchor.nodeId==7,anchor
assert abs(anchor.startPos.x-0)<1e-6 and abs(anchor.startPos.z-1)<1e-6

def move_and_sample(x,y,z,dt=.1,force=False):
    lua.globals().nodePositions[7]=lua.eval('vec3')(x,y,z)
    motion.recordAnchorSample(anchor,dt,force)

move_and_sample(1,0,1)
move_and_sample(2,1,1)
move_and_sample(4,2,1,0,True)
positions=motion.representativePathPositions(anchor,3)
assert len(positions)==3,positions
assert abs(positions[1].x-0)<1e-6 and abs(positions[1].y-0)<1e-6,positions[1]
assert abs(positions[3].x-4)<1e-6 and abs(positions[3].y-2)<1e-6,positions[3]
assert 0 < positions[2].x < 4 and 0 <= positions[2].y < 2,positions[2]
evidence=motion.sampleAnchor(anchor)
assert abs(evidence.endPos.x-4)<1e-6 and abs(evidence.planarDistance-(20**.5))<1e-4,evidence

sample_count=len(anchor.pathSamples)
lua.globals().nodePositions[7]=None
motion.recordAnchorSample(anchor,0,True)
assert len(anchor.pathSamples)==sample_count,'unreadable node substituted a synthetic sample'
unreadable=motion.sampleAnchor(anchor)
assert abs(unreadable.endPos.x-4)<1e-6 and abs(unreadable.endPos.y-2)<1e-6,unreadable
move_and_sample(6,3,1,0,True)
positions=motion.representativePathPositions(anchor,3)
xs=[positions[i].x for i in range(1,4)]
assert xs==sorted(xs),(xs,positions)
print('PASS')
