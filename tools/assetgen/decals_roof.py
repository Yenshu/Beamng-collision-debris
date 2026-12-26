# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

"""Generated continuous roof-slide scrape textures."""

from __future__ import annotations

import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


BASE_SCRAPE_PROFILE = {
    "broad": {"count": 8, "x_sigma": 42, "shade": (105, 165), "width": (30, 55), "alpha": (35, 70), "wobble": (4, 11), "color": lambda s: (s, s, s), "cycles": 0},
    "gouge": {"count": 7, "x_sigma": 52, "shade": (4, 28), "width": (2, 5), "alpha": (110, 180), "wobble": (2, 6), "color": lambda s: (s, s, s), "cycles": 0},
    "bright": {"count": 10, "x_sigma": 50, "shade": (205, 255), "width": (3, 7), "alpha": (105, 180), "wobble": (2, 6), "color": lambda s: (s, s, max(0, s - 4)), "cycles": (3, 5)},
    "chips": {"count": 70, "x_min": 10, "x_max": 128, "x_sigma": 10, "y_margin": 30, "rx": (1.5, 7.0), "ry": (5.0, 34.0), "bright_chance": 0.68, "bright_shade": (185, 245), "dark_shade": (5, 35), "alpha": (45, 135), "bright_color": lambda s: (s, s, s), "dark_color": lambda s: (s, s, s)},
    "lateral_core": 165.0,
    "lateral_falloff": 95.0,
    "blur": 0.55,
}
# Road/asphalt gets unmistakable bright exposed-metal scratches. Other surfaces
# share the neutral base profile instead so dirt, grass, sand and snow do not
# incorrectly gain white metal transfer.
ASPHALT_PROFILE = {
    **BASE_SCRAPE_PROFILE,
    "bright": {
        **BASE_SCRAPE_PROFILE["bright"],
        "count": 14,
        "shade": (235, 255),
        "width": (2, 6),
        "alpha": (135, 210),
        "color": lambda s: (255, 255, 255),
    },
}

