#!/usr/bin/env python3
"""Author original, minimal TrueType fixtures for I-010 C.4 tests.

These fonts are original works created for this slice (simple geometric
outlines only). They are not copies of any commercial or system font.
Released under CC0 1.0 Universal for test/fixture use.
"""
from __future__ import annotations

import struct
from pathlib import Path

OUT = Path(__file__).resolve().parent


def u8(n: int) -> bytes:
    return struct.pack(">B", n)


def u16(n: int) -> bytes:
    return struct.pack(">H", n & 0xFFFF)


def i16(n: int) -> bytes:
    return struct.pack(">h", n)


def u32(n: int) -> bytes:
    return struct.pack(">I", n & 0xFFFFFFFF)


def i32(n: int) -> bytes:
    return struct.pack(">i", n)


def tag(s: str) -> bytes:
    return s.encode("ascii").ljust(4, b" ")[:4]


def checksum(data: bytes) -> int:
    padded = data + b"\x00" * ((4 - len(data) % 4) % 4)
    total = 0
    for i in range(0, len(padded), 4):
        total = (total + struct.unpack(">I", padded[i : i + 4])[0]) & 0xFFFFFFFF
    return total


def pack_tables(tables: dict[str, bytes]) -> bytes:
    names = sorted(tables)
    num = len(names)
    # searchRange = (2^floor(log2(num))) * 16
    log = num.bit_length() - 1
    search_range = (1 << log) * 16
    entry_selector = log
    range_shift = num * 16 - search_range
    offset = 12 + 16 * num
    records = []
    blobs = []
    head_offset = None
    for name in names:
        data = tables[name]
        if name == "head":
            head_offset = offset
            # zero checkSumAdjustment before checksumming
            data = data[:8] + u32(0) + data[12:]
            tables[name] = data
        pad = data + b"\x00" * ((4 - len(data) % 4) % 4)
        records.append((name, checksum(data), offset, len(data)))
        blobs.append(pad)
        offset += len(pad)
    font = b"".join(
        [
            u32(0x00010000),
            u16(num),
            u16(search_range),
            u16(entry_selector),
            u16(range_shift),
        ]
    )
    for name, chk, off, length in records:
        font += tag(name) + u32(chk) + u32(off) + u32(length)
    font += b"".join(blobs)
    # head.checkSumAdjustment
    adj = (0xB1B0AFBA - checksum(font)) & 0xFFFFFFFF
    assert head_offset is not None
    font = font[: head_offset + 8] + u32(adj) + font[head_offset + 12 :]
    return font


def simple_glyph(points: list[tuple[int, int]], contours: list[list[int]], advance: int) -> tuple[bytes, tuple[int, int, int, int], int, int]:
    """Return (glyf bytes, bbox, advance, lsb) for a simple glyph.

    contours is a list of lists of point indices, each a closed contour.
    Points are on-curve (straight edges) unless a point is a 3-tuple (x,y,0).
    """
    xs, ys, ons = [], [], []
    for p in points:
        xs.append(int(p[0]))
        ys.append(int(p[1]))
        ons.append(True if len(p) < 3 else bool(p[2]))
    x_min, y_min, x_max, y_max = min(xs), min(ys), max(xs), max(ys)
    end_pts = [c[-1] for c in contours]
    data = i16(len(contours)) + i16(x_min) + i16(y_min) + i16(x_max) + i16(y_max)
    for e in end_pts:
        data += u16(e)
    data += u16(0)  # no instructions
    # flags + implicit start at 0,0 deltas
    px, py = 0, 0
    for x, y, on in zip(xs, ys, ons):
        flag = 0x01 if on else 0x00
        data += u8(flag)  # 16-bit signed deltas, not short
    for x in xs:
        data += i16(x - px)
        px = x
    for y in ys:
        data += i16(y - py)
        py = y
    lsb = x_min
    return data, (x_min, y_min, x_max, y_max), advance, lsb


def empty_glyph() -> tuple[bytes, tuple[int, int, int, int], int, int]:
    # numberOfContours=0, bbox 0, advance later
    return (i16(0) + i16(0) + i16(0) + i16(0) + i16(0), (0, 0, 0, 0), 0, 0)


