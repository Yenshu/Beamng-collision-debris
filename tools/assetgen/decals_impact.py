# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

"""Generated pure ground-impact decal textures validated in the candidate review."""

from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

from assetgen.decal_utils import save_decal_pair

SIZE = 512
CX = CY = SIZE // 2


def edge_fade(im: Image.Image) -> Image.Image:
    mask = Image.new("L", (SIZE, SIZE), 0)
    mask_draw = ImageDraw.Draw(mask)
    mask_draw.ellipse((10, 10, SIZE - 10, SIZE - 10), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(15))
    alpha = im.getchannel("A")
    im.putalpha(Image.composite(alpha, Image.new("L", (SIZE, SIZE), 0), mask))
    return im


def noise_mask(seed: int, radius: float, elong: float, blur: float, threshold: int) -> Image.Image:
    rng = random.Random(seed)
    small = 64
    noise = Image.new("L", (small, small), 0)
    pixels = noise.load()
    for y in range(small):
        for x in range(small):
            pixels[x, y] = rng.randrange(256)
    noise = noise.resize((SIZE, SIZE), Image.Resampling.BICUBIC).filter(ImageFilter.GaussianBlur(18))
    radial = Image.new("L", (SIZE, SIZE), 0)
    radial_pixels = radial.load()
    noise_pixels = noise.load()
    for y in range(SIZE):
        for x in range(SIZE):
            dx = (x - CX) / radius
            dy = (y - CY) / (radius * elong)
            falloff = max(0.0, 1.0 - (dx * dx + dy * dy))
            radial_pixels[x, y] = int(noise_pixels[x, y] * falloff)
    return radial.point(lambda value: 255 if value > threshold else max(0, int((value / threshold) * 110))).filter(ImageFilter.GaussianBlur(blur))


def tint_from_mask(mask: Image.Image, color: tuple[int, int, int, int]) -> Image.Image:
    im = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    solid = Image.new("RGBA", (SIZE, SIZE), color)
    alpha_scale = color[3] / 255
    solid.putalpha(mask.point(lambda value: int(value * alpha_scale)))
    return Image.alpha_composite(im, solid)


def crack_path(rng: random.Random, x: float, y: float, angle: float, length: float, wander: float = 0.28, stepmin: float = 9, stepmax: float = 18):
    points = [(x, y)]
    distance = 0.0
    while distance < length:
        step = rng.uniform(stepmin, stepmax)
        angle += rng.gauss(0, wander)
        distance += step
        x += math.cos(angle) * step
        y += math.sin(angle) * step
        points.append((x, y))
    return points


def draw_crack(draw: ImageDraw.ImageDraw, rng: random.Random, points, width: int = 1, dark_alpha: int = 165, lip: bool = True) -> None:
    if lip:
        draw.line(points, fill=(112, 106, 94, rng.randint(35, 65)), width=width + 2, joint="curve")
    draw.line(points, fill=(2, 3, 4, rng.randint(max(60, dark_alpha - 35), dark_alpha)), width=width, joint="curve")


def short_gouge(draw: ImageDraw.ImageDraw, x: float, y: float, angle: float, length: float, width: int, rng: random.Random, alpha: int = 145) -> None:
    dx = math.cos(angle) * length / 2
    dy = math.sin(angle) * length / 2
    dark = rng.randint(3, 18)
    draw.line((x - dx, y - dy, x + dx, y + dy), fill=(dark, dark, dark, rng.randint(int(alpha * 0.7), alpha)), width=width)
    if rng.random() < 0.7:
        offset_x = math.cos(angle + math.pi / 2) * width
        offset_y = math.sin(angle + math.pi / 2) * width
        pale = rng.randint(94, 132)
        draw.line((x - dx + offset_x, y - dy + offset_y, x + dx + offset_x, y + dy + offset_y), fill=(pale, pale, pale - 5, rng.randint(35, 82)), width=1)


def embedded_specks(draw: ImageDraw.ImageDraw, rng: random.Random, count: int = 40, sigma: float = 50) -> None:
    # Tiny mineral grains embedded in fractured asphalt; too small and sparse to read as loose debris.
    for _ in range(count):
        x = CX + rng.gauss(0, sigma)
        y = CY + rng.gauss(0, sigma)
        if not (25 < x < SIZE - 25 and 25 < y < SIZE - 25):
            continue
        if abs(x - CX) + abs(y - CY) > 125 and rng.random() < 0.75:
            continue
        radius = rng.uniform(0.45, 1.25)
        shade = rng.choice((rng.randint(90, 142), rng.randint(18, 45)))
        draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=(shade, shade, shade - 2, rng.randint(45, 105)))


