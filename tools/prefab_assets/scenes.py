"""Original 16:9 play / crew scene backgrounds (Increment 4.96)."""

from __future__ import annotations

import math

from PIL import Image, ImageDraw, ImageFilter

from common import COVER_H, COVER_W, lerp_color, linear_gradient, radial_gradient, svg_doc
from drawlib import DrawList, hex_rgba

SCENES = [
    {
        "id": "play-scene.vintage-study",
        "slug": "vintage-study",
        "label": "Vintage study clue room",
        "subcategory": "mysteryInterior",
        "tags": ["study", "clue", "warm", "interior"],
    },
    {
        "id": "play-scene.neon-rain-street",
        "slug": "neon-rain-street",
        "label": "Neon rain street corner",
        "subcategory": "nightExterior",
        "tags": ["neon", "rain", "street", "night"],
    },
    {
        "id": "play-scene.theater-stage",
        "slug": "theater-stage",
        "label": "Theater stage curtains",
        "subcategory": "performance",
        "tags": ["stage", "curtain", "spotlight"],
    },
    {
        "id": "play-scene.sunset-deck",
        "slug": "sunset-deck",
        "label": "Sunset sea deck",
        "subcategory": "exteriorHorizon",
        "tags": ["sunset", "deck", "sea"],
    },
    {
        "id": "play-scene.photo-studio",
        "slug": "photo-studio",
        "label": "Minimal photo studio",
        "subcategory": "production",
        "tags": ["studio", "cyclorama", "softbox"],
    },
    {
        "id": "play-scene.ancient-teahouse",
        "slug": "ancient-teahouse",
        "label": "Old-city teahouse",
        "subcategory": "periodInterior",
        "tags": ["teahouse", "lantern", "lattice"],
    },
    {
        "id": "play-scene.sci-fi-lab",
        "slug": "sci-fi-lab",
        "label": "Sci-fi lab console",
        "subcategory": "sciFiInterior",
        "tags": ["lab", "console", "cool"],
    },
    {
        "id": "play-scene.forest-camp",
        "slug": "forest-camp",
        "label": "Forest camp at night",
        "subcategory": "nightExterior",
        "tags": ["forest", "camp", "fire"],
    },
    {
        "id": "play-scene.train-cabin",
        "slug": "train-cabin",
        "label": "Vintage train cabin",
        "subcategory": "periodInterior",
        "tags": ["train", "cabin", "window"],
    },
    {
        "id": "play-scene.podcast-studio",
        "slug": "podcast-studio",
        "label": "Modern podcast studio",
        "subcategory": "production",
        "tags": ["podcast", "mic", "acoustic"],
    },
]


def _sky(img: Image.Image, c0, c1):
    layer = linear_gradient((COVER_W, COVER_H), c0, c1, vertical=True)
    return Image.alpha_composite(img, layer)


def _draw_svg_and_png(slug: str) -> tuple[str, Image.Image]:
    w, h = COVER_W, COVER_H
    dl = DrawList(w, h)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    def finish():
        # Rasterize extra lighting after vector-ish PIL work; SVG comes from DrawList plus extra rects.
        return dl.to_svg(), img

    if slug == "vintage-study":
        img = _sky(img, (42, 26, 18, 255), (18, 12, 10, 255))
        # window light
        light = radial_gradient((w, h), 520, 80, 280, (255, 214, 150, 80), (255, 214, 150, 0))
        img = Image.alpha_composite(img, light)
        d = ImageDraw.Draw(img)
        # shelves
        for x in (20, 90, 160):
            d.rectangle((x, 24, x + 62, 250), fill=(58, 36, 22, 255), outline=(20, 12, 8, 255), width=3)
            for y in range(40, 240, 36):
                d.rectangle((x + 6, y, x + 56, y + 8), fill=(120, 78, 42, 255))
                d.rectangle((x + 10, y + 10, x + 26, y + 30), fill=(90, 50, 30, 255))
                d.rectangle((x + 30, y + 10, x + 52, y + 30), fill=(70, 40, 24, 255))
        # desk
        d.polygon([(220, 230), (560, 230), (600, 300), (180, 300)], fill=(72, 44, 26, 255), outline=(20, 12, 8, 255))
        d.rectangle((250, 200, 430, 236), fill=(90, 56, 30, 255), outline=(20, 12, 8, 255), width=2)
        d.rectangle((470, 150, 500, 230), fill=(40, 28, 18, 255))
        d.ellipse((478, 132, 512, 160), fill=(232, 193, 90, 255))
        # papers + chair
        d.polygon([(260, 210), (330, 206), (336, 230), (264, 232)], fill=(236, 224, 200, 255), outline=(20, 12, 8, 255))
        d.polygon([(500, 236), (560, 250), (540, 320), (470, 300)], fill=(48, 28, 18, 255), outline=(20, 12, 8, 255))
        # window
        d.rectangle((500, 30, 620, 180), fill=(255, 220, 160, 80), outline=(232, 193, 90, 255), width=4)
        d.line((560, 30, 560, 180), fill=(232, 193, 90, 255), width=4)
        d.line((500, 105, 620, 105), fill=(232, 193, 90, 255), width=4)
        dl.rect(0, 0, w, h, fill="#2A1A12")
        dl.rect(500, 30, 120, 150, fill="#FFE0A8", opacity=0.35, stroke="#E8C15A", sw=4)
        # keep SVG as a readable layered version
        svg = _scene_svg_vintage()
        return svg, img

    # Other scenes implemented below via dedicated helpers.
    return _render_named(slug)


