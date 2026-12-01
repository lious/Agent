"""32 original 256x256 stickers: layered SVG + matching PNG twins."""

from __future__ import annotations

import math

from PIL import Image, ImageDraw, ImageFilter

from common import (
    STICKER_SIZE,
    apply_shadow,
    linear_gradient,
    paste_masked,
    radial_gradient,
    svg_doc,
)

INK = "#0B1220"
PAPER = "#F4F6FA"
ACCENT = "#8EC0FF"
GOLD = "#E8C15A"
CORAL = "#FF9A94"
OK = "#8ED9A4"
BAY = "#1B1E28"
RAISED = "#242833"
HAIR = "#4A5163"
SECONDARY = "#C8CEDA"
MAGENTA = "#FF8AD4"
CYAN = "#7EF0FF"
PEACH = "#FFD3B0"
CREAM = "#F3E6C8"


def _meta(label, subcategory, tags, anchor=(0.5, 0.5), scale=1.0, safe=0.08):
    if isinstance(safe, (int, float)):
        safe = [safe, safe, safe, safe]
    return {
        "category": subcategory,
        "subcategory": subcategory,
        "label": label,
        "tags": tags,
        "anchor": list(anchor),
        "defaultScale": scale,
        "safeArea": list(safe),
    }


def _defs(sid: str, extras: str = "") -> str:
    gid = sid.replace(".", "-").replace("_", "-")
    return (
        f'<defs>'
        f'<linearGradient id="{gid}-g" x1="0" y1="0" x2="0" y2="1">'
        f'<stop offset="0%" stop-color="#FFFFFF" stop-opacity="0.38"/>'
        f'<stop offset="55%" stop-color="#FFFFFF" stop-opacity="0"/>'
        f'<stop offset="100%" stop-color="#0B1220" stop-opacity="0.22"/>'
        f'</linearGradient>'
        f'<radialGradient id="{gid}-h" cx="38%" cy="30%" r="55%">'
        f'<stop offset="0%" stop-color="#FFFFFF" stop-opacity="0.62"/>'
        f'<stop offset="70%" stop-color="#FFFFFF" stop-opacity="0"/>'
        f'</radialGradient>'
        f'<filter id="{gid}-s" x="-25%" y="-25%" width="150%" height="150%">'
        f'<feDropShadow dx="0" dy="6" stdDeviation="4.5" flood-color="#0B1220" flood-opacity="0.42"/>'
        f'</filter>'
        f'{extras}'
        f'</defs>'
    )


def _gid(sid: str) -> str:
    return sid.replace(".", "-").replace("_", "-")


def sticker_catalog() -> dict[str, tuple[str, dict]]:
    items: dict[str, tuple[str, dict]] = {}
    items.update(_production())
    items.update(_existing_accents())
    items.update(_vlog_mood())
    items.update(_arrows())
    items.update(_frames())
    items.update(_flares())
    items.update(_bubbles())
    items.update(_beats())
    assert len(items) == 32, len(items)
    return items


def sticker_svgs() -> dict[str, tuple[str, dict]]:
    return sticker_catalog()


# ---------- SVG builders ----------

