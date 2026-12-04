/// Request models and structured issues for the Increment 28.02
/// delivery orientation-correction planner. Web-safe: no dart:io.
///
/// Inputs are caller-declared orientation enums (or catalogued
/// preset defaults). This module does not invent automatic
/// landscape / portrait detection or read EXIF / gravity metadata.
library;

import 'delivery_orientation_config.dart';
import 'delivery_orientation_json.dart';

/// Inclusive upper bound used when validating frame rate.
const double deliveryOrientationMaxFps = 240.0;

/// Default delivery pixel format written at the end of the graph.
const String deliveryOrientationDefaultOutputPixelFormat = 'yuv420p';

/// Schema id written into delivery-orientation plans (Increment 28.02).
const String deliveryOrientationSchemaVersion = 'studio.deliveryOrientation.v1';

/// Severity of a [DeliveryOrientationIssue].
enum DeliveryOrientationIssueSeverity {
  info,
  warning,
  error;

  static DeliveryOrientationIssueSeverity fromId(String id) {
    for (final value in DeliveryOrientationIssueSeverity.values) {
      if (value.name == id) return value;
    }
    throw ArgumentError.value(id, 'severity', 'unknown issue severity');
  }

  String toJson() => name;
}

/// Stable issue codes. [insufficientOrientationSpec] is the required
/// error when no legal orientation remains: the planner must not emit
/// a pass-through graph that pretends the picture was corrected.
enum DeliveryOrientationIssueCode {
  /// No legal orientation enum was declared (and the preset does not
  /// supply one). The plan is not OK and
  /// [DeliveryOrientationPlan.filterGraph] is empty.
  insufficientOrientationSpec('insufficientOrientationSpec'),

  /// The orientation kind came from the catalogued preset default
  /// because the request did not supply an explicit kind.
  orientationFromPresetDefaults('orientationFromPresetDefaults'),

  /// `passthrough` is not applied to the documented 180° chain: each
  /// step could independently skip and leave the picture unrotated.
  /// The graph emits the two `clock` transposes with no passthrough.
  passthroughIgnoredFor180('passthroughIgnoredFor180'),

  /// The requested `passthrough` would cause FFmpeg to skip the
  /// transpose because the source already matches that geometry.
  /// Planned output size stays equal to the source size.
  passthroughWouldSkip('passthroughWouldSkip');

  const DeliveryOrientationIssueCode(this.id);
  final String id;

  static DeliveryOrientationIssueCode fromId(String id) {
    for (final value in DeliveryOrientationIssueCode.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'code',
      'unknown delivery orientation issue code',
    );
  }

  String toJson() => id;
}

/// Structured planner issue.
final class DeliveryOrientationIssue {
  factory DeliveryOrientationIssue({
    required DeliveryOrientationIssueCode code,
    required DeliveryOrientationIssueSeverity severity,
    required String message,
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    deliveryOrientationRequireNonEmptyString(message, 'message');
    return DeliveryOrientationIssue._(
      code: code,
      severity: severity,
      message: message,
      details: deliveryOrientationUnmodifiableMap(details),
    );
  }

  const DeliveryOrientationIssue._({
    required this.code,
    required this.severity,
    required this.message,
    required this.details,
  });

  factory DeliveryOrientationIssue.fromJson(Map<String, Object?> json) {
    return DeliveryOrientationIssue(
      code: DeliveryOrientationIssueCode.fromId(
        deliveryOrientationRequireJsonString(json, 'code'),
      ),
      severity: DeliveryOrientationIssueSeverity.fromId(
        deliveryOrientationRequireJsonString(json, 'severity'),
      ),
      message: deliveryOrientationRequireJsonString(json, 'message'),
      details: json.containsKey('details') && json['details'] != null
          ? deliveryOrientationRequireJsonMap(json, 'details')
          : const <String, Object?>{},
    );
  }

  final DeliveryOrientationIssueCode code;
  final DeliveryOrientationIssueSeverity severity;
  final String message;
  final Map<String, Object?> details;

  Map<String, Object?> toJson() => <String, Object?>{
    'code': code.toJson(),
    if (details.isNotEmpty) 'details': details,
    'message': message,
    'severity': severity.toJson(),
  };

  String toCanonicalJsonString() =>
      deliveryOrientationEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryOrientationIssue &&
      other.code == code &&
      other.severity == severity &&
      other.message == message &&
      deliveryOrientationMapEquals(other.details, details);

  @override
  int get hashCode => Object.hash(code, severity, message, details.length);
}

/// Caller request: frame geometry plus a declared orientation.
///
/// There is no detector and no EXIF reader on this request. When
/// [orientationId] is omitted, the planner uses the catalogued
/// preset default (if any). [report_only] does not supply a default:
/// a request that still has no legal orientation returns
/// [DeliveryOrientationIssueCode.insufficientOrientationSpec].
///
/// [passthrough] is optional. `passthrough=portrait|landscape` is
/// emitted only when this field is set; `none` is never written.
final class DeliveryOrientationRequest {
  factory DeliveryOrientationRequest({
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required String presetId,
    String? orientationId,
    DeliveryOrientationPassthrough? passthrough,
    String outputPixelFormat = deliveryOrientationDefaultOutputPixelFormat,
  }) {
    deliveryOrientationRequireDimension(width, 'width');
    deliveryOrientationRequireDimension(height, 'height');
    final rate = deliveryOrientationCanonicalDouble(fps, 'fps');
    if (rate <= 0.0 || rate > deliveryOrientationMaxFps) {
      throw ArgumentError.value(
        fps,
        'fps',
        'must be in 0 (exclusive)..$deliveryOrientationMaxFps',
      );
    }
    deliveryOrientationRequireSafePositiveInt(durationMs, 'durationMs');
    deliveryOrientationRequireNonEmptyString(presetId, 'presetId');
    DeliveryOrientationPreset.fromId(presetId);
    if (orientationId != null) {
      deliveryOrientationRequireNonEmptyString(orientationId, 'orientationId');
      DeliveryOrientationKind.fromId(orientationId);
    }
    deliveryOrientationRequireNonEmptyString(
      outputPixelFormat,
      'outputPixelFormat',
    );
    return DeliveryOrientationRequest._(
      width: width,
      height: height,
      fps: rate,
      durationMs: durationMs,
      presetId: presetId,
      orientationId: orientationId,
      passthrough: passthrough,
      outputPixelFormat: outputPixelFormat,
    );
  }

