"""Original 2D character three-views and expression portraits (Increment 4.96).

The frozen example-traveler geometry in looks.py is not modified. This
module only adds five new looks, expression portraits for all six
characters (including the traveler), and catalog metadata. Assets are
original procedural placeholders and do not claim I-061, V-026, glTF,
NeRF, or 3DGS.
"""

from __future__ import annotations

from drawlib import DrawList, add_corner_ticks, add_proportion_ruler

VIEW_SIZE = 256
EXPRESSION_SIZE = 128
ROLES = ("front", "left", "right", "back")
EXPRESSIONS = ("neutral", "smile", "surprised", "focused")

# Traveler colors stay aligned with the frozen mannequin in looks.py.
TRAVELER_PALETTE = {
    "skin": "#D8C4A8",
    "ink": "#0B1220",
    "hair": "#3A2A22",
    "shirt": "#8EC0FF",
    "shirtDark": "#6A9ED6",
    "pants": "#2A3144",
    "shoe": "#1B1E28",
    "accent": "#8EC0FF",
    "bg": "#12141A",
}

CHARACTERS = [
    {
        "slug": "example-traveler",
        "lookId": "look_example_traveler",
        "label": "Starter traveler (original placeholder)",
        "wardrobe": "Light shirt, dark trousers",
        "stateDescription": "Geometric mannequin used as a packable three-view starter. Not a captured likeness.",
        "personality": ["curious", "easygoing", "observant"],
        "playTypes": ["vlog", "travel", "crew"],
        "existingThreeView": True,
        "palette": TRAVELER_PALETTE,
        "outfits": [
            {"id": "default", "label": "Daylight travel", "colors": {"shirt": "#8EC0FF", "pants": "#2A3144", "hair": "#3A2A22"}},
            {"id": "dusk", "label": "Dusk layer", "colors": {"shirt": "#E8C15A", "pants": "#1B1E28", "hair": "#3A2A22"}},
            {"id": "rain", "label": "Rain jacket", "colors": {"shirt": "#4A5163", "pants": "#2A3144", "hair": "#3A2A22"}},
        ],
    },
    {
        "slug": "mystery-detective",
        "lookId": "look_mystery_detective",
        "label": "Mystery detective (original 2D placeholder)",
        "wardrobe": "Navy trench, burgundy scarf, charcoal fedora",
        "stateDescription": "Original geometric detective look with a fedora, trench, and scarf. Starter 2D three-view placeholder, not a captured likeness.",
        "personality": ["observant", "dry", "methodical"],
        "playTypes": ["mystery", "larp", "crew"],
        "existingThreeView": False,
        "kind": "detective",
        "palette": {
            "skin": "#E2C8B0",
            "ink": "#0B1220",
            "hair": "#2A1C16",
            "hat": "#2B2E36",
            "hatBand": "#6B1D2A",
            "coat": "#24324A",
            "coatDark": "#1A2436",
            "shirt": "#F2E6D4",
            "scarf": "#8A2A3B",
            "pants": "#1E2430",
            "shoe": "#141820",
            "accent": "#C9A36A",
            "bg": "#12141A",
        },
        "outfits": [
            {"id": "default", "label": "Night inquiry", "colors": {"coat": "#24324A", "scarf": "#8A2A3B", "hat": "#2B2E36"}},
            {"id": "archive", "label": "Archive hours", "colors": {"coat": "#3A2E24", "scarf": "#C9A36A", "hat": "#1B1E28"}},
            {"id": "rain", "label": "Dockside rain", "colors": {"coat": "#1A2436", "scarf": "#4A5163", "hat": "#0B1220"}},
        ],
    },
    {
        "slug": "urban-director",
        "lookId": "look_urban_director",
        "label": "Urban director (original 2D placeholder)",
        "wardrobe": "Camel blazer, black turtleneck, gold-frame glasses",
        "stateDescription": "Original geometric director look with a blazer, turtleneck, and glasses. Starter 2D three-view placeholder, not a captured likeness.",
        "personality": ["precise", "restless", "visual"],
        "playTypes": ["crew", "short-drama", "interview"],
        "existingThreeView": False,
        "kind": "director",
        "palette": {
            "skin": "#C99570",
            "ink": "#0B1220",
            "hair": "#161417",
            "glasses": "#C9A36A",
            "turtleneck": "#1A1C22",
            "blazer": "#C4A074",
            "blazerDark": "#8C6A3E",
            "pants": "#2A3140",
            "shoe": "#1A1C22",
            "accent": "#C23B3B",
            "bg": "#12141A",
        },
        "outfits": [
            {"id": "default", "label": "Set day", "colors": {"blazer": "#C4A074", "turtleneck": "#1A1C22", "pants": "#2A3140"}},
            {"id": "night-cut", "label": "Night cut", "colors": {"blazer": "#2A3140", "turtleneck": "#1A1C22", "pants": "#1B1E28"}},
            {"id": "table-read", "label": "Table read", "colors": {"blazer": "#8EC0FF", "turtleneck": "#1A1C22", "pants": "#2A3140"}},
        ],
    },
    {
        "slug": "ink-wanderer",
        "lookId": "look_ink_wanderer",
        "label": "Ink wanderer (original 2D placeholder)",
        "wardrobe": "Ink-blue robe, jade sash, wooden hair pin",
        "stateDescription": "Original geometric wanderer look with a layered robe, sash, and topknot. Starter 2D three-view placeholder, not a captured likeness.",
        "personality": ["quiet", "principled", "wandering"],
        "playTypes": ["period", "crew", "larp"],
        "existingThreeView": False,
        "kind": "wanderer",
        "palette": {
            "skin": "#F0D2B0",
            "ink": "#1A140C",
            "hair": "#1A1210",
            "robe": "#1E3A4C",
            "robeDark": "#142833",
            "inner": "#E8DCC8",
            "sash": "#B7C9A3",
            "shoe": "#3A2A22",
            "accent": "#C9A36A",
            "bg": "#12141A",
        },
        "outfits": [
            {"id": "default", "label": "Mist road", "colors": {"robe": "#1E3A4C", "sash": "#B7C9A3", "inner": "#E8DCC8"}},
            {"id": "festival", "label": "Festival dusk", "colors": {"robe": "#6B1D2A", "sash": "#C9A36A", "inner": "#F2E6D4"}},
            {"id": "snow", "label": "Snow pass", "colors": {"robe": "#2A3144", "sash": "#C8CEDA", "inner": "#F4F6FA"}},
        ],
    },
    {
        "slug": "orbital-engineer",
        "lookId": "look_orbital_engineer",
        "label": "Orbital engineer (original 2D placeholder)",
        "wardrobe": "Slate utility suit, teal piping, visor and tool belt",
        "stateDescription": "Original geometric engineer look with a visor, utility suit, and belt pouches. Starter 2D three-view placeholder, not a captured likeness.",
        "personality": ["curious", "systematic", "optimistic"],
        "playTypes": ["sci-fi", "crew", "vlog"],
        "existingThreeView": False,
        "kind": "engineer",
        "palette": {
            "skin": "#8D5A3C",
            "ink": "#0B1220",
            "hair": "#C5C8CE",
            "suit": "#3A4654",
            "suitDark": "#2A333E",
            "piping": "#2EC4B6",
            "visor": "#6EE0D4",
            "visorGlass": "#16343C",
            "boot": "#1A1E26",
            "panel": "#1B2430",
            "accent": "#E8C15A",
            "bg": "#12141A",
        },
        "outfits": [
            {"id": "default", "label": "Dock shift", "colors": {"suit": "#3A4654", "piping": "#2EC4B6", "visor": "#6EE0D4"}},
            {"id": "eva", "label": "EVA prep", "colors": {"suit": "#1B2430", "piping": "#8EC0FF", "visor": "#8EC0FF"}},
            {"id": "lab", "label": "Lab white", "colors": {"suit": "#C8CEDA", "piping": "#2EC4B6", "visor": "#2A3144"}},
        ],
    },
    {
        "slug": "campus-reporter",
        "lookId": "look_campus_reporter",
        "label": "Campus reporter (original 2D placeholder)",
        "wardrobe": "Denim jacket, cream vest, press badge and bag strap",
        "stateDescription": "Original geometric reporter look with a vest, jacket, bob, and press badge. Starter 2D three-view placeholder, not a captured likeness.",
        "personality": ["eager", "sharp", "friendly"],
        "playTypes": ["campus", "interview", "vlog"],
        "existingThreeView": False,
        "kind": "reporter",
        "palette": {
            "skin": "#D4A07A",
            "ink": "#0B1220",
            "hair": "#4A2C1C",
            "barrette": "#E07A5F",
            "shirt": "#F4F0E8",
            "vest": "#E8D9A8",
            "jacket": "#3A5A7A",
            "pants": "#B85C38",
            "shoe": "#F2E6D4",
            "accent": "#C9A36A",
            "strap": "#6B3A2A",
            "bg": "#12141A",
        },
        "outfits": [
            {"id": "default", "label": "Campus beat", "colors": {"jacket": "#3A5A7A", "vest": "#E8D9A8", "pants": "#B85C38"}},
            {"id": "evening", "label": "Evening desk", "colors": {"jacket": "#1B1E28", "vest": "#F4F0E8", "pants": "#2A3144"}},
            {"id": "field", "label": "Field bag", "colors": {"jacket": "#4A5E4A", "vest": "#E8D9A8", "pants": "#2A3144"}},
        ],
    },
]

