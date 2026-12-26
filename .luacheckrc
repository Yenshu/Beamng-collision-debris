-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

std = "lua51"
max_line_length = false
unused_args = false

-- BeamNG injects these objects and callbacks into Game Engine/Vehicle Lua.
globals = {
  "be",
  "beamstate",
  "castRayStatic",
  "ColorF",
  "core_environment",
  "core_terrain",
  "createObject",
  "damageTracker",
  "Engine",
  "extensions",
  "FS",
  "getObjectByID",
  "getPlayerVehicle",
  "loadJsonMaterialsFile",
  "log",
  "obj",
  "onNodeCollision",
  "physicsDt",
  "powertrain",
  "quat",
  "quatFromDir",
  "quatFromEuler",
  "scenetree",
  "setExtensionUnloadMode",
  "v",
  "vec3",
  "wheels",
}