def composite_glyph(components: list[tuple[int, int, int]], bbox: tuple[int, int, int, int]) -> bytes:
    """components: (glyph_id, x, y). ARGS_ARE_XY_VALUES + ARG_1_AND_2_ARE_WORDS."""
    x_min, y_min, x_max, y_max = bbox
    data = i16(-1) + i16(x_min) + i16(y_min) + i16(x_max) + i16(y_max)
    last = len(components) - 1
    for i, (gid, x, y) in enumerate(components):
        flags = 0x0001 | 0x0002  # words + xy values
        if i != last:
            flags |= 0x0020  # MORE_COMPONENTS
        data += u16(flags) + u16(gid) + i16(x) + i16(y)
    return data


def cmap_format4(mapping: dict[int, int]) -> bytes:
    # mapping codepoint -> glyph id
    cps = sorted(mapping)
    # one segment per contiguous run of (cp, gid) with constant idDelta
    segs: list[tuple[int, int, int]] = []  # start, end, start_gid
    start = prev = cps[0]
    start_gid = mapping[start]
    expected = start_gid
    for cp in cps[1:]:
        expected_gid = start_gid + (cp - start)
        if cp == prev + 1 and mapping[cp] == expected_gid:
            prev = cp
            continue
        segs.append((start, prev, start_gid))
        start = prev = cp
        start_gid = mapping[cp]
    segs.append((start, prev, start_gid))
    # terminator
    segs.append((0xFFFF, 0xFFFF, 0))
    seg_count = len(segs)
    seg_count_x2 = seg_count * 2
    log = (seg_count).bit_length() - 1
    search_range = (1 << log) * 2
    entry_selector = log
    range_shift = seg_count_x2 - search_range
    end_code = b"".join(u16(s[1]) for s in segs)
    start_code = b"".join(u16(s[0]) for s in segs)
    id_delta = b"".join(u16((s[2] - s[0]) & 0xFFFF) if s[0] != 0xFFFF else u16(1) for s in segs)
    id_range_offset = b"".join(u16(0) for _ in segs)
    body = (
        u16(seg_count_x2)
        + u16(search_range)
        + u16(entry_selector)
        + u16(range_shift)
        + end_code
        + u16(0)
        + start_code
        + id_delta
        + id_range_offset
    )
    length = 2 + 2 + 2 + len(body)  # format, length, language, body
    return u16(4) + u16(length) + u16(0) + body


def cmap_table(mapping: dict[int, int]) -> bytes:
    sub = cmap_format4(mapping)
    # encoding record: platform 3 (Windows), encoding 1 (Unicode BMP), offset
    header = u16(0) + u16(1) + u16(3) + u16(1) + u32(12)
    return header + sub


def name_table(family: str, ps: str) -> bytes:
    # format 0, one platform 3 encoding 1 lang 0x0409
    strings = [
        (1, family),
        (2, "Regular"),
        (3, f"{family} Regular"),
        (4, family),
        (6, ps),
    ]
    storage = b""
    recs = b""
    for nid, text in strings:
        raw = text.encode("utf-16-be")
        recs += u16(3) + u16(1) + u16(0x0409) + u16(nid) + u16(len(raw)) + u16(len(storage))
        storage += raw
    count = len(strings)
    string_offset = 6 + 12 * count
    return u16(0) + u16(count) + u16(string_offset) + recs + storage


def post_table() -> bytes:
    # format 3.0
    return u32(0x00030000) + i32(0) + i16(0) + i16(0) + u32(0) + u32(0) + u32(0) + u32(0) + u32(0)


