// Copyright (c) 2026 Yenshu
// SPDX-License-Identifier: MPL-2.0

import { useBridge } from "@/bridge"

const { lua } = useBridge()

const BUTTON_ID = "collision-debris-clear-all-binding"
const BUTTON = {
  id: BUTTON_ID,
  tabId: "mods",
  label: "Collision Debris",
  icon: "wrench",
  componentName: "/ui/ui-vue/mods/yenshu_collision_debris/ClearAllBindingCard.vue",
  card2ComponentName: "/ui/ui-vue/mods/yenshu_collision_debris/ExperimentalFeaturesCard.vue",
}

export async function onLoad() {
  const result = await lua.extensions.ui_pause_actions.registerModButton(BUTTON)
  if (!result?.success) console.error("Collision Debris pause card registration failed", result)
}

export async function onUnload() {
  await lua.extensions.ui_pause_actions.unregisterModButton(BUTTON_ID)
}
