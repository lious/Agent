"""12 original 16:9 play / edit template covers with layered composition."""

from __future__ import annotations

import math

from PIL import Image, ImageDraw, ImageFilter

from common import COVER_H, COVER_W, apply_shadow, linear_gradient, radial_gradient, svg_doc

COVERS = [
    ("play-cover.crew-call-sheet", "crew", "Crew call-sheet cover", "crewDirector", "crewCall", ["crew", "slate", "start"]),
    ("play-cover.mystery-script", "mystery", "Mystery script cover", "mysteryGm", "mysteryCase", ["mystery", "case", "clue"]),
    ("play-cover.story-template", "story", "Story template cover", "crewDirector", "livePlay", ["story", "acts", "play"]),
    ("play-cover.vlog-diary", "vlog", "Vlog diary cover", "creator", "vlogDiary", ["vlog", "diary", "daily"]),
    ("play-cover.travel-feature", "travel", "Travel feature cover", "creator", "travelFeature", ["travel", "journey", "horizon"]),
    ("play-cover.product-launch", "product", "Product launch cover", "creator", "productLaunch", ["product", "launch", "stage"]),
    ("play-cover.tutorial", "tutorial", "Tutorial lesson cover", "educator", "tutorial", ["tutorial", "steps", "lesson"]),
    ("play-cover.music-beat", "music", "Music beat cover", "creator", "musicBeat", ["music", "beat", "rhythm"]),
    ("play-cover.food-review", "food", "Food review cover", "creator", "foodReview", ["food", "review", "table"]),
    ("play-cover.interview-duo", "interview", "Interview duo cover", "creator", "interviewDuo", ["interview", "duo", "talk"]),
    ("play-cover.short-drama", "drama", "Short drama cover", "crewDirector", "shortDrama", ["drama", "shots", "story"]),
    ("play-cover.year-review", "year", "Year review cover", "creator", "yearReview", ["year", "review", "timeline"]),
]


def _svg_bg(w, h, c0, c1, grid=True, orb=""):
    gid = "cg"
    body = (
        f'<defs>'
        f'<linearGradient id="{gid}" x1="0" y1="0" x2="1" y2="1">'
        f'<stop offset="0%" stop-color="{c0}"/>'
        f'<stop offset="100%" stop-color="{c1}"/>'
        f'</linearGradient>'
        f'<radialGradient id="orb" cx="78%" cy="28%" r="40%">'
        f'<stop offset="0%" stop-color="#FFFFFF" stop-opacity="0.18"/>'
        f'<stop offset="100%" stop-color="#FFFFFF" stop-opacity="0"/>'
        f'</radialGradient>'
        f'</defs>'
        f'<rect width="{w}" height="{h}" fill="url(#{gid})"/>'
        f'<rect width="{w}" height="{h}" fill="url(#orb)"/>'
    )
    if grid:
        lines = []
        for x in range(40, w, 40):
            lines.append(f'<path d="M{x} 0v{h}" stroke="#F4F6FA" stroke-opacity="0.06" stroke-width="1"/>')
        for y in range(40, h, 40):
            lines.append(f'<path d="M0 {y}h{w}" stroke="#F4F6FA" stroke-opacity="0.06" stroke-width="1"/>')
        body += "".join(lines)
    body += orb
    return body


