"""24 original 17x17x17 .cube LUTs with genuinely different grade math."""

from __future__ import annotations

import math

from common import (
    LUT_SIZE,
    apply_sat,
    clamp,
    highlight_roll,
    luma,
    s_curve,
    shadow_lift,
    split_tone,
    temperature_tint,
)


def lut_neutral(r: float, g: float, b: float) -> tuple[float, float, float]:
    """Identity calibration. Lattice and mid-points must round-trip."""
    return r, g, b


def lut_warm_cinema(r: float, g: float, b: float) -> tuple[float, float, float]:
    r2 = clamp(s_curve(r, 1.18) * 1.06 + 0.020)
    g2 = clamp(s_curve(g, 1.14) * 1.00 + 0.005)
    b2 = clamp(s_curve(b, 1.16) * 0.88 - 0.010)
    return apply_sat(r2, g2, b2, 1.08)


def lut_cool_documentary(r: float, g: float, b: float) -> tuple[float, float, float]:
    def flatten(x: float) -> float:
        return clamp(x * 0.88 + 0.06 + 0.06 * x * (1 - x))

    r2 = clamp(flatten(r) * 0.92)
    g2 = clamp(flatten(g) * 0.98)
    b2 = clamp(flatten(b) * 1.08 + 0.02)
    return apply_sat(r2, g2, b2, 0.92)


def lut_film_high_contrast(r: float, g: float, b: float) -> tuple[float, float, float]:
    r2, g2, b2 = s_curve(r, 1.45), s_curve(g, 1.42), s_curve(b, 1.48)
    r2, g2, b2 = apply_sat(r2, g2, b2, 1.22)

    def roll(x: float) -> float:
        return clamp(x - 0.04 * max(0.0, x - 0.75) ** 2)

    return roll(r2), roll(g2), roll(b2)


def lut_soft_japanese(r: float, g: float, b: float) -> tuple[float, float, float]:
    def soft(x: float) -> float:
        return clamp(x * 0.82 + 0.09)

    r2, g2, b2 = soft(r), soft(g), soft(b)
    r2 = clamp(r2 + 0.03 * r2)
    b2 = clamp(b2 - 0.02 * b2)
    return apply_sat(r2, g2, b2, 0.78)


def lut_shadow_lift_calibration(r: float, g: float, b: float) -> tuple[float, float, float]:
    # Open the toe and mildly compress mids so lifted shadows stay visible.
    r2, g2, b2 = shadow_lift(r, 0.16, 0.45), shadow_lift(g, 0.15, 0.45), shadow_lift(b, 0.18, 0.45)
    r2, g2, b2 = s_curve(r2, 0.88), s_curve(g2, 0.88), s_curve(b2, 0.90)
    return temperature_tint(r2, g2, b2, temp=-0.25, tint=-0.08)


def lut_highlight_roll_calibration(r: float, g: float, b: float) -> tuple[float, float, float]:
    # Earlier, stronger shoulder plus a warm highlight bias.
    r2 = highlight_roll(s_curve(r, 1.06), 0.55, 1.15)
    g2 = highlight_roll(s_curve(g, 1.04), 0.55, 1.10)
    b2 = highlight_roll(s_curve(b, 1.08), 0.52, 1.25)
    return temperature_tint(r2, g2, b2, temp=0.35, tint=0.05)


def lut_teal_amber_cinema(r: float, g: float, b: float) -> tuple[float, float, float]:
    r2, g2, b2 = s_curve(r, 1.28), s_curve(g, 1.20), s_curve(b, 1.32)
    r2, g2, b2 = split_tone(
        r2, g2, b2,
        shadow=(0.10, 0.52, 0.64),
        highlight=(0.88, 0.58, 0.16),
        amount=0.36,
        balance=0.48,
    )
    r2, g2, b2 = apply_sat(r2, g2, b2, 1.12)
    return highlight_roll(r2, 0.78, 0.35), highlight_roll(g2, 0.8, 0.3), highlight_roll(b2, 0.8, 0.3)


def lut_bleach_bypass_cinema(r: float, g: float, b: float) -> tuple[float, float, float]:
    r2, g2, b2 = s_curve(r, 1.58), s_curve(g, 1.55), s_curve(b, 1.60)
    y = luma(r2, g2, b2)
    # Silver highlight mix + heavy desaturation.
    mix = 0.42 + 0.28 * max(0.0, y - 0.55)
    r2 = clamp(r2 * (1 - mix) + y * mix)
    g2 = clamp(g2 * (1 - mix) + y * mix)
    b2 = clamp(b2 * (1 - mix) + y * mix)
    r2, g2, b2 = apply_sat(r2, g2, b2, 0.48)
    return highlight_roll(r2, 0.78, 0.25), highlight_roll(g2, 0.78, 0.25), highlight_roll(b2, 0.78, 0.25)


