<template>
  <section class="experimental-features-card">
    <BngCardHeading type="ribbon">Experimental features</BngCardHeading>

    <div class="feature-list">
      <div v-for="feature in featureEntries" :key="feature.key" class="feature-row">
        <div class="feature-copy">
          <strong>{{ feature.label }}</strong>
          <div class="description">{{ feature.description }}</div>
        </div>
        <BngSwitch
          class="feature-switch"
          :model-value="featureValues[feature.key] === true"
          :disabled="loading || saving"
          @update:model-value="value => saveFeature(feature.key, value)"
        />
      </div>
    </div>
    <div v-if="featureMessage" class="feature-message" :class="{ error: featureError }">{{ featureMessage }}</div>
  </section>
</template>

<script setup>
// Copyright (c) 2026 Yenshu
// SPDX-License-Identifier: MPL-2.0

import { useBridge } from "@/bridge"
import { BngCardHeading, BngSwitch } from "@/common/components/base"
import { onMounted, onUnmounted, ref } from "vue"
import { createLuaRunner } from "./luaBridge.js"
import { SETTINGS_RESET_EVENT } from "./settingsEvents.js"

const { api } = useBridge()
const loading = ref(true)
const saving = ref(false)
const featureValues = ref({})
const featureEntries = ref([])
const featureMessage = ref("")
const featureError = ref(false)
const settingsRevision = ref(0)
const runLua = createLuaRunner(api)

function applyState(state) {
  const values = {}
  for (const [key, value] of Object.entries(state.experimentalFeatures || {})) {
    values[key] = value === true
  }
  featureValues.value = values
  settingsRevision.value = Number(state.settingsRevision) || 0
  featureEntries.value = Object.entries(state.experimentalFeatureMeta || {})
    .map(([key, meta]) => ({ key, ...meta }))
    .sort((a, b) => (a.order || 0) - (b.order || 0))
}

async function loadFeatures() {
  loading.value = true
  featureMessage.value = ""
  featureError.value = false
  const state = await runLua("yenshu_collision_debris and yenshu_collision_debris.uiState and yenshu_collision_debris.uiState() or nil")
  if (state?.success && state.experimentalFeatures && state.experimentalFeatureMeta) {
    applyState(state)
  } else {
    featureMessage.value = "Experimental feature settings are unavailable."
    featureError.value = true
  }
  loading.value = false
}

async function saveFeature(key, value) {
  saving.value = true
  featureMessage.value = ""
  featureError.value = false
  const state = await runLua(`yenshu_collision_debris and yenshu_collision_debris.uiSet and yenshu_collision_debris.uiSet(${JSON.stringify(key)}, ${value ? "true" : "false"}, ${settingsRevision.value}) or nil`)
  if (state?.success && typeof state.experimentalFeatures?.[key] === "boolean") {
    featureValues.value = { ...featureValues.value, [key]: state.experimentalFeatures[key] }
    if (!state.saved) {
      featureMessage.value = "Applied for this session, but the setting could not be saved."
      featureError.value = true
    }
  } else {
    featureMessage.value = "The experimental feature setting could not be applied."
    featureError.value = true
  }
  saving.value = false
}

onMounted(() => {
  loadFeatures()
  window.addEventListener(SETTINGS_RESET_EVENT, loadFeatures)
})

onUnmounted(() => {
  window.removeEventListener(SETTINGS_RESET_EVENT, loadFeatures)
})
</script>

<style lang="scss" scoped>
:global(.layout-menu .menu-screen .menu-content .menu-content-card.menu-content-card-2:has(.experimental-features-card)) {
  width: clamp(14rem, 17vw, 20rem) !important;
  max-width: min(100%, 25vw);
}

.experimental-features-card {
  display: flex;
  flex-direction: column;
  gap: 0.55rem;
  padding: 0.55rem;
  color: var(--bng-off-white);
}

.feature-list {
  display: flex;
  flex-direction: column;
  gap: 0.65rem;
}

.feature-row {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto;
  align-items: center;
  gap: 1rem;
}

.feature-copy {
  min-width: 0;
}

.feature-switch {
  margin-right: 0.25rem;
  transform: scale(1.3);
  transform-origin: right center;
}

strong {
  display: block;
  font-size: 0.95rem;
  line-height: 1.2;
}

.description {
  margin-top: 0.2rem;
}

.description,
.feature-message {
  color: var(--bng-cool-gray-200, var(--bng-off-white));
  font-size: 0.84rem;
  line-height: 1.3;
}

.feature-message.error {
  color: var(--bng-add-red-400);
}
</style>
