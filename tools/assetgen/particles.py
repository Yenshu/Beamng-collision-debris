# Copyright (c) 2026 Yenshu
# SPDX-License-Identifier: MPL-2.0

"""Deterministic particle sprite generation."""

from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

SIZE = 64
SUPERSAMPLE = 4


def _intensity_layer(mask: Image.Image, intensity: float, alpha_scale: float) -> Image.Image:
    value = int(round(intensity * 255))
    intensity_channel = mask.point(lambda alpha: value if alpha else 255)
    alpha_channel = mask.point(lambda alpha: int(round(alpha * alpha_scale)))
    return Image.merge("RGBA", (intensity_channel, intensity_channel, intensity_channel, alpha_channel))


def _round_teardrop_mask() -> Image.Image:
    scale = SUPERSAMPLE
    width = SIZE * scale
    height = SIZE * scale
    mask = Image.new("L", (width, height), 0)
    draw = ImageDraw.Draw(mask)

    def scaled(box):
        return tuple(int(round(value * scale)) for value in box)

    draw.ellipse(scaled((18, 24, 46, 52)), fill=255)
    draw.ellipse(scaled((22, 10, 42, 38)), fill=255)
    draw.rectangle(scaled((22, 24, 42, 38)), fill=255)
    return mask.resize((SIZE, SIZE), Image.Resampling.LANCZOS)


def generate_liquid_droplet_sprite(path: Path) -> None:
    """Generate the approved round-teardrop sprite as a tintable grayscale alpha sprite."""
    path.parent.mkdir(parents=True, exist_ok=True)

    binary = lambda mask: mask.point(lambda alpha: 255 if alpha else 0)
    outer = binary(_round_teardrop_mask())
    core = outer.filter(ImageFilter.MinFilter(5))
    rim = ImageChops.subtract(outer, core)

    image = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 0))
    image.alpha_composite(_intensity_layer(outer, 0.9, 1.0))
    image.alpha_composite(_intensity_layer(rim, 1.0, 1.0))
    image.alpha_composite(_intensity_layer(core, 0.9, 1.0))
    image.save(path)
