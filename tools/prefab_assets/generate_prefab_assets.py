#!/usr/bin/env python3
"""Generate original, license-clean starter prefab assets for Increment 4.92.

Every byte is produced here. There is no third-party scrape, font file,
audio, photograph, or vendor LUT. Re-run this script to rebuild the
tree under packages/studio_prefab_assets/assets/prefab/.
"""

from __future__ import annotations

import hashlib
import json
import math
import struct
import zlib
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "packages/studio_prefab_assets/assets/prefab"
GOLDENS = ROOT / "packages/studio_prefab_assets/test/lut_goldens.json"

LICENSE_ID = "CC0-1.0"
RIGHTS = {
    "commercial": True,
    "redistributable": True,
    "origin": "original-procedural",
    "thirdPartyCapture": False,
}

LUT_SIZE = 17


def clamp(x: float) -> float:
    return 0.0 if x < 0.0 else 1.0 if x > 1.0 else x


def sha256_hex(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def s_curve(x: float, contrast: float) -> float:
    return clamp(0.5 + (x - 0.5) * contrast)


def luma(r: float, g: float, b: float) -> float:
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def apply_sat(r: float, g: float, b: float, amount: float) -> tuple[float, float, float]:
    y = luma(r, g, b)
    return (
        clamp(y + (r - y) * amount),
        clamp(y + (g - y) * amount),
        clamp(y + (b - y) * amount),
    )


def lut_neutral(r: float, g: float, b: float) -> tuple[float, float, float]:
    """Identity calibration. Lattice and mid-points must round-trip."""
    return r, g, b


def lut_warm_cinema(r: float, g: float, b: float) -> tuple[float, float, float]:
    r2 = clamp(s_curve(r, 1.18) * 1.06 + 0.020)
    g2 = clamp(s_curve(g, 1.14) * 1.00 + 0.005)
    b2 = clamp(s_curve(b, 1.16) * 0.88 - 0.010)
    return apply_sat(r2, g2, b2, 1.08)


def lut_cool_documentary(r: float, g: float, b: float) -> tuple[float, float, float]:
    # Flatter midtones, cooler balance, slightly lifted shadows.
    def flatten(x: float) -> float:
        return clamp(x * 0.88 + 0.06 + 0.06 * x * (1 - x))

    r2 = clamp(flatten(r) * 0.92)
    g2 = clamp(flatten(g) * 0.98)
    b2 = clamp(flatten(b) * 1.08 + 0.02)
    return apply_sat(r2, g2, b2, 0.92)


def lut_film_high_contrast(r: float, g: float, b: float) -> tuple[float, float, float]:
    r2, g2, b2 = s_curve(r, 1.45), s_curve(g, 1.42), s_curve(b, 1.48)
    r2, g2, b2 = apply_sat(r2, g2, b2, 1.22)
    # Mild print-density rolloff in highlights.
    def roll(x: float) -> float:
        return clamp(x - 0.04 * max(0.0, x - 0.75) ** 2)

    return roll(r2), roll(g2), roll(b2)


def lut_soft_japanese(r: float, g: float, b: float) -> tuple[float, float, float]:
    # Lifted blacks, compressed contrast, pastel warmth in highlights.
    def soft(x: float) -> float:
        return clamp(x * 0.82 + 0.09)

    r2, g2, b2 = soft(r), soft(g), soft(b)
    r2 = clamp(r2 + 0.03 * r2)
    b2 = clamp(b2 - 0.02 * b2)
    return apply_sat(r2, g2, b2, 0.78)


LUTS = [
    {
        "id": "lut.neutral-calibration",
        "file": "luts/neutral-calibration.cube",
        "title": "Studio Neutral Calibration",
        "label": "Neutral calibration",
        "style": "neutral",
        "fn": lut_neutral,
    },
    {
        "id": "lut.warm-cinema",
        "file": "luts/warm-cinema.cube",
        "title": "Studio Warm Cinema",
        "label": "Warm cinema",
        "style": "warmCinema",
        "fn": lut_warm_cinema,
    },
    {
        "id": "lut.cool-documentary",
        "file": "luts/cool-documentary.cube",
        "title": "Studio Cool Documentary",
        "label": "Cool documentary",
        "style": "coolDocumentary",
        "fn": lut_cool_documentary,
    },
    {
        "id": "lut.film-high-contrast",
        "file": "luts/film-high-contrast.cube",
        "title": "Studio Film High Contrast",
        "label": "Film high contrast",
        "style": "filmHighContrast",
        "fn": lut_film_high_contrast,
    },
    {
        "id": "lut.soft-japanese",
        "file": "luts/soft-japanese.cube",
        "title": "Studio Soft Japanese",
        "label": "Soft Japanese",
        "style": "softJapanese",
        "fn": lut_soft_japanese,
    },
]


def write_cube(path: Path, title: str, fn) -> bytes:
    lines = [
        f'TITLE "{title}"',
        f"LUT_3D_SIZE {LUT_SIZE}",
        "DOMAIN_MIN 0.0 0.0 0.0",
        "DOMAIN_MAX 1.0 1.0 1.0",
    ]
    denom = LUT_SIZE - 1
    for b in range(LUT_SIZE):
        for g in range(LUT_SIZE):
            for r in range(LUT_SIZE):
                R, G, B = fn(r / denom, g / denom, b / denom)
                lines.append(f"{R:.6f} {G:.6f} {B:.6f}")
    data = ("\n".join(lines) + "\n").encode("ascii")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    return data


def trilinear(fn, r: float, g: float, b: float) -> tuple[float, float, float]:
    """Sample the discrete cube the same way the Dart parser will."""
    n = LUT_SIZE - 1
    def coord(x: float):
        x = clamp(x) * n
        i0 = int(math.floor(x))
        if i0 >= n:
            return n, n, 0.0
        return i0, i0 + 1, x - i0

    r0, r1, rf = coord(r)
    g0, g1, gf = coord(g)
    b0, b1, bf = coord(b)

    def at(ri, gi, bi):
        return fn(ri / n, gi / n, bi / n)

    c000 = at(r0, g0, b0)
    c100 = at(r1, g0, b0)
    c010 = at(r0, g1, b0)
    c110 = at(r1, g1, b0)
    c001 = at(r0, g0, b1)
    c101 = at(r1, g0, b1)
    c011 = at(r0, g1, b1)
    c111 = at(r1, g1, b1)

    def lerp(a, b, t):
        return a + (b - a) * t

    out = []
    for i in range(3):
        c00 = lerp(c000[i], c100[i], rf)
        c10 = lerp(c010[i], c110[i], rf)
        c01 = lerp(c001[i], c101[i], rf)
        c11 = lerp(c011[i], c111[i], rf)
        c0 = lerp(c00, c10, gf)
        c1 = lerp(c01, c11, gf)
        out.append(lerp(c0, c1, bf))
    return out[0], out[1], out[2]


SAMPLE_POINTS = [
    (0.0, 0.0, 0.0),
    (1.0, 1.0, 1.0),
    (0.5, 0.5, 0.5),
    (0.5, 0.25, 0.75),
    (0.25, 0.5, 0.125),
    (1 / 16, 5 / 16, 11 / 16),
]


def png_bytes(img: Image.Image) -> bytes:
    from io import BytesIO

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


# --- SVG helpers (no external refs, no webfonts) ---

def svg_doc(body: str, w: int = 128, h: int = 128, bg: str | None = None) -> str:
    backdrop = f'<rect width="{w}" height="{h}" fill="{bg}"/>' if bg else ""
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" '
        f'viewBox="0 0 {w} {h}" fill="none">{backdrop}{body}</svg>\n'
    )


