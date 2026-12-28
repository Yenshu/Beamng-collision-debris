-- Copyright (c) 2026 Yenshu
-- SPDX-License-Identifier: MPL-2.0

-- Tunable configuration for the Game Engine collision debris mod.

local HIDDEN_POSITION = { x = 0, y = 0, z = -10000 }

local M = {
  enabled = true,

  -- Low-poly TSStatic debris ring-buffer pools
  debris = {
    -- Shared ballistic physics and hidden-object placement for pooled debris.
    gravity = -9.81,
    airDrag = 0.25,
    maxFlightSeconds = 6.0,
    hiddenPosition = HIDDEN_POSITION,

    -- Confirmed window/light glass breakage uses this dedicated pool only.
    glass = {
      poolSize = 48,
      minPiecesPerImpact = 4,
      maxPiecesPerImpact = 10,
      bounceRestitution = 0.3,
      bounceFriction = 0.55,
      maxBounces = 2,
      groundOffset = 0.025,
      settleTilt = 0.18,
      minScale = 0.55,
      maxScale = 1.05,
      minUpwardSpeed = 1.6,
      maxUpwardSpeed = 4.4,
      horizontalSpread = 3.2,
      velocityInherit = 0.28,
      spinSpeed = 8.0,
      maxFlightSeconds = 5.0,
      shapes = {
        "art/shapes/collisionDebris/shard_glass.dae",
        "art/shapes/collisionDebris/shard_glass.dae",
        "art/shapes/collisionDebris/bit_glass.dae",
      },
    },

    -- Medium car-part chunks and shards that fly off on impact.
    -- Panel/bumper materials use per-instance vehicle paint tinting.
    medium = {
      poolSize = 56,
      minPiecesPerImpact = 1,
      maxPiecesPerImpact = 8,
      minIntensity = 0.2,
      bounceRestitution = 0.26,
      bounceFriction = 0.52,
      maxBounces = 2,
      groundOffset = 0.025,
      settleTilt = 0.06,
      minScale = 0.8,
      maxScale = 1.0,
      minUpwardSpeed = 1.4,
      maxUpwardSpeed = 4.2,
      horizontalSpread = 3.8,
      velocityInherit = 0.42,
      spinSpeed = 5.5,
      maxFlightSeconds = 8.0,
      shapes = {
        "art/shapes/collisionDebris/part_bumper_corner.dae",
        "art/shapes/collisionDebris/shard_metal.dae",
        "art/shapes/collisionDebris/part_fender_panel.dae",
        "art/shapes/collisionDebris/shard_plastic.dae",
        "art/shapes/collisionDebris/part_grille_trim.dae",
        "art/shapes/collisionDebris/chunk_scrap.dae",
        "art/shapes/collisionDebris/part_taillight.dae",
        "art/shapes/collisionDebris/part_mirror_cap.dae",
      },
    },

    -- Rare full body-panel pieces. Impact intensity controls whether any spawn;
    -- they slide briefly after landing.
    large = {
      poolSize = 12,
      minPiecesPerImpact = 1,
      maxPiecesPerImpact = 2,
      minIntensity = 0.18,
      spawnChanceBase = 0.22,
      spawnChanceIntensity = 0.75,
      bounceRestitution = 0.22,
      bounceFriction = 0.48,
      maxBounces = 2,
      groundOffset = 0.025,
      settleTilt = 0.015,
      minScale = 0.85,
      maxScale = 1.0,
      minUpwardSpeed = 1.2,
      maxUpwardSpeed = 3.5,
      horizontalSpread = 3.0,
      velocityInherit = 0.48,
      spinSpeed = 3.8,
      maxFlightSeconds = 11.0,
      slide = true,
      shapes = {
        "art/shapes/collisionDebris/big_panel_shard_a.dae",
        "art/shapes/collisionDebris/big_panel_shard_b.dae",
        "art/shapes/collisionDebris/big_panel_shard_c.dae",
        "art/shapes/collisionDebris/big_bumper_shard.dae",
      },
    },

    -- Dense small scatter left along the vehicle's post-impact direction
    smallScatter = {
      poolSize = 220,
      minPiecesPerImpact = 14,
      maxPiecesPerImpact = 32,
      minForwardRadius = 0.45,
      maxForwardRadius = 2.75,
      minLateralRadius = 0.35,
      maxLateralRadius = 0.85,
      forwardScatterFraction = 0.72,
      metalLowIntensity = 0.35,
      metalMediumIntensity = 0.70,
      metalUseChanceLow = 0.35,
      metalUseChanceMedium = 0.70,
      groundOffset = 0.012,
      shapes = {
        { path = "art/shapes/collisionDebris/bit_trim_shell.dae", minScale = 0.70, maxScale = 1.05 },
        { path = "art/shapes/collisionDebris/bit_trim_shell.dae", minScale = 0.70, maxScale = 1.05 },
        { path = "art/shapes/collisionDebris/bit_trim_shell.dae", minScale = 0.70, maxScale = 1.05 },
        { path = "art/shapes/collisionDebris/bit_plastic_clip.dae", minScale = 0.75, maxScale = 1.20 },
        { path = "art/shapes/collisionDebris/bit_paint_flake.dae", minScale = 0.55, maxScale = 1.00, paintTinted = true },
        { path = "art/shapes/collisionDebris/bit_metal_sliver.dae", minScale = 0.55, maxScale = 0.90, debrisKind = "metal" },
        { path = "art/shapes/collisionDebris/bit_metal_tab.dae", minScale = 0.55, maxScale = 0.90, debrisKind = "metal" },
      },
    },
  },

  -- Experimental features are opt-in because their behavior is not final.
  -- Keep entries data-driven so future experimental layers use the same settings path.
  experimentalFeatures = {
    liquidImpactSpray = {
      default = false,
      order = 10,
      label = "Liquid impact spray",
      description = "Experimental oil and coolant droplets emitted by strong body collisions. Collision damage evidence is not final.",
    },
    roofSlideTracks = {
      default = false,
      order = 20,
      label = "Roof-slide tracks",
      description = "Experimental continuous scrape and paint-transfer tracks while sliding upside down.",
    },
  },

  -- UI-only grouping metadata for lifetime settings. Category identity stays generic;
  -- per-setting entries only reference one of these keys.
  lifetimeCategories = {
    debris = { label = "Debris", order = 10 },
    decals = { label = "Decals & tracks", order = 20 },
  },

  -- User-adjustable despawn lifetimes. Each entry declares the config path it controls;
  -- settings.lua applies them generically instead of using per-group branches.
  lifetimeSettings = {
    mediumDebrisLifetimeSeconds = {
      target = { "debris", "medium" },
      category = "debris",
      min = 1.0,
      max = 600.0,
      step = 0.5,
      default = 120.0,
      order = 20,
      unit = "s",
      label = "Medium debris",
      description = "Medium fragments and shards thrown off during impacts.",
    },
    largeDebrisLifetimeSeconds = {
      target = { "debris", "large" },
      category = "debris",
      min = 1.0,
      max = 600.0,
      step = 0.5,
      default = 180.0,
      order = 30,
      unit = "s",
      label = "Large debris",
      description = "Large vehicle fragments thrown off during impacts.",
    },
    smallScatterLifetimeSeconds = {
      target = { "debris", "smallScatter" },
      category = "debris",
      min = 5.0,
      max = 600.0,
      step = 5.0,
      default = 600.0,
      order = 10,
      unit = "s",
      label = "Small debris",
      description = "Tiny fragments scattered around crash sites.",
    },
    glassDebrisLifetimeSeconds = {
      target = { "debris", "glass" },
      category = "debris",
      min = 5.0,
      max = 600.0,
      step = 5.0,
      default = 600.0,
      order = 40,
      unit = "s",
      label = "Glass debris",
      description = "Broken glass scattered during impacts.",
    },
    impactDecalLifetimeSeconds = {
      target = { "decals" },
      category = "decals",
      min = 5.0,
      max = 600.0,
      step = 5.0,
      default = 600.0,
      order = 50,
      unit = "s",
      label = "Impact decals",
      description = "Fluid spills and impact marks left on the ground.",
    },
    scrapeMarkLifetimeSeconds = {
      target = { "decals" },
      category = "decals",
      field = "scratchLifetimeSeconds",
      min = 5.0,
      max = 600.0,
      step = 5.0,
      default = 300.0,
      order = 60,
      unit = "s",
      label = "Scrape marks",
      description = "Scrapes left while vehicles slide across the ground.",
    },
    roofTrackLifetimeSeconds = {
      target = { "roofTracks" },
      category = "decals",
      min = 5.0,
      max = 600.0,
      step = 5.0,
      default = 180.0,
      order = 70,
      unit = "s",
      label = "Roof-slide tracks",
      description = "Tracks left while a vehicle slides on its roof.",
    },
  },

  -- Continuous projected roof-slide marks. These use BeamNG dynamic decals,
  -- which are render-only and resubmitted per frame for their limited lifetime.
  roofTracks = {
    maxSegments = 320,
    fadeOutSeconds = 8,
    groundOffset = 0.025,
    segmentOverlap = 0.010,
    maxSegmentLength = 8.0,
    projectionDepth = 0.75,
    fadeStart = 140,
    fadeEnd = 210,
    texture = "art/decals/collisionDebris/roof_scrape_b.color.png",
    surfaceTextures = {
      asphalt = "art/decals/collisionDebris/roof_scrape_b.color.png",
      dirt = "art/decals/collisionDebris/roof_scrape_dirt_b.color.png",
      mud = "art/decals/collisionDebris/roof_scrape_mud_b.color.png",
      gravel = "art/decals/collisionDebris/roof_scrape_gravel_b.color.png",
      grass = "art/decals/collisionDebris/roof_scrape_grass_b.color.png",
      sand = "art/decals/collisionDebris/roof_scrape_sand_b.color.png",
      snow = "art/decals/collisionDebris/roof_scrape_snow_b.color.png",
      ice = "art/decals/collisionDebris/roof_scrape_ice_b.color.png",
    },
  },
  -- Tiny visible coolant droplets. These are full TSStatic objects rather than
  -- stock spray emitters so they can be sparse, cyan, and computationally negligible.
  coolantDrips = {
    poolSize = 16,
    gravity = -9.81,
    groundOffset = 0.025,
    hiddenPosition = HIDDEN_POSITION,
    shape = "art/shapes/collisionDebris/coolant_droplet.dae",
  },

  -- Ground impact decals rendered as pooled PBR TSStatic quads (works on all maps including Small Grid GroundPlane)
  decals = {
    maxActive = 106,
    microDebrisMinDistance = 0.8, -- meters: avoids stacking duplicate micro-debris decals at the exact same spot
    impactDamageMinDistance = 0.55,
    impactScatterRadius = 1.35,
    scratchMinDistance = 0.45,
    fluidClusterMinDistance = 0.35,
    oilImpactMinimumFactor = 0.5,
    poolSizes = {
      oil_a = 5,
      oil_b = 5,
      oil_c = 5,
      oil_d = 5,
      oil_medium = 5,
      coolant_pool = 6,
      coolant_a = 3,
      coolant_b = 3,
      coolant_c = 3,
      coolant_d = 3,
      coolant_e = 3,
      coolant_medium = 3,
      brake = 6,
      micro_debris = 12,
      impact_chipped = 5,
      impact_crushed = 4,
      impact_spall = 3,
      scratch_a = 9,
      scratch_b = 9,
      scratch_c = 9,
    },
    minRadius = 1.6,
    maxRadius = 3.8,
    groundOffset = 0.025, -- meters above surface to prevent z-fighting
    hiddenPosition = HIDDEN_POSITION,
    shapes = {
      oil_a = "art/shapes/collisionDebris/decal_oil_a.dae",
      oil_b = "art/shapes/collisionDebris/decal_oil_b.dae",
      oil_c = "art/shapes/collisionDebris/decal_oil_c.dae",
      oil_d = "art/shapes/collisionDebris/decal_oil_d.dae",
      oil_medium = "art/shapes/collisionDebris/decal_oil_medium.dae",
      coolant_pool = "art/shapes/collisionDebris/decal_coolant_pool.dae",
      coolant_a = "art/shapes/collisionDebris/decal_coolant_a.dae",
      coolant_b = "art/shapes/collisionDebris/decal_coolant_b.dae",
      coolant_c = "art/shapes/collisionDebris/decal_coolant_c.dae",
      coolant_d = "art/shapes/collisionDebris/decal_coolant_d.dae",
      coolant_e = "art/shapes/collisionDebris/decal_coolant_e.dae",
      coolant_medium = "art/shapes/collisionDebris/decal_coolant_medium.dae",
      brake = "art/shapes/collisionDebris/decal_brake.dae",
      micro_debris = "art/shapes/collisionDebris/decal_micro_debris.dae",
      impact_chipped = "art/shapes/collisionDebris/decal_impact_chipped.dae",
      impact_crushed = "art/shapes/collisionDebris/decal_impact_crushed.dae",
      impact_spall = "art/shapes/collisionDebris/decal_impact_spall.dae",
      scratch_a = "art/shapes/collisionDebris/decal_scratch_a.dae",
      scratch_b = "art/shapes/collisionDebris/decal_scratch_b.dae",
      scratch_c = "art/shapes/collisionDebris/decal_scratch_c.dae",
    },
  }
}

-- Runtime lifetime fields are initialized from the same user-facing defaults
-- that settings.lua later overrides with stored player values.
for _, definition in pairs(M.lifetimeSettings) do
  local target = M
  for _, pathKey in ipairs(definition.target or {}) do
    target = target and target[pathKey]
  end
  if type(target) == "table" then
    target[definition.field or "lifetimeSeconds"] = definition.default
  end
end

return M