NEW_CHARACTERS = [c for c in CHARACTERS if not c["existingThreeView"]]


def character_by_slug(slug: str) -> dict:
    for item in CHARACTERS:
        if item["slug"] == slug:
            return item
    raise KeyError(slug)


def _base(size: int, bg: str | None, transparent: bool = False) -> DrawList:
    return DrawList(size, size, None if transparent else bg)


def _face(dl: DrawList, pal: dict, cx: float, cy: float, rx: float, ry: float, role: str, expression: str = "neutral"):
    ink, skin, hair = pal["ink"], pal["skin"], pal["hair"]
    if role == "back":
        return
    # Brows / eyes / mouth depend on expression and facing.
    if role == "front":
        left, right, mouth = (cx - 10, cy + 2), (cx + 10, cy + 2), cx
        if expression == "surprised":
            dl.polyline([(left[0] - 6, cy - 8), (left[0] + 5, cy - 12)], ink, 2)
            dl.polyline([(right[0] - 5, cy - 12), (right[0] + 6, cy - 8)], ink, 2)
            dl.ellipse(*left, 4.4, 5.2, fill=ink)
            dl.ellipse(*right, 4.4, 5.2, fill=ink)
            dl.ellipse(mouth, cy + 18, 5, 7, fill=None, stroke=ink, sw=2)
        elif expression == "smile":
            dl.polyline([(left[0] - 6, cy - 6), (left[0] + 5, cy - 8)], ink, 2)
            dl.polyline([(right[0] - 5, cy - 8), (right[0] + 6, cy - 6)], ink, 2)
            dl.ellipse(*left, 3.4, 3.6, fill=ink)
            dl.ellipse(*right, 3.4, 3.6, fill=ink)
            dl.quad((mouth - 10, cy + 14), (mouth, cy + 24), (mouth + 10, cy + 14), ink, 3)
        elif expression == "focused":
            dl.polyline([(left[0] - 7, cy - 4), (left[0] + 6, cy - 2)], ink, 2)
            dl.polyline([(right[0] - 6, cy - 2), (right[0] + 7, cy - 4)], ink, 2)
            dl.ellipse(*left, 3.2, 2.6, fill=ink)
            dl.ellipse(*right, 3.2, 2.6, fill=ink)
            dl.line(mouth - 6, cy + 16, mouth + 6, cy + 16, ink, 2)
        else:
            dl.polyline([(left[0] - 6, cy - 6), (left[0] + 5, cy - 7)], ink, 2)
            dl.polyline([(right[0] - 5, cy - 7), (right[0] + 6, cy - 6)], ink, 2)
            dl.ellipse(*left, 3.6, 3.8, fill=ink)
            dl.ellipse(*right, 3.6, 3.8, fill=ink)
            dl.quad((mouth - 8, cy + 16), (mouth, cy + 20), (mouth + 8, cy + 16), ink, 2)
    elif role == "left":
        eye = (cx - 6, cy + 2)
        if expression == "surprised":
            dl.polyline([(eye[0] - 4, cy - 8), (eye[0] + 6, cy - 12)], ink, 2)
            dl.ellipse(*eye, 3.2, 4.6, fill=ink)
            dl.ellipse(cx - 18, cy + 10, 5, 6, fill=skin, stroke=ink, sw=2)
        elif expression == "smile":
            dl.polyline([(eye[0] - 4, cy - 6), (eye[0] + 6, cy - 8)], ink, 2)
            dl.ellipse(*eye, 2.6, 3.0, fill=ink)
            dl.quad((cx - 16, cy + 12), (cx - 10, cy + 18), (cx - 4, cy + 12), ink, 2)
        elif expression == "focused":
            dl.polyline([(eye[0] - 5, cy - 3), (eye[0] + 6, cy - 1)], ink, 2)
            dl.ellipse(*eye, 2.6, 2.2, fill=ink)
            dl.line(cx - 14, cy + 14, cx - 6, cy + 14, ink, 2)
        else:
            dl.polyline([(eye[0] - 4, cy - 6), (eye[0] + 6, cy - 7)], ink, 2)
            dl.ellipse(*eye, 2.8, 3.4, fill=ink)
            dl.quad((cx - 16, cy + 12), (cx - 10, cy + 16), (cx - 4, cy + 12), ink, 2)
    elif role == "right":
        eye = (cx + 6, cy + 2)
        if expression == "surprised":
            dl.polyline([(eye[0] - 6, cy - 12), (eye[0] + 4, cy - 8)], ink, 2)
            dl.ellipse(*eye, 3.2, 4.6, fill=ink)
            dl.ellipse(cx + 18, cy + 10, 5, 6, fill=skin, stroke=ink, sw=2)
        elif expression == "smile":
            dl.polyline([(eye[0] - 6, cy - 8), (eye[0] + 4, cy - 6)], ink, 2)
            dl.ellipse(*eye, 2.6, 3.0, fill=ink)
            dl.quad((cx + 4, cy + 12), (cx + 10, cy + 18), (cx + 16, cy + 12), ink, 2)
        elif expression == "focused":
            dl.polyline([(eye[0] - 6, cy - 1), (eye[0] + 5, cy - 3)], ink, 2)
            dl.ellipse(*eye, 2.6, 2.2, fill=ink)
            dl.line(cx + 6, cy + 14, cx + 14, cy + 14, ink, 2)
        else:
            dl.polyline([(eye[0] - 6, cy - 7), (eye[0] + 4, cy - 6)], ink, 2)
            dl.ellipse(*eye, 2.8, 3.4, fill=ink)
            dl.quad((cx + 4, cy + 12), (cx + 10, cy + 16), (cx + 16, cy + 12), ink, 2)