def _scene_svg_vintage() -> str:
    w, h = COVER_W, COVER_H
    shelves = []
    for i, x in enumerate((20, 90, 160)):
        shelves.append(f'<rect x="{x}" y="24" width="62" height="226" fill="#3A2416" stroke="#140C08" stroke-width="3"/>')
        for y in range(40, 240, 36):
            shelves.append(f'<rect x="{x+6}" y="{y}" width="50" height="8" fill="#784E2A"/>')
            shelves.append(f'<rect x="{x+10}" y="{y+10}" width="16" height="20" fill="#5A321E"/>')
            shelves.append(f'<rect x="{x+30}" y="{y+10}" width="22" height="20" fill="#462818"/>')
    body = (
        f'<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1">'
        f'<stop offset="0%" stop-color="#2A1A12"/><stop offset="100%" stop-color="#120C0A"/></linearGradient>'
        f'<radialGradient id="win" cx="82%" cy="22%" r="40%"><stop offset="0%" stop-color="#FFD696" stop-opacity="0.45"/>'
        f'<stop offset="100%" stop-color="#FFD696" stop-opacity="0"/></radialGradient></defs>'
        f'<rect width="{w}" height="{h}" fill="url(#g)"/>'
        f'<rect width="{w}" height="{h}" fill="url(#win)"/>'
        + "".join(shelves)
        + '<polygon points="220,230 560,230 600,300 180,300" fill="#482C1A" stroke="#140C08" stroke-width="3"/>'
        + '<rect x="250" y="200" width="180" height="36" fill="#5A381E" stroke="#140C08" stroke-width="2"/>'
        + '<rect x="470" y="150" width="30" height="80" fill="#281C12"/>'
        + '<ellipse cx="495" cy="146" rx="17" ry="14" fill="#E8C15A"/>'
        + '<polygon points="260,210 330,206 336,230 264,232" fill="#ECE0C8" stroke="#140C08"/>'
        + '<polygon points="500,236 560,250 540,320 470,300" fill="#301C12" stroke="#140C08"/>'
        + '<rect x="500" y="30" width="120" height="150" fill="#FFE0A0" fill-opacity="0.35" stroke="#E8C15A" stroke-width="4"/>'
        + '<path d="M560 30v150M500 105h120" stroke="#E8C15A" stroke-width="4"/>'
    )
    return svg_doc(body, w, h)


def _render_named(slug: str) -> tuple[str, Image.Image]:
    fn = {
        "vintage-study": _vintage_study,
        "neon-rain-street": _neon_rain,
        "theater-stage": _theater,
        "sunset-deck": _sunset_deck,
        "photo-studio": _photo_studio,
        "ancient-teahouse": _teahouse,
        "sci-fi-lab": _lab,
        "forest-camp": _forest,
        "train-cabin": _train,
        "podcast-studio": _podcast,
    }[slug]
    return fn()


def scene_svg(slug: str) -> str:
    return _render_named(slug)[0]


def scene_png(slug: str) -> Image.Image:
    return _render_named(slug)[1]


def _gradient_svg(c0, c1, extra_defs=""):
    return (
        f'<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1">'
        f'<stop offset="0%" stop-color="{c0}"/><stop offset="100%" stop-color="{c1}"/></linearGradient>'
        f'{extra_defs}</defs><rect width="{COVER_W}" height="{COVER_H}" fill="url(#g)"/>'
    )


