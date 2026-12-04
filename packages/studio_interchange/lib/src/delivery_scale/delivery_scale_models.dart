/// Request models and structured issues for the Increment 33.02
/// delivery even-scale planner. Web-safe: no dart:io.
///
/// Inputs are a caller-declared even target width and height plus
/// allowed libswscale flags (or a catalogued apply-preset size).
/// This module does not invent a target size or auto-fit a
/// delivery platform.
library;

import 'delivery_scale_config.dart';
import 'delivery_scale_json.dart';

export 'delivery_scale_json.dart'
    show
        deliveryScaleDefaultFlags,
        deliveryScaleDefaultOutputPixelFormat,
        deliveryScaleFilterToken,
        deliveryScaleIllegalTargetKind,
        deliveryScaleIllegalTargetReason,
        deliveryScaleIsLegalEvenDimension,
        deliveryScaleLockedGraph,
        deliveryScaleMaxDimension,
        deliveryScaleMaxFps,
        deliveryScaleMaxSafeInt,
        deliveryScaleSchemaVersion,
        deliveryScaleSetsarFilter;

/// Severity of a [DeliveryScaleIssue].
enum DeliveryScaleIssueSeverity {
  info,
  warning,
  error;

  static DeliveryScaleIssueSeverity fromId(String id) {
    for (final value in DeliveryScaleIssueSeverity.values) {
      if (value.name == id) return value;
    }
    throw ArgumentError.value(id, 'severity', 'unknown issue severity');
  }

  String toJson() => name;
}

/// Stable issue codes.
///
/// [insufficientScaleSpec] is the required error when the caller
/// (and preset) supplied no complete target: the planner must not
/// invent a size or emit a bare `scale` that pretends the frame
/// was stretched. [invalidScaleSpec] is the required error when
/// a complete target was declared but is non-positive, non-integer,
/// odd, or larger than [deliveryScaleMaxDimension]. The planner
/// never clamps and never relies on FFmpeg to reject odd
/// `yuv420p`.
enum DeliveryScaleIssueCode {
  /// No complete legal even target was declared (missing width or
  /// height, or a partial pair). The plan is not OK and
  /// [DeliveryScalePlan.filterGraph] is empty.
  insufficientScaleSpec('insufficientScaleSpec'),

  /// A complete target was declared but is illegal (non-positive,
  /// non-integer, odd, or out of range). The plan is not OK and
  /// [DeliveryScalePlan.filterGraph] is empty.
  invalidScaleSpec('invalidScaleSpec'),

  /// The target size was taken from the catalogued apply-preset
  /// default because the request omitted both width and height.
  scaleFromPresetDefaults('scaleFromPresetDefaults');

  const DeliveryScaleIssueCode(this.id);
  final String id;

  static DeliveryScaleIssueCode fromId(String id) {
    for (final value in DeliveryScaleIssueCode.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'code', 'unknown delivery scale issue code');
  }

  String toJson() => id;
}

/// Structured planner issue.
final class DeliveryScaleIssue {
  factory DeliveryScaleIssue({
    required DeliveryScaleIssueCode code,
    required DeliveryScaleIssueSeverity severity,
    required String message,
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    deliveryScaleRequireNonEmptyString(message, 'message');
    return DeliveryScaleIssue._(
      code: code,
      severity: severity,
      message: message,
      details: deliveryScaleUnmodifiableMap(details),
    );
  }

  const DeliveryScaleIssue._({
    required this.code,
    required this.severity,
    required this.message,
    required this.details,
  });

  factory DeliveryScaleIssue.fromJson(Map<String, Object?> json) {
    return DeliveryScaleIssue(
      code: DeliveryScaleIssueCode.fromId(
        deliveryScaleRequireJsonString(json, 'code'),
      ),
      severity: DeliveryScaleIssueSeverity.fromId(
        deliveryScaleRequireJsonString(json, 'severity'),
      ),
      message: deliveryScaleRequireJsonString(json, 'message'),
      details: json.containsKey('details') && json['details'] != null
          ? deliveryScaleRequireJsonMap(json, 'details')
          : const <String, Object?>{},
    );
  }

  final DeliveryScaleIssueCode code;
  final DeliveryScaleIssueSeverity severity;
  final String message;
  final Map<String, Object?> details;

  Map<String, Object?> toJson() => <String, Object?>{
    'code': code.toJson(),
    if (details.isNotEmpty) 'details': details,
    'message': message,
    'severity': severity.toJson(),
  };

  String toCanonicalJsonString() => deliveryScaleEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryScaleIssue &&
      other.code == code &&
      other.severity == severity &&
      other.message == message &&
      deliveryScaleMapEquals(other.details, details);

  @override
  int get hashCode => Object.hash(code, severity, message, details.length);
}

/// Caller request: source frame geometry plus a declared even
/// target size (or a catalogued apply preset).
///
/// There is no auto-fit or platform detector on this request.
/// When [targetWidth] and [targetHeight] are both omitted, the
/// planner uses the catalogued size (if the preset supplies one).
/// A partial target is never mixed with preset defaults.
/// [DeliveryScalePreset.reportOnly] does not supply a size: a
/// request that still has no complete legal even target returns
/// [DeliveryScaleIssueCode.insufficientScaleSpec].
///
/// Optional [flags] overrides the catalogued preset flags when
/// provided; it must be one of `lanczos`, `bilinear`, or
/// `bicubic`. This request has no `enable` field; the compiler
/// never emits `enable=` or `force_original_aspect_ratio`.
final class DeliveryScaleRequest {
  factory DeliveryScaleRequest({
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required String presetId,
    num? targetWidth,
    num? targetHeight,
    String? flags,
    String outputPixelFormat = deliveryScaleDefaultOutputPixelFormat,
  }) {
    deliveryScaleRequireDimension(width, 'width');
    deliveryScaleRequireDimension(height, 'height');
    final rate = deliveryScaleCanonicalDouble(fps, 'fps');
    if (rate <= 0.0 || rate > deliveryScaleMaxFps) {
      throw ArgumentError.value(
        fps,
        'fps',
        'must be in 0 (exclusive)..$deliveryScaleMaxFps',
      );
    }
    deliveryScaleRequireSafePositiveInt(durationMs, 'durationMs');
    deliveryScaleRequireNonEmptyString(presetId, 'presetId');
    DeliveryScalePreset.fromId(presetId);
    final canonicalWidth = targetWidth == null
        ? null
        : deliveryScaleCanonicalNumber(targetWidth, 'targetWidth');
    final canonicalHeight = targetHeight == null
        ? null
        : deliveryScaleCanonicalNumber(targetHeight, 'targetHeight');
    if (flags != null) {
      DeliveryScaleFlags.fromId(flags);
    }
    deliveryScaleRequireNonEmptyString(outputPixelFormat, 'outputPixelFormat');
    return DeliveryScaleRequest._(
      width: width,
      height: height,
      fps: rate,
      durationMs: durationMs,
      presetId: presetId,
      targetWidth: canonicalWidth,
      targetHeight: canonicalHeight,
      flags: flags,
      outputPixelFormat: outputPixelFormat,
    );
  }

