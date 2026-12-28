import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'color_lut.dart';
import 'color_math.dart';
import 'color_wheels.dart';
import 'curves.dart';
import 'hsl_secondary.dart';
import 'matrix.dart';

/// Error code thrown when an active (non-bypassed, strength > 0) LUT stage
/// carries a `cubeText` that `prefab.CubeLut.parseText` would reject.
const clipColorGradeLutInvalid = 'CLIP_COLOR_GRADE_LUT_INVALID';

/// Whitelist of per-clip professional color grading keys carried in
/// `NormalizedTimelineSnapshot.clipColorGradesByClipId`.
const Set<String> clipColorGradeWhitelistKeys = {
  'inputLut',
  'creativeLut',
  'outputLut',
  'inputLutData',
  'creativeLutData',
  'outputLutData',
  'inputLutBypass',
  'creativeLutBypass',
  'outputLutBypass',
  'inputLutStrength',
  'creativeLutStrength',
  'outputLutStrength',
  'lift',
  'gamma',
  'gain',
  'liftR',
  'liftG',
  'liftB',
  'gammaR',
  'gammaG',
  'gammaB',
  'gainR',
  'gainG',
  'gainB',
  'hue',
  'saturation',
  'lightness',
  'rgbCurve',
  'lumaCurvePoints',
  'redCurvePoints',
  'greenCurvePoints',
  'blueCurvePoints',
};

/// Deep-copy only whitelisted color grading keys from a single clip config map.
Map<String, dynamic> extractClipColorGradeWhitelist(Map<dynamic, dynamic> raw) {
  final out = <String, dynamic>{};
  for (final key in clipColorGradeWhitelistKeys) {
    if (!raw.containsKey(key)) continue;
    final value = raw[key];
    if (value == null) continue;
    if (key.endsWith('Data')) {
      if (value is Map) {
        final copy = <String, dynamic>{};
        if (value['cubeText'] is String) {
          copy['cubeText'] = value['cubeText'] as String;
        }
        if (value['name'] is String) {
          copy['name'] = value['name'] as String;
        }
        if (value['size'] is num) {
          copy['size'] = value['size'];
        }
        if (copy.isNotEmpty) {
          out[key] = copy;
        }
      }
      continue;
    }
    if (key.endsWith('CurvePoints')) {
      if (value is List) {
        final pts = <Map<String, double>>[];
        for (final item in value) {
          if (item is Map && item['x'] is num && item['y'] is num) {
            pts.add({
              'x': (item['x'] as num).toDouble(),
              'y': (item['y'] as num).toDouble(),
            });
          }
        }
        if (pts.isNotEmpty) {
          out[key] = pts;
        }
      }
      continue;
    }
    if (value is String || value is num || value is bool) {
      out[key] = value;
    }
  }
  return out;
}

/// Extract whitelisted per-clip color grading configs from a
/// `professionalData['clips']` map. Returns `null` when no clip has any
/// non-empty whitelisted config.
Map<String, Map<String, dynamic>>? extractClipColorGradesByClipId(
  Object? clipsRaw, {
  Set<String>? clipIds,
}) {
  if (clipsRaw is! Map || clipsRaw.isEmpty) return null;
  final out = <String, Map<String, dynamic>>{};
  for (final entry in clipsRaw.entries) {
    final key = entry.key;
    final value = entry.value;
    if (key is! String || value is! Map) continue;
    if (clipIds != null && !clipIds.contains(key)) continue;
    final filtered = extractClipColorGradeWhitelist(value);
    if (filtered.isNotEmpty) {
      out[key] = filtered;
    }
  }
  return out.isEmpty ? null : out;
}

/// Immutable specification for one LUT stage (Input / Creative / Output).
final class ClipLutStageSpec {
  const ClipLutStageSpec({
    this.preset = 'identity',
    this.cubeText,
    this.bypass = false,
    this.strength = 1.0,
  });

  final String preset;
  final String? cubeText;
  final bool bypass;
  final double strength;

  /// True when this stage is bypassed, has strength <= 0, or is the identity
  /// preset with no `cubeText`. A `warm` preset (without `cubeText`) or any
  /// non-null `cubeText` when active is NOT identity.
  bool get isIdentity {
    if (bypass || !strength.isFinite || strength <= 0) return true;
    if (cubeText != null) return false;
    return preset != 'warm';
  }
}

