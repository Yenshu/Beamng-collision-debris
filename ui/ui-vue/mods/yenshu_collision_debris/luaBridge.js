// Copyright (c) 2026 Yenshu
// SPDX-License-Identifier: MPL-2.0

export function createLuaRunner(api) {
  return code => new Promise(resolve => api.engineLua(code, resolve))
}
