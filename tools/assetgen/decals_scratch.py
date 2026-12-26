# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

"""Generated ground decal texture."""

from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

from assetgen.decal_utils import save_decal_pair

def generate_scratch_decal(out_path: Path, seed: int, variant: int) -> None:
    """Generates one of three vertical bumper-scrape decal variants."""
    size = 512
    cx = size // 2
    rng = random.Random(seed)
    base = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(base)

    def jittered_line(x0, width, alpha, color, wobble, y0=34, y1=478):
        points = []
        steps = 12
        for i in range(steps + 1):
            t = i / steps
            y = y0 + (y1 - y0) * t
            x = x0 + math.sin(t * math.pi * rng.uniform(1.0, 2.8)) * wobble + rng.uniform(-wobble * 0.35, wobble * 0.35)
            points.append((x, y))
        draw.line(points, fill=(*color, alpha), width=width, joint="curve")

    if variant == 0:
        # Broad rubber/plastic smear with a few bright exposed-metal lines.
        for _ in range(9):
            x = cx + rng.gauss(0, 34)
            shade = rng.randint(12, 30)
            jittered_line(x, rng.randint(12, 24), rng.randint(75, 125), (shade, shade, shade + 2), rng.uniform(4, 13), rng.uniform(70, 145), rng.uniform(360, 470))
        for _ in range(5):
            x = cx + rng.gauss(0, 44)
            metal = rng.randint(145, 205)
            jittered_line(x, rng.randint(2, 4), rng.randint(145, 210), (metal, metal, metal - 8), rng.uniform(3, 8), rng.uniform(85, 180), rng.uniform(330, 455))
    elif variant == 1:
        # Separate thin parallel gouges, like a plastic bumper being dragged.
        for _ in range(15):
            x = cx + rng.gauss(0, 62)
            shade = rng.randint(7, 26)
            alpha = rng.randint(105, 190)
            jittered_line(x, rng.randint(2, 6), alpha, (shade, shade, shade), rng.uniform(3, 11), rng.uniform(25, 110), rng.uniform(395, 490))
        for _ in range(9):
            x = cx + rng.gauss(0, 65)
            paint = rng.randint(85, 135)
            jittered_line(x, 1, rng.randint(80, 135), (paint, paint, paint), rng.uniform(2, 7), rng.uniform(80, 170), rng.uniform(310, 430))
    else:
        # Broken intermittent scrape: clustered chips and short dragged segments.
        for _ in range(12):
            x = cx + rng.gauss(0, 54)
            y0 = rng.uniform(45, 350)
            y1 = y0 + rng.uniform(45, 125)
            shade = rng.randint(10, 32)
            jittered_line(x, rng.randint(4, 10), rng.randint(90, 165), (shade, shade, shade), rng.uniform(2, 8), y0, min(485, y1))
        for _ in range(65):
            x = cx + rng.gauss(0, 72)
            y = rng.uniform(55, 460)
            r = rng.uniform(1.3, 4.0)
            shade = rng.randint(45, 155) if rng.random() < 0.35 else rng.randint(8, 28)
            alpha = rng.randint(105, 205)
            draw.ellipse((x - r, y - r * 0.55, x + r, y + r * 0.55), fill=(shade, shade, shade, alpha))

    # Fade the ends along the scrape direction so each stamp has a natural start/end.
    pixels = base.load()
    for y in range(size):
        end_t = min(1.0, y / 52.0, (size - 1 - y) / 52.0)
        edge_t = max(0.0, end_t)
        for x in range(size):
            r, g, b, a = pixels[x, y]
            if a:
                center_fade = max(0.0, 1.0 - (abs(x - cx) / 235.0) ** 2)
                pixels[x, y] = (r, g, b, int(a * edge_t * (0.35 + 0.65 * center_fade)))

    base = base.filter(ImageFilter.GaussianBlur(radius=0.7))
    save_decal_pair(base, out_path, smooth_roughness=125.0, dry_roughness=230.0, normal_strength=8.0)