def chipped_depression_image(seed: int = 802) -> Image.Image:
    rng = random.Random(seed)
    im = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    bed = noise_mask(seed, 104, 0.82, 16, 82)
    im.alpha_composite(tint_from_mask(bed, (82, 80, 73, 26)))
    core = noise_mask(seed + 11, 68, 0.82, 8, 76)
    im.alpha_composite(tint_from_mask(core, (9, 10, 11, 105)))
    draw = ImageDraw.Draw(im, "RGBA")
    for _ in range(12):
        start_angle = rng.uniform(0, math.tau)
        radius = rng.uniform(42, 68)
        arc_length = rng.uniform(0.12, 0.32)
        steps = rng.randint(3, 6)
        points = []
        for index in range(steps):
            angle = start_angle + arc_length * index / max(1, steps - 1)
            arc_radius = radius + rng.gauss(0, 3)
            points.append((CX + math.cos(angle) * arc_radius, CY + math.sin(angle) * arc_radius * 0.82))
        shade = rng.randint(88, 130)
        draw.line(points, fill=(shade, shade, shade - 5, rng.randint(45, 92)), width=rng.randint(1, 3), joint="curve")
    for _ in range(26):
        x = CX + rng.gauss(0, 38)
        y = CY + rng.gauss(0, 28)
        short_gouge(draw, x, y, rng.uniform(0, math.tau), rng.uniform(6, 24), max(1, int(rng.uniform(1, 3))), rng, 120)
    embedded_specks(draw, rng, 48, 42)
    return edge_fade(im.filter(ImageFilter.GaussianBlur(0.18)))


def crushed_impact_star_image(seed: int = 803) -> Image.Image:
    rng = random.Random(seed)
    im = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    bed = noise_mask(seed, 78, 1.0, 10, 82)
    im.alpha_composite(tint_from_mask(bed, (72, 70, 65, 32)))
    core = noise_mask(seed + 5, 50, 0.9, 6, 66)
    im.alpha_composite(tint_from_mask(core, (5, 6, 7, 142)))
    draw = ImageDraw.Draw(im, "RGBA")
    for arm in range(11):
        base_angle = arm / 11 * math.tau + rng.uniform(-0.22, 0.22)
        length = rng.uniform(25, 72)
        points = crack_path(rng, CX + rng.uniform(-4, 4), CY + rng.uniform(-4, 4), base_angle, length, 0.38, 7, 14)
        draw_crack(draw, rng, points, width=1, dark_alpha=rng.randint(130, 190), lip=rng.random() < 0.6)
    for _ in range(24):
        angle = rng.uniform(0, math.tau)
        radius = rng.uniform(0, 48)
        x = CX + math.cos(angle) * radius + rng.gauss(0, 5)
        y = CY + math.sin(angle) * radius + rng.gauss(0, 5)
        short_gouge(draw, x, y, angle + rng.gauss(0, 0.6), rng.uniform(6, 24), max(1, int(rng.uniform(1, 3))), rng, 145)
    embedded_specks(draw, rng, 55, 43)
    return edge_fade(im)


def punched_asphalt_spall_image(seed: int = 805) -> Image.Image:
    rng = random.Random(seed)
    im = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    rim = noise_mask(seed, 76, 0.86, 7, 65)
    im.alpha_composite(tint_from_mask(rim, (5, 6, 7, 128)))
    inner = noise_mask(seed + 13, 53, 0.78, 9, 80)
    im.alpha_composite(tint_from_mask(inner, (84, 82, 75, 55)))
    center = noise_mask(seed + 19, 34, 0.75, 5, 72)
    im.alpha_composite(tint_from_mask(center, (18, 19, 20, 72)))
    draw = ImageDraw.Draw(im, "RGBA")
    for arm in range(6):
        base_angle = arm / 6 * math.tau + rng.uniform(-0.4, 0.4)
        points = crack_path(rng, CX + rng.uniform(-5, 5), CY + rng.uniform(-5, 5), base_angle, rng.uniform(30, 72), 0.38, 7, 13)
        draw_crack(draw, rng, points, width=1, dark_alpha=rng.randint(120, 170), lip=True)
    for _ in range(18):
        x = CX + rng.gauss(0, 35)
        y = CY + rng.gauss(0, 27)
        short_gouge(draw, x, y, rng.uniform(0, math.tau), rng.uniform(5, 20), max(1, int(rng.uniform(1, 3))), rng, 132)
    embedded_specks(draw, rng, 52, 40)
    return edge_fade(im.filter(ImageFilter.GaussianBlur(0.2)))


def generate_impact_decal(out_path: Path, kind: str) -> None:
    generators = {
        "impact_chipped": chipped_depression_image,
        "impact_crushed": crushed_impact_star_image,
        "impact_spall": punched_asphalt_spall_image,
    }
    if kind not in generators:
        raise ValueError(f"unknown impact decal kind: {kind}")
    image = generators[kind]()
    save_decal_pair(image, out_path, smooth_roughness=190.0, dry_roughness=245.0, normal_strength=4.5)
