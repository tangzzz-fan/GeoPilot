#!/usr/bin/env python3
"""Generate the GeoPilot AppIcon assets.

Requires Pillow. The committed PNGs are the source of truth; rerun this
script only when the icon artwork changes.
"""

from __future__ import annotations

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "GeoPilot" / "Assets.xcassets"
ICON_SET = ASSETS / "AppIcon.appiconset"
MARK_SET = ASSETS / "AppMark.imageset"

FINAL = 1024
RENDER = 2048
SCALE = RENDER / FINAL

LIGHT_STOPS = [(0.0, (4, 39, 105)), (0.55, (10, 93, 198)), (1.0, (54, 163, 255))]
DARK_STOPS = [(0.0, (4, 15, 36)), (0.55, (8, 42, 98)), (1.0, (15, 83, 163))]
TINTED_STOPS = [(0.0, (31, 31, 31)), (0.55, (83, 83, 83)), (1.0, (148, 148, 148))]


def background(stops: list[tuple[float, tuple[int, int, int]]]) -> Image.Image:
    y = np.linspace(0, 1, RENDER)[:, None]
    x = np.linspace(0, 1, RENDER)[None, :]
    t = np.clip(x * 0.45 + y * 0.55, 0, 1)
    out = np.zeros((RENDER, RENDER, 3), dtype=np.float64)
    for start, end in zip(stops, stops[1:]):
        t0, c0 = start
        t1, c1 = end
        mask = (t >= t0) & (t <= t1)
        local = np.clip((t - t0) / (t1 - t0), 0, 1)
        for channel in range(3):
            out[..., channel] = np.where(
                mask,
                c0[channel] + (c1[channel] - c0[channel]) * local,
                out[..., channel],
            )

    yy, xx = np.mgrid[0:RENDER, 0:RENDER]
    distance = np.sqrt((xx / RENDER) ** 2 + (yy / RENDER) ** 2)
    glow = np.clip(1 - distance / 0.62, 0, 1) ** 2 * 0.35
    out = out + (255 - out) * glow[..., None]

    edge_distance = np.sqrt(
        ((xx / RENDER - 0.5) * 2) ** 2 + ((yy / RENDER - 0.5) * 2) ** 2
    )
    vignette = np.clip((edge_distance - 0.55) / 0.65, 0, 1) ** 1.6 * 0.20
    out = out * (1 - vignette[..., None])
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGB")


def rotated_arrow() -> list[tuple[float, float]]:
    local = [(0, -325), (300, 292), (0, 160), (-300, 292)]
    angle = math.radians(35)
    cosine, sine = math.cos(angle), math.sin(angle)
    center = RENDER / 2
    rotated = []
    for x, y in local:
        x *= SCALE
        y *= SCALE
        rotated.append((center + x * cosine - y * sine, center + x * sine + y * cosine))
    return rotated


def icon_image(stops: list[tuple[float, tuple[int, int, int]]]) -> Image.Image:
    image = background(stops).convert("RGBA")
    overlay = Image.new("RGBA", (RENDER, RENDER), (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)

    for radius, alpha, width in [(470, 26, 3), (560, 18, 2)]:
        bounds = [
            RENDER / 2 - radius * SCALE,
            RENDER / 2 - radius * SCALE,
            RENDER / 2 + radius * SCALE,
            RENDER / 2 + radius * SCALE,
        ]
        draw.ellipse(bounds, outline=(255, 255, 255, alpha), width=int(width * SCALE))

    arrow = rotated_arrow()
    shadow = Image.new("RGBA", (RENDER, RENDER), (0, 0, 0, 0))
    shadow_draw = ImageDraw.Draw(shadow)
    shadow_draw.polygon([(x, y + 22 * SCALE) for x, y in arrow], fill=(0, 0, 0, 120))
    shadow = shadow.filter(ImageFilter.GaussianBlur(26 * SCALE))
    overlay = Image.alpha_composite(overlay, shadow)

    ImageDraw.Draw(overlay).polygon(arrow, fill=(255, 255, 255, 255))
    image = Image.alpha_composite(image, overlay).convert("RGB")
    return image.resize((FINAL, FINAL), Image.LANCZOS)


def write_outputs() -> None:
    ICON_SET.mkdir(parents=True, exist_ok=True)
    MARK_SET.mkdir(parents=True, exist_ok=True)

    light = icon_image(LIGHT_STOPS)
    light.save(ICON_SET / "AppIcon-1024.png")
    icon_image(DARK_STOPS).save(ICON_SET / "AppIcon-Dark-1024.png")
    icon_image(TINTED_STOPS).save(ICON_SET / "AppIcon-Tinted-1024.png")

    for size, filename in [(56, "AppMark.png"), (112, "AppMark@2x.png"), (168, "AppMark@3x.png")]:
        light.resize((size, size), Image.LANCZOS).save(MARK_SET / filename)


if __name__ == "__main__":
    write_outputs()