def _production() -> dict:
    out = {}
    # clapboard
    sid = "sticker.clapboard"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<rect x="32" y="86" width="192" height="128" rx="10" fill="{BAY}" stroke="{PAPER}" stroke-width="6"/>'
        + f'<rect x="32" y="48" width="192" height="46" rx="8" fill="{RAISED}" stroke="{PAPER}" stroke-width="6"/>'
        + "".join(
            f'<path d="M{44 + i * 32} 48l24 46" stroke="{ACCENT}" stroke-width="12" stroke-linecap="butt"/>'
            for i in range(6)
        )
        + f'<rect x="56" y="112" width="88" height="16" rx="2" fill="{SECONDARY}"/>'
        + f'<rect x="56" y="140" width="140" height="12" rx="2" fill="{HAIR}"/>'
        + f'<rect x="56" y="164" width="108" height="12" rx="2" fill="{HAIR}"/>'
        + f'<rect x="32" y="48" width="192" height="166" rx="10" fill="url(#{g}-g)"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Clapboard", "productionSlate", ["slate", "crew", "production"], safe=0.1))

    sid = "sticker.film-frame"
    g = _gid(sid)
    sprockets = "".join(
        f'<rect x="{x}" y="{y}" width="16" height="16" rx="2" fill="{SECONDARY}"/>'
        for x in (28, 212)
        for y in (64, 92, 120, 148, 176)
    )
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<rect x="20" y="52" width="216" height="152" rx="10" fill="{BAY}" stroke="{PAPER}" stroke-width="6"/>'
        + f'<rect x="56" y="72" width="144" height="112" rx="4" fill="{ACCENT}"/>'
        + f'<rect x="56" y="72" width="144" height="112" rx="4" fill="url(#{g}-h)"/>'
        + sprockets
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Film frame", "productionSlate", ["film", "frame", "production"], safe=[0.08, 0.14, 0.08, 0.14]))

    sid = "sticker.camera-body"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<rect x="36" y="92" width="184" height="108" rx="18" fill="{BAY}" stroke="{PAPER}" stroke-width="6"/>'
        + f'<rect x="64" y="68" width="52" height="28" rx="6" fill="{RAISED}" stroke="{PAPER}" stroke-width="4"/>'
        + f'<circle cx="128" cy="146" r="44" fill="{HAIR}" stroke="{PAPER}" stroke-width="6"/>'
        + f'<circle cx="128" cy="146" r="26" fill="{ACCENT}"/>'
        + f'<circle cx="128" cy="146" r="10" fill="{BAY}"/>'
        + f'<circle cx="118" cy="134" r="8" fill="#FFFFFF" fill-opacity="0.45"/>'
        + f'<rect x="168" y="108" width="32" height="16" rx="4" fill="{GOLD}"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Camera body", "productionSlate", ["camera", "body", "production"]))

    sid = "sticker.timecode-plaque"
    g = _gid(sid)
    blocks = "".join(
        f'<rect x="{48 + i * 42}" y="108" width="34" height="44" rx="4" fill="{i % 2 and GOLD or ACCENT}"/>'
        for i in range(4)
    )
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<rect x="28" y="72" width="200" height="112" rx="14" fill="{BAY}" stroke="{PAPER}" stroke-width="6"/>'
        + f'<rect x="28" y="72" width="200" height="24" rx="14" fill="{RAISED}"/>'
        + blocks
        + f'<rect x="48" y="164" width="160" height="8" rx="2" fill="{HAIR}"/>'
        + f'<rect x="28" y="72" width="200" height="112" rx="14" fill="url(#{g}-g)"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Timecode plaque", "productionSlate", ["timecode", "plaque", "production"]))

    sid = "sticker.shot-marker"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<polygon points="128,28 228,228 28,228" fill="{GOLD}" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>'
        + f'<polygon points="128,28 228,228 28,228" fill="url(#{g}-g)"/>'
        + f'<rect x="116" y="108" width="24" height="70" rx="4" fill="{INK}"/>'
        + f'<rect x="116" y="188" width="24" height="18" rx="4" fill="{INK}"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Shot marker", "productionSlate", ["shot", "marker", "warning"], anchor=(0.5, 0.62)))
    return out


def _existing_accents() -> dict:
    out = {}
    sid = "sticker.star"
    g = _gid(sid)
    pts = []
    for i in range(5):
        a = math.radians(-90 + i * 72)
        b = math.radians(-90 + i * 72 + 36)
        pts.append((128 + 92 * math.cos(a), 128 + 92 * math.sin(a)))
        pts.append((128 + 40 * math.cos(b), 128 + 40 * math.sin(b)))
    star = " ".join(f"{x:.2f},{y:.2f}" for x, y in pts)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<polygon points="{star}" fill="{GOLD}" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>'
        + f'<polygon points="{star}" fill="url(#{g}-h)"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Star burst", "starburstFlare", ["star", "accent"], scale=0.9, safe=0.1))

    sid = "sticker.pin"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<path d="M128 28c-40 0-72 32-72 72 0 56 72 128 72 128s72-72 72-128c0-40-32-72-72-72z" fill="{CORAL}" stroke="{INK}" stroke-width="6"/>'
        + f'<circle cx="128" cy="96" r="28" fill="{PAPER}"/>'
        + f'<circle cx="118" cy="84" r="10" fill="#FFFFFF" fill-opacity="0.45"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Location pin", "arrowsCallout", ["pin", "location"], anchor=(0.5, 0.82), safe=[0.12, 0.08, 0.12, 0.04]))

    sid = "sticker.heart"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<path d="M128 216S40 156 40 100c0-32 24-56 56-56 20 0 32 12 32 12s12-12 32-12c32 0 56 24 56 56 0 56-88 116-88 116z" fill="{CORAL}" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>'
        + f'<path d="M128 216S40 156 40 100c0-32 24-56 56-56 20 0 32 12 32 12s12-12 32-12c32 0 56 24 56 56 0 56-88 116-88 116z" fill="url(#{g}-h)"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Heart", "vlogMood", ["heart", "mood"], anchor=(0.5, 0.55), scale=0.95, safe=[0.12, 0.1, 0.12, 0.08]))

    sid = "sticker.spark"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<path d="M128 16l22 86 86 22-86 22-22 86-22-86-86-22 86-22z" fill="{ACCENT}" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>'
        + f'<circle cx="128" cy="124" r="18" fill="{PAPER}"/>'
        + f'<circle cx="128" cy="124" r="18" fill="url(#{g}-h)"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Spark", "starburstFlare", ["spark", "accent"], anchor=(0.5, 0.47), scale=0.85, safe=0.1))

    sid = "sticker.chevron"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<path d="M48 44l160 84L48 212l40-84z" fill="{OK}" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>'
        + f'<path d="M48 44l160 84L48 212l40-84z" fill="url(#{g}-g)"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Chevron", "arrowsCallout", ["arrow", "chevron"], anchor=(0.55, 0.5), scale=0.9, safe=[0.12, 0.12, 0.1, 0.12]))

    sid = "sticker.check"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<circle cx="128" cy="128" r="92" fill="{OK}" stroke="{INK}" stroke-width="6"/>'
        + f'<circle cx="128" cy="128" r="92" fill="url(#{g}-h)"/>'
        + f'<path d="M80 132l28 32 68-76" fill="none" stroke="{INK}" stroke-width="16" stroke-linecap="round" stroke-linejoin="round"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Check badge", "arrowsCallout", ["check", "status"], scale=0.9, safe=0.1))
    return out


