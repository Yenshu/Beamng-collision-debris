# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

"""Shared decal texture output and masking helpers."""

from __future__ import annotations

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter


def apply_edge_alpha_fade(img: Image.Image, margin: float) -> None:
    size = img.width
    pixels = img.load()
    for y in range(size):
        for x in range(size):
            r, g, b, a = pixels[x, y]
            if a:
                edge = min(x, y, size - 1 - x, size - 1 - y) / margin
                pixels[x, y] = (r, g, b, int(a * max(0.0, min(1.0, edge))))


def save_decal_pair(
    img: Image.Image,
    base_stem: Path,
    smooth_roughness: float = 120.0,
    dry_roughness: float = 210.0,
    normal_strength: float = 4.0,
    detail_strength: float = 0.0,
    noise_seed_override: int | None = None,
) -> None:
    """Saves BeamNG color/opacity maps plus matching roughness and subtle normal maps."""
    base_stem.parent.mkdir(parents=True, exist_ok=True)
    r, g, b, a = img.split()
    Image.merge("RGB", (r, g, b)).save(Path(f"{base_stem}_b.color.png"), "PNG")
    a.save(Path(f"{base_stem}_o.data.png"), "PNG")

    alpha = np.asarray(a).astype(np.float32) / 255.0
    max_alpha = float(alpha.max())
    thickness = alpha / max_alpha if max_alpha > 1e-5 else alpha
    # Dark pooled/fluid areas are smooth; thin absorbed edges are rougher. The
    # transparent surround is irrelevant but stays fully rough for a clean map.
    roughness = smooth_roughness + (dry_roughness - smooth_roughness) * (1.0 - thickness)
    noise_seed = noise_seed_override
    if noise_seed is None:
        noise_seed = sum((index + 1) * ord(char) for index, char in enumerate(base_stem.name))
    noise_rng = np.random.default_rng(noise_seed)
    noise = (noise_rng.random(alpha.shape) * 255).astype(np.uint8)
    noise = np.asarray(Image.fromarray(noise, "L").filter(ImageFilter.GaussianBlur(radius=1.7))).astype(np.float32) / 255.0
    roughness += (noise - 0.5) * 22.0 * alpha
    Image.fromarray(np.clip(roughness, 0, 255).astype(np.uint8), "L").save(Path(f"{base_stem}_r.data.png"), "PNG")

    # Alpha thickness supplies the outer meniscus. Reviewed fluid artwork can
    # also contribute internal relief: dark/saturated areas read as thicker
    # liquid, while high-frequency luminance variation preserves small ripples.
    height = alpha.copy()
    if detail_strength > 0.0:
        rgba = np.asarray(img).astype(np.float32) / 255.0
        rgb = rgba[:, :, :3]
        luminance = 0.2126 * rgb[:, :, 0] + 0.7152 * rgb[:, :, 1] + 0.0722 * rgb[:, :, 2]
        saturation = rgb.max(axis=2) - rgb.min(axis=2)
        valid = alpha > 0.04
        if valid.any():
            lum_values = luminance[valid]
            lum_lo, lum_hi = np.percentile(lum_values, (8.0, 92.0))
            lum_norm = np.clip((luminance - lum_lo) / max(1e-5, lum_hi - lum_lo), 0.0, 1.0)
            sat_values = saturation[valid]
            sat_lo, sat_hi = np.percentile(sat_values, (8.0, 92.0))
            sat_norm = np.clip((saturation - sat_lo) / max(1e-5, sat_hi - sat_lo), 0.0, 1.0)
            lum_img = Image.fromarray((luminance * 255.0).astype(np.uint8), "L")
            blurred = np.asarray(lum_img.filter(ImageFilter.GaussianBlur(radius=1.4))).astype(np.float32) / 255.0
            high_frequency = luminance - blurred
            high_values = np.abs(high_frequency[valid])
            high_scale = float(np.percentile(high_values, 90.0))
            high_norm = np.clip(high_frequency / max(1e-5, high_scale * 2.0), -0.5, 0.5)
            detail = ((1.0 - lum_norm) * 0.50 + sat_norm * 0.15 + high_norm * 0.28 + (noise - 0.5) * 0.55) * alpha
            height = height + detail_strength * detail

    gy, gx = np.gradient(height)
    nx = -gx * normal_strength
    ny = -gy * normal_strength
    nz = np.ones_like(alpha)
    length = np.sqrt(nx * nx + ny * ny + nz * nz)
    normal = np.stack([
        np.clip((nx / length) * 127.5 + 127.5, 0, 255),
        np.clip((ny / length) * 127.5 + 127.5, 0, 255),
        np.clip((nz / length) * 127.5 + 127.5, 0, 255),
    ], axis=2).astype(np.uint8)
    Image.fromarray(normal, "RGB").save(Path(f"{base_stem}_nm.normal.png"), "PNG")


def apply_radial_mask(img: Image.Image) -> None:
    """Fades alpha smoothly near the edges so decals never clip as squares."""
    size = img.width
    cx = cy = size // 2
    pixels = img.load()
    max_r = size * 0.48
    fade_start = size * 0.30
    for py in range(size):
        dy = py - cy
        for px in range(size):
            dx = px - cx
            d = math.sqrt(dx * dx + dy * dy)
            if d > fade_start:
                r, g, b, a = pixels[px, py]
                if a > 0:
                    t = max(0.0, min(1.0, (max_r - d) / (max_r - fade_start)))
                    pixels[px, py] = (r, g, b, int(a * (t * t)))
