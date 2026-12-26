# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE
lua=LuaRuntime(unpack_returned_tuples=True)
prelude=r'''
queued={}
obj={
 getID=function() return 42 end,
 getDirectionVector=function() return vec3(1,0,0) end,
 getPosition=function() return vec3(0,0,0.5) end,
 getVelocity=function() return vec3(5,0,0) end,
 getNodePosition=function(self,id) if id==10 then return vec3(2,0,0) else return vec3(-2,0,0) end end,
 getSurfaceHeightBelow=function(self,pos) return 0.45 end,
 queueGameEngineLua=function(self,cmd) table.insert(queued,cmd) end,
}
wheels={wheels={}}
v={data={nodes={},wheels={}}}
v.data.nodes[10]={cid=10}
v.data.nodes[11]={cid=11}
'''
lua.execute(BASE_LUA_PRELUDE + prelude)
scrape=lua.eval('require("vehicle/extensions/yenshu_collision_debris/scrape")')[0]
scrape.update(1.0)
assert len(lua.globals().queued)==0,'scrape emitted without crash window'
scrape.onImpact(0.8)
scrape.update(0.35)
q=[lua.globals().queued[i] for i in range(1,len(lua.globals().queued)+1)]
print('first',q)
assert len(q)==1 and 'onVehicleScrape' in q[0]
scrape.update(0.12)
assert len(lua.globals().queued)==1,'duplicate scrape too early/close'
scrape.resetDetection()
scrape.update(1.0)
assert len(lua.globals().queued)==1,'scrape emitted after reset'
print('PASS')
