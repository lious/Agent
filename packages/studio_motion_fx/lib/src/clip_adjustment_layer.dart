import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'clip_motion_mask.dart';
import 'keyframes.dart';
import 'masks.dart';
import 'tracking.dart';

/// Error code for an invalid or damaged clip adjustment layer configuration.
const clipAdjustmentLayerInvalidCode = 'CLIP_ADJUSTMENT_LAYER_INVALID';

/// Structured exception thrown by [ClipAdjustmentLayerSpec] and adjustment
/// layer parsing so desktop and Web callers can map directly to
/// `StudioException(error.code)` without adding a `studio_contracts`
/// dependency to `studio_motion_fx`.
final class ClipAdjustmentLayerException implements Exception {
  const ClipAdjustmentLayerException(this.code, [this.detail])
      : assert(code == clipAdjustmentLayerInvalidCode);

  final String code;
  final String? detail;

  @override
  String toString() => detail == null
      ? 'ClipAdjustmentLayerException($code)'
      : 'ClipAdjustmentLayerException($code: $detail)';
}

/// Whitelist of per-clip professional adjustment layer keys carried in
/// `NormalizedTimelineSnapshot.clipAdjustmentLayersByClipId`.
const Set<String> clipAdjustmentLayerWhitelistKeys = {
  'adjustment',
  'lift',
  'curve',
  'mask',
  'feather',
  'maskInvert',
};

Object? _deepCopyJsonValue(Object? value) {
  if (value == null || value is bool || value is num || value is String) {
    return value;
  }
  if (value is List) {
    return [for (final item in value) _deepCopyJsonValue(item)];
  }
  if (value is Map) {
    return <String, dynamic>{
      for (final entry in value.entries)
        '${entry.key}': _deepCopyJsonValue(entry.value),
    };
  }
  return jsonDecode(jsonEncode(value));
}

/// Deep-copy only whitelisted adjustment-layer keys from a single clip config.
Map<String, dynamic> extractClipAdjustmentLayerWhitelist(
  Map<dynamic, dynamic> raw,
) {
  final out = <String, dynamic>{};
  for (final key in clipAdjustmentLayerWhitelistKeys) {
    if (!raw.containsKey(key)) continue;
    final value = raw[key];
    if (value == null) continue;
    if (key == 'curve') {
      out[key] = _deepCopyJsonValue(value);
      continue;
    }
    if (value is String || value is num || value is bool) {
      out[key] = value;
    } else {
      out[key] = _deepCopyJsonValue(value);
    }
  }
  return out;
}

/// Extract whitelisted per-clip adjustment-layer configs from a
/// `professionalData['clips']` map.
///
/// Entries with missing or `false` `adjustment` are omitted. Non-bool
/// `adjustment` values are passed through so parsing fails closed with
/// [clipAdjustmentLayerInvalidCode]. Returns `null` when no clip qualifies.
Map<String, Map<String, dynamic>>? extractClipAdjustmentLayersByClipId(
  Object? rawClips, {
  Set<String>? clipIds,
}) {
  if (rawClips is! Map || rawClips.isEmpty) return null;
  final out = <String, Map<String, dynamic>>{};
  for (final entry in rawClips.entries) {
    final key = entry.key;
    final value = entry.value;
    if (key is! String || value is! Map) continue;
    if (clipIds != null && !clipIds.contains(key)) continue;
    final rawAdj = value['adjustment'];
    if (rawAdj == null || rawAdj == false) continue;
    final filtered = extractClipAdjustmentLayerWhitelist(value);
    if (filtered.isNotEmpty) {
      out[key] = filtered;
    }
  }
  return out.isEmpty ? null : out;
}

/// Immutable per-clip specification for a CPU-evaluated adjustment layer
/// (`color.exposure`) with optional keyframed intensity and canvas-space mask.
final class ClipAdjustmentLayerSpec {
  const ClipAdjustmentLayerSpec({
    required this.enabled,
    required this.exposureStops,
    this.intensityTrack,
    this.masks,
  });

  final bool enabled;
  final double exposureStops;
  final KeyframeTrack? intensityTrack;
  final MaskStack? masks;

  factory ClipAdjustmentLayerSpec.fromProfessionalClipConfig(
    Map<String, dynamic> config,
  ) =>
      parseClipAdjustmentLayerSpec(config);

  /// Evaluate keyframed intensity at [localTimeSec], clamped to `[0.0, 1.0]`.
  double evaluateIntensity(double localTimeSec) {
    final track = intensityTrack;
    if (track == null) return 1.0;
    final t = localTimeSec.isFinite && localTimeSec > 0.0 ? localTimeSec : 0.0;
    return const KeyframeEvaluator().evaluate(track, t).clamp(0.0, 1.0);
  }

