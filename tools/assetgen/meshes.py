# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

"""Collision debris and decal mesh generation."""

from __future__ import annotations

import math

from assetgen.mesh_utils import (
    build_box_mesh,
    build_prism_mesh,
    combine_meshes,
    scale_mesh,
    write_collada,
    write_collada_quad,
)
from assetgen.paths import SHAPES_DIR

def build_coolant_droplet_mesh(segments: int = 10) -> tuple[list[tuple[float, float, float]], list[tuple[int, int, int]]]:
    """Builds a small vertical teardrop, exaggerated enough to read at gameplay distance."""
    ring_specs = [
        (-0.030, 0.004),
        (-0.023, 0.010),
        (-0.006, 0.0135),
        (0.012, 0.010),
        (0.026, 0.004),
    ]
    verts: list[tuple[float, float, float]] = []
    ring_indices: list[list[int]] = []
    for z, radius in ring_specs:
        indices = []
        for i in range(segments):
            angle = 2.0 * math.pi * i / segments
            indices.append(len(verts))
            verts.append((radius * math.cos(angle), radius * math.sin(angle), z))
        ring_indices.append(indices)

    bottom_index = len(verts)
    verts.append((0.0, 0.0, -0.036))
    top_index = len(verts)
    verts.append((0.0, 0.0, 0.037))

    tris: list[tuple[int, int, int]] = []
    first = ring_indices[0]
    for i in range(segments):
        tris.append((bottom_index, first[(i + 1) % segments], first[i]))
    for ring_index in range(len(ring_indices) - 1):
        lower = ring_indices[ring_index]
        upper = ring_indices[ring_index + 1]
        for i in range(segments):
            ni = (i + 1) % segments
            tris.append((lower[i], upper[i], upper[ni]))
            tris.append((lower[i], upper[ni], lower[ni]))
    last = ring_indices[-1]
    for i in range(segments):
        tris.append((last[i], top_index, last[(i + 1) % segments]))
    return verts, tris


