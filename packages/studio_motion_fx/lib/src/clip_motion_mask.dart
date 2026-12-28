import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'keyframes.dart';
import 'masks.dart';
import 'tracking.dart';

/// Error code for an unknown or invalid shape mask name in clip config.
const clipMotionMaskInvalidCode = 'CLIP_MOTION_MASK_INVALID';

/// Error code for a damaged or invalid motion curve bucket in clip config.
const clipMotionCurveInvalidCode = 'CLIP_MOTION_CURVE_INVALID';

/// Structured exception thrown by [ClipMotionMaskSpec] and curve parsing so
/// desktop and Web callers can map directly to `StudioException(error.code)`
/// without adding a `studio_contracts` dependency to `studio_motion_fx`.
final class ClipMotionMaskException implements Exception {
  const ClipMotionMaskException(this.code, [this.detail])
      : assert(
          code == clipMotionMaskInvalidCode ||
              code == clipMotionCurveInvalidCode,
        );

  final String code;
  final String? detail;

  @override
  String toString() => detail == null
      ? 'ClipMotionMaskException($code)'
      : 'ClipMotionMaskException($code: $detail)';
}

/// Whitelist of per-clip professional motion/mask keys carried in
/// `NormalizedTimelineSnapshot.clipMotionMasksByClipId`.
const Set<String> clipMotionMaskWhitelistKeys = {
  'curve',
  'mask',
  'feather',
  'maskInvert',
};

/// Visual properties evaluated by the CPU program compositor.
/// `audio.gainDb` is intentionally excluded from video evaluation.
const Map<String, double> clipMotionVisualPropertyDefaults = {
  'opacity': 1.0,
  'crop.left': 0.0,
  'crop.right': 0.0,
  'crop.top': 0.0,
  'crop.bottom': 0.0,
  'anchor.x': 0.5,
  'anchor.y': 0.5,
  'position.x': 0.0,
  'position.y': 0.0,
  'scale.x': 1.0,
  'scale.y': 1.0,
  'rotation': 0.0,
};

/// Default scalar value for any registered motion property (including
/// `audio.gainDb` for workbench controller defaults).
double defaultValueForMotionProperty(String propertyId) =>
    clipMotionVisualPropertyDefaults[propertyId] ?? 0.0;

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

