/// Deterministic evaluator and immutable per-frame state.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'data_graphic_aspect_ratio.dart';
import 'data_graphic_exceptions.dart';
import 'data_graphic_geometry.dart';
import 'data_graphic_json.dart';
import 'data_graphic_kind.dart';
import 'data_graphic_widget_spec.dart';

/// Immutable per-frame rendering state of a data-driven graphic.
final class DataGraphicFrameState {
  /// Creates a frame-state snapshot. Numeric fields must be finite;
  /// unit progress and opacity are clamped to `[0.0, 1.0]`.
  factory DataGraphicFrameState({
    required String specId,
    required DataGraphicWidgetKind kind,
    required int timeMs,
    required bool isActive,
    required double normalizedProgress,
    required double easedProgress,
    required double opacity,
    required DataGraphicAspectRatio aspectRatio,
    required int canvasWidthPx,
    required int canvasHeightPx,
    required DataGraphicSafeAreaSpec safeArea,
    required DataGraphicNormRect normRect,
    required DataGraphicPixelRect pixelRect,
    required bool clampedToSafeArea,
    String? activeChapterId,
    int? activeChapterIndex,
    String? activeChapterTitle,
    double? activeChapterProgress,
    int? remainingMs,
    String? formattedCountdown,
    String? title,
    String? subtitle,
    String? metricLabel,
    String? label,
    double? currentNumericValue,
    String? formattedMetric,
  }) {
    requirePositiveInt(canvasWidthPx, 'canvasWidthPx');
    requirePositiveInt(canvasHeightPx, 'canvasHeightPx');
    return DataGraphicFrameState._(
      specId: specId,
      kind: kind,
      timeMs: timeMs,
      isActive: isActive,
      normalizedProgress: clampRange(
        normalizedProgress,
        'normalizedProgress',
        0.0,
        1.0,
      ),
      easedProgress: clampRange(easedProgress, 'easedProgress', 0.0, 1.0),
      opacity: clampRange(opacity, 'opacity', 0.0, 1.0),
      aspectRatio: aspectRatio,
      canvasWidthPx: canvasWidthPx,
      canvasHeightPx: canvasHeightPx,
      safeArea: safeArea,
      normRect: normRect,
      pixelRect: pixelRect,
      clampedToSafeArea: clampedToSafeArea,
      activeChapterId: activeChapterId,
      activeChapterIndex: activeChapterIndex,
      activeChapterTitle: activeChapterTitle,
      activeChapterProgress: activeChapterProgress == null
          ? null
          : clampRange(
              activeChapterProgress,
              'activeChapterProgress',
              0.0,
              1.0,
            ),
      remainingMs: remainingMs,
      formattedCountdown: formattedCountdown,
      title: title,
      subtitle: subtitle,
      metricLabel: metricLabel,
      label: label,
      currentNumericValue: currentNumericValue == null
          ? null
          : canonicalDouble(currentNumericValue, 'currentNumericValue'),
      formattedMetric: formattedMetric,
    );
  }

  const DataGraphicFrameState._({
    required this.specId,
    required this.kind,
    required this.timeMs,
    required this.isActive,
    required this.normalizedProgress,
    required this.easedProgress,
    required this.opacity,
    required this.aspectRatio,
    required this.canvasWidthPx,
    required this.canvasHeightPx,
    required this.safeArea,
    required this.normRect,
    required this.pixelRect,
    required this.clampedToSafeArea,
    required this.activeChapterId,
    required this.activeChapterIndex,
    required this.activeChapterTitle,
    required this.activeChapterProgress,
    required this.remainingMs,
    required this.formattedCountdown,
    required this.title,
    required this.subtitle,
    required this.metricLabel,
    required this.label,
    required this.currentNumericValue,
    required this.formattedMetric,
  });

  /// Identifier of the evaluated widget specification.
  final String specId;

  /// Widget kind whose fields are populated on this frame.
  final DataGraphicWidgetKind kind;

