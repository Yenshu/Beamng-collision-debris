<template>
  <section class="settings-group">
    <div class="category-header">
      <button
        type="button"
        class="category-toggle"
        bng-nav-item
        :aria-expanded="group.expanded"
        :aria-controls="'collision-debris-settings-' + group.key"
        @click="toggleGroup"
      >
        <BngIcon
          class="category-chevron"
          :type="group.expanded ? icons.arrowLargeDown : icons.arrowLargeRight"
          aria-hidden="true"
        />
        <span>{{ group.label }}</span>
      </button>
      <div class="category-bulk">
        <span class="bulk-label">Set all</span>
        <BngSlider
          :model-value="group.value"
          class="category-slider"
          :min="group.min"
          :max="group.max"
          :step="group.step"
          :disabled="disabled"
          with-input
          unit="s"
          @update:modelValue="updateGroupValue"
          @valueChanged="applyCategory"
        />
      </div>
    </div>

    <div v-if="group.expanded" :id="'collision-debris-settings-' + group.key" class="category-settings">
      <BngRow v-for="meta in group.entries" :key="meta.key" class="setting-row">
        <template #label>
          <div class="setting-copy">
            <strong>{{ meta.label }}</strong>
            <div class="description">{{ meta.description }}</div>
          </div>
        </template>
        <BngSlider
          :model-value="values[meta.key]"
          class="lifetime-slider"
          :min="meta.min"
          :max="meta.max"
          :step="meta.step"
          :disabled="disabled"
          with-input
          :unit="meta.unit"
          @update:modelValue="value => updateSettingValue(meta.key, value)"
          @valueChanged="value => saveSetting(meta.key, value)"
        />
      </BngRow>
    </div>
  </section>
</template>

<script setup>
// Copyright (c) 2026 Yenshu
// SPDX-License-Identifier: MPL-2.0

import { BngIcon, BngRow, BngSlider, icons } from "@/common/components/base"

const props = defineProps({
  group: {
    type: Object,
    required: true,
  },
  values: {
    type: Object,
    required: true,
  },
  disabled: {
    type: Boolean,
    default: false,
  },
})

const emit = defineEmits([
  "toggle",
  "update-group-value",
  "apply-category",
  "update-setting-value",
  "save-setting",
])

function toggleGroup() {
  emit("toggle", props.group)
}

function updateGroupValue(value) {
  emit("update-group-value", props.group, value)
}

function applyCategory(value) {
  emit("apply-category", props.group, value)
}

function updateSettingValue(key, value) {
  emit("update-setting-value", key, value)
}

function saveSetting(key, value) {
  emit("save-setting", key, value)
}
</script>

<style lang="scss" scoped>
.settings-group {
  container-type: inline-size;
  display: flex;
  flex-direction: column;
}

.category-header {
  position: sticky;
  top: 0;
  z-index: 1;
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(min(15.5rem, 60%), min(22rem, 65%));
  align-items: center;
  gap: 0.6rem;
  padding: 0.42rem 0.55rem;
  background: rgb(54, 42, 42);
  border: 1px solid rgba(var(--bng-orange-300-rgb, 255, 137, 85), 0.36);
  border-radius: 0.3rem;
}

.category-toggle {
  display: flex;
  align-items: center;
  gap: 0.45rem;
  min-width: 0;
  padding: 0.2rem 0;
  color: var(--bng-cool-gray-100);
  background: none;
  border: none;
  font: inherit;
  font-size: 1rem;
  font-weight: 600;
  line-height: 1.2;
  text-align: left;
  cursor: pointer;
}

.category-toggle:hover,
.category-toggle:focus-visible {
  color: var(--bng-off-white);
}

.category-chevron {
  --bng-icon-size: 0.95em;
  flex-shrink: 0;
  color: var(--bng-cool-gray-300);
}

.category-bulk {
  display: grid;
  grid-template-columns: auto minmax(0, 1fr);
  align-items: center;
  gap: 0.45rem;
  min-width: 0;
}

.bulk-label {
  color: var(--bng-cool-gray-200, var(--bng-off-white));
  font-size: 0.95rem;
  white-space: nowrap;
}

.category-settings {
  display: flex;
  flex-direction: column;
  gap: 0.25rem;
  padding: 0.35rem 0.55rem 0.4rem;
}

.category-settings .setting-row {
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(0, 1.4fr);
  align-items: center;
  gap: 0.65rem;
  padding: 0.2rem 0;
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

.category-slider,
.lifetime-slider {
  width: 100%;
  min-width: 0;
  font-size: 0.95rem;

  :deep(.bng-slider-input) {
    min-width: 0;
  }

  :deep(input:not([type="range"])) {
    box-sizing: border-box;
    width: 3.6rem;
    min-width: 0;
    max-width: 100%;
    min-height: 0;
    height: 1.65rem;
    padding: 0.15rem 0.3rem;
    font-size: 0.9rem;
    line-height: 1.2;
  }
}

@container (max-width: 25rem) {
  .category-header,
  .category-settings .setting-row {
    grid-template-columns: minmax(0, 1fr);
  }
}
</style>
