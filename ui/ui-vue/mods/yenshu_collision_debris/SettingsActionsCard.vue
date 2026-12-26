<template>
  <section class="settings-actions-card">
    <BngCardHeading type="ribbon">Settings actions</BngCardHeading>

    <div class="action-description">Restore all Collision Debris settings to their default values.</div>
    <div class="bulk-action-grid">
      <BngButton class="rail-action-button" :accent="ACCENTS.custom_old" :disabled="resetting" @click="resetDefaults">
        <BngIcon class="icon" type="restart" />
        <span class="button-label">Reset all settings</span>
      </BngButton>
    </div>
    <div v-if="resetMessage" class="reset-message" :class="{ error: resetFailed }">{{ resetMessage }}</div>
  </section>
</template>

<script setup>
// Copyright (c) 2026 Yenshu
// SPDX-License-Identifier: MPL-2.0

import { useBridge } from "@/bridge"
import { ACCENTS, BngButton, BngCardHeading, BngIcon } from "@/common/components/base"
import { ref } from "vue"
import { createLuaRunner } from "./luaBridge.js"
import { SETTINGS_RESET_EVENT } from "./settingsEvents.js"

const { api } = useBridge()
const resetting = ref(false)
const resetMessage = ref("")
const resetFailed = ref(false)
const runLua = createLuaRunner(api)

async function resetDefaults() {
  resetting.value = true
  resetMessage.value = ""
  resetFailed.value = false
  const state = await runLua("yenshu_collision_debris and yenshu_collision_debris.uiResetDefaults and yenshu_collision_debris.uiResetDefaults() or nil")
  if (state?.success) {
    window.dispatchEvent(new CustomEvent(SETTINGS_RESET_EVENT))
    if (state.saved) {
      resetMessage.value = "Default settings restored."
    } else {
      resetMessage.value = "Defaults applied for this session, but they could not be saved."
      resetFailed.value = true
    }
  } else {
    resetMessage.value = "The settings could not be reset."
    resetFailed.value = true
  }
  resetting.value = false
}
</script>

<style lang="scss" scoped>
.settings-actions-card {
  display: flex;
  flex-direction: column;
  gap: 0.55rem;
  padding: 0;
  color: var(--bng-off-white);
}

.bulk-action-grid {
  display: flex;
  gap: 0.5rem;
}

.rail-action-button {
  --bng-icon-size: 1.5em;
  --bng-content-align: center;

  width: 14rem;
  min-height: 2.5em;
  margin: 0;
  padding: 0.45em 0.65em 0.5em;
  justify-content: flex-start;
  gap: 0.5em;
  border: 0.0625rem solid rgba(150, 145, 154, 0.72);
  border-radius: var(--bng-corners-1);
  background: linear-gradient(90deg, rgb(123, 73, 45) 0%, rgb(55, 58, 69) 100%);
  color: var(--bng-off-white);
  text-align: left;

  .button-label {
    font-size: 0.9em;
    line-height: 1.15;
    white-space: nowrap;
  }

  &:hover:not(:disabled) {
    border-color: rgba(174, 168, 176, 0.82);
    background: linear-gradient(90deg, rgb(134, 80, 50) 0%, rgb(62, 65, 76) 100%);
  }

  &:active:not(:disabled) {
    border-color: rgba(150, 145, 154, 0.72);
    background: linear-gradient(90deg, rgb(108, 65, 42) 0%, rgb(49, 52, 62) 100%);
  }

  &:disabled {
    opacity: 0.55;
  }

  :deep(.background) {
    border: none;
    border-radius: inherit;
    background: inherit;
    opacity: 1;
  }
}

.action-description {
  max-width: 20rem;
  color: var(--bng-off-white);
  font-size: 0.93em;
  font-weight: 700;
  line-height: 1.15;
}

.reset-message {
  color: var(--bng-cool-gray-300);
  font-size: 0.82em;
  line-height: 1.2;
}

.reset-message.error {
  color: var(--bng-add-red-400);
}
</style>