def _vlog_mood() -> dict:
    out = {}
    sid = "sticker.mood-good"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<circle cx="128" cy="128" r="92" fill="{GOLD}" stroke="{INK}" stroke-width="6"/>'
        + f'<circle cx="128" cy="128" r="92" fill="url(#{g}-h)"/>'
        + f'<circle cx="100" cy="112" r="10" fill="{INK}"/>'
        + f'<circle cx="156" cy="112" r="10" fill="{INK}"/>'
        + f'<path d="M92 148c16 28 56 28 72 0" fill="none" stroke="{INK}" stroke-width="10" stroke-linecap="round"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Good mood badge", "vlogMood", ["mood", "vlog", "smile"]))

    sid = "sticker.mood-wow"
    g = _gid(sid)
    rays = "".join(
        f'<path d="M128 128 L{128+110*math.cos(math.radians(a)):.1f} {128+110*math.sin(math.radians(a)):.1f}" '
        f'stroke="{GOLD}" stroke-width="10" stroke-linecap="round"/>'
        for a in range(0, 360, 30)
    )
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">{rays}'
        + f'<circle cx="128" cy="128" r="54" fill="{CORAL}" stroke="{INK}" stroke-width="6"/>'
        + f'<circle cx="128" cy="128" r="54" fill="url(#{g}-h)"/>'
        + f'<circle cx="128" cy="128" r="18" fill="{PAPER}"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Wow burst badge", "vlogMood", ["mood", "wow", "burst"], scale=0.92))

    sid = "sticker.tag-today"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<path d="M40 72h132l44 56-44 56H40z" fill="{ACCENT}" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>'
        + f'<path d="M40 72h132l44 56-44 56H40z" fill="url(#{g}-g)"/>'
        + f'<circle cx="72" cy="128" r="12" fill="{BAY}"/>'
        + f'<rect x="96" y="108" width="56" height="12" rx="3" fill="{BAY}"/>'
        + f'<rect x="96" y="132" width="40" height="12" rx="3" fill="{HAIR}"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Today tag", "vlogMood", ["tag", "today", "vlog"], anchor=(0.45, 0.5)))
    return out


def _arrows() -> dict:
    out = {}
    sid = "sticker.arrow-up"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<path d="M128 32l76 92H168v100H88V124H52z" fill="{ACCENT}" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>'
        + f'<path d="M128 32l76 92H168v100H88V124H52z" fill="url(#{g}-g)"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Arrow up", "arrowsCallout", ["arrow", "up"], anchor=(0.5, 0.45)))

    sid = "sticker.arrow-bend"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<path d="M56 196c0-80 40-120 120-120h20" fill="none" stroke="{OK}" stroke-width="28" stroke-linecap="round"/>'
        + f'<path d="M56 196c0-80 40-120 120-120h20" fill="none" stroke="{INK}" stroke-width="8" stroke-linecap="round" opacity="0.0"/>'
        + f'<path d="M176 48l48 28-48 28z" fill="{OK}" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Bent arrow", "arrowsCallout", ["arrow", "bend"]))

    sid = "sticker.callout-dot"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<circle cx="128" cy="128" r="84" fill="{PAPER}" stroke="{INK}" stroke-width="8"/>'
        + f'<circle cx="128" cy="128" r="58" fill="{GOLD}"/>'
        + f'<circle cx="128" cy="128" r="58" fill="url(#{g}-h)"/>'
        + f'<rect x="116" y="96" width="24" height="44" rx="4" fill="{INK}"/>'
        + f'<rect x="116" y="150" width="24" height="16" rx="4" fill="{INK}"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Callout dot", "arrowsCallout", ["callout", "emphasis"]))

    sid = "sticker.highlight-bracket"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<path d="M72 48h-28v160h28" fill="none" stroke="{CYAN}" stroke-width="16" stroke-linecap="round" stroke-linejoin="round"/>'
        + f'<path d="M184 48h28v160h-28" fill="none" stroke="{CYAN}" stroke-width="16" stroke-linecap="round" stroke-linejoin="round"/>'
        + f'<rect x="92" y="96" width="72" height="64" rx="8" fill="{ACCENT}" fill-opacity="0.35"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Highlight bracket", "arrowsCallout", ["bracket", "highlight"]))
    return out