def os2_table(x_min: int, y_min: int, x_max: int, y_max: int, first: int, last: int) -> bytes:
    # version 4, enough fields for a well-formed table (96+ bytes typical v4 is 96)
    data = b"".join(
        [
            u16(4),  # version
            i16(400),  # avg width
            u16(400),  # weight
            u16(5),  # width
            i16(0),  # fsType unrestricted
            i16(0),
            i16(0),
            i16(0),
            i16(0),
            i16(0),
            i16(0),
            i16(0),
            i16(0),
            i16(0),
            i16(0),  # typo / sub / super placeholders (10 * 2 already above?)
        ]
    )
    # The above is messy. Build the standard layout explicitly:
    parts = [
        u16(4),
        i16(500),
        u16(400),
        u16(5),
        i16(0),  # fsType
        i16(700),
        i16(300),
        i16(200),  # subscript
        i16(700),
        i16(300),
        i16(200),
        i16(0),
        i16(700),
        i16(300),
        i16(200),  # superscript? wait we already did sub
    ]
    # Let me just write a complete 96-byte OS/2 v1-ish / 96 v4:
    # I'll pack known offsets.
    buf = bytearray(96)
    struct.pack_into(">H", buf, 0, 4)
    struct.pack_into(">h", buf, 2, 500)
    struct.pack_into(">H", buf, 4, 400)
    struct.pack_into(">H", buf, 6, 5)
    struct.pack_into(">h", buf, 8, 0)
    # ySubscriptXSize ... skip, zeros ok
    # fsSelection at 62
    struct.pack_into(">H", buf, 62, 0x0040)  # regular
    struct.pack_into(">H", buf, 64, first)
    struct.pack_into(">H", buf, 66, last)
    struct.pack_into(">h", buf, 68, 800)  # typoAscender
    struct.pack_into(">h", buf, 70, -200)
    struct.pack_into(">h", buf, 72, 0)
    struct.pack_into(">H", buf, 74, 800)  # winAscent
    struct.pack_into(">H", buf, 76, 200)  # winDescent
    # ulCodePageRange etc remain 0
    return bytes(buf)


def head_table(units: int, bbox: tuple[int, int, int, int], loca_long: bool = True) -> bytes:
    x_min, y_min, x_max, y_max = bbox
    data = b"".join(
        [
            u32(0x00010000),
            u32(0x00010000),
            u32(0),  # checkSumAdjustment
            u32(0x5F0F3CF5),
            u16(0),  # flags
            u16(units),
            # created / modified (1904-based), zeros ok for tests
            u32(0),
            u32(0),
            u32(0),
            u32(0),
            i16(x_min),
            i16(y_min),
            i16(x_max),
            i16(y_max),
            u16(0),  # macStyle
            u16(8),  # lowestRecPPEM
            i16(2),  # fontDirectionHint
            i16(1 if loca_long else 0),
            i16(0),
        ]
    )
    return data


def hhea_table(number_of_hmetrics: int, advance_max: int, bbox: tuple[int, int, int, int]) -> bytes:
    x_min, y_min, x_max, y_max = bbox
    return b"".join(
        [
            u32(0x00010000),
            i16(800),
            i16(-200),
            i16(0),
            u16(advance_max),
            i16(x_min),
            i16(advance_max - x_max),
            i16(y_max - y_min),
            i16(1),
            i16(0),
            i16(0),
            i16(0),
            i16(0),
            i16(0),
            i16(0),
            i16(0),
            i16(number_of_hmetrics),
        ]
    )


def maxp_table(num_glyphs: int, max_points: int, max_contours: int, max_component_points: int = 0, max_component_contours: int = 0, max_component_elements: int = 0, max_component_depth: int = 1) -> bytes:
    return b"".join(
        [
            u32(0x00010000),
            u16(num_glyphs),
            u16(max_points),
            u16(max_contours),
            u16(max_component_points),
            u16(max_component_contours),
            u16(0),  # maxZones
            u16(0),
            u16(0),
            u16(0),
            u16(0),
            u16(0),
            u16(max_component_elements),
            u16(max_component_depth),
        ]
    )


def hmtx_table(entries: list[tuple[int, int]]) -> bytes:
    return b"".join(u16(adv) + i16(lsb) for adv, lsb in entries)


def loca_long(offsets: list[int]) -> bytes:
    return b"".join(u32(o) for o in offsets)


def glyf_block(glyphs: list[bytes]) -> tuple[bytes, list[int]]:
    offsets = []
    blob = b""
    for g in glyphs:
        offsets.append(len(blob))
        blob += g
        if len(blob) % 2:
            blob += b"\x00"
    offsets.append(len(blob))
    return blob, offsets


def stub_color_tables() -> dict[str, bytes]:
    """Minimal present COLR/CPAL tags so the loader can detect color-font forms.

    These are truncated structural markers, not a rendered color-font program.
    """
    # COLR version 0 with numBaseGlyphRecords=0, empty offsets
    colr = u16(0) + u16(0) + u32(14) + u32(14) + u16(0)
    # CPAL version 0, numPaletteEntries=1, numPalettes=1, numColorRecords=1
    # color record is BGRA 8-bit
    cpal = u16(0) + u16(1) + u16(1) + u16(1) + u32(12) + u16(0) + bytes([0, 0, 0, 255])
    return {"COLR": colr, "CPAL": cpal}


