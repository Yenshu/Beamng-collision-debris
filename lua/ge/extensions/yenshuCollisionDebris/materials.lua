-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Runtime material registration for Collision Debris.
-- BeamNG binds a TSStatic material once when its shape resource is first loaded,
-- so these Material objects must exist before any debris or decal mesh is created.

local M = {}

local ID_PREFIX = "yenshu_collision_debris_"

local function assetName(name)
  return ID_PREFIX .. name
end

local function decalTextures(stem)
  local base = "/art/decals/collisionDebris/" .. stem
  return {
    color = base .. "_b.color.png",
    opacity = base .. "_o.data.png",
    roughness = base .. "_r.data.png",
    normal = base .. "_nm.normal.png",
  }
end

local DECAL_TEXTURES = {
  oil_a = decalTextures("oil_a"),
  oil_b = decalTextures("oil_b"),
  oil_c = decalTextures("oil_c"),
  oil_d = decalTextures("oil_d"),
  oil_medium = decalTextures("oil_medium"),
  coolant_pool = decalTextures("coolant_pool"),
  coolant_a = decalTextures("coolant_a"),
  coolant_b = decalTextures("coolant_b"),
  coolant_c = decalTextures("coolant_c"),
  coolant_d = decalTextures("coolant_d"),
  coolant_e = decalTextures("coolant_e"),
  coolant_medium = decalTextures("coolant_medium"),
  brake = decalTextures("brake_fluid"),
  micro_debris = decalTextures("micro_debris"),
  impact_chipped = decalTextures("impact_chipped"),
  impact_crushed = decalTextures("impact_crushed"),
  impact_spall = decalTextures("impact_spall"),
  scratch_a = decalTextures("scratch_a"),
  scratch_b = decalTextures("scratch_b"),
  scratch_c = decalTextures("scratch_c"),
}

local solidMaterials = {
  { name = assetName("debris_metal"), color = "0.42 0.44 0.47 1", metallic = 0.75, roughness = 0.34 },
  { name = assetName("debris_metal_dull"), color = "0.24 0.26 0.29 1", metallic = 0.55, roughness = 0.48 },
  { name = assetName("debris_plastic"), color = "0.11 0.11 0.12 1", metallic = 0.0, roughness = 0.56 },
  { name = assetName("debris_glass"), color = "0.56 0.64 0.67 0.45", metallic = 0.75, roughness = 0.0, translucent = true, translucentBlendOp = "PreMulAlpha", dynamicCubemap = true, castShadows = false, translucentRecvShadows = true },
  { name = assetName("debris_scrap"), color = "0.28 0.24 0.21 1", metallic = 0.35, roughness = 0.68 },
  { name = assetName("car_bumper"), color = "0.82 0.82 0.82 1", metallic = 0.0, roughness = 0.46, instanced = true },
  { name = assetName("car_panel"), color = "1 1 1 1", metallic = 0.12, roughness = 0.23, instanced = true },
  { name = assetName("car_grille"), color = "0.08 0.08 0.09 1", metallic = 0.02, roughness = 0.38 },
  { name = assetName("car_taillight"), color = "0.76 0.06 0.06 0.85", metallic = 0.0, roughness = 0.09, translucent = true },
  { name = assetName("coolant_droplet"), color = "0.03 0.68 0.43 0.62", metallic = 0.0, roughness = 0.03, translucent = true },
}
local function decalMaterial(name, textures, metallic, normalStrength)
  return {
    name = name,
    textures = textures,
    metallic = metallic,
    roughness = 1.0,
    normalStrength = normalStrength,
  }
end