/// Deep-copy only whitelisted motion/mask keys from a single clip config map.
Map<String, dynamic> extractClipMotionMaskWhitelist(Map<dynamic, dynamic> raw) {
  final out = <String, dynamic>{};
  for (final key in clipMotionMaskWhitelistKeys) {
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

/// Extract whitelisted per-clip motion/mask configs from a
/// `professionalData['clips']` map. Returns `null` when no clip has any
/// non-empty whitelisted config.
Map<String, Map<String, dynamic>>? extractClipMotionMasksByClipId(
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
    final filtered = extractClipMotionMaskWhitelist(value);
    if (filtered.isNotEmpty) {
      out[key] = filtered;
    }
  }
  return out.isEmpty ? null : out;
}

/// Parse one motion curve bucket (or legacy single-track map) with in-memory
/// schema repair for legacy saved buckets whose `schema.id` remained
/// `opacity` while `property` was rewritten to [expectedProperty].
///
/// Does not mutate [rawBucket]. Throws [ClipMotionMaskException] with
/// [clipMotionCurveInvalidCode] when the bucket is damaged, missing a schema
/// object, has a property mismatch against [expectedProperty], has non-monotone
/// keyframe times, or has out-of-range values after repair.
KeyframeTrack parseClipMotionCurveBucket(
  Object? rawBucket, {
  required String expectedProperty,
  bool requirePropertyMatch = true,
}) {
  if (rawBucket is! Map) {
    throw ClipMotionMaskException(
      clipMotionCurveInvalidCode,
      'Curve bucket for $expectedProperty is not an object',
    );
  }
  final map = <String, dynamic>{
    for (final entry in rawBucket.entries)
      '${entry.key}': _deepCopyJsonValue(entry.value),
  };

  final rawProp = map['property'];
  if (requirePropertyMatch) {
    if (rawProp is! String || rawProp != expectedProperty) {
      throw ClipMotionMaskException(
        clipMotionCurveInvalidCode,
        'Curve bucket property $rawProp does not match key $expectedProperty',
      );
    }
  } else {
    if (rawProp == null) {
      map['property'] = expectedProperty;
    } else if (rawProp is! String || rawProp != expectedProperty) {
      throw ClipMotionMaskException(
        clipMotionCurveInvalidCode,
        'Legacy curve property $rawProp does not match $expectedProperty',
      );
    }
  }

  final rawSchema = map['schema'];
  if (rawSchema is! Map) {
    throw ClipMotionMaskException(
      clipMotionCurveInvalidCode,
      'Curve bucket for $expectedProperty is missing a schema object',
    );
  }

  if (rawSchema['id'] != expectedProperty) {
    try {
      map['schema'] = AnimatedPropertySchema.registered(
        expectedProperty,
      ).toJson();
    } catch (e) {
      throw ClipMotionMaskException(
        clipMotionCurveInvalidCode,
        'Failed to resolve registered schema for $expectedProperty: $e',
      );
    }
  }

  try {
    return KeyframeTrack.fromJson(map);
  } catch (e) {
    throw ClipMotionMaskException(
      clipMotionCurveInvalidCode,
      'Invalid curve bucket for $expectedProperty: $e',
    );
  }
}

/// Immutable per-clip specification for the 12 visual motion curves and
/// optional shape mask evaluated in CPU program composition.
final class ClipMotionMaskSpec {
  ClipMotionMaskSpec({
    Map<String, KeyframeTrack> visualTracks = const {},
    this.mask,
  }) : visualTracks = Map.unmodifiable(visualTracks);

  final Map<String, KeyframeTrack> visualTracks;
  final ShapeMask? mask;

  factory ClipMotionMaskSpec.fromProfessionalClipConfig(
    Map<String, dynamic> config,
  ) {
    final shapeMask = _parseShapeMask(config);
    final tracks = _parseVisualTracks(config['curve']);
    return ClipMotionMaskSpec(visualTracks: tracks, mask: shapeMask);
  }

  static ShapeMask? _parseShapeMask(Map<String, dynamic> config) {
    final rawMask = config['mask'];
    if (rawMask == null) return null;
    if (rawMask is! String) {
      throw ClipMotionMaskException(
        clipMotionMaskInvalidCode,
        'Mask value must be a string, got ${rawMask.runtimeType}',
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
      throw ClipMotionMaskException(
        clipMotionMaskInvalidCode,
        'Unknown mask shape: $rawMask',
      );
    }

    final rawFeather = config['feather'];
    double feather = 0.0;
    if (rawFeather != null) {
      if (rawFeather is! num || !rawFeather.isFinite) {
        throw ClipMotionMaskException(
          clipMotionMaskInvalidCode,
          'Invalid mask feather: $rawFeather',
        );
      }
      feather = rawFeather.toDouble().clamp(0.0, 1.0);
    }

    final invert = config['maskInvert'] == true;
    return ShapeMask(
      id: 'clip-motion-mask',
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
  }

  static Map<String, KeyframeTrack> _parseVisualTracks(Object? rawCurve) {
    if (rawCurve == null) return const {};
    if (rawCurve is! Map) {
      throw ClipMotionMaskException(
        clipMotionCurveInvalidCode,
        'Curve config must be an object',
      );
    }
    final tracks = <String, KeyframeTrack>{};

    // Legacy single-track format: top-level `keys` list.
    if (rawCurve['keys'] is List) {
      final rawProp = rawCurve['property'];
      final String prop;
      if (rawProp == null) {
        prop = 'opacity';
      } else if (rawProp is String && rawProp.isNotEmpty) {
        prop = rawProp;
      } else {
        throw const ClipMotionMaskException(
          clipMotionCurveInvalidCode,
          'Legacy curve has invalid property',
        );
      }
      if (clipMotionVisualPropertyDefaults.containsKey(prop)) {
        tracks[prop] = parseClipMotionCurveBucket(
          rawCurve,
          expectedProperty: prop,
          requirePropertyMatch: false,
        );
      }
      return tracks;
    }

    // Bucketed format: `curve[propertyId] = trackJson`.
    for (final entry in rawCurve.entries) {
      final prop = entry.key;
      if (prop is! String) continue;
      if (!clipMotionVisualPropertyDefaults.containsKey(prop)) {
        // Ignore audio.gainDb and non-visual buckets in video evaluation.
        continue;
      }
      final bucket = entry.value;
      if (bucket == null) continue;
      tracks[prop] = parseClipMotionCurveBucket(
        bucket,
        expectedProperty: prop,
        requirePropertyMatch: true,
      );
    }
    return tracks;
  }

  bool _isTrackConstantAt(String propertyId, double expected) {
    final track = visualTracks[propertyId];
    if (track == null) return true;
    for (final key in track.keys) {
      if ((key.value - expected).abs() > 1e-9) return false;
    }
    return true;
  }

  /// True when neither shape mask nor any visual motion curve alters output.
  /// `audio.gainDb` does not affect visual identity. Anchor changes alone do
  /// not alter output when scale == (1, 1) and rotation == 0.
  bool get isIdentity {
    if (mask != null) return false;
    if (!_isTrackConstantAt('opacity', 1.0)) return false;
    if (!_isTrackConstantAt('crop.left', 0.0)) return false;
    if (!_isTrackConstantAt('crop.right', 0.0)) return false;
    if (!_isTrackConstantAt('crop.top', 0.0)) return false;
    if (!_isTrackConstantAt('crop.bottom', 0.0)) return false;
    if (!_isTrackConstantAt('position.x', 0.0)) return false;
    if (!_isTrackConstantAt('position.y', 0.0)) return false;
    if (!_isTrackConstantAt('scale.x', 1.0)) return false;
    if (!_isTrackConstantAt('scale.y', 1.0)) return false;
    if (!_isTrackConstantAt('rotation', 0.0)) return false;
    return true;
  }
}

/// Deterministic CPU evaluator for per-clip visual motion curves and shape
/// mask in straight RGBA8.
///
/// Order:
/// 1. Sample 12 visual curves at `localTimeSec`.
/// 2. Crop + ShapeMask coverage modulation on straight alpha (RGB untouched).
/// 3. Inverse-mapped 2D transform with deterministic bilinear sampling.
/// 4. Return transformed straight RGBA + `opacityFactor` for compositor
///    opacity merging.
({Uint8List rgba, double opacityFactor}) applyClipMotionMaskToRgba8({
  required Uint8List rgba,
  required int width,
  required int height,
  required ClipMotionMaskSpec spec,
  required double localTimeSec,
}) {
  if (width <= 0 || height <= 0) {
    throw ArgumentError('Invalid frame dimensions: ${width}x$height');
  }
  final expectedBytes = width * height * 4;
  if (rgba.length != expectedBytes) {
    throw ArgumentError(
      'RGBA buffer length ${rgba.length} != expected $expectedBytes',
    );
  }
  if (spec.isIdentity) {
    return (rgba: Uint8List.fromList(rgba), opacityFactor: 1.0);
  }

  final t = localTimeSec.isFinite && localTimeSec > 0.0 ? localTimeSec : 0.0;
  const evaluator = KeyframeEvaluator();
  double eval(String id) {
    final track = spec.visualTracks[id];
    final fallback = clipMotionVisualPropertyDefaults[id]!;
    if (track == null) return fallback;
    return evaluator.evaluate(track, t);
  }

  final opacityFactor = eval('opacity').clamp(0.0, 1.0);
  final cropLeft = eval('crop.left').clamp(0.0, 1.0);
  final cropRight = eval('crop.right').clamp(0.0, 1.0);
  final cropTop = eval('crop.top').clamp(0.0, 1.0);
  final cropBottom = eval('crop.bottom').clamp(0.0, 1.0);
  final anchorX = eval('anchor.x');
  final anchorY = eval('anchor.y');
  final positionX = eval('position.x');
  final positionY = eval('position.y');
  final scaleX = eval('scale.x');
  final scaleY = eval('scale.y');
  final rotationDeg = eval('rotation');

  // Step 2: Crop & Shape Mask on fragment normalized coordinates.
  if (cropLeft + cropRight >= 1.0 || cropTop + cropBottom >= 1.0) {
    return (rgba: Uint8List(expectedBytes), opacityFactor: opacityFactor);
  }

  final hasCrop = cropLeft > 0.0 ||
      cropRight > 0.0 ||
      cropTop > 0.0 ||
      cropBottom > 0.0;
  final shapeMask = spec.mask;
  final Uint8List masked;
  if (!hasCrop && shapeMask == null) {
    masked = Uint8List.fromList(rgba);
  } else {
    masked = Uint8List.fromList(rgba);
    final maxU = 1.0 - cropRight;
    final maxV = 1.0 - cropBottom;
    for (var y = 0; y < height; y++) {
      final v = (y + 0.5) / height;
      final inV = v >= cropTop && v <= maxV;
      final rowOffset = y * width * 4;
      for (var x = 0; x < width; x++) {
        final idx = rowOffset + x * 4;
        if (!inV) {
          masked[idx + 3] = 0;
          continue;
        }
        final u = (x + 0.5) / width;
        if (u < cropLeft || u > maxU) {
          masked[idx + 3] = 0;
          continue;
        }
        if (shapeMask != null) {
          final cov = shapeMask.coverageAt(u, v, time: t).clamp(0.0, 1.0);
          masked[idx + 3] = (masked[idx + 3] * cov).round().clamp(0, 255);
        }
      }
    }
  }

  // Step 3: 2D Transform (inverse mapping + deterministic bilinear sampling).
  final hasTransform = positionX.abs() > 1e-9 ||
      positionY.abs() > 1e-9 ||
      (scaleX - 1.0).abs() > 1e-9 ||
      (scaleY - 1.0).abs() > 1e-9 ||
      rotationDeg.abs() > 1e-9;
  if (!hasTransform) {
    return (rgba: masked, opacityFactor: opacityFactor);
  }
  if (scaleX.abs() < 1e-6 || scaleY.abs() < 1e-6) {
    return (rgba: Uint8List(expectedBytes), opacityFactor: opacityFactor);
  }

  final out = Uint8List(expectedBytes);
  final ax = anchorX * width;
  final ay = anchorY * height;
  final tx = positionX * width;
  final ty = positionY * height;
  final theta = rotationDeg * math.pi / 180.0;
  final cosT = math.cos(theta);
  final sinT = math.sin(theta);
  final invScaleX = 1.0 / scaleX;
  final invScaleY = 1.0 / scaleY;

  for (var dy = 0; dy < height; dy++) {
    final uy = (dy + 0.5) - ay - ty;
    final rowOffset = dy * width * 4;
    for (var dx = 0; dx < width; dx++) {
      final ux = (dx + 0.5) - ax - tx;
      // Inverse of clockwise screen-space rotation by +theta is rotation by -theta.
      final rx = ux * cosT + uy * sinT;
      final ry = -ux * sinT + uy * cosT;
      final sx = ax + rx * invScaleX;
      final sy = ay + ry * invScaleY;
      if (sx < 0.0 || sx >= width || sy < 0.0 || sy >= height) {
        continue; // out initialized to [0, 0, 0, 0]
      }
      final fx = sx - 0.5;
      final fy = sy - 0.5;
      final x0 = fx.floor();
      final y0 = fy.floor();
      final x1 = x0 + 1;
      final y1 = y0 + 1;
      final wx = fx - x0;
      final wy = fy - y0;

      final w00 = (1.0 - wx) * (1.0 - wy);
      final w10 = wx * (1.0 - wy);
      final w01 = (1.0 - wx) * wy;
      final w11 = wx * wy;

      var aSum = 0.0;
      var rWeighted = 0.0;
      var gWeighted = 0.0;
      var bWeighted = 0.0;

      void sample(int ix, int iy, double w) {
        if (ix < 0 || ix >= width || iy < 0 || iy >= height) return;
        final sIdx = (iy * width + ix) * 4;
        final a = masked[sIdx + 3].toDouble();
        if (a <= 0.0) return;
        final wa = w * a;
        aSum += wa;
        rWeighted += wa * masked[sIdx];
        gWeighted += wa * masked[sIdx + 1];
        bWeighted += wa * masked[sIdx + 2];
      }

      sample(x0, y0, w00);
      sample(x1, y0, w10);
      sample(x0, y1, w01);
      sample(x1, y1, w11);

      if (aSum <= 0.0) continue;
      final dIdx = rowOffset + dx * 4;
      out[dIdx] = (rWeighted / aSum).round().clamp(0, 255);
      out[dIdx + 1] = (gWeighted / aSum).round().clamp(0, 255);
      out[dIdx + 2] = (bWeighted / aSum).round().clamp(0, 255);
      out[dIdx + 3] = aSum.round().clamp(0, 255);
    }
  }

  return (rgba: out, opacityFactor: opacityFactor);
}

/// Property id for clip-local audio gain curve in dB.
const clipAudioGainPropertyId = 'audio.gainDb';

bool _isAudioGainTrackIdentity(KeyframeTrack track) {
  for (final key in track.keys) {
    if (key.value.abs() > 1e-9) return false;
  }
  return true;
}

/// Parse an `audio.gainDb` Bezier curve from a professional clip config map
/// (`{'curve': ...}`) or a direct curve bucket JSON map.
///
/// - Bucketed format reads `config['curve']['audio.gainDb']`.
/// - Legacy single-track format (`config['curve']['keys'] is List`) reads only
///   when `property == 'audio.gainDb'`.
/// - Reuses [parseClipMotionCurveBucket] so legacy saved buckets with
///   `schema.id == 'opacity'` are repaired in memory without mutating the
///   persisted project map.
/// - Returns `null` when absent or when all keyframes are 0.0 dB (`|v| <= 1e-9`).
/// - Throws [ClipMotionMaskException] with [clipMotionCurveInvalidCode] when
///   damaged, empty keyframes, non-monotone times, out-of-range values, or
///   mismatched property.
KeyframeTrack? parseClipAudioGainCurve(Object? rawConfig) {
  if (rawConfig == null) return null;
  if (rawConfig is! Map) {
    throw ClipMotionMaskException(
      clipMotionCurveInvalidCode,
      'Audio gain curve config must be an object',
    );
  }

  Object? bucket;
  if (rawConfig.containsKey('curve')) {
    final rawCurve = rawConfig['curve'];
    if (rawCurve == null) return null;
    if (rawCurve is! Map) {
      throw ClipMotionMaskException(
        clipMotionCurveInvalidCode,
        'Curve config must be an object',
      );
    }
    if (rawCurve['keys'] is List) {
      if (rawCurve['property'] != clipAudioGainPropertyId) {
        return null;
      }
      bucket = rawCurve;
    } else {
      if (!rawCurve.containsKey(clipAudioGainPropertyId)) return null;
      bucket = rawCurve[clipAudioGainPropertyId];
      if (bucket == null) return null;
    }
  } else if (rawConfig.containsKey('keys') ||
      rawConfig['property'] == clipAudioGainPropertyId) {
    bucket = rawConfig;
  } else {
    return null;
  }

  final track = parseClipMotionCurveBucket(
    bucket,
    expectedProperty: clipAudioGainPropertyId,
    requirePropertyMatch: true,
  );
  if (_isAudioGainTrackIdentity(track)) return null;
  return track;
}

/// Extract non-identity `audio.gainDb` curves from `professionalData['clips']`.
///
/// Calls [parseClipAudioGainCurve] for every matching clip so identity (all
/// 0.0 dB) curves are omitted and damaged curves fail immediately with
/// [ClipMotionMaskException] (`CLIP_MOTION_CURVE_INVALID`).
/// Returns `null` when no clip has a non-identity `audio.gainDb` curve.
Map<String, Map<String, dynamic>>? extractClipAudioGainCurvesByClipId(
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
    final track = parseClipAudioGainCurve(value);
    if (track != null) {
      out[key] = Map<String, dynamic>.from(
        _deepCopyJsonValue(track.toJson()) as Map,
      );
    }
  }
  return out.isEmpty ? null : out;
}