def _vintage_study():
    img = Image.new("RGBA", (COVER_W, COVER_H), (0, 0, 0, 0))
    img = _sky(img, (42, 26, 18, 255), (18, 12, 10, 255))
    light = radial_gradient((COVER_W, COVER_H), 520, 80, 280, (255, 214, 150, 80), (255, 214, 150, 0))
    img = Image.alpha_composite(img, light)
    d = ImageDraw.Draw(img)
    for x in (20, 90, 160):
        d.rectangle((x, 24, x + 62, 250), fill=(58, 36, 22, 255), outline=(20, 12, 8, 255), width=3)
        for y in range(40, 240, 36):
            d.rectangle((x + 6, y, x + 56, y + 8), fill=(120, 78, 42, 255))
            d.rectangle((x + 10, y + 10, x + 26, y + 30), fill=(90, 50, 30, 255))
            d.rectangle((x + 30, y + 10, x + 52, y + 30), fill=(70, 40, 24, 255))
    d.polygon([(220, 230), (560, 230), (600, 300), (180, 300)], fill=(72, 44, 26, 255), outline=(20, 12, 8, 255))
    d.rectangle((250, 200, 430, 236), fill=(90, 56, 30, 255), outline=(20, 12, 8, 255), width=2)
    d.rectangle((470, 150, 500, 230), fill=(40, 28, 18, 255))
    d.ellipse((478, 132, 512, 160), fill=(232, 193, 90, 255))
    d.polygon([(260, 210), (330, 206), (336, 230), (264, 232)], fill=(236, 224, 200, 255), outline=(20, 12, 8, 255))
    d.polygon([(500, 236), (560, 250), (540, 320), (470, 300)], fill=(48, 28, 18, 255), outline=(20, 12, 8, 255))
    d.rectangle((500, 30, 620, 180), fill=(255, 220, 160, 70), outline=(232, 193, 90, 255), width=4)
    d.line((560, 30, 560, 180), fill=(232, 193, 90, 255), width=4)
    d.line((500, 105, 620, 105), fill=(232, 193, 90, 255), width=4)
    return _scene_svg_vintage(), img


def _neon_rain():
    w, h = COVER_W, COVER_H
    img = _sky(Image.new("RGBA", (w, h), (0, 0, 0, 0)), (10, 12, 28, 255), (8, 8, 16, 255))
    d0 = ImageDraw.Draw(img)
    d0.rectangle((0, 70, 170, 220), fill=(18, 20, 38, 255))
    d0.rectangle((170, 50, 310, 220), fill=(14, 16, 32, 255))
    d0.rectangle((310, 80, 450, 220), fill=(16, 18, 36, 255))
    d0.rectangle((450, 60, 620, 220), fill=(12, 14, 30, 255))
    for x, yw in ((30, 110), (70, 150), (210, 90), (250, 140), (340, 120), (500, 100), (540, 150)):
        d0.rectangle((x, yw, x + 22, yw + 28), fill=(40, 50, 80, 80))
    # wet street
    street = linear_gradient((w, 140), (18, 16, 32, 255), (12, 20, 40, 255), vertical=True)
    img.paste(street, (0, 220), street)
    neon = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    nd = ImageDraw.Draw(neon)
    nd.rectangle((40, 40, 160, 90), fill=(46, 196, 182, 220))
    nd.rectangle((200, 30, 280, 110), fill=(226, 70, 130, 220))
    nd.rectangle((320, 50, 420, 95), fill=(142, 192, 255, 220))
    nd.rectangle((480, 36, 580, 100), fill=(232, 193, 90, 200))
    glow = neon.filter(ImageFilter.GaussianBlur(16))
    img = Image.alpha_composite(img, glow)
    img = Image.alpha_composite(img, neon)
    # reflections (flipped, blurred)
    band = neon.crop((0, 30, w, 120)).transpose(Image.FLIP_TOP_BOTTOM).filter(ImageFilter.GaussianBlur(8))
    band.putalpha(90)
    img.paste(band, (0, 250), band)
    d = ImageDraw.Draw(img)
    # rain
    for i in range(40):
        x = 12 + i * 16
        y = 8 + (i * 13) % 180
        d.line((x, y, x + 4, y + 26), fill=(200, 220, 255, 90), width=1)
    # lamp
    d.rectangle((600, 80, 608, 230), fill=(80, 80, 90, 255))
    d.polygon([(590, 80), (618, 80), (624, 110), (584, 110)], fill=(255, 220, 140, 255))
    svg = (
        _gradient_svg("#0A0C1C", "#080810")
        + '<rect x="0" y="70" width="170" height="150" fill="#121426"/>'
        + '<rect x="170" y="50" width="140" height="170" fill="#0E1020"/>'
        + '<rect x="310" y="80" width="140" height="140" fill="#101224"/>'
        + '<rect x="450" y="60" width="170" height="160" fill="#0C0E1E"/>'
        + '<rect x="0" y="220" width="640" height="140" fill="#0C1428"/>'
        + '<rect x="40" y="40" width="120" height="50" fill="#2EC4B6"/>'
        + '<rect x="200" y="30" width="80" height="80" fill="#E24682"/>'
        + '<rect x="320" y="50" width="100" height="45" fill="#8EC0FF"/>'
        + '<rect x="480" y="36" width="100" height="64" fill="#E8C15A"/>'
        + '<rect x="40" y="250" width="120" height="30" fill="#2EC4B6" fill-opacity="0.25"/>'
        + '<rect x="200" y="255" width="80" height="28" fill="#E24682" fill-opacity="0.25"/>'
        + '<rect x="320" y="260" width="100" height="24" fill="#8EC0FF" fill-opacity="0.25"/>'
        + '<rect x="480" y="258" width="100" height="26" fill="#E8C15A" fill-opacity="0.2"/>'
        + '<rect x="600" y="80" width="8" height="150" fill="#50505A"/>'
        + '<polygon points="590,80 618,80 624,110 584,110" fill="#FFDC8C"/>'
        + "".join(f'<path d="M{12+i*16} {8+(i*13)%180}l4 26" stroke="#C8DCFF" stroke-opacity="0.4" stroke-width="1"/>' for i in range(40))
    )
    return svg_doc(svg, w, h), img


