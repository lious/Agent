/// Request models and structured issues for the Increment 29.02
/// delivery mirror-flip planner. Web-safe: no dart:io.
///
/// Inputs are caller-declared flip enums (or catalogued preset
/// defaults). This module does not invent selfie-mirror detection
/// or read EXIF / orientation mirror flags.
library;

import 'delivery_flip_config.dart';
import 'delivery_flip_json.dart';

/// Inclusive upper bound used when validating frame rate.
const double deliveryFlipMaxFps = 240.0;

/// Default delivery pixel format written at the end of the graph.
const String deliveryFlipDefaultOutputPixelFormat = 'yuv420p';

/// Schema id written into delivery-flip plans (Increment 29.02).
const String deliveryFlipSchemaVersion = 'studio.deliveryFlip.v1';

/// Severity of a [DeliveryFlipIssue].
enum DeliveryFlipIssueSeverity {
  info,
  warning,
  error;

  static DeliveryFlipIssueSeverity fromId(String id) {
    for (final value in DeliveryFlipIssueSeverity.values) {
      if (value.name == id) return value;
    }
    throw ArgumentError.value(id, 'severity', 'unknown issue severity');
  }

  String toJson() => name;
}

/// Stable issue codes. [insufficientFlipSpec] is the required error
/// when no legal flip remains: the planner must not emit a
/// pass-through graph that pretends the picture was flipped.
enum DeliveryFlipIssueCode {
  /// No legal flip enum was declared (and the preset does not supply
  /// one). The plan is not OK and [DeliveryFlipPlan.filterGraph] is
  /// empty.
  insufficientFlipSpec('insufficientFlipSpec'),

  /// The flip kind came from the catalogued preset default because
  /// the request did not supply an explicit kind.
  flipFromPresetDefaults('flipFromPresetDefaults');

  const DeliveryFlipIssueCode(this.id);
  final String id;

  static DeliveryFlipIssueCode fromId(String id) {
    for (final value in DeliveryFlipIssueCode.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'code', 'unknown delivery flip issue code');
  }

  String toJson() => id;
}

/// Structured planner issue.
final class DeliveryFlipIssue {
  factory DeliveryFlipIssue({
    required DeliveryFlipIssueCode code,
    required DeliveryFlipIssueSeverity severity,
    required String message,
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    deliveryFlipRequireNonEmptyString(message, 'message');
    return DeliveryFlipIssue._(
      code: code,
      severity: severity,
      message: message,
      details: deliveryFlipUnmodifiableMap(details),
    );
  }

  const DeliveryFlipIssue._({
    required this.code,
    required this.severity,
    required this.message,
    required this.details,
  });

  factory DeliveryFlipIssue.fromJson(Map<String, Object?> json) {
    return DeliveryFlipIssue(
      code: DeliveryFlipIssueCode.fromId(
        deliveryFlipRequireJsonString(json, 'code'),
      ),
      severity: DeliveryFlipIssueSeverity.fromId(
        deliveryFlipRequireJsonString(json, 'severity'),
      ),
      message: deliveryFlipRequireJsonString(json, 'message'),
      details: json.containsKey('details') && json['details'] != null
          ? deliveryFlipRequireJsonMap(json, 'details')
          : const <String, Object?>{},
    );
  }

  final DeliveryFlipIssueCode code;
  final DeliveryFlipIssueSeverity severity;
  final String message;
  final Map<String, Object?> details;

  Map<String, Object?> toJson() => <String, Object?>{
    'code': code.toJson(),
    if (details.isNotEmpty) 'details': details,
    'message': message,
    'severity': severity.toJson(),
  };

  String toCanonicalJsonString() => deliveryFlipEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryFlipIssue &&
      other.code == code &&
      other.severity == severity &&
      other.message == message &&
      deliveryFlipMapEquals(other.details, details);

  @override
  int get hashCode => Object.hash(code, severity, message, details.length);
}

/// Caller request: frame geometry plus a declared flip.
///
/// There is no detector and no EXIF reader on this request. When
/// [flipId] is omitted, the planner uses the catalogued preset
/// default (if any). [report_only] does not supply a default: a
/// request that still has no legal flip returns
/// [DeliveryFlipIssueCode.insufficientFlipSpec].
///
/// This request has no passthrough field; the compiler never emits
/// `passthrough` or `enable=`.
final class DeliveryFlipRequest {
  factory DeliveryFlipRequest({
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required String presetId,
    String? flipId,
    String outputPixelFormat = deliveryFlipDefaultOutputPixelFormat,
  }) {
    deliveryFlipRequireDimension(width, 'width');
    deliveryFlipRequireDimension(height, 'height');
    final rate = deliveryFlipCanonicalDouble(fps, 'fps');
    if (rate <= 0.0 || rate > deliveryFlipMaxFps) {
      throw ArgumentError.value(
        fps,
        'fps',
        'must be in 0 (exclusive)..$deliveryFlipMaxFps',
      );
    }
    deliveryFlipRequireSafePositiveInt(durationMs, 'durationMs');
    deliveryFlipRequireNonEmptyString(presetId, 'presetId');
    DeliveryFlipPreset.fromId(presetId);
    if (flipId != null) {
      deliveryFlipRequireNonEmptyString(flipId, 'flipId');
      DeliveryFlipKind.fromId(flipId);
    }
    deliveryFlipRequireNonEmptyString(outputPixelFormat, 'outputPixelFormat');
    return DeliveryFlipRequest._(
      width: width,
      height: height,
      fps: rate,
      durationMs: durationMs,
      presetId: presetId,
      flipId: flipId,
      outputPixelFormat: outputPixelFormat,
    );
  }