def lut_portrait_clear(r: float, g: float, b: float) -> tuple[float, float, float]:
    r2, g2, b2 = temperature_tint(r, g, b, temp=1.15, tint=0.28)
    r2, g2, b2 = (
        shadow_lift(s_curve(r2, 1.18), 0.05),
        shadow_lift(s_curve(g2, 1.10), 0.04),
        shadow_lift(s_curve(b2, 1.16), 0.02),
    )
    r2 = clamp(r2 * 1.08 + 0.02)
    b2 = clamp(b2 * 0.90)
    # Keep skin-ish oranges from oversaturating.
    skin = clamp(1.0 - abs((r2 - 0.15) - g2) * 2.5) * clamp(r2 - b2)
    sat = 1.16 - 0.22 * skin
    return apply_sat(r2, g2, b2, sat)


def lut_portrait_soft_glow(r: float, g: float, b: float) -> tuple[float, float, float]:
    def soft(x: float) -> float:
        return clamp(x * 0.70 + 0.18)

    r2, g2, b2 = soft(r), soft(g), soft(b)
    r2, g2, b2 = temperature_tint(r2, g2, b2, temp=0.15, tint=0.85)
    r2 = clamp(r2 + 0.08)
    b2 = clamp(b2 + 0.06)
    return apply_sat(r2, g2, b2, 0.70)


def lut_portrait_studio_key(r: float, g: float, b: float) -> tuple[float, float, float]:
    r2, g2, b2 = s_curve(r, 1.32), s_curve(g, 1.28), s_curve(b, 1.36)
    r2, g2, b2 = split_tone(
        r2, g2, b2,
        shadow=(0.28, 0.40, 0.68),
        highlight=(0.70, 0.66, 0.62),
        amount=0.22,
        balance=0.42,
    )
    r2, g2, b2 = apply_sat(r2, g2, b2, 0.96)
    return highlight_roll(r2, 0.78, 0.35), highlight_roll(g2, 0.78, 0.35), highlight_roll(b2, 0.80, 0.4)


def lut_vintage_print_fade(r: float, g: float, b: float) -> tuple[float, float, float]:
    def fade(x: float) -> float:
        return clamp(x * 0.70 + 0.14)

    r2, g2, b2 = fade(r), fade(g), fade(b)
    r2, g2, b2 = temperature_tint(r2, g2, b2, temp=1.2, tint=-0.3)
    r2 = clamp(r2 + 0.07)
    g2 = clamp(g2 + 0.02)
    b2 = clamp(b2 * 0.82 - 0.04)
    r2, g2, b2 = apply_sat(r2, g2, b2, 0.70)
    return clamp(r2 * 0.90 + 0.10), clamp(g2 * 0.90 + 0.08), clamp(b2 * 0.90 + 0.04)


def lut_vintage_cross_process(r: float, g: float, b: float) -> tuple[float, float, float]:
    r2, g2, b2 = s_curve(r, 1.40), s_curve(g, 1.22), s_curve(b, 1.44)
    r2, g2, b2 = split_tone(
        r2, g2, b2,
        shadow=(0.05, 0.62, 0.48),
        highlight=(0.92, 0.28, 0.72),
        amount=0.42,
        balance=0.5,
    )
    return apply_sat(r2, g2, b2, 1.28)


def lut_vintage_sepia_tone(r: float, g: float, b: float) -> tuple[float, float, float]:
    y = luma(r, g, b)
    y = s_curve(y, 1.14)
    # Sepia print matrix, original and not a vendor copy.
    r2 = clamp(y * 1.16 + 0.06)
    g2 = clamp(y * 1.00 + 0.02)
    b2 = clamp(y * 0.72 - 0.02)
    return highlight_roll(r2, 0.85, 0.2), highlight_roll(g2, 0.85, 0.2), highlight_roll(b2, 0.85, 0.2)