/// Immutable per-clip color grading specification shared by the Color page
/// (`gradedPixels` / scopes), the program monitor, and desktop offline export.
///
/// Pure Dart and web-safe (no `dart:io`, no Flutter dependency).
final class ClipColorGradeSpec {
  ClipColorGradeSpec({
    this.inputLut = const ClipLutStageSpec(),
    this.creativeLut = const ClipLutStageSpec(),
    this.outputLut = const ClipLutStageSpec(),
    this.wheels = ColorWheelsNode.identity,
    this.hueShift = 0.0,
    this.saturationGain = 1.0,
    this.luminanceGain = 1.0,
    List<CurveControlPoint>? lumaCurvePoints,
    List<CurveControlPoint>? redCurvePoints,
    List<CurveControlPoint>? greenCurvePoints,
    List<CurveControlPoint>? blueCurvePoints,
  }) : lumaCurvePoints = List<CurveControlPoint>.unmodifiable(
         lumaCurvePoints ?? _unitLine,
       ),
       redCurvePoints = List<CurveControlPoint>.unmodifiable(
         redCurvePoints ?? _unitLine,
       ),
       greenCurvePoints = List<CurveControlPoint>.unmodifiable(
         greenCurvePoints ?? _unitLine,
       ),
       blueCurvePoints = List<CurveControlPoint>.unmodifiable(
         blueCurvePoints ?? _unitLine,
       );

  static const List<CurveControlPoint> _unitLine = [
    CurveControlPoint(0, 0),
    CurveControlPoint(1, 1),
  ];

  static const List<CurveControlPoint> _contrastFallbackLine = [
    CurveControlPoint(0, 0),
    CurveControlPoint(0.5, 0.6),
    CurveControlPoint(1, 1),
  ];

  // Matches ProfessionalWorkbenchController / ColorWheelGroupSpec bounds.
  static const double _liftMin = -0.2;
  static const double _liftMax = 0.2;
  static const double _gammaMin = 0.2;
  static const double _gammaMax = 2.0;
  static const double _gainMin = 0.0;
  static const double _gainMax = 2.0;

  factory ClipColorGradeSpec.fromProfessionalClipConfig(
    Map<String, dynamic> config,
  ) {
    double readNum(String key, double fallback) {
      final raw = config[key];
      if (raw is num) {
        final v = raw.toDouble();
        if (v.isFinite) return v;
      }
      return fallback;
    }

    String readText(String key, String fallback) {
      final raw = config[key];
      return raw is String ? raw : fallback;
    }

    ClipLutStageSpec readStage(String stage) {
      final stored = config['${stage}Data'];
      String? cubeText;
      if (stored is Map && stored['cubeText'] is String) {
        cubeText = stored['cubeText'] as String;
      }
      final bypass = config['${stage}Bypass'] == true;
      final strength = readNum('${stage}Strength', 1.0).clamp(0.0, 1.0);
      return ClipLutStageSpec(
        preset: readText(stage, 'identity'),
        cubeText: cubeText,
        bypass: bypass,
        strength: strength,
      );
    }

    double wheelChannel(
      String group,
      String channel,
      double defaultMaster,
      double min,
      double max,
    ) {
      final master = readNum(group, defaultMaster);
      final offset = readNum('$group$channel', 0.0);
      return (master + offset).clamp(min, max).toDouble();
    }

    List<CurveControlPoint> readCurve(String key) {
      final raw = config[key];
      if (raw is List && raw.isNotEmpty) {
        final pts = <CurveControlPoint>[];
        for (final item in raw) {
          if (item is Map && item['x'] is num && item['y'] is num) {
            final x = (item['x'] as num).toDouble();
            final y = (item['y'] as num).toDouble();
            if (x.isFinite && y.isFinite) {
              pts.add(CurveControlPoint(x, y));
            }
          }
        }
        if (pts.length >= 2) {
          pts.sort((a, b) => a.x.compareTo(b.x));
          return pts;
        }
      }
      if (key == 'lumaCurvePoints' && readText('rgbCurve', 'linear') == 'contrast') {
        return _contrastFallbackLine;
      }
      return _unitLine;
    }

    final wheels = ColorWheelsNode(
      lift: Rgb(
        wheelChannel('lift', 'R', 0.0, _liftMin, _liftMax),
        wheelChannel('lift', 'G', 0.0, _liftMin, _liftMax),
        wheelChannel('lift', 'B', 0.0, _liftMin, _liftMax),
      ),
      gamma: Rgb(
        wheelChannel('gamma', 'R', 1.0, _gammaMin, _gammaMax),
        wheelChannel('gamma', 'G', 1.0, _gammaMin, _gammaMax),
        wheelChannel('gamma', 'B', 1.0, _gammaMin, _gammaMax),
      ),
      gain: Rgb(
        wheelChannel('gain', 'R', 1.0, _gainMin, _gainMax),
        wheelChannel('gain', 'G', 1.0, _gainMin, _gainMax),
        wheelChannel('gain', 'B', 1.0, _gainMin, _gainMax),
      ),
    );

    return ClipColorGradeSpec(
      inputLut: readStage('inputLut'),
      creativeLut: readStage('creativeLut'),
      outputLut: readStage('outputLut'),
      wheels: wheels,
      hueShift: readNum('hue', 0.0),
      saturationGain: readNum('saturation', 1.0),
      luminanceGain: readNum('lightness', 1.0),
      lumaCurvePoints: readCurve('lumaCurvePoints'),
      redCurvePoints: readCurve('redCurvePoints'),
      greenCurvePoints: readCurve('greenCurvePoints'),
      blueCurvePoints: readCurve('blueCurvePoints'),
    );
  }