def play_cover_svg(kind: str) -> str:
    w, h = COVER_W, COVER_H
    frame = f'<rect x="24" y="24" width="{w-48}" height="{h-48}" rx="22" fill="#1B1E28" fill-opacity="0.55" stroke="#4A5163" stroke-width="2"/>'
    if kind == "crew":
        bars = "".join(
            f'<rect x="80" y="{90 + i * 36}" width="{340 - i * 40}" height="16" rx="4" fill="#C8CEDA" fill-opacity="0.9"/>'
            for i in range(5)
        )
        body = (
            _svg_bg(w, h, "#141821", "#1B2A44")
            + frame
            + '<rect x="48" y="48" width="14" height="264" fill="#8EC0FF"/>'
            + bars
            + '<circle cx="540" cy="110" r="36" fill="#8EC0FF"/>'
            + '<rect x="520" y="156" width="40" height="96" rx="14" fill="#8EC0FF"/>'
            + '<rect x="80" y="64" width="120" height="10" rx="3" fill="#E8C15A"/>'
        )
    elif kind == "mystery":
        body = (
            _svg_bg(w, h, "#16141C", "#2A2210")
            + frame
            + '<rect x="200" y="80" width="240" height="170" rx="10" fill="#242833" stroke="#E8C15A" stroke-width="4"/>'
            + '<path d="M200 108h240" stroke="#E8C15A" stroke-width="4"/>'
            + '<circle cx="320" cy="168" r="28" fill="none" stroke="#E8C15A" stroke-width="8"/>'
            + '<path d="M338 190l28 36" stroke="#E8C15A" stroke-width="10" stroke-linecap="round"/>'
            + '<rect x="80" y="80" width="8" height="170" fill="#E8C15A" fill-opacity="0.4"/>'
        )
    elif kind == "story":
        body = (
            _svg_bg(w, h, "#12141A", "#1A2A24")
            + frame
            + '<rect x="80" y="160" width="140" height="120" rx="12" fill="#8ED9A4"/>'
            + '<rect x="250" y="100" width="140" height="180" rx="12" fill="#8EC0FF"/>'
            + '<rect x="420" y="180" width="140" height="100" rx="12" fill="#E8C15A"/>'
            + '<rect x="80" y="64" width="200" height="10" rx="3" fill="#C8CEDA"/>'
        )
    elif kind == "vlog":
        body = (
            _svg_bg(w, h, "#1A1714", "#3A2A22")
            + frame
            + '<rect x="70" y="80" width="220" height="200" rx="18" fill="#F3E6C8" transform="rotate(-6 180 180)"/>'
            + '<rect x="300" y="90" width="240" height="180" rx="16" fill="#242833" stroke="#FF9A94" stroke-width="4"/>'
            + '<circle cx="420" cy="180" r="36" fill="#FF9A94"/>'
            + '<rect x="90" y="120" width="150" height="12" rx="3" fill="#C0562A"/>'
            + '<rect x="90" y="148" width="110" height="10" rx="3" fill="#8A6040"/>'
        )
    elif kind == "travel":
        body = (
            _svg_bg(w, h, "#0E1C2A", "#C48A3A", grid=False)
            + '<path d="M0 230C120 180 240 260 360 200 480 150 560 220 640 180V360H0z" fill="#1B3A2A"/>'
            + '<circle cx="520" cy="90" r="44" fill="#E8C15A"/>'
            + frame
            + '<path d="M120 250l40-70 40 70z" fill="#8ED9A4"/>'
            + '<rect x="80" y="64" width="180" height="10" rx="3" fill="#F4F6FA"/>'
        )
    elif kind == "product":
        body = (
            _svg_bg(w, h, "#101218", "#202838")
            + frame
            + '<rect x="200" y="90" width="240" height="180" rx="24" fill="#242833" stroke="#8EC0FF" stroke-width="4"/>'
            + '<rect x="240" y="130" width="160" height="100" rx="12" fill="#8EC0FF"/>'
            + '<circle cx="320" cy="180" r="24" fill="#F4F6FA"/>'
            + '<rect x="80" y="64" width="80" height="10" rx="3" fill="#E8C15A"/>'
        )
    elif kind == "tutorial":
        steps = "".join(
            f'<circle cx="{140 + i * 120}" cy="180" r="28" fill="#8EC0FF"/>'
            f'<rect x="{128 + i * 120}" y="230" width="24" height="10" rx="3" fill="#C8CEDA"/>'
            for i in range(4)
        )
        connectors = "".join(
            f'<path d="M{168 + i * 120} 180h80" stroke="#4A5163" stroke-width="6"/>'
            for i in range(3)
        )
        body = _svg_bg(w, h, "#12141A", "#182030") + frame + connectors + steps
    elif kind == "music":
        bars = "".join(
            f'<rect x="{90 + i * 36}" y="{200 - hgt}" width="22" height="{hgt}" rx="6" fill="{color}"/>'
            for i, (hgt, color) in enumerate([
                (80, "#8ED9A4"), (140, "#8EC0FF"), (100, "#E8C15A"), (180, "#8EC0FF"),
                (90, "#FF9A94"), (150, "#8ED9A4"), (70, "#8EC0FF"), (160, "#E8C15A"),
                (110, "#8EC0FF"), (130, "#8ED9A4"),
            ])
        )
        body = _svg_bg(w, h, "#140E1C", "#24102A") + frame + bars
    elif kind == "food":
        body = (
            _svg_bg(w, h, "#2A1A12", "#4A2A18")
            + frame
            + '<ellipse cx="320" cy="200" rx="150" ry="70" fill="#3A2418"/>'
            + '<circle cx="320" cy="170" r="70" fill="#E8C15A"/>'
            + '<circle cx="320" cy="170" r="44" fill="#C0562A"/>'
            + '<rect x="290" y="86" width="60" height="16" rx="6" fill="#8ED9A4"/>'
        )
    elif kind == "interview":
        body = (
            _svg_bg(w, h, "#12141A", "#1C2430")
            + frame
            + '<circle cx="230" cy="140" r="50" fill="#8EC0FF"/>'
            + '<rect x="190" y="196" width="80" height="90" rx="20" fill="#8EC0FF"/>'
            + '<circle cx="410" cy="140" r="50" fill="#E8C15A"/>'
            + '<rect x="370" y="196" width="80" height="90" rx="20" fill="#E8C15A"/>'
            + '<rect x="300" y="230" width="40" height="10" rx="3" fill="#C8CEDA"/>'
        )
    elif kind == "drama":
        frames = "".join(
            f'<rect x="{70 + i * 180}" y="90" width="160" height="180" rx="10" fill="#242833" stroke="#8EC0FF" stroke-width="3"/>'
            f'<rect x="{90 + i * 180}" y="114" width="120" height="80" fill="{["#8ED9A4","#E8C15A","#FF9A94"][i]}"/>'
            for i in range(3)
        )
        body = _svg_bg(w, h, "#101218", "#201018") + frame + frames
    elif kind == "year":
        ticks = "".join(
            f'<circle cx="{100 + i * 70}" cy="180" r="10" fill="#E8C15A"/>'
            for i in range(7)
        )
        body = (
            _svg_bg(w, h, "#12141A", "#1A2030")
            + frame
            + '<path d="M80 180h480" stroke="#8EC0FF" stroke-width="8" stroke-linecap="round"/>'
            + ticks
            + '<rect x="80" y="80" width="200" height="10" rx="3" fill="#C8CEDA"/>'
            + '<path d="M100 180 L240 120 L380 200 L520 90" fill="none" stroke="#8ED9A4" stroke-width="6"/>'
        )
    else:
        raise ValueError(kind)
    return svg_doc(body, w, h)


