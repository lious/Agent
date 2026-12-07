/// Request models and structured issues for the Increment 35.02
/// delivery black-frame pad planner. Web-safe: no dart:io.
///
/// Inputs are a caller-declared positive `stop_duration` (seconds)
/// and pad color (or a catalogued apply-preset duration and color).
/// This module does not invent a pad duration or emit
/// `stop_mode=clone`.
library;

import 'delivery_black_pad_config.dart';
import 'delivery_black_pad_json.dart';

export 'delivery_black_pad_json.dart'
    show
        deliveryBlackPadDefaultColor,
        deliveryBlackPadDefaultOutputPixelFormat,
        deliveryBlackPadFilterToken,
        deliveryBlackPadFormatSeconds,
        deliveryBlackPadIsLegalStopDuration,
        deliveryBlackPadLockedGraph,
        deliveryBlackPadMaxDimension,
        deliveryBlackPadMaxDurationSeconds,
        deliveryBlackPadMaxFps,
        deliveryBlackPadMaxSafeInt,
        deliveryBlackPadSchemaVersion,
        deliveryBlackPadStopModeAdd,
        deliveryBlackPadStopModeClone;

/// Severity of a [DeliveryBlackPadIssue].
enum DeliveryBlackPadIssueSeverity {
  info,
  warning,
  error;

  static DeliveryBlackPadIssueSeverity fromId(String id) {
    for (final value in DeliveryBlackPadIssueSeverity.values) {
      if (value.name == id) return value;
    }
    throw ArgumentError.value(id, 'severity', 'unknown issue severity');
  }

  String toJson() => name;
}

/// Stable issue codes.
///
/// [insufficientBlackPadSpec] is the required error when the caller
/// (and preset) supplied no positive pad duration — including an
/// explicit `stop_duration=0`. Bare `tpad` and `stop_duration=0`
/// keep the source frame count / SHA and must not count as a
/// successful pad. [invalidBlackPadSpec] is the required error when
/// a duration was declared but is negative or non-finite, or when
/// the caller attempts to emit `stop_mode=clone`. The planner never
/// clamps. [blackPadFromPresetDefaults] is the info note when an
/// apply preset supplied the locked duration because the request
/// omitted an explicit `stop_duration`.
enum DeliveryBlackPadIssueCode {
  /// No positive pad duration was declared (missing, or explicit
  /// zero). The plan is not OK and
  /// [DeliveryBlackPadPlan.filterGraph] is empty.
  insufficientBlackPadSpec('insufficientBlackPadSpec'),

  /// A pad duration or stop mode was declared but is illegal
  /// (negative, non-finite, or `stop_mode=clone`). The plan is not
  /// OK and [DeliveryBlackPadPlan.filterGraph] is empty.
  invalidBlackPadSpec('invalidBlackPadSpec'),

  /// The pad duration (and color) was taken from the catalogued
  /// apply-preset default because the request omitted an explicit
  /// `stop_duration`.
  blackPadFromPresetDefaults('blackPadFromPresetDefaults');

  const DeliveryBlackPadIssueCode(this.id);
  final String id;

  static DeliveryBlackPadIssueCode fromId(String id) {
    for (final value in DeliveryBlackPadIssueCode.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'code',
      'unknown delivery black pad issue code',
    );
  }

  String toJson() => id;
}

