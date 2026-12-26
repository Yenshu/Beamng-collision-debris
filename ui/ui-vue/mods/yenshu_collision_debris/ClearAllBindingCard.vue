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

    <LifetimeSettingsCard />
    <SettingsActionsCard />
  </div>
</template>

<script setup>
// Copyright (c) 2026 Yenshu
// SPDX-License-Identifier: MPL-2.0

import { BngBinding, BngButton, BngCardHeading } from "@/common/components/base"
import { useRouter } from "vue-router"
import LifetimeSettingsCard from "./LifetimeSettingsCard.vue"
import SettingsActionsCard from "./SettingsActionsCard.vue"

const router = useRouter()

function openControls() {
  router.push({ name: "options", params: { category: "controls" } })
}
</script>

<style lang="scss" scoped>
:global(.layout-menu .menu-screen .menu-content .menu-content-card:not(.menu-content-card-2):has(.controls-card)) {
  width: clamp(36rem, 48vw, 56rem) !important;
  max-width: min(100%, 54vw);
}

.controls-card {
  display: flex;
  flex-direction: column;
  gap: 0.75rem;
  padding: 0.55rem;
  color: var(--bng-off-white);

  > section + section {
    border-top: 1px solid rgba(255, 255, 255, 0.16);
    padding-top: 0.65rem;
  }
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
  margin: 0.1rem 0 0;
  min-height: 1.9rem;
  padding: 0.25rem 0.75rem;
  font-size: 0.88rem;
  line-height: 1.2;
}

.setting-copy {
  min-width: 0;
}

strong {
  display: block;
  font-size: 0.95rem;
  line-height: 1.2;
}

.description {
  margin-top: 0.2rem;
  color: var(--bng-cool-gray-200, var(--bng-off-white));
  font-size: 0.84rem;
  line-height: 1.3;
}
</style>