  const DeliveryFlipRequest._({
    required this.width,
    required this.height,
    required this.fps,
    required this.durationMs,
    required this.presetId,
    required this.flipId,
    required this.outputPixelFormat,
  });

  factory DeliveryFlipRequest.fromJson(Map<String, Object?> json) {
    return DeliveryFlipRequest(
      width: deliveryFlipRequireJsonInt(json, 'width'),
      height: deliveryFlipRequireJsonInt(json, 'height'),
      fps: deliveryFlipRequireJsonFinite(json, 'fps'),
      durationMs: deliveryFlipRequireJsonInt(json, 'durationMs'),
      presetId: deliveryFlipRequireJsonString(json, 'presetId'),
      flipId: deliveryFlipOptionalJsonString(json, 'flipId'),
      outputPixelFormat:
          deliveryFlipOptionalJsonString(json, 'outputPixelFormat') ??
          deliveryFlipDefaultOutputPixelFormat,
    );
  }

  final int width;
  final int height;
  final double fps;
  final int durationMs;
  final String presetId;

  /// Optional explicit flip kind id. When null, the planner uses
  /// the preset default (if the preset supplies one).
  final String? flipId;

  final String outputPixelFormat;

  DeliveryFlipPreset get preset => DeliveryFlipPreset.fromId(presetId);

  DeliveryFlipKind? get flip =>
      flipId == null ? null : DeliveryFlipKind.fromId(flipId!);

  /// True when the caller supplied an explicit flip kind.
  bool get hasExplicitFlip => flipId != null;

  Map<String, Object?> toJson() => <String, Object?>{
    'durationMs': durationMs,
    if (flipId != null) 'flipId': flipId,
    'fps': fps,
    'height': height,
    'outputPixelFormat': outputPixelFormat,
    'presetId': presetId,
    'width': width,
  };

  String toCanonicalJsonString() => deliveryFlipEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryFlipRequest &&
      other.width == width &&
      other.height == height &&
      other.fps == fps &&
      other.durationMs == durationMs &&
      other.presetId == presetId &&
      other.flipId == flipId &&
      other.outputPixelFormat == outputPixelFormat;

  @override
  int get hashCode => Object.hash(
    width,
    height,
    fps,
    durationMs,
    presetId,
    flipId,
    outputPixelFormat,
  );
}
