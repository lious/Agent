/// Immutable video-stabilization plan report.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'stabilization_budget_alert_frame.dart';
import 'stabilization_exceptions.dart';
import 'stabilization_json.dart';
import 'stabilization_profile.dart';
import 'stabilization_tradeoff_point.dart';
import 'stabilized_frame_transform.dart';

/// Complete deterministic output of [StabilizationTrajectoryPlanner].
final class StabilizationPlanReport {
  /// Creates a report after applying the documented guard-rails.
  factory StabilizationPlanReport({
    required StabilizationProfile profile,
    required int frameCount,
    required double aspectRatio,
    required List<StabilizedFrameTransform> frames,
    required double rawJitterRms,
    required double stabilizedJitterRms,
    required double jitterRmsReductionPercent,
    required double requiredMinZoom,
    required double appliedGlobalZoom,
    required List<StabilizationBudgetAlertFrame> budgetAlertFrames,
    required List<StabilizationTradeoffPoint> tradeoffCurve,
  }) {
    if (frameCount < 0) {
      throw StabilizationException(
        StabilizationErrorCode.invalidField,
        'frameCount must be >= 0, got $frameCount',
      );
    }
    final frozenFrames = unmodifiableList(frames);
    if (frozenFrames.length != frameCount) {
      throw StabilizationException(
        StabilizationErrorCode.invalidField,
        'frameCount ($frameCount) must equal frames.length '
        '(${frozenFrames.length})',
      );
    }
    final frozenAlerts = unmodifiableList(budgetAlertFrames);
    for (var i = 1; i < frozenAlerts.length; i++) {
      if (frozenAlerts[i].frameIndex <= frozenAlerts[i - 1].frameIndex) {
        throw const StabilizationException(
          StabilizationErrorCode.invalidField,
          'budgetAlertFrames must be strictly sorted by frameIndex',
        );
      }
    }
    final frozenCurve = unmodifiableList(tradeoffCurve);
    for (var i = 1; i < frozenCurve.length; i++) {
      if (frozenCurve[i].maxCropScale <= frozenCurve[i - 1].maxCropScale) {
        throw const StabilizationException(
          StabilizationErrorCode.invalidField,
          'tradeoffCurve must be strictly sorted by maxCropScale',
        );
      }
    }
    return StabilizationPlanReport._(
      profile: profile,
      frameCount: frameCount,
      aspectRatio: requirePositive(aspectRatio, 'aspectRatio'),
      frames: frozenFrames,
      rawJitterRms: requireRange(rawJitterRms, 'rawJitterRms', 0.0, 64.0),
      stabilizedJitterRms: requireRange(
        stabilizedJitterRms,
        'stabilizedJitterRms',
        0.0,
        64.0,
      ),
      jitterRmsReductionPercent: requireRange(
        jitterRmsReductionPercent,
        'jitterRmsReductionPercent',
        0.0,
        100.0,
      ),
      requiredMinZoom: requireRange(
        requiredMinZoom,
        'requiredMinZoom',
        1.0,
        64.0,
      ),
      appliedGlobalZoom: requireRange(
        appliedGlobalZoom,
        'appliedGlobalZoom',
        1.0,
        2.0,
      ),
      budgetAlertFrames: frozenAlerts,
      tradeoffCurve: frozenCurve,
    );
  }

  const StabilizationPlanReport._({
    required this.profile,
    required this.frameCount,
    required this.aspectRatio,
    required this.frames,
    required this.rawJitterRms,
    required this.stabilizedJitterRms,
    required this.jitterRmsReductionPercent,
    required this.requiredMinZoom,
    required this.appliedGlobalZoom,
    required this.budgetAlertFrames,
    required this.tradeoffCurve,
  });

  /// Profile used to produce this plan.
  final StabilizationProfile profile;

  /// Number of frames in [frames].
  final int frameCount;

  /// Frame aspect ratio (`width / height`) used for geometric zoom.
  final double aspectRatio;

  /// Per-frame applied compensation transforms, in input order.
  final List<StabilizedFrameTransform> frames;

  /// High-frequency jitter RMS of the raw integrated camera path.
  final double rawJitterRms;

  /// High-frequency jitter RMS of the residual (post-clamp) path.
  final double stabilizedJitterRms;

  /// Percent reduction from [rawJitterRms] to [stabilizedJitterRms],
  /// in `[0.0, 100.0]`. Zero-jitter inputs honestly return `0.0`.
  final double jitterRmsReductionPercent;

  /// Maximum unclamped per-frame required zoom across the clip
  /// (`>= 1.0`). This is the zoom that would be needed to hide every
  /// black border without attenuating compensation.
  final double requiredMinZoom;

