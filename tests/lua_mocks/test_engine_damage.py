# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE

lua=LuaRuntime(unpack_returned_tuples=True)
prelude=r'''
partDamageData={}
beamstate={getPartDamageData=function() return partDamageData end}
engineIntegrity=1
engine={getPartCondition=function(self,part) if part then return 1,{} end return engineIntegrity end}
powertrain={getDevicesByType=function(t) if t=='combustionEngine' then return {engine} end return {} end}
'''
lua.execute(BASE_LUA_PRELUDE + prelude)
engine_damage=lua.eval('require("vehicle/extensions/yenshu_collision_debris/engineDamage")')[0]
lua.globals().engineDamage=engine_damage
get=lua.eval('function(snapshot) local severity,evidence=engineDamage.getSeverity(snapshot); return {severity=severity,evidence=evidence} end')

zero_snapshot=lua.eval('({engine={engineLockedUp=0,oilpanLeak=0},powertrain={mainEngine=0}})')
result=get(zero_snapshot)
assert result.severity==0,result.evidence
assert result.evidence=='none',result.evidence
print('numeric zero damage regression',result.severity,result.evidence)

lua.execute("partDamageData['vehicle_engine_front_halfshafts']={name='Front Halfshafts',damage=1.0}")
result=get(lua.eval('({})'))
assert result.severity==0,result.evidence
print('halfshaft evidence regression',result.severity,result.evidence)

lua.execute("partDamageData['vehicle_engine_front_halfshafts']=nil")
lua.execute("partDamageData['vehicle_engine']={name='Engine',damage=1.0}")
result=get(lua.eval('({})'))
assert result.severity==1,result.evidence
assert 'part.Engine=1.00' in result.evidence,result.evidence
print('engine physical evidence control',result.severity,result.evidence)

lua.execute("partDamageData['vehicle_engine']=nil")
result=get(lua.eval('({powertrain={mainEngine=0.4}})'))
assert abs(result.severity-0.4)<0.0001,(result.severity,result.evidence)
print('numeric powertrain coefficient control',result.severity,result.evidence)
print('PASS')