def _frames() -> dict:
    out = {}
    sid = "sticker.viewfinder"
    g = _gid(sid)
    corners = (
        '<path d="M48 96V56h40" fill="none" stroke="#F4F6FA" stroke-width="10" stroke-linecap="round"/>'
        '<path d="M208 96V56h-40" fill="none" stroke="#F4F6FA" stroke-width="10" stroke-linecap="round"/>'
        '<path d="M48 160v40h40" fill="none" stroke="#F4F6FA" stroke-width="10" stroke-linecap="round"/>'
        '<path d="M208 160v40h-40" fill="none" stroke="#F4F6FA" stroke-width="10" stroke-linecap="round"/>'
    )
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<rect x="40" y="48" width="176" height="160" rx="8" fill="{BAY}" stroke="{ACCENT}" stroke-width="4"/>'
        + corners
        + f'<circle cx="128" cy="128" r="22" fill="none" stroke="{GOLD}" stroke-width="4"/>'
        + f'<path d="M128 72v20M128 164v20M72 128h20M164 128h20" stroke="{GOLD}" stroke-width="4" stroke-linecap="round"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Viewfinder", "frameViewfinder", ["viewfinder", "frame"], safe=[0.1, 0.14, 0.1, 0.14]))

    sid = "sticker.frame-rounded"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<rect x="36" y="48" width="184" height="160" rx="28" fill="none" stroke="{PAPER}" stroke-width="14"/>'
        + f'<rect x="36" y="48" width="184" height="160" rx="28" fill="none" stroke="{ACCENT}" stroke-width="4"/>'
        + f'<rect x="60" y="72" width="136" height="112" rx="16" fill="{RAISED}"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Rounded frame", "frameViewfinder", ["frame", "rounded"], safe=[0.1, 0.14, 0.1, 0.14]))

    sid = "sticker.corner-marks"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)" stroke="{GOLD}" stroke-width="10" stroke-linecap="round" fill="none">'
        + '<path d="M56 100V56h44"/>'
        + '<path d="M200 100V56h-44"/>'
        + '<path d="M56 156v44h44"/>'
        + '<path d="M200 156v44h-44"/>'
        + "</g>"
        + f'<rect x="88" y="96" width="80" height="64" fill="{ACCENT}" fill-opacity="0.18"/>'
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Corner marks", "frameViewfinder", ["corners", "marks", "frame"]))

    sid = "sticker.frame-polar"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<rect x="40" y="36" width="176" height="184" rx="8" fill="{PAPER}" stroke="{INK}" stroke-width="6"/>'
        + f'<rect x="56" y="52" width="144" height="120" rx="4" fill="{BAY}"/>'
        + f'<rect x="56" y="52" width="144" height="120" rx="4" fill="url(#{g}-h)"/>'
        + f'<rect x="72" y="188" width="112" height="14" rx="3" fill="{HAIR}"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Polar frame", "frameViewfinder", ["frame", "polaroid-like"], safe=[0.1, 0.08, 0.1, 0.08], scale=0.95))
    return out


