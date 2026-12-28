# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

from lupa import LuaRuntime
from lua_test_bootstrap import BASE_LUA_PRELUDE

lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute(BASE_LUA_PRELUDE + r'''
writes={}
function jsonReadFile(path)
 assert(path == '/settings/yenshuCollisionDebris/config.json')
 return {version=1, mediumDebrisLifetimeSeconds=12.25, experimentalFeatures={liquidImpactSpray=true}}
end
function jsonWriteFile(path,out,pretty,numberPrecision,atomicWrite)
 table.insert(writes,{path=path,out=out,pretty=pretty,atomicWrite=atomicWrite})
 return true
end
FS={
 fileExists=function(self,path) return path == '/settings/yenshuCollisionDebris/config.json' end,
 directoryExists=function(self,path) return true end,
 directoryCreate=function(self,path,recursive) end,
}
''')

def one(x):
    return x[0] if isinstance(x, tuple) else x

config = one(lua.execute('return require("ge/extensions/yenshuCollisionDebris/config")'))
settings = one(lua.execute('return require("ge/extensions/yenshuCollisionDebris/settings")'))

assert config.debris.smallScatter.lifetimeSeconds == config.lifetimeSettings.smallScatterLifetimeSeconds.default
assert config.debris.medium.lifetimeSeconds == config.lifetimeSettings.mediumDebrisLifetimeSeconds.default
assert config.debris.large.lifetimeSeconds == config.lifetimeSettings.largeDebrisLifetimeSeconds.default
assert config.debris.glass.lifetimeSeconds == config.lifetimeSettings.glassDebrisLifetimeSeconds.default
assert config.decals.lifetimeSeconds == config.lifetimeSettings.impactDecalLifetimeSeconds.default
assert config.decals.scratchLifetimeSeconds == config.lifetimeSettings.scrapeMarkLifetimeSeconds.default
assert config.roofTracks.lifetimeSeconds == config.lifetimeSettings.roofTrackLifetimeSeconds.default
assert config.experimentalFeatures.liquidImpactSpray.enabled is None
assert config.experimentalFeatures.roofSlideTracks.enabled is None

settings.init(config)

keys = [
    'smallScatterLifetimeSeconds',
    'mediumDebrisLifetimeSeconds',
    'largeDebrisLifetimeSeconds',
    'glassDebrisLifetimeSeconds',
    'impactDecalLifetimeSeconds',
    'scrapeMarkLifetimeSeconds',
    'roofTrackLifetimeSeconds',
]

assert config.debris.medium.lifetimeSeconds == 12.25
assert config.experimentalFeatures.liquidImpactSpray.enabled is True
assert config.experimentalFeatures.roofSlideTracks.enabled is False
state = settings.uiState()
assert state.success is True
assert state.settingsRevision == 0
assert state.settings.mediumDebrisLifetimeSeconds == 12.25
assert state.experimentalFeatures.liquidImpactSpray is True
assert state.experimentalFeatures.roofSlideTracks is False
assert state.experimentalFeatureMeta.liquidImpactSpray.default is False
assert state.experimentalFeatureMeta.liquidImpactSpray.label is not None
assert state.experimentalFeatureMeta.roofSlideTracks.default is False
assert state.experimentalFeatureMeta.roofSlideTracks.label is not None
for key in keys:
    assert state.settings[key] is not None, key
    meta = state.meta[key]
    assert meta is not None, key
    assert meta.unit == 's', key
    assert meta.label is not None, key
    assert meta.min is not None and meta.max is not None, key
    category = meta.category
    assert category is not None and config.lifetimeCategories[category] is not None, key

runtime_mismatch = lua.eval(r'''(function(cfg, values)
 local function targetValue(meta)
  local target = cfg[meta.target[1]]
  if meta.target[2] then target = target[meta.target[2]] end
  return target and target[meta.field or 'lifetimeSeconds']
 end
 for key, meta in pairs(cfg.lifetimeSettings) do
  local actual = targetValue(meta)
  if values[key] ~= actual then return {key=key,state=values[key],runtime=actual} end
 end
 return nil
end)''')(config, state.settings)
assert runtime_mismatch is None, runtime_mismatch