def _head(dl, pal, cx, cy, rx, ry, role, with_face=True, expression="neutral"):
    ink, skin = pal["ink"], pal["skin"]
    dl.ellipse(cx, cy, rx, ry, fill=skin, stroke=ink, sw=3)
    if role == "left":
        # nose
        dl.polygon([(cx - rx + 2, cy + 2), (cx - rx - 8, cy + 8), (cx - rx + 2, cy + 14)], fill=skin, stroke=ink, sw=2)
    elif role == "right":
        dl.polygon([(cx + rx - 2, cy + 2), (cx + rx + 8, cy + 8), (cx + rx - 2, cy + 14)], fill=skin, stroke=ink, sw=2)
    if with_face:
        _face(dl, pal, cx, cy, rx, ry, role, expression)


def _overlay_frame(dl: DrawList, accent: str):
    add_proportion_ruler(dl, accent)
    add_corner_ticks(dl, accent)


def _draw_detective(dl: DrawList, pal: dict, role: str):
    ink = pal["ink"]
    cx = 136
    if role in ("front", "back"):
        # shoes + legs
        dl.rect(104, 226, 28, 14, fill=pal["shoe"], stroke=ink, sw=2, r=3)
        dl.rect(144, 226, 28, 14, fill=pal["shoe"], stroke=ink, sw=2, r=3)
        dl.rect(108, 168, 26, 62, fill=pal["pants"], stroke=ink, sw=3, r=7)
        dl.rect(142, 168, 26, 62, fill=pal["pants"], stroke=ink, sw=3, r=7)
        # coat body, slightly flared
        dl.polygon(
            [(98, 96), (174, 96), (186, 176), (82, 176)],
            fill=pal["coat"],
            stroke=ink,
            sw=3,
        )
        dl.rect(100, 100, 72, 70, fill=pal["coatDark"], stroke=None, r=8, opacity=0.35)
        # arms
        dl.rect(72, 104, 26, 78, fill=pal["coat"], stroke=ink, sw=3, r=12)
        dl.rect(174, 104, 26, 78, fill=pal["coat"], stroke=ink, sw=3, r=12)
        if role == "front":
            # shirt + lapels + scarf + buttons
            dl.polygon([(124, 100), (148, 100), (136, 168)], fill=pal["shirt"], stroke=ink, sw=2)
            dl.polygon([(100, 98), (124, 98), (118, 150), (92, 132)], fill=pal["coatDark"], stroke=ink, sw=2)
            dl.polygon([(148, 98), (172, 98), (180, 132), (154, 150)], fill=pal["coatDark"], stroke=ink, sw=2)
            dl.polygon([(118, 92), (154, 92), (160, 118), (136, 128), (112, 118)], fill=pal["scarf"], stroke=ink, sw=2)
            dl.rect(128, 128, 10, 36, fill=pal["scarf"], stroke=ink, sw=2, r=2)
            for y in (118, 136, 154):
                dl.ellipse(136, y, 3, 3, fill=pal["accent"], stroke=ink, sw=1)
            dl.rect(150, 120, 10, 8, fill=pal["accent"], stroke=ink, sw=1, r=1)
        else:
            yoke = [(100, 98), (172, 98), (168, 120), (136, 128), (104, 120)]
            dl.polygon(yoke, fill=pal["coatDark"], stroke=ink, sw=2)
            dl.rect(120, 140, 32, 8, fill=pal["accent"], stroke=ink, sw=1, r=2)
        # neck + head + hat
        dl.rect(126, 78, 20, 18, fill=pal["skin"] if role == "front" else pal["hair"], stroke=ink, sw=2, r=4)
        _head(dl, pal, 136, 58, 24, 28, role, with_face=(role == "front"))
        if role == "front":
            dl.polygon([(112, 42), (160, 42), (156, 22), (116, 22)], fill=pal["hair"], stroke=ink, sw=2)
        else:
            dl.ellipse(136, 48, 26, 18, fill=pal["hair"], stroke=ink, sw=2)
        # fedora: brim + crown + band
        dl.ellipse(136, 36, 40, 8, fill=pal["hat"], stroke=ink, sw=3)
        dl.rect(116, 14, 40, 24, fill=pal["hat"], stroke=ink, sw=3, r=8)
        dl.rect(116, 28, 40, 7, fill=pal["hatBand"], stroke=ink, sw=2)
    else:
        facing_left = role == "left"
        body_x = 118
        dl.rect(126, 226, 30, 14, fill=pal["shoe"], stroke=ink, sw=2, r=3)
        dl.rect(124, 168, 28, 62, fill=pal["pants"], stroke=ink, sw=3, r=7)
        dl.rect(body_x, 96, 48, 80, fill=pal["coat"], stroke=ink, sw=3, r=12)
        arm_x = 110 if facing_left else 150
        dl.rect(arm_x, 104, 22, 74, fill=pal["coatDark"], stroke=ink, sw=3, r=10)
        if facing_left:
            dl.polygon([(118, 96), (150, 96), (146, 124), (110, 118)], fill=pal["scarf"], stroke=ink, sw=2)
        else:
            dl.polygon([(122, 96), (154, 96), (162, 118), (126, 124)], fill=pal["scarf"], stroke=ink, sw=2)
        _head(dl, pal, 136, 58, 22, 28, role)
        # hair + fedora profile
        if facing_left:
            dl.polygon([(120, 44), (150, 36), (148, 20), (118, 28)], fill=pal["hair"], stroke=ink, sw=2)
            dl.ellipse(128, 36, 32, 7, fill=pal["hat"], stroke=ink, sw=3)
            dl.rect(112, 14, 36, 22, fill=pal["hat"], stroke=ink, sw=3, r=8)
            dl.rect(112, 28, 36, 6, fill=pal["hatBand"], stroke=ink, sw=2)
        else:
            dl.polygon([(122, 36), (152, 44), (154, 28), (124, 20)], fill=pal["hair"], stroke=ink, sw=2)
            dl.ellipse(144, 36, 32, 7, fill=pal["hat"], stroke=ink, sw=3)
            dl.rect(108, 14, 36, 22, fill=pal["hat"], stroke=ink, sw=3, r=8)
            dl.rect(108, 28, 36, 6, fill=pal["hatBand"], stroke=ink, sw=2)