  /// True when the adjustment layer produces zero pixel change.
  bool get isIdentity => !enabled || exposureStops.abs() <= 1e-9;
}

/// Parse a per-clip professional config map into a [ClipAdjustmentLayerSpec].
///
/// Throws [ClipAdjustmentLayerException] with [clipAdjustmentLayerInvalidCode]
/// on any non-bool `adjustment`, non-finite `lift`, damaged `curve`, or
/// unknown/invalid `mask` / `feather`.
ClipAdjustmentLayerSpec parseClipAdjustmentLayerSpec(
  Map<String, dynamic> config,
) {
  final rawAdj = config['adjustment'];
  final bool enabled;
  if (rawAdj == null || rawAdj == false) {
    enabled = false;
  } else if (rawAdj == true) {
    enabled = true;
  } else {
    throw ClipAdjustmentLayerException(
      clipAdjustmentLayerInvalidCode,
      'adjustment must be a bool, got ${rawAdj.runtimeType}',
    );
  }

  final rawLift = config['lift'];
  final double exposureStops;
  if (rawLift == null) {
    exposureStops = 0.0;
  } else if (rawLift is num && rawLift.isFinite) {
    exposureStops = rawLift.toDouble().clamp(-4.0, 4.0);
  } else {
    throw ClipAdjustmentLayerException(
      clipAdjustmentLayerInvalidCode,
      'Invalid adjustment lift: $rawLift',
    );
  }

  final intensityTrack = _parseIntensityTrack(config['curve']);
  final masks = _parseMaskStack(config);

  return ClipAdjustmentLayerSpec(
    enabled: enabled,
    exposureStops: exposureStops,
    intensityTrack: intensityTrack,
    masks: masks,
  );
}

KeyframeTrack? _parseIntensityTrack(Object? rawCurve) {
  if (rawCurve == null) return null;
  if (rawCurve is! Map) {
    throw const ClipAdjustmentLayerException(
      clipAdjustmentLayerInvalidCode,
      'Adjustment curve config must be an object',
    );
  }

  // Legacy single-track format: top-level `keys` list.
  if (rawCurve['keys'] is List) {
    final rawProp = rawCurve['property'];
    if (rawProp != null && (rawProp is! String || rawProp.isEmpty)) {
      throw const ClipAdjustmentLayerException(
        clipAdjustmentLayerInvalidCode,
        'Legacy adjustment curve has invalid property',
      );
    }
    if (rawProp == null || rawProp == 'opacity') {
      try {
        return parseClipMotionCurveBucket(
          rawCurve,
          expectedProperty: 'opacity',
          requirePropertyMatch: false,
        );
      } on ClipMotionMaskException catch (error) {
        throw ClipAdjustmentLayerException(
          clipAdjustmentLayerInvalidCode,
          error.detail,
        );
      }
    }
    return null;
  }

  // Bucketed format: `curve['opacity']`.
  if (!rawCurve.containsKey('opacity') || rawCurve['opacity'] == null) {
    return null;
  }
  try {
    return parseClipMotionCurveBucket(
      rawCurve['opacity'],
      expectedProperty: 'opacity',
      requirePropertyMatch: true,
    );
  } on ClipMotionMaskException catch (error) {
    throw ClipAdjustmentLayerException(
      clipAdjustmentLayerInvalidCode,
      error.detail,
    );
  }
}

MaskStack? _parseMaskStack(Map<String, dynamic> config) {
  final rawMask = config['mask'];
  if (rawMask == null) return null;
  if (rawMask is! String) {
    throw ClipAdjustmentLayerException(
      clipAdjustmentLayerInvalidCode,
      'Adjustment mask value must be a string, got ${rawMask.runtimeType}',
    );
  }
  if (rawMask.isEmpty || rawMask == 'none') return null;
  MaskShape? shape;
  for (final candidate in MaskShape.values) {
    if (candidate.name == rawMask) {
      shape = candidate;
      break;
    }
  }
  if (shape == null) {
    throw ClipAdjustmentLayerException(
      clipAdjustmentLayerInvalidCode,
      'Unknown adjustment mask shape: $rawMask',
    );
  }

  final rawFeather = config['feather'];
  double feather = 0.0;
  if (rawFeather != null) {
    if (rawFeather is! num || !rawFeather.isFinite) {
      throw ClipAdjustmentLayerException(
        clipAdjustmentLayerInvalidCode,
        'Invalid adjustment mask feather: $rawFeather',
      );
    }
    feather = rawFeather.toDouble().clamp(0.0, 1.0);
  }

  final invert = config['maskInvert'] == true;
  final shapeMask = ShapeMask(
    id: 'clip-adjustment-mask',
    shape: shape,
    centerX: 0.5,
    centerY: 0.5,
    width: 0.5,
    height: 0.5,
    feather: feather,
    invert: invert,
    polygon: [
      MotionPoint(-0.5, -0.5),
      MotionPoint(0.5, -0.5),
      MotionPoint(0, 0.5),
    ],
  );
  return MaskStack([MaskStackEntry(shapeMask)]);
}

