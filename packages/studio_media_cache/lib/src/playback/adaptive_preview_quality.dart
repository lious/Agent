/// Adaptive preview quality ladder for real-time playback.
/// Web-safe: this library does not import the dart IO library.
library;

import 'playback_exceptions.dart';

/// Four-rung preview quality ladder, highest to lowest.
///
/// Comparison is highest-first: a smaller [index] sorts before a larger
/// one, so [full] always precedes [draft].
enum AdaptivePreviewQuality implements Comparable<AdaptivePreviewQuality> {
  /// Native / 1.0× linear resolution.
  full,

  /// Half resolution (0.5× on each axis).
  half,

  /// Quarter resolution (0.25× on each axis).
  quarter,

  /// Draft / proxy-preview floor (0.125× on each axis).
  draft;

  /// Canonical JSON / wire token (`full`, `half`, `quarter`, `draft`).
  String get wireName => name;

  /// Linear scale applied to each spatial axis.
  double get scaleFactor => switch (this) {
    AdaptivePreviewQuality.full => 1.0,
    AdaptivePreviewQuality.half => 0.5,
    AdaptivePreviewQuality.quarter => 0.25,
    AdaptivePreviewQuality.draft => 0.125,
  };

  /// Pixel-area multiplier (`scaleFactor` squared).
  double get pixelFactor => scaleFactor * scaleFactor;

  /// Memory multiplier for a decoded frame buffer (same as [pixelFactor]).
  double get memoryFactor => pixelFactor;

  /// One rung lower. Stays at [draft] when already at the floor.
  AdaptivePreviewQuality stepDown() => switch (this) {
    AdaptivePreviewQuality.full => AdaptivePreviewQuality.half,
    AdaptivePreviewQuality.half => AdaptivePreviewQuality.quarter,
    AdaptivePreviewQuality.quarter => AdaptivePreviewQuality.draft,
    AdaptivePreviewQuality.draft => AdaptivePreviewQuality.draft,
  };

  /// One rung higher. Stays at [full] when already at the ceiling.
  AdaptivePreviewQuality stepUp() => switch (this) {
    AdaptivePreviewQuality.draft => AdaptivePreviewQuality.quarter,
    AdaptivePreviewQuality.quarter => AdaptivePreviewQuality.half,
    AdaptivePreviewQuality.half => AdaptivePreviewQuality.full,
    AdaptivePreviewQuality.full => AdaptivePreviewQuality.full,
  };

  /// Whether this rung is strictly higher quality than [other].
  bool isHigherThan(AdaptivePreviewQuality other) => index < other.index;

  /// Whether this rung is strictly lower quality than [other].
  bool isLowerThan(AdaptivePreviewQuality other) => index > other.index;

  @override
  int compareTo(AdaptivePreviewQuality other) => index.compareTo(other.index);

  /// Parse a wire token. Rejects unknown values with [PlaybackBudgetException].
  static AdaptivePreviewQuality fromWire(String raw) {
    for (final value in AdaptivePreviewQuality.values) {
      if (value.wireName == raw) {
        return value;
      }
    }
    throw PlaybackBudgetException(
      PlaybackBudgetErrorCode.invalidField,
      'Unknown AdaptivePreviewQuality: $raw',
    );
  }
}
