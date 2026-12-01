"""12 original app marks, empty states, badges, and navigation signs."""

from __future__ import annotations

from PIL import Image, ImageDraw

from common import svg_doc

APP_VISUALS = [
    ("app.wordmark", "wordmark", "Workbench wordmark", "appWordmark", "brand", ["wordmark", "brand"]),
    ("app.empty-state", "empty-state", "Empty timeline illustration", "appEmptyState", "emptyState", ["empty", "timeline"]),
    ("app.empty-library", "empty-library", "Empty library illustration", "appEmptyState", "emptyState", ["empty", "library"]),
    ("app.empty-search", "empty-search", "Empty search illustration", "appEmptyState", "emptyState", ["empty", "search"]),
    ("app.badge-original", "badge-original", "Original-asset badge", "appBadge", "statusBadge", ["original", "badge"]),
    ("app.badge-packable", "badge-packable", "Packable-asset badge", "appBadge", "statusBadge", ["packable", "badge"]),
    ("app.badge-starter", "badge-starter", "Starter-pack badge", "appBadge", "statusBadge", ["starter", "badge"]),
    ("app.badge-local", "badge-local", "Local-only badge", "appBadge", "statusBadge", ["local", "badge"]),
    ("app.badge-hd", "badge-hd", "High-definition badge", "appBadge", "statusBadge", ["hd", "badge"]),
    ("app.badge-a11y", "badge-a11y", "Accessible-layout badge", "appBadge", "statusBadge", ["a11y", "badge"]),
    ("app.badge-license", "badge-license", "License-clean badge", "appBadge", "statusBadge", ["license", "badge"]),
    ("app.nav-categories", "nav-categories", "Category rail mark", "appWordmark", "navMark", ["nav", "categories"]),
]


def app_size(kind: str) -> tuple[int, int]:
    if kind == "wordmark":
        return 256, 96
    if kind.startswith("empty-"):
        return 256, 160
    if kind == "nav-categories":
        return 256, 96
    return 96, 96