final Float64List _srgbToLinearLut = _buildSrgbToLinearLut();

Float64List _buildSrgbToLinearLut() {
  final lut = Float64List(256);
  for (var i = 0; i < 256; i++) {
    final s = i / 255.0;
    lut[i] = s <= 0.04045
        ? s / 12.92
        : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }
  return lut;
}

int _linearToSrgbByte(double linear) {
  if (linear <= 0.0) return 0;
  if (linear >= 1.0) return 255;
  final s = linear <= 0.0031308
      ? linear * 12.92
      : 1.055 * math.pow(linear, 1.0 / 2.4).toDouble() - 0.055;
  return (s * 255.0).round().clamp(0, 255);
}

/// Pure Dart CPU evaluator for per-clip adjustment layers (`color.exposure`)
/// on straight RGBA8 buffers.
///
/// Uses IEC 61966-2-1 sRGB <-> linear approximation on RGB channels and leaves
/// Alpha strictly unchanged. Masks are sampled in canvas-normalized coordinates
/// `((px + 0.5) / width, (py + 0.5) / height)`.
Uint8List applyClipAdjustmentLayerToRgba8({
  required Uint8List rgba,
  required int width,
  required int height,
  required ClipAdjustmentLayerSpec spec,
  required double localTimeSec,
  double layerOpacity = 1.0,
  Float64List? coverageOverride,
}) {
  if (width <= 0 || height <= 0) {
    return Uint8List.fromList(rgba);
  }
  if (rgba.length != width * height * 4) {
    throw ArgumentError.value(
      rgba.length,
      'rgba.length',
      'Expected ${width * height * 4} bytes for ${width}x$height RGBA8',
    );
  }
  if (coverageOverride != null && coverageOverride.length != width * height) {
    throw ArgumentError.value(coverageOverride.length, 'coverageOverride.length');
  }
  final opacity = layerOpacity.isFinite ? layerOpacity.clamp(0.0, 1.0) : 0.0;
  if (spec.isIdentity || opacity <= 1e-9) {
    return Uint8List.fromList(rgba);
  }
  final intensity = spec.evaluateIntensity(localTimeSec).clamp(0.0, 1.0);
  if (intensity <= 1e-9) {
    return Uint8List.fromList(rgba);
  }

  final out = Uint8List.fromList(rgba);
  final masks = spec.masks;
  final baseStops = spec.exposureStops * intensity * opacity;
  if (baseStops.abs() <= 1e-9) {
    return out;
  }

  if (coverageOverride == null && masks == null) {
    final gain = math.pow(2.0, baseStops).toDouble();
    final lut = Uint8List(256);
    for (var i = 0; i < 256; i++) {
      lut[i] = _linearToSrgbByte(_srgbToLinearLut[i] * gain);
    }
    for (var idx = 0; idx < out.length; idx += 4) {
      out[idx] = lut[out[idx]];
      out[idx + 1] = lut[out[idx + 1]];
      out[idx + 2] = lut[out[idx + 2]];
      // Alpha out[idx + 3] is strictly unchanged.
    }
    return out;
  }

  final evalTime =
      localTimeSec.isFinite && localTimeSec > 0.0 ? localTimeSec : 0.0;
  for (var py = 0; py < height; py++) {
    final ny = (py + 0.5) / height;
    final rowOffset = py * width * 4;
    for (var px = 0; px < width; px++) {
      final nx = (px + 0.5) / width;
      final double coverage;
      if (coverageOverride != null) {
        final value = coverageOverride[py * width + px];
        if (value.isNaN) {
          throw ArgumentError.value(value, 'coverageOverride');
        }
        coverage = value.clamp(0.0, 1.0);
      } else {
        coverage = masks!.coverageAt(nx, ny, time: evalTime).clamp(0.0, 1.0);
      }
      final effectiveStops = baseStops * coverage;
      if (effectiveStops.abs() <= 1e-9) continue;
      final gain = math.pow(2.0, effectiveStops).toDouble();
      final idx = rowOffset + px * 4;
      out[idx] = _linearToSrgbByte(_srgbToLinearLut[out[idx]] * gain);
      out[idx + 1] = _linearToSrgbByte(_srgbToLinearLut[out[idx + 1]] * gain);
      out[idx + 2] = _linearToSrgbByte(_srgbToLinearLut[out[idx + 2]] * gain);
      // Alpha out[idx + 3] is strictly unchanged.
    }
  }
  return out;
}