def generate_meshes() -> None:
    SHAPES_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Bent sheet-metal shard (~16cm x 10cm)
    metal_ring = [
        (-0.080, -0.035, 0.006),
        (0.015, -0.052, 0.014),
        (0.085, -0.012, 0.004),
        (0.055, 0.048, 0.012),
        (-0.030, 0.055, 0.018),
        (-0.075, 0.018, 0.008),
    ]
    write_collada(SHAPES_DIR / "shard_metal.dae", "shard_metal", "debris_metal", *build_prism_mesh(metal_ring, 0.006))

    # 2. Bumper / trim plastic fragment (~13cm x 8cm)
    plastic_ring = [
        (-0.065, -0.025, 0.008),
        (0.035, -0.042, 0.012),
        (0.068, 0.010, 0.006),
        (0.020, 0.044, 0.010),
        (-0.055, 0.030, 0.008),
    ]
    write_collada(SHAPES_DIR / "shard_plastic.dae", "shard_plastic", "debris_plastic", *build_prism_mesh(plastic_ring, 0.010))

    # 3. Faceted glass shard (~6cm x 5cm)
    glass_ring = [
        (-0.032, -0.018, 0.004),
        (0.022, -0.026, 0.005),
        (0.034, 0.014, 0.004),
        (-0.010, 0.028, 0.005),
    ]
    write_collada(SHAPES_DIR / "shard_glass.dae", "shard_glass", "debris_glass", *build_prism_mesh(glass_ring, 0.005))

    # 4. Compact mechanical scrap chunk (~8cm x 6cm)
    scrap_ring = [
        (-0.040, -0.028, 0.018),
        (0.032, -0.030, 0.020),
        (0.044, 0.018, 0.016),
        (-0.018, 0.034, 0.022),
        (-0.042, 0.012, 0.018),
    ]
    write_collada(SHAPES_DIR / "chunk_scrap.dae", "chunk_scrap", "debris_scrap", *build_prism_mesh(scrap_ring, 0.022))

    # --- Larger car-part debris chunks ---
    # 5. Swept bumper corner chunk (~17cm x 8cm, convex for clean fan triangulation)
    bumper_ring = [
        (-0.24, -0.10, 0.04),
        (0.14, -0.11, 0.02),
        (0.24, -0.02, -0.03),
        (0.21, 0.11, -0.05),
        (0.02, 0.10, 0.01),
        (-0.22, 0.03, 0.05),
    ]
    write_collada(SHAPES_DIR / "part_bumper_corner.dae", "part_bumper_corner", "car_bumper", *scale_mesh(build_prism_mesh(bumper_ring, 0.09), 0.35, 0.35, 0.25))

    # 6. Bent sheet-metal fender / door panel strip (~18cm x 10cm)
    fender_ring = [
        (-0.26, -0.11, 0.02),
        (0.04, -0.14, 0.05),
        (0.26, -0.08, 0.01),
        (0.23, 0.12, -0.02),
        (-0.04, 0.14, 0.03),
        (-0.25, 0.09, -0.01),
    ]
    write_collada(SHAPES_DIR / "part_fender_panel.dae", "part_fender_panel", "car_panel", *scale_mesh(build_prism_mesh(fender_ring, 0.018), 0.35, 0.35, 0.25))

    # 7. Front grille / body molding bar (~20cm x 3cm)
    grille_ring = [
        (-0.28, -0.045, 0.01),
        (0.28, -0.050, 0.015),
        (0.26, 0.048, 0.01),
        (-0.26, 0.045, 0.005),
    ]
    write_collada(SHAPES_DIR / "part_grille_trim.dae", "part_grille_trim", "car_grille", *scale_mesh(build_prism_mesh(grille_ring, 0.042), 0.35, 0.35, 0.25))

    # 8. Angular red taillight lens housing (~11cm x 6cm)
    taillight_ring = [
        (-0.15, -0.07, 0.02),
        (0.14, -0.08, 0.03),
        (0.16, 0.05, 0.01),
        (-0.06, 0.08, 0.02),
        (-0.16, 0.03, 0.01),
    ]
    write_collada(SHAPES_DIR / "part_taillight.dae", "part_taillight", "car_taillight", *scale_mesh(build_prism_mesh(taillight_ring, 0.075), 0.35, 0.35, 0.25))

    # 9. Chunky side-mirror / trim housing (~9cm x 6cm)
    mirror_ring = [
        (-0.12, -0.06, 0.02),
        (0.10, -0.08, 0.03),
        (0.13, 0.03, 0.02),
        (0.04, 0.09, 0.04),
        (-0.10, 0.06, 0.02),
    ]
    write_collada(SHAPES_DIR / "part_mirror_cap.dae", "part_mirror_cap", "car_panel", *scale_mesh(build_prism_mesh(mirror_ring, 0.095), 0.35, 0.35, 0.25))

    # --- Big body-panel debris (rare, high-energy impacts) ---
    # 10. Bent hood-sized sheet-metal panel (~0.39m x 0.28m, thin bodywork)
    hood_ring = [
        (-0.62, -0.43, 0.02),
        (0.55, -0.47, 0.04),
        (0.65, -0.15, 0.06),
        (0.60, 0.42, 0.02),
        (-0.50, 0.47, 0.05),
        (-0.66, 0.10, 0.07),
    ]
    hood_mesh = combine_meshes(
        build_prism_mesh(hood_ring, 0.045),
        build_box_mesh((0.0, 0.0, 0.075), (0.45, 0.035, 0.04)),
        build_box_mesh((-0.08, -0.23, 0.065), (0.32, 0.025, 0.03)),
        build_box_mesh((-0.08, 0.23, 0.065), (0.32, 0.025, 0.03)),
    )
    write_collada(SHAPES_DIR / "big_panel_shard_a.dae", "big_panel_shard_a", "car_panel", *scale_mesh(hood_mesh, 0.3, 0.3, 0.15))

    # 11. Creased door-sized sheet-metal panel (~0.34m x 0.23m, thin bodywork)
    door_ring = [
        (-0.52, -0.34, 0.02),
        (0.45, -0.36, 0.05),
        (0.55, 0.20, 0.03),
        (0.28, 0.39, -0.01),
        (-0.45, 0.34, 0.02),
        (-0.56, 0.02, 0.05),
    ]
    door_mesh = combine_meshes(
        build_prism_mesh(door_ring, 0.055),
        build_box_mesh((0.0, 0.31, 0.055), (0.35, 0.045, 0.045)),
        build_box_mesh((0.0, 0.09, 0.06), (0.36, 0.04, 0.04)),
        build_box_mesh((-0.34, 0.20, 0.06), (0.045, 0.25, 0.04)),
        build_box_mesh((0.34, 0.20, 0.06), (0.045, 0.25, 0.04)),
        build_box_mesh((-0.02, -0.14, 0.06), (0.42, 0.028, 0.028)),
    )
    write_collada(SHAPES_DIR / "big_panel_shard_b.dae", "big_panel_shard_b", "car_panel", *scale_mesh(door_mesh, 0.3, 0.3, 0.15))

    # 12. Wide trunk / roof sheet fragment (~0.36m x 0.25m, thin bodywork)
    trunk_ring = [
        (-0.57, -0.38, 0.03),
        (0.50, -0.42, 0.04),
        (0.59, 0.05, 0.07),
        (0.43, 0.40, 0.03),
        (-0.48, 0.42, 0.01),
        (-0.61, -0.05, 0.04),
    ]
    trunk_mesh = combine_meshes(
        build_prism_mesh(trunk_ring, 0.05),
        build_box_mesh((0.0, 0.0, 0.07), (0.40, 0.04, 0.035)),
        build_box_mesh((0.0, -0.23, 0.06), (0.35, 0.03, 0.03)),
        build_box_mesh((0.0, 0.23, 0.06), (0.35, 0.03, 0.03)),
    )
    write_collada(SHAPES_DIR / "big_panel_shard_c.dae", "big_panel_shard_c", "car_panel", *scale_mesh(trunk_mesh, 0.3, 0.3, 0.15))

    # 13. Half-bumper shell (~0.35m x 0.10m, thin plastic shell)
    big_bumper_ring = [
        (-0.55, -0.14, 0.04),
        (0.45, -0.16, 0.02),
        (0.58, -0.02, -0.04),
        (0.52, 0.16, -0.06),
        (-0.42, 0.14, 0.01),
        (-0.58, 0.02, 0.05),
    ]
    big_bumper_mesh = combine_meshes(
        build_prism_mesh(big_bumper_ring, 0.16),
        build_box_mesh((0.0, -0.12, 0.07), (0.45, 0.055, 0.06)),
        build_box_mesh((0.0, 0.12, 0.03), (0.42, 0.05, 0.055)),
        build_box_mesh((-0.42, 0.0, 0.02), (0.12, 0.24, 0.08)),
    )
    write_collada(SHAPES_DIR / "big_bumper_shard.dae", "big_bumper_shard", "car_bumper", *scale_mesh(big_bumper_mesh, 0.3, 0.3, 0.15))

    # --- Tiny contact-spot scatter bits ---
    bit_glass_ring = [
        (-0.022, -0.010, 0.002),
        (0.024, -0.004, 0.003),
        (-0.004, 0.021, 0.002),
    ]
    write_collada(SHAPES_DIR / "bit_glass.dae", "bit_glass", "debris_glass", *build_prism_mesh(bit_glass_ring, 0.005))

    trim_shell_ring = [
        (-0.036, -0.012, 0.006),
        (-0.010, -0.018, 0.010),
        (0.025, -0.014, 0.008),
        (0.038, -0.002, 0.005),
        (0.026, 0.012, 0.003),
        (-0.005, 0.016, 0.006),
        (-0.032, 0.009, 0.004),
    ]
    write_collada(SHAPES_DIR / "bit_trim_shell.dae", "bit_trim_shell", "debris_plastic", *build_prism_mesh(trim_shell_ring, 0.007))

    plastic_clip_mesh = combine_meshes(
        build_box_mesh((0.0, 0.0, 0.010), (0.030, 0.010, 0.012)),
        build_box_mesh((-0.008, 0.010, 0.013), (0.012, 0.018, 0.016)),
        build_box_mesh((0.011, -0.002, 0.015), (0.008, 0.012, 0.010)),
    )
    write_collada(SHAPES_DIR / "bit_plastic_clip.dae", "bit_plastic_clip", "debris_plastic", *plastic_clip_mesh)

    paint_flake_ring = [
        (-0.016, -0.006, 0.002),
        (-0.004, -0.010, 0.002),
        (0.014, -0.006, 0.002),
        (0.017, 0.003, 0.002),
        (0.004, 0.009, 0.002),
        (-0.012, 0.006, 0.002),
    ]
    write_collada(SHAPES_DIR / "bit_paint_flake.dae", "bit_paint_flake", "car_panel", *build_prism_mesh(paint_flake_ring, 0.002))

    metal_sliver_ring = [
        (-0.027, -0.004, 0.004),
        (-0.006, -0.006, 0.007),
        (0.023, -0.003, 0.003),
        (0.028, 0.003, 0.002),
        (0.002, 0.006, 0.007),
        (-0.024, 0.004, 0.004),
    ]
    write_collada(SHAPES_DIR / "bit_metal_sliver.dae", "bit_metal_sliver", "debris_metal_dull", *build_prism_mesh(metal_sliver_ring, 0.003))

    metal_tab_ring = [
        (-0.018, -0.011, 0.005),
        (0.010, -0.013, 0.008),
        (0.020, -0.001, 0.004),
        (0.012, 0.012, 0.002),
        (-0.012, 0.010, 0.006),
        (-0.020, 0.001, 0.005),
    ]
    write_collada(SHAPES_DIR / "bit_metal_tab.dae", "bit_metal_tab", "debris_metal_dull", *build_prism_mesh(metal_tab_ring, 0.004))

    # Ground decal quads (1m x 1m UV-mapped planes with PBR translucent materials)
    write_collada(SHAPES_DIR / "coolant_droplet.dae", "coolant_droplet", "coolant_droplet", *build_coolant_droplet_mesh())

    for decal_name in (
        "decal_oil_a",
        "decal_oil_b",
        "decal_oil_c",
        "decal_oil_d",
        "decal_oil_medium",
        "decal_coolant_pool",
        "decal_coolant_a",
        "decal_coolant_b",
        "decal_coolant_c",
        "decal_coolant_d",
        "decal_coolant_e",
        "decal_coolant_medium",
        "decal_brake",
        "decal_micro_debris",
        "decal_impact_chipped",
        "decal_impact_crushed",
        "decal_impact_spall",
        "decal_scratch_a",
        "decal_scratch_b",
        "decal_scratch_c",
    ):
        write_collada_quad(SHAPES_DIR / f"{decal_name}.dae", decal_name, decal_name)