def _theater():
    w, h = COVER_W, COVER_H
    img = _sky(Image.new("RGBA", (w, h), (0, 0, 0, 0)), (40, 8, 12, 255), (16, 6, 8, 255))
    cone = radial_gradient((w, h), 320, 40, 260, (255, 236, 180, 110), (255, 236, 180, 0))
    img = Image.alpha_composite(img, cone)
    d = ImageDraw.Draw(img)
    # stage floor
    d.polygon([(40, 250), (600, 250), (640, 360), (0, 360)], fill=(90, 50, 30, 255), outline=(20, 10, 8, 255))
    for i in range(12):
        x0 = 40 + i * 50
        d.polygon([(x0, 250), (x0 + 24, 250), (x0 + 8, 360), (x0 - 16, 360)], fill=(70, 38, 22, 180))
    # curtains
    for x, fold in ((0, 1), (500, -1)):
        d.rectangle((x, 0, x + 140, 300), fill=(140, 24, 36, 255), outline=(60, 8, 16, 255), width=3)
        for i in range(7):
            fx = x + 10 + i * 18
            d.ellipse((fx, 0, fx + 20, 300), outline=(100, 16, 28, 255), width=3)
    d.rectangle((140, 0, 500, 28), fill=(90, 16, 24, 255))
    # footlights
    for i in range(8):
        x = 80 + i * 64
        d.ellipse((x, 242, x + 28, 266), fill=(255, 220, 140, 255))
    svg = (
        _gradient_svg("#28080C", "#100608")
        + '<polygon points="40,250 600,250 640,360 0,360" fill="#5A321E" stroke="#140A08"/>'
        + '<rect x="0" y="0" width="140" height="300" fill="#8C1824" stroke="#3C0810" stroke-width="3"/>'
        + '<rect x="500" y="0" width="140" height="300" fill="#8C1824" stroke="#3C0810" stroke-width="3"/>'
        + '<rect x="140" y="0" width="360" height="28" fill="#5A1018"/>'
        + '<ellipse cx="320" cy="80" rx="180" ry="90" fill="#FFECB4" fill-opacity="0.25"/>'
        + "".join(f'<ellipse cx="{94+i*64}" cy="254" rx="14" ry="12" fill="#FFDC8C"/>' for i in range(8))
    )
    return svg_doc(svg, w, h), img


