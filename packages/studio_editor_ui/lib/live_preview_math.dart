/// Deterministic live-preview math for admitted LUTs, transitions, and
/// keyframes. This library does not import dart:io and can be used by
/// Linux and Web. It reuses CubeLut trilinear sampling and the official
/// s8f incomingLuma formula (`lumaWipeWeight`). It does not invent
/// bezier interpolation, colorBasic animation, maskWipe, assetLuma,
/// assetAlpha, or a GPU/WebGPU backend.
library;

import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/luma_wipe.dart';
import 'package:studio_prefab_assets/lut_cube.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';

export 'package:studio_editor_ui/workbench_motion_language.dart'
    show motionTechniqueUnsupported;

/// Linear Rec.709 RGB triple in 0..1. Used as the working space for
/// LUT mixing and for the s8f incomingLuma path.
final class LiveRgb {
  const LiveRgb(this.r, this.g, this.b);

  final double r, g, b;

  List<double> get channels => [r, g, b];

  LiveRgb clamp01() => LiveRgb(
    r.clamp(0.0, 1.0).toDouble(),
    g.clamp(0.0, 1.0).toDouble(),
    b.clamp(0.0, 1.0).toDouble(),
  );

  @override
  bool operator ==(Object other) =>
      other is LiveRgb && other.r == r && other.g == g && other.b == b;

  @override
  int get hashCode => Object.hash(r, g, b);

  int get packedArgb {
    final c = clamp01();
    return (0xFF << 24) |
        (_ch(c.r) << 16) |
        (_ch(c.g) << 8) |
        _ch(c.b);
  }
}

int _ch(double v) => (v.clamp(0.0, 1.0) * 255).round();

LiveRgb liveRgbLerp(LiveRgb a, LiveRgb b, double t) {
  final u = t.clamp(0.0, 1.0).toDouble();
  return LiveRgb(
    a.r + (b.r - a.r) * u,
    a.g + (b.g - a.g) * u,
    a.b + (b.b - a.b) * u,
  );
}

/// Apply [lut] to [source] and mix back by [strength] in 0..1.
/// strength 0 returns the original; strength 1 returns the LUT sample.
LiveRgb applyLutStrength(LiveRgb source, CubeLut lut, double strength) {
  final mapped = lut.sample(source.r, source.g, source.b);
  return liveRgbLerp(
    source,
    LiveRgb(mapped[0], mapped[1], mapped[2]),
    strength,
  );
}

/// Before/after split-wipe. When [compareOriginal] is true the original
/// is always returned. Otherwise pixels with x/width < [split] (0..1)
/// show the original and the rest show [filtered].
LiveRgb splitCompareSample({
  required int x,
  required int width,
  required LiveRgb original,
  required LiveRgb filtered,
  required double split,
  required bool compareOriginal,
}) {
  if (compareOriginal || width <= 0) return original;
  final edge = (split.clamp(0.0, 1.0) * width);
  return x < edge ? original : filtered;
}

/// Linear dissolve. p=0 is all A; p=1 is all B.
LiveRgb dissolveBlend(LiveRgb a, LiveRgb b, double p) {
  final t = p.clamp(0.0, 1.0).toDouble();
  if (t <= 0) return a;
  if (t >= 1) return b;
  return liveRgbLerp(a, b, t);
}

/// s8f incomingLuma mix in linear Rec.709. p=0 is all A; p=1 is all B.
/// Softness must stay in [0.001, 0.5]. This path never falls back to
/// dissolve.
LiveRgb incomingLumaBlend({
  required LiveRgb a,
  required LiveRgb b,
  required double p,
  required double softness,
  required bool invert,
}) {
  if (!softness.isFinite ||
      softness < lumaWipeSoftnessMin ||
      softness > lumaWipeSoftnessMax) {
    throw StudioException(
      motionTechniqueUnsupported,
      'softness:$softness',
    );
  }
  final t = p.clamp(0.0, 1.0).toDouble();
  final w = lumaWipeWeight(
    p: t,
    red: b.r,
    green: b.g,
    blue: b.b,
    softness: softness,
    invert: invert,
  );
  if (t <= 0) return a;
  if (t >= 1) return b;
  return liveRgbLerp(a, b, w);
}

/// Admit only dissolve and incomingLuma. maskWipe / assetLuma /
/// assetAlpha and any other technique are refused with
/// MOTION_TECHNIQUE_UNSUPPORTED and are never silently rewritten as
/// dissolve.
void admitLiveTransitionTechnique(String technique) {
  const admitted = {'dissolve', 'incomingLuma', 'lumaWipe'};
  if (technique == 'maskWipe' ||
      technique == 'assetLuma' ||
      technique == 'assetAlpha' ||
      !admitted.contains(technique)) {
    MotionLanguagePolicy.refuseUnsupported(technique);
  }
}

