/// Immutable crop-budget overflow alert for a single frame.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'stabilization_exceptions.dart';
import 'stabilization_json.dart';

/// Stable reason recorded when a frame's unclamped compensation would
/// exceed the crop budget.
const cropBudgetExceededReasonCode = 'crop_budget_exceeded';

/// A frame whose unclamped compensation demanded more zoom than the
/// profile crop budget allows.
final class StabilizationBudgetAlertFrame {
  /// Creates an alert after applying the documented guard-rails.
  factory StabilizationBudgetAlertFrame({
    required int frameIndex,
    required double unclampedRequiredZoom,
    required double maxCropScale,
    required double overflowRatio,
    String reasonCode = cropBudgetExceededReasonCode,
    required String messageZh,
    required String messageEn,
  }) {
    requireNonNegativeInt(frameIndex, 'frameIndex');
    final trimmedReason = reasonCode.trim();
    if (trimmedReason.isEmpty) {
      throw const StabilizationException(
        StabilizationErrorCode.invalidField,
        'reasonCode must be a non-empty string',
      );
    }
    final trimmedZh = messageZh.trim();
    if (trimmedZh.isEmpty) {
      throw const StabilizationException(
        StabilizationErrorCode.invalidField,
        'messageZh must be a non-empty string',
      );
    }
    final trimmedEn = messageEn.trim();
    if (trimmedEn.isEmpty) {
      throw const StabilizationException(
        StabilizationErrorCode.invalidField,
        'messageEn must be a non-empty string',
      );
    }
    return StabilizationBudgetAlertFrame._(
      frameIndex: frameIndex,
      unclampedRequiredZoom: requireRange(
        unclampedRequiredZoom,
        'unclampedRequiredZoom',
        1.0,
        64.0,
      ),
      maxCropScale: requireRange(maxCropScale, 'maxCropScale', 1.0, 2.0),
      overflowRatio: requireRange(overflowRatio, 'overflowRatio', 1.0, 64.0),
      reasonCode: trimmedReason,
      messageZh: trimmedZh,
      messageEn: trimmedEn,
    );
  }

  const StabilizationBudgetAlertFrame._({
    required this.frameIndex,
    required this.unclampedRequiredZoom,
    required this.maxCropScale,
    required this.overflowRatio,
    required this.reasonCode,
    required this.messageZh,
    required this.messageEn,
  });

  /// Frame index that overflowed the crop budget.
  final int frameIndex;

  /// Geometric zoom required by the unclamped compensation (`>= 1.0`).
  final double unclampedRequiredZoom;

  /// Profile crop budget that was exceeded.
  final double maxCropScale;

  /// `unclampedRequiredZoom / maxCropScale`. Always `>= 1.0` for an
  /// overflow alert.
  final double overflowRatio;

  /// Stable machine-readable reason, defaulting to
  /// [cropBudgetExceededReasonCode].
  final String reasonCode;

  /// Chinese diagnostic message.
  final String messageZh;

  /// English diagnostic message.
  final String messageEn;

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'frameIndex': frameIndex,
    'maxCropScale': maxCropScale,
    'messageEn': messageEn,
    'messageZh': messageZh,
    'overflowRatio': overflowRatio,
    'reasonCode': reasonCode,
    'unclampedRequiredZoom': unclampedRequiredZoom,
    'version': 1,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versioned budget-alert object.
  factory StabilizationBudgetAlertFrame.fromJson(Object? json) {
    final map = requireObject(json, 'alert');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw StabilizationException(
        StabilizationErrorCode.invalidField,
        'Unsupported budget-alert version: $version',
      );
    }
    return StabilizationBudgetAlertFrame(
      frameIndex: requireInt(requireField(map, 'frameIndex'), 'frameIndex'),
      unclampedRequiredZoom: requireFinite(
        requireField(map, 'unclampedRequiredZoom'),
        'unclampedRequiredZoom',
      ),
      maxCropScale: requireFinite(
        requireField(map, 'maxCropScale'),
        'maxCropScale',
      ),
      overflowRatio: requireFinite(
        requireField(map, 'overflowRatio'),
        'overflowRatio',
      ),
      reasonCode: requireString(requireField(map, 'reasonCode'), 'reasonCode'),
      messageZh: requireString(requireField(map, 'messageZh'), 'messageZh'),
      messageEn: requireString(requireField(map, 'messageEn'), 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is StabilizationBudgetAlertFrame &&
      other.frameIndex == frameIndex &&
      other.unclampedRequiredZoom == unclampedRequiredZoom &&
      other.maxCropScale == maxCropScale &&
      other.overflowRatio == overflowRatio &&
      other.reasonCode == reasonCode &&
      other.messageZh == messageZh &&
      other.messageEn == messageEn;

  @override
  int get hashCode => Object.hash(
    frameIndex,
    unclampedRequiredZoom,
    maxCropScale,
    overflowRatio,
    reasonCode,
    messageZh,
    messageEn,
  );

  @override
  String toString() =>
      'StabilizationBudgetAlertFrame(i=$frameIndex, '
      'z=$unclampedRequiredZoom > $maxCropScale)';
}