def _sunset_deck():
    w, h = COVER_W, COVER_H
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(h):
        t = y / (h - 1)
        if t < 0.55:
            col = lerp_color((255, 146, 90, 255), (255, 196, 120, 255), t / 0.55)
        else:
            col = lerp_color((255, 196, 120, 255), (36, 64, 96, 255), (t - 0.55) / 0.45)
        for x in range(w):
            px[x, y] = col
    d = ImageDraw.Draw(img)
    d.ellipse((260, 96, 380, 216), fill=(255, 230, 160, 255))
    # water shimmer already in lower gradient; add horizon line and railing
    d.rectangle((0, 198, w, 202), fill=(255, 220, 180, 180))
    for i in range(16):
        y = 230 + i * 8
        shade = 90 + i * 4
        d.rectangle((0, y, w, y + 7), fill=(120, 70, 40, 255) if i % 2 == 0 else (90, 52, 30, 255))
    d.rectangle((0, 210, w, 218), fill=(220, 220, 230, 255))
    for x in range(20, w, 48):
        d.rectangle((x, 200, x + 6, 230), fill=(220, 220, 230, 255))
    d.polygon([(480, 220), (560, 180), (600, 220)], fill=(60, 40, 40, 180))
    svg = (
        _gradient_svg("#FF925A", "#244060")
        + '<ellipse cx="320" cy="156" rx="60" ry="60" fill="#FFE6A0"/>'
        + '<rect x="0" y="198" width="640" height="4" fill="#FFDCB4" fill-opacity="0.7"/>'
        + "".join(
            f'<rect x="0" y="{230+i*8}" width="640" height="7" fill="{"#784628" if i%2==0 else "#5A341E"}"/>'
            for i in range(16)
        )
        + '<rect x="0" y="210" width="640" height="8" fill="#DCDCE6"/>'
        + "".join(f'<rect x="{20+i*48}" y="200" width="6" height="30" fill="#DCDCE6"/>' for i in range(13))
        + '<polygon points="480,220 560,180 600,220" fill="#3C2828" fill-opacity="0.7"/>'
    )
    return svg_doc(svg, w, h), img


def _photo_studio():
    w, h = COVER_W, COVER_H
    img = _sky(Image.new("RGBA", (w, h), (0, 0, 0, 0)), (228, 230, 236, 255), (160, 166, 180, 255))
    # cyclorama curve
    d = ImageDraw.Draw(img)
    d.pieslice((-80, 80, w + 80, h + 220), 180, 360, fill=(210, 214, 222, 255))
    soft = radial_gradient((w, h), 200, 80, 220, (255, 255, 255, 120), (255, 255, 255, 0))
    img = Image.alpha_composite(img, soft)
    d = ImageDraw.Draw(img)
    # stands + softboxes
    d.rectangle((70, 80, 78, 280), fill=(40, 44, 52, 255))
    d.polygon([(40, 70), (110, 70), (100, 130), (50, 130)], fill=(250, 250, 252, 255), outline=(40, 44, 52, 255), width=3)
    d.rectangle((560, 90, 568, 280), fill=(40, 44, 52, 255))
    d.polygon([(530, 80), (600, 80), (590, 140), (540, 140)], fill=(250, 250, 252, 255), outline=(40, 44, 52, 255), width=3)
    d.ellipse((300, 300, 360, 330), fill=(140, 148, 164, 90))
    svg = (
        _gradient_svg("#E4E6EC", "#A0A6B4")
        + '<ellipse cx="320" cy="280" rx="400" ry="180" fill="#D2D6DE"/>'
        + '<rect x="70" y="80" width="8" height="200" fill="#282C34"/>'
        + '<polygon points="40,70 110,70 100,130 50,130" fill="#FAFAFC" stroke="#282C34" stroke-width="3"/>'
        + '<rect x="560" y="90" width="8" height="190" fill="#282C34"/>'
        + '<polygon points="530,80 600,80 590,140 540,140" fill="#FAFAFC" stroke="#282C34" stroke-width="3"/>'
    )
    return svg_doc(svg, w, h), img


