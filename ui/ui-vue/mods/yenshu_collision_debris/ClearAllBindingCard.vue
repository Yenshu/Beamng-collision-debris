<template>
  <div class="controls-card">
    <section class="input-bindings-card">
      <BngCardHeading type="ribbon">Input bindings</BngCardHeading>

      <div class="controls-list">
        <div class="control-item">
          <div class="setting-copy">
            <strong>Clear all</strong>
            <div class="description">Bind in Options → Controls → Gameplay</div>
          </div>
          <BngBinding
            class="control-binding"
            action="yenshu_collision_debris_clear_all"
            show-unassigned
            unassigned-text="Not bound"
          />
        </div>
        <BngButton class="open-controls" @click="openControls">Open controls</BngButton>
      </div>
    </section>

    <ExperimentalFeaturesCard />
    <SettingsActionsCard />
  </div>
</template>

<script setup>
// Copyright (c) 2026 Yenshu
// SPDX-License-Identifier: MPL-2.0

import { BngBinding, BngButton, BngCardHeading } from "@/common/components/base"
import { useRouter } from "vue-router"
import ExperimentalFeaturesCard from "./ExperimentalFeaturesCard.vue"
import SettingsActionsCard from "./SettingsActionsCard.vue"

const router = useRouter()

function openControls() {
  router.push({ name: "options", params: { category: "controls" } })
}
</script>

<style lang="scss" scoped>
.controls-card {
  display: flex;
  flex-direction: column;
  gap: 0.55rem;
  padding: 0.5rem 0.55rem;
  color: var(--bng-off-white);
}

.input-bindings-card {
  display: flex;
  flex-direction: column;
  gap: 0.55rem;
  padding: 0;
}

.controls-list {
  display: flex;
  flex-direction: column;
  align-items: stretch;
  gap: 0.75rem;
  padding: 0.35rem 0.2rem 0.2rem;
}

.control-item {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto;
  align-items: center;
  gap: 0.75rem;
  width: 100%;
  min-width: 0;
}

.control-binding {
  max-width: 100%;
}

.open-controls {
  align-self: flex-end;
  margin-top: 0.1rem;
}

.setting-copy {
  min-width: 0;
}

strong {
  display: block;
  font-size: 0.93em;
  line-height: 1.15;
}

.description {
  margin-top: 0.1rem;
  color: var(--bng-cool-gray-300);
  font-size: 0.82em;
  line-height: 1.2;
}
</style>
