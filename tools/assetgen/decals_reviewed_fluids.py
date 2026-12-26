# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

"""Converts reviewed liquid splash source art into BeamNG decal maps."""

from __future__ import annotations

from pathlib import Path

from PIL import Image

from assetgen.decal_utils import apply_edge_alpha_fade, save_decal_pair

SOURCE_DIR = Path(__file__).resolve().parent / "source"
TEXTURE_SIZE = 512


def generate_reviewed_fluid_decal(
    out_path: Path,
    source_name: str,
    smooth_roughness: float,
    dry_roughness: float,
    normal_strength: float,
    detail_strength: float = 0.0,
) -> None:
    """Rasterizes a reviewed transparent splash source into deterministic PBR maps."""
    source = Image.open(SOURCE_DIR / source_name).convert("RGBA")
    if source.size != (TEXTURE_SIZE, TEXTURE_SIZE):
        source = source.resize((TEXTURE_SIZE, TEXTURE_SIZE), Image.Resampling.LANCZOS)
    else:
        source = source.copy()

    apply_edge_alpha_fade(source, 24.0)
    save_decal_pair(
        source,
        out_path,
        smooth_roughness=smooth_roughness,
        dry_roughness=dry_roughness,
        normal_strength=normal_strength,
        detail_strength=detail_strength,
    )


def generate_medium_oil_decal(out_path: Path) -> None:
    generate_reviewed_fluid_decal(out_path, "oil_medium.png", 10.0, 155.0, 6.0, 0.38)


def generate_medium_coolant_decal(out_path: Path) -> None:
    generate_reviewed_fluid_decal(out_path, "coolant_medium.png", 7.0, 145.0, 3.8, 0.32)


def generate_large_oil_decal(out_path: Path, source_name: str) -> None:
    generate_reviewed_fluid_decal(out_path, source_name, 10.0, 155.0, 6.0, 0.38)


def generate_large_coolant_decal(out_path: Path, source_name: str) -> None:
    generate_reviewed_fluid_decal(out_path, source_name, 7.0, 145.0, 3.8, 0.32)


def generate_coolant_pool_decal(out_path: Path) -> None:
    generate_reviewed_fluid_decal(out_path, "coolant_pool.png", 7.0, 145.0, 8.0, 0.7)


def generate_reviewed_brake_fluid_decal(out_path: Path) -> None:
    generate_reviewed_fluid_decal(out_path, "brake_fluid.png", 10.0, 150.0, 6.0, 0.35)


def generate_small_oil_decal(out_path: Path, source_name: str) -> None:
    generate_reviewed_fluid_decal(out_path, source_name, 24.0, 172.0, 6.0, 0.38)


def generate_small_coolant_decal(out_path: Path, source_name: str) -> None:
    generate_reviewed_fluid_decal(out_path, source_name, 7.0, 145.0, 3.8, 0.32)