def sticker_svgs() -> dict[str, tuple[str, dict]]:
    """Original geometric sticker marks. Colors are original, not brand marks."""
    items = {}

    # Clapboard
    body = (
        '<rect x="18" y="40" width="92" height="64" rx="4" fill="#1B1E28" stroke="#F4F6FA" stroke-width="3"/>'
        '<rect x="18" y="22" width="92" height="22" rx="3" fill="#242833" stroke="#F4F6FA" stroke-width="3"/>'
        '<path d="M26 22l12 22M42 22l12 22M58 22l12 22M74 22l12 22M90 22l12 22" stroke="#8EC0FF" stroke-width="6"/>'
        '<rect x="30" y="54" width="40" height="8" fill="#C8CEDA"/>'
        '<rect x="30" y="70" width="68" height="6" fill="#4A5163"/>'
        '<rect x="30" y="82" width="52" height="6" fill="#4A5163"/>'
    )
    items["sticker.clapboard"] = (
        svg_doc(body),
        {"category": "production", "label": "Clapboard", "anchor": [0.5, 0.5], "defaultScale": 1.0, "safeArea": [0.08, 0.08, 0.08, 0.08]},
    )

    # Star burst
    # 5-point star centered at 64,64
    pts = []
    for i in range(5):
        a = math.radians(-90 + i * 72)
        b = math.radians(-90 + i * 72 + 36)
        pts.append((64 + 46 * math.cos(a), 64 + 46 * math.sin(a)))
        pts.append((64 + 20 * math.cos(b), 64 + 20 * math.sin(b)))
    star = " ".join(f"{x:.2f},{y:.2f}" for x, y in pts)
    body = f'<polygon points="{star}" fill="#E8C15A" stroke="#0B1220" stroke-width="3" stroke-linejoin="round"/>'
    items["sticker.star"] = (
        svg_doc(body),
        {"category": "accent", "label": "Star burst", "anchor": [0.5, 0.5], "defaultScale": 0.9, "safeArea": [0.1, 0.1, 0.1, 0.1]},
    )

    # Location pin
    body = (
        '<path d="M64 18c-20 0-36 16-36 36 0 28 36 58 36 58s36-30 36-58c0-20-16-36-36-36z" fill="#FF9A94" stroke="#0B1220" stroke-width="3"/>'
        '<circle cx="64" cy="52" r="12" fill="#F4F6FA"/>'
    )
    items["sticker.pin"] = (
        svg_doc(body),
        {"category": "location", "label": "Location pin", "anchor": [0.5, 0.82], "defaultScale": 1.0, "safeArea": [0.12, 0.08, 0.12, 0.04]},
    )

    # Heart
    body = (
        '<path d="M64 108S20 78 20 48c0-16 12-28 28-28 10 0 16 6 16 6s6-6 16-6c16 0 28 12 28 28 0 30-44 60-44 60z" '
        'fill="#FF9A94" stroke="#0B1220" stroke-width="3" stroke-linejoin="round"/>'
    )
    items["sticker.heart"] = (
        svg_doc(body),
        {"category": "accent", "label": "Heart", "anchor": [0.5, 0.55], "defaultScale": 0.95, "safeArea": [0.12, 0.1, 0.12, 0.08]},
    )

    # Spark (4-point burst)
    body = (
        '<path d="M64 10l10 40 40 10-40 10-10 40-10-40-40-10 40-10z" fill="#8EC0FF" stroke="#0B1220" stroke-width="3" stroke-linejoin="round"/>'
        '<circle cx="64" cy="60" r="8" fill="#F4F6FA"/>'
    )
    items["sticker.spark"] = (
        svg_doc(body),
        {"category": "accent", "label": "Spark", "anchor": [0.5, 0.47], "defaultScale": 0.85, "safeArea": [0.1, 0.08, 0.1, 0.08]},
    )

    # Chevron arrow
    body = (
        '<path d="M28 24l72 40-72 40 18-40z" fill="#8ED9A4" stroke="#0B1220" stroke-width="3" stroke-linejoin="round"/>'
    )
    items["sticker.chevron"] = (
        svg_doc(body),
        {"category": "direction", "label": "Chevron", "anchor": [0.55, 0.5], "defaultScale": 0.9, "safeArea": [0.12, 0.12, 0.1, 0.12]},
    )

    # Check badge
    body = (
        '<circle cx="64" cy="64" r="46" fill="#8ED9A4" stroke="#0B1220" stroke-width="3"/>'
        '<path d="M42 66l14 16 30-36" fill="none" stroke="#0B1220" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"/>'
    )
    items["sticker.check"] = (
        svg_doc(body),
        {"category": "status", "label": "Check badge", "anchor": [0.5, 0.5], "defaultScale": 0.9, "safeArea": [0.1, 0.1, 0.1, 0.1]},
    )

    # Film frame
    body = (
        '<rect x="16" y="28" width="96" height="72" rx="4" fill="#1B1E28" stroke="#F4F6FA" stroke-width="3"/>'
        '<rect x="32" y="40" width="64" height="48" fill="#8EC0FF"/>'
        + "".join(
            f'<rect x="{x}" y="{y}" width="8" height="8" fill="#C8CEDA"/>'
            for x in (20, 100)
            for y in (34, 48, 62, 76)
        )
    )
    items["sticker.film-frame"] = (
        svg_doc(body),
        {"category": "production", "label": "Film frame", "anchor": [0.5, 0.5], "defaultScale": 1.0, "safeArea": [0.08, 0.14, 0.08, 0.14]},
    )
    return items