  /// Evaluation timestamp, in milliseconds.
  final int timeMs;

  /// Whether [timeMs] lies inside `[startMs, endMs]`.
  final bool isActive;

  /// Linear unit progress of the widget window, in `[0.0, 1.0]`.
  final double normalizedProgress;

  /// [normalizedProgress] after the widget easing curve.
  final double easedProgress;

  /// Opacity envelope, in `[0.0, 1.0]`.
  final double opacity;

  /// Aspect ratio used for safe-area layout.
  final DataGraphicAspectRatio aspectRatio;

  /// Logical canvas width in pixels.
  final int canvasWidthPx;

  /// Logical canvas height in pixels.
  final int canvasHeightPx;

  /// Safe-area rectangle used for clamping.
  final DataGraphicSafeAreaSpec safeArea;

  /// Layout box in unit coordinates, strictly inside [safeArea].
  final DataGraphicNormRect normRect;

  /// [normRect] converted to canvas pixels.
  final DataGraphicPixelRect pixelRect;

  /// Whether the layout box had to be moved or shrunk to stay inside
  /// the safe area.
  final bool clampedToSafeArea;

  /// Active chapter id, set for chapter-progress widgets.
  final String? activeChapterId;

  /// Zero-based active chapter index, set for chapter-progress widgets.
  final int? activeChapterIndex;

  /// Active chapter title, set for chapter-progress widgets.
  final String? activeChapterTitle;

  /// In-chapter unit progress, set for chapter-progress widgets.
  final double? activeChapterProgress;

  /// Remaining countdown milliseconds, set for countdown widgets.
  final int? remainingMs;

  /// Formatted countdown clock, set for countdown widgets.
  final String? formattedCountdown;

  /// Lower-third title, set for lower-third widgets.
  final String? title;

  /// Lower-third subtitle, set for lower-third widgets.
  final String? subtitle;

  /// Lower-third metric caption, set for lower-third widgets.
  final String? metricLabel;

  /// Live-metric caption, set for live-metric widgets.
  final String? label;

  /// Current eased numeric value, set for lower-third and live-metric
  /// widgets.
  final double? currentNumericValue;

