# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

"""Generated ground micro-debris decal texture."""

from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

from assetgen.decal_utils import apply_radial_mask, save_decal_pair


def neutral_fragment_color(rng: random.Random, lo: int, hi: int, alpha_lo: int, alpha_hi: int, tint: int):
    c = rng.randint(lo, hi)
    return (
        max(0, min(255, c + rng.randint(-tint, tint))),
        max(0, min(255, c + rng.randint(-tint, tint))),
        max(0, min(255, c + rng.randint(-tint, tint + 2))),
        rng.randint(alpha_lo, alpha_hi),
    )


def draw_irregular_fragment(draw: ImageDraw.ImageDraw, x: float, y: float, radius: float, rng: random.Random, fill, elongated: bool) -> None:
    angle = rng.uniform(0, math.pi * 2)
    if elongated:
        length = radius * rng.uniform(2.0, 3.8)
        width = radius * rng.uniform(0.55, 1.05)
        ca = math.cos(angle)
        sa = math.sin(angle)
        points = []
        for lx, ly in (
            (-length * 0.5, -width * 0.5),
            (length * 0.12, -width * 0.58),
            (length * 0.5, -width * 0.18),
            (length * 0.38, width * 0.45),
            (-length * 0.25, width * 0.55),
        ):
            jx = lx + rng.uniform(-radius * 0.18, radius * 0.18)
            jy = ly + rng.uniform(-radius * 0.18, radius * 0.18)
            points.append((x + jx * ca - jy * sa, y + jx * sa + jy * ca))
    else:
        corners = rng.randint(4, 6)
        points = []
        for index in range(corners):
            corner_angle = angle + index / corners * math.pi * 2 + rng.uniform(-0.28, 0.28)
            corner_radius = radius * rng.uniform(0.55, 1.35)
            points.append((
                x + math.cos(corner_angle) * corner_radius,
                y + math.sin(corner_angle) * corner_radius * rng.uniform(0.65, 1.15),
            ))
    draw.polygon(points, fill=fill)


def generate_micro_debris_decal(out_path: Path, seed: int) -> None:
    """Generates the reviewed dark micro-debris field; bright glass is reserved for real glass breakage."""
    size = 512
    cx = cy = size // 2
    rng = random.Random(seed)

    base = Image.new("RGBA", (size, size), (0, 0, 0, 0))

    grime = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    grime_draw = ImageDraw.Draw(grime)
    for _ in range(22):
        x = cx + rng.gauss(0, 58)
        y = cy + rng.gauss(0, 88)
        length = rng.uniform(30, 130)
        width = rng.uniform(3, 13)
        angle = math.pi / 2 + rng.gauss(0, 0.20)
        dx = math.cos(angle) * length
        dy = math.sin(angle) * length
        shade = rng.randint(14, 42)
        grime_draw.line(
            (x - dx / 2, y - dy / 2, x + dx / 2, y + dy / 2),
            fill=(shade, shade, shade + 1, rng.randint(25, 55)),
            width=max(1, int(width)),
        )
    grime = grime.filter(ImageFilter.GaussianBlur(3.0))
    base = Image.alpha_composite(base, grime)

    grit = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    grit_draw = ImageDraw.Draw(grit)
    for _ in range(105):
        x = cx + rng.gauss(0, 82)
        y = cy + rng.gauss(0, 112)
        if not (18 < x < size - 18 and 18 < y < size - 18):
            continue
        radius = rng.uniform(0.7, 1.8)
        shade = rng.randint(16, 54)
        grit_draw.ellipse(
            (x - radius, y - radius, x + radius, y + radius),
            fill=(shade, shade, shade + rng.randint(0, 4), rng.randint(55, 120)),
        )
    base = Image.alpha_composite(base, grit)

    fragments = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    fragment_draw = ImageDraw.Draw(fragments)
    for _ in range(215):
        x = cx + rng.gauss(0, 72)
        y = cy + rng.gauss(0, 106)
        if not (20 < x < size - 20 and 20 < y < size - 20):
            continue
        radius = rng.uniform(1.5, 5.2) * rng.choice((0.72, 0.85, 1.0, 1.0, 1.15))
        pick = rng.random()
        if pick < 0.52:
            color = neutral_fragment_color(rng, 9, 27, 150, 220, 2)
        elif pick < 0.74:
            color = neutral_fragment_color(rng, 28, 58, 125, 190, 3)
        elif pick < 0.89:
            color = neutral_fragment_color(rng, 66, 102, 115, 175, 5)
        else:
            color = neutral_fragment_color(rng, 94, 126, 95, 145, 6)
        draw_irregular_fragment(fragment_draw, x, y, radius, rng, color, elongated=rng.random() < 0.42)

    base = Image.alpha_composite(base, fragments)
    apply_radial_mask(base)
    # Keep the pre-rename noise seed so the output-stem rename does not alter the
    # reviewed roughness/normal detail.
    save_decal_pair(base, out_path, smooth_roughness=175.0, dry_roughness=235.0, normal_strength=3.5, noise_seed_override=11306)