def raster_sticker(kind: str, size: int = 128) -> Image.Image:
    """Paint a PNG twin of each sticker with the same geometry. No fonts."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    s = size / 128.0

    def xy(*pts):
        return [(p[0] * s, p[1] * s) for p in pts]

    def r(box, **kw):
        d.rounded_rectangle([box[0] * s, box[1] * s, box[2] * s, box[3] * s], **kw)

    def rect(box, **kw):
        d.rectangle([box[0] * s, box[1] * s, box[2] * s, box[3] * s], **kw)

    ink = (11, 18, 32, 255)
    paper = (244, 246, 250, 255)
    accent = (142, 192, 255, 255)
    gold = (232, 193, 90, 255)
    coral = (255, 154, 148, 255)
    ok = (142, 217, 164, 255)
    bay = (27, 30, 40, 255)
    raised = (36, 40, 51, 255)
    hair = (74, 81, 99, 255)
    secondary = (200, 206, 218, 255)

    if kind == "sticker.clapboard":
        r((18, 40, 110, 104), radius=4 * s, fill=bay, outline=paper, width=max(1, int(3 * s)))
        r((18, 22, 110, 44), radius=3 * s, fill=raised, outline=paper, width=max(1, int(3 * s)))
        for x in (26, 42, 58, 74, 90):
            d.line(xy((x, 22), (x + 12, 44)), fill=accent, width=max(1, int(6 * s)))
        rect((30, 54, 70, 62), fill=secondary)
        rect((30, 70, 98, 76), fill=hair)
        rect((30, 82, 82, 88), fill=hair)
    elif kind == "sticker.star":
        pts = []
        for i in range(5):
            a = math.radians(-90 + i * 72)
            b = math.radians(-90 + i * 72 + 36)
            pts.append((64 + 46 * math.cos(a), 64 + 46 * math.sin(a)))
            pts.append((64 + 20 * math.cos(b), 64 + 20 * math.sin(b)))
        d.polygon(xy(*pts), fill=gold, outline=ink)
    elif kind == "sticker.pin":
        # pin body as a teardrop approximation
        d.polygon(xy((64, 112), (28, 52), (36, 36), (64, 18), (92, 36), (100, 52)), fill=coral, outline=ink)
        d.ellipse([28 * s, 18 * s, 100 * s, 90 * s], fill=coral, outline=ink, width=max(1, int(3 * s)))
        d.polygon(xy((36, 70), (64, 112), (92, 70)), fill=coral, outline=ink)
        d.ellipse([52 * s, 40 * s, 76 * s, 64 * s], fill=paper)
    elif kind == "sticker.heart":
        d.ellipse([20 * s, 20 * s, 68 * s, 68 * s], fill=coral, outline=ink, width=max(1, int(3 * s)))
        d.ellipse([60 * s, 20 * s, 108 * s, 68 * s], fill=coral, outline=ink, width=max(1, int(3 * s)))
        d.polygon(xy((24, 52), (64, 108), (104, 52)), fill=coral)
    elif kind == "sticker.spark":
        d.polygon(xy((64, 10), (74, 50), (114, 60), (74, 70), (64, 110), (54, 70), (14, 60), (54, 50)), fill=accent, outline=ink)
        d.ellipse([56 * s, 52 * s, 72 * s, 68 * s], fill=paper)
    elif kind == "sticker.chevron":
        d.polygon(xy((28, 24), (100, 64), (28, 104), (46, 64)), fill=ok, outline=ink)
    elif kind == "sticker.check":
        d.ellipse([18 * s, 18 * s, 110 * s, 110 * s], fill=ok, outline=ink, width=max(1, int(3 * s)))
        d.line(xy((42, 66), (56, 82), (86, 46)), fill=ink, width=max(2, int(8 * s)))
    elif kind == "sticker.film-frame":
        r((16, 28, 112, 100), radius=4 * s, fill=bay, outline=paper, width=max(1, int(3 * s)))
        rect((32, 40, 96, 88), fill=accent)
        for x in (20, 100):
            for y in (34, 48, 62, 76):
                rect((x, y, x + 8, y + 8), fill=secondary)
    else:
        raise ValueError(kind)
    return img


# --- Look three-view mannequin (original geometric figure, not a likeness) ---

def mannequin_svg(role: str) -> str:
    w, h = 256, 320
    # Shared colors
    skin = "#D8C4A8"
    ink = "#0B1220"
    shirt = "#8EC0FF"
    pants = "#2A3144"
    hair = "#3A2A22"
    shoe = "#1B1E28"

    def head(cx, cy, rx=28, ry=32):
        return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="{skin}" stroke="{ink}" stroke-width="3"/>'

    if role == "front":
        body = (
            f'<rect x="0" y="0" width="{w}" height="{h}" fill="#12141A"/>'
            f'<rect x="86" y="108" width="84" height="110" rx="16" fill="{shirt}" stroke="{ink}" stroke-width="3"/>'
            f'<rect x="90" y="210" width="32" height="70" rx="8" fill="{pants}" stroke="{ink}" stroke-width="3"/>'
            f'<rect x="134" y="210" width="32" height="70" rx="8" fill="{pants}" stroke="{ink}" stroke-width="3"/>'
            f'<rect x="58" y="120" width="28" height="86" rx="12" fill="{shirt}" stroke="{ink}" stroke-width="3"/>'
            f'<rect x="170" y="120" width="28" height="86" rx="12" fill="{shirt}" stroke="{ink}" stroke-width="3"/>'
            f'<rect x="88" y="276" width="36" height="16" rx="4" fill="{shoe}"/>'
            f'<rect x="132" y="276" width="36" height="16" rx="4" fill="{shoe}"/>'
            + head(128, 72)
            + f'<path d="M100 52c8-22 48-22 56 0 2 8-6 14-14 12-8 10-20 10-28 0-8 2-16-4-14-12z" fill="{hair}"/>'
            + '<circle cx="116" cy="74" r="4" fill="#0B1220"/>'
            + '<circle cx="140" cy="74" r="4" fill="#0B1220"/>'
            + '<path d="M118 92c8 8 16 8 24 0" stroke="#0B1220" stroke-width="3" stroke-linecap="round"/>'
        )
    elif role == "back":
        body = (
            f'<rect x="0" y="0" width="{w}" height="{h}" fill="#12141A"/>'
            f'<rect x="86" y="108" width="84" height="110" rx="16" fill="{shirt}" stroke="{ink}" stroke-width="3"/>'
            f'<rect x="90" y="210" width="32" height="70" rx="8" fill="{pants}" stroke="{ink}" stroke-width="3"/>'
            f'<rect x="134" y="210" width="32" height="70" rx="8" fill="{pants}" stroke="{ink}" stroke-width="3"/>'
            f'<rect x="58" y="120" width="28" height="86" rx="12" fill="{shirt}" stroke="{ink}" stroke-width="3"/>'
            f'<rect x="170" y="120" width="28" height="86" rx="12" fill="{shirt}" stroke="{ink}" stroke-width="3"/>'
            f'<rect x="88" y="276" width="36" height="16" rx="4" fill="{shoe}"/>'
            f'<rect x="132" y="276" width="36" height="16" rx="4" fill="{shoe}"/>'
            + head(128, 72)
            + f'<path d="M100 48c8-20 48-20 56 0 4 20-8 28-28 28s-32-8-28-28z" fill="{hair}"/>'
        )
    elif role == "left":
        # Facing viewer's left: profile
        body = (
            f'<rect x="0" y="0" width="{w}" height="{h}" fill="#12141A"/>'
            f'<rect x="108" y="108" width="50" height="110" rx="14" fill="{shirt}" stroke="{ink}" stroke-width="3"/>'
            f'<rect x="114" y="210" width="34" height="70" rx="8" fill="{pants}" stroke="{ink}" stroke-width="3"/>'
            f'<rect x="98" y="120" width="24" height="86" rx="12" fill="{shirt}" stroke="{ink}" stroke-width="3"/>'
            f'<rect x="112" y="276" width="38" height="16" rx="4" fill="{shoe}"/>'
            + head(128, 72, 26, 32)
            + f'<path d="M112 48c6-18 40-16 44 8 2 10-8 16-18 14-6 8-16 8-22 0-8 0-10-8-4-22z" fill="{hair}"/>'
            + '<ellipse cx="118" cy="76" rx="3" ry="4" fill="#0B1220"/>'
            + '<path d="M102 80c-8 2-10 8-6 12 6 4 14 2 16-2" fill="#D8C4A8" stroke="#0B1220" stroke-width="2"/>'
        )
    elif role == "right":
        body = (
            f'<rect x="0" y="0" width="{w}" height="{h}" fill="#12141A"/>'
            f'<rect x="98" y="108" width="50" height="110" rx="14" fill="{shirt}" stroke="{ink}" stroke-width="3"/>'
            f'<rect x="108" y="210" width="34" height="70" rx="8" fill="{pants}" stroke="{ink}" stroke-width="3"/>'
            f'<rect x="134" y="120" width="24" height="86" rx="12" fill="{shirt}" stroke="{ink}" stroke-width="3"/>'
            f'<rect x="106" y="276" width="38" height="16" rx="4" fill="{shoe}"/>'
            + head(128, 72, 26, 32)
            + f'<path d="M144 48c-6-18-40-16-44 8-2 10 8 16 18 14 6 8 16 8 22 0 8 0 10-8 4-22z" fill="{hair}"/>'
            + '<ellipse cx="138" cy="76" rx="3" ry="4" fill="#0B1220"/>'
            + '<path d="M154 80c8 2 10 8 6 12-6 4-14 2-16-2" fill="#D8C4A8" stroke="#0B1220" stroke-width="2"/>'
        )
    else:
        raise ValueError(role)
    # Corner ticks mark this as a starter placeholder, not a captured likeness.
    ticks = (
        '<path d="M12 28V12H28" stroke="#8EC0FF" stroke-width="3" fill="none"/>'
        '<path d="M244 28V12H228" stroke="#8EC0FF" stroke-width="3" fill="none"/>'
        '<path d="M12 292V308H28" stroke="#8EC0FF" stroke-width="3" fill="none"/>'
        '<path d="M244 292V308H228" stroke="#8EC0FF" stroke-width="3" fill="none"/>'
    )
    return svg_doc(body + ticks, w, h)


def mannequin_png(role: str) -> Image.Image:
    w, h = 256, 320
    img = Image.new("RGBA", (w, h), (18, 20, 26, 255))
    d = ImageDraw.Draw(img)
    ink = (11, 18, 32, 255)
    skin = (216, 196, 168, 255)
    shirt = (142, 192, 255, 255)
    pants = (42, 49, 68, 255)
    hair = (58, 42, 34, 255)
    shoe = (27, 30, 40, 255)
    tick = (142, 192, 255, 255)

    def rounded(box, r, fill, outline=ink, width=3):
        d.rounded_rectangle(box, radius=r, fill=fill, outline=outline, width=width)

    if role in ("front", "back"):
        rounded((86, 108, 170, 218), 16, shirt)
        rounded((90, 210, 122, 280), 8, pants)
        rounded((134, 210, 166, 280), 8, pants)
        rounded((58, 120, 86, 206), 12, shirt)
        rounded((170, 120, 198, 206), 12, shirt)
        d.rounded_rectangle((88, 276, 124, 292), radius=4, fill=shoe)
        d.rounded_rectangle((132, 276, 168, 292), radius=4, fill=shoe)
        d.ellipse((100, 40, 156, 104), fill=skin, outline=ink, width=3)
        if role == "front":
            d.ellipse((88, 36, 168, 78), fill=hair)
            d.ellipse((112, 70, 120, 78), fill=ink)
            d.ellipse((136, 70, 144, 78), fill=ink)
            d.arc((118, 84, 142, 104), 20, 160, fill=ink, width=3)
        else:
            d.ellipse((96, 32, 160, 86), fill=hair)
    elif role == "left":
        rounded((108, 108, 158, 218), 14, shirt)
        rounded((114, 210, 148, 280), 8, pants)
        rounded((98, 120, 122, 206), 12, shirt)
        d.rounded_rectangle((112, 276, 150, 292), radius=4, fill=shoe)
        d.ellipse((102, 40, 154, 104), fill=skin, outline=ink, width=3)
        d.ellipse((108, 34, 160, 74), fill=hair)
        d.ellipse((115, 72, 121, 80), fill=ink)
        d.polygon([(102, 80), (90, 86), (96, 96), (110, 88)], fill=skin, outline=ink)
    else:  # right
        rounded((98, 108, 148, 218), 14, shirt)
        rounded((108, 210, 142, 280), 8, pants)
        rounded((134, 120, 158, 206), 12, shirt)
        d.rounded_rectangle((106, 276, 144, 292), radius=4, fill=shoe)
        d.ellipse((102, 40, 154, 104), fill=skin, outline=ink, width=3)
        d.ellipse((96, 34, 148, 74), fill=hair)
        d.ellipse((135, 72, 141, 80), fill=ink)
        d.polygon([(154, 80), (166, 86), (160, 96), (146, 88)], fill=skin, outline=ink)

    d.line((12, 28, 12, 12, 28, 12), fill=tick, width=3)
    d.line((244, 28, 244, 12, 228, 12), fill=tick, width=3)
    d.line((12, 292, 12, 308, 28, 308), fill=tick, width=3)
    d.line((244, 292, 244, 308, 228, 308), fill=tick, width=3)
    return img


# --- Play covers and app visuals ---

def play_cover_svg(kind: str) -> str:
    w, h = 320, 200
    if kind == "crew":
        bars = "".join(
            f'<rect x="36" y="{56 + i * 22}" width="{180 - i * 24}" height="10" rx="2" fill="#C8CEDA"/>'
            for i in range(5)
        )
        body = (
            f'<rect width="{w}" height="{h}" fill="#12141A"/>'
            '<rect x="12" y="12" width="296" height="176" rx="10" fill="#1B1E28" stroke="#4A5163" stroke-width="2"/>'
            '<rect x="24" y="24" width="8" height="152" fill="#8EC0FF"/>'
            f"{bars}"
            '<circle cx="268" cy="56" r="22" fill="#8EC0FF"/>'
            '<rect x="256" y="92" width="24" height="56" rx="8" fill="#8EC0FF"/>'
        )
    elif kind == "mystery":
        body = (
            f'<rect width="{w}" height="{h}" fill="#12141A"/>'
            '<rect x="12" y="12" width="296" height="176" rx="10" fill="#1B1E28" stroke="#4A5163" stroke-width="2"/>'
            '<rect x="96" y="44" width="128" height="88" rx="6" fill="#242833" stroke="#E8C15A" stroke-width="3"/>'
            '<path d="M96 60h128" stroke="#E8C15A" stroke-width="3"/>'
            # Geometric question mark (no font)
            '<rect x="150" y="76" width="20" height="14" fill="#E8C15A"/>'
            '<rect x="162" y="90" width="16" height="18" fill="#E8C15A"/>'
            '<rect x="150" y="108" width="12" height="8" fill="#E8C15A"/>'
            '<rect x="150" y="122" width="12" height="8" fill="#E8C15A"/>'
        )
    elif kind == "story":
        # Three-act bars
        cols = (
            '<rect x="36" y="80" width="72" height="72" rx="6" fill="#8ED9A4"/>'
            '<rect x="124" y="56" width="72" height="96" rx="6" fill="#8EC0FF"/>'
            '<rect x="212" y="96" width="72" height="56" rx="6" fill="#E8C15A"/>'
        )
        body = (
            f'<rect width="{w}" height="{h}" fill="#12141A"/>'
            '<rect x="12" y="12" width="296" height="176" rx="10" fill="#1B1E28" stroke="#4A5163" stroke-width="2"/>'
            f"{cols}"
        )
    else:
        raise ValueError(kind)
    return svg_doc(body, w, h)


def play_cover_png(kind: str) -> Image.Image:
    w, h = 320, 200
    img = Image.new("RGBA", (w, h), (18, 20, 26, 255))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((12, 12, 308, 188), radius=10, fill=(27, 30, 40, 255), outline=(74, 81, 99, 255), width=2)
    if kind == "crew":
        d.rectangle((24, 24, 32, 176), fill=(142, 192, 255, 255))
        for i in range(5):
            d.rounded_rectangle((36, 56 + i * 22, 36 + 180 - i * 24, 66 + i * 22), radius=2, fill=(200, 206, 218, 255))
        d.ellipse((246, 34, 290, 78), fill=(142, 192, 255, 255))
        d.rounded_rectangle((256, 92, 280, 148), radius=8, fill=(142, 192, 255, 255))
    elif kind == "mystery":
        d.rounded_rectangle((96, 44, 224, 132), radius=6, fill=(36, 40, 51, 255), outline=(232, 193, 90, 255), width=3)
        d.line((96, 60, 224, 60), fill=(232, 193, 90, 255), width=3)
        gold = (232, 193, 90, 255)
        d.rectangle((150, 76, 170, 90), fill=gold)
        d.rectangle((162, 90, 178, 108), fill=gold)
        d.rectangle((150, 108, 162, 116), fill=gold)
        d.rectangle((150, 122, 162, 130), fill=gold)
    else:
        d.rounded_rectangle((36, 80, 108, 152), radius=6, fill=(142, 217, 164, 255))
        d.rounded_rectangle((124, 56, 196, 152), radius=6, fill=(142, 192, 255, 255))
        d.rounded_rectangle((212, 96, 284, 152), radius=6, fill=(232, 193, 90, 255))
    return img


def app_visual_svg(kind: str) -> str:
    if kind == "wordmark":
        # Geometric S-mark, no typeface.
        body = (
            '<rect width="256" height="96" fill="#12141A"/>'
            '<rect x="16" y="16" width="64" height="64" rx="12" fill="#8EC0FF"/>'
            '<path d="M36 36h24c8 0 8 10 0 10H44c-10 0-10 16 0 16h24" stroke="#0B1220" stroke-width="6" stroke-linecap="round" fill="none"/>'
            '<rect x="96" y="36" width="28" height="28" rx="4" fill="#F4F6FA"/>'
            '<rect x="132" y="36" width="28" height="28" rx="4" fill="#C8CEDA"/>'
            '<rect x="168" y="36" width="28" height="28" rx="4" fill="#8ED9A4"/>'
            '<rect x="204" y="36" width="28" height="28" rx="4" fill="#E8C15A"/>'
        )
        return svg_doc(body, 256, 96)
    if kind == "empty-state":
        body = (
            '<rect width="256" height="160" fill="#12141A"/>'
            '<rect x="24" y="32" width="208" height="96" rx="8" fill="#1B1E28" stroke="#4A5163" stroke-width="2"/>'
            '<rect x="36" y="48" width="184" height="10" fill="#242833"/>'
            '<rect x="36" y="68" width="120" height="10" fill="#242833"/>'
            '<rect x="36" y="88" width="160" height="10" fill="#242833"/>'
            '<circle cx="200" cy="92" r="10" fill="#4A5163"/>'
        )
        return svg_doc(body, 256, 160)
    if kind == "badge-original":
        body = (
            '<circle cx="48" cy="48" r="44" fill="#1B1E28" stroke="#8ED9A4" stroke-width="4"/>'
            '<rect x="30" y="30" width="36" height="36" rx="6" fill="#8ED9A4"/>'
        )
        return svg_doc(body, 96, 96)
    if kind == "badge-packable":
        body = (
            '<rect x="8" y="16" width="80" height="64" rx="8" fill="#1B1E28" stroke="#8EC0FF" stroke-width="4"/>'
            '<rect x="20" y="28" width="56" height="8" fill="#8EC0FF"/>'
            '<rect x="20" y="44" width="40" height="8" fill="#4A5163"/>'
            '<rect x="20" y="60" width="48" height="8" fill="#4A5163"/>'
        )
        return svg_doc(body, 96, 96)
    if kind == "badge-starter":
        body = (
            '<rect x="8" y="8" width="80" height="80" rx="16" fill="#242833" stroke="#E8C15A" stroke-width="4"/>'
            '<polygon points="48,24 60,48 48,72 36,48" fill="#E8C15A"/>'
        )
        return svg_doc(body, 96, 96)
    raise ValueError(kind)


def app_visual_png(kind: str) -> Image.Image:
    if kind == "wordmark":
        img = Image.new("RGBA", (256, 96), (18, 20, 26, 255))
        d = ImageDraw.Draw(img)
        d.rounded_rectangle((16, 16, 80, 80), radius=12, fill=(142, 192, 255, 255))
        d.arc((32, 28, 68, 52), 200, 20, fill=(11, 18, 32, 255), width=6)
        d.arc((32, 44, 68, 68), 20, 200, fill=(11, 18, 32, 255), width=6)
        for i, color in enumerate(((244, 246, 250), (200, 206, 218), (142, 217, 164), (232, 193, 90))):
            x = 96 + i * 36
            d.rounded_rectangle((x, 36, x + 28, 64), radius=4, fill=color)
        return img
    if kind == "empty-state":
        img = Image.new("RGBA", (256, 160), (18, 20, 26, 255))
        d = ImageDraw.Draw(img)
        d.rounded_rectangle((24, 32, 232, 128), radius=8, fill=(27, 30, 40, 255), outline=(74, 81, 99, 255), width=2)
        d.rectangle((36, 48, 220, 58), fill=(36, 40, 51, 255))
        d.rectangle((36, 68, 156, 78), fill=(36, 40, 51, 255))
        d.rectangle((36, 88, 196, 98), fill=(36, 40, 51, 255))
        d.ellipse((190, 82, 210, 102), fill=(74, 81, 99, 255))
        return img
    if kind == "badge-original":
        img = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.ellipse((4, 4, 92, 92), fill=(27, 30, 40, 255), outline=(142, 217, 164, 255), width=4)
        d.rounded_rectangle((30, 30, 66, 66), radius=6, fill=(142, 217, 164, 255))
        return img
    if kind == "badge-packable":
        img = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rounded_rectangle((8, 16, 88, 80), radius=8, fill=(27, 30, 40, 255), outline=(142, 192, 255, 255), width=4)
        d.rectangle((20, 28, 76, 36), fill=(142, 192, 255, 255))
        d.rectangle((20, 44, 60, 52), fill=(74, 81, 99, 255))
        d.rectangle((20, 60, 68, 68), fill=(74, 81, 99, 255))
        return img
    if kind == "badge-starter":
        img = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rounded_rectangle((8, 8, 88, 88), radius=16, fill=(36, 40, 51, 255), outline=(232, 193, 90, 255), width=4)
        d.polygon([(48, 24), (60, 48), (48, 72), (36, 48)], fill=(232, 193, 90, 255))
        return img
    raise ValueError(kind)


CAPTION_STYLES = [
    {
        "id": "caption.style.high-contrast-bottom",
        "styleName": "HighContrastBottom",
        "label": "High-contrast bottom",
        "requestedFontFamily": "sans-serif",
        "fontSize": 52,
        "primaryColour": "FFFFFF",
        "outlineColour": "000000",
        "backColour": "000000",
        "outline": 3,
        "shadow": 0,
        "alignment": 2,
        "marginL": 80,
        "marginR": 80,
        "marginV": 64,
        "playResX": 1920,
        "playResY": 1080,
        "safeAreaInsets": [0.075, 0.075, 0.075, 0.075],
        "layoutNormalized": [0.12, 0.82, 0.88, 0.925],
        "minContrast": 4.5,
        "largeText": True,
        "accessibilityPreset": True,
    },
    {
        "id": "caption.style.accessibility-large",
        "styleName": "AccessibilityLarge",
        "label": "Accessibility large",
        "requestedFontFamily": "sans-serif",
        "fontSize": 64,
        "primaryColour": "FFFFFF",
        "outlineColour": "000000",
        "backColour": "000000",
        "outline": 4,
        "shadow": 0,
        "alignment": 2,
        "marginL": 96,
        "marginR": 96,
        "marginV": 80,
        "playResX": 1920,
        "playResY": 1080,
        "safeAreaInsets": [0.08, 0.08, 0.08, 0.08],
        "layoutNormalized": [0.12, 0.78, 0.88, 0.915],
        "minContrast": 4.5,
        "largeText": True,
        "accessibilityPreset": True,
    },
    {
        "id": "caption.style.lower-third-documentary",
        "styleName": "LowerThirdDocumentary",
        "label": "Lower-third documentary",
        "requestedFontFamily": "sans-serif",
        "fontSize": 42,
        "primaryColour": "F4F6FA",
        "outlineColour": "0B1220",
        "backColour": "0B1220",
        "outline": 2,
        "shadow": 1,
        "alignment": 1,
        "marginL": 120,
        "marginR": 120,
        "marginV": 96,
        "playResX": 1920,
        "playResY": 1080,
        "safeAreaInsets": [0.08, 0.08, 0.08, 0.10],
        "layoutNormalized": [0.10, 0.80, 0.62, 0.90],
        "minContrast": 4.5,
        "largeText": True,
        "accessibilityPreset": False,
    },
    {
        "id": "caption.style.soft-shadow",
        "styleName": "SoftShadow",
        "label": "Soft shadow subtitle",
        "requestedFontFamily": "sans-serif",
        "fontSize": 48,
        "primaryColour": "F4F6FA",
        "outlineColour": "12141A",
        "backColour": "12141A",
        "outline": 1,
        "shadow": 3,
        "alignment": 2,
        "marginL": 80,
        "marginR": 80,
        "marginV": 72,
        "playResX": 1920,
        "playResY": 1080,
        "safeAreaInsets": [0.075, 0.075, 0.075, 0.08],
        "layoutNormalized": [0.14, 0.83, 0.86, 0.92],
        "minContrast": 4.5,
        "largeText": True,
        "accessibilityPreset": False,
    },
    {
        "id": "caption.style.title-card",
        "styleName": "TitleCard",
        "label": "Title card center",
        "requestedFontFamily": "sans-serif",
        "fontSize": 72,
        "primaryColour": "F4F6FA",
        "outlineColour": "0B1220",
        "backColour": "0B1220",
        "outline": 2,
        "shadow": 2,
        "alignment": 5,
        "marginL": 160,
        "marginR": 160,
        "marginV": 160,
        "playResX": 1920,
        "playResY": 1080,
        "safeAreaInsets": [0.10, 0.10, 0.10, 0.10],
        "layoutNormalized": [0.18, 0.40, 0.82, 0.60],
        "minContrast": 4.5,
        "largeText": True,
        "accessibilityPreset": False,
    },
    {
        "id": "caption.style.outline-poster",
        "styleName": "OutlinePoster",
        "label": "Outline poster lettering",
        "requestedFontFamily": "sans-serif",
        "fontSize": 68,
        "primaryColour": "F4F6FA",
        "outlineColour": "0B1220",
        "backColour": "0B1220",
        "outline": 5,
        "shadow": 0,
        "alignment": 5,
        "marginL": 140,
        "marginR": 140,
        "marginV": 140,
        "playResX": 1920,
        "playResY": 1080,
        "safeAreaInsets": [0.10, 0.10, 0.10, 0.10],
        "layoutNormalized": [0.16, 0.38, 0.84, 0.62],
        "minContrast": 4.5,
        "largeText": True,
        "accessibilityPreset": False,
        "lettering": True,
    },
    {
        "id": "caption.style.bar-readable",
        "styleName": "BarReadable",
        "label": "Readable lower bar",
        "requestedFontFamily": "sans-serif",
        "fontSize": 48,
        "primaryColour": "FFFFFF",
        "outlineColour": "000000",
        "backColour": "12141A",
        "outline": 2,
        "shadow": 0,
        "alignment": 2,
        "marginL": 96,
        "marginR": 96,
        "marginV": 72,
        "playResX": 1920,
        "playResY": 1080,
        "safeAreaInsets": [0.08, 0.08, 0.08, 0.08],
        "layoutNormalized": [0.12, 0.82, 0.88, 0.92],
        "minContrast": 4.5,
        "largeText": True,
        "accessibilityPreset": True,
        "lettering": True,
    },

]


TRANSITION_PRESETS = [
    {
        "id": "transition.dissolve.short",
        "kind": "dissolve",
        "label": "Dissolve short",
        "beforeSeconds": 0.2,
        "afterSeconds": 0.2,
    },
    {
        "id": "transition.dissolve.medium",
        "kind": "dissolve",
        "label": "Dissolve medium",
        "beforeSeconds": 0.4,
        "afterSeconds": 0.4,
    },
    {
        "id": "transition.dissolve.long",
        "kind": "dissolve",
        "label": "Dissolve long",
        "beforeSeconds": 0.8,
        "afterSeconds": 0.8,
    },
    {
        "id": "transition.luma-wipe.crisp",
        "kind": "incomingLuma",
        "label": "Luma wipe crisp",
        "effectType": "studio.fx/lumaWipe",
        "pluginVersion": "1.0.0",
        "maskMode": "incomingLuma",
        "softness": 0.02,
        "invert": False,
        "beforeSeconds": 0.4,
        "afterSeconds": 0.4,
    },
    {
        "id": "transition.luma-wipe.soft",
        "kind": "incomingLuma",
        "label": "Luma wipe soft",
        "effectType": "studio.fx/lumaWipe",
        "pluginVersion": "1.0.0",
        "maskMode": "incomingLuma",
        "softness": 0.2,
        "invert": False,
        "beforeSeconds": 0.5,
        "afterSeconds": 0.5,
    },
    {
        "id": "transition.luma-wipe.inverted",
        "kind": "incomingLuma",
        "label": "Luma wipe inverted",
        "effectType": "studio.fx/lumaWipe",
        "pluginVersion": "1.0.0",
        "maskMode": "incomingLuma",
        "softness": 0.12,
        "invert": True,
        "beforeSeconds": 0.5,
        "afterSeconds": 0.5,
    },
]


LICENSE_TEXT = """SPDX-License-Identifier: CC0-1.0

