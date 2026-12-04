/// Request models and structured issues for the Increment 30.02
/// delivery photosensitivity planner. Web-safe: no dart:io.
///
/// Inputs are caller-declared `frames` / `threshold` / `skip` (or
/// catalogued preset defaults). This module does not analyze frames
/// or invent flash detection.
library;

import 'delivery_photosensitivity_config.dart';
import 'delivery_photosensitivity_json.dart';

export 'delivery_photosensitivity_json.dart'
    show
        deliveryPhotosensitivityDefaultFrames,
        deliveryPhotosensitivityDefaultSkip,
        deliveryPhotosensitivityDefaultThreshold,
        deliveryPhotosensitivityMaxDimension,
        deliveryPhotosensitivityMaxFrames,
        deliveryPhotosensitivityMaxSafeInt,
        deliveryPhotosensitivityMaxSkip,
        deliveryPhotosensitivityMaxThreshold,
        deliveryPhotosensitivityMinFrames,
        deliveryPhotosensitivityMinSkip,
        deliveryPhotosensitivityMinThreshold;

/// Inclusive upper bound used when validating frame rate.
const double deliveryPhotosensitivityMaxFps = 240.0;

/// Default delivery pixel format written at the end of the graph.
const String deliveryPhotosensitivityDefaultOutputPixelFormat = 'yuv420p';

/// Schema id written into delivery-photosensitivity plans
/// (Increment 30.02).
const String deliveryPhotosensitivitySchemaVersion =
    'studio.deliveryPhotosensitivity.v1';

/// Severity of a [DeliveryPhotosensitivityIssue].
enum DeliveryPhotosensitivityIssueSeverity {
  info,
  warning,
  error;

  static DeliveryPhotosensitivityIssueSeverity fromId(String id) {
    for (final value in DeliveryPhotosensitivityIssueSeverity.values) {
      if (value.name == id) return value;
    }
    throw ArgumentError.value(id, 'severity', 'unknown issue severity');
  }

  String toJson() => name;
}

/// Stable issue codes. [insufficientPhotosensitivitySpec] is the
/// required error when no legal photosensitivity spec remains: the
/// planner must not emit a pass-through graph that pretends flashes
/// were suppressed.
enum DeliveryPhotosensitivityIssueCode {
  /// No legal frames/threshold/skip triple was declared (and the
  /// preset does not supply one). The plan is not OK and
  /// [DeliveryPhotosensitivityPlan.filterGraph] is empty.
  insufficientPhotosensitivitySpec('insufficientPhotosensitivitySpec'),

  /// One or more parameters came from the catalogued preset default
  /// because the request omitted them.
  photosensitivityFromPresetDefaults('photosensitivityFromPresetDefaults'),

  /// One or more caller- or preset-supplied parameters were clamped
  /// into the plan-verified FFmpeg 7.1.5 range.
  photosensitivityParametersClamped('photosensitivityParametersClamped');

  const DeliveryPhotosensitivityIssueCode(this.id);
  final String id;

  static DeliveryPhotosensitivityIssueCode fromId(String id) {
    for (final value in DeliveryPhotosensitivityIssueCode.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'code',
      'unknown delivery photosensitivity issue code',
    );
  }

  String toJson() => id;
}

/// Structured planner issue.
final class DeliveryPhotosensitivityIssue {
  factory DeliveryPhotosensitivityIssue({
    required DeliveryPhotosensitivityIssueCode code,
    required DeliveryPhotosensitivityIssueSeverity severity,
    required String message,
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    deliveryPhotosensitivityRequireNonEmptyString(message, 'message');
    return DeliveryPhotosensitivityIssue._(
      code: code,
      severity: severity,
      message: message,
      details: deliveryPhotosensitivityUnmodifiableMap(details),
    );
  }

  const DeliveryPhotosensitivityIssue._({
    required this.code,
    required this.severity,
    required this.message,
    required this.details,
  });

  factory DeliveryPhotosensitivityIssue.fromJson(Map<String, Object?> json) {
    return DeliveryPhotosensitivityIssue(
      code: DeliveryPhotosensitivityIssueCode.fromId(
        deliveryPhotosensitivityRequireJsonString(json, 'code'),
      ),
      severity: DeliveryPhotosensitivityIssueSeverity.fromId(
        deliveryPhotosensitivityRequireJsonString(json, 'severity'),
      ),
      message: deliveryPhotosensitivityRequireJsonString(json, 'message'),
      details: json.containsKey('details') && json['details'] != null
          ? deliveryPhotosensitivityRequireJsonMap(json, 'details')
          : const <String, Object?>{},
    );
  }

  final DeliveryPhotosensitivityIssueCode code;
  final DeliveryPhotosensitivityIssueSeverity severity;
  final String message;
  final Map<String, Object?> details;

  Map<String, Object?> toJson() => <String, Object?>{
    'code': code.toJson(),
    if (details.isNotEmpty) 'details': details,
    'message': message,
    'severity': severity.toJson(),
  };

  String toCanonicalJsonString() =>
      deliveryPhotosensitivityEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryPhotosensitivityIssue &&
      other.code == code &&
      other.severity == severity &&
      other.message == message &&
      deliveryPhotosensitivityMapEquals(other.details, details);

  @override
  int get hashCode => Object.hash(code, severity, message, details.length);
}

/// Caller request: frame geometry plus a declared photosensitivity
/// window / threshold (or a catalogued preset).
///
/// There is no detector and no "judged safe" field on this request.
/// When [frames], [threshold], or [skip] is omitted, the planner
/// uses the catalogued preset default (if any). [report_only] does
/// not supply defaults: a request that still has no complete legal
/// spec returns
/// [DeliveryPhotosensitivityIssueCode.insufficientPhotosensitivitySpec].
///
/// This request has no bypass or enable field; the compiler never
/// emits `bypass` or `enable=`.
final class DeliveryPhotosensitivityRequest {
  factory DeliveryPhotosensitivityRequest({
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required String presetId,
    int? frames,
    double? threshold,
    int? skip,
    String outputPixelFormat = deliveryPhotosensitivityDefaultOutputPixelFormat,
  }) {
    deliveryPhotosensitivityRequireDimension(width, 'width');
    deliveryPhotosensitivityRequireDimension(height, 'height');
    final rate = deliveryPhotosensitivityCanonicalDouble(fps, 'fps');
    if (rate <= 0.0 || rate > deliveryPhotosensitivityMaxFps) {
      throw ArgumentError.value(
        fps,
        'fps',
        'must be in 0 (exclusive)..$deliveryPhotosensitivityMaxFps',
      );
    }
    deliveryPhotosensitivityRequireSafePositiveInt(durationMs, 'durationMs');
    deliveryPhotosensitivityRequireNonEmptyString(presetId, 'presetId');
    DeliveryPhotosensitivityPreset.fromId(presetId);
    if (frames != null) {
      deliveryPhotosensitivityRequireSafeInt(frames, 'frames');
    }
    final canonicalThreshold = threshold == null
        ? null
        : deliveryPhotosensitivityCanonicalDouble(threshold, 'threshold');
    if (skip != null) {
      deliveryPhotosensitivityRequireSafeInt(skip, 'skip');
    }
    deliveryPhotosensitivityRequireNonEmptyString(
      outputPixelFormat,
      'outputPixelFormat',
    );
    return DeliveryPhotosensitivityRequest._(
      width: width,
      height: height,
      fps: rate,
      durationMs: durationMs,
      presetId: presetId,
      frames: frames,
      threshold: canonicalThreshold,
      skip: skip,
      outputPixelFormat: outputPixelFormat,
    );
  }

