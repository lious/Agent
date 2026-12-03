/// One sample on the crop-budget versus smoothness trade-off curve.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'stabilization_exceptions.dart';
import 'stabilization_json.dart';

/// Smoothness and clamp statistics evaluated at a single crop-scale budget.
final class StabilizationTradeoffPoint {
  /// Creates a curve point after applying the documented guard-rails.
  factory StabilizationTradeoffPoint({
    required double maxCropScale,
    required double jitterRmsReductionPercent,
    required int clampedFrameCount,
    required double effectiveRequiredZoom,
  }) {
    if (clampedFrameCount < 0) {
      throw StabilizationException(
        StabilizationErrorCode.invalidField,
        'clampedFrameCount must be >= 0, got $clampedFrameCount',
      );
    }
    return StabilizationTradeoffPoint._(
      maxCropScale: requireRange(maxCropScale, 'maxCropScale', 1.0, 2.0),
      jitterRmsReductionPercent: requireRange(
        jitterRmsReductionPercent,
        'jitterRmsReductionPercent',
        0.0,
        100.0,
      ),
      clampedFrameCount: clampedFrameCount,
      effectiveRequiredZoom: requireRange(
        effectiveRequiredZoom,
        'effectiveRequiredZoom',
        1.0,
        2.0,
      ),
    );
  }

  const StabilizationTradeoffPoint._({
    required this.maxCropScale,
    required this.jitterRmsReductionPercent,
    required this.clampedFrameCount,
    required this.effectiveRequiredZoom,
  });

  /// Crop-scale budget at which this point was evaluated.
  final double maxCropScale;

  /// High-frequency jitter RMS reduction, in `[0.0, 100.0]`.
  final double jitterRmsReductionPercent;

  /// Number of frames whose compensation was clamped at this budget.
  final int clampedFrameCount;

  /// Global zoom actually applied at this budget (`>= 1.0`).
  final double effectiveRequiredZoom;

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'clampedFrameCount': clampedFrameCount,
    'effectiveRequiredZoom': effectiveRequiredZoom,
    'jitterRmsReductionPercent': jitterRmsReductionPercent,
    'maxCropScale': maxCropScale,
    'version': 1,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versioned trade-off point.
  factory StabilizationTradeoffPoint.fromJson(Object? json) {
    final map = requireObject(json, 'tradeoffPoint');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw StabilizationException(
        StabilizationErrorCode.invalidField,
        'Unsupported trade-off point version: $version',
      );
    }
    return StabilizationTradeoffPoint(
      maxCropScale: requireFinite(
        requireField(map, 'maxCropScale'),
        'maxCropScale',
      ),
      jitterRmsReductionPercent: requireFinite(
        requireField(map, 'jitterRmsReductionPercent'),
        'jitterRmsReductionPercent',
      ),
      clampedFrameCount: requireInt(
        requireField(map, 'clampedFrameCount'),
        'clampedFrameCount',
      ),
      effectiveRequiredZoom: requireFinite(
        requireField(map, 'effectiveRequiredZoom'),
        'effectiveRequiredZoom',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is StabilizationTradeoffPoint &&
      other.maxCropScale == maxCropScale &&
      other.jitterRmsReductionPercent == jitterRmsReductionPercent &&
      other.clampedFrameCount == clampedFrameCount &&
      other.effectiveRequiredZoom == effectiveRequiredZoom;

  @override
  int get hashCode => Object.hash(
    maxCropScale,
    jitterRmsReductionPercent,
    clampedFrameCount,
    effectiveRequiredZoom,
  );

  @override
  String toString() =>
      'StabilizationTradeoffPoint(crop=$maxCropScale, '
      'reduction=$jitterRmsReductionPercent, clamped=$clampedFrameCount)';
}