SURFACE_PROFILES = {
    "dirt": {
        **BASE_SCRAPE_PROFILE,
        "broad": {**BASE_SCRAPE_PROFILE["broad"], "count": 10, "width": (34, 62), "alpha": (55, 95), "color": lambda s: (min(255, s + 15), max(0, s - 35), max(0, s - 85))},
        "gouge": {**BASE_SCRAPE_PROFILE["gouge"], "count": 8, "width": (3, 7), "alpha": (100, 165), "color": lambda s: (s + 52, s + 28, s + 12)},
        "bright": {**BASE_SCRAPE_PROFILE["bright"], "count": 7, "alpha": (80, 145)},
        "chips": {**BASE_SCRAPE_PROFILE["chips"], "bright_chance": 0.48, "bright_color": lambda s: (s, max(0, s - 18), max(0, s - 35)), "dark_color": lambda s: (s + 72, s + 42, s + 18)},
        "lateral_core": 178.0,
    },
    "mud": {
        **BASE_SCRAPE_PROFILE,
        "broad": {**BASE_SCRAPE_PROFILE["broad"], "count": 11, "width": (42, 72), "alpha": (75, 125), "color": lambda s: (max(0, s - 35), max(0, s - 68), max(0, s - 105))},
        "gouge": {**BASE_SCRAPE_PROFILE["gouge"], "count": 9, "width": (5, 10), "alpha": (135, 205), "color": lambda s: (s + 42, s + 22, s + 8)},
        "bright": {**BASE_SCRAPE_PROFILE["bright"], "count": 5, "alpha": (70, 125)},
        "chips": {**BASE_SCRAPE_PROFILE["chips"], "count": 46, "ry": (8.0, 42.0), "bright_chance": 0.34, "bright_color": lambda s: (s, max(0, s - 20), max(0, s - 35)), "dark_color": lambda s: (s + 55, s + 28, s + 10)},
        "lateral_core": 190.0,
        "lateral_falloff": 105.0,
    },
    "gravel": {
        **BASE_SCRAPE_PROFILE,
        "broad": {**BASE_SCRAPE_PROFILE["broad"], "count": 7, "width": (28, 50), "alpha": (38, 72), "color": lambda s: (s, max(0, s - 8), max(0, s - 20)), "cycles": 3},
        "gouge": {**BASE_SCRAPE_PROFILE["gouge"], "count": 10, "width": (2, 4), "alpha": (85, 150), "color": lambda s: (s + 32, s + 27, s + 20), "cycles": 4},
        "bright": {**BASE_SCRAPE_PROFILE["bright"], "count": 7, "width": (2, 5), "alpha": (75, 135), "cycles": (4, 6)},
        "chips": {**BASE_SCRAPE_PROFILE["chips"], "count": 125, "rx": (1.0, 4.5), "ry": (2.5, 15.0), "bright_chance": 0.55, "alpha": (55, 150), "bright_color": lambda s: (s, max(0, s - 8), max(0, s - 18)), "dark_color": lambda s: (s + 55, s + 48, s + 36)},
    },
    "grass": {
        **BASE_SCRAPE_PROFILE,
        "broad": {**BASE_SCRAPE_PROFILE["broad"], "count": 10, "width": (34, 64), "alpha": (60, 105), "color": lambda s: (max(0, s - 55), min(255, s + 15), max(0, s - 90))},
        "gouge": {**BASE_SCRAPE_PROFILE["gouge"], "count": 6, "width": (4, 8), "alpha": (90, 150), "color": lambda s: (s + 68, s + 38, s + 14)},
        "bright": {**BASE_SCRAPE_PROFILE["bright"], "count": 6, "alpha": (75, 135)},
        "chips": {**BASE_SCRAPE_PROFILE["chips"], "count": 88, "rx": (2.0, 8.0), "ry": (4.0, 24.0), "bright_chance": 0.40, "bright_color": lambda s: (max(0, s - 65), s, max(0, s - 105)), "dark_color": lambda s: (s + 72, s + 44, s + 16)},
        "lateral_core": 185.0,
    },
    "sand": {
        **BASE_SCRAPE_PROFILE,
        "broad": {**BASE_SCRAPE_PROFILE["broad"], "count": 11, "width": (38, 70), "alpha": (48, 88), "color": lambda s: (min(255, s + 45), min(255, s + 12), max(0, s - 45))},
        "gouge": {**BASE_SCRAPE_PROFILE["gouge"], "count": 5, "width": (3, 7), "alpha": (65, 115), "color": lambda s: (s + 105, s + 77, s + 35)},
        "bright": {**BASE_SCRAPE_PROFILE["bright"], "count": 5, "alpha": (65, 115)},
        "chips": {**BASE_SCRAPE_PROFILE["chips"], "count": 62, "rx": (2.0, 8.5), "ry": (5.0, 28.0), "bright_chance": 0.44, "alpha": (35, 105), "bright_color": lambda s: (s, max(0, s - 20), max(0, s - 55)), "dark_color": lambda s: (s + 115, s + 83, s + 38)},
        "lateral_core": 190.0,
        "lateral_falloff": 110.0,
        "blur": 0.8,
    },
    "snow": {
        **BASE_SCRAPE_PROFILE,
        "broad": {**BASE_SCRAPE_PROFILE["broad"], "count": 10, "width": (36, 66), "alpha": (55, 100), "color": lambda s: (min(255, s + 65), min(255, s + 75), min(255, s + 82))},
        "gouge": {**BASE_SCRAPE_PROFILE["gouge"], "count": 6, "width": (3, 7), "alpha": (75, 130), "color": lambda s: (s + 65, s + 58, s + 48)},
        "bright": {**BASE_SCRAPE_PROFILE["bright"], "count": 5, "alpha": (60, 110)},
        "chips": {**BASE_SCRAPE_PROFILE["chips"], "count": 68, "bright_chance": 0.46, "bright_color": lambda s: (s, s, min(255, s + 5)), "dark_color": lambda s: (s + 82, s + 72, s + 58)},
        "lateral_core": 185.0,
        "lateral_falloff": 105.0,
    },
    "ice": {
        **BASE_SCRAPE_PROFILE,
        "broad": {**BASE_SCRAPE_PROFILE["broad"], "count": 7, "width": (25, 45), "alpha": (30, 58), "color": lambda s: (min(255, s + 35), min(255, s + 55), min(255, s + 65))},
        "gouge": {**BASE_SCRAPE_PROFILE["gouge"], "count": 9, "width": (1, 3), "alpha": (75, 135), "color": lambda s: (s + 80, s + 105, s + 118)},
        "bright": {**BASE_SCRAPE_PROFILE["bright"], "count": 8, "width": (2, 4), "alpha": (85, 145)},
        "chips": {**BASE_SCRAPE_PROFILE["chips"], "count": 54, "rx": (1.0, 4.0), "ry": (6.0, 28.0), "alpha": (35, 100), "bright_color": lambda s: (s, min(255, s + 8), min(255, s + 15)), "dark_color": lambda s: (s + 92, s + 116, s + 128)},
    },
}


