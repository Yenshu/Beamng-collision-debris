# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

import json
from pathlib import Path

root = Path(__file__).resolve().parents[2]
action_path = root / "lua/ge/extensions/core/input/actions/yenshu_collision_debris.json"
actions = json.loads(action_path.read_text())
action = actions["yenshu_collision_debris_clear_all"]
assert action["cat"] == "gameplay"
assert action["ctx"] == "tlua"
assert "yenshu_collision_debris.clearAll()" in action["onDown"]
assert "control" not in action

index = (root / "ui/ui-vue/mods/yenshu_collision_debris/index.js").read_text()
assert 'tabId: "mods"' in index
assert 'componentName: "/ui/ui-vue/mods/yenshu_collision_debris/ClearAllBindingCard.vue"' in index
assert 'card2ComponentName: "/ui/ui-vue/mods/yenshu_collision_debris/ExperimentalFeaturesCard.vue"' in index
assert "registerModButton" in index and "unregisterModButton" in index

controls = (root / "ui/ui-vue/mods/yenshu_collision_debris/ClearAllBindingCard.vue").read_text()
settings = (root / "ui/ui-vue/mods/yenshu_collision_debris/LifetimeSettingsCard.vue").read_text()
actions_card = (root / "ui/ui-vue/mods/yenshu_collision_debris/SettingsActionsCard.vue").read_text()
experimental_card = (root / "ui/ui-vue/mods/yenshu_collision_debris/ExperimentalFeaturesCard.vue").read_text()
assert 'action="yenshu_collision_debris_clear_all"' in controls
assert "BngBinding" in controls
assert controls.index('class="input-bindings-card"') < controls.index("<LifetimeSettingsCard />") < controls.index("<SettingsActionsCard />")
assert "ExperimentalFeaturesCard" not in controls
assert "uiState" in settings and "uiSet" in settings
assert "uiSetLifetimes({${updates}}, ${expectedRevision})" in settings
assert "uiResetDefaults" in actions_card
assert "BngSwitch" in experimental_card
assert "experimentalFeatures" in experimental_card and "experimentalFeatureMeta" in experimental_card

entrypoint = root / "lua/ge/extensions/yenshu/collision/debris.lua"
assert entrypoint.exists()
assert not (root / "lua/ge/extensions/yenshu_collision_debris.lua").exists()
assert (root / "lua/vehicle/extensions/auto/yenshu_collision_debris.lua").exists()
modscript = (root / "scripts/yenshu_collision_debris/modScript.lua").read_text()
assert 'setExtensionUnloadMode("yenshu_collision_debris", "manual")' in modscript
assert 'extensions.load("yenshu_collision_debris")' in modscript

ge_entry = entrypoint.read_text()
vehicle_entry = (root / "lua/vehicle/extensions/auto/yenshu_collision_debris.lua").read_text()
liquid_spray = (root / "lua/vehicle/extensions/yenshu_collision_debris/liquidSpray.lua").read_text()
assert "serializedExperimentalFeatures" in ge_entry
assert "syncExperimentalFeaturesToAllVehicles" in ge_entry
assert "M.uiSetLifetimes = uiSetLifetimes" in ge_entry
assert "setExperimentalFeatures" in vehicle_entry
assert "liquidImpactSpray" in vehicle_entry
assert "experimental = true" in liquid_spray
print("PASS")