  final ClipLutStageSpec inputLut;
  final ClipLutStageSpec creativeLut;
  final ClipLutStageSpec outputLut;
  final ColorWheelsNode wheels;
  final double hueShift;
  final double saturationGain;
  final double luminanceGain;
  final List<CurveControlPoint> lumaCurvePoints;
  final List<CurveControlPoint> redCurvePoints;
  final List<CurveControlPoint> greenCurvePoints;
  final List<CurveControlPoint> blueCurvePoints;

  bool get _hslIsIdentity =>
      hueShift == 0.0 && saturationGain == 1.0 && luminanceGain == 1.0;

  bool get _curvesAreIdentity =>
      _isUnitLine(lumaCurvePoints) &&
      _isUnitLine(redCurvePoints) &&
      _isUnitLine(greenCurvePoints) &&
      _isUnitLine(blueCurvePoints);

  /// True only when every stage is effectively identity.
  /// Both the `warm` preset (when active without `cubeText`) and the
  /// `rgbCurve=contrast` fallback (when `lumaCurvePoints` has < 2 valid points)
  /// return `false`.
  bool get isIdentity =>
      inputLut.isIdentity &&
      creativeLut.isIdentity &&
      outputLut.isIdentity &&
      wheels.isNeutral &&
      _hslIsIdentity &&
      _curvesAreIdentity;

  static bool _isUnitLine(List<CurveControlPoint> pts) =>
      pts.length == 2 &&
      pts[0].x == 0.0 &&
      pts[0].y == 0.0 &&
      pts[1].x == 1.0 &&
      pts[1].y == 1.0;
}

/// Apply [spec] to an interleaved RGBA8 pixel buffer in the canonical D4-r2
/// §3.2 pipeline order:
///   1. Input LUT
///   2. Color Wheels (Lift / Gamma / Gain)
///   3. HSL
///   4. Luma + RGB Curves
///   5. Creative LUT
///   6. Output LUT
///
/// Alpha is preserved unchanged. When [spec.isIdentity] is `true`, returns
/// [rgba] directly with zero pixel iteration overhead.
///
/// Throws `StudioException('CLIP_COLOR_GRADE_LUT_INVALID', stage)` when an
/// active LUT stage has a `cubeText` rejected by `prefab.CubeLut.parseText`.
Uint8List applyClipColorGradeToRgba8(Uint8List rgba, ClipColorGradeSpec spec) {
  if (spec.isIdentity) return rgba;

  final inputStage = _ResolvedLutStage.resolve(spec.inputLut, 'inputLut');
  final creativeStage = _ResolvedLutStage.resolve(
    spec.creativeLut,
    'creativeLut',
  );
  final outputStage = _ResolvedLutStage.resolve(spec.outputLut, 'outputLut');

  final applyWheels = !spec.wheels.isNeutral;
  final applyHsl = !spec._hslIsIdentity;
  final hsl = applyHsl
      ? HslSecondaryQualifier(
          hueShift: spec.hueShift,
          saturationGain: spec.saturationGain,
          luminanceGain: spec.luminanceGain,
        )
      : null;
  final applyCurves = !spec._curvesAreIdentity;
  final curves = applyCurves
      ? RgbLumaCurvesNode(
          luma: MonotoneCubicSpline(spec.lumaCurvePoints),
          red: MonotoneCubicSpline(spec.redCurvePoints),
          green: MonotoneCubicSpline(spec.greenCurvePoints),
          blue: MonotoneCubicSpline(spec.blueCurvePoints),
        )
      : null;

  final out = Uint8List(rgba.length);
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    var rgb = Rgb(
      rgba[i] / 255.0,
      rgba[i + 1] / 255.0,
      rgba[i + 2] / 255.0,
    );
    rgb = inputStage.apply(rgb);
    if (applyWheels) {
      rgb = spec.wheels.evaluate(rgb);
    }
    if (hsl != null) {
      rgb = hsl.evaluate(rgb);
    }
    if (curves != null) {
      rgb = curves.evaluate(rgb);
    }
    rgb = creativeStage.apply(rgb);
    rgb = outputStage.apply(rgb);
    out[i] = toByte(rgb.r);
    out[i + 1] = toByte(rgb.g);
    out[i + 2] = toByte(rgb.b);
    out[i + 3] = rgba[i + 3];
  }
  return out;
}

final class _ResolvedLutStage {
  const _ResolvedLutStage._(this.lut, this.strength);