def _draw_director(dl: DrawList, pal: dict, role: str):
    ink = pal["ink"]
    if role in ("front", "back"):
        dl.rect(106, 226, 26, 14, fill=pal["shoe"], stroke=ink, sw=2, r=3)
        dl.rect(146, 226, 26, 14, fill=pal["shoe"], stroke=ink, sw=2, r=3)
        dl.rect(110, 168, 24, 62, fill=pal["pants"], stroke=ink, sw=3, r=6)
        dl.rect(142, 168, 24, 62, fill=pal["pants"], stroke=ink, sw=3, r=6)
        # turtleneck
        dl.rect(114, 96, 44, 78, fill=pal["turtleneck"], stroke=ink, sw=3, r=10)
        # blazer
        dl.polygon([(96, 96), (176, 96), (184, 174), (88, 174)], fill=pal["blazer"], stroke=ink, sw=3)
        dl.rect(78, 102, 24, 76, fill=pal["blazer"], stroke=ink, sw=3, r=11)
        dl.rect(170, 102, 24, 76, fill=pal["blazer"], stroke=ink, sw=3, r=11)
        if role == "front":
            dl.polygon([(120, 98), (136, 168), (112, 168), (104, 108)], fill=pal["blazerDark"], stroke=ink, sw=2)
            dl.polygon([(152, 98), (160, 108), (164, 168), (136, 168)], fill=pal["blazerDark"], stroke=ink, sw=2)
            dl.rect(128, 104, 16, 56, fill=pal["turtleneck"], stroke=ink, sw=2, r=4)
            dl.rect(154, 120, 12, 18, fill=pal["accent"], stroke=ink, sw=1, r=2)
        else:
            dl.rect(124, 100, 24, 50, fill=pal["blazerDark"], stroke=ink, sw=2, r=6)
            dl.rect(118, 150, 36, 8, fill=pal["accent"], stroke=ink, sw=1, r=2)
        dl.rect(126, 80, 20, 18, fill=pal["turtleneck"], stroke=ink, sw=2, r=6)
        _head(dl, pal, 136, 58, 23, 27, role, with_face=(role == "front"))
        if role == "front":
            dl.ellipse(136, 46, 24, 14, fill=pal["hair"], stroke=ink, sw=2)
            # glasses
            dl.ellipse(126, 60, 8, 6, fill=None, stroke=pal["glasses"], sw=3)
            dl.ellipse(146, 60, 8, 6, fill=None, stroke=pal["glasses"], sw=3)
            dl.line(134, 60, 138, 60, pal["glasses"], 3)
        else:
            dl.ellipse(136, 44, 24, 16, fill=pal["hair"], stroke=ink, sw=2)
    else:
        facing_left = role == "left"
        dl.rect(124, 226, 28, 14, fill=pal["shoe"], stroke=ink, sw=2, r=3)
        dl.rect(124, 168, 24, 62, fill=pal["pants"], stroke=ink, sw=3, r=6)
        dl.rect(120, 98, 40, 74, fill=pal["turtleneck"], stroke=ink, sw=3, r=8)
        dl.rect(114, 96, 48, 78, fill=pal["blazer"], stroke=ink, sw=3, r=10)
        arm_x = 108 if facing_left else 152
        dl.rect(arm_x, 104, 20, 70, fill=pal["blazerDark"], stroke=ink, sw=3, r=9)
        _head(dl, pal, 136, 58, 21, 27, role)
        if facing_left:
            dl.ellipse(140, 44, 18, 14, fill=pal["hair"], stroke=ink, sw=2)
            dl.ellipse(126, 60, 7, 6, fill=None, stroke=pal["glasses"], sw=3)
        else:
            dl.ellipse(132, 44, 18, 14, fill=pal["hair"], stroke=ink, sw=2)
            dl.ellipse(146, 60, 7, 6, fill=None, stroke=pal["glasses"], sw=3)