def union_bbox(boxes: list[tuple[int, int, int, int]]) -> tuple[int, int, int, int]:
    return (
        min(b[0] for b in boxes),
        min(b[1] for b in boxes),
        max(b[2] for b in boxes),
        max(b[3] for b in boxes),
    )


def build_font(
    *,
    family: str,
    ps: str,
    glyph_payloads: list[bytes],
    advances: list[tuple[int, int]],
    mapping: dict[int, int],
    boxes: list[tuple[int, int, int, int]],
    extra_tables: dict[str, bytes] | None = None,
    max_points: int,
    max_contours: int,
    max_component_points: int = 0,
    max_component_contours: int = 0,
    max_component_elements: int = 0,
    max_component_depth: int = 1,
) -> bytes:
    glyf, loca_off = glyf_block(glyph_payloads)
    bbox = union_bbox(boxes)
    first_cp = min(mapping)
    last_cp = max(mapping)
    tables = {
        "cmap": cmap_table(mapping),
        "glyf": glyf,
        "head": head_table(1000, bbox),
        "hhea": hhea_table(len(advances), max(a[0] for a in advances), bbox),
        "hmtx": hmtx_table(advances),
        "loca": loca_long(loca_off),
        "maxp": maxp_table(
            len(glyph_payloads),
            max_points,
            max_contours,
            max_component_points,
            max_component_contours,
            max_component_elements,
            max_component_depth,
        ),
        "name": name_table(family, ps),
        "post": post_table(),
        "OS/2": os2_table(bbox[0], bbox[1], bbox[2], bbox[3], first_cp, last_cp),
    }
    if extra_tables:
        tables.update(extra_tables)
    return pack_tables(tables)


def notdef_and_space():
    nd, nd_box, _, _ = simple_glyph(
        [(50, 50), (450, 50), (450, 700), (50, 700)],
        [[0, 1, 2, 3]],
        500,
    )
    # space is empty
    sp, sp_box, _, _ = empty_glyph()
    return [
        (nd, (50, 50, 450, 700), 500, 50),
        (sp, (0, 0, 0, 0), 500, 0),
    ]


def write_latin_primary() -> None:
    base = notdef_and_space()
    # A: triangle
    a, a_box, _, _ = simple_glyph(
        [(50, 0), (350, 0), (200, 700)],
        [[0, 1, 2]],
        400,
    )
    # B: rectangle
    b, b_box, _, _ = simple_glyph(
        [(60, 0), (360, 0), (360, 700), (60, 700)],
        [[0, 1, 2, 3]],
        420,
    )
    # I: thin rectangle (also used as a composite source)
    i, i_box, _, _ = simple_glyph(
        [(40, 0), (160, 0), (160, 700), (40, 700)],
        [[0, 1, 2, 3]],
        200,
    )
    # H: composite of two I stems, second shifted by 300
    # I is glyph id 4; H is 5
    h_box = (40, 0, 160 + 300, 700)
    h = composite_glyph([(4, 0, 0), (4, 300, 0)], h_box)
    # X-over: two overlapping CCW rects for even-odd vs non-zero (glyph id 6, mapped from U+0058 'X')
    over, over_box, _, _ = simple_glyph(
        [
            (0, 0),
            (200, 0),
            (200, 150),
            (0, 150),  # contour 0
            (80, 50),
            (280, 50),
            (280, 200),
            (80, 200),  # contour 1
        ],
        [[0, 1, 2, 3], [4, 5, 6, 7]],
        300,
    )
    # Q: quadratic curve (off-curve mid point) for flatten tests, U+0051
    # on (40,0) off (200,400) on (360,0)
    q, q_box, _, _ = simple_glyph(
        [(40, 0, 1), (200, 400, 0), (360, 0, 1), (200, -40, 1)],
        [[0, 1, 2, 3]],
        400,
    )
    payloads = [base[0][0], base[1][0], a, b, i, h, over, q]
    boxes = [base[0][1], base[1][1], a_box, b_box, i_box, h_box, over_box, q_box]
    advances = [
        (500, 50),
        (500, 0),
        (400, 50),
        (420, 60),
        (200, 40),
        (500, 40),
        (300, 0),
        (400, 40),
    ]
    mapping = {
        0x0020: 1,
        0x0041: 2,  # A
        0x0042: 3,  # B
        0x0049: 4,  # I
        0x0048: 5,  # H composite
        0x0058: 6,  # X overlapping
        0x0051: 7,  # Q curve
    }
    font = build_font(
        family="StudioTestLatinPrimary",
        ps="StudioTestLatinPrimary-Regular",
        glyph_payloads=payloads,
        advances=advances,
        mapping=mapping,
        boxes=boxes,
        max_points=8,
        max_contours=2,
        max_component_points=8,
        max_component_contours=2,
        max_component_elements=2,
        max_component_depth=1,
    )
    (OUT / "latin_primary.ttf").write_bytes(font)
    print("wrote latin_primary.ttf", len(font))


