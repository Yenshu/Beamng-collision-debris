# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

"""Low-poly mesh primitives and Collada writers."""

from __future__ import annotations

import math
from pathlib import Path

COLLADA_ID_PREFIX = "yenshu_collision_debris_"


def collada_asset_name(name: str) -> str:
    return name if name.startswith(COLLADA_ID_PREFIX) else COLLADA_ID_PREFIX + name


def cross(a: tuple[float, float, float], b: tuple[float, float, float]) -> tuple[float, float, float]:
    return (
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    )


def normalize(v: tuple[float, float, float]) -> tuple[float, float, float]:
    length = math.sqrt(v[0] ** 2 + v[1] ** 2 + v[2] ** 2)
    if length < 1e-8:
        return (0.0, 0.0, 1.0)
    return (v[0] / length, v[1] / length, v[2] / length)


def build_prism_mesh(
    top_ring: list[tuple[float, float, float]],
    thickness: float,
) -> tuple[list[tuple[float, float, float]], list[tuple[int, int, int]]]:
    """Extrudes a convex-ish 3D polygon ring into a closed low-poly solid."""
    n = len(top_ring)
    bottom_ring = [(x, y, z - thickness) for (x, y, z) in top_ring]
    verts = top_ring + bottom_ring
    tris: list[tuple[int, int, int]] = []

    # Top fan
    for i in range(1, n - 1):
        tris.append((0, i, i + 1))

    # Bottom fan (reversed winding)
    for i in range(1, n - 1):
        tris.append((n, n + i + 1, n + i))

    # Side quads
    for i in range(n):
        j = (i + 1) % n
        tris.append((i, n + i, n + j))
        tris.append((i, n + j, j))

    return verts, tris


def build_box_mesh(
    center: tuple[float, float, float],
    size: tuple[float, float, float],
) -> tuple[list[tuple[float, float, float]], list[tuple[int, int, int]]]:
    """Builds an axis-aligned rectangular box as a small rigid detail."""
    cx, cy, cz = center
    sx, sy, sz = size
    z_top = cz + sz / 2
    ring = [
        (cx - sx / 2, cy - sy / 2, z_top),
        (cx + sx / 2, cy - sy / 2, z_top),
        (cx + sx / 2, cy + sy / 2, z_top),
        (cx - sx / 2, cy + sy / 2, z_top),
    ]
    return build_prism_mesh(ring, sz)


def combine_meshes(*meshes):
    """Combines multiple rigid pieces into one low-poly debris mesh."""
    verts: list[tuple[float, float, float]] = []
    tris: list[tuple[int, int, int]] = []
    for mesh_verts, mesh_tris in meshes:
        offset = len(verts)
        verts.extend(mesh_verts)
        tris.extend((a + offset, b + offset, c + offset) for a, b, c in mesh_tris)
    return verts, tris


def scale_mesh(mesh, sx: float, sy: float, sz: float):
    """Scales a mesh without changing its triangle topology."""
    verts, tris = mesh
    return [(x * sx, y * sy, z * sz) for x, y, z in verts], tris


