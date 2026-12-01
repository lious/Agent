"""Starter traveler three-view placeholder (unchanged geometry)."""

from PIL import Image, ImageDraw

from common import svg_doc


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