def _flares() -> dict:
    out = {}
    sid = "sticker.flare-orb"
    g = _gid(sid)
    body = (
        _defs(sid, extras=(
            f'<radialGradient id="{g}-orb" cx="40%" cy="35%" r="65%">'
            f'<stop offset="0%" stop-color="#FFFFFF"/>'
            f'<stop offset="45%" stop-color="{CYAN}"/>'
            f'<stop offset="100%" stop-color="#1B4E8A" stop-opacity="0.2"/>'
            f'</radialGradient>'
        ))
        + f'<g filter="url(#{g}-s)">'
        + f'<circle cx="128" cy="128" r="90" fill="url(#{g}-orb)"/>'
        + f'<circle cx="128" cy="128" r="90" stroke="{PAPER}" stroke-width="4" fill="none"/>'
        + f'<circle cx="104" cy="100" r="22" fill="#FFFFFF" fill-opacity="0.55"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Flare orb", "starburstFlare", ["flare", "orb", "light"], scale=0.9))

    sid = "sticker.sparkle-cluster"
    g = _gid(sid)

    def spark(cx, cy, s, fill):
        return (
            f'<path d="M{cx} {cy-s}l{s*0.22} {s*0.62} {s*0.62} {s*0.22} {-s*0.62} {s*0.22} {-s*0.22} {s*0.62} '
            f'{-s*0.22} {-s*0.62} {-s*0.62} {-s*0.22} {s*0.62} {-s*0.22}z" fill="{fill}" stroke="{INK}" stroke-width="3"/>'
        )

    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + spark(128, 116, 70, GOLD)
        + spark(188, 168, 36, ACCENT)
        + spark(76, 172, 28, PAPER)
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Sparkle cluster", "starburstFlare", ["sparkle", "cluster"], scale=0.92))

    sid = "sticker.ray-burst"
    g = _gid(sid)
    rays = "".join(
        f'<path d="M128 128 L{128+100*math.cos(math.radians(a)):.1f} {128+100*math.sin(math.radians(a)):.1f} '
        f'{128+70*math.cos(math.radians(a+12)):.1f} {128+70*math.sin(math.radians(a+12)):.1f}z" fill="{GOLD}"/>'
        for a in range(0, 360, 24)
    )
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">{rays}'
        + f'<circle cx="128" cy="128" r="36" fill="{PAPER}" stroke="{INK}" stroke-width="5"/>'
        + f'<circle cx="128" cy="128" r="36" fill="url(#{g}-h)"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Ray burst", "starburstFlare", ["rays", "burst"], scale=0.9))
    return out


def _bubbles() -> dict:
    out = {}
    sid = "sticker.speech-bubble"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<rect x="36" y="40" width="184" height="132" rx="24" fill="{PAPER}" stroke="{INK}" stroke-width="6"/>'
        + f'<path d="M80 170l-8 46 52-46z" fill="{PAPER}" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>'
        + f'<rect x="64" y="76" width="128" height="14" rx="4" fill="{HAIR}"/>'
        + f'<rect x="64" y="104" width="96" height="14" rx="4" fill="{SECONDARY}"/>'
        + f'<rect x="36" y="40" width="184" height="132" rx="24" fill="url(#{g}-g)"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Speech bubble", "bubbleTape", ["speech", "bubble"], anchor=(0.45, 0.42), safe=[0.1, 0.1, 0.1, 0.08]))

    sid = "sticker.thought-bubble"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<ellipse cx="128" cy="108" rx="92" ry="70" fill="{PAPER}" stroke="{INK}" stroke-width="6"/>'
        + f'<circle cx="84" cy="188" r="16" fill="{PAPER}" stroke="{INK}" stroke-width="5"/>'
        + f'<circle cx="60" cy="216" r="9" fill="{PAPER}" stroke="{INK}" stroke-width="4"/>'
        + f'<ellipse cx="128" cy="108" rx="92" ry="70" fill="url(#{g}-h)"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Thought bubble", "bubbleTape", ["thought", "bubble"], anchor=(0.5, 0.4)))

    sid = "sticker.washi-strip"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)" transform="rotate(-12 128 128)">'
        + f'<path d="M24 108h208l-10 40H34z" fill="{PEACH}" stroke="{INK}" stroke-width="4"/>'
        + f'<path d="M36 116h184" stroke="{CORAL}" stroke-width="4" stroke-dasharray="10 8"/>'
        + f'<path d="M36 140h184" stroke="{CORAL}" stroke-width="4" stroke-dasharray="10 8"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Washi strip", "bubbleTape", ["washi", "tape", "journal"], scale=1.0, safe=0.12))

    sid = "sticker.washi-tab"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<path d="M88 36h80v160l-40-22-40 22z" fill="{CREAM}" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>'
        + f'<path d="M88 36h80v160l-40-22-40 22z" fill="url(#{g}-g)"/>'
        + f'<rect x="104" y="60" width="48" height="10" rx="2" fill="{CORAL}"/>'
        + f'<rect x="104" y="82" width="36" height="10" rx="2" fill="{HAIR}"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Washi tab", "bubbleTape", ["washi", "tab", "bookmark"], anchor=(0.5, 0.4)))
    return out


def _beats() -> dict:
    out = {}
    sid = "sticker.waveform"
    g = _gid(sid)
    bars = ""
    heights = [28, 52, 80, 118, 86, 140, 96, 64, 120, 72, 48, 88, 36]
    for i, h in enumerate(heights):
        x = 36 + i * 16
        bars += f'<rect x="{x}" y="{128-h/2}" width="10" height="{h}" rx="3" fill="{ACCENT}"/>'
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<rect x="20" y="52" width="216" height="152" rx="20" fill="{BAY}" stroke="{PAPER}" stroke-width="6"/>'
        + bars
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Waveform", "beatWave", ["waveform", "audio", "beat"]))

    sid = "sticker.beat-bars"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<rect x="52" y="120" width="36" height="88" rx="8" fill="{OK}"/>'
        + f'<rect x="110" y="64" width="36" height="144" rx="8" fill="{ACCENT}"/>'
        + f'<rect x="168" y="96" width="36" height="112" rx="8" fill="{GOLD}"/>'
        + f'<rect x="52" y="120" width="152" height="88" fill="url(#{g}-g)"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Beat bars", "beatWave", ["bars", "beat", "audio"], anchor=(0.5, 0.6)))

    sid = "sticker.pulse-ring"
    g = _gid(sid)
    body = (
        _defs(sid)
        + f'<g filter="url(#{g}-s)">'
        + f'<circle cx="128" cy="128" r="92" fill="none" stroke="{ACCENT}" stroke-width="8" opacity="0.4"/>'
        + f'<circle cx="128" cy="128" r="68" fill="none" stroke="{CYAN}" stroke-width="10"/>'
        + f'<circle cx="128" cy="128" r="28" fill="{PAPER}" stroke="{INK}" stroke-width="5"/>'
        + f'<path d="M88 128h18l10-24 14 48 12-28 8 4h18" fill="none" stroke="{INK}" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>'
        + "</g>"
    )
    out[sid] = (svg_doc(body, 256, 256), _meta("Pulse ring", "beatWave", ["pulse", "ring", "audio"], scale=0.92))
    return out


# ---------- Raster twins ----------