def write_collada(
    out_path: Path,
    mesh_name: str,
    material_name: str,
    verts: list[tuple[float, float, float]],
    tris: list[tuple[int, int, int]],
    uv_scale: float | None = None,
) -> None:
    """Writes a minimal Collada mesh; uv_scale enables per-face planar texture UVs."""
    mesh_name = collada_asset_name(mesh_name)
    material_name = collada_asset_name(material_name)
    pos_floats = " ".join(f"{x:.5f} {y:.5f} {z:.5f}" for (x, y, z) in verts)

    normals: list[tuple[float, float, float]] = []
    uvs: list[tuple[float, float]] = []
    index_tokens: list[str] = []
    for tri_idx, (i0, i1, i2) in enumerate(tris):
        v0, v1, v2 = verts[i0], verts[i1], verts[i2]
        e1 = (v1[0] - v0[0], v1[1] - v0[1], v1[2] - v0[2])
        e2 = (v2[0] - v0[0], v2[1] - v0[1], v2[2] - v0[2])
        nrm = normalize(cross(e1, e2))
        normals.append(nrm)
        if uv_scale is None:
            index_tokens.append(f"{i0} {tri_idx} {i1} {tri_idx} {i2} {tri_idx}")
        else:
            corner_indices = []
            for vertex_index in (i0, i1, i2):
                x, y, z = verts[vertex_index]
                ax, ay, az = abs(nrm[0]), abs(nrm[1]), abs(nrm[2])
                if az >= ax and az >= ay:
                    uv = (x / uv_scale, y / uv_scale)
                elif ax >= ay:
                    uv = (y / uv_scale, z / uv_scale)
                else:
                    uv = (x / uv_scale, z / uv_scale)
                uvs.append(uv)
                corner_indices.append((vertex_index, len(uvs) - 1))
            index_tokens.append(" ".join(f"{vi} {tri_idx} {ui}" for vi, ui in corner_indices))

    nrm_floats = " ".join(f"{x:.5f} {y:.5f} {z:.5f}" for (x, y, z) in normals)
    p_data = " ".join(index_tokens)
    uv_source_block = ""
    texcoord_input = ""
    if uv_scale is not None:
        uv_floats = " ".join(f"{u:.5f} {v:.5f}" for (u, v) in uvs)
        uv_source_block = f'''        <source id="{mesh_name}-uvs">
          <float_array id="{mesh_name}-uvs-array" count="{len(uvs) * 2}">{uv_floats}</float_array>
          <technique_common>
            <accessor source="#{mesh_name}-uvs-array" count="{len(uvs)}" stride="2">
              <param name="S" type="float"/>
              <param name="T" type="float"/>
            </accessor>
          </technique_common>
        </source>
'''
        texcoord_input = f'          <input semantic="TEXCOORD" source="#{mesh_name}-uvs" offset="2" set="0"/>\n'

    dae = f"""<?xml version="1.0" encoding="utf-8"?>
<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">
  <asset>
    <created>2026-01-01T00:00:00Z</created>
    <modified>2026-01-01T00:00:00Z</modified>
    <unit name="meter" meter="1"/>
    <up_axis>Z_UP</up_axis>
  </asset>
  <library_effects>
    <effect id="{material_name}-effect">
      <profile_COMMON>
        <technique sid="common">
          <lambert>
            <diffuse><color>0.5 0.5 0.5 1</color></diffuse>
          </lambert>
        </technique>
      </profile_COMMON>
    </effect>
  </library_effects>
  <library_materials>
    <material id="{material_name}" name="{material_name}">
      <instance_effect url="#{material_name}-effect"/>
    </material>
  </library_materials>
  <library_geometries>
    <geometry id="{mesh_name}-mesh" name="{mesh_name}">
      <mesh>
        <source id="{mesh_name}-positions">
          <float_array id="{mesh_name}-positions-array" count="{len(verts) * 3}">{pos_floats}</float_array>
          <technique_common>
            <accessor source="#{mesh_name}-positions-array" count="{len(verts)}" stride="3">
              <param name="X" type="float"/>
              <param name="Y" type="float"/>
              <param name="Z" type="float"/>
            </accessor>
          </technique_common>
        </source>
        <source id="{mesh_name}-normals">
          <float_array id="{mesh_name}-normals-array" count="{len(normals) * 3}">{nrm_floats}</float_array>
          <technique_common>
            <accessor source="#{mesh_name}-normals-array" count="{len(normals)}" stride="3">
              <param name="X" type="float"/>
              <param name="Y" type="float"/>
              <param name="Z" type="float"/>
            </accessor>
          </technique_common>
        </source>
{uv_source_block}        <vertices id="{mesh_name}-vertices">
          <input semantic="POSITION" source="#{mesh_name}-positions"/>
        </vertices>
        <triangles material="{material_name}" count="{len(tris)}">
          <input semantic="VERTEX" source="#{mesh_name}-vertices" offset="0"/>
          <input semantic="NORMAL" source="#{mesh_name}-normals" offset="1"/>
{texcoord_input}          <p>{p_data}</p>
        </triangles>
      </mesh>
    </geometry>
  </library_geometries>
  <library_visual_scenes>
    <visual_scene id="Scene" name="Scene">
      <node id="{mesh_name}-node" name="{mesh_name}" type="NODE">
        <instance_geometry url="#{mesh_name}-mesh">
          <bind_material>
            <technique_common>
              <instance_material symbol="{material_name}" target="#{material_name}"/>
            </technique_common>
          </bind_material>
        </instance_geometry>
      </node>
    </visual_scene>
  </library_visual_scenes>
  <scene>
    <instance_visual_scene url="#Scene"/>
  </scene>
</COLLADA>
"""
    out_path.write_text(dae, encoding="utf-8")


