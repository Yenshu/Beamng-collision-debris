#!/usr/bin/env python3
# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

"""Generates low-poly Collada debris meshes and PBR ground decal textures."""

from assetgen.decals_reviewed_fluids import (
    generate_coolant_pool_decal,
    generate_large_coolant_decal,
    generate_large_oil_decal,
    generate_medium_coolant_decal,
    generate_medium_oil_decal,
    generate_reviewed_brake_fluid_decal,
    generate_small_coolant_decal,
    generate_small_oil_decal,
)
from assetgen.decals_roof import generate_roof_scrape_track, generate_surface_roof_scrape
from assetgen.decals_impact import generate_impact_decal
from assetgen.decals_micro_debris import generate_micro_debris_decal
from assetgen.decals_scratch import generate_scratch_decal
from assetgen.meshes import generate_meshes
from assetgen.particles import generate_liquid_droplet_sprite
from assetgen.paths import DECALS_DIR, SHAPES_DIR


def main() -> None:
    generate_meshes()
    generate_small_oil_decal(DECALS_DIR / "oil_a", "oil_small_a.png")
    generate_small_oil_decal(DECALS_DIR / "oil_b", "oil_small_b.png")
    generate_large_oil_decal(DECALS_DIR / "oil_c", "oil_large_c.png")
    generate_large_oil_decal(DECALS_DIR / "oil_d", "oil_large_d.png")
    generate_medium_oil_decal(DECALS_DIR / "oil_medium")
    generate_coolant_pool_decal(DECALS_DIR / "coolant_pool")
    generate_small_coolant_decal(DECALS_DIR / "coolant_a", "coolant_small_a.png")
    generate_small_coolant_decal(DECALS_DIR / "coolant_b", "coolant_small_b.png")
    generate_small_coolant_decal(DECALS_DIR / "coolant_c", "coolant_small_c.png")
    generate_large_coolant_decal(DECALS_DIR / "coolant_d", "coolant_large_d.png")
    generate_large_coolant_decal(DECALS_DIR / "coolant_e", "coolant_large_e.png")
    generate_medium_coolant_decal(DECALS_DIR / "coolant_medium")
    generate_micro_debris_decal(DECALS_DIR / "micro_debris", seed=432)
    generate_impact_decal(DECALS_DIR / "impact_chipped", "impact_chipped")
    generate_impact_decal(DECALS_DIR / "impact_crushed", "impact_crushed")
    generate_impact_decal(DECALS_DIR / "impact_spall", "impact_spall")
    generate_reviewed_brake_fluid_decal(DECALS_DIR / "brake_fluid")
    generate_scratch_decal(DECALS_DIR / "scratch_a", seed=211, variant=0)
    generate_scratch_decal(DECALS_DIR / "scratch_b", seed=212, variant=1)
    generate_scratch_decal(DECALS_DIR / "scratch_c", seed=213, variant=2)
    generate_roof_scrape_track(DECALS_DIR / "roof_scrape_b.color.png", seed=331)
    for index, surface in enumerate(("dirt", "mud", "gravel", "grass", "sand", "snow", "ice")):
        generate_surface_roof_scrape(DECALS_DIR / f"roof_scrape_{surface}_b.color.png", surface, seed=340 + index)
    generate_liquid_droplet_sprite(SHAPES_DIR.parent / "particles" / "yenshu_collision_debris" / "liquid_droplet_b.color.png")
    print(f"Generated {len(list(SHAPES_DIR.glob('*.dae')))} DAE meshes in {SHAPES_DIR} and {len(list(DECALS_DIR.glob('*_b.color.png')))} PBR decal texture pairs in {DECALS_DIR}")


if __name__ == "__main__":
    main()
