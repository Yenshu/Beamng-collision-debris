# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

"""Deterministic particle sprite generation."""

from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 256


def _smoothstep(value: np.ndarray) -> np.ndarray:
    t = np.clip(value, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _ellipse_alpha(half_width: float, half_height: float, softness: float, strength: float, exponent: float = 4.0) -> np.ndarray:
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float64)
    center = (SIZE - 1) / 2
    distance = (np.abs((x - center) / half_width) ** exponent + np.abs((y - center) / half_height) ** exponent) ** (1.0 / exponent)
    coverage = _smoothstep((1.0 + softness - distance) / (softness * 2.0))
    return coverage * strength


def _halo_alpha() -> np.ndarray:
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float64)
    center = (SIZE - 1) / 2
    x_norm = (x - center) / (SIZE * 0.5)
    y_norm = (y - center) / (SIZE * 0.5)
    ellipse = np.exp(-((x_norm / 0.90) ** 2 + (y_norm / 0.65) ** 2))
    ellipse = np.maximum(ellipse - 0.025, 0.0) / 0.975
    return (ellipse ** 1.25) * 0.34


def _composite(base: np.ndarray, color: tuple[float, float, float], alpha: np.ndarray) -> np.ndarray:
    color_array = np.zeros_like(base)
    color_array[..., 0] = color[0]
    color_array[..., 1] = color[1]
    color_array[..., 2] = color[2]
    alpha = np.clip(alpha, 0.0, 1.0)
    inverse = 1.0 - alpha
    output_alpha = alpha + base[..., 3] * inverse
    numerator = color_array[..., :3] * alpha[..., None] + base[..., :3] * base[..., 3, None] * inverse[..., None]
    visible = output_alpha > 0.0
    base[..., :3] = 0.0
    base[..., :3][visible] = numerator[visible] / output_alpha[visible, None]
    base[..., 3] = output_alpha
    return base


def generate_liquid_flare_sprite(path: Path, halo_color: tuple[float, float, float], shoulder_color: tuple[float, float, float]) -> None:
    """Generate a stock-spark-like horizontal flare with a fluid-colored halo."""
    path.parent.mkdir(parents=True, exist_ok=True)

    image = np.zeros((SIZE, SIZE, 4), dtype=np.float64)
    image = _composite(image, halo_color, _halo_alpha())
    image = _composite(image, shoulder_color, _ellipse_alpha(76.0, 28.0, 0.14, 0.88, exponent=2.0))
    image = _composite(image, (0.82, 0.82, 0.82), _ellipse_alpha(56.0, 16.0, 0.16, 1.0, exponent=2.0))

    transparent = image[..., 3] <= 0.0
    image[transparent, :3] = 0.0
    pixels = np.clip(np.round(image * 255.0), 0, 255).astype(np.uint8)
    Image.fromarray(pixels, "RGBA").save(path)


def generate_liquid_flare_sprites(directory: Path) -> None:
    generate_liquid_flare_sprite(
        directory / "liquid_flare_oil.color.png",
        halo_color=(1.0, 0.28, 0.0),
        shoulder_color=(1.0, 0.50, 0.0),
    )
    generate_liquid_flare_sprite(
        directory / "liquid_flare_coolant.color.png",
        halo_color=(0.0, 0.38, 0.15),
        shoulder_color=(0.0, 0.90, 0.36),
    )