def write_fallback_cjk() -> None:
    base = notdef_and_space()
    # 中: a box with an inner bar, distinctive metrics
    mid, mid_box, _, _ = simple_glyph(
        [(40, 40), (760, 40), (760, 760), (40, 760)],
        [[0, 1, 2, 3]],
        800,
    )
    payloads = [base[0][0], base[1][0], mid]
    boxes = [base[0][1], base[1][1], mid_box]
    advances = [(500, 50), (500, 0), (800, 40)]
    mapping = {0x0020: 1, 0x4E2D: 2}  # 中
    font = build_font(
        family="StudioTestCjkFallback",
        ps="StudioTestCjkFallback-Regular",
        glyph_payloads=payloads,
        advances=advances,
        mapping=mapping,
        boxes=boxes,
        max_points=4,
        max_contours=1,
    )
    (OUT / "fallback_cjk.ttf").write_bytes(font)
    print("wrote fallback_cjk.ttf", len(font))


def write_unlicensed_extra() -> None:
    base = notdef_and_space()
    z, z_box, _, _ = simple_glyph(
        [(20, 0), (380, 0), (380, 200), (20, 200)],
        [[0, 1, 2, 3]],
        400,
    )
    payloads = [base[0][0], base[1][0], z]
    boxes = [base[0][1], base[1][1], z_box]
    advances = [(500, 50), (500, 0), (400, 20)]
    mapping = {0x0020: 1, 0x005A: 2}  # Z, not in primary
    font = build_font(
        family="StudioTestUnlicensedExtra",
        ps="StudioTestUnlicensedExtra-Regular",
        glyph_payloads=payloads,
        advances=advances,
        mapping=mapping,
        boxes=boxes,
        max_points=4,
        max_contours=1,
    )
    (OUT / "unlicensed_extra.ttf").write_bytes(font)
    print("wrote unlicensed_extra.ttf", len(font))


def write_colr_marker() -> None:
    """Same coverage as a tiny 'C' font plus present COLR/CPAL tags."""
    base = notdef_and_space()
    c, c_box, _, _ = simple_glyph(
        [(50, 0), (350, 0), (350, 700), (50, 700)],
        [[0, 1, 2, 3]],
        400,
    )
    payloads = [base[0][0], base[1][0], c]
    boxes = [base[0][1], base[1][1], c_box]
    advances = [(500, 50), (500, 0), (400, 50)]
    mapping = {0x0020: 1, 0x0043: 2}  # C
    font = build_font(
        family="StudioTestColrMarker",
        ps="StudioTestColrMarker-Regular",
        glyph_payloads=payloads,
        advances=advances,
        mapping=mapping,
        boxes=boxes,
        max_points=4,
        max_contours=1,
        extra_tables=stub_color_tables(),
    )
    (OUT / "colr_marker.ttf").write_bytes(font)
    print("wrote colr_marker.ttf", len(font))


def main() -> None:
    write_latin_primary()
    write_fallback_cjk()
    write_unlicensed_extra()
    write_colr_marker()
    (OUT / "LICENSE").write_text(
        "These fixture TrueType fonts are original geometric test faces\n"
        "authored for Studio I-010 increment C.4. They are not copies of\n"
        "any system or commercial font. Dedicated to the public domain\n"
        "under CC0 1.0 Universal.\n",
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
