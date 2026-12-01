"""Original 256×256 play / clue prop tiles with transparent backgrounds."""

from __future__ import annotations

from PIL import Image, ImageFilter

from common import STICKER_SIZE, apply_shadow
from drawlib import DrawList, add_corner_ticks

PROPS = [
    {"id": "play-prop.magnifier", "slug": "magnifier", "label": "Brass magnifier", "subcategory": "clueTool", "tags": ["magnifier", "clue", "brass"], "anchor": [128, 150]},
    {"id": "play-prop.brass-key", "slug": "brass-key", "label": "Brass key", "subcategory": "clueTool", "tags": ["key", "brass", "lock"], "anchor": [128, 128]},
    {"id": "play-prop.wax-envelope", "slug": "wax-envelope", "label": "Wax-seal envelope", "subcategory": "document", "tags": ["envelope", "wax", "letter"], "anchor": [128, 140]},
    {"id": "play-prop.pocket-watch", "slug": "pocket-watch", "label": "Vintage pocket watch", "subcategory": "clueTool", "tags": ["watch", "time", "brass"], "anchor": [128, 120]},
    {"id": "play-prop.film-camera", "slug": "film-camera", "label": "Film camera", "subcategory": "productionProp", "tags": ["camera", "film", "crew"], "anchor": [128, 140]},
    {"id": "play-prop.clapperboard", "slug": "clapperboard", "label": "Scene clapperboard", "subcategory": "productionProp", "tags": ["slate", "crew", "scene"], "anchor": [128, 150]},
    {"id": "play-prop.boom-mic", "slug": "boom-mic", "label": "Boom microphone", "subcategory": "productionProp", "tags": ["mic", "boom", "audio"], "anchor": [128, 80]},
    {"id": "play-prop.spotlight", "slug": "spotlight", "label": "Stage spotlight", "subcategory": "productionProp", "tags": ["light", "stage", "spot"], "anchor": [128, 90]},
    {"id": "play-prop.id-frame", "slug": "id-frame", "label": "Identity card frame", "subcategory": "document", "tags": ["id", "card", "frame"], "anchor": [128, 128]},
    {"id": "play-prop.evidence-bag", "slug": "evidence-bag", "label": "Evidence bag tag", "subcategory": "clueTool", "tags": ["evidence", "bag", "tag"], "anchor": [128, 150]},
    {"id": "play-prop.timeline-pointer", "slug": "timeline-pointer", "label": "Timeline pointer", "subcategory": "marker", "tags": ["timeline", "pointer", "marker"], "anchor": [128, 160]},
    {"id": "play-prop.map-pin", "slug": "map-pin", "label": "Map pin", "subcategory": "marker", "tags": ["map", "pin", "location"], "anchor": [128, 200]},
    {"id": "play-prop.access-card", "slug": "access-card", "label": "Access card", "subcategory": "document", "tags": ["card", "access", "chip"], "anchor": [128, 128]},
    {"id": "play-prop.flashlight", "slug": "flashlight", "label": "Tactical flashlight", "subcategory": "clueTool", "tags": ["flashlight", "beam", "tool"], "anchor": [128, 140]},
    {"id": "play-prop.old-diary", "slug": "old-diary", "label": "Old diary", "subcategory": "document", "tags": ["diary", "book", "notes"], "anchor": [128, 140]},
    {"id": "play-prop.clue-tape", "slug": "clue-tape", "label": "Clue marking tape", "subcategory": "marker", "tags": ["tape", "clue", "mark"], "anchor": [128, 128]},
]

INK = "#0B1220"
SAFE = 20


def _new() -> DrawList:
    return DrawList(STICKER_SIZE, STICKER_SIZE, bg=None)


def _safe_and_anchor(dl: DrawList, accent="#8EC0FF"):
    # Safe-area box, faint, plus corner ticks. Anchor is metadata only.
    dl.rect(SAFE, SAFE, STICKER_SIZE - SAFE * 2, STICKER_SIZE - SAFE * 2, fill=None, stroke=accent, sw=1, opacity=0.28, r=12)
    add_corner_ticks(dl, accent, pad=8, length=12)