def lut_cyber_night_neon(r: float, g: float, b: float) -> tuple[float, float, float]:
    r2, g2, b2 = s_curve(r, 1.42), s_curve(g, 1.36), s_curve(b, 1.48)
    r2 = clamp(r2 * 0.92)
    g2 = clamp(g2 * 0.84)
    b2 = clamp(b2 * 1.10 + 0.04)
    r2, g2, b2 = split_tone(
        r2, g2, b2,
        shadow=(0.15, 0.10, 0.42),
        highlight=(0.85, 0.25, 0.70),
        amount=0.32,
        balance=0.42,
    )
    # Crush the toe slightly so neon mids pop.
    r2, g2, b2 = clamp(r2 * 1.04 - 0.04), clamp(g2 * 1.04 - 0.04), clamp(b2 * 1.04 - 0.03)
    return apply_sat(r2, g2, b2, 1.38)


def lut_cyber_night_violet(r: float, g: float, b: float) -> tuple[float, float, float]:
    r2, g2, b2 = s_curve(r, 1.28), s_curve(g, 1.22), s_curve(b, 1.34)
    r2, g2, b2 = temperature_tint(r2, g2, b2, temp=-0.35, tint=0.7)
    r2 = clamp(r2 * 0.95 + 0.06)
    b2 = clamp(b2 * 1.16 + 0.05)
    g2 = clamp(g2 * 0.88)
    r2, g2, b2 = apply_sat(r2, g2, b2, 1.22)
    return shadow_lift(r2, 0.02), shadow_lift(g2, 0.0), shadow_lift(b2, 0.03)


def lut_cyber_night_sodium(r: float, g: float, b: float) -> tuple[float, float, float]:
    r2, g2, b2 = s_curve(r, 1.26), s_curve(g, 1.20), s_curve(b, 1.30)
    r2, g2, b2 = split_tone(
        r2, g2, b2,
        shadow=(0.12, 0.28, 0.42),
        highlight=(0.90, 0.62, 0.18),
        amount=0.30,
        balance=0.40,
    )
    r2 = clamp(r2 * 1.10 + 0.03)
    g2 = clamp(g2 * 1.02)
    b2 = clamp(b2 * 0.78 - 0.02)
    return apply_sat(r2, g2, b2, 1.12)


def lut_landscape_verdant(r: float, g: float, b: float) -> tuple[float, float, float]:
    r2, g2, b2 = s_curve(r, 1.20), s_curve(g, 1.32), s_curve(b, 1.24)
    green = clamp((g2 - r2) * 1.6)
    r2 = clamp(r2 * 0.88)
    g2 = clamp(g2 * (1.16 + 0.18 * green) + 0.02)
    b2 = clamp(b2 * 1.14 + 0.04)
    return apply_sat(r2, g2, b2, 1.26)


def lut_landscape_golden_hour(r: float, g: float, b: float) -> tuple[float, float, float]:
    r2, g2, b2 = temperature_tint(r, g, b, temp=1.15, tint=0.05)
    r2, g2, b2 = (
        shadow_lift(s_curve(r2, 1.12), 0.05),
        shadow_lift(s_curve(g2, 1.08), 0.04),
        shadow_lift(s_curve(b2, 1.10), 0.02),
    )
    r2 = clamp(r2 * 1.08 + 0.02)
    b2 = clamp(b2 * 0.84 - 0.02)
    r2, g2, b2 = apply_sat(r2, g2, b2, 1.10)
    return highlight_roll(r2, 0.70, 0.55), highlight_roll(g2, 0.72, 0.5), highlight_roll(b2, 0.74, 0.45)


def lut_soft_pastel_morning(r: float, g: float, b: float) -> tuple[float, float, float]:
    def air(x: float) -> float:
        return clamp(x * 0.62 + 0.24)

    r2, g2, b2 = air(r), air(g), air(b)
    r2 = clamp(r2 + 0.10)
    g2 = clamp(g2 + 0.11)
    b2 = clamp(b2 * 0.72)
    r2, g2, b2 = temperature_tint(r2, g2, b2, temp=1.35, tint=-0.45)
    return apply_sat(r2, g2, b2, 0.58)


def lut_mono_classic(r: float, g: float, b: float) -> tuple[float, float, float]:
    y = s_curve(luma(r, g, b), 1.22)
    return y, y, y


def lut_mono_high_key(r: float, g: float, b: float) -> tuple[float, float, float]:
    y = luma(r, g, b)
    y = clamp(s_curve(y, 0.82) * 0.86 + 0.16)
    y = highlight_roll(y, 0.78, 0.4)
    return y, y, y