  /// Global zoom actually applied, always `<= profile.maxCropScale`.
  final double appliedGlobalZoom;

  /// Frames whose unclamped compensation exceeded the crop budget,
  /// sorted by [StabilizationBudgetAlertFrame.frameIndex].
  final List<StabilizationBudgetAlertFrame> budgetAlertFrames;

  /// Whether any frame exceeded the crop budget.
  bool get hasBudgetOverflow => budgetAlertFrames.isNotEmpty;

  /// Smoothness versus crop-budget trade-off curve, strictly sorted by
  /// [StabilizationTradeoffPoint.maxCropScale].
  final List<StabilizationTradeoffPoint> tradeoffCurve;

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'appliedGlobalZoom': appliedGlobalZoom,
    'aspectRatio': aspectRatio,
    'budgetAlertFrames': [
      for (final alert in budgetAlertFrames) alert.toJson(),
    ],
    'frameCount': frameCount,
    'frames': [for (final frame in frames) frame.toJson()],
    'hasBudgetOverflow': hasBudgetOverflow,
    'jitterRmsReductionPercent': jitterRmsReductionPercent,
    'profile': profile.toJson(),
    'rawJitterRms': rawJitterRms,
    'requiredMinZoom': requiredMinZoom,
    'stabilizedJitterRms': stabilizedJitterRms,
    'tradeoffCurve': [for (final point in tradeoffCurve) point.toJson()],
    'version': 1,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versioned plan report.
  factory StabilizationPlanReport.fromJson(Object? json) {
    final map = requireObject(json, 'report');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw StabilizationException(
        StabilizationErrorCode.invalidField,
        'Unsupported plan-report version: $version',
      );
    }
    return StabilizationPlanReport(
      profile: StabilizationProfile.fromJson(requireField(map, 'profile')),
      frameCount: requireInt(requireField(map, 'frameCount'), 'frameCount'),
      aspectRatio: requireFinite(
        requireField(map, 'aspectRatio'),
        'aspectRatio',
      ),
      frames: [
        for (final item in requireList(requireField(map, 'frames'), 'frames'))
          StabilizedFrameTransform.fromJson(item),
      ],
      rawJitterRms: requireFinite(
        requireField(map, 'rawJitterRms'),
        'rawJitterRms',
      ),
      stabilizedJitterRms: requireFinite(
        requireField(map, 'stabilizedJitterRms'),
        'stabilizedJitterRms',
      ),
      jitterRmsReductionPercent: requireFinite(
        requireField(map, 'jitterRmsReductionPercent'),
        'jitterRmsReductionPercent',
      ),
      requiredMinZoom: requireFinite(
        requireField(map, 'requiredMinZoom'),
        'requiredMinZoom',
      ),
      appliedGlobalZoom: requireFinite(
        requireField(map, 'appliedGlobalZoom'),
        'appliedGlobalZoom',
      ),
      budgetAlertFrames: [
        for (final item in requireList(
          requireField(map, 'budgetAlertFrames'),
          'budgetAlertFrames',
        ))
          StabilizationBudgetAlertFrame.fromJson(item),
      ],
      tradeoffCurve: [
        for (final item in requireList(
          requireField(map, 'tradeoffCurve'),
          'tradeoffCurve',
        ))
          StabilizationTradeoffPoint.fromJson(item),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is StabilizationPlanReport &&
      other.profile == profile &&
      other.frameCount == frameCount &&
      other.aspectRatio == aspectRatio &&
      listEquals(other.frames, frames) &&
      other.rawJitterRms == rawJitterRms &&
      other.stabilizedJitterRms == stabilizedJitterRms &&
      other.jitterRmsReductionPercent == jitterRmsReductionPercent &&
      other.requiredMinZoom == requiredMinZoom &&
      other.appliedGlobalZoom == appliedGlobalZoom &&
      listEquals(other.budgetAlertFrames, budgetAlertFrames) &&
      listEquals(other.tradeoffCurve, tradeoffCurve);

  @override
  int get hashCode => Object.hash(
    profile,
    frameCount,
    aspectRatio,
    Object.hashAll(frames),
    rawJitterRms,
    stabilizedJitterRms,
    jitterRmsReductionPercent,
    requiredMinZoom,
    appliedGlobalZoom,
    Object.hashAll(budgetAlertFrames),
    Object.hashAll(tradeoffCurve),
  );

  @override
  String toString() =>
      'StabilizationPlanReport(frames=$frameCount, '
      'reduction=$jitterRmsReductionPercent%, '
      'zoom=$appliedGlobalZoom, overflow=$hasBudgetOverflow)';
}