/// Structured planner issue.
final class DeliveryBlackPadIssue {
  factory DeliveryBlackPadIssue({
    required DeliveryBlackPadIssueCode code,
    required DeliveryBlackPadIssueSeverity severity,
    required String message,
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    deliveryBlackPadRequireNonEmptyString(message, 'message');
    return DeliveryBlackPadIssue._(
      code: code,
      severity: severity,
      message: message,
      details: deliveryBlackPadUnmodifiableMap(details),
    );
  }

  const DeliveryBlackPadIssue._({
    required this.code,
    required this.severity,
    required this.message,
    required this.details,
  });

  factory DeliveryBlackPadIssue.fromJson(Map<String, Object?> json) {
    return DeliveryBlackPadIssue(
      code: DeliveryBlackPadIssueCode.fromId(
        deliveryBlackPadRequireJsonString(json, 'code'),
      ),
      severity: DeliveryBlackPadIssueSeverity.fromId(
        deliveryBlackPadRequireJsonString(json, 'severity'),
      ),
      message: deliveryBlackPadRequireJsonString(json, 'message'),
      details: json.containsKey('details') && json['details'] != null
          ? deliveryBlackPadRequireJsonMap(json, 'details')
          : const <String, Object?>{},
    );
  }

  final DeliveryBlackPadIssueCode code;
  final DeliveryBlackPadIssueSeverity severity;
  final String message;
  final Map<String, Object?> details;

  Map<String, Object?> toJson() => <String, Object?>{
    'code': code.toJson(),
    if (details.isNotEmpty) 'details': details,
    'message': message,
    'severity': severity.toJson(),
  };

  String toCanonicalJsonString() =>
      deliveryBlackPadEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryBlackPadIssue &&
      other.code == code &&
      other.severity == severity &&
      other.message == message &&
      deliveryBlackPadMapEquals(other.details, details);

  @override
  int get hashCode => Object.hash(code, severity, message, details.length);
}

/// Caller request: source frame geometry plus a declared positive
/// `stop_duration` (seconds) and pad color (or a catalogued apply
/// preset).
///
/// There is no auto detector on this request. When [stopDuration]
/// is omitted, the planner uses the catalogued duration (if the
/// preset supplies one). An explicit `0` is never mixed with
/// preset defaults and never counts as a successful pad. When
/// [color] is omitted, the planner uses the catalogued color (or
/// [deliveryBlackPadDefaultColor] for an explicit duration on an
/// apply preset). [stopMode] must be omitted or
/// [deliveryBlackPadStopModeAdd]; any attempt to request
/// [deliveryBlackPadStopModeClone] returns
/// [DeliveryBlackPadIssueCode.invalidBlackPadSpec].
/// [DeliveryBlackPadPreset.reportOnly] does not supply a duration:
/// a request that still has no positive pad returns
/// [DeliveryBlackPadIssueCode.insufficientBlackPadSpec].
///
/// This request has no `enable`, `start_mode`, or `start_duration`
/// field; the compiler never emits those options.
final class DeliveryBlackPadRequest {
  factory DeliveryBlackPadRequest({
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required String presetId,
    num? stopDuration,
    String? color,
    String stopMode = deliveryBlackPadStopModeAdd,
    String outputPixelFormat = deliveryBlackPadDefaultOutputPixelFormat,
  }) {
    deliveryBlackPadRequireDimension(width, 'width');
    deliveryBlackPadRequireDimension(height, 'height');
    final rate = deliveryBlackPadCanonicalDouble(fps, 'fps');
    if (rate <= 0.0 || rate > deliveryBlackPadMaxFps) {
      throw ArgumentError.value(
        fps,
        'fps',
        'must be in 0 (exclusive)..$deliveryBlackPadMaxFps',
      );
    }
    deliveryBlackPadRequireSafePositiveInt(durationMs, 'durationMs');
    deliveryBlackPadRequireNonEmptyString(presetId, 'presetId');
    DeliveryBlackPadPreset.fromId(presetId);
    final canonicalStop = deliveryBlackPadCanonicalStopDuration(
      stopDuration,
      'stopDuration',
    );
    final canonicalColor = color;
    if (canonicalColor != null) {
      deliveryBlackPadRequireNonEmptyString(canonicalColor, 'color');
    }
    deliveryBlackPadRequireNonEmptyString(stopMode, 'stopMode');
    deliveryBlackPadRequireNonEmptyString(
      outputPixelFormat,
      'outputPixelFormat',
    );
    return DeliveryBlackPadRequest._(
      width: width,
      height: height,
      fps: rate,
      durationMs: durationMs,
      presetId: presetId,
      stopDuration: canonicalStop,
      color: canonicalColor,
      stopMode: stopMode,
      outputPixelFormat: outputPixelFormat,
    );
  }

