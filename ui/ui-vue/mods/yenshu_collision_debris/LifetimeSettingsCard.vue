<template>
  <section class="lifetime-settings-card">
    <BngCardHeading type="ribbon">Effect lifetimes</BngCardHeading>

    <div class="settings-list">
      <LifetimeSettingsGroup
        v-for="group in lifetimeSettingGroups"
        :key="group.key"
        :group="group"
        :values="lifetimeSettings"
        :disabled="loading || saving"
        @toggle="toggleLifetimeGroup"
        @update-group-value="updateGroupValue"
        @apply-category="applyCategorySetting"
        @update-setting-value="updateSettingValue"
        @save-setting="saveLifetimeSetting"
      />
    </div>
    <div v-if="settingsError" class="settings-error">{{ settingsError }}</div>
  </section>
</template>

<script setup>
// Copyright (c) 2026 Yenshu
// SPDX-License-Identifier: MPL-2.0

import { useBridge } from "@/bridge"
import { BngCardHeading } from "@/common/components/base"
import { onMounted, onUnmounted, ref } from "vue"
import LifetimeSettingsGroup from "./LifetimeSettingsGroup.vue"
import { buildLifetimeGroups } from "./lifetimeSettings.js"
import { createLuaRunner } from "./luaBridge.js"
import { SETTINGS_RESET_EVENT } from "./settingsEvents.js"

const { api } = useBridge()
const lifetimeSettings = ref({})
const lifetimeSettingEntries = ref([])
const lifetimeSettingGroups = ref([])
const loading = ref(true)
const saving = ref(false)
const settingsError = ref("")
const settingsRevision = ref(0)
const runLua = createLuaRunner(api)

function toggleLifetimeGroup(group) {
  group.expanded = !group.expanded
}

function updateGroupValue(group, value) {
  group.value = value
}

function updateSettingValue(key, value) {
  lifetimeSettings.value[key] = value
}

async function writeLifetimeSetting(key, value) {
  const state = await runLua(`yenshu_collision_debris and yenshu_collision_debris.uiSet and yenshu_collision_debris.uiSet(${JSON.stringify(key)}, ${value}, ${settingsRevision.value}) or nil`)
  const acceptedValue = Number(state?.settings?.[key])
  if (state?.success && Number.isFinite(acceptedValue)) {
    lifetimeSettings.value = { ...lifetimeSettings.value, [key]: acceptedValue }
    return { success: true, saved: state.saved === true }
  }
  return { success: false, saved: false }
}

async function saveLifetimeSetting(key, value) {
  const numericValue = Number(value)
  if (!Number.isFinite(numericValue)) return

  saving.value = true
  settingsError.value = ""
  const result = await writeLifetimeSetting(key, numericValue)
  if (result.success) {
    if (!result.saved) settingsError.value = "Applied for this session, but the setting could not be saved."
  } else {
    settingsError.value = "The setting could not be applied."
  }
  saving.value = false
}

async function applyCategorySetting(group, value) {
  const numericValue = Number(value)
  if (!Number.isFinite(numericValue) || group.entries.length === 0) return

  const expectedRevision = settingsRevision.value
  const updates = group.entries.map(meta => `[${JSON.stringify(meta.key)}]=${numericValue}`).join(", ")
  saving.value = true
  settingsError.value = ""
  const state = await runLua(`yenshu_collision_debris and yenshu_collision_debris.uiSetLifetimes and yenshu_collision_debris.uiSetLifetimes({${updates}}, ${expectedRevision}) or nil`)
  if (settingsRevision.value === expectedRevision) {
    if (state?.success && state.settings) {
      const accepted = { ...lifetimeSettings.value }
      for (const meta of group.entries) {
        const acceptedValue = Number(state.settings[meta.key])
        if (Number.isFinite(acceptedValue)) accepted[meta.key] = acceptedValue
      }
      lifetimeSettings.value = accepted
      if (!state.saved) settingsError.value = "Applied for this session, but the category settings could not be saved."
    } else if (state?.reason !== "settings_reset") {
      settingsError.value = "The category settings could not be applied."
    }
  }
  saving.value = false
}

async function loadSettings() {
  loading.value = true
  settingsError.value = ""
  const state = await runLua("yenshu_collision_debris and yenshu_collision_debris.uiState and yenshu_collision_debris.uiState() or nil")
  if (state?.success && state.settings && state.meta) {
    const loadedSettings = {}
    for (const [key, value] of Object.entries(state.settings)) {
      const numericValue = Number(value)
      if (Number.isFinite(numericValue)) loadedSettings[key] = numericValue
    }
    lifetimeSettings.value = loadedSettings
    settingsRevision.value = Number(state.settingsRevision) || 0
    lifetimeSettingEntries.value = Object.entries(state.meta)
      .map(([key, meta]) => ({ key, ...meta }))
      .sort((a, b) => (a.order || 0) - (b.order || 0))
    lifetimeSettingGroups.value = buildLifetimeGroups(lifetimeSettingEntries.value, lifetimeSettings.value)
  } else {
    settingsError.value = "Collision Debris settings are unavailable."
  }
  loading.value = false
}

function reloadAfterReset() {
  loadSettings()
}

onMounted(() => {
  loadSettings()
  window.addEventListener(SETTINGS_RESET_EVENT, reloadAfterReset)
})

onUnmounted(() => {
  window.removeEventListener(SETTINGS_RESET_EVENT, reloadAfterReset)
})
</script>

<style lang="scss" scoped>
.lifetime-settings-card {
  display: flex;
  flex-direction: column;
  gap: 0.65rem;
  padding: 0;
  color: var(--bng-off-white);
}

.settings-list {
  display: flex;
  flex-direction: column;
  gap: 0.65rem;
  min-width: 0;
}

.settings-error {
  color: var(--bng-add-red-400);
  font-size: 0.84rem;
}
</style>