  const DeliveryPhotosensitivityRequest._({
    required this.width,
    required this.height,
    required this.fps,
    required this.durationMs,
    required this.presetId,
    required this.frames,
    required this.threshold,
    required this.skip,
    required this.outputPixelFormat,
  });

  factory DeliveryPhotosensitivityRequest.fromJson(Map<String, Object?> json) {
    return DeliveryPhotosensitivityRequest(
      width: deliveryPhotosensitivityRequireJsonInt(json, 'width'),
      height: deliveryPhotosensitivityRequireJsonInt(json, 'height'),
      fps: deliveryPhotosensitivityRequireJsonFinite(json, 'fps'),
      durationMs: deliveryPhotosensitivityRequireJsonInt(json, 'durationMs'),
      presetId: deliveryPhotosensitivityRequireJsonString(json, 'presetId'),
      frames: deliveryPhotosensitivityOptionalJsonInt(json, 'frames'),
      threshold: deliveryPhotosensitivityOptionalJsonFinite(json, 'threshold'),
      skip: deliveryPhotosensitivityOptionalJsonInt(json, 'skip'),
      outputPixelFormat:
          deliveryPhotosensitivityOptionalJsonString(
            json,
            'outputPixelFormat',
          ) ??
          deliveryPhotosensitivityDefaultOutputPixelFormat,
    );
  }

  final int width;
  final int height;
  final double fps;
  final int durationMs;
  final String presetId;

  /// Optional explicit window length in frames. When null, the
  /// planner uses the preset default (if the preset supplies one).
  final int? frames;

  /// Optional explicit detection threshold. Smaller is stricter.
  /// When null, the planner uses the preset default (if any).
  final double? threshold;

  /// Optional explicit pixel-sample skip. When null, the planner
  /// uses the preset default (if any).
  final int? skip;

  final String outputPixelFormat;

  DeliveryPhotosensitivityPreset get preset =>
      DeliveryPhotosensitivityPreset.fromId(presetId);

  /// True when the caller supplied a complete explicit
  /// frames/threshold/skip triple.
  bool get hasExplicitSpec =>
      frames != null && threshold != null && skip != null;

  /// True when the caller supplied at least one explicit parameter.
  bool get hasAnyExplicitParameter =>
      frames != null || threshold != null || skip != null;

  Map<String, Object?> toJson() => <String, Object?>{
    'durationMs': durationMs,
    'fps': fps,
    if (frames != null) 'frames': frames,
    'height': height,
    'outputPixelFormat': outputPixelFormat,
    'presetId': presetId,
    if (skip != null) 'skip': skip,
    if (threshold != null) 'threshold': threshold,
    'width': width,
  };

  String toCanonicalJsonString() =>
      deliveryPhotosensitivityEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryPhotosensitivityRequest &&
      other.width == width &&
      other.height == height &&
      other.fps == fps &&
      other.durationMs == durationMs &&
      other.presetId == presetId &&
      other.frames == frames &&
      other.threshold == threshold &&
      other.skip == skip &&
      other.outputPixelFormat == outputPixelFormat;

  @override
  int get hashCode => Object.hash(
    width,
    height,
    fps,
    durationMs,
    presetId,
    frames,
    threshold,
    skip,
    outputPixelFormat,
  );
}