def _draw_wanderer(dl: DrawList, pal: dict, role: str):
    ink = pal["ink"]
    if role in ("front", "back"):
        dl.rect(108, 226, 26, 14, fill=pal["shoe"], stroke=ink, sw=2, r=6)
        dl.rect(146, 226, 26, 14, fill=pal["shoe"], stroke=ink, sw=2, r=6)
        # flared robe
        dl.polygon(
            [(116, 92), (156, 92), (200, 230), (72, 230)],
            fill=pal["robe"],
            stroke=ink,
            sw=3,
        )
        dl.polygon([(124, 96), (148, 96), (156, 176), (116, 176)], fill=pal["inner"], stroke=ink, sw=2)
        dl.rect(112, 148, 48, 16, fill=pal["sash"], stroke=ink, sw=3, r=3)
        # wide sleeves
        dl.polygon([(72, 100), (108, 96), (100, 190), (58, 186)], fill=pal["robeDark"], stroke=ink, sw=3)
        dl.polygon([(164, 96), (200, 100), (214, 186), (172, 190)], fill=pal["robeDark"], stroke=ink, sw=3)
        if role == "front":
            dl.rect(128, 108, 16, 40, fill=pal["inner"], stroke=ink, sw=2, r=3)
            # hair falls beside the face, not over it
            dl.polygon([(98, 52), (118, 48), (114, 150), (88, 146)], fill=pal["hair"], stroke=ink, sw=2)
            dl.polygon([(154, 48), (174, 52), (184, 146), (158, 150)], fill=pal["hair"], stroke=ink, sw=2)
        else:
            dl.rect(126, 100, 20, 50, fill=pal["robeDark"], stroke=ink, sw=2, r=6)
            # long hair back
            dl.polygon([(112, 70), (160, 70), (168, 150), (104, 150)], fill=pal["hair"], stroke=ink, sw=2)
        _head(dl, pal, 136, 56, 22, 26, role, with_face=(role == "front"))
        # bangs on the forehead only, then topknot and pin
        if role == "front":
            dl.polygon([(114, 30), (158, 30), (156, 48), (136, 52), (116, 48)], fill=pal["hair"], stroke=ink, sw=2)
        dl.ellipse(136, 24, 12, 10, fill=pal["hair"], stroke=ink, sw=2)
        dl.rect(128, 16, 16, 10, fill=pal["hair"], stroke=ink, sw=2, r=4)
        dl.line(122, 22, 150, 26, pal["accent"], 3)
    else:
        facing_left = role == "left"
        dl.rect(124, 226, 30, 14, fill=pal["shoe"], stroke=ink, sw=2, r=6)
        dl.polygon([(120, 94), (156, 94), (176, 230), (108, 230)], fill=pal["robe"], stroke=ink, sw=3)
        sleeve_x = 96 if facing_left else 150
        dl.polygon(
            [(sleeve_x, 100), (sleeve_x + 28, 96), (sleeve_x + 36, 186), (sleeve_x - 8, 182)],
            fill=pal["robeDark"],
            stroke=ink,
            sw=3,
        )
        dl.rect(122, 148, 36, 14, fill=pal["sash"], stroke=ink, sw=3, r=3)
        _head(dl, pal, 136, 56, 20, 26, role)
        if facing_left:
            dl.polygon([(128, 44), (154, 40), (160, 130), (132, 126)], fill=pal["hair"], stroke=ink, sw=2)
        else:
            dl.polygon([(118, 40), (144, 44), (140, 126), (112, 130)], fill=pal["hair"], stroke=ink, sw=2)
        dl.ellipse(136, 24, 11, 9, fill=pal["hair"], stroke=ink, sw=2)
        dl.line(122, 22, 150, 26, pal["accent"], 3)