AdmittedTransitionKind liveTransitionKindOrThrow(String technique) {
  admitLiveTransitionTechnique(technique);
  if (technique == 'incomingLuma' || technique == 'lumaWipe') {
    return AdmittedTransitionKind.incomingLuma;
  }
  return AdmittedTransitionKind.dissolve;
}

LiveRgb mixAdmittedTransition({
  required String technique,
  required LiveRgb a,
  required LiveRgb b,
  required double p,
  double softness = 0.1,
  bool invert = false,
}) {
  final kind = liveTransitionKindOrThrow(technique);
  switch (kind) {
    case AdmittedTransitionKind.dissolve:
      return dissolveBlend(a, b, p);
    case AdmittedTransitionKind.incomingLuma:
      return incomingLumaBlend(
        a: a,
        b: b,
        p: p,
        softness: softness,
        invert: invert,
      );
  }
}

/// Hold or linear interpolation of already-admitted keyframes.
/// bezier and any other interpolation name is refused.
double interpolateAdmittedKeyframes({
  required List<AdmittedKeyframeMark> marks,
  required double timeSeconds,
  required double defaultValue,
}) {
  if (marks.isEmpty) return defaultValue;
  final keys = [...marks]
    ..sort((a, b) => a.timeSeconds.compareTo(b.timeSeconds));
  for (final key in keys) {
    if ((key.timeSeconds - timeSeconds).abs() < 1e-12) {
      return key.value;
    }
  }
  if (timeSeconds <= keys.first.timeSeconds) return keys.first.value;
  if (timeSeconds >= keys.last.timeSeconds) return keys.last.value;
  for (var i = 0; i < keys.length - 1; i++) {
    final left = keys[i];
    final right = keys[i + 1];
    if (timeSeconds >= left.timeSeconds && timeSeconds < right.timeSeconds) {
      if (left.interpolation == AdmittedKeyframeInterpolation.hold) {
        return left.value;
      }
      final span = right.timeSeconds - left.timeSeconds;
      final t = span == 0 ? 0.0 : (timeSeconds - left.timeSeconds) / span;
      return left.value + (right.value - left.value) * t;
    }
  }
  return keys.last.value;
}

void admitKeyframeInterpolation(String name) {
  if (name != 'hold' && name != 'linear') {
    MotionLanguagePolicy.refuseUnsupported(name);
  }
}

/// WCAG 2 relative-luminance contrast ratio of two 0..1 display-referred
/// RGB triples. Used for the 4.5:1 caption honest check.
double contrastRatio(LiveRgb a, LiveRgb b) {
  final l1 = _relativeLuminance(a);
  final l2 = _relativeLuminance(b);
  final hi = l1 > l2 ? l1 : l2;
  final lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}

bool meetsContrast45(LiveRgb a, LiveRgb b) => contrastRatio(a, b) + 1e-9 >= 4.5;

double _relativeLuminance(LiveRgb c) {
  double lin(double channel) {
    final v = channel.clamp(0.0, 1.0).toDouble();
    return v <= 0.03928
        ? v / 12.92
        : ((v + 0.055) / 1.055) * ((v + 0.055) / 1.055) * ((v + 0.055) / 1.055);
  }

  return rec709LumaR * lin(c.r) + rec709LumaG * lin(c.g) + rec709LumaB * lin(c.b);
}

LiveRgb parseRgbHex(String hex) {
  final cleaned = hex.trim().replaceFirst('#', '').replaceFirst('0x', '');
  if (cleaned.length != 6) {
    throw StudioException(motionTechniqueUnsupported, 'rgb:$hex');
  }
  final value = int.parse(cleaned, radix: 16);
  return LiveRgb(
    ((value >> 16) & 0xFF) / 255.0,
    ((value >> 8) & 0xFF) / 255.0,
    (value & 0xFF) / 255.0,
  );
}

