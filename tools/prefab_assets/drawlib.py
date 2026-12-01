"""Tiny SVG+PNG draw list so original prefab art stays in sync across backends."""

from __future__ import annotations

import math
from typing import Iterable

from PIL import Image, ImageDraw

from common import svg_doc


def hex_rgba(color: str, alpha: int | None = None) -> tuple[int, int, int, int]:
    value = color.lstrip("#")
    if len(value) == 8:
        r, g, b, a = int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16), int(value[6:8], 16)
        return (r, g, b, a if alpha is None else alpha)
    r, g, b = int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16)
    return (r, g, b, 255 if alpha is None else alpha)


def _svg_color(color: str | None, opacity: float = 1.0) -> str:
    if not color or color == "none":
        return "none"
    if opacity >= 0.999:
        return color
    return color


def _opacity_attr(opacity: float) -> str:
    if opacity >= 0.999:
        return ""
    return f' opacity="{opacity:.3f}"'


def _pts(points: Iterable[tuple[float, float]]) -> str:
    return " ".join(f"{x:.2f},{y:.2f}" for x, y in points)


class DrawList:
    def __init__(self, w: int, h: int, bg: str | None = None):
        self.w = w
        self.h = h
        self.bg = bg
        self.items: list[tuple[str, dict]] = []

    def rect(self, x, y, w, h, fill=None, stroke=None, sw=2, r=0, opacity=1.0):
        self.items.append(("rect", dict(x=x, y=y, w=w, h=h, fill=fill, stroke=stroke, sw=sw, r=r, opacity=opacity)))

    def ellipse(self, cx, cy, rx, ry, fill=None, stroke=None, sw=2, opacity=1.0):
        self.items.append(("ellipse", dict(cx=cx, cy=cy, rx=rx, ry=ry, fill=fill, stroke=stroke, sw=sw, opacity=opacity)))

    def polygon(self, pts, fill=None, stroke=None, sw=2, opacity=1.0):
        self.items.append(("polygon", dict(pts=list(pts), fill=fill, stroke=stroke, sw=sw, opacity=opacity)))

    def line(self, x1, y1, x2, y2, stroke, sw=2, cap="round", opacity=1.0):
        self.items.append(("line", dict(x1=x1, y1=y1, x2=x2, y2=y2, stroke=stroke, sw=sw, cap=cap, opacity=opacity)))

    def polyline(self, pts, stroke, sw=2, cap="round", join="round", opacity=1.0):
        self.items.append(("polyline", dict(pts=list(pts), stroke=stroke, sw=sw, cap=cap, join=join, opacity=opacity)))

    def quad(self, p0, p1, p2, stroke, sw=2, fill=None, opacity=1.0):
        self.items.append(("quad", dict(p0=p0, p1=p1, p2=p2, stroke=stroke, sw=sw, fill=fill, opacity=opacity)))

    def to_svg(self) -> str:
        parts: list[str] = []
        if self.bg:
            parts.append(f'<rect width="{self.w}" height="{self.h}" fill="{self.bg}"/>')
        for kind, item in self.items:
            op = _opacity_attr(item.get("opacity", 1.0))
            fill = _svg_color(item.get("fill"))
            stroke = _svg_color(item.get("stroke"))
            sw = item.get("sw", 2)
            if kind == "rect":
                r = item["r"]
                rx = f' rx="{r}"' if r else ""
                st = f' stroke="{stroke}" stroke-width="{sw}"' if item.get("stroke") else ' stroke="none"'
                fl = f' fill="{fill}"' if item.get("fill") else ' fill="none"'
                parts.append(
                    f'<rect x="{item["x"]:.2f}" y="{item["y"]:.2f}" width="{item["w"]:.2f}" '
                    f'height="{item["h"]:.2f}"{rx}{fl}{st}{op}/>'
                )
            elif kind == "ellipse":
                st = f' stroke="{stroke}" stroke-width="{sw}"' if item.get("stroke") else ' stroke="none"'
                fl = f' fill="{fill}"' if item.get("fill") else ' fill="none"'
                parts.append(
                    f'<ellipse cx="{item["cx"]:.2f}" cy="{item["cy"]:.2f}" rx="{item["rx"]:.2f}" '
                    f'ry="{item["ry"]:.2f}"{fl}{st}{op}/>'
                )
            elif kind == "polygon":
                st = f' stroke="{stroke}" stroke-width="{sw}" stroke-linejoin="round"' if item.get("stroke") else ' stroke="none"'
                fl = f' fill="{fill}"' if item.get("fill") else ' fill="none"'
                parts.append(f'<polygon points="{_pts(item["pts"])}"{fl}{st}{op}/>')
            elif kind == "line":
                parts.append(
                    f'<path d="M{item["x1"]:.2f} {item["y1"]:.2f}L{item["x2"]:.2f} {item["y2"]:.2f}" '
                    f'fill="none" stroke="{stroke}" stroke-width="{sw}" stroke-linecap="{item["cap"]}"{op}/>'
                )
            elif kind == "polyline":
                d = " ".join(
                    ("M" if i == 0 else "L") + f"{x:.2f} {y:.2f}"
                    for i, (x, y) in enumerate(item["pts"])
                )
                parts.append(
                    f'<path d="{d}" fill="none" stroke="{stroke}" stroke-width="{sw}" '
                    f'stroke-linecap="{item["cap"]}" stroke-linejoin="{item["join"]}"{op}/>'
                )
            elif kind == "quad":
                x0, y0 = item["p0"]
                x1, y1 = item["p1"]
                x2, y2 = item["p2"]
                fl = f' fill="{fill}"' if item.get("fill") else ' fill="none"'
                st = f' stroke="{stroke}" stroke-width="{sw}"' if item.get("stroke") else ' stroke="none"'
                parts.append(
                    f'<path d="M{x0:.2f} {y0:.2f}Q{x1:.2f} {y1:.2f} {x2:.2f} {y2:.2f}"{fl}{st} '
                    f'stroke-linecap="round"{op}/>'
                )
        return svg_doc("".join(parts), self.w, self.h)

    def to_png(self, transparent: bool = False) -> Image.Image:
        bg = (0, 0, 0, 0) if (transparent or not self.bg) else hex_rgba(self.bg)
        img = Image.new("RGBA", (self.w, self.h), bg)
        d = ImageDraw.Draw(img)

        def fill_c(color, opacity):
            if not color or color == "none":
                return None
            r, g, b, a = hex_rgba(color)
            return (r, g, b, int(round(a * opacity)))

        def stroke_w(sw):
            return max(1, int(round(sw)))

        for kind, item in self.items:
            opacity = item.get("opacity", 1.0)
            fill = fill_c(item.get("fill"), opacity)
            stroke = fill_c(item.get("stroke"), opacity)
            sw = stroke_w(item.get("sw", 2))
            if kind == "rect":
                x, y, w, h, r = item["x"], item["y"], item["w"], item["h"], item["r"]
                box = [x, y, x + w, y + h]
                if r:
                    d.rounded_rectangle(box, radius=r, fill=fill, outline=stroke, width=sw if stroke else 0)
                else:
                    d.rectangle(box, fill=fill, outline=stroke, width=sw if stroke else 0)
            elif kind == "ellipse":
                box = [item["cx"] - item["rx"], item["cy"] - item["ry"], item["cx"] + item["rx"], item["cy"] + item["ry"]]
                d.ellipse(box, fill=fill, outline=stroke, width=sw if stroke else 0)
            elif kind == "polygon":
                d.polygon(item["pts"], fill=fill, outline=stroke)
                if stroke and sw > 1:
                    pts = item["pts"] + [item["pts"][0]]
                    d.line(pts, fill=stroke, width=sw, joint="curve")
            elif kind == "line":
                d.line([(item["x1"], item["y1"]), (item["x2"], item["y2"])], fill=stroke, width=sw)
            elif kind == "polyline":
                d.line(item["pts"], fill=stroke, width=sw, joint="curve")
            elif kind == "quad":
                pts = _sample_quad(item["p0"], item["p1"], item["p2"])
                if item.get("fill") and fill:
                    d.polygon(pts, fill=fill)
                d.line(pts, fill=stroke, width=sw, joint="curve")
        return img