def _draw_engineer(dl: DrawList, pal: dict, role: str):
    ink = pal["ink"]
    if role in ("front", "back"):
        dl.rect(104, 224, 28, 16, fill=pal["boot"], stroke=ink, sw=2, r=3)
        dl.rect(144, 224, 28, 16, fill=pal["boot"], stroke=ink, sw=2, r=3)
        dl.rect(108, 160, 26, 68, fill=pal["suit"], stroke=ink, sw=3, r=6)
        dl.rect(142, 160, 26, 68, fill=pal["suit"], stroke=ink, sw=3, r=6)
        dl.line(111, 170, 111, 220, pal["piping"], 3)
        dl.line(161, 170, 161, 220, pal["piping"], 3)
        dl.rect(100, 94, 72, 72, fill=pal["suit"], stroke=ink, sw=3, r=10)
        dl.rect(74, 102, 26, 70, fill=pal["suitDark"], stroke=ink, sw=3, r=10)
        dl.rect(176, 102, 26, 70, fill=pal["suitDark"], stroke=ink, sw=3, r=10)
        dl.rect(108, 156, 56, 14, fill=pal["panel"], stroke=ink, sw=2, r=3)
        dl.rect(116, 158, 12, 10, fill=pal["accent"], stroke=ink, sw=1, r=2)
        dl.rect(132, 158, 12, 10, fill=pal["piping"], stroke=ink, sw=1, r=2)
        dl.rect(148, 158, 12, 10, fill=pal["accent"], stroke=ink, sw=1, r=2)
        if role == "front":
            dl.rect(122, 104, 28, 40, fill=pal["panel"], stroke=ink, sw=2, r=4)
            dl.line(122, 120, 150, 120, pal["piping"], 3)
        else:
            dl.rect(124, 108, 24, 36, fill=pal["suitDark"], stroke=ink, sw=2, r=4)
            dl.line(136, 108, 136, 144, pal["piping"], 3)
        _head(dl, pal, 136, 58, 23, 26, role, with_face=(role == "front"))
        # short silver hair
        dl.ellipse(136, 44, 24, 14, fill=pal["hair"], stroke=ink, sw=2)
        # visor on forehead / back of head
        if role == "front":
            dl.rect(114, 32, 44, 14, fill=pal["visorGlass"], stroke=pal["visor"], sw=3, r=6)
            dl.rect(114, 32, 44, 5, fill=pal["visor"], stroke=ink, sw=1, r=3)
        else:
            dl.rect(116, 34, 40, 12, fill=pal["visor"], stroke=ink, sw=3, r=5)
    else:
        facing_left = role == "left"
        dl.rect(122, 224, 30, 16, fill=pal["boot"], stroke=ink, sw=2, r=3)
        dl.rect(122, 160, 26, 68, fill=pal["suit"], stroke=ink, sw=3, r=6)
        dl.line(128, 170, 128, 220, pal["piping"], 3)
        dl.rect(118, 96, 44, 70, fill=pal["suit"], stroke=ink, sw=3, r=9)
        arm_x = 108 if facing_left else 150
        dl.rect(arm_x, 104, 22, 66, fill=pal["suitDark"], stroke=ink, sw=3, r=9)
        dl.rect(120, 156, 40, 12, fill=pal["panel"], stroke=ink, sw=2, r=3)
        _head(dl, pal, 136, 58, 21, 26, role)
        if facing_left:
            dl.ellipse(142, 44, 16, 12, fill=pal["hair"], stroke=ink, sw=2)
            dl.rect(112, 36, 36, 12, fill=pal["visorGlass"], stroke=pal["visor"], sw=3, r=5)
        else:
            dl.ellipse(130, 44, 16, 12, fill=pal["hair"], stroke=ink, sw=2)
            dl.rect(108, 36, 36, 12, fill=pal["visorGlass"], stroke=pal["visor"], sw=3, r=5)


