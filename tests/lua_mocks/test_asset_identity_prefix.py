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
particle_data = json.loads(Path("art/shapes/particles/yenshu_collision_debris/liquidParticleData.json").read_text())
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
generator = Path("tools/assetgen/mesh_utils.py").read_text()
assert f'COLLADA_ID_PREFIX = "{PREFIX}"' in generator
assert "yenshu_debris_collision" not in generator
print("PASS")
