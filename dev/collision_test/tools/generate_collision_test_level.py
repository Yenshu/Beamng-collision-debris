# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

"""Generates the concrete terrain and ramp shapes for the collision test level."""

import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

REPO_ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(REPO_ROOT / "tools"))

from assetgen.mesh_utils import build_prism_mesh, collada_asset_name, write_collada

LEVEL_DIR = REPO_ROOT / "dev" / "collision_test" / "levels" / "collision_debris_test"
TERRAIN_DIR = LEVEL_DIR / "art" / "terrains"
SHAPE_DIR = LEVEL_DIR / "art" / "shapes"
TERRAIN_SIZE = 256
TERRAIN_VERSION = 9
MATERIAL_NAME = collada_asset_name("test_concrete")
RAMP_MATERIAL_NAME = collada_asset_name("test_ramp_concrete")


def write_flat_terrain(path: Path) -> None:
    heights = bytes(TERRAIN_SIZE * TERRAIN_SIZE * 2)
    materials = bytes(TERRAIN_SIZE * TERRAIN_SIZE)
    name = MATERIAL_NAME.encode("utf-8")
    data = bytearray([TERRAIN_VERSION])
    data += struct.pack("<I", TERRAIN_SIZE)
    data += heights
    data += materials
    data += struct.pack("<I", 1)
    data += bytes([len(name)]) + name
    path.write_bytes(bytes(data))


def write_concrete_texture(path: Path) -> None:
    rng = np.random.default_rng(6241)
    noise = rng.normal(0, 5, (512, 512, 1))
    base = np.array([124, 124, 120], dtype=np.float32).reshape(1, 1, 3)
    image = Image.fromarray(np.clip(base + noise, 0, 255).astype(np.uint8), "RGB")
    draw = ImageDraw.Draw(image)
    for coordinate in range(0, 512, 128):
        draw.rectangle((coordinate, 0, coordinate + 1, 511), fill=(92, 92, 90))
        draw.rectangle((0, coordinate, 511, coordinate + 1), fill=(92, 92, 90))
    image.save(path, "PNG")


def write_materials(path: Path) -> None:
    material_object = MATERIAL_NAME + "_material"
    document = {
        material_object: {
            "name": material_object,
            "internalName": MATERIAL_NAME,
            "class": "TerrainMaterial",
            "persistentId": "f3aa5f55-a51d-4e4c-b49e-d5f5eb9d5d6f",
            "groundmodelName": "ASPHALT",
            "annotation": "NATURE",
            "diffuseMap": "/levels/collision_debris_test/art/terrains/concrete_floor.color.png",
            "detailMap": "/levels/collision_debris_test/art/terrains/concrete_floor.color.png",
            "diffuseSize": 32.0,
            "detailSize": 8.0,
            "detailStrength": 0.55,
            "detailDistance": 120.0,
            "useSideProjection": False,
        }
    }
    path.write_text(json.dumps(document, indent=2) + "\n", encoding="utf-8")


def write_jump_ramp(path: Path) -> None:
    width = 8.0
    length = 14.0
    height = 3.0
    top = [
        (-width / 2, -length / 2, 0.0),
        (width / 2, -length / 2, 0.0),
        (width / 2, length / 2, height),
        (-width / 2, length / 2, height),
    ]
    verts, tris = build_prism_mesh(top, 0.6)
    write_collada(path, "test_jump_ramp", "test_ramp_concrete", verts, tris, uv_scale=4.0)


def write_roll_wedge(path: Path) -> None:
    width = 2.0
    length = 16.0
    height = 2.0
    top = [
        (-width / 2, -length / 2, 0.0),
        (width / 2, -length / 2, 0.0),
        (width / 2, length / 2, height),
        (-width / 2, length / 2, height),
    ]
    verts, tris = build_prism_mesh(top, 0.6)
    write_collada(path, "test_roll_wedge", "test_ramp_concrete", verts, tris, uv_scale=4.0)


def write_shape_materials(path: Path) -> None:
    document = {
        RAMP_MATERIAL_NAME: {
            "name": RAMP_MATERIAL_NAME,
            "mapTo": RAMP_MATERIAL_NAME,
            "class": "Material",
            "persistentId": "8d826960-e42a-5f64-9d2d-bf32bc32f391",
            "version": 1.5,
            "Stages": [
                {
                    "baseColorMap": "/levels/collision_debris_test/art/terrains/concrete_floor.color.png",
                    "metallicFactor": 0.0,
                    "roughnessFactor": 0.72,
                },
                {},
                {},
                {},
            ],
            "groundType": "CONCRETE",
            "doubleSided": True,
        }
    }
    path.write_text(json.dumps(document, indent=2) + "\n", encoding="utf-8")


def generate_collision_test_level() -> None:
    TERRAIN_DIR.mkdir(parents=True, exist_ok=True)
    SHAPE_DIR.mkdir(parents=True, exist_ok=True)
    write_flat_terrain(LEVEL_DIR / "collision_debris_test.ter")
    write_concrete_texture(TERRAIN_DIR / "concrete_floor.color.png")
    write_materials(TERRAIN_DIR / "main.materials.json")
    write_jump_ramp(SHAPE_DIR / "jump_ramp.dae")
    write_roll_wedge(SHAPE_DIR / "roll_wedge.dae")
    write_shape_materials(SHAPE_DIR / "main.materials.json")


def main() -> None:
    generate_collision_test_level()


if __name__ == "__main__":
    main()