def _draw_reporter(dl: DrawList, pal: dict, role: str):
    ink = pal["ink"]
    if role in ("front", "back"):
        dl.rect(106, 226, 26, 14, fill=pal["shoe"], stroke=ink, sw=2, r=3)
        dl.rect(146, 226, 26, 14, fill=pal["shoe"], stroke=ink, sw=2, r=3)
        dl.rect(110, 166, 24, 64, fill=pal["pants"], stroke=ink, sw=3, r=6)
        dl.rect(142, 166, 24, 64, fill=pal["pants"], stroke=ink, sw=3, r=6)
        # shirt + vest + jacket
        dl.rect(114, 98, 44, 72, fill=pal["shirt"], stroke=ink, sw=3, r=8)
        dl.polygon([(118, 102), (154, 102), (158, 166), (114, 166)], fill=pal["vest"], stroke=ink, sw=3)
        dl.polygon([(90, 96), (122, 100), (118, 176), (78, 170)], fill=pal["jacket"], stroke=ink, sw=3)
        dl.polygon([(150, 100), (182, 96), (194, 170), (154, 176)], fill=pal["jacket"], stroke=ink, sw=3)
        # bag strap
        dl.polyline([(108, 100), (92, 140), (100, 190)], pal["strap"], 4)
        if role == "front":
            dl.rect(148, 118, 16, 12, fill=pal["accent"], stroke=ink, sw=2, r=2)
            dl.rect(150, 120, 12, 8, fill=pal["shirt"], stroke=ink, sw=1, r=1)
        else:
            dl.polyline([(128, 100), (160, 150), (150, 196)], pal["strap"], 4)
        if role == "front":
            # bob volume behind the head
            dl.ellipse(136, 62, 32, 30, fill=pal["hair"], stroke=ink, sw=2)
        else:
            dl.ellipse(136, 58, 28, 26, fill=pal["hair"], stroke=ink, sw=2)
            dl.rect(120, 40, 16, 6, fill=pal["barrette"], stroke=ink, sw=2, r=2)
        _head(dl, pal, 136, 58, 23, 26, role, with_face=(role == "front"))
        if role == "front":
            # bangs and side locks leave the eyes and mouth visible
            dl.polygon([(112, 34), (160, 34), (162, 50), (148, 54), (124, 54), (110, 50)], fill=pal["hair"], stroke=ink, sw=2)
            dl.polygon([(104, 52), (118, 54), (114, 96), (96, 90)], fill=pal["hair"], stroke=ink, sw=2)
            dl.polygon([(154, 54), (168, 52), (176, 90), (158, 96)], fill=pal["hair"], stroke=ink, sw=2)
            dl.rect(150, 36, 14, 6, fill=pal["barrette"], stroke=ink, sw=2, r=2)
    else:
        facing_left = role == "left"
        dl.rect(124, 226, 28, 14, fill=pal["shoe"], stroke=ink, sw=2, r=3)
        dl.rect(124, 166, 24, 64, fill=pal["pants"], stroke=ink, sw=3, r=6)
        dl.rect(120, 100, 40, 70, fill=pal["shirt"], stroke=ink, sw=3, r=8)
        dl.rect(122, 104, 36, 60, fill=pal["vest"], stroke=ink, sw=3, r=6)
        jacket_x = 108 if facing_left else 148
        dl.rect(jacket_x, 96, 28, 78, fill=pal["jacket"], stroke=ink, sw=3, r=10)
        if facing_left:
            dl.polyline([(150, 104), (168, 150), (160, 196)], pal["strap"], 4)
        else:
            dl.polyline([(122, 104), (104, 150), (112, 196)], pal["strap"], 4)
        _head(dl, pal, 136, 58, 21, 26, role)
        if facing_left:
            dl.polygon([(128, 38), (158, 40), (164, 80), (130, 84)], fill=pal["hair"], stroke=ink, sw=2)
            dl.rect(146, 40, 12, 5, fill=pal["barrette"], stroke=ink, sw=2, r=2)
        else:
            dl.polygon([(114, 40), (144, 38), (142, 84), (108, 80)], fill=pal["hair"], stroke=ink, sw=2)
            dl.rect(114, 40, 12, 5, fill=pal["barrette"], stroke=ink, sw=2, r=2)


_DRAWERS = {
    "detective": _draw_detective,
    "director": _draw_director,
    "wanderer": _draw_wanderer,
    "engineer": _draw_engineer,
    "reporter": _draw_reporter,
}


def character_view_draw(slug: str, role: str) -> DrawList:
    if role not in ROLES:
        raise ValueError(role)
    spec = character_by_slug(slug)
    if spec["existingThreeView"]:
        raise ValueError("example-traveler views stay in looks.py")
    pal = spec["palette"]
    dl = _base(VIEW_SIZE, pal["bg"])
    # soft floor shadow
    dl.ellipse(136, 236, 48, 8, fill="#000000", stroke=None, opacity=0.28)
    _DRAWERS[spec["kind"]](dl, pal, role)
    _overlay_frame(dl, pal.get("accent", pal.get("piping", "#8EC0FF")))
    return dl


def character_view_svg(slug: str, role: str) -> str:
    return character_view_draw(slug, role).to_svg()


def character_view_png(slug: str, role: str):
    return character_view_draw(slug, role).to_png()


def _traveler_head(dl: DrawList, pal: dict, role: str, cx: float, cy: float, expression: str):
    # Matches the frozen traveler palette; expression-only portraits are new.
    dl.ellipse(cx, cy, 36, 40, fill=pal["skin"], stroke=pal["ink"], sw=3)
    if role == "front":
        dl.ellipse(cx, cy - 18, 40, 22, fill=pal["hair"])
    _face(dl, pal, cx, cy, 36, 40, "front", expression)


