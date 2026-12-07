/// Request models and structured issues for the Increment 36.02
/// delivery finisher bake planner. Web-safe: no dart:io.
///
/// Inputs are an ordered list of already-landed delivery preset ids
/// (or a catalogued bake-preset default chain). This module does
/// not invent crop/tpad semantics or emit `stop_mode=clone`.
library;

import 'delivery_finisher_bake_config.dart';
import 'delivery_finisher_bake_json.dart';

export 'delivery_finisher_bake_json.dart'
    show
        deliveryFinisherBakeDefaultOutputPixelFormat,
        deliveryFinisherBakeExtractCoreFilter,
        deliveryFinisherBakeIntermediatePad,
        deliveryFinisherBakeMaxDimension,
        deliveryFinisherBakeMaxDurationSeconds,
        deliveryFinisherBakeMaxFps,
        deliveryFinisherBakeMaxSafeInt,
        deliveryFinisherBakeSchemaVersion,
        deliveryFinisherBakeStitchCores;

/// Severity of a [DeliveryFinisherBakeIssue].
enum DeliveryFinisherBakeIssueSeverity {
  info,
  warning,
  error;

  static DeliveryFinisherBakeIssueSeverity fromId(String id) {
    for (final value in DeliveryFinisherBakeIssueSeverity.values) {
      if (value.name == id) return value;
    }
    throw ArgumentError.value(id, 'severity', 'unknown issue severity');
  }

  String toJson() => name;
}

/// Stable issue codes.
///
/// [insufficientBakeSpec] is the required error when every segment
/// was skipped (report_only / empty / insufficient child) or no
/// segment list was supplied — the plan is not OK and
/// [DeliveryFinisherBakePlan.filterGraph] is empty. Never pass the
/// source through as a successful bake.
/// [invalidBakeSpec] is the required error when the caller ordered
/// black pad before geometry, named an unknown segment, or a child
/// planner rejected a requested apply segment as invalid. The
/// planner never clamps or auto-reorders.
/// [bakeFromPresetDefaults] is the info note when a bake preset
/// supplied the locked segment chain because the request omitted
/// an explicit [DeliveryFinisherBakeRequest.segmentIds].
enum DeliveryFinisherBakeIssueCode {
  /// No applicable bake segment remained. The plan is not OK and
  /// [DeliveryFinisherBakePlan.filterGraph] is empty.
  insufficientBakeSpec('insufficientBakeSpec'),

  /// The ordered segment list is illegal (black pad before
  /// geometry, unknown id, or an invalid child apply). The plan is
  /// not OK and [DeliveryFinisherBakePlan.filterGraph] is empty.
  invalidBakeSpec('invalidBakeSpec'),

  /// The segment chain was taken from the catalogued bake-preset
  /// default because the request omitted an explicit segment list.
  bakeFromPresetDefaults('bakeFromPresetDefaults');

  const DeliveryFinisherBakeIssueCode(this.id);
  final String id;

  static DeliveryFinisherBakeIssueCode fromId(String id) {
    for (final value in DeliveryFinisherBakeIssueCode.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'code',
      'unknown delivery finisher bake issue code',
    );
  }

  String toJson() => id;
}