  /// Formatted numeric metric, set for lower-third and live-metric
  /// widgets.
  final String? formattedMetric;

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  ///
  /// Nullable fields are always present (as JSON `null` when unset)
  /// so a round-trip re-encodes to the same bytes.
  Map<String, dynamic> toJson() => {
    'activeChapterId': activeChapterId,
    'activeChapterIndex': activeChapterIndex,
    'activeChapterProgress': activeChapterProgress,
    'activeChapterTitle': activeChapterTitle,
    'aspectRatio': aspectRatio.id,
    'canvasHeightPx': canvasHeightPx,
    'canvasWidthPx': canvasWidthPx,
    'clampedToSafeArea': clampedToSafeArea,
    'currentNumericValue': currentNumericValue,
    'easedProgress': easedProgress,
    'formattedCountdown': formattedCountdown,
    'formattedMetric': formattedMetric,
    'isActive': isActive,
    'kind': kind.id,
    'label': label,
    'metricLabel': metricLabel,
    'normRect': normRect.toJson(),
    'normalizedProgress': normalizedProgress,
    'opacity': opacity,
    'pixelRect': pixelRect.toJson(),
    'remainingMs': remainingMs,
    'safeArea': safeArea.toJson(),
    'specId': specId,
    'subtitle': subtitle,
    'timeMs': timeMs,
    'title': title,
    'version': 1,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a frame-state snapshot.
  factory DataGraphicFrameState.fromJson(Object? json) {
    final map = requireObject(json, 'frameState');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw DataGraphicException(
        DataGraphicErrorCode.invalidField,
        'Unsupported frame-state version: $version',
      );
    }
    return DataGraphicFrameState(
      specId: requireString(requireField(map, 'specId'), 'specId'),
      kind: DataGraphicWidgetKind.parse(
        requireString(requireField(map, 'kind'), 'kind'),
      ),
      timeMs: requireInt(requireField(map, 'timeMs'), 'timeMs'),
      isActive: requireBool(requireField(map, 'isActive'), 'isActive'),
      normalizedProgress: requireFinite(
        requireField(map, 'normalizedProgress'),
        'normalizedProgress',
      ),
      easedProgress: requireFinite(
        requireField(map, 'easedProgress'),
        'easedProgress',
      ),
      opacity: requireFinite(requireField(map, 'opacity'), 'opacity'),
      aspectRatio: DataGraphicAspectRatio.parse(
        requireString(requireField(map, 'aspectRatio'), 'aspectRatio'),
      ),
      canvasWidthPx: requireInt(
        requireField(map, 'canvasWidthPx'),
        'canvasWidthPx',
      ),
      canvasHeightPx: requireInt(
        requireField(map, 'canvasHeightPx'),
        'canvasHeightPx',
      ),
      safeArea: DataGraphicSafeAreaSpec.fromJson(requireField(map, 'safeArea')),
      normRect: DataGraphicNormRect.fromJson(requireField(map, 'normRect')),
      pixelRect: DataGraphicPixelRect.fromJson(requireField(map, 'pixelRect')),
      clampedToSafeArea: requireBool(
        requireField(map, 'clampedToSafeArea'),
        'clampedToSafeArea',
      ),
      activeChapterId: _optionalString(map, 'activeChapterId'),
      activeChapterIndex: _optionalInt(map, 'activeChapterIndex'),
      activeChapterTitle: _optionalString(map, 'activeChapterTitle'),
      activeChapterProgress: _optionalFinite(map, 'activeChapterProgress'),
      remainingMs: _optionalInt(map, 'remainingMs'),
      formattedCountdown: _optionalString(map, 'formattedCountdown'),
      title: _optionalString(map, 'title'),
      subtitle: _optionalString(map, 'subtitle'),
      metricLabel: _optionalString(map, 'metricLabel'),
      label: _optionalString(map, 'label'),
      currentNumericValue: _optionalFinite(map, 'currentNumericValue'),
      formattedMetric: _optionalString(map, 'formattedMetric'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DataGraphicFrameState &&
      other.specId == specId &&
      other.kind == kind &&
      other.timeMs == timeMs &&
      other.isActive == isActive &&
      other.normalizedProgress == normalizedProgress &&
      other.easedProgress == easedProgress &&
      other.opacity == opacity &&
      other.aspectRatio == aspectRatio &&
      other.canvasWidthPx == canvasWidthPx &&
      other.canvasHeightPx == canvasHeightPx &&
      other.safeArea == safeArea &&
      other.normRect == normRect &&
      other.pixelRect == pixelRect &&
      other.clampedToSafeArea == clampedToSafeArea &&
      other.activeChapterId == activeChapterId &&
      other.activeChapterIndex == activeChapterIndex &&
      other.activeChapterTitle == activeChapterTitle &&
      other.activeChapterProgress == activeChapterProgress &&
      other.remainingMs == remainingMs &&
      other.formattedCountdown == formattedCountdown &&
      other.title == title &&
      other.subtitle == subtitle &&
      other.metricLabel == metricLabel &&
      other.label == label &&
      other.currentNumericValue == currentNumericValue &&
      other.formattedMetric == formattedMetric;

  @override
  int get hashCode => Object.hashAll([
    specId,
    kind,
    timeMs,
    isActive,
    normalizedProgress,
    easedProgress,
    opacity,
    aspectRatio,
    canvasWidthPx,
    canvasHeightPx,
    safeArea,
    normRect,
    pixelRect,
    clampedToSafeArea,
    activeChapterId,
    activeChapterIndex,
    activeChapterTitle,
    activeChapterProgress,
    remainingMs,
    formattedCountdown,
    title,
    subtitle,
    metricLabel,
    label,
    currentNumericValue,
    formattedMetric,
  ]);

  @override
  String toString() =>
      'DataGraphicFrameState($specId @ $timeMs, '
      'progress: $normalizedProgress, opacity: $opacity)';

  static String? _optionalString(Map<String, dynamic> json, String key) {
    final value = optionalField(json, key);
    if (value == null) {
      return null;
    }
    return requireString(value, key);
  }

  static int? _optionalInt(Map<String, dynamic> json, String key) {
    final value = optionalField(json, key);
    if (value == null) {
      return null;
    }
    return requireInt(value, key);
  }

  static double? _optionalFinite(Map<String, dynamic> json, String key) {
    final value = optionalField(json, key);
    if (value == null) {
      return null;
    }
    return requireFinite(value, key);
  }
}

/// Deterministic evaluator for [DataGraphicWidgetSpec] instances.
///
/// Pure Dart and free of wall-clock or random sources: the same
/// inputs always produce the same [DataGraphicFrameState], including
/// a byte-stable canonical JSON encoding.
final class DataGraphicEvaluator {
  /// Creates an evaluator. The instance is stateless.
  const DataGraphicEvaluator();

  /// Evaluates [spec] at [timeMs] for [aspectRatio].
  ///
  /// When [canvasWidthPx] and [canvasHeightPx] are omitted, the
  /// aspect ratio's default logical canvas is used. Providing only
  /// one of the two sizes is rejected. Custom sizes must be `> 0`.
  DataGraphicFrameState evaluate({
    required DataGraphicWidgetSpec spec,
    required int timeMs,
    required DataGraphicAspectRatio aspectRatio,
    int? canvasWidthPx,
    int? canvasHeightPx,
  }) {
    if ((canvasWidthPx == null) != (canvasHeightPx == null)) {
      throw const DataGraphicException(
        DataGraphicErrorCode.invalidLayout,
        'canvasWidthPx and canvasHeightPx must be provided together',
      );
    }
    final width = canvasWidthPx ?? aspectRatio.defaultWidthPx;
    final height = canvasHeightPx ?? aspectRatio.defaultHeightPx;
    requirePositiveInt(width, 'canvasWidthPx');
    requirePositiveInt(height, 'canvasHeightPx');

    final envelope = _envelope(spec, timeMs);
    final safeArea = DataGraphicSafeAreaSpec.forAspectRatio(aspectRatio);
    final placement = safeArea.place(
      anchor: spec.anchor,
      offsetXNorm: spec.offsetXNorm,
      offsetYNorm: spec.offsetYNorm,
      widthNorm: spec.widthNorm,
      heightNorm: spec.heightNorm,
    );
    final pixelRect = placement.normRect.toPixelRect(width, height);

    String? activeChapterId;
    int? activeChapterIndex;
    String? activeChapterTitle;
    double? activeChapterProgress;
    int? remainingMs;
    String? formattedCountdown;
    String? title;
    String? subtitle;
    String? metricLabel;
    String? label;
    double? currentNumericValue;
    String? formattedMetric;

    switch (spec.kind) {
      case DataGraphicWidgetKind.chapterProgressBar:
        final hit = spec.chapterProgress!.hitAt(timeMs);
        activeChapterId = hit.chapter.id;
        activeChapterIndex = hit.index;
        activeChapterTitle = hit.chapter.title;
        activeChapterProgress = hit.progress;
      case DataGraphicWidgetKind.countdownTimer:
        final payload = spec.countdown!;
        remainingMs = payload.remainingMsAt(
          timeMs: timeMs,
          startMs: spec.startMs,
        );
        formattedCountdown = spec.formatRule.formatCountdown(
          remainingMs: remainingMs,
          ceilingSeconds: payload.ceilingSeconds,
        );
      case DataGraphicWidgetKind.lowerThirdStatCard:
        final payload = spec.lowerThirdStat!;
        title = payload.title;
        subtitle = payload.subtitle;
        metricLabel = payload.metricLabel;
        currentNumericValue = payload.valueAt(envelope.easedProgress);
        formattedMetric = spec.formatRule.formatNumber(currentNumericValue);
      case DataGraphicWidgetKind.liveMetricCounter:
        final payload = spec.liveMetric!;
        label = payload.label;
        currentNumericValue = payload.valueAt(envelope.easedProgress);
        formattedMetric = spec.formatRule.formatNumber(currentNumericValue);
    }

    return DataGraphicFrameState(
      specId: spec.id,
      kind: spec.kind,
      timeMs: timeMs,
      isActive: envelope.isActive,
      normalizedProgress: envelope.normalizedProgress,
      easedProgress: envelope.easedProgress,
      opacity: envelope.opacity,
      aspectRatio: aspectRatio,
      canvasWidthPx: width,
      canvasHeightPx: height,
      safeArea: safeArea,
      normRect: placement.normRect,
      pixelRect: pixelRect,
      clampedToSafeArea: placement.clampedToSafeArea,
      activeChapterId: activeChapterId,
      activeChapterIndex: activeChapterIndex,
      activeChapterTitle: activeChapterTitle,
      activeChapterProgress: activeChapterProgress,
      remainingMs: remainingMs,
      formattedCountdown: formattedCountdown,
      title: title,
      subtitle: subtitle,
      metricLabel: metricLabel,
      label: label,
      currentNumericValue: currentNumericValue,
      formattedMetric: formattedMetric,
    );
  }

  static _Envelope _envelope(DataGraphicWidgetSpec spec, int timeMs) {
    final start = spec.startMs;
    final end = spec.endMs;
    if (timeMs < start) {
      return const _Envelope(
        isActive: false,
        normalizedProgress: 0.0,
        easedProgress: 0.0,
        opacity: 0.0,
      );
    }
    if (timeMs > end) {
      return const _Envelope(
        isActive: false,
        normalizedProgress: 1.0,
        easedProgress: 1.0,
        opacity: 0.0,
      );
    }
    final duration = end - start;
    final normalized = canonicalDouble(
      (timeMs - start).toDouble() / duration.toDouble(),
      'normalizedProgress',
    );
    final eased = spec.easing.transform(normalized);
    return _Envelope(
      isActive: true,
      normalizedProgress: normalized,
      easedProgress: eased,
      opacity: _opacity(
        timeMs: timeMs,
        startMs: start,
        endMs: end,
        fadeInMs: spec.fadeInMs,
        fadeOutMs: spec.fadeOutMs,
      ),
    );
  }

  /// Opacity envelope on `[startMs, endMs]`.
  ///
  /// The enter segment `[startMs, startMs + fadeInMs]` ramps linearly
  /// from `0` to `1` when [fadeInMs] `> 0`. The hold segment is `1.0`.
  /// The exit segment `[endMs - fadeOutMs, endMs]` ramps linearly from
  /// `1` to `0` when [fadeOutMs] `> 0`. A zero-length fade keeps the
  /// corresponding endpoint at `1.0` with no division by zero.
  static double _opacity({
    required int timeMs,
    required int startMs,
    required int endMs,
    required int fadeInMs,
    required int fadeOutMs,
  }) {
    if (fadeInMs > 0 && timeMs < startMs + fadeInMs) {
      return canonicalDouble(
        (timeMs - startMs).toDouble() / fadeInMs.toDouble(),
        'opacity',
      );
    }
    if (fadeOutMs > 0 && timeMs > endMs - fadeOutMs) {
      return canonicalDouble(
        (endMs - timeMs).toDouble() / fadeOutMs.toDouble(),
        'opacity',
      );
    }
    return 1.0;
  }
}

final class _Envelope {
  const _Envelope({
    required this.isActive,
    required this.normalizedProgress,
    required this.easedProgress,
    required this.opacity,
  });

  final bool isActive;
  final double normalizedProgress;
  final double easedProgress;
  final double opacity;
}