def expression_draw(slug: str, expression: str) -> DrawList:
    if expression not in EXPRESSIONS:
        raise ValueError(expression)
    spec = character_by_slug(slug)
    pal = spec["palette"]
    dl = _base(EXPRESSION_SIZE, pal["bg"])
    cx, cy = 64, 62
    # shoulders
    if spec["slug"] == "example-traveler":
        dl.rect(28, 96, 72, 36, fill=pal["shirt"], stroke=pal["ink"], sw=3, r=14)
        _traveler_head(dl, pal, "front", cx, cy, expression)
        return dl
    kind = spec["kind"]
    if kind == "detective":
        dl.polygon([(22, 100), (106, 100), (118, 128), (10, 128)], fill=pal["coat"], stroke=pal["ink"], sw=3)
        dl.polygon([(46, 96), (82, 96), (88, 116), (64, 122), (40, 116)], fill=pal["scarf"], stroke=pal["ink"], sw=2)
        _head(dl, pal, cx, cy, 28, 32, "front", expression=expression)
        dl.polygon([(40, 42), (88, 42), (84, 24), (44, 24)], fill=pal["hair"], stroke=pal["ink"], sw=2)
        dl.ellipse(cx, 38, 42, 7, fill=pal["hat"], stroke=pal["ink"], sw=3)
        dl.rect(44, 16, 40, 22, fill=pal["hat"], stroke=pal["ink"], sw=3, r=8)
        dl.rect(44, 30, 40, 6, fill=pal["hatBand"], stroke=pal["ink"], sw=2)
    elif kind == "director":
        dl.polygon([(20, 100), (108, 100), (116, 128), (12, 128)], fill=pal["blazer"], stroke=pal["ink"], sw=3)
        dl.rect(50, 96, 28, 32, fill=pal["turtleneck"], stroke=pal["ink"], sw=2, r=6)
        _head(dl, pal, cx, cy, 27, 31, "front", expression=expression)
        dl.ellipse(cx, 48, 26, 14, fill=pal["hair"], stroke=pal["ink"], sw=2)
        dl.ellipse(cx - 10, 64, 8, 6, fill=None, stroke=pal["glasses"], sw=3)
        dl.ellipse(cx + 10, 64, 8, 6, fill=None, stroke=pal["glasses"], sw=3)
        dl.line(cx - 2, 64, cx + 2, 64, pal["glasses"], 3)
    elif kind == "wanderer":
        dl.polygon([(18, 100), (110, 100), (120, 128), (8, 128)], fill=pal["robe"], stroke=pal["ink"], sw=3)
        dl.rect(50, 96, 28, 28, fill=pal["inner"], stroke=pal["ink"], sw=2, r=4)
        dl.polygon([(20, 58), (40, 50), (38, 112), (14, 108)], fill=pal["hair"], stroke=pal["ink"], sw=2)
        dl.polygon([(88, 50), (108, 58), (114, 108), (90, 112)], fill=pal["hair"], stroke=pal["ink"], sw=2)
        _head(dl, pal, cx, cy, 26, 30, "front", expression=expression)
        dl.polygon([(42, 32), (86, 32), (84, 50), (64, 54), (44, 50)], fill=pal["hair"], stroke=pal["ink"], sw=2)
        dl.ellipse(cx, 28, 12, 10, fill=pal["hair"], stroke=pal["ink"], sw=2)
        dl.line(50, 26, 78, 30, pal["accent"], 3)
    elif kind == "engineer":
        dl.rect(24, 100, 80, 28, fill=pal["suit"], stroke=pal["ink"], sw=3, r=10)
        dl.line(40, 108, 88, 108, pal["piping"], 3)
        _head(dl, pal, cx, cy, 27, 30, "front", expression=expression)
        dl.ellipse(cx, 46, 26, 14, fill=pal["hair"], stroke=pal["ink"], sw=2)
        dl.rect(42, 34, 44, 14, fill=pal["visorGlass"], stroke=pal["visor"], sw=3, r=6)
    else:  # reporter
        dl.polygon([(18, 100), (110, 100), (118, 128), (10, 128)], fill=pal["jacket"], stroke=pal["ink"], sw=3)
        dl.rect(48, 98, 32, 30, fill=pal["vest"], stroke=pal["ink"], sw=2, r=5)
        dl.ellipse(cx, 66, 32, 30, fill=pal["hair"], stroke=pal["ink"], sw=2)
        _head(dl, pal, cx, cy, 27, 30, "front", expression=expression)
        dl.polygon([(38, 36), (90, 36), (92, 52), (78, 56), (50, 56), (36, 52)], fill=pal["hair"], stroke=pal["ink"], sw=2)
        dl.polygon([(30, 54), (44, 56), (40, 96), (22, 90)], fill=pal["hair"], stroke=pal["ink"], sw=2)
        dl.polygon([(84, 56), (98, 54), (106, 90), (88, 96)], fill=pal["hair"], stroke=pal["ink"], sw=2)
        dl.rect(80, 38, 14, 6, fill=pal["barrette"], stroke=pal["ink"], sw=2, r=2)
        dl.rect(78, 108, 16, 10, fill=pal["accent"], stroke=pal["ink"], sw=2, r=2)
    add_corner_ticks(dl, pal.get("accent", pal.get("piping", "#8EC0FF")), pad=8, length=12)
    return dl


def expression_svg(slug: str, expression: str) -> str:
    return expression_draw(slug, expression).to_svg()


def expression_png(slug: str, expression: str):
    return expression_draw(slug, expression).to_png()


def look_document(spec: dict, roles: dict) -> dict:
    return {
        "schema": "studio.prefab.look-example.v1",
        "lookId": spec["lookId"],
        "label": spec["label"],
        "wardrobe": spec["wardrobe"],
        "stateDescription": spec["stateDescription"],
        "placeholder": True,
        "i061Claimed": False,
        "v026Claimed": False,
        "exact3dReconstructionClaimed": False,
        "nerfOr3dgsOpened": False,
        "characterPackMutated": False,
        "roles": roles,
        "officialThreeViewRoles": ["front", "left", "right"],
        "alsoIncludes": ["back"],
    }


def catalog_document(looks: list[dict]) -> dict:
    return {
        "schema": "studio.prefab.look-catalog.v1",
        "placeholder": True,
        "i061Claimed": False,
        "v026Claimed": False,
        "exact3dReconstructionClaimed": False,
        "nerfOr3dgsOpened": False,
        "characterPackMutated": False,
        "honesty": (
            "original 2D starter three-view placeholders; not a captured likeness, "
            "not glTF, not NeRF/3DGS; I-061 and V-026 remain unclaimed"
        ),
        "officialThreeViewRoles": ["front", "left", "right"],
        "alsoIncludes": ["back"],
        "expressions": list(EXPRESSIONS),
        "looks": looks,
    }