def lut_mono_ink_contrast(r: float, g: float, b: float) -> tuple[float, float, float]:
    # Heavier red contribution for dramatic ink separation.
    y = clamp(0.42 * r + 0.48 * g + 0.10 * b)
    y = s_curve(y, 1.72)
    y = clamp(y * 1.06 - 0.04)
    return y, y, y


SWATCH_PROBES = {
    "black": [0.0, 0.0, 0.0],
    "white": [1.0, 1.0, 1.0],
    "gray20": [0.2, 0.2, 0.2],
    "gray50": [0.5, 0.5, 0.5],
    "gray85": [0.85, 0.85, 0.85],
    "skin": [0.76, 0.58, 0.48],
    "sky": [0.15, 0.35, 0.75],
    "foliage": [0.20, 0.55, 0.22],
    "red": [1.0, 0.0, 0.0],
    "green": [0.0, 1.0, 0.0],
    "blue": [0.0, 0.0, 1.0],
    "sand": [0.90, 0.80, 0.20],
}


LUTS = [
    {
        "id": "lut.neutral-calibration",
        "file": "luts/neutral-calibration.cube",
        "title": "Studio Neutral Calibration",
        "label": "Neutral calibration",
        "style": "neutral",
        "subcategory": "calibration",
        "tags": ["identity", "technical", "calibration"],
        "fn": lut_neutral,
    },
    {
        "id": "lut.shadow-lift-calibration",
        "file": "luts/shadow-lift-calibration.cube",
        "title": "Studio Shadow Lift Calibration",
        "label": "Shadow lift calibration",
        "style": "shadowLift",
        "subcategory": "calibration",
        "tags": ["shadows", "technical", "calibration"],
        "fn": lut_shadow_lift_calibration,
    },
    {
        "id": "lut.highlight-roll-calibration",
        "file": "luts/highlight-roll-calibration.cube",
        "title": "Studio Highlight Roll Calibration",
        "label": "Highlight roll calibration",
        "style": "highlightRoll",
        "subcategory": "calibration",
        "tags": ["highlights", "technical", "calibration"],
        "fn": lut_highlight_roll_calibration,
    },
    {
        "id": "lut.warm-cinema",
        "file": "luts/warm-cinema.cube",
        "title": "Studio Warm Cinema",
        "label": "Warm cinema",
        "style": "warmCinema",
        "subcategory": "cinema",
        "tags": ["warm", "cinema", "story"],
        "fn": lut_warm_cinema,
    },
    {
        "id": "lut.film-high-contrast",
        "file": "luts/film-high-contrast.cube",
        "title": "Studio Film High Contrast",
        "label": "Film high contrast",
        "style": "filmHighContrast",
        "subcategory": "cinema",
        "tags": ["contrast", "cinema", "print"],
        "fn": lut_film_high_contrast,
    },
    {
        "id": "lut.teal-amber-cinema",
        "file": "luts/teal-amber-cinema.cube",
        "title": "Studio Teal Amber Cinema",
        "label": "Teal amber cinema",
        "style": "tealAmberCinema",
        "subcategory": "cinema",
        "tags": ["teal", "amber", "cinema"],
        "fn": lut_teal_amber_cinema,
    },
    {
        "id": "lut.bleach-bypass-cinema",
        "file": "luts/bleach-bypass-cinema.cube",
        "title": "Studio Bleach Bypass Cinema",
        "label": "Bleach bypass cinema",
        "style": "bleachBypassCinema",
        "subcategory": "cinema",
        "tags": ["silver", "desaturated", "cinema"],
        "fn": lut_bleach_bypass_cinema,
    },
    {
        "id": "lut.portrait-clear",
        "file": "luts/portrait-clear.cube",
        "title": "Studio Portrait Clear",
        "label": "Portrait clear",
        "style": "portraitClear",
        "subcategory": "portrait",
        "tags": ["skin", "clear", "portrait"],
        "fn": lut_portrait_clear,
    },
    {
        "id": "lut.portrait-soft-glow",
        "file": "luts/portrait-soft-glow.cube",
        "title": "Studio Portrait Soft Glow",
        "label": "Portrait soft glow",
        "style": "portraitSoftGlow",
        "subcategory": "portrait",
        "tags": ["soft", "glow", "portrait"],
        "fn": lut_portrait_soft_glow,
    },
    {
        "id": "lut.portrait-studio-key",
        "file": "luts/portrait-studio-key.cube",
        "title": "Studio Portrait Key Light",
        "label": "Portrait studio key",
        "style": "portraitStudioKey",
        "subcategory": "portrait",
        "tags": ["studio", "key-light", "portrait"],
        "fn": lut_portrait_studio_key,
    },
    {
        "id": "lut.vintage-print-fade",
        "file": "luts/vintage-print-fade.cube",
        "title": "Studio Vintage Print Fade",
        "label": "Vintage print fade",
        "style": "vintagePrintFade",
        "subcategory": "vintageFilm",
        "tags": ["fade", "paper", "vintage"],
        "fn": lut_vintage_print_fade,
    },
    {
        "id": "lut.vintage-cross-process",
        "file": "luts/vintage-cross-process.cube",
        "title": "Studio Vintage Cross Process",
        "label": "Vintage cross process",
        "style": "vintageCrossProcess",
        "subcategory": "vintageFilm",
        "tags": ["cross-process", "shifted", "vintage"],
        "fn": lut_vintage_cross_process,
    },
    {
        "id": "lut.vintage-sepia-tone",
        "file": "luts/vintage-sepia-tone.cube",
        "title": "Studio Vintage Sepia Tone",
        "label": "Vintage sepia tone",
        "style": "vintageSepiaTone",
        "subcategory": "vintageFilm",
        "tags": ["sepia", "mono-warm", "vintage"],
        "fn": lut_vintage_sepia_tone,
    },
    {
        "id": "lut.cyber-night-neon",
        "file": "luts/cyber-night-neon.cube",
        "title": "Studio Cyber Night Neon",
        "label": "Cyber night neon",
        "style": "cyberNightNeon",
        "subcategory": "cyberNight",
        "tags": ["neon", "night", "magenta"],
        "fn": lut_cyber_night_neon,
    },
    {
        "id": "lut.cyber-night-violet",
        "file": "luts/cyber-night-violet.cube",
        "title": "Studio Cyber Night Violet",
        "label": "Cyber night violet",
        "style": "cyberNightViolet",
        "subcategory": "cyberNight",
        "tags": ["violet", "night", "cool"],
        "fn": lut_cyber_night_violet,
    },
    {
        "id": "lut.cyber-night-sodium",
        "file": "luts/cyber-night-sodium.cube",
        "title": "Studio Cyber Night Sodium",
        "label": "Cyber night sodium",
        "style": "cyberNightSodium",
        "subcategory": "cyberNight",
        "tags": ["sodium", "street", "night"],
        "fn": lut_cyber_night_sodium,
    },
    {
        "id": "lut.cool-documentary",
        "file": "luts/cool-documentary.cube",
        "title": "Studio Cool Documentary",
        "label": "Cool documentary",
        "style": "coolDocumentary",
        "subcategory": "landscape",
        "tags": ["cool", "documentary", "landscape"],
        "fn": lut_cool_documentary,
    },
    {
        "id": "lut.landscape-verdant",
        "file": "luts/landscape-verdant.cube",
        "title": "Studio Landscape Verdant",
        "label": "Landscape verdant",
        "style": "landscapeVerdant",
        "subcategory": "landscape",
        "tags": ["green", "foliage", "landscape"],
        "fn": lut_landscape_verdant,
    },
    {
        "id": "lut.landscape-golden-hour",
        "file": "luts/landscape-golden-hour.cube",
        "title": "Studio Landscape Golden Hour",
        "label": "Landscape golden hour",
        "style": "landscapeGoldenHour",
        "subcategory": "landscape",
        "tags": ["warm", "golden", "landscape"],
        "fn": lut_landscape_golden_hour,
    },
    {
        "id": "lut.soft-japanese",
        "file": "luts/soft-japanese.cube",
        "title": "Studio Soft Japanese",
        "label": "Soft Japanese",
        "style": "softJapanese",
        "subcategory": "japaneseSoft",
        "tags": ["soft", "pastel", "air"],
        "fn": lut_soft_japanese,
    },
    {
        "id": "lut.soft-pastel-morning",
        "file": "luts/soft-pastel-morning.cube",
        "title": "Studio Soft Pastel Morning",
        "label": "Soft pastel morning",
        "style": "softPastelMorning",
        "subcategory": "japaneseSoft",
        "tags": ["morning", "pastel", "air"],
        "fn": lut_soft_pastel_morning,
    },
    {
        "id": "lut.mono-classic",
        "file": "luts/mono-classic.cube",
        "title": "Studio Mono Classic",
        "label": "Mono classic",
        "style": "monoClassic",
        "subcategory": "monoArt",
        "tags": ["black-and-white", "classic", "mono"],
        "fn": lut_mono_classic,
    },
    {
        "id": "lut.mono-high-key",
        "file": "luts/mono-high-key.cube",
        "title": "Studio Mono High Key",
        "label": "Mono high key",
        "style": "monoHighKey",
        "subcategory": "monoArt",
        "tags": ["black-and-white", "high-key", "mono"],
        "fn": lut_mono_high_key,
    },
    {
        "id": "lut.mono-ink-contrast",
        "file": "luts/mono-ink-contrast.cube",
        "title": "Studio Mono Ink Contrast",
        "label": "Mono ink contrast",
        "style": "monoInkContrast",
        "subcategory": "monoArt",
        "tags": ["black-and-white", "ink", "contrast"],
        "fn": lut_mono_ink_contrast,
    },
]