  const DeliveryBlackPadRequest._({
    required this.width,
    required this.height,
    required this.fps,
    required this.durationMs,
    required this.presetId,
    required this.stopDuration,
    required this.color,
    required this.stopMode,
    required this.outputPixelFormat,
  });

  factory DeliveryBlackPadRequest.fromJson(Map<String, Object?> json) {
    return DeliveryBlackPadRequest(
      width: deliveryBlackPadRequireJsonInt(json, 'width'),
      height: deliveryBlackPadRequireJsonInt(json, 'height'),
      fps: deliveryBlackPadRequireJsonFinite(json, 'fps'),
      durationMs: deliveryBlackPadRequireJsonInt(json, 'durationMs'),
      presetId: deliveryBlackPadRequireJsonString(json, 'presetId'),
      stopDuration: deliveryBlackPadOptionalJsonStopDuration(
        json,
        'stopDuration',
      ),
      color: deliveryBlackPadOptionalJsonString(json, 'color'),
      stopMode: deliveryBlackPadOptionalJsonString(json, 'stopMode') ??
          deliveryBlackPadStopModeAdd,
      outputPixelFormat:
          deliveryBlackPadOptionalJsonString(json, 'outputPixelFormat') ??
              deliveryBlackPadDefaultOutputPixelFormat,
    );
  }

  /// Source frame width, in pixels.
  final int width;

  /// Source frame height, in pixels.
  final int height;

  final double fps;
  final int durationMs;
  final String presetId;

  /// Optional explicit pad duration in seconds. When null, the
  /// planner uses the preset duration (if any). An explicit `0.0`
  /// yields [DeliveryBlackPadIssueCode.insufficientBlackPadSpec].
  /// Negative or non-finite values yield
  /// [DeliveryBlackPadIssueCode.invalidBlackPadSpec].
  final double? stopDuration;

  /// Optional explicit pad color. When null, the planner uses the
  /// preset color (or [deliveryBlackPadDefaultColor]).
  final String? color;

  /// Requested `stop_mode`. Must be [deliveryBlackPadStopModeAdd].
  /// Any other value (including [deliveryBlackPadStopModeClone])
  /// is rejected as [DeliveryBlackPadIssueCode.invalidBlackPadSpec].
  final String stopMode;

  final String outputPixelFormat;

  DeliveryBlackPadPreset get preset =>
      DeliveryBlackPadPreset.fromId(presetId);

  /// True when the caller supplied an explicit stop duration
  /// (including zero / negative / non-finite).
  bool get hasExplicitStopDuration => stopDuration != null;

  /// True when the caller supplied an explicit color.
  bool get hasExplicitColor => color != null;

  /// Source duration in seconds derived from [durationMs].
  double get sourceDurationSeconds => durationMs / 1000.0;

  Map<String, Object?> toJson() => <String, Object?>{
    if (color != null) 'color': color,
    'durationMs': durationMs,
    'fps': fps,
    'height': height,
    'outputPixelFormat': outputPixelFormat,
    'presetId': presetId,
    'stopMode': stopMode,
    if (stopDuration != null && stopDuration!.isFinite)
      'stopDuration': stopDuration,
    'width': width,
  };

  String toCanonicalJsonString() =>
      deliveryBlackPadEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryBlackPadRequest &&
      other.width == width &&
      other.height == height &&
      other.fps == fps &&
      other.durationMs == durationMs &&
      other.presetId == presetId &&
      _durationEquals(other.stopDuration, stopDuration) &&
      other.color == color &&
      other.stopMode == stopMode &&
      other.outputPixelFormat == outputPixelFormat;

  @override
  int get hashCode => Object.hash(
    width,
    height,
    fps,
    durationMs,
    presetId,
    stopDuration?.isFinite == true ? stopDuration : null,
    color,
    stopMode,
    outputPixelFormat,
  );
}

bool _durationEquals(double? a, double? b) {
  if (a == null && b == null) return true;
  if (a == null || b == null) return false;
  if (!a.isFinite && !b.isFinite) return true;
  return a == b;
}