def _teahouse():
    w, h = COVER_W, COVER_H
    img = _sky(Image.new("RGBA", (w, h), (0, 0, 0, 0)), (60, 32, 24, 255), (24, 14, 12, 255))
    d = ImageDraw.Draw(img)
    # lattice window
    d.rectangle((40, 40, 260, 220), fill=(40, 24, 18, 255), outline=(200, 160, 90, 255), width=5)
    for i in range(6):
        d.line((40, 40 + i * 30, 260, 40 + i * 30), fill=(200, 160, 90, 255), width=3)
        d.line((40 + i * 36, 40, 40 + i * 36, 220), fill=(200, 160, 90, 255), width=3)
    # warm courtyard through window
    courtyard = radial_gradient((w, h), 150, 120, 160, (255, 180, 100, 70), (255, 180, 100, 0))
    img = Image.alpha_composite(img, courtyard)
    d = ImageDraw.Draw(img)
    # lanterns
    for x, y in ((320, 40), (400, 50), (480, 40), (560, 55)):
        d.rectangle((x + 18, y, x + 22, y + 16), fill=(80, 40, 20, 255))
        d.rounded_rectangle((x, y + 16, x + 40, y + 70), radius=8, fill=(220, 80, 50, 255), outline=(80, 30, 20, 255), width=2)
        d.ellipse((x + 8, y + 28, x + 32, y + 44), fill=(255, 210, 120, 180))
    # table + steam
    d.polygon([(280, 250), (560, 250), (600, 320), (240, 320)], fill=(90, 48, 28, 255), outline=(30, 16, 10, 255))
    d.ellipse((380, 230, 460, 260), fill=(230, 220, 200, 255), outline=(30, 16, 10, 255), width=2)
    d.arc((400, 200, 430, 240), 200, 340, fill=(240, 240, 240, 160), width=3)
    d.arc((420, 190, 450, 230), 200, 340, fill=(240, 240, 240, 120), width=3)
    svg = (
        _gradient_svg("#3C2018", "#180E0C")
        + '<rect x="40" y="40" width="220" height="180" fill="#281812" stroke="#C8A05A" stroke-width="5"/>'
        + "".join(f'<path d="M40 {40+i*30}h220M{40+i*36} 40v180" stroke="#C8A05A" stroke-width="3"/>' for i in range(6))
        + "".join(
            f'<rect x="{x+18}" y="{y}" width="4" height="16" fill="#502814"/>'
            f'<rect x="{x}" y="{y+16}" width="40" height="54" rx="8" fill="#DC5032" stroke="#501E14"/>'
            f'<ellipse cx="{x+20}" cy="{y+36}" rx="12" ry="8" fill="#FFD278" fill-opacity="0.7"/>'
            for x, y in ((320, 40), (400, 50), (480, 40), (560, 55))
        )
        + '<polygon points="280,250 560,250 600,320 240,320" fill="#5A301C" stroke="#1E100A"/>'
        + '<ellipse cx="420" cy="245" rx="40" ry="15" fill="#E6DCC8" stroke="#1E100A"/>'
    )
    return svg_doc(svg, w, h), img


def _lab():
    w, h = COVER_W, COVER_H
    img = _sky(Image.new("RGBA", (w, h), (0, 0, 0, 0)), (8, 16, 28, 255), (6, 10, 18, 255))
    glow = radial_gradient((w, h), 320, 220, 300, (46, 196, 182, 50), (46, 196, 182, 0))
    img = Image.alpha_composite(img, glow)
    d = ImageDraw.Draw(img)
    # floor grid in perspective
    for i in range(10):
        y = 220 + i * 14
        d.line((0, y, w, y), fill=(46, 196, 182, 40), width=1)
    for i in range(-4, 12):
        d.line((320 + i * 40, 220, 320 + i * 70, h), fill=(46, 196, 182, 40), width=1)
    # console
    d.polygon([(80, 200), (560, 200), (620, 300), (40, 300)], fill=(22, 36, 48, 255), outline=(46, 196, 182, 255), width=3)
    for i, col in enumerate(((46, 196, 182), (142, 192, 255), (232, 193, 90), (226, 70, 130))):
        x = 120 + i * 110
        d.rounded_rectangle((x, 150, x + 90, 200), radius=6, fill=(10, 18, 28, 255), outline=col + (255,), width=3)
        d.rectangle((x + 10, 160, x + 80, 190), fill=col + (180,))
    # ceiling lights
    for x in (120, 260, 400, 540):
        d.rectangle((x, 10, x + 60, 22), fill=(180, 230, 255, 200))
        beam = radial_gradient((w, h), x + 30, 30, 90, (180, 230, 255, 40), (180, 230, 255, 0))
        img = Image.alpha_composite(img, beam)
    svg = (
        _gradient_svg("#08101C", "#060A12")
        + "".join(f'<path d="M0 {220+i*14}h640" stroke="#2EC4B6" stroke-opacity="0.25"/>' for i in range(10))
        + '<polygon points="80,200 560,200 620,300 40,300" fill="#162430" stroke="#2EC4B6" stroke-width="3"/>'
        + "".join(
            f'<rect x="{120+i*110}" y="150" width="90" height="50" rx="6" fill="#0A121C" stroke="{c}" stroke-width="3"/>'
            f'<rect x="{130+i*110}" y="160" width="70" height="30" fill="{c}" fill-opacity="0.7"/>'
            for i, c in enumerate(("#2EC4B6", "#8EC0FF", "#E8C15A", "#E24682"))
        )
        + "".join(f'<rect x="{x}" y="10" width="60" height="12" fill="#B4E6FF"/>' for x in (120, 260, 400, 540))
    )
    return svg_doc(svg, w, h), img