def write_cube(path, title: str, fn) -> bytes:
    lines = [
        f'TITLE "{title}"',
        f"LUT_3D_SIZE {LUT_SIZE}",
        "DOMAIN_MIN 0.0 0.0 0.0",
        "DOMAIN_MAX 1.0 1.0 1.0",
    ]
    denom = LUT_SIZE - 1
    for b in range(LUT_SIZE):
        for g in range(LUT_SIZE):
            for r in range(LUT_SIZE):
                R, G, B = fn(r / denom, g / denom, b / denom)
                lines.append(f"{R:.6f} {G:.6f} {B:.6f}")
    data = ("\n".join(lines) + "\n").encode("ascii")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    return data


def trilinear(fn, r: float, g: float, b: float) -> tuple[float, float, float]:
    n = LUT_SIZE - 1

    def coord(x: float):
        x = clamp(x) * n
        i0 = int(math.floor(x))
        if i0 >= n:
            return n, n, 0.0
        return i0, i0 + 1, x - i0

    r0, r1, rf = coord(r)
    g0, g1, gf = coord(g)
    b0, b1, bf = coord(b)

    def at(ri, gi, bi):
        return fn(ri / n, gi / n, bi / n)

    c000, c100 = at(r0, g0, b0), at(r1, g0, b0)
    c010, c110 = at(r0, g1, b0), at(r1, g1, b0)
    c001, c101 = at(r0, g0, b1), at(r1, g0, b1)
    c011, c111 = at(r0, g1, b1), at(r1, g1, b1)

    def lerp(a, b, t):
        return a + (b - a) * t

    out = []
    for i in range(3):
        c00 = lerp(c000[i], c100[i], rf)
        c10 = lerp(c010[i], c110[i], rf)
        c01 = lerp(c001[i], c101[i], rf)
        c11 = lerp(c011[i], c111[i], rf)
        out.append(lerp(lerp(c00, c10, gf), lerp(c01, c11, gf), bf))
    return out[0], out[1], out[2]