local decalMaterials = {
  decalMaterial(assetName("decal_oil_a"), DECAL_TEXTURES.oil_a, 0.0, 0.18),
  decalMaterial(assetName("decal_oil_b"), DECAL_TEXTURES.oil_b, 0.0, 0.18),
  decalMaterial(assetName("decal_oil_c"), DECAL_TEXTURES.oil_c, 0.0, 0.18),
  decalMaterial(assetName("decal_oil_d"), DECAL_TEXTURES.oil_d, 0.0, 0.18),
  decalMaterial(assetName("decal_oil_medium"), DECAL_TEXTURES.oil_medium, 0.0, 0.18),
  decalMaterial(assetName("decal_coolant_pool"), DECAL_TEXTURES.coolant_pool, 0.0, 0.12),
  decalMaterial(assetName("decal_coolant_a"), DECAL_TEXTURES.coolant_a, 0.0, 0.12),
  decalMaterial(assetName("decal_coolant_b"), DECAL_TEXTURES.coolant_b, 0.0, 0.12),
  decalMaterial(assetName("decal_coolant_c"), DECAL_TEXTURES.coolant_c, 0.0, 0.12),
  decalMaterial(assetName("decal_coolant_d"), DECAL_TEXTURES.coolant_d, 0.0, 0.12),
  decalMaterial(assetName("decal_coolant_e"), DECAL_TEXTURES.coolant_e, 0.0, 0.12),
  decalMaterial(assetName("decal_coolant_medium"), DECAL_TEXTURES.coolant_medium, 0.0, 0.12),
  decalMaterial(assetName("decal_brake"), DECAL_TEXTURES.brake, 0.0, 0.12),
  decalMaterial(assetName("decal_micro_debris"), DECAL_TEXTURES.micro_debris, 0.08, 0.12),
  decalMaterial(assetName("decal_impact_chipped"), DECAL_TEXTURES.impact_chipped, 0.0, 0.35),
  decalMaterial(assetName("decal_impact_crushed"), DECAL_TEXTURES.impact_crushed, 0.0, 0.35),
  decalMaterial(assetName("decal_impact_spall"), DECAL_TEXTURES.impact_spall, 0.0, 0.35),
  decalMaterial(assetName("decal_scratch_a"), DECAL_TEXTURES.scratch_a, 0.05, 0.3),
  decalMaterial(assetName("decal_scratch_b"), DECAL_TEXTURES.scratch_b, 0.05, 0.3),
  decalMaterial(assetName("decal_scratch_c"), DECAL_TEXTURES.scratch_c, 0.05, 0.3),
}
local function setField(obj, field, value)
  obj:setField(field, 0, tostring(value))
end

local function setBool(obj, field, enabled)
  setField(obj, field, enabled and "1" or "0")
end

local function applyCommonFields(mat, spec)
  setField(mat, "mapTo", spec.name)
  setField(mat, "version", "1.5")
  setField(mat, "metallicFactor", spec.metallic or 0)
  setField(mat, "roughnessFactor", spec.roughness or 1)
  setBool(mat, "doubleSided", true)

  if spec.instanced then
    setBool(mat, "instanceDiffuse", true)
  end

  if spec.dynamicCubemap then
    setBool(mat, "dynamicCubemap", true)
  end
  if spec.castShadows ~= nil then
    setBool(mat, "castShadows", spec.castShadows)
  end

  if spec.translucent then
    setBool(mat, "translucent", true)
    setField(mat, "translucentBlendOp", spec.translucentBlendOp or "LerpAlpha")
    setBool(mat, "translucentZWrite", false)
    if spec.translucentRecvShadows then
      setBool(mat, "translucentRecvShadows", true)
    end
  end
end

local function applySpec(mat, spec)
  applyCommonFields(mat, spec)

  if spec.color then
    setField(mat, "baseColorFactor", spec.color)
  end

  if spec.textures then
    setField(mat, "baseColorMap", spec.textures.color)
    setField(mat, "opacityMap", spec.textures.opacity)
    setField(mat, "roughnessMap", spec.textures.roughness)
    setField(mat, "normalMap", spec.textures.normal)
    setField(mat, "normalMapStrength", spec.normalStrength or 0.15)
    setField(mat, "opacityMapUseUV", "0")
    setBool(mat, "translucent", true)
    setField(mat, "translucentBlendOp", "LerpAlpha")
    setBool(mat, "translucentZWrite", false)
    setBool(mat, "translucentRecvShadows", true)
    setBool(mat, "castShadows", false)
  end
end

local function ensureMaterial(spec)
  if not scenetree or not scenetree.findObject or not createObject then
    log("E", "yenshuCollisionDebris.materials", "Material API unavailable: scenetree/createObject missing")
    return false
  end

  local mat = scenetree.findObject(spec.name)
  local created = false
  if not mat then
    mat = createObject("Material")
    created = true
  end
  if not mat then
    log("E", "yenshuCollisionDebris.materials", "createObject('Material') returned nil for " .. spec.name)
    return false
  end

  applySpec(mat, spec)
  mat.canSave = false
  if created then
    mat:registerObject(spec.name)
  end

  return scenetree.findObject(spec.name) ~= nil
end

function M.ensureRegistered()
  local missing = {}
  for _, spec in ipairs(solidMaterials) do
    if not ensureMaterial(spec) then
      missing[#missing + 1] = spec.name
    end
  end
  for _, spec in ipairs(decalMaterials) do
    if not ensureMaterial(spec) then
      missing[#missing + 1] = spec.name
    end
  end

  if #missing > 0 then
    log("E", "yenshuCollisionDebris.materials", "Unable to register materials: " .. table.concat(missing, ", "))
    return false
  end
  return true
end

return M