def generate_roof_scrape_track(out_path: Path, seed: int, profile: dict | None = None) -> None:
    """Generates an RGBA edge-to-edge longitudinal roof-scrape strip.

    Dynamic decals use the color texture alpha directly, so unlike the pooled
    PBR decals this deliberately writes a single RGBA ``.color.png`` without a
    separate opacity map. The strip is horizontally soft-edged but continues
    through the vertical texture edges, allowing length-matched overlapping
    decals to read as one continuous gouge/paint-transfer trail.
    """
    profile = profile or ASPHALT_PROFILE
    size = 512
    cx = size // 2
    rng = random.Random(seed)
    base = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(base)

    def periodic_line(x0: float, width: int, alpha: int, color: tuple[int, int, int], wobble: float, phase: float, alpha_cycles: int = 0) -> None:
        points = []
        steps = 24
        for i in range(steps + 1):
            t = i / steps
            y = -36 + (size + 72) * t
            x = x0 + math.sin(t * math.pi * 2.0 + phase) * wobble + math.sin(t * math.pi * 6.0 + phase * 0.37) * wobble * 0.22
            points.append((x, y))
        if alpha_cycles == 0:
            draw.line(points, fill=(*color, alpha), width=width, joint="curve")
            return
        # Integer alpha cycles are seamless at the texture edges while breaking
        # bright paint transfer into shorter scrape fragments instead of wires.
        for i in range(steps):
            t = (i + 0.5) / steps
            wave = 0.5 - 0.5 * math.cos(t * math.pi * 2.0 * alpha_cycles)
            segment_alpha = int(alpha * (wave ** 1.35))
            if segment_alpha > 2:
                draw.line(points[i:i + 2], fill=(*color, segment_alpha), width=width)

    def emit_family(spec: dict) -> None:
        for _ in range(spec["count"]):
            x = cx + rng.gauss(0, spec["x_sigma"])
            shade = rng.randint(*spec["shade"])
            cycles = spec["cycles"]
            periodic_line(
                x,
                rng.randint(*spec["width"]),
                rng.randint(*spec["alpha"]),
                spec["color"](shade),
                rng.uniform(*spec["wobble"]),
                rng.uniform(0, math.pi * 2),
                rng.randint(*cycles) if isinstance(cycles, tuple) else cycles,
            )

    # Broad abrasion, darker gouges, then bright exposed-metal/paint transfer.
    emit_family(profile["broad"])
    emit_family(profile["gouge"])
    emit_family(profile["bright"])

    chips = profile["chips"]
    for _ in range(chips["count"]):
        side = -1 if rng.random() < 0.5 else 1
        x = cx + side * rng.uniform(chips["x_min"], chips["x_max"]) + rng.gauss(0, chips["x_sigma"])
        y = rng.uniform(chips["y_margin"], size - chips["y_margin"])
        rx = rng.uniform(*chips["rx"])
        ry = rng.uniform(*chips["ry"])
        if rng.random() < chips["bright_chance"]:
            shade = rng.randint(*chips["bright_shade"])
            color = chips["bright_color"](shade)
        else:
            shade = rng.randint(*chips["dark_shade"])
            color = chips["dark_color"](shade)
        alpha = rng.randint(*chips["alpha"])
        draw.ellipse((x - rx, y - ry, x + rx, y + ry), fill=(*color, alpha))

    # Hard lateral transparency falloff, while deliberately preserving continuity
    # at the top/bottom edges for seamless chained segments.
    arr = np.asarray(base).astype(np.float32)
    _, xx = np.mgrid[0:size, 0:size]
    lateral = np.clip((profile["lateral_core"] - np.abs(xx - cx)) / profile["lateral_falloff"], 0.0, 1.0)
    lateral = lateral * lateral * (3.0 - 2.0 * lateral)
    arr[:, :, 3] *= lateral
    base = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    base = base.filter(ImageFilter.GaussianBlur(radius=profile["blur"]))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    base.save(out_path, "PNG")


def generate_surface_roof_scrape(out_path: Path, surface: str, seed: int) -> None:
    generate_roof_scrape_track(out_path, seed, SURFACE_PROFILES[surface])