def _prop_draw(slug: str) -> DrawList:
    dl = _new()
    if slug == "magnifier":
        dl.ellipse(110, 110, 54, 54, fill="#1A2A3C", stroke="#C9A36A", sw=10)
        dl.ellipse(110, 110, 40, 40, fill="#8EC0FF", stroke="#F4F6FA", sw=3, opacity=0.45)
        dl.ellipse(92, 92, 14, 10, fill="#F4F6FA", opacity=0.55)
        dl.polygon([(148, 148), (210, 200), (196, 214), (138, 160)], fill="#C9A36A", stroke=INK, sw=3)
        dl.rect(188, 198, 22, 16, fill="#8C6A3E", stroke=INK, sw=2, r=3)
    elif slug == "brass-key":
        dl.ellipse(86, 128, 36, 36, fill="#C9A36A", stroke=INK, sw=3)
        dl.ellipse(86, 128, 16, 16, fill=None, stroke=INK, sw=6)
        dl.rect(118, 120, 100, 16, fill="#C9A36A", stroke=INK, sw=3, r=3)
        dl.rect(190, 136, 16, 24, fill="#C9A36A", stroke=INK, sw=3, r=2)
        dl.rect(170, 136, 12, 18, fill="#C9A36A", stroke=INK, sw=3, r=2)
        dl.ellipse(74, 116, 6, 6, fill="#E8C15A")
    elif slug == "wax-envelope":
        dl.rect(48, 78, 160, 110, fill="#F2E6D4", stroke=INK, sw=3, r=6)
        dl.polygon([(48, 78), (128, 140), (208, 78)], fill="#E8D9A8", stroke=INK, sw=3)
        dl.ellipse(128, 132, 22, 22, fill="#8A2A3B", stroke=INK, sw=3)
        dl.ellipse(128, 132, 10, 10, fill="#C9A36A", stroke=INK, sw=2)
        dl.line(48, 188, 208, 188, "#C9A36A", 2)
    elif slug == "pocket-watch":
        dl.ellipse(128, 120, 58, 58, fill="#C9A36A", stroke=INK, sw=4)
        dl.ellipse(128, 120, 46, 46, fill="#F4F0E8", stroke=INK, sw=3)
        for i in range(12):
            import math
            a = math.radians(i * 30 - 90)
            x1, y1 = 128 + 36 * math.cos(a), 120 + 36 * math.sin(a)
            x2, y2 = 128 + 42 * math.cos(a), 120 + 42 * math.sin(a)
            dl.line(x1, y1, x2, y2, INK, 2)
        dl.line(128, 120, 128, 90, INK, 3)
        dl.line(128, 120, 150, 132, "#8A2A3B", 3)
        dl.ellipse(128, 120, 4, 4, fill=INK)
        dl.ellipse(128, 58, 8, 8, fill="#C9A36A", stroke=INK, sw=2)
        dl.quad((128, 50), (128, 28), (148, 24), "#C9A36A", 4)
    elif slug == "film-camera":
        dl.rect(56, 110, 144, 86, fill="#2A3144", stroke=INK, sw=3, r=10)
        dl.rect(70, 86, 52, 28, fill="#1B1E28", stroke=INK, sw=3, r=6)
        dl.ellipse(168, 150, 28, 28, fill="#1B1E28", stroke="#C8CEDA", sw=4)
        dl.ellipse(168, 150, 12, 12, fill="#8EC0FF", opacity=0.5)
        dl.rect(70, 124, 40, 18, fill="#E8C15A", stroke=INK, sw=2, r=3)
        dl.rect(72, 148, 16, 10, fill="#C8CEDA", stroke=INK, sw=1, r=1)
        dl.rect(96, 148, 16, 10, fill="#4A5163", stroke=INK, sw=1, r=1)
    elif slug == "clapperboard":
        dl.rect(56, 86, 144, 110, fill="#1B1E28", stroke=INK, sw=3, r=6)
        # stripes
        for i in range(6):
            x = 56 + i * 24
            if i % 2 == 0:
                dl.polygon([(x, 86), (x + 24, 86), (x + 24, 118), (x, 118)], fill="#F4F6FA")
        dl.rect(56, 86, 144, 32, fill=None, stroke=INK, sw=3, r=0)
        dl.polygon([(56, 86), (200, 70), (200, 102), (56, 118)], fill="#F4F6FA", stroke=INK, sw=3)
        for i in range(5):
            if i % 2 == 0:
                dl.polygon([(64 + i * 24, 82 - i), (88 + i * 24, 78 - i), (88 + i * 24, 106 - i), (64 + i * 24, 110 - i)], fill="#1B1E28")
        dl.rect(70, 132, 80, 8, fill="#C8CEDA")
        dl.rect(70, 148, 110, 8, fill="#4A5163")
        dl.rect(70, 164, 60, 8, fill="#C8CEDA")
    elif slug == "boom-mic":
        dl.rect(118, 40, 20, 150, fill="#C8CEDA", stroke=INK, sw=3, r=4)
        dl.ellipse(128, 40, 10, 10, fill="#4A5163", stroke=INK, sw=2)
        dl.rect(96, 176, 64, 36, fill="#2A3144", stroke=INK, sw=3, r=16)
        dl.ellipse(128, 194, 18, 22, fill="#1B1E28", stroke="#C8CEDA", sw=3)
        dl.line(128, 190, 170, 150, "#4A5163", 4)
    elif slug == "spotlight":
        dl.polygon([(80, 70), (176, 70), (200, 130), (56, 130)], fill="#C8CEDA", stroke=INK, sw=3)
        dl.ellipse(128, 70, 48, 16, fill="#F4F6FA", stroke=INK, sw=3)
        dl.polygon([(90, 130), (166, 130), (150, 210), (106, 210)], fill="#E8C15A", opacity=0.35)
        dl.rect(118, 130, 20, 40, fill="#2A3144", stroke=INK, sw=3, r=3)
        dl.rect(100, 210, 56, 16, fill="#1B1E28", stroke=INK, sw=3, r=4)
        dl.ellipse(128, 88, 20, 10, fill="#FFF4C8", opacity=0.8)
    elif slug == "id-frame":
        dl.rect(56, 64, 144, 128, fill="#1B1E28", stroke="#C9A36A", sw=6, r=8)
        dl.rect(68, 76, 70, 84, fill="#3A4654", stroke=INK, sw=2, r=4)
        dl.ellipse(103, 106, 16, 16, fill="#C8CEDA")
        dl.ellipse(103, 140, 22, 14, fill="#C8CEDA")
        dl.rect(146, 84, 42, 8, fill="#E8C15A")
        dl.rect(146, 100, 42, 6, fill="#C8CEDA")
        dl.rect(146, 114, 42, 6, fill="#4A5163")
        dl.rect(146, 128, 42, 6, fill="#4A5163")
    elif slug == "evidence-bag":
        dl.polygon([(76, 70), (180, 70), (196, 210), (60, 210)], fill="#C8D8C0", stroke=INK, sw=3)
        dl.rect(76, 70, 104, 28, fill="#2A3144", stroke=INK, sw=3)
        dl.rect(92, 78, 72, 12, fill="#E8C15A", stroke=INK, sw=2, r=2)
        dl.line(88, 120, 168, 120, "#2A3144", 2)
        dl.line(88, 140, 168, 140, "#2A3144", 2)
        dl.line(88, 160, 150, 160, "#2A3144", 2)
        dl.rect(96, 176, 40, 20, fill="#8A2A3B", stroke=INK, sw=2, r=2)
    elif slug == "timeline-pointer":
        dl.rect(40, 168, 176, 10, fill="#4A5163", stroke=INK, sw=2, r=3)
        for x in (60, 100, 140, 180, 212):
            dl.line(x, 164, x, 186, "#C8CEDA", 2)
        dl.polygon([(128, 60), (148, 150), (128, 140), (108, 150)], fill="#E07A5F", stroke=INK, sw=3)
        dl.ellipse(128, 58, 10, 10, fill="#E8C15A", stroke=INK, sw=2)
    elif slug == "map-pin":
        dl.ellipse(128, 96, 36, 36, fill="#C23B3B", stroke=INK, sw=3)
        dl.ellipse(128, 90, 14, 14, fill="#F4F6FA", stroke=INK, sw=2)
        dl.polygon([(100, 114), (156, 114), (128, 210)], fill="#C23B3B", stroke=INK, sw=3)
        dl.ellipse(128, 90, 6, 6, fill="#8EC0FF")
    elif slug == "access-card":
        dl.rect(48, 80, 160, 100, fill="#1B2A3C", stroke="#8EC0FF", sw=4, r=10)
        dl.rect(64, 96, 44, 36, fill="#2EC4B6", stroke=INK, sw=2, r=4)
        dl.rect(120, 100, 70, 8, fill="#C8CEDA")
        dl.rect(120, 116, 50, 6, fill="#4A5163")
        dl.rect(64, 144, 80, 16, fill="#0B1220", stroke="#C9A36A", sw=2, r=3)
        dl.ellipse(200, 160, 8, 8, fill="#E8C15A")
    elif slug == "flashlight":
        dl.rect(86, 96, 84, 44, fill="#2A3144", stroke=INK, sw=3, r=8)
        dl.rect(170, 104, 28, 28, fill="#C8CEDA", stroke=INK, sw=3, r=4)
        dl.rect(198, 108, 12, 20, fill="#E8C15A", stroke=INK, sw=2, r=2)
        dl.polygon([(210, 100), (250, 90), (250, 150), (210, 140)], fill="#FFF4C8", opacity=0.4)
        dl.rect(70, 108, 16, 20, fill="#1B1E28", stroke=INK, sw=2, r=3)
        dl.rect(108, 104, 20, 10, fill="#4A5163", r=2)
    elif slug == "old-diary":
        dl.rect(70, 56, 120, 160, fill="#5A301C", stroke=INK, sw=3, r=6)
        dl.rect(86, 56, 104, 160, fill="#F2E6D4", stroke=INK, sw=3)
        dl.line(96, 80, 176, 80, "#8A2A3B", 2)
        dl.line(96, 100, 176, 100, "#C8CEDA", 2)
        dl.line(96, 116, 160, 116, "#C8CEDA", 2)
        dl.line(96, 132, 168, 132, "#C8CEDA", 2)
        dl.rect(70, 56, 16, 160, fill="#3A1E12", stroke=INK, sw=2)
        dl.ellipse(78, 130, 5, 8, fill="#C9A36A", stroke=INK, sw=1)
    elif slug == "clue-tape":
        # diagonal tape band
        dl.polygon([(20, 80), (236, 40), (248, 80), (32, 120)], fill="#E8C15A", stroke=INK, sw=3)
        dl.polygon([(20, 140), (236, 100), (248, 140), (32, 180)], fill="#E8C15A", stroke=INK, sw=3)
        for i in range(6):
            x = 40 + i * 34
            dl.polygon([(x, 88 - i * 2), (x + 16, 84 - i * 2), (x + 8, 112 - i * 2), (x - 8, 116 - i * 2)], fill="#1B1E28", opacity=0.8)
        dl.line(36, 100, 240, 62, INK, 2)
        dl.line(36, 160, 240, 122, INK, 2)
    else:
        raise ValueError(slug)
    _safe_and_anchor(dl, "#8EC0FF")
    return dl


def prop_svg(slug: str) -> str:
    return _prop_draw(slug).to_svg()


def prop_png(slug: str) -> Image.Image:
    img = _prop_draw(slug).to_png(transparent=True)
    return apply_shadow(img, offset=(3, 5), blur=5, color=(11, 18, 32, 90))