/// Structured planner issue.
final class DeliveryFinisherBakeIssue {
  factory DeliveryFinisherBakeIssue({
    required DeliveryFinisherBakeIssueCode code,
    required DeliveryFinisherBakeIssueSeverity severity,
    required String message,
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    deliveryFinisherBakeRequireNonEmptyString(message, 'message');
    return DeliveryFinisherBakeIssue._(
      code: code,
      severity: severity,
      message: message,
      details: deliveryFinisherBakeUnmodifiableMap(details),
    );
  }

  const DeliveryFinisherBakeIssue._({
    required this.code,
    required this.severity,
    required this.message,
    required this.details,
  });

  factory DeliveryFinisherBakeIssue.fromJson(Map<String, Object?> json) {
    return DeliveryFinisherBakeIssue(
      code: DeliveryFinisherBakeIssueCode.fromId(
        deliveryFinisherBakeRequireJsonString(json, 'code'),
      ),
      severity: DeliveryFinisherBakeIssueSeverity.fromId(
        deliveryFinisherBakeRequireJsonString(json, 'severity'),
      ),
      message: deliveryFinisherBakeRequireJsonString(json, 'message'),
      details: json.containsKey('details') && json['details'] != null
          ? deliveryFinisherBakeRequireJsonMap(json, 'details')
          : const <String, Object?>{},
    );
  }

  final DeliveryFinisherBakeIssueCode code;
  final DeliveryFinisherBakeIssueSeverity severity;
  final String message;
  final Map<String, Object?> details;

  Map<String, Object?> toJson() => <String, Object?>{
    'code': code.toJson(),
    if (details.isNotEmpty) 'details': details,
    'message': message,
    'severity': severity.toJson(),
  };

  String toCanonicalJsonString() =>
      deliveryFinisherBakeEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryFinisherBakeIssue &&
      other.code == code &&
      other.severity == severity &&
      other.message == message &&
      deliveryFinisherBakeMapEquals(other.details, details);

  @override
  int get hashCode => Object.hash(code, severity, message, details.length);
}

/// Caller request: source frame geometry plus an ordered list of
/// already-landed delivery preset ids (or a catalogued bake
/// preset).
///
/// There is no auto detector on this request. When [segmentIds] is
/// omitted, the planner uses the catalogued bake-preset chain (if
/// the preset supplies one). An empty explicit list is never mixed
/// with preset defaults and never counts as a successful bake.
/// Domain order must keep geometry before black pad; reversing that
/// returns [DeliveryFinisherBakeIssueCode.invalidBakeSpec].
/// [DeliveryFinisherBakePreset.reportOnly] does not supply segments:
/// a request that still has no applicable segment returns
/// [DeliveryFinisherBakeIssueCode.insufficientBakeSpec].
final class DeliveryFinisherBakeRequest {
  factory DeliveryFinisherBakeRequest({
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required String presetId,
    List<String>? segmentIds,
    String outputPixelFormat = deliveryFinisherBakeDefaultOutputPixelFormat,
  }) {
    deliveryFinisherBakeRequireDimension(width, 'width');
    deliveryFinisherBakeRequireDimension(height, 'height');
    final rate = deliveryFinisherBakeCanonicalDouble(fps, 'fps');
    if (rate <= 0.0 || rate > deliveryFinisherBakeMaxFps) {
      throw ArgumentError.value(
        fps,
        'fps',
        'must be in 0 (exclusive)..$deliveryFinisherBakeMaxFps',
      );
    }
    deliveryFinisherBakeRequireSafePositiveInt(durationMs, 'durationMs');
    deliveryFinisherBakeRequireNonEmptyString(presetId, 'presetId');
    DeliveryFinisherBakePreset.fromId(presetId);
    List<String>? canonicalSegments;
    if (segmentIds != null) {
      canonicalSegments = [
        for (final id in segmentIds)
          deliveryFinisherBakeRequireNonEmptyString(id, 'segmentIds[]'),
      ];
    }
    deliveryFinisherBakeRequireNonEmptyString(
      outputPixelFormat,
      'outputPixelFormat',
    );
    return DeliveryFinisherBakeRequest._(
      width: width,
      height: height,
      fps: rate,
      durationMs: durationMs,
      presetId: presetId,
      segmentIds: canonicalSegments == null
          ? null
          : deliveryFinisherBakeUnmodifiableList(canonicalSegments),
      outputPixelFormat: outputPixelFormat,
    );
  }

  const DeliveryFinisherBakeRequest._({
    required this.width,
    required this.height,
    required this.fps,
    required this.durationMs,
    required this.presetId,
    required this.segmentIds,
    required this.outputPixelFormat,
  });

  factory DeliveryFinisherBakeRequest.fromJson(Map<String, Object?> json) {
    return DeliveryFinisherBakeRequest(
      width: deliveryFinisherBakeRequireJsonInt(json, 'width'),
      height: deliveryFinisherBakeRequireJsonInt(json, 'height'),
      fps: deliveryFinisherBakeRequireJsonFinite(json, 'fps'),
      durationMs: deliveryFinisherBakeRequireJsonInt(json, 'durationMs'),
      presetId: deliveryFinisherBakeRequireJsonString(json, 'presetId'),
      segmentIds: deliveryFinisherBakeOptionalJsonStringList(
        json,
        'segmentIds',
      ),
      outputPixelFormat:
          deliveryFinisherBakeOptionalJsonString(json, 'outputPixelFormat') ??
              deliveryFinisherBakeDefaultOutputPixelFormat,
    );
  }

  /// Source frame width, in pixels.
  final int width;

  /// Source frame height, in pixels.
  final int height;

  final double fps;
  final int durationMs;
  final String presetId;

  /// Optional explicit ordered delivery segment ids. When null, the
  /// planner uses the bake-preset defaults (if any). An explicit
  /// empty list yields
  /// [DeliveryFinisherBakeIssueCode.insufficientBakeSpec].
  final List<String>? segmentIds;

  final String outputPixelFormat;

  DeliveryFinisherBakePreset get preset =>
      DeliveryFinisherBakePreset.fromId(presetId);

  /// True when the caller supplied an explicit segment list.
  bool get hasExplicitSegmentIds => segmentIds != null;

  /// Source duration in seconds derived from [durationMs].
  double get sourceDurationSeconds => durationMs / 1000.0;

  Map<String, Object?> toJson() => <String, Object?>{
    'durationMs': durationMs,
    'fps': fps,
    'height': height,
    'outputPixelFormat': outputPixelFormat,
    'presetId': presetId,
    if (segmentIds != null) 'segmentIds': segmentIds,
    'width': width,
  };

  String toCanonicalJsonString() =>
      deliveryFinisherBakeEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryFinisherBakeRequest &&
      other.width == width &&
      other.height == height &&
      other.fps == fps &&
      other.durationMs == durationMs &&
      other.presetId == presetId &&
      ((other.segmentIds == null && segmentIds == null) ||
          (other.segmentIds != null &&
              segmentIds != null &&
              deliveryFinisherBakeListEquals(
                other.segmentIds!,
                segmentIds!,
              ))) &&
      other.outputPixelFormat == outputPixelFormat;

  @override
  int get hashCode => Object.hash(
    width,
    height,
    fps,
    durationMs,
    presetId,
    segmentIds == null ? null : Object.hashAll(segmentIds!),
    outputPixelFormat,
  );
}