  const DeliveryScaleRequest._({
    required this.width,
    required this.height,
    required this.fps,
    required this.durationMs,
    required this.presetId,
    required this.targetWidth,
    required this.targetHeight,
    required this.flags,
    required this.outputPixelFormat,
  });

  factory DeliveryScaleRequest.fromJson(Map<String, Object?> json) {
    return DeliveryScaleRequest(
      width: deliveryScaleRequireJsonInt(json, 'width'),
      height: deliveryScaleRequireJsonInt(json, 'height'),
      fps: deliveryScaleRequireJsonFinite(json, 'fps'),
      durationMs: deliveryScaleRequireJsonInt(json, 'durationMs'),
      presetId: deliveryScaleRequireJsonString(json, 'presetId'),
      targetWidth: deliveryScaleOptionalJsonNumber(json, 'targetWidth'),
      targetHeight: deliveryScaleOptionalJsonNumber(json, 'targetHeight'),
      flags: deliveryScaleOptionalJsonString(json, 'flags'),
      outputPixelFormat:
          deliveryScaleOptionalJsonString(json, 'outputPixelFormat') ??
          deliveryScaleDefaultOutputPixelFormat,
    );
  }

  /// Source frame width, in pixels.
  final int width;

  /// Source frame height, in pixels.
  final int height;

  final double fps;
  final int durationMs;
  final String presetId;

  /// Optional explicit target width. When both [targetWidth] and
  /// [targetHeight] are null, the planner uses the preset size
  /// (if any). Non-integral values are kept so the planner can
  /// issue [DeliveryScaleIssueCode.invalidScaleSpec].
  final num? targetWidth;

  /// Optional explicit target height.
  final num? targetHeight;

  /// Optional explicit flags id (`lanczos` / `bilinear` /
  /// `bicubic`). When omitted, the planner uses the catalogued
  /// preset flags (apply presets only).
  final String? flags;

  final String outputPixelFormat;

  DeliveryScalePreset get preset => DeliveryScalePreset.fromId(presetId);

  /// True when the caller supplied a complete explicit target.
  bool get hasExplicitTarget => targetWidth != null && targetHeight != null;

  /// True when the caller supplied at least one explicit edge.
  bool get hasAnyExplicitTarget => targetWidth != null || targetHeight != null;

  Map<String, Object?> toJson() => <String, Object?>{
    'durationMs': durationMs,
    if (flags != null) 'flags': flags,
    'fps': fps,
    'height': height,
    'outputPixelFormat': outputPixelFormat,
    'presetId': presetId,
    if (targetHeight != null) 'targetHeight': targetHeight,
    if (targetWidth != null) 'targetWidth': targetWidth,
    'width': width,
  };

  String toCanonicalJsonString() => deliveryScaleEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryScaleRequest &&
      other.width == width &&
      other.height == height &&
      other.fps == fps &&
      other.durationMs == durationMs &&
      other.presetId == presetId &&
      other.targetWidth == targetWidth &&
      other.targetHeight == targetHeight &&
      other.flags == flags &&
      other.outputPixelFormat == outputPixelFormat;

  @override
  int get hashCode => Object.hash(
    width,
    height,
    fps,
    durationMs,
    presetId,
    targetWidth,
    targetHeight,
    flags,
    outputPixelFormat,
  );
}