/// Deterministic reference chart: 8 color bars, a gray ramp, and a
/// bottom band of skin / sky / foliage chips plus a luma ramp that
/// incomingLuma can wipe against.
LiveRgb referencePatternPixel(int x, int y, int width, int height) {
  if (width <= 0 || height <= 0) return const LiveRgb(0, 0, 0);
  final u = (x + 0.5) / width;
  final v = (y + 0.5) / height;
  if (v < 0.42) {
    const bars = <LiveRgb>[
      LiveRgb(0.85, 0.85, 0.85),
      LiveRgb(0.85, 0.85, 0.12),
      LiveRgb(0.12, 0.85, 0.85),
      LiveRgb(0.12, 0.85, 0.12),
      LiveRgb(0.85, 0.12, 0.85),
      LiveRgb(0.85, 0.12, 0.12),
      LiveRgb(0.12, 0.12, 0.85),
      LiveRgb(0.06, 0.06, 0.06),
    ];
    final index = (u * bars.length).floor().clamp(0, bars.length - 1);
    return bars[index];
  }
  if (v < 0.68) {
    return LiveRgb(u, u, u);
  }
  if (u < 0.62) {
    const chips = <LiveRgb>[
      LiveRgb(0.76, 0.58, 0.48),
      LiveRgb(0.55, 0.36, 0.29),
      LiveRgb(0.22, 0.46, 0.78),
      LiveRgb(0.18, 0.58, 0.32),
      LiveRgb(0.95, 0.88, 0.22),
      LiveRgb(0.12, 0.12, 0.14),
    ];
    final index = (u / 0.62 * chips.length).floor().clamp(0, chips.length - 1);
    return chips[index];
  }
  final luma = ((u - 0.62) / 0.38).clamp(0.0, 1.0).toDouble();
  return LiveRgb(luma, luma, luma);
}

/// Incoming-leg pattern B used by the live transition canvas: a vertical
/// luma gradient so the s8f threshold visibly sweeps bright areas first.
LiveRgb transitionPatternA(int x, int y, int width, int height) {
  if (width <= 0 || height <= 0) return const LiveRgb(0.12, 0.16, 0.22);
  final u = (x + 0.5) / width;
  return LiveRgb(0.18 + 0.08 * u, 0.22 + 0.04 * u, 0.28);
}

LiveRgb transitionPatternB(int x, int y, int width, int height) {
  if (width <= 0 || height <= 0) return const LiveRgb(0.9, 0.9, 0.9);
  final v = (y + 0.5) / height;
  final luma = (1.0 - v).clamp(0.0, 1.0).toDouble();
  return LiveRgb(0.15 + 0.80 * luma, 0.55 + 0.40 * luma, 0.95 * luma + 0.12);
}

/// Rasterize the live LUT preview into packed ARGB rows. Useful for
/// deterministic unit tests and CustomPainter sampling.
Uint32List renderLutPreviewArgb({
  required int width,
  required int height,
  required CubeLut lut,
  required double strength,
  required double split,
  required bool compareOriginal,
}) {
  final out = Uint32List(width * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final original = referencePatternPixel(x, y, width, height);
      final filtered = applyLutStrength(original, lut, strength);
      final shown = splitCompareSample(
        x: x,
        width: width,
        original: original,
        filtered: filtered,
        split: split,
        compareOriginal: compareOriginal,
      );
      out[y * width + x] = shown.packedArgb;
    }
  }
  return out;
}

Uint32List renderTransitionPreviewArgb({
  required String technique,
  required int width,
  required int height,
  required double p,
  double softness = 0.1,
  bool invert = false,
}) {
  final out = Uint32List(width * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final a = transitionPatternA(x, y, width, height);
      final b = transitionPatternB(x, y, width, height);
      final mixed = mixAdmittedTransition(
        technique: technique,
        a: a,
        b: b,
        p: p,
        softness: softness,
        invert: invert,
      );
      out[y * width + x] = mixed.packedArgb;
    }
  }
  return out;
}

/// Small identity 3D LUT used by tests and as a fallback preview.
CubeLut identityCubeLut({int size = 2, String title = 'identity'}) {
  final table = Float64List(size * size * size * 3);
  var i = 0;
  final n = size - 1;
  for (var b = 0; b < size; b++) {
    for (var g = 0; g < size; g++) {
      for (var r = 0; r < size; r++) {
        table[i++] = r / n;
        table[i++] = g / n;
        table[i++] = b / n;
      }
    }
  }
  return CubeLut(
    title: title,
    size: size,
    domainMin: const [0, 0, 0],
    domainMax: const [1, 1, 1],
    table: table,
  );
}

/// Test LUT that scales each channel by the given gains.
CubeLut scaledCubeLut({
  required double red,
  required double green,
  required double blue,
  int size = 2,
  String title = 'scaled',
}) {
  final table = Float64List(size * size * size * 3);
  var i = 0;
  final n = size - 1;
  for (var b = 0; b < size; b++) {
    for (var g = 0; g < size; g++) {
      for (var r = 0; r < size; r++) {
        table[i++] = (r / n) * red;
        table[i++] = (g / n) * green;
        table[i++] = (b / n) * blue;
      }
    }
  }
  return CubeLut(
    title: title,
    size: size,
    domainMin: const [0, 0, 0],
    domainMax: const [1, 1, 1],
    table: table,
  );
}