Studio starter prefab assets
Increment 4.92 — original procedural generation

Every file in this directory (and its subdirectories) was generated by
tools/prefab_assets/generate_prefab_assets.py for this repository. The
outputs are original vector paths, raster pixels, and numeric 3D LUT
tables. They are not photographs, scans, vendor LUTs, web-scraped art,
trademark logos, or redistributed fonts or audio.

License: CC0 1.0 Universal
Commercial use: permitted
Redistribution: permitted
Third-party capture: none

These look three-views are starter geometric placeholders. They are not
a captured likeness, not a CharacterPack, and not a claim that I-061 or
V-026=gltf-preview is complete. NeRF and 3DGS are not opened.
Caption style presets are layout contracts only; they do not embed a
font file and do not admit refused caption-style fields on the timeline.
Transition presets are limited to already-admitted dissolve and
incomingLuma (lumaWipe) parameters. maskWipe, assetLuma, and assetAlpha
are not included.
"""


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


def main() -> None:
    if OUT.exists():
        for child in OUT.rglob("*"):
            if child.is_file():
                child.unlink()
    OUT.mkdir(parents=True, exist_ok=True)

    assets: list[dict] = []
    goldens = {"size": LUT_SIZE, "luts": {}}

    # LUTs
    for spec in LUTS:
        path = OUT / spec["file"]
        data = write_cube(path, spec["title"], spec["fn"])
        samples = []
        for pt in SAMPLE_POINTS:
            out = trilinear(spec["fn"], *pt)
            samples.append({"in": list(pt), "out": [round(c, 10) for c in out]})
        goldens["luts"][spec["id"]] = {
            "title": spec["title"],
            "path": spec["file"],
            "samples": samples,
        }
        assets.append(
            asset_entry(
                id=spec["id"],
                type="lutCube",
                path=spec["file"],
                data=data,
                media_type="application/x-cube",
                label=spec["label"],
                meta={"title": spec["title"], "style": spec["style"], "size": LUT_SIZE},
            )
        )

    # Transitions pack (single JSON)
    transitions_doc = {
        "schema": "studio.prefab.transition-presets.v1",
        "admittedKinds": ["dissolve", "incomingLuma"],
        "refusedKinds": ["maskWipe", "assetLuma", "assetAlpha"],
        "presets": TRANSITION_PRESETS,
    }
    t_path = "transitions/presets.json"
    t_data = write_text(OUT / t_path, json.dumps(transitions_doc, indent=2) + "\n")
    assets.append(
        asset_entry(
            id="pack.transitions.admitted-v1",
            type="transitionPack",
            path=t_path,
            data=t_data,
            media_type="application/json",
            label="Admitted transition presets",
            meta={"presetCount": len(TRANSITION_PRESETS), "admittedKinds": ["dissolve", "incomingLuma"]},
        )
    )
    for preset in TRANSITION_PRESETS:
        assets.append(
            {
                "id": preset["id"],
                "type": "transitionPreset",
                "path": t_path,
                "mediaType": "application/json",
                "bytes": len(t_data),
                "sha256": sha256_hex(t_data),
                "license": LICENSE_ID,
                "rights": dict(RIGHTS),
                "label": preset["label"],
                "meta": preset,
            }
        )

    # Stickers
    sticker_catalog = {"schema": "studio.prefab.stickers.v1", "items": []}
    for sid, (svg, meta) in sticker_svgs().items():
        slug = sid.split(".", 1)[1]
        svg_rel = f"stickers/{slug}.svg"
        png_rel = f"stickers/{slug}.png"
        svg_data = write_text(OUT / svg_rel, svg)
        png_data = write_png(OUT / png_rel, raster_sticker(sid))
        assets.append(
            asset_entry(
                id=sid,
                type="sticker",
                path=svg_rel,
                data=svg_data,
                media_type="image/svg+xml",
                label=meta["label"],
                meta={**meta, "thumbnail": png_rel, "format": "svg"},
            )
        )
        assets.append(
            asset_entry(
                id=f"{sid}.thumb",
                type="stickerThumbnail",
                path=png_rel,
                data=png_data,
                media_type="image/png",
                label=f"{meta['label']} thumbnail",
                meta={"parent": sid, "width": 128, "height": 128},
            )
        )
        sticker_catalog["items"].append({"id": sid, "svg": svg_rel, "thumbnail": png_rel, **meta})
    c_path = "stickers/catalog.json"
    c_data = write_text(OUT / c_path, json.dumps(sticker_catalog, indent=2) + "\n")
    assets.append(
        asset_entry(
            id="pack.stickers.starter-v1",
            type="stickerPack",
            path=c_path,
            data=c_data,
            media_type="application/json",
            label="Starter sticker pack",
            meta={"stickerCount": len(sticker_svgs())},
        )
    )

    # Caption styles
    captions_doc = {
        "schema": "studio.prefab.caption-styles.v1",
        "fontFilesEmbedded": False,
        "admitsTimelineStyleFields": False,
        "styles": CAPTION_STYLES,
    }
    cap_path = "captions/styles.json"
    cap_data = write_text(OUT / cap_path, json.dumps(captions_doc, indent=2) + "\n")
    assets.append(
        asset_entry(
            id="pack.captions.starter-v1",
            type="captionStylePack",
            path=cap_path,
            data=cap_data,
            media_type="application/json",
            label="Starter caption style pack",
            meta={"styleCount": len(CAPTION_STYLES), "fontFilesEmbedded": False},
        )
    )
    for style in CAPTION_STYLES:
        assets.append(
            {
                "id": style["id"],
                "type": "captionStyle",
                "path": cap_path,
                "mediaType": "application/json",
                "bytes": len(cap_data),
                "sha256": sha256_hex(cap_data),
                "license": LICENSE_ID,
                "rights": dict(RIGHTS),
                "label": style["label"],
                "meta": style,
            }
        )

    # Look three-view example
    look_roles = {}
    for role in ("front", "left", "right", "back"):
        svg_rel = f"looks/example-traveler/{role}.svg"
        png_rel = f"looks/example-traveler/{role}.png"
        svg_data = write_text(OUT / svg_rel, mannequin_svg(role))
        png_data = write_png(OUT / png_rel, mannequin_png(role))
        look_roles[role] = {
            "svg": svg_rel,
            "png": png_rel,
            "blobHash": f"sha256:{sha256_hex(svg_data)}",
            "source": "originalProcedural",
        }
        assets.append(
            asset_entry(
                id=f"look.example-traveler.{role}",
                type="lookView",
                path=svg_rel,
                data=svg_data,
                media_type="image/svg+xml",
                label=f"Starter traveler {role} (placeholder)",
                meta={
                    "lookId": "look_example_traveler",
                    "role": role,
                    "placeholder": True,
                    "source": "originalProcedural",
                    "png": png_rel,
                    "i061Claimed": False,
                    "v026Claimed": False,
                    "exact3dReconstructionClaimed": False,
                    "nerfOr3dgsOpened": False,
                },
            )
        )
        assets.append(
            asset_entry(
                id=f"look.example-traveler.{role}.raster",
                type="lookViewRaster",
                path=png_rel,
                data=png_data,
                media_type="image/png",
                label=f"Starter traveler {role} raster",
                meta={"lookId": "look_example_traveler", "role": role, "width": 256, "height": 320},
            )
        )
    look_doc = {
        "schema": "studio.prefab.look-example.v1",
        "lookId": "look_example_traveler",
        "label": "Starter traveler (original placeholder)",
        "wardrobe": "Light shirt, dark trousers",
        "stateDescription": "Geometric mannequin used as a packable three-view starter. Not a captured likeness.",
        "placeholder": True,
        "i061Claimed": False,
        "v026Claimed": False,
        "exact3dReconstructionClaimed": False,
        "nerfOr3dgsOpened": False,
        "characterPackMutated": False,
        "roles": look_roles,
        "officialThreeViewRoles": ["front", "left", "right"],
        "alsoIncludes": ["back"],
    }
    look_path = "looks/example-traveler/look.json"
    look_data = write_text(OUT / look_path, json.dumps(look_doc, indent=2) + "\n")
    assets.append(
        asset_entry(
            id="look.example-traveler",
            type="lookExample",
            path=look_path,
            data=look_data,
            media_type="application/json",
            label="Starter traveler three-view example",
            meta={"placeholder": True, "i061Claimed": False, "v026Claimed": False},
        )
    )

    # Play covers
    covers = [
        ("play-cover.crew-call-sheet", "crew", "Crew call-sheet cover", "crewDirector"),
        ("play-cover.mystery-script", "mystery", "Mystery script cover", "mysteryGm"),
        ("play-cover.story-template", "story", "Story template cover", "crewDirector"),
    ]
    for cid, kind, label, audience in covers:
        svg_rel = f"play-covers/{kind}.svg"
        png_rel = f"play-covers/{kind}.png"
        svg_data = write_text(OUT / svg_rel, play_cover_svg(kind))
        png_data = write_png(OUT / png_rel, play_cover_png(kind))
        assets.append(
            asset_entry(
                id=cid,
                type="playCover",
                path=svg_rel,
                data=svg_data,
                media_type="image/svg+xml",
                label=label,
                meta={"vocabulary": kind, "audienceHint": audience, "png": png_rel, "playRecipeInvented": False},
            )
        )
        assets.append(
            asset_entry(
                id=f"{cid}.raster",
                type="playCoverRaster",
                path=png_rel,
                data=png_data,
                media_type="image/png",
                label=f"{label} raster",
                meta={"parent": cid, "width": 320, "height": 200},
            )
        )

    # App visuals
    app_kinds = [
        ("app.wordmark", "wordmark", "Workbench wordmark", "appWordmark"),
        ("app.empty-state", "empty-state", "Empty timeline illustration", "appEmptyState"),
        ("app.badge-original", "badge-original", "Original-asset badge", "appBadge"),
        ("app.badge-packable", "badge-packable", "Packable-asset badge", "appBadge"),
        ("app.badge-starter", "badge-starter", "Starter-pack badge", "appBadge"),
    ]
    for aid, kind, label, typ in app_kinds:
        svg_rel = f"app/{kind}.svg"
        png_rel = f"app/{kind}.png"
        svg_data = write_text(OUT / svg_rel, app_visual_svg(kind))
        png_data = write_png(OUT / png_rel, app_visual_png(kind))
        assets.append(
            asset_entry(
                id=aid,
                type=typ,
                path=svg_rel,
                data=svg_data,
                media_type="image/svg+xml",
                label=label,
                meta={"png": png_rel},
            )
        )
        assets.append(
            asset_entry(
                id=f"{aid}.raster",
                type=f"{typ}Raster",
                path=png_rel,
                data=png_data,
                media_type="image/png",
                label=f"{label} raster",
                meta={"parent": aid},
            )
        )

    license_data = write_text(OUT / "LICENSE", LICENSE_TEXT)
    assets.insert(
        0,
        asset_entry(
            id="prefab.license",
            type="licenseNotice",
            path="LICENSE",
            data=license_data,
            media_type="text/plain",
            label="Prefab pack license notice",
        ),
    )

    manifest = {
        "schema": "studio.prefab.registry.v1",
        "increment": "4.92",
        "adr": "0375",
        "package": "studio_prefab_assets",
        "assetRoot": "assets/prefab",
        "license": LICENSE_ID,
        "rights": dict(RIGHTS),
        "thirdPartyCapture": False,
        "i036CharacterPackMutated": False,
        "i061Claimed": False,
        "v026Claimed": False,
        "i055Claimed": False,
        "i026Claimed": False,
        "nerfOr3dgsOpened": False,
        "maskWipeOpened": False,
        "assetLumaOpened": False,
        "assetAlphaOpened": False,
        "fontFilesEmbedded": False,
        "assets": assets,
    }
    # Write manifest without its own hash first, then we don't include manifest in itself.
    m_bytes = (json.dumps(manifest, indent=2) + "\n").encode("utf-8")
    (OUT / "manifest.json").write_bytes(m_bytes)

    GOLDENS.parent.mkdir(parents=True, exist_ok=True)
    GOLDENS.write_text(json.dumps(goldens, indent=2) + "\n")

    # Summary
    total = sum(a["bytes"] for a in assets)
    by_type: dict[str, int] = {}
    for a in assets:
        by_type[a["type"]] = by_type.get(a["type"], 0) + 1
    print(f"Wrote {len(assets)} registry entries, {total} bytes")
    for k, v in sorted(by_type.items()):
        print(f"  {k}: {v}")
    print(f"Manifest sha256: {sha256_hex(m_bytes)}")
    print(f"Output: {OUT}")


if __name__ == "__main__":
    main()
