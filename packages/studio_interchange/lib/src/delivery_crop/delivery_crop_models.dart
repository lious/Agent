/// Request models and structured issues for the Increment 34.02
/// delivery even-crop planner. Web-safe: no dart:io.
///
/// Inputs are a caller-declared even target width and height plus
/// an optional origin `x` / `y` (or a catalogued apply-preset
/// size and origin). This module does not invent a target size or
/// auto-fit a delivery platform.
library;

import 'delivery_crop_config.dart';
import 'delivery_crop_json.dart';

export 'delivery_crop_json.dart'
    show
        deliveryCropCenteredOrigin,
        deliveryCropDefaultOutputPixelFormat,
        deliveryCropFilterToken,
        deliveryCropIllegalOriginKind,
        deliveryCropIllegalOriginReason,
        deliveryCropIllegalTargetKind,
        deliveryCropIllegalTargetReason,
        deliveryCropIsLegalEvenDimension,
        deliveryCropIsLegalOrigin,
        deliveryCropLockedGraph,
        deliveryCropMaxDimension,
        deliveryCropMaxFps,
        deliveryCropMaxSafeInt,
        deliveryCropSchemaVersion;

/// Severity of a [DeliveryCropIssue].
enum DeliveryCropIssueSeverity {
  info,
  warning,
  error;

  static DeliveryCropIssueSeverity fromId(String id) {
    for (final value in DeliveryCropIssueSeverity.values) {
      if (value.name == id) return value;
    }
    throw ArgumentError.value(id, 'severity', 'unknown issue severity');
  }

  String toJson() => name;
}

/// Stable issue codes.
///
/// [insufficientCropSpec] is the required error when the caller
/// (and preset) supplied no complete target: the planner must not
/// invent a size, invent a centered TARGET, mix a partial caller
/// spec with preset defaults, or emit a bare `crop` that pretends
/// the frame was cropped. [invalidCropSpec] is the required error
/// when a complete target or origin was declared but is
/// non-positive (except origin `0`, which is legal), non-integer,
/// odd (width or height), or out of bounds. The planner never
/// clamps and never relies on FFmpeg to reject odd windows or
/// oversized crops.
enum DeliveryCropIssueCode {
  /// No complete legal even target was declared (missing width or
  /// height, a partial pair, or a partial origin). The plan is not
  /// OK and [DeliveryCropPlan.filterGraph] is empty.
  insufficientCropSpec('insufficientCropSpec'),

  /// A complete target or origin was declared but is illegal
  /// (non-positive, non-integer, odd width/height, or out of
  /// bounds). The plan is not OK and
  /// [DeliveryCropPlan.filterGraph] is empty.
  invalidCropSpec('invalidCropSpec'),

  /// The target size (and catalogued origin, when the preset
  /// supplies one) was taken from the catalogued apply-preset
  /// default because the request omitted both width and height.
  cropFromPresetDefaults('cropFromPresetDefaults');

  const DeliveryCropIssueCode(this.id);
  final String id;

  static DeliveryCropIssueCode fromId(String id) {
    for (final value in DeliveryCropIssueCode.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'code', 'unknown delivery crop issue code');
  }

  String toJson() => id;
}

/// Structured planner issue.
final class DeliveryCropIssue {
  factory DeliveryCropIssue({
    required DeliveryCropIssueCode code,
    required DeliveryCropIssueSeverity severity,
    required String message,
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    deliveryCropRequireNonEmptyString(message, 'message');
    return DeliveryCropIssue._(
      code: code,
      severity: severity,
      message: message,
      details: deliveryCropUnmodifiableMap(details),
    );
  }

  const DeliveryCropIssue._({
    required this.code,
    required this.severity,
    required this.message,
    required this.details,
  });

  factory DeliveryCropIssue.fromJson(Map<String, Object?> json) {
    return DeliveryCropIssue(
      code: DeliveryCropIssueCode.fromId(
        deliveryCropRequireJsonString(json, 'code'),
      ),
      severity: DeliveryCropIssueSeverity.fromId(
        deliveryCropRequireJsonString(json, 'severity'),
      ),
      message: deliveryCropRequireJsonString(json, 'message'),
      details: json.containsKey('details') && json['details'] != null
          ? deliveryCropRequireJsonMap(json, 'details')
          : const <String, Object?>{},
    );
  }

  final DeliveryCropIssueCode code;
  final DeliveryCropIssueSeverity severity;
  final String message;
  final Map<String, Object?> details;

  Map<String, Object?> toJson() => <String, Object?>{
    'code': code.toJson(),
    if (details.isNotEmpty) 'details': details,
    'message': message,
    'severity': severity.toJson(),
  };

  String toCanonicalJsonString() => deliveryCropEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryCropIssue &&
      other.code == code &&
      other.severity == severity &&
      other.message == message &&
      deliveryCropMapEquals(other.details, details);

  @override
  int get hashCode => Object.hash(code, severity, message, details.length);
}

/// Caller request: source frame geometry plus a declared even
/// crop size and optional origin (or a catalogued apply preset).
///
/// There is no auto-fit, platform detector, or letterbox detector
/// on this request. When [targetWidth] and [targetHeight] are both
/// omitted, the planner uses the catalogued size (if the preset
/// supplies one). A partial target is never mixed with preset
/// defaults, and a missing width or height never invents a
/// centered TARGET. When [x] and [y] are both omitted, the
/// planner uses the catalogued origin (if any) or computes the
/// integer-literal center. A partial origin is never completed
/// by inventing the missing axis.
/// [DeliveryCropPreset.reportOnly] does not supply a size: a
/// request that still has no complete legal even target returns
/// [DeliveryCropIssueCode.insufficientCropSpec].
///
/// This request has no `enable` or `keep_aspect` field; the
/// compiler never emits `enable=` or `keep_aspect=1`.
final class DeliveryCropRequest {
  factory DeliveryCropRequest({
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required String presetId,
    num? targetWidth,
    num? targetHeight,
    num? x,
    num? y,
    String outputPixelFormat = deliveryCropDefaultOutputPixelFormat,
  }) {
    deliveryCropRequireDimension(width, 'width');
    deliveryCropRequireDimension(height, 'height');
    final rate = deliveryCropCanonicalDouble(fps, 'fps');
    if (rate <= 0.0 || rate > deliveryCropMaxFps) {
      throw ArgumentError.value(
        fps,
        'fps',
        'must be in 0 (exclusive)..$deliveryCropMaxFps',
      );
    }
    deliveryCropRequireSafePositiveInt(durationMs, 'durationMs');
    deliveryCropRequireNonEmptyString(presetId, 'presetId');
    DeliveryCropPreset.fromId(presetId);
    final canonicalWidth = targetWidth == null
        ? null
        : deliveryCropCanonicalNumber(targetWidth, 'targetWidth');
    final canonicalHeight = targetHeight == null
        ? null
        : deliveryCropCanonicalNumber(targetHeight, 'targetHeight');
    final canonicalX = x == null ? null : deliveryCropCanonicalNumber(x, 'x');
    final canonicalY = y == null ? null : deliveryCropCanonicalNumber(y, 'y');
    deliveryCropRequireNonEmptyString(outputPixelFormat, 'outputPixelFormat');
    return DeliveryCropRequest._(
      width: width,
      height: height,
      fps: rate,
      durationMs: durationMs,
      presetId: presetId,
      targetWidth: canonicalWidth,
      targetHeight: canonicalHeight,
      x: canonicalX,
      y: canonicalY,
      outputPixelFormat: outputPixelFormat,
    );
  }