def write_collada_quad(out_path: Path, mesh_name: str, material_name: str) -> None:
    """Writes a 1m x 1m horizontal UV-mapped Collada 1.4.1 quad for ground decals."""
    mesh_name = collada_asset_name(mesh_name)
    material_name = collada_asset_name(material_name)
    dae = f"""<?xml version="1.0" encoding="utf-8"?>
<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">
  <asset>
    <created>2026-01-01T00:00:00Z</created>
    <modified>2026-01-01T00:00:00Z</modified>
    <unit name="meter" meter="1"/>
    <up_axis>Z_UP</up_axis>
  </asset>
  <library_effects>
    <effect id="{material_name}-effect">
      <profile_COMMON>
        <technique sid="common">
          <lambert>
            <diffuse><color>0.5 0.5 0.5 1</color></diffuse>
          </lambert>
        </technique>
      </profile_COMMON>
    </effect>
  </library_effects>
  <library_materials>
    <material id="{material_name}" name="{material_name}">
      <instance_effect url="#{material_name}-effect"/>
    </material>
  </library_materials>
  <library_geometries>
    <geometry id="{mesh_name}-mesh" name="{mesh_name}">
      <mesh>
        <source id="{mesh_name}-positions">
          <float_array id="{mesh_name}-positions-array" count="12">-0.5 -0.5 0 0.5 -0.5 0 0.5 0.5 0 -0.5 0.5 0</float_array>
          <technique_common>
            <accessor source="#{mesh_name}-positions-array" count="4" stride="3">
              <param name="X" type="float"/>
              <param name="Y" type="float"/>
              <param name="Z" type="float"/>
            </accessor>
          </technique_common>
        </source>
        <source id="{mesh_name}-normals">
          <float_array id="{mesh_name}-normals-array" count="3">0 0 1</float_array>
          <technique_common>
            <accessor source="#{mesh_name}-normals-array" count="1" stride="3">
              <param name="X" type="float"/>
              <param name="Y" type="float"/>
              <param name="Z" type="float"/>
            </accessor>
          </technique_common>
        </source>
        <source id="{mesh_name}-uvs">
          <float_array id="{mesh_name}-uvs-array" count="8">0 0 1 0 1 1 0 1</float_array>
          <technique_common>
            <accessor source="#{mesh_name}-uvs-array" count="4" stride="2">
              <param name="S" type="float"/>
              <param name="T" type="float"/>
            </accessor>
          </technique_common>
        </source>
        <vertices id="{mesh_name}-vertices">
          <input semantic="POSITION" source="#{mesh_name}-positions"/>
        </vertices>
        <triangles material="{material_name}" count="2">
          <input semantic="VERTEX" source="#{mesh_name}-vertices" offset="0"/>
          <input semantic="NORMAL" source="#{mesh_name}-normals" offset="1"/>
          <input semantic="TEXCOORD" source="#{mesh_name}-uvs" offset="2" set="0"/>
          <p>0 0 0 1 0 1 2 0 2 0 0 0 2 0 2 3 0 3</p>
        </triangles>
      </mesh>
    </geometry>
  </library_geometries>
  <library_visual_scenes>
    <visual_scene id="Scene" name="Scene">
      <node id="{mesh_name}-node" name="{mesh_name}" type="NODE">
        <instance_geometry url="#{mesh_name}-mesh">
          <bind_material>
            <technique_common>
              <instance_material symbol="{material_name}" target="#{material_name}"/>
            </technique_common>
          </bind_material>
        </instance_geometry>
      </node>
    </visual_scene>
  </library_visual_scenes>
  <scene>
    <instance_visual_scene url="#Scene"/>
  </scene>
</COLLADA>
"""
    out_path.write_text(dae, encoding="utf-8")