def app_visual_svg(kind: str) -> str:
    if kind == "wordmark":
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
    if kind == "empty-library":
        cards = "".join(
            f'<rect x="{36 + i * 70}" y="44" width="56" height="72" rx="8" fill="#1B1E28" stroke="#4A5163" stroke-width="2"/>'
            f'<rect x="{44 + i * 70}" y="56" width="40" height="8" fill="#242833"/>'
            f'<rect x="{44 + i * 70}" y="72" width="28" height="8" fill="#242833"/>'
            for i in range(3)
        )
        body = '<rect width="256" height="160" fill="#12141A"/>' + cards
        return svg_doc(body, 256, 160)
    if kind == "empty-search":
        body = (
            '<rect width="256" height="160" fill="#12141A"/>'
            '<circle cx="112" cy="72" r="28" fill="none" stroke="#8EC0FF" stroke-width="8"/>'
            '<path d="M132 96l28 28" stroke="#8EC0FF" stroke-width="8" stroke-linecap="round"/>'
            '<rect x="56" y="132" width="144" height="8" rx="3" fill="#4A5163"/>'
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
    if kind == "badge-local":
        body = (
            '<circle cx="48" cy="48" r="44" fill="#1B1E28" stroke="#8EC0FF" stroke-width="4"/>'
            '<rect x="30" y="28" width="36" height="28" rx="4" fill="#8EC0FF"/>'
            '<path d="M26 56h44l-22 18z" fill="#8EC0FF"/>'
        )
        return svg_doc(body, 96, 96)
    if kind == "badge-hd":
        body = (
            '<rect x="8" y="20" width="80" height="56" rx="10" fill="#1B1E28" stroke="#F4F6FA" stroke-width="4"/>'
            '<rect x="20" y="34" width="16" height="28" fill="#F4F6FA"/>'
            '<rect x="40" y="34" width="16" height="20" fill="#F4F6FA"/>'
            '<rect x="60" y="34" width="16" height="28" fill="#F4F6FA"/>'
        )
        return svg_doc(body, 96, 96)
    if kind == "badge-a11y":
        body = (
            '<circle cx="48" cy="48" r="44" fill="#0B1220" stroke="#FFE566" stroke-width="4"/>'
            '<circle cx="48" cy="30" r="8" fill="#FFE566"/>'
            '<path d="M32 46h32l-6 28H38z" fill="#FFE566"/>'
        )
        return svg_doc(body, 96, 96)
    if kind == "badge-license":
        body = (
            '<circle cx="48" cy="48" r="44" fill="#1B1E28" stroke="#8ED9A4" stroke-width="4"/>'
            '<path d="M30 50l12 12 24-28" fill="none" stroke="#8ED9A4" stroke-width="6" stroke-linecap="round"/>'
        )
        return svg_doc(body, 96, 96)
    if kind == "nav-categories":
        body = (
            '<rect width="256" height="96" fill="#12141A"/>'
            '<rect x="16" y="24" width="48" height="48" rx="10" fill="#8EC0FF"/>'
            '<rect x="76" y="24" width="48" height="48" rx="10" fill="#8ED9A4"/>'
            '<rect x="136" y="24" width="48" height="48" rx="10" fill="#E8C15A"/>'
            '<rect x="196" y="24" width="48" height="48" rx="10" fill="#FF9A94"/>'
        )
        return svg_doc(body, 256, 96)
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
    if kind == "empty-library":
        img = Image.new("RGBA", (256, 160), (18, 20, 26, 255))
        d = ImageDraw.Draw(img)
        for i in range(3):
            x = 36 + i * 70
            d.rounded_rectangle((x, 44, x + 56, 116), 8, fill=(27, 30, 40, 255), outline=(74, 81, 99, 255), width=2)
            d.rectangle((x + 8, 56, x + 48, 64), fill=(36, 40, 51, 255))
            d.rectangle((x + 8, 72, x + 36, 80), fill=(36, 40, 51, 255))
        return img
    if kind == "empty-search":
        img = Image.new("RGBA", (256, 160), (18, 20, 26, 255))
        d = ImageDraw.Draw(img)
        d.ellipse((84, 44, 140, 100), outline=(142, 192, 255, 255), width=8)
        d.line((132, 96, 160, 124), fill=(142, 192, 255, 255), width=8)
        d.rounded_rectangle((56, 132, 200, 140), 3, fill=(74, 81, 99, 255))
        return img
    if kind == "badge-original":
        img = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.ellipse((4, 4, 92, 92), fill=(27, 30, 40, 255), outline=(142, 217, 164, 255), width=4)
        d.rounded_rectangle((30, 30, 66, 66), 6, fill=(142, 217, 164, 255))
        return img
    if kind == "badge-packable":
        img = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rounded_rectangle((8, 16, 88, 80), 8, fill=(27, 30, 40, 255), outline=(142, 192, 255, 255), width=4)
        d.rectangle((20, 28, 76, 36), fill=(142, 192, 255, 255))
        d.rectangle((20, 44, 60, 52), fill=(74, 81, 99, 255))
        d.rectangle((20, 60, 68, 68), fill=(74, 81, 99, 255))
        return img
    if kind == "badge-starter":
        img = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rounded_rectangle((8, 8, 88, 88), 16, fill=(36, 40, 51, 255), outline=(232, 193, 90, 255), width=4)
        d.polygon([(48, 24), (60, 48), (48, 72), (36, 48)], fill=(232, 193, 90, 255))
        return img
    if kind == "badge-local":
        img = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.ellipse((4, 4, 92, 92), fill=(27, 30, 40, 255), outline=(142, 192, 255, 255), width=4)
        d.rounded_rectangle((30, 28, 66, 56), 4, fill=(142, 192, 255, 255))
        d.polygon([(26, 56), (70, 56), (48, 74)], fill=(142, 192, 255, 255))
        return img
    if kind == "badge-hd":
        img = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rounded_rectangle((8, 20, 88, 76), 10, fill=(27, 30, 40, 255), outline=(244, 246, 250, 255), width=4)
        d.rectangle((20, 34, 36, 62), fill=(244, 246, 250, 255))
        d.rectangle((40, 34, 56, 54), fill=(244, 246, 250, 255))
        d.rectangle((60, 34, 76, 62), fill=(244, 246, 250, 255))
        return img
    if kind == "badge-a11y":
        img = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.ellipse((4, 4, 92, 92), fill=(11, 18, 32, 255), outline=(255, 229, 102, 255), width=4)
        d.ellipse((40, 22, 56, 38), fill=(255, 229, 102, 255))
        d.polygon([(32, 46), (64, 46), (58, 74), (38, 74)], fill=(255, 229, 102, 255))
        return img
    if kind == "badge-license":
        img = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.ellipse((4, 4, 92, 92), fill=(27, 30, 40, 255), outline=(142, 217, 164, 255), width=4)
        d.line([(30, 50), (42, 62), (66, 34)], fill=(142, 217, 164, 255), width=6)
        return img
    if kind == "nav-categories":
        img = Image.new("RGBA", (256, 96), (18, 20, 26, 255))
        d = ImageDraw.Draw(img)
        for i, color in enumerate(((142, 192, 255), (142, 217, 164), (232, 193, 90), (255, 154, 148))):
            x = 16 + i * 60
            d.rounded_rectangle((x, 24, x + 48, 72), 10, fill=color)
        return img
    raise ValueError(kind)