/// Pure Dart CPU blender for adjustment-layer full color-grade results on
/// straight RGBA8 buffers.
///
/// Linearly blends [targetRgba] onto [baseRgba] in straight sRGB RGBA8 byte
/// space using `weight = intensity * opacity * coverage` where masks are
/// sampled in canvas-normalized coordinates `((px + 0.5) / width, (py + 0.5) / height)`.
/// Alpha (`baseRgba[idx + 3]`) is strictly unchanged.
Uint8List blendClipAdjustmentLayerRgba8({
  required Uint8List baseRgba,
  required Uint8List targetRgba,
  required int width,
  required int height,
  required ClipAdjustmentLayerSpec spec,
  required double localTimeSec,
  double layerOpacity = 1.0,
  Float64List? coverageOverride,
}) {
  if (width <= 0 || height <= 0) {
    return Uint8List.fromList(baseRgba);
  }
  final expected = width * height * 4;
  if (baseRgba.length != expected) {
    throw ArgumentError.value(
      baseRgba.length,
      'baseRgba.length',
      'Expected $expected bytes for ${width}x$height RGBA8',
    );
  }
  if (targetRgba.length != expected) {
    throw ArgumentError.value(
      targetRgba.length,
      'targetRgba.length',
      'Expected $expected bytes for ${width}x$height RGBA8',
    );
  }
  if (coverageOverride != null && coverageOverride.length != width * height) {
    throw ArgumentError.value(coverageOverride.length, 'coverageOverride.length');
  }
  final opacity = layerOpacity.isFinite ? layerOpacity.clamp(0.0, 1.0) : 0.0;
  if (!spec.enabled || opacity <= 1e-9) {
    return Uint8List.fromList(baseRgba);
  }
  final intensity = spec.evaluateIntensity(localTimeSec).clamp(0.0, 1.0);
  if (intensity <= 1e-9) {
    return Uint8List.fromList(baseRgba);
  }

  final out = Uint8List.fromList(baseRgba);
  final masks = spec.masks;
  final baseWeight = (intensity * opacity).clamp(0.0, 1.0);

  if (coverageOverride == null && masks == null) {
    if (baseWeight >= 1.0 - 1e-9) {
      for (var idx = 0; idx < expected; idx += 4) {
        out[idx] = targetRgba[idx];
        out[idx + 1] = targetRgba[idx + 1];
        out[idx + 2] = targetRgba[idx + 2];
        // Alpha out[idx + 3] is strictly unchanged.
      }
      return out;
    }
    final inv = 1.0 - baseWeight;
    for (var idx = 0; idx < expected; idx += 4) {
      out[idx] = (baseRgba[idx] * inv + targetRgba[idx] * baseWeight)
          .round()
          .clamp(0, 255);
      out[idx + 1] =
          (baseRgba[idx + 1] * inv + targetRgba[idx + 1] * baseWeight)
              .round()
              .clamp(0, 255);
      out[idx + 2] =
          (baseRgba[idx + 2] * inv + targetRgba[idx + 2] * baseWeight)
              .round()
              .clamp(0, 255);
      // Alpha out[idx + 3] is strictly unchanged.
    }
    return out;
  }

  final evalTime =
      localTimeSec.isFinite && localTimeSec > 0.0 ? localTimeSec : 0.0;
  for (var py = 0; py < height; py++) {
    final ny = (py + 0.5) / height;
    final rowOffset = py * width * 4;
    for (var px = 0; px < width; px++) {
      final nx = (px + 0.5) / width;
      final double coverage;
      if (coverageOverride != null) {
        final value = coverageOverride[py * width + px];
        if (value.isNaN) {
          throw ArgumentError.value(value, 'coverageOverride');
        }
        coverage = value.clamp(0.0, 1.0);
      } else {
        coverage = masks!.coverageAt(nx, ny, time: evalTime).clamp(0.0, 1.0);
      }
      final w = (baseWeight * coverage).clamp(0.0, 1.0);
      if (w <= 1e-9) continue;
      final idx = rowOffset + px * 4;
      if (w >= 1.0 - 1e-9) {
        out[idx] = targetRgba[idx];
        out[idx + 1] = targetRgba[idx + 1];
        out[idx + 2] = targetRgba[idx + 2];
        continue;
      }
      final inv = 1.0 - w;
      out[idx] = (baseRgba[idx] * inv + targetRgba[idx] * w)
          .round()
          .clamp(0, 255);
      out[idx + 1] = (baseRgba[idx + 1] * inv + targetRgba[idx + 1] * w)
          .round()
          .clamp(0, 255);
      out[idx + 2] = (baseRgba[idx + 2] * inv + targetRgba[idx + 2] * w)
          .round()
          .clamp(0, 255);
      // Alpha out[idx + 3] is strictly unchanged.
    }
  }
  return out;
}