  const DeliveryCropRequest._({
    required this.width,
    required this.height,
    required this.fps,
    required this.durationMs,
    required this.presetId,
    required this.targetWidth,
    required this.targetHeight,
    required this.x,
    required this.y,
    required this.outputPixelFormat,
  });

  factory DeliveryCropRequest.fromJson(Map<String, Object?> json) {
    return DeliveryCropRequest(
      width: deliveryCropRequireJsonInt(json, 'width'),
      height: deliveryCropRequireJsonInt(json, 'height'),
      fps: deliveryCropRequireJsonFinite(json, 'fps'),
      durationMs: deliveryCropRequireJsonInt(json, 'durationMs'),
      presetId: deliveryCropRequireJsonString(json, 'presetId'),
      targetWidth: deliveryCropOptionalJsonNumber(json, 'targetWidth'),
      targetHeight: deliveryCropOptionalJsonNumber(json, 'targetHeight'),
      x: deliveryCropOptionalJsonNumber(json, 'x'),
      y: deliveryCropOptionalJsonNumber(json, 'y'),
      outputPixelFormat:
          deliveryCropOptionalJsonString(json, 'outputPixelFormat') ??
          deliveryCropDefaultOutputPixelFormat,
    );
  }

  /// Source frame width, in pixels.
  final int width;

  /// Source frame height, in pixels.
  final int height;

  final double fps;
  final int durationMs;
  final String presetId;

  /// Optional explicit crop width. When both [targetWidth] and
  /// [targetHeight] are null, the planner uses the preset size
  /// (if any). Non-integral values are kept so the planner can
  /// issue [DeliveryCropIssueCode.invalidCropSpec].
  final num? targetWidth;

  /// Optional explicit crop height.
  final num? targetHeight;

  /// Optional explicit origin x. Origin `0` is legal. When both
  /// [x] and [y] are null, the planner uses the preset origin (if
  /// any) or computes the integer-literal center.
  final num? x;

  /// Optional explicit origin y. Origin `0` is legal; odd origins
  /// are legal.
  final num? y;

  final String outputPixelFormat;

  DeliveryCropPreset get preset => DeliveryCropPreset.fromId(presetId);

  /// True when the caller supplied a complete explicit target.
  bool get hasExplicitTarget => targetWidth != null && targetHeight != null;

  /// True when the caller supplied at least one explicit edge.
  bool get hasAnyExplicitTarget => targetWidth != null || targetHeight != null;

  /// True when the caller supplied a complete explicit origin.
  bool get hasExplicitOrigin => x != null && y != null;

  /// True when the caller supplied at least one origin axis.
  bool get hasAnyExplicitOrigin => x != null || y != null;

  Map<String, Object?> toJson() => <String, Object?>{
    'durationMs': durationMs,
    'fps': fps,
    'height': height,
    'outputPixelFormat': outputPixelFormat,
    'presetId': presetId,
    if (targetHeight != null) 'targetHeight': targetHeight,
    if (targetWidth != null) 'targetWidth': targetWidth,
    'width': width,
    if (x != null) 'x': x,
    if (y != null) 'y': y,
  };

  String toCanonicalJsonString() => deliveryCropEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryCropRequest &&
      other.width == width &&
      other.height == height &&
      other.fps == fps &&
      other.durationMs == durationMs &&
      other.presetId == presetId &&
      other.targetWidth == targetWidth &&
      other.targetHeight == targetHeight &&
      other.x == x &&
      other.y == y &&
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
    x,
    y,
    outputPixelFormat,
  );
}
