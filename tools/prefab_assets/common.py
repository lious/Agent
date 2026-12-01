"""Shared helpers for original, license-clean prefab generation."""

from __future__ import annotations

import hashlib
import math
from io import BytesIO
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "packages/studio_prefab_assets/assets/prefab"
GOLDENS_JSON = ROOT / "packages/studio_prefab_assets/test/lut_goldens.json"
GOLDENS_DART = ROOT / "packages/studio_prefab_assets/test/lut_goldens.dart"

LICENSE_ID = "CC0-1.0"
RIGHTS = {
    "commercial": True,
    "redistributable": True,
    "origin": "original-procedural",
    "thirdPartyCapture": False,
}

LUT_SIZE = 17
STICKER_SIZE = 256
COVER_W, COVER_H = 640, 360


def clamp(x: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return lo if x < lo else hi if x > hi else x


def sha256_hex(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def luma(r: float, g: float, b: float) -> float:
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def apply_sat(r: float, g: float, b: float, amount: float) -> tuple[float, float, float]:
    y = luma(r, g, b)
    return (
        clamp(y + (r - y) * amount),
        clamp(y + (g - y) * amount),
        clamp(y + (b - y) * amount),
    )


def s_curve(x: float, contrast: float, pivot: float = 0.5) -> float:
    return clamp(pivot + (x - pivot) * contrast)


def sigmoid_curve(x: float, contrast: float, pivot: float = 0.5) -> float:
    """Smooth film-like S curve. contrast=1 is nearly linear around mid-grey."""
    k = 8.0 * (contrast - 1.0) + 4.0 * (1.0 if contrast >= 1 else contrast)
    # Remap through logistic so mid stays near pivot.

    def sig(t: float) -> float:
        return 1.0 / (1.0 + math.exp(-k * (t - pivot)))

    lo, hi = sig(0.0), sig(1.0)
    return clamp((sig(x) - lo) / (hi - lo) if hi > lo else x)


def highlight_roll(x: float, start: float = 0.72, amount: float = 0.45) -> float:
    if x <= start:
        return x
    t = (x - start) / (1.0 - start)
    return clamp(start + (1.0 - start) * (t / (1.0 + amount * t)))


def shadow_lift(x: float, amount: float, end: float = 0.35) -> float:
    if x >= end:
        return x
    t = 1.0 - x / end
    return clamp(x + amount * t * t)


def split_tone(
    r: float,
    g: float,
    b: float,
    shadow: tuple[float, float, float],
    highlight: tuple[float, float, float],
    amount: float = 0.18,
    balance: float = 0.5,
) -> tuple[float, float, float]:
    y = luma(r, g, b)
    # Smooth weight: 0 in deep shadows, 1 in highlights.
    w = clamp((y - (balance - 0.35)) / 0.7)
    sr, sg, sb = shadow
    hr, hg, hb = highlight
    tr = sr * (1 - w) + hr * w
    tg = sg * (1 - w) + hg * w
    tb = sb * (1 - w) + hb * w
    return (
        clamp(r + (tr - 0.5) * amount * 2),
        clamp(g + (tg - 0.5) * amount * 2),
        clamp(b + (tb - 0.5) * amount * 2),
    )


def temperature_tint(r: float, g: float, b: float, temp: float, tint: float = 0.0) -> tuple[float, float, float]:
    """temp >0 warms (more R, less B); tint >0 is magenta, <0 is green."""
    return (
        clamp(r + temp * 0.08 - tint * 0.02),
        clamp(g + tint * 0.06),
        clamp(b - temp * 0.08 - tint * 0.02),
    )


def lin(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def contrast_ratio(hex_a: str, hex_b: str) -> float:
    def lum(h: str) -> float:
        n = int(h, 16)
        r, g, b = ((n >> 16) & 255) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255
        L = 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
        return L

    l1, l2 = lum(hex_a), lum(hex_b)
    lighter, darker = (l1, l2) if l1 >= l2 else (l2, l1)
    return (lighter + 0.05) / (darker + 0.05)


def png_bytes(img: Image.Image) -> bytes:
    buf = BytesIO()
    img.save(buf, format="PNG", optimize=True)
    return buf.getvalue()


def write_png(path: Path, img: Image.Image) -> bytes:
    data = png_bytes(img)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    return data


def write_text(path: Path, text: str, encoding: str = "utf-8") -> bytes:
    data = text.encode(encoding)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    return data


def svg_doc(body: str, w: int = 128, h: int = 128, bg: str | None = None) -> str:
    backdrop = f'<rect width="{w}" height="{h}" fill="{bg}"/>' if bg else ""
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" '
        f'viewBox="0 0 {w} {h}" fill="none">{backdrop}{body}</svg>\n'
    )


def lerp_color(c0: tuple[int, ...], c1: tuple[int, ...], t: float) -> tuple[int, ...]:
    t = clamp(t)
    return tuple(int(round(a + (b - a) * t)) for a, b in zip(c0, c1))


def linear_gradient(size: tuple[int, int], c0, c1, vertical: bool = True) -> Image.Image:
    w, h = size
    img = Image.new("RGBA", (w, h))
    px = img.load()
    if vertical:
        for y in range(h):
            col = lerp_color(c0, c1, y / max(h - 1, 1))
            for x in range(w):
                px[x, y] = col
    else:
        for x in range(w):
            col = lerp_color(c0, c1, x / max(w - 1, 1))
            for y in range(h):
                px[x, y] = col
    return img


def radial_gradient(size: tuple[int, int], cx: float, cy: float, radius: float, c0, c1) -> Image.Image:
    w, h = size
    img = Image.new("RGBA", (w, h))
    px = img.load()
    for y in range(h):
        for x in range(w):
            t = math.hypot(x - cx, y - cy) / max(radius, 1)
            px[x, y] = lerp_color(c0, c1, t)
    return img


def apply_shadow(
    fg: Image.Image,
    offset: tuple[int, int] = (4, 7),
    blur: int = 6,
    color: tuple[int, int, int, int] = (11, 18, 32, 120),
) -> Image.Image:
    w, h = fg.size
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    alpha = fg.split()[-1]
    shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    shadow.paste(Image.new("RGBA", (w, h), color), (0, 0), alpha)
    shadow = shadow.filter(ImageFilter.GaussianBlur(blur))
    canvas.paste(shadow, offset, shadow)
    return Image.alpha_composite(canvas, fg)


def paste_masked(base: Image.Image, overlay: Image.Image, mask: Image.Image) -> Image.Image:
    layer = Image.new("RGBA", base.size, (0, 0, 0, 0))
    if mask.mode != "L":
        mask = mask.convert("L")
    layer.paste(overlay, (0, 0), mask)
    return Image.alpha_composite(base, layer)


def asset_entry(
    *,
    id: str,
    type: str,
    path: str,
    data: bytes,
    media_type: str,
    label: str,
    meta: dict | None = None,
) -> dict:
    entry = {
        "id": id,
        "type": type,
        "path": path,
        "mediaType": media_type,
        "bytes": len(data),
        "sha256": sha256_hex(data),
        "license": LICENSE_ID,
        "rights": dict(RIGHTS),
        "label": label,
    }
    if meta:
        entry["meta"] = meta
    return entry
