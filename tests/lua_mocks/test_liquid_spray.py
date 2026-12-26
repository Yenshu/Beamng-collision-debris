# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE

lua = LuaRuntime(unpack_returned_tuples=True)
prelude = r'''
particleLog={}
collisionOriginalCalls=0
physicsDt=0.0005
wheels={wheelRotators={{nodes={99}}}}
nodePositions={
 [33]=vec3(0,0,0),[34]=vec3(0,0,0),[35]=vec3(0,0,0),[36]=vec3(0,0,0),[37]=vec3(0,0,0),[38]=vec3(0,0,0),[40]=vec3(0,0,0),
 [50]=vec3(-1,0,0),[51]=vec3(-5,0,0),[60]=vec3(1,0,0),[99]=vec3(0,2,0)
}
powertrain={getDevicesByType=function(deviceType) return {{engineBlockNodes={50,51},engineNodeID=50}} end}
v={data={nodes={
 [50]={cid=50,engineGroup='engine'},[51]={cid=51,engineGroup='engine'},[60]={cid=60,engineGroup='radiator'}
}}}
function onNodeCollision(...) collisionOriginalCalls=collisionOriginalCalls+1 end
obj={
 addParticleVelWidthTypeCount=function(self,nodeId,direction,velocity,motion,width,particleType,count)
  table.insert(particleLog,string.format('%d:%d:%d:%+.1f:%+.1f/%+.1f',nodeId,particleType,count,direction.z,velocity.x,velocity.z))
  return true
 end,
 getPosition=function(self) return vec3(0,0,0) end,
 getNodePosition=function(self,nodeId) return nodePositions[nodeId] end,
}
'''
lua.execute(BASE_LUA_PRELUDE + prelude)
spray = lua.eval('require("vehicle/extensions/yenshu_collision_debris/liquidSpray")')[0]
vel = lua.eval('vec3')(8, 0, 4)
normal = lua.eval('vec3')(0, 0, 1)

assert spray.experimental is True
assert not spray.recordNodeCollision(33, None, normal, vel, 3.0, None, 0.0, 0.0, 0.0, 0.0), 'experimental liquid spray was enabled by default'
assert len(lua.globals().particleLog) == 0
spray.setEnabled(True)
assert not spray.recordNodeCollision(33, None, normal, vel, 0.0, None, 8.0), 'slip without perpendicular impact emitted liquid spray'
assert len(lua.globals().particleLog) == 0
assert not spray.recordNodeCollision(33, None, normal, vel, -3.0, None, 0.0), 'negative contact compression emitted liquid spray'
assert not spray.recordNodeCollision(99, None, normal, vel, 3.0, None, 0.0), 'wheel contact emitted liquid spray'
assert not spray.recordNodeCollision(40, None, normal, vel, 3.0, None, 0.0, 0.0, 0.0, 0.01), 'penetration correction emitted liquid spray'
assert len(lua.globals().particleLog) == 0
assert spray.recordNodeCollision(33, None, normal, vel, 3.0, None, 0.0, 0.0, 0.0, 0.0)
entries = [lua.globals().particleLog[i] for i in range(1, len(lua.globals().particleLog) + 1)]
assert entries == ['50:4177:2:-1.0:+8.0/+0.0', '60:4178:2:-1.0:+8.0/+0.0'], entries
assert not spray.recordNodeCollision(33, None, normal, vel, 3.0, None, 0.0, 0.0, 0.0, 0.0), 'node collision cooldown missing'
for _ in range(10):
    spray.update(0.02)
assert len(lua.globals().particleLog) == 22, 'repeated dense flow pulses missing'
log_len = len(lua.globals().particleLog)
spray.update(0.1)
assert len(lua.globals().particleLog) == log_len, 'finished liquid burst kept emitting'
spray.update(0.5)
assert spray.recordNodeCollision(34, None, normal, vel, 3.0, None, 0.0, 0.0, 0.0, 0.0), 'cooled collision did not start a new burst'
spray.reset()
log_len = len(lua.globals().particleLog)
spray.update(0.2)
assert len(lua.globals().particleLog) == log_len, 'reset did not stop the active liquid burst'

collision_events = lua.eval('require("vehicle/extensions/yenshu_collision_debris/nodeCollisionEvents")')
collision_events = collision_events[0] if isinstance(collision_events, tuple) else collision_events
assert collision_events.install() is None
lua.globals().testVel = vel
lua.globals().testNormal = normal
log_len = len(lua.globals().particleLog)
lua.execute('onNodeCollision(35, nil, testNormal, testVel, 0.0, nil, 8.0)')
assert len(lua.globals().particleLog) == log_len, 'chained slip impact emitted liquid spray'
lua.execute('onNodeCollision(35, nil, testNormal, testVel, 3.0, nil, 0.0)')
assert len(lua.globals().particleLog) == log_len + 2, 'chained perpendicular collision did not emit both liquids'
assert lua.globals().collisionOriginalCalls == 2, 'chained node collision did not preserve stock handler'
spray.setEnabled(False)
spray.reset()
log_len = len(lua.globals().particleLog)
assert not spray.recordNodeCollision(36, None, normal, vel, 5.0, None, 0.0, 0.0, 0.0, 0.0)
assert len(lua.globals().particleLog) == log_len, 'disabled liquid spray emitted particles'

lua.execute('collisionListenerCalls=0')
listener = lua.eval('function(...) collisionListenerCalls=collisionListenerCalls+1 end')
assert collision_events.registerListener(listener)
lua.execute('onNodeCollision(37, nil, testNormal, testVel, 0.0, nil, 0.0)')
assert lua.globals().collisionListenerCalls == 1, 'enabled collision dispatcher did not fan out'
original_calls = lua.globals().collisionOriginalCalls
collision_events.setEnabled(False)
lua.execute('onNodeCollision(38, nil, testNormal, testVel, 0.0, nil, 0.0)')
assert lua.globals().collisionListenerCalls == 1, 'disabled collision dispatcher still fanout listeners'
assert lua.globals().collisionOriginalCalls == original_calls + 1, 'disabled collision dispatcher swallowed stock handler'
print('PASS')
