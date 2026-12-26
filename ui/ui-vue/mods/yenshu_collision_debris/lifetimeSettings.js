// Copyright (c) 2026 Yenshu
// SPDX-License-Identifier: MPL-2.0

// Pure lifetime-settings grouping helpers kept separate from the Vue presentation component.

export function clampNumber(value, min, max) {
  return Math.min(max, Math.max(min, value))
}

export function buildLifetimeGroups(entries, currentValues) {
  const groups = new Map()
  for (const meta of entries) {
    const key = meta.category || "other"
    if (!groups.has(key)) {
      groups.set(key, {
        key,
        label: meta.categoryLabel || "Other",
        order: meta.categoryOrder || 999,
        entries: [],
      })
    }
    groups.get(key).entries.push(meta)
  }

  return [...groups.values()]
    .sort((a, b) => a.order - b.order)
    .map(group => {
      const min = Math.max(...group.entries.map(meta => Number(meta.min) || 0))
      const max = Math.min(...group.entries.map(meta => Number(meta.max) || 600))
      const step = Math.max(...group.entries.map(meta => Number(meta.step) || 1))
      const values = group.entries
        .map(meta => Number(currentValues[meta.key]))
        .filter(Number.isFinite)
      const sharedValue = values.length === group.entries.length && values.every(value => value === values[0])
        ? values[0]
        : null
      return {
        ...group,
        min,
        max,
        step,
        value: sharedValue ?? clampNumber(60, min, max),
        expanded: false,
      }
    })
}