SAMPLE_POINTS = [
    (0.0, 0.0, 0.0),
    (1.0, 1.0, 1.0),
    (0.5, 0.5, 0.5),
    (0.5, 0.25, 0.75),
    (0.25, 0.5, 0.125),
    (1 / 16, 5 / 16, 11 / 16),
]


def lut_swatches(fn) -> list[dict]:
    swatches = []
    for name, rgb in SWATCH_PROBES.items():
        out = trilinear(fn, *rgb)
        swatches.append({
            "name": name,
            "in": rgb,
            "out": [round(c, 6) for c in out],
        })
    return swatches


def assert_luts_distinct(min_distance: float = 0.15) -> float:
    """Fail the build if two LUTs lack a clearly visible probe difference."""
    sigs = []
    for spec in LUTS:
        samples = {name: trilinear(spec["fn"], *rgb) for name, rgb in SWATCH_PROBES.items()}
        sigs.append((spec["id"], samples))
    worst = 999.0
    pair = ("", "")
    for i, (a, sa) in enumerate(sigs):
        for b, sb in sigs[i + 1 :]:
            dist = 0.0
            for name, va in sa.items():
                d = math.sqrt(sum((va[k] - sb[name][k]) ** 2 for k in range(3)))
                if d > dist:
                    dist = d
            if dist < worst:
                worst = dist
                pair = (a, b)
            if dist < min_distance:
                raise SystemExit(f"LUT {a} too similar to {b}: max RGB distance={dist:.4f}")
    return worst