def _forest():
    w, h = COVER_W, COVER_H
    img = _sky(Image.new("RGBA", (w, h), (0, 0, 0, 0)), (10, 16, 32, 255), (6, 10, 16, 255))
    d = ImageDraw.Draw(img)
    # stars
    for i in range(40):
        x = (i * 47 + 13) % w
        y = (i * 19 + 8) % 150
        d.ellipse((x, y, x + 2, y + 2), fill=(240, 240, 255, 200))
    # trees
    for x, ht, shade in ((20, 280, 16), (80, 240, 22), (150, 300, 14), (430, 260, 18), (520, 300, 12), (580, 240, 20)):
        d.polygon([(x, 320), (x + 40, 320), (x + 20, 320 - ht)], fill=(shade, shade + 10, shade, 255))
        d.rectangle((x + 16, 300, x + 24, 340), fill=(20, 14, 10, 255))
    # tent + fire
    d.polygon([(220, 260), (320, 180), (420, 260)], fill=(40, 28, 20, 255), outline=(20, 12, 8, 255), width=3)
    d.polygon([(240, 260), (320, 200), (400, 260)], fill=(60, 40, 28, 255))
    fire = radial_gradient((w, h), 320, 280, 80, (255, 160, 60, 180), (255, 80, 0, 0))
    img = Image.alpha_composite(img, fire)
    d = ImageDraw.Draw(img)
    d.polygon([(300, 300), (320, 250), (340, 300)], fill=(255, 180, 80, 255))
    d.polygon([(308, 300), (320, 260), (332, 300)], fill=(255, 230, 140, 255))
    svg = (
        _gradient_svg("#0A1020", "#060A10")
        + "".join(
            f'<circle cx="{(i*47+13)%640}" cy="{(i*19+8)%150}" r="1.2" fill="#F0F0FF"/>'
            for i in range(40)
        )
        + "".join(
            f'<polygon points="{x},320 {x+40},320 {x+20},{320-ht}" fill="rgb({shade},{shade+10},{shade})"/>'
            f'<rect x="{x+16}" y="300" width="8" height="40" fill="#140E0A"/>'
            for x, ht, shade in ((20, 280, 16), (80, 240, 22), (150, 300, 14), (430, 260, 18), (520, 300, 12), (580, 240, 20))
        )
        + '<polygon points="220,260 320,180 420,260" fill="#281C14" stroke="#140C08" stroke-width="3"/>'
        + '<polygon points="240,260 320,200 400,260" fill="#3C281C"/>'
        + '<polygon points="300,300 320,250 340,300" fill="#FFB450"/>'
        + '<polygon points="308,300 320,260 332,300" fill="#FFE68C"/>'
        + '<ellipse cx="320" cy="290" rx="50" ry="20" fill="#FFA03C" fill-opacity="0.35"/>'
    )
    return svg_doc(svg, w, h), img