def _sample_quad(p0, p1, p2, steps: int = 16) -> list[tuple[float, float]]:
    pts = []
    for i in range(steps + 1):
        t = i / steps
        u = 1 - t
        x = u * u * p0[0] + 2 * u * t * p1[0] + t * t * p2[0]
        y = u * u * p0[1] + 2 * u * t * p1[1] + t * t * p2[1]
        pts.append((x, y))
    return pts


def add_corner_ticks(dl: DrawList, color: str, pad: int = 12, length: int = 16):
    w, h = dl.w, dl.h
    dl.polyline([(pad, pad + length), (pad, pad), (pad + length, pad)], color, 3)
    dl.polyline([(w - pad - length, pad), (w - pad, pad), (w - pad, pad + length)], color, 3)
    dl.polyline([(pad, h - pad - length), (pad, h - pad), (pad + length, h - pad)], color, 3)
    dl.polyline([(w - pad - length, h - pad), (w - pad, h - pad), (w - pad, h - pad - length)], color, 3)


def add_proportion_ruler(dl: DrawList, color: str, top: int = 28, bottom: int = 240, x: int = 16, heads: int = 8):
    dl.line(x, top, x, bottom, color, 2)
    step = (bottom - top) / heads
    for i in range(heads + 1):
        y = top + i * step
        length = 10 if i in (0, 1, 4, 8) else 6
        dl.line(x, y, x + length, y, color, 2)
    dl.line(36, bottom, dl.w - 16, bottom, color, 1, opacity=0.45)