  static const _identity = _ResolvedLutStage._(null, 0.0);

  final ColorLut? lut;
  final double strength;

  static _ResolvedLutStage resolve(ClipLutStageSpec stage, String stageName) {
    if (stage.bypass || !stage.strength.isFinite || stage.strength <= 0) {
      return _identity;
    }
    final text = stage.cubeText;
    if (text != null) {
      final parsed = _parsePrefabCompatibleCubeLut(text, stageName);
      return _ResolvedLutStage._(parsed, stage.strength.clamp(0.0, 1.0));
    }
    if (stage.preset == 'warm') {
      return _ResolvedLutStage._(
        ColorLut1d.fromMapper((r, g, b) => Rgb(r * 1.08, g, b * 0.9)),
        stage.strength.clamp(0.0, 1.0),
      );
    }
    return _identity;
  }

  Rgb apply(Rgb input) {
    final table = lut;
    if (table == null || strength <= 0) return input;
    final graded = table.transform(input);
    if (strength >= 1.0) return graded;
    return lerpRgb(input, graded, strength);
  }
}

/// Parses `.cube` text with the exact acceptance rules of
/// `studio_prefab_assets`'s `CubeLut.parseText`, without depending on
/// `studio_prefab_assets` (which depends on Flutter).
///
/// Specifically:
/// - Comments (`#...`) and blank lines are ignored.
/// - Duplicate `TITLE`, `LUT_3D_SIZE`, `DOMAIN_MIN`, `DOMAIN_MAX` are accepted
///   (last value wins).
/// - Other alphabetic headers (such as `LUT_3D_INPUT_RANGE`) are ignored.
/// - `LUT_1D_SIZE` alongside a valid `LUT_3D_SIZE` and complete 3D table is
///   accepted; `LUT_1D_SIZE` without a valid `LUT_3D_SIZE` is rejected.
/// - Any text rejected by `CubeLut.parseText` throws
///   `StudioException(clipColorGradeLutInvalid, stage)`.
ColorLut3d _parsePrefabCompatibleCubeLut(String text, String stage) {
  var size = 0;
  var domainMin = <double>[0.0, 0.0, 0.0];
  var domainMax = <double>[1.0, 1.0, 1.0];
  final values = <double>[];
  var saw1d = false;

  for (final raw in text.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    final upper = line.toUpperCase();
    if (upper.startsWith('TITLE')) {
      continue;
    }
    if (upper.startsWith('LUT_1D_SIZE')) {
      saw1d = true;
      continue;
    }
    if (upper.startsWith('LUT_3D_SIZE')) {
      size = int.tryParse(line.split(RegExp(r'\s+')).last) ?? 0;
      continue;
    }
    if (upper.startsWith('DOMAIN_MIN')) {
      domainMin = _parsePrefabTriple(line, stage);
      continue;
    }
    if (upper.startsWith('DOMAIN_MAX')) {
      domainMax = _parsePrefabTriple(line, stage);
      continue;
    }
    if (RegExp(r'^[A-Za-z]').hasMatch(line)) {
      // Ignore other headers such as LUT_3D_INPUT_RANGE.
      continue;
    }
    values.addAll(_parsePrefabTriple(line, stage));
  }

  if (saw1d && size == 0) {
    throw StudioException(clipColorGradeLutInvalid, stage);
  }
  if (size < 2 || size > 65) {
    throw StudioException(clipColorGradeLutInvalid, stage);
  }
  final expected = size * size * size * 3;
  if (values.length != expected) {
    throw StudioException(clipColorGradeLutInvalid, stage);
  }
  for (final value in values) {
    if (!value.isFinite) {
      throw StudioException(clipColorGradeLutInvalid, stage);
    }
  }
  if (domainMin.length != 3 || domainMax.length != 3) {
    throw StudioException(clipColorGradeLutInvalid, stage);
  }
  for (var i = 0; i < 3; i++) {
    if (!(domainMin[i] < domainMax[i]) ||
        !domainMin[i].isFinite ||
        !domainMax[i].isFinite) {
      throw StudioException(clipColorGradeLutInvalid, stage);
    }
  }
  return ColorLut3d(
    size: size,
    table: Float64List.fromList(values),
    domainMin: domainMin,
    domainMax: domainMax,
  );
}

List<double> _parsePrefabTriple(String line, String stage) {
  final parts = line
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty && !RegExp(r'^[A-Za-z_]').hasMatch(part))
      .toList();
  if (parts.length < 3) {
    throw StudioException(clipColorGradeLutInvalid, stage);
  }
  final values = [
    for (var i = parts.length - 3; i < parts.length; i++)
      double.tryParse(parts[i]) ?? double.nan,
  ];
  if (values.any((value) => !value.isFinite)) {
    throw StudioException(clipColorGradeLutInvalid, stage);
  }
  return values;
}