def _train():
    w, h = COVER_W, COVER_H
    img = _sky(Image.new("RGBA", (w, h), (0, 0, 0, 0)), (48, 30, 22, 255), (24, 16, 14, 255))
    d = ImageDraw.Draw(img)
    # wood paneling
    for x in range(0, w, 40):
        d.rectangle((x, 0, x + 38, h), fill=(70, 42, 28, 255), outline=(40, 22, 16, 255), width=2)
    # window with moving landscape
    d.rounded_rectangle((60, 40, 300, 200), radius=8, fill=(30, 40, 50, 255), outline=(200, 170, 110, 255), width=6)
    d.rectangle((70, 50, 290, 130), fill=(90, 140, 170, 255))
    d.rectangle((70, 130, 290, 190), fill=(40, 70, 50, 255))
    d.polygon([(80, 130), (120, 80), (160, 130)], fill=(50, 70, 60, 255))
    d.polygon(([(170, 130), (220, 70), (270, 130)]), fill=(40, 60, 50, 255))
    # seats + lamp + rack
    d.polygon([(340, 220), (560, 220), (600, 300), (320, 300)], fill=(90, 40, 36, 255), outline=(30, 16, 12, 255), width=3)
    d.rectangle((360, 160, 540, 230), fill=(110, 50, 44, 255), outline=(30, 16, 12, 255), width=3)
    d.rectangle((80, 16, 560, 36), fill=(50, 30, 22, 255))
    d.rectangle((400, 36, 430, 80), fill=(40, 24, 18, 255))
    d.ellipse((392, 76, 438, 110), fill=(255, 210, 130, 255))
    lamp = radial_gradient((w, h), 415, 100, 140, (255, 210, 130, 60), (255, 210, 130, 0))
    img = Image.alpha_composite(img, lamp)
    svg = (
        _gradient_svg("#301E16", "#18100E")
        + "".join(f'<rect x="{x}" y="0" width="38" height="360" fill="#462A1C" stroke="#281610" stroke-width="2"/>' for x in range(0, 640, 40))
        + '<rect x="60" y="40" width="240" height="160" rx="8" fill="#1E2832" stroke="#C8AA6E" stroke-width="6"/>'
        + '<rect x="70" y="50" width="220" height="80" fill="#5A8CAA"/>'
        + '<rect x="70" y="130" width="220" height="60" fill="#284632"/>'
        + '<polygon points="80,130 120,80 160,130" fill="#32463C"/>'
        + '<polygon points="170,130 220,70 270,130" fill="#283C32"/>'
        + '<polygon points="340,220 560,220 600,300 320,300" fill="#5A2824" stroke="#1E100C" stroke-width="3"/>'
        + '<rect x="360" y="160" width="180" height="70" fill="#6E322C" stroke="#1E100C" stroke-width="3"/>'
        + '<rect x="80" y="16" width="480" height="20" fill="#321E16"/>'
        + '<rect x="400" y="36" width="30" height="44" fill="#281812"/>'
        + '<ellipse cx="415" cy="93" rx="23" ry="17" fill="#FFD282"/>'
    )
    return svg_doc(svg, w, h), img


def _podcast():
    w, h = COVER_W, COVER_H
    img = _sky(Image.new("RGBA", (w, h), (0, 0, 0, 0)), (18, 20, 32, 255), (10, 12, 20, 255))
    d = ImageDraw.Draw(img)
    # acoustic foam
    for y in range(20, 200, 28):
        for x in range(20, 200, 28):
            d.polygon([(x, y + 20), (x + 12, y), (x + 24, y + 20)], fill=(36, 40, 58, 255), outline=(20, 22, 32, 255))
    d.rectangle((0, 210, w, h), fill=(28, 30, 42, 255))
    # desk
    d.polygon([(80, 250), (560, 250), (600, 320), (40, 320)], fill=(40, 44, 58, 255), outline=(20, 22, 32, 255), width=3)
    # LED bar
    d.rectangle((200, 30, 440, 48), fill=(20, 22, 32, 255), outline=(80, 90, 110, 255), width=2)
    d.rectangle((208, 36, 432, 44), fill=(80, 180, 255, 255))
    glow = radial_gradient((w, h), 320, 40, 180, (80, 180, 255, 50), (80, 180, 255, 0))
    img = Image.alpha_composite(img, glow)
    d = ImageDraw.Draw(img)
    # two mics
    for x in (230, 390):
        d.rectangle((x + 18, 140, x + 24, 250), fill=(180, 184, 196, 255))
        d.rounded_rectangle((x, 100, x + 42, 160), radius=16, fill=(50, 54, 66, 255), outline=(200, 204, 214, 255), width=3)
        d.ellipse((x + 8, 110, x + 34, 148), fill=(30, 32, 40, 255))
    svg = (
        _gradient_svg("#121420", "#0A0C14")
        + "".join(
            f'<polygon points="{x},{y+20} {x+12},{y} {x+24},{y+20}" fill="#24283A" stroke="#141620"/>'
            for y in range(20, 200, 28)
            for x in range(20, 200, 28)
        )
        + '<rect x="0" y="210" width="640" height="150" fill="#1C1E2A"/>'
        + '<polygon points="80,250 560,250 600,320 40,320" fill="#282C3A" stroke="#141620" stroke-width="3"/>'
        + '<rect x="200" y="30" width="240" height="18" fill="#141620" stroke="#505A6E" stroke-width="2"/>'
        + '<rect x="208" y="36" width="224" height="8" fill="#50B4FF"/>'
        + "".join(
            f'<rect x="{x+18}" y="140" width="6" height="110" fill="#B4B8C4"/>'
            f'<rect x="{x}" y="100" width="42" height="60" rx="16" fill="#323642" stroke="#C8CCD6" stroke-width="3"/>'
            f'<ellipse cx="{x+21}" cy="129" rx="13" ry="19" fill="#1E2028"/>'
            for x in (230, 390)
        )
    )
    return svg_doc(svg, w, h), img
