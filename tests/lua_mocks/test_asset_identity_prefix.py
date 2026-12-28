# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

import json
import re
import xml.etree.ElementTree as ET
from pathlib import Path

PREFIX = "yenshu_collision_debris_"
ROOT = Path("art/shapes/collisionDebris")

materials = json.loads((ROOT / "main.materials.json").read_text())
assert materials, "no release materials found"
particle_data = json.loads(Path("art/shapes/particles/yenshuCollisionDebris/liquidParticleData.json").read_text())
assert not (set(particle_data) & set(materials)), "particle datablock names collide with material names"
for path in Path("art").rglob("*.json"):
    assert not re.search(r"\.(color|normal|data|dataR)\.dds", path.read_text(), re.IGNORECASE), path
for key, material in materials.items():
    assert key.startswith(PREFIX), key
    for field in ("name", "mapTo"):
        if field in material:
            assert str(material[field]).startswith(PREFIX), (key, field, material[field])

mesh_count = 0
for path in sorted(ROOT.glob("*.dae")):
    mesh_count += 1
    tree = ET.parse(path)
    root = tree.getroot()
    ns = {"c": "http://www.collada.org/2005/11/COLLADASchema"}
    for tag in ("effect", "material", "geometry", "source", "vertices", "node"):
        for element in root.findall(f".//c:{tag}", ns):
            for attribute in ("id", "name"):
                value = element.get(attribute)
                if value is not None:
                    assert value.startswith(PREFIX), (path, tag, attribute, value)
    for element in root.findall(".//c:triangles", ns):
        assert element.get("material", "").startswith(PREFIX), (path, element.get("material"))
    for element in root.findall(".//c:instance_material", ns):
        assert element.get("symbol", "").startswith(PREFIX), (path, element.get("symbol"))
        assert element.get("target", "").startswith("#" + PREFIX), (path, element.get("target"))

assert mesh_count == 40, mesh_count

glass_material = materials[PREFIX + "debris_glass"]
glass_stage = glass_material["Stages"][0]
assert glass_stage["metallicFactor"] == 0.75
assert glass_stage["roughnessFactor"] == 0.0
assert glass_material["dynamicCubemap"] is True
assert glass_material["translucentBlendOp"] == "PreMulAlpha"
assert glass_material["castShadows"] is False
assert glass_material["translucentRecvShadows"] is True

shard_root = ET.parse(ROOT / "shard_glass.dae").getroot()
ns = {"c": "http://www.collada.org/2005/11/COLLADASchema"}
positions_text = shard_root.find('.//c:float_array[@id="yenshu_collision_debris_shard_glass-positions-array"]', ns).text
positions = [float(value) for value in positions_text.split()]
expected_positions = [
    0.0, 0.0365, 0.005, -0.026, 0.0155, 0.005, 0.0, -0.0365, 0.005, 0.026, 0.0155, 0.005,
    0.0, 0.0365, -0.001, -0.026, 0.0155, -0.001, 0.0, -0.0365, -0.001, 0.026, 0.0155, -0.001,
]
assert len(positions) == len(expected_positions)
assert all(abs(actual - expected) < 0.00001 for actual, expected in zip(positions, expected_positions)), positions
normals_text = shard_root.find('.//c:float_array[@id="yenshu_collision_debris_shard_glass-normals-array"]', ns).text
normals = [float(value) for value in normals_text.split()]
assert len(normals) == 36
assert normals[:3] == [0.0, 0.0, 1.0]
assert normals[6:9] == [0.0, 0.0, -1.0]

generator = Path("tools/assetgen/mesh_utils.py").read_text()
assert f'COLLADA_ID_PREFIX = "{PREFIX}"' in generator
assert "yenshu_debris_collision" not in generator
print("PASS")