def _rgba(hex_color: str, a: int = 255) -> tuple[int, int, int, int]:
    h = hex_color.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def raster_sticker(kind: str, size: int = STICKER_SIZE) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    # Paint in 256 space then scale if needed.
    base = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(base)
    ink, paper, accent = _rgba(INK), _rgba(PAPER), _rgba(ACCENT)
    gold, coral, ok = _rgba(GOLD), _rgba(CORAL), _rgba(OK)
    bay, raised, hair, secondary = _rgba(BAY), _rgba(RAISED), _rgba(HAIR), _rgba(SECONDARY)
    cyan, peach, cream = _rgba(CYAN), _rgba(PEACH), _rgba(CREAM)

    def shadow_poly(pts, fill, outline=ink, width=5):
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.polygon(pts, fill=fill, outline=outline)
        return apply_shadow(layer)

    if kind == "sticker.clapboard":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.rounded_rectangle((32, 86, 224, 214), 10, fill=bay, outline=paper, width=6)
        ld.rounded_rectangle((32, 48, 224, 94), 8, fill=raised, outline=paper, width=6)
        for i in range(6):
            x = 44 + i * 32
            ld.line([(x, 48), (x + 24, 94)], fill=accent, width=12)
        ld.rectangle((56, 112, 144, 128), fill=secondary)
        ld.rectangle((56, 140, 196, 152), fill=hair)
        ld.rectangle((56, 164, 164, 176), fill=hair)
        base = apply_shadow(layer)
    elif kind == "sticker.film-frame":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.rounded_rectangle((20, 52, 236, 204), 10, fill=bay, outline=paper, width=6)
        ld.rectangle((56, 72, 200, 184), fill=accent)
        for x in (28, 212):
            for y in (64, 92, 120, 148, 176):
                ld.rounded_rectangle((x, y, x + 16, y + 16), 2, fill=secondary)
        base = apply_shadow(layer)
    elif kind == "sticker.camera-body":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.rounded_rectangle((36, 92, 220, 200), 18, fill=bay, outline=paper, width=6)
        ld.rounded_rectangle((64, 68, 116, 96), 6, fill=raised, outline=paper, width=4)
        ld.ellipse((84, 102, 172, 190), fill=hair, outline=paper, width=6)
        ld.ellipse((102, 120, 154, 172), fill=accent)
        ld.ellipse((118, 136, 138, 156), fill=bay)
        ld.ellipse((108, 124, 126, 142), fill=(255, 255, 255, 110))
        ld.rounded_rectangle((168, 108, 200, 124), 4, fill=gold)
        base = apply_shadow(layer)
    elif kind == "sticker.timecode-plaque":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.rounded_rectangle((28, 72, 228, 184), 14, fill=bay, outline=paper, width=6)
        ld.rectangle((28, 72, 228, 96), fill=raised)
        for i in range(4):
            x = 48 + i * 42
            ld.rounded_rectangle((x, 108, x + 34, 152), 4, fill=gold if i % 2 else accent)
        ld.rounded_rectangle((48, 164, 208, 172), 2, fill=hair)
        base = apply_shadow(layer)
    elif kind == "sticker.shot-marker":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.polygon([(128, 28), (228, 228), (28, 228)], fill=gold, outline=ink)
        ld.rounded_rectangle((116, 108, 140, 178), 4, fill=ink)
        ld.rounded_rectangle((116, 188, 140, 206), 4, fill=ink)
        base = apply_shadow(layer)
    elif kind == "sticker.star":
        pts = []
        for i in range(5):
            a = math.radians(-90 + i * 72)
            b = math.radians(-90 + i * 72 + 36)
            pts.append((128 + 92 * math.cos(a), 128 + 92 * math.sin(a)))
            pts.append((128 + 40 * math.cos(b), 128 + 40 * math.sin(b)))
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ImageDraw.Draw(layer).polygon(pts, fill=gold, outline=ink)
        base = apply_shadow(layer)
    elif kind == "sticker.pin":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.ellipse((56, 28, 200, 176), fill=coral, outline=ink, width=5)
        ld.polygon([(76, 130), (128, 228), (180, 130)], fill=coral)
        ld.line([(76, 130), (128, 228), (180, 130)], fill=ink, width=5)
        ld.ellipse((100, 68, 156, 124), fill=paper)
        base = apply_shadow(layer)
    elif kind == "sticker.heart":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.ellipse((40, 52, 140, 152), fill=coral, outline=ink, width=5)
        ld.ellipse((116, 52, 216, 152), fill=coral, outline=ink, width=5)
        ld.polygon([(48, 112), (128, 220), (208, 112)], fill=coral)
        base = apply_shadow(layer)
    elif kind == "sticker.spark":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.polygon([(128, 16), (150, 102), (236, 124), (150, 146), (128, 232), (106, 146), (20, 124), (106, 102)], fill=accent, outline=ink)
        ld.ellipse((110, 106, 146, 142), fill=paper)
        base = apply_shadow(layer)
    elif kind == "sticker.chevron":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ImageDraw.Draw(layer).polygon([(48, 44), (208, 128), (48, 212), (88, 128)], fill=ok, outline=ink)
        base = apply_shadow(layer)
    elif kind == "sticker.check":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.ellipse((36, 36, 220, 220), fill=ok, outline=ink, width=6)
        ld.line([(80, 132), (108, 164), (176, 88)], fill=ink, width=16)
        base = apply_shadow(layer)
    elif kind == "sticker.mood-good":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.ellipse((36, 36, 220, 220), fill=gold, outline=ink, width=6)
        ld.ellipse((90, 102, 110, 122), fill=ink)
        ld.ellipse((146, 102, 166, 122), fill=ink)
        ld.arc((88, 128, 168, 188), 20, 160, fill=ink, width=10)
        base = apply_shadow(layer)
    elif kind == "sticker.mood-wow":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        for a in range(0, 360, 30):
            rad = math.radians(a)
            ld.line([(128, 128), (128 + 110 * math.cos(rad), 128 + 110 * math.sin(rad))], fill=gold, width=10)
        ld.ellipse((74, 74, 182, 182), fill=coral, outline=ink, width=6)
        ld.ellipse((110, 110, 146, 146), fill=paper)
        base = apply_shadow(layer)
    elif kind == "sticker.tag-today":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.polygon([(40, 72), (172, 72), (216, 128), (172, 184), (40, 184)], fill=accent, outline=ink)
        ld.ellipse((60, 116, 84, 140), fill=bay)
        ld.rounded_rectangle((96, 108, 152, 120), 3, fill=bay)
        ld.rounded_rectangle((96, 132, 136, 144), 3, fill=hair)
        base = apply_shadow(layer)
    elif kind == "sticker.arrow-up":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ImageDraw.Draw(layer).polygon([(128, 32), (204, 124), (168, 124), (168, 224), (88, 224), (88, 124), (52, 124)], fill=accent, outline=ink)
        base = apply_shadow(layer)
    elif kind == "sticker.arrow-bend":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.arc((56, 76, 196, 216), 180, 0, fill=ok, width=28)
        ld.polygon([(176, 48), (224, 76), (176, 104)], fill=ok, outline=ink)
        base = apply_shadow(layer)
    elif kind == "sticker.callout-dot":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.ellipse((44, 44, 212, 212), fill=paper, outline=ink, width=8)
        ld.ellipse((70, 70, 186, 186), fill=gold)
        ld.rounded_rectangle((116, 96, 140, 140), 4, fill=ink)
        ld.rounded_rectangle((116, 150, 140, 166), 4, fill=ink)
        base = apply_shadow(layer)
    elif kind == "sticker.highlight-bracket":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.arc((36, 48, 100, 208), 90, 270, fill=cyan, width=16)
        ld.arc((156, 48, 220, 208), 270, 90, fill=cyan, width=16)
        ld.rounded_rectangle((92, 96, 164, 160), 8, fill=(142, 192, 255, 80))
        base = apply_shadow(layer)
    elif kind == "sticker.viewfinder":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.rounded_rectangle((40, 48, 216, 208), 8, fill=bay, outline=accent, width=4)
        for box in [((48, 56), (48, 96), (88, 56)), ((208, 56), (208, 96), (168, 56)),
                    ((48, 200), (48, 160), (88, 200)), ((208, 200), (208, 160), (168, 200))]:
            ld.line(list(box), fill=paper, width=10)
        ld.ellipse((106, 106, 150, 150), outline=gold, width=4)
        ld.line([(128, 72), (128, 92)], fill=gold, width=4)
        ld.line([(128, 164), (128, 184)], fill=gold, width=4)
        ld.line([(72, 128), (92, 128)], fill=gold, width=4)
        ld.line([(164, 128), (184, 128)], fill=gold, width=4)
        base = apply_shadow(layer)
    elif kind == "sticker.frame-rounded":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.rounded_rectangle((36, 48, 220, 208), 28, outline=paper, width=14)
        ld.rounded_rectangle((36, 48, 220, 208), 28, outline=accent, width=4)
        ld.rounded_rectangle((60, 72, 196, 184), 16, fill=raised)
        base = apply_shadow(layer)
    elif kind == "sticker.corner-marks":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.line([(56, 100), (56, 56), (100, 56)], fill=gold, width=10)
        ld.line([(200, 100), (200, 56), (156, 56)], fill=gold, width=10)
        ld.line([(56, 156), (56, 200), (100, 200)], fill=gold, width=10)
        ld.line([(200, 156), (200, 200), (156, 200)], fill=gold, width=10)
        ld.rectangle((88, 96, 168, 160), fill=(142, 192, 255, 46))
        base = apply_shadow(layer)
    elif kind == "sticker.frame-polar":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.rounded_rectangle((40, 36, 216, 220), 8, fill=paper, outline=ink, width=6)
        ld.rounded_rectangle((56, 52, 200, 172), 4, fill=bay)
        ld.rounded_rectangle((72, 188, 184, 202), 3, fill=hair)
        base = apply_shadow(layer)
    elif kind == "sticker.flare-orb":
        grad = radial_gradient((256, 256), 110, 100, 120, (255, 255, 255, 255), (27, 78, 138, 40))
        mask = Image.new("L", (256, 256), 0)
        ImageDraw.Draw(mask).ellipse((38, 38, 218, 218), fill=255)
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        layer = paste_masked(layer, grad, mask)
        ld = ImageDraw.Draw(layer)
        ld.ellipse((38, 38, 218, 218), outline=paper, width=4)
        ld.ellipse((82, 78, 126, 122), fill=(255, 255, 255, 140))
        base = apply_shadow(layer)
    elif kind == "sticker.sparkle-cluster":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)

        def star_at(cx, cy, s, fill):
            pts = [(cx, cy - s), (cx + 0.22 * s, cy - 0.38 * s), (cx + s, cy), (cx + 0.22 * s, cy + 0.38 * s),
                   (cx, cy + s), (cx - 0.22 * s, cy + 0.38 * s), (cx - s, cy), (cx - 0.22 * s, cy - 0.38 * s)]
            # 4-point spark
            pts = [(cx, cy - s), (cx + 0.22 * s, cy - 0.22 * s), (cx + s, cy), (cx + 0.22 * s, cy + 0.22 * s),
                   (cx, cy + s), (cx - 0.22 * s, cy + 0.22 * s), (cx - s, cy), (cx - 0.22 * s, cy - 0.22 * s)]
            ld.polygon(pts, fill=fill, outline=ink)

        star_at(128, 116, 70, gold)
        star_at(188, 168, 36, accent)
        star_at(76, 172, 28, paper)
        base = apply_shadow(layer)
    elif kind == "sticker.ray-burst":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        for a in range(0, 360, 24):
            p1 = (128 + 100 * math.cos(math.radians(a)), 128 + 100 * math.sin(math.radians(a)))
            p2 = (128 + 70 * math.cos(math.radians(a + 12)), 128 + 70 * math.sin(math.radians(a + 12)))
            ld.polygon([(128, 128), p1, p2], fill=gold)
        ld.ellipse((92, 92, 164, 164), fill=paper, outline=ink, width=5)
        base = apply_shadow(layer)
    elif kind == "sticker.speech-bubble":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.rounded_rectangle((36, 40, 220, 172), 24, fill=paper, outline=ink, width=6)
        ld.polygon([(80, 170), (72, 216), (124, 170)], fill=paper, outline=ink)
        ld.rounded_rectangle((64, 76, 192, 90), 4, fill=hair)
        ld.rounded_rectangle((64, 104, 160, 118), 4, fill=secondary)
        base = apply_shadow(layer)
    elif kind == "sticker.thought-bubble":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.ellipse((36, 38, 220, 178), fill=paper, outline=ink, width=6)
        ld.ellipse((68, 172, 100, 204), fill=paper, outline=ink, width=5)
        ld.ellipse((51, 207, 69, 225), fill=paper, outline=ink, width=4)
        base = apply_shadow(layer)
    elif kind == "sticker.washi-strip":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        tape = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        td = ImageDraw.Draw(tape)
        td.polygon([(24, 108), (232, 108), (222, 148), (34, 148)], fill=peach, outline=ink)
        td.line([(36, 116), (220, 116)], fill=coral, width=4)
        td.line([(36, 140), (220, 140)], fill=coral, width=4)
        tape = tape.rotate(-12, resample=Image.Resampling.BICUBIC, expand=False)
        layer = Image.alpha_composite(layer, tape)
        base = apply_shadow(layer)
    elif kind == "sticker.washi-tab":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.polygon([(88, 36), (168, 36), (168, 196), (128, 174), (88, 196)], fill=cream, outline=ink)
        ld.rounded_rectangle((104, 60, 152, 70), 2, fill=coral)
        ld.rounded_rectangle((104, 82, 140, 92), 2, fill=hair)
        base = apply_shadow(layer)
    elif kind == "sticker.waveform":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.rounded_rectangle((20, 52, 236, 204), 20, fill=bay, outline=paper, width=6)
        heights = [28, 52, 80, 118, 86, 140, 96, 64, 120, 72, 48, 88, 36]
        for i, h in enumerate(heights):
            x = 36 + i * 16
            ld.rounded_rectangle((x, 128 - h / 2, x + 10, 128 + h / 2), 3, fill=accent)
        base = apply_shadow(layer)
    elif kind == "sticker.beat-bars":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.rounded_rectangle((52, 120, 88, 208), 8, fill=ok)
        ld.rounded_rectangle((110, 64, 146, 208), 8, fill=accent)
        ld.rounded_rectangle((168, 96, 204, 208), 8, fill=gold)
        base = apply_shadow(layer)
    elif kind == "sticker.pulse-ring":
        layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.ellipse((36, 36, 220, 220), outline=(142, 192, 255, 100), width=8)
        ld.ellipse((60, 60, 196, 196), outline=cyan, width=10)
        ld.ellipse((100, 100, 156, 156), fill=paper, outline=ink, width=5)
        ld.line([(88, 128), (106, 128), (116, 104), (130, 152), (142, 124), (150, 128), (168, 128)], fill=ink, width=6)
        base = apply_shadow(layer)
    else:
        raise ValueError(kind)

    if size != 256:
        base = base.resize((size, size), Image.Resampling.LANCZOS)
    return base