def play_cover_png(kind: str) -> Image.Image:
    w, h = COVER_W, COVER_H
    palettes = {
        "crew": ((20, 24, 33, 255), (27, 42, 68, 255)),
        "mystery": ((22, 20, 28, 255), (42, 34, 16, 255)),
        "story": ((18, 20, 26, 255), (26, 42, 36, 255)),
        "vlog": ((26, 23, 20, 255), (58, 42, 34, 255)),
        "travel": ((14, 28, 42, 255), (196, 138, 58, 255)),
        "product": ((16, 18, 24, 255), (32, 40, 56, 255)),
        "tutorial": ((18, 20, 26, 255), (24, 32, 48, 255)),
        "music": ((20, 14, 28, 255), (36, 16, 42, 255)),
        "food": ((42, 26, 18, 255), (74, 42, 24, 255)),
        "interview": ((18, 20, 26, 255), (28, 36, 48, 255)),
        "drama": ((16, 18, 24, 255), (32, 16, 24, 255)),
        "year": ((18, 20, 26, 255), (26, 32, 48, 255)),
    }
    c0, c1 = palettes[kind]
    img = linear_gradient((w, h), c0, c1, vertical=False)
    # glow orb
    orb = radial_gradient((w, h), int(w * 0.78), int(h * 0.28), 220, (255, 255, 255, 40), (255, 255, 255, 0))
    img = Image.alpha_composite(img, orb)
    d = ImageDraw.Draw(img)
    # grid
    if kind != "travel":
        for x in range(40, w, 40):
            d.line((x, 0, x, h), fill=(244, 246, 250, 16))
        for y in range(40, h, 40):
            d.line((0, y, w, y), fill=(244, 246, 250, 16))
    d.rounded_rectangle((24, 24, w - 24, h - 24), 22, outline=(74, 81, 99, 255), width=2)
    paper = (244, 246, 250, 255)
    accent = (142, 192, 255, 255)
    gold = (232, 193, 90, 255)
    ok = (142, 217, 164, 255)
    coral = (255, 154, 148, 255)
    hair = (200, 206, 218, 255)
    raised = (36, 40, 51, 255)
    if kind == "crew":
        d.rectangle((48, 48, 62, 312), fill=accent)
        for i in range(5):
            d.rounded_rectangle((80, 90 + i * 36, 80 + 340 - i * 40, 106 + i * 36), 4, fill=hair)
        d.ellipse((504, 74, 576, 146), fill=accent)
        d.rounded_rectangle((520, 156, 560, 252), 14, fill=accent)
        d.rounded_rectangle((80, 64, 200, 74), 3, fill=gold)
    elif kind == "mystery":
        d.rounded_rectangle((200, 80, 440, 250), 10, fill=raised, outline=gold, width=4)
        d.line((200, 108, 440, 108), fill=gold, width=4)
        d.ellipse((292, 140, 348, 196), outline=gold, width=8)
        d.line((338, 190, 366, 226), fill=gold, width=10)
        d.rectangle((80, 80, 88, 250), fill=(232, 193, 90, 100))
    elif kind == "story":
        d.rounded_rectangle((80, 160, 220, 280), 12, fill=ok)
        d.rounded_rectangle((250, 100, 390, 280), 12, fill=accent)
        d.rounded_rectangle((420, 180, 560, 280), 12, fill=gold)
        d.rounded_rectangle((80, 64, 280, 74), 3, fill=hair)
    elif kind == "vlog":
        card = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        ImageDraw.Draw(card).rounded_rectangle((70, 80, 290, 280), 18, fill=(243, 230, 200, 255))
        card = card.rotate(-6, resample=Image.Resampling.BICUBIC, expand=False)
        img = Image.alpha_composite(img, card)
        d = ImageDraw.Draw(img)
        d.rounded_rectangle((300, 90, 540, 270), 16, fill=raised, outline=coral, width=4)
        d.ellipse((384, 144, 456, 216), fill=coral)
        d.rounded_rectangle((90, 120, 240, 132), 3, fill=(192, 86, 42, 255))
        d.rounded_rectangle((90, 148, 200, 158), 3, fill=(138, 96, 64, 255))
    elif kind == "travel":
        d.polygon([(0, 230), (120, 180), (240, 260), (360, 200), (480, 150), (560, 220), (640, 180), (640, 360), (0, 360)], fill=(27, 58, 42, 255))
        d.ellipse((476, 46, 564, 134), fill=gold)
        d.polygon([(120, 250), (160, 180), (200, 250)], fill=ok)
        d.rounded_rectangle((80, 64, 260, 74), 3, fill=paper)
    elif kind == "product":
        d.rounded_rectangle((200, 90, 440, 270), 24, fill=raised, outline=accent, width=4)
        d.rounded_rectangle((240, 130, 400, 230), 12, fill=accent)
        d.ellipse((296, 156, 344, 204), fill=paper)
        d.rounded_rectangle((80, 64, 160, 74), 3, fill=gold)
    elif kind == "tutorial":
        for i in range(3):
            d.line((168 + i * 120, 180, 248 + i * 120, 180), fill=(74, 81, 99, 255), width=6)
        for i in range(4):
            cx = 140 + i * 120
            d.ellipse((cx - 28, 152, cx + 28, 208), fill=accent)
            d.rounded_rectangle((cx - 12, 230, cx + 12, 240), 3, fill=hair)
    elif kind == "music":
        for i, (hgt, color) in enumerate([
            (80, ok), (140, accent), (100, gold), (180, accent), (90, coral),
            (150, ok), (70, accent), (160, gold), (110, accent), (130, ok),
        ]):
            x = 90 + i * 36
            d.rounded_rectangle((x, 200 - hgt, x + 22, 200), 6, fill=color)
    elif kind == "food":
        d.ellipse((170, 130, 470, 270), fill=(58, 36, 24, 255))
        d.ellipse((250, 100, 390, 240), fill=gold)
        d.ellipse((276, 126, 364, 214), fill=(192, 86, 42, 255))
        d.rounded_rectangle((290, 86, 350, 102), 6, fill=ok)
    elif kind == "interview":
        d.ellipse((180, 90, 280, 190), fill=accent)
        d.rounded_rectangle((190, 196, 270, 286), 20, fill=accent)
        d.ellipse((360, 90, 460, 190), fill=gold)
        d.rounded_rectangle((370, 196, 450, 286), 20, fill=gold)
        d.rounded_rectangle((300, 230, 340, 240), 3, fill=hair)
    elif kind == "drama":
        colors = [ok, gold, coral]
        for i in range(3):
            x = 70 + i * 180
            d.rounded_rectangle((x, 90, x + 160, 270), 10, fill=raised, outline=accent, width=3)
            d.rectangle((x + 20, 114, x + 140, 194), fill=colors[i])
    elif kind == "year":
        d.line((80, 180, 560, 180), fill=accent, width=8)
        for i in range(7):
            cx = 100 + i * 70
            d.ellipse((cx - 10, 170, cx + 10, 190), fill=gold)
        d.rounded_rectangle((80, 80, 280, 90), 3, fill=hair)
        d.line([(100, 180), (240, 120), (380, 200), (520, 90)], fill=ok, width=6)
    else:
        raise ValueError(kind)
    return img