  const DeliveryOrientationRequest._({
    required this.width,
    required this.height,
    required this.fps,
    required this.durationMs,
    required this.presetId,
    required this.orientationId,
    required this.passthrough,
    required this.outputPixelFormat,
  });

  factory DeliveryOrientationRequest.fromJson(Map<String, Object?> json) {
    final passthroughRaw = deliveryOrientationOptionalJsonString(
      json,
      'passthrough',
    );
    return DeliveryOrientationRequest(
      width: deliveryOrientationRequireJsonInt(json, 'width'),
      height: deliveryOrientationRequireJsonInt(json, 'height'),
      fps: deliveryOrientationRequireJsonFinite(json, 'fps'),
      durationMs: deliveryOrientationRequireJsonInt(json, 'durationMs'),
      presetId: deliveryOrientationRequireJsonString(json, 'presetId'),
      orientationId: deliveryOrientationOptionalJsonString(
        json,
        'orientationId',
      ),
      passthrough: passthroughRaw == null
          ? null
          : DeliveryOrientationPassthrough.fromId(passthroughRaw),
      outputPixelFormat:
          deliveryOrientationOptionalJsonString(json, 'outputPixelFormat') ??
          deliveryOrientationDefaultOutputPixelFormat,
    );
  }

  final int width;
  final int height;
  final double fps;
  final int durationMs;
  final String presetId;

  /// Optional explicit orientation kind id. When null, the planner
  /// uses the preset default (if the preset supplies one).
  final String? orientationId;

  /// Optional `portrait` / `landscape` passthrough. Emitted only
  /// when set, and never on the 180° chain.
  final DeliveryOrientationPassthrough? passthrough;

  final String outputPixelFormat;

  DeliveryOrientationPreset get preset =>
      DeliveryOrientationPreset.fromId(presetId);

  DeliveryOrientationKind? get orientation => orientationId == null
      ? null
      : DeliveryOrientationKind.fromId(orientationId!);

  /// True when the caller supplied an explicit orientation kind.
  bool get hasExplicitOrientation => orientationId != null;

  /// True when the caller explicitly requested a passthrough mode.
  bool get hasExplicitPassthrough => passthrough != null;

  Map<String, Object?> toJson() => <String, Object?>{
    'durationMs': durationMs,
    'fps': fps,
    'height': height,
    if (orientationId != null) 'orientationId': orientationId,
    'outputPixelFormat': outputPixelFormat,
    if (passthrough != null) 'passthrough': passthrough!.toJson(),
    'presetId': presetId,
    'width': width,
  };

  String toCanonicalJsonString() =>
      deliveryOrientationEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryOrientationRequest &&
      other.width == width &&
      other.height == height &&
      other.fps == fps &&
      other.durationMs == durationMs &&
      other.presetId == presetId &&
      other.orientationId == orientationId &&
      other.passthrough == passthrough &&
      other.outputPixelFormat == outputPixelFormat;

  @override
  int get hashCode => Object.hash(
    width,
    height,
    fps,
    durationMs,
    presetId,
    orientationId,
    passthrough,
    outputPixelFormat,
  );
}
