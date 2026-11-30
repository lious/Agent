#!/usr/bin/env python3
"""Author original OpenType test fixtures for I-010 C.5.

These fonts are original geometric works for this slice. They are not
copies of any commercial or system font. Released under CC0 1.0
Universal for test/fixture use. They include a GSUB liga lookup, a
GPOS kern/mark lookup, and Hebrew cmap coverage so HarfBuzz/FriBidi
behavior can be asserted. They do not implement color-font tables.
"""
from __future__ import annotations

from pathlib import Path

from fontTools.feaLib.builder import addOpenTypeFeaturesFromString
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

OUT = Path(__file__).resolve().parent
UPM = 1000


def rect_pen(advance: int, x0: int, y0: int, x1: int, y1: int) -> tuple:
    pen = TTGlyphPen(None)
    pen.moveTo((x0, y0))
    pen.lineTo((x1, y0))
    pen.lineTo((x1, y1))
    pen.lineTo((x0, y1))
    pen.closePath()
    return pen.glyph(), advance, x0


def glyph_fi() -> tuple:
    # Two joined stems so the ligature is visually wider than f or i.
    pen = TTGlyphPen(None)
    # left stem
    pen.moveTo((80, 0))
    pen.lineTo((220, 0))
    pen.lineTo((220, 700))
    pen.lineTo((80, 700))
    pen.closePath()
    # crossbar
    pen.moveTo((80, 520))
    pen.lineTo((520, 520))
    pen.lineTo((520, 620))
    pen.lineTo((80, 620))
    pen.closePath()
    # right stem (the "i")
    pen.moveTo((380, 0))
    pen.lineTo((520, 0))
    pen.lineTo((520, 480))
    pen.lineTo((380, 480))
    pen.closePath()
    # dot
    pen.moveTo((390, 660))
    pen.lineTo((510, 660))
    pen.lineTo((510, 760))
    pen.lineTo((390, 760))
    pen.closePath()
    return pen.glyph(), 620, 80


def glyph_acute() -> tuple:
    pen = TTGlyphPen(None)
    pen.moveTo((40, 0))
    pen.lineTo((160, 0))
    pen.lineTo((240, 180))
    pen.lineTo((120, 180))
    pen.closePath()
    return pen.glyph(), 0, 40


def build() -> None:
    order = [
        ".notdef",
        "space",
        "A",
        "B",
        "V",
        "e",
        "f",
        "i",
        "fi",
        "acutecomb",
        "alef",
        "bet",
        "lamed",
    ]
    cmap = {
        0x20: "space",
        0x41: "A",
        0x42: "B",
        0x56: "V",
        0x65: "e",
        0x66: "f",
        0x69: "i",
        0x301: "acutecomb",
        0x05D0: "alef",
        0x05D1: "bet",
        0x05DC: "lamed",
    }
    glyphs = {
        ".notdef": rect_pen(600, 80, 0, 520, 700),
        "space": rect_pen(500, 0, 0, 0, 0),
        "A": rect_pen(680, 60, 0, 620, 740),
        "B": rect_pen(660, 60, 0, 600, 740),
        "V": rect_pen(660, 60, 0, 600, 740),
        "e": rect_pen(600, 50, 0, 550, 520),
        "f": rect_pen(380, 80, 0, 300, 740),
        "i": rect_pen(280, 80, 0, 200, 740),
        "fi": glyph_fi(),
        "acutecomb": glyph_acute(),
        "alef": rect_pen(640, 40, 0, 600, 720),
        "bet": rect_pen(620, 40, 0, 580, 720),
        "lamed": rect_pen(520, 40, 0, 480, 820),
    }
    # space should be empty
    space_pen = TTGlyphPen(None)
    glyphs["space"] = (space_pen.glyph(), 500, 0)

    fb = FontBuilder(UPM, isTTF=True)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap(cmap)
    glyf = {name: glyphs[name][0] for name in order}
    metrics = {name: (glyphs[name][1], glyphs[name][2]) for name in order}
    fb.setupGlyf(glyf)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=800, descent=-200)
    fb.setupNameTable(
        {
            "familyName": "StudioC5LigaBidi",
            "styleName": "Regular",
            "uniqueFontIdentifier": "studio.c5.liga-bidi",
            "fullName": "StudioC5LigaBidi Regular",
            "psName": "StudioC5LigaBidi-Regular",
            "version": "Version 1.000",
        }
    )
    fb.setupOS2(sTypoAscender=800, sTypoDescender=-200, sTypoLineGap=0)
    fb.setupPost()
    fea = """
languagesystem DFLT dflt;
languagesystem latn dflt;
languagesystem hebr dflt;

@MARKS = [acutecomb];

feature liga {
    sub f i by fi;
} liga;

feature kern {
    pos A V -180;
} kern;

markClass acutecomb <anchor 100 0> @TOP_MARKS;

feature mark {
    pos base e <anchor 300 560> mark @TOP_MARKS;
} mark;
"""
    addOpenTypeFeaturesFromString(fb.font, fea)
    dest = OUT / "liga_bidi.ttf"
    fb.font.save(dest)
    print(f"wrote {dest} ({dest.stat().st_size} bytes)")


if __name__ == "__main__":
    build()