result = settings.uiSet('mediumDebrisLifetimeSeconds', 650)
medium_max = config.lifetimeSettings.mediumDebrisLifetimeSeconds.max
assert result.success is True and result.settings.mediumDebrisLifetimeSeconds == medium_max and result.saved is True
assert config.debris.medium.lifetimeSeconds == medium_max
large_result = settings.uiSet('largeDebrisLifetimeSeconds', 12.75)
assert large_result.success is True and large_result.settings.largeDebrisLifetimeSeconds == 12.75 and large_result.saved is True
assert config.debris.large.lifetimeSeconds == 12.75
small_result = settings.uiSet('smallScatterLifetimeSeconds', 240.0)
assert small_result.success is True and small_result.settings.smallScatterLifetimeSeconds == 240.0 and small_result.saved is True
assert config.debris.smallScatter.lifetimeSeconds == 240.0
glass_result = settings.uiSet('glassDebrisLifetimeSeconds', 300.0)
assert glass_result.success is True and glass_result.settings.glassDebrisLifetimeSeconds == 300.0 and glass_result.saved is True
assert config.debris.glass.lifetimeSeconds == 300.0
scrape_result = settings.uiSet('scrapeMarkLifetimeSeconds', 120.0)
assert scrape_result.success is True and scrape_result.settings.scrapeMarkLifetimeSeconds == 120.0 and scrape_result.saved is True
assert config.decals.scratchLifetimeSeconds == 120.0
impact_result = settings.uiSet('impactDecalLifetimeSeconds', 120.0)
assert impact_result.success is True and impact_result.settings.impactDecalLifetimeSeconds == 120.0 and impact_result.saved is True
assert config.decals.lifetimeSeconds == 120.0
roof_result = settings.uiSet('roofTrackLifetimeSeconds', 90.0, 0)
assert roof_result.success is True and roof_result.settings.roofTrackLifetimeSeconds == 90.0 and roof_result.saved is True
assert config.roofTracks.lifetimeSeconds == 90.0
assert lua.eval('#writes') == 7
experimental_result = settings.uiSet('liquidImpactSpray', False)
assert experimental_result.success is True and experimental_result.saved is True
assert experimental_result.experimentalFeatures.liquidImpactSpray is False
assert config.experimentalFeatures.liquidImpactSpray.enabled is False
roof_experimental_result = settings.uiSet('roofSlideTracks', True)
assert roof_experimental_result.success is True and roof_experimental_result.saved is True
assert roof_experimental_result.experimentalFeatures.roofSlideTracks is True
assert config.experimentalFeatures.roofSlideTracks.enabled is True
invalid_experimental = settings.uiSet('liquidImpactSpray', 'not-a-boolean')
assert invalid_experimental.success is False and invalid_experimental.reason == 'invalid_value'
assert lua.eval('#writes') == 9
write = lua.eval('writes[9]')
assert write.path == '/settings/yenshuCollisionDebris/config.json'
assert write.out.version == 1
assert write.out.experimentalFeatures.liquidImpactSpray is False
assert write.out.experimentalFeatures.roofSlideTracks is True
assert write.pretty is True
assert write.atomicWrite is True

reset = settings.uiResetDefaults()
assert reset.success is True and reset.saved is True
assert reset.settingsRevision == 1
assert reset.experimentalFeatures.liquidImpactSpray is False
assert reset.experimentalFeatures.roofSlideTracks is False
assert config.experimentalFeatures.liquidImpactSpray.enabled is False
assert config.experimentalFeatures.roofSlideTracks.enabled is False
reset_mismatch = lua.eval(r'''(function(cfg, values)
 local function targetValue(meta)
  local target = cfg[meta.target[1]]
  if meta.target[2] then target = target[meta.target[2]] end
  return target and target[meta.field or 'lifetimeSeconds']
 end
 for key, meta in pairs(cfg.lifetimeSettings) do
  local expected = meta.default
  local actual = targetValue(meta)
  if values[key] ~= expected or actual ~= expected then
   return {key=key,state=values[key],runtime=actual,expected=expected}
  end
 end
 return nil
end)''')(config, reset.settings)
assert reset_mismatch is None, reset_mismatch

stale = settings.uiSet('mediumDebrisLifetimeSeconds', 30.0, 0)
assert stale.success is False and stale.reason == 'settings_reset'
assert config.debris.medium.lifetimeSeconds == config.lifetimeSettings.mediumDebrisLifetimeSeconds.default
current = settings.uiSet('mediumDebrisLifetimeSeconds', config.lifetimeSettings.mediumDebrisLifetimeSeconds.default, 1)
assert current.success is True and current.saved is True
assert lua.eval('#writes') == 11

bad = settings.uiSet('unknownSetting', 7.0)
assert bad.success is False and bad.reason == 'unknown_setting'
bad = settings.uiSet('mediumDebrisLifetimeSeconds', 'not-a-number')
assert bad.success is False and bad.reason == 'invalid_value'

batch = lua.table_from({'mediumDebrisLifetimeSeconds': 30.0, 'largeDebrisLifetimeSeconds': 60.0})
stale = settings.uiSetLifetimes(batch, 0)
assert stale.success is False and stale.reason == 'settings_reset'
assert config.debris.medium.lifetimeSeconds == reset.settings.mediumDebrisLifetimeSeconds
assert config.debris.large.lifetimeSeconds == reset.settings.largeDebrisLifetimeSeconds
for updates, reason in [
    ({}, 'invalid_value'),
    ({'mediumDebrisLifetimeSeconds': 30.0, 'largeDebrisLifetimeSeconds': 'not-a-number'}, 'invalid_value'),
    ({'mediumDebrisLifetimeSeconds': 30.0, 'liquidImpactSpray': True}, 'unknown_setting'),
]:
    rejected = settings.uiSetLifetimes(lua.table_from(updates), 1)
    assert rejected.success is False and rejected.reason == reason
    assert config.debris.medium.lifetimeSeconds == reset.settings.mediumDebrisLifetimeSeconds
    assert lua.eval('#writes') == 11
accepted = settings.uiSetLifetimes(batch, 1)
assert accepted.success is True and accepted.saved is True
assert config.debris.medium.lifetimeSeconds == 30.0
assert config.debris.large.lifetimeSeconds == 60.0
assert lua.eval('#writes') == 12
written = lua.eval('writes[12].out')
assert written.mediumDebrisLifetimeSeconds == 30.0 and written.largeDebrisLifetimeSeconds == 60.0

print('PASS')
