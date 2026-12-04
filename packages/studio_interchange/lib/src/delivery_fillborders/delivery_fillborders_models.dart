/// Request models, border widths, and structured issues for the
/// Increment 32.02 delivery fillborders planner. Web-safe: no
/// dart:io.
///
/// Inputs are caller-declared `left` / `right` / `top` / `bottom`
/// pixel widths plus a catalogued mode (or a catalogued fixture
/// default). This module does not analyze frames or invent
/// dirty-edge / overscan detection.
library;

import 'delivery_fillborders_config.dart';
import 'delivery_fillborders_json.dart';

export 'delivery_fillborders_json.dart'
    show
        deliveryFillbordersDefaultOutputPixelFormat,
        deliveryFillbordersFilterToken,
        deliveryFillbordersFixedColor,
        deliveryFillbordersFixtureWidth,
        deliveryFillbordersIllegalSidesKind,
        deliveryFillbordersIllegalSidesReason,
        deliveryFillbordersMaxDimension,
        deliveryFillbordersMaxFps,
        deliveryFillbordersMaxSafeInt,
        deliveryFillbordersSchemaVersion;

/// Four pixel border widths in source-frame coordinates.
///
/// Each field is a non-validated width in pixels (constructors
/// only enforce the dart2js-safe integer range). Legality against
/// a frame is decided by the planner: all-zero is insufficient;
/// negatives or an empty interior are invalid.
final class DeliveryFillbordersSides {
  factory DeliveryFillbordersSides({
    required int left,
    required int right,
    required int top,
    required int bottom,
  }) {
    deliveryFillbordersRequireSafeInt(left, 'left');
    deliveryFillbordersRequireSafeInt(right, 'right');
    deliveryFillbordersRequireSafeInt(top, 'top');
    deliveryFillbordersRequireSafeInt(bottom, 'bottom');
    return DeliveryFillbordersSides._(
      left: left,
      right: right,
      top: top,
      bottom: bottom,
    );
  }

  const DeliveryFillbordersSides._({
    required this.left,
    required this.right,
    required this.top,
    required this.bottom,
  });

  factory DeliveryFillbordersSides.fromJson(Map<String, Object?> json) {
    return DeliveryFillbordersSides(
      left: deliveryFillbordersRequireJsonInt(json, 'left'),
      right: deliveryFillbordersRequireJsonInt(json, 'right'),
      top: deliveryFillbordersRequireJsonInt(json, 'top'),
      bottom: deliveryFillbordersRequireJsonInt(json, 'bottom'),
    );
  }

  /// Left fill width, in pixels.
  final int left;

  /// Right fill width, in pixels.
  final int right;

  /// Top fill width, in pixels.
  final int top;

  /// Bottom fill width, in pixels.
  final int bottom;

  /// True when every side is exactly zero.
  bool get isAllZero => left == 0 && right == 0 && top == 0 && bottom == 0;

  /// True when every side is non-negative.
  bool get isNonNegative => left >= 0 && right >= 0 && top >= 0 && bottom >= 0;

  Map<String, Object?> toJson() => <String, Object?>{
    'bottom': bottom,
    'left': left,
    'right': right,
    'top': top,
  };

  String toCanonicalJsonString() =>
      deliveryFillbordersEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryFillbordersSides &&
      other.left == left &&
      other.right == right &&
      other.top == top &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, right, top, bottom);

  @override
  String toString() =>
      'DeliveryFillbordersSides(left=$left, right=$right, '
      'top=$top, bottom=$bottom)';
}

/// Severity of a [DeliveryFillbordersIssue].
enum DeliveryFillbordersIssueSeverity {
  info,
  warning,
  error;

  static DeliveryFillbordersIssueSeverity fromId(String id) {
    for (final value in DeliveryFillbordersIssueSeverity.values) {
      if (value.name == id) return value;
    }
    throw ArgumentError.value(id, 'severity', 'unknown issue severity');
  }

  String toJson() => name;
}

/// Stable issue codes.
///
/// [insufficientFillbordersSpec] is the required error when the
/// caller (and preset) supplied no complete border, or every side
/// is zero: the planner must not emit a bare `fillborders` that
/// pretends the edges were filled. [invalidFillbordersSpec] is the
/// required error when any side is negative or the fill would
/// leave no remaining interior (`left + right >= width` or
/// `top + bottom >= height`).
enum DeliveryFillbordersIssueCode {
  /// No complete legal border was declared (missing field, a
  /// partial set of sides, or all four sides zero). The plan is
  /// not OK and [DeliveryFillbordersPlan.filterGraph] is empty.
  insufficientFillbordersSpec('insufficientFillbordersSpec'),

  /// A complete border was declared but is illegal (a negative
  /// side, or a fill that leaves no remaining interior). The plan
  /// is not OK and [DeliveryFillbordersPlan.filterGraph] is empty.
  invalidFillbordersSpec('invalidFillbordersSpec'),

  /// The border widths were taken from the catalogued fixture
  /// default because the request omitted all four fields.
  fillbordersFromPresetDefaults('fillbordersFromPresetDefaults');

  const DeliveryFillbordersIssueCode(this.id);
  final String id;

  static DeliveryFillbordersIssueCode fromId(String id) {
    for (final value in DeliveryFillbordersIssueCode.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'code',
      'unknown delivery fillborders issue code',
    );
  }

  String toJson() => id;
}

/// Structured planner issue.
final class DeliveryFillbordersIssue {
  factory DeliveryFillbordersIssue({
    required DeliveryFillbordersIssueCode code,
    required DeliveryFillbordersIssueSeverity severity,
    required String message,
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    deliveryFillbordersRequireNonEmptyString(message, 'message');
    return DeliveryFillbordersIssue._(
      code: code,
      severity: severity,
      message: message,
      details: deliveryFillbordersUnmodifiableMap(details),
    );
  }

  const DeliveryFillbordersIssue._({
    required this.code,
    required this.severity,
    required this.message,
    required this.details,
  });

  factory DeliveryFillbordersIssue.fromJson(Map<String, Object?> json) {
    return DeliveryFillbordersIssue(
      code: DeliveryFillbordersIssueCode.fromId(
        deliveryFillbordersRequireJsonString(json, 'code'),
      ),
      severity: DeliveryFillbordersIssueSeverity.fromId(
        deliveryFillbordersRequireJsonString(json, 'severity'),
      ),
      message: deliveryFillbordersRequireJsonString(json, 'message'),
      details: json.containsKey('details') && json['details'] != null
          ? deliveryFillbordersRequireJsonMap(json, 'details')
          : const <String, Object?>{},
    );
  }

  final DeliveryFillbordersIssueCode code;
  final DeliveryFillbordersIssueSeverity severity;
  final String message;
  final Map<String, Object?> details;

  Map<String, Object?> toJson() => <String, Object?>{
    'code': code.toJson(),
    if (details.isNotEmpty) 'details': details,
    'message': message,
    'severity': severity.toJson(),
  };

  String toCanonicalJsonString() =>
      deliveryFillbordersEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryFillbordersIssue &&
      other.code == code &&
      other.severity == severity &&
      other.message == message &&
      deliveryFillbordersMapEquals(other.details, details);

  @override
  int get hashCode => Object.hash(code, severity, message, details.length);
}

/// Caller request: frame geometry plus a declared fill border
/// (or a catalogued fixture preset).
///
/// There is no detector on this request. When [left], [right],
/// [top], and [bottom] are all omitted, the planner uses the
/// catalogued fixture (if the preset supplies one). A partial
/// border is never mixed with fixture defaults.
/// [DeliveryFillbordersPreset.reportOnly] does not supply a
/// fixture: a request that still has no complete legal border
/// returns
/// [DeliveryFillbordersIssueCode.insufficientFillbordersSpec].
///
/// Optional [modeId] overrides the catalogued preset mode when
/// provided; it must be one of `smear`, `mirror`, or `fixed`.
/// This request has no `enable` field; the compiler never emits
/// `enable=`.
final class DeliveryFillbordersRequest {
  factory DeliveryFillbordersRequest({
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required String presetId,
    int? left,
    int? right,
    int? top,
    int? bottom,
    String? modeId,
    String outputPixelFormat = deliveryFillbordersDefaultOutputPixelFormat,
  }) {
    deliveryFillbordersRequireDimension(width, 'width');
    deliveryFillbordersRequireDimension(height, 'height');
    final rate = deliveryFillbordersCanonicalDouble(fps, 'fps');
    if (rate <= 0.0 || rate > deliveryFillbordersMaxFps) {
      throw ArgumentError.value(
        fps,
        'fps',
        'must be in 0 (exclusive)..$deliveryFillbordersMaxFps',
      );
    }
    deliveryFillbordersRequireSafePositiveInt(durationMs, 'durationMs');
    deliveryFillbordersRequireNonEmptyString(presetId, 'presetId');
    DeliveryFillbordersPreset.fromId(presetId);
    if (left != null) {
      deliveryFillbordersRequireSafeInt(left, 'left');
    }
    if (right != null) {
      deliveryFillbordersRequireSafeInt(right, 'right');
    }
    if (top != null) {
      deliveryFillbordersRequireSafeInt(top, 'top');
    }
    if (bottom != null) {
      deliveryFillbordersRequireSafeInt(bottom, 'bottom');
    }
    if (modeId != null) {
      DeliveryFillbordersMode.fromId(modeId);
    }
    deliveryFillbordersRequireNonEmptyString(
      outputPixelFormat,
      'outputPixelFormat',
    );
    return DeliveryFillbordersRequest._(
      width: width,
      height: height,
      fps: rate,
      durationMs: durationMs,
      presetId: presetId,
      left: left,
      right: right,
      top: top,
      bottom: bottom,
      modeId: modeId,
      outputPixelFormat: outputPixelFormat,
    );
  }

  const DeliveryFillbordersRequest._({
    required this.width,
    required this.height,
    required this.fps,
    required this.durationMs,
    required this.presetId,
    required this.left,
    required this.right,
    required this.top,
    required this.bottom,
    required this.modeId,
    required this.outputPixelFormat,
  });

  factory DeliveryFillbordersRequest.fromJson(Map<String, Object?> json) {
    return DeliveryFillbordersRequest(
      width: deliveryFillbordersRequireJsonInt(json, 'width'),
      height: deliveryFillbordersRequireJsonInt(json, 'height'),
      fps: deliveryFillbordersRequireJsonFinite(json, 'fps'),
      durationMs: deliveryFillbordersRequireJsonInt(json, 'durationMs'),
      presetId: deliveryFillbordersRequireJsonString(json, 'presetId'),
      left: deliveryFillbordersOptionalJsonInt(json, 'left'),
      right: deliveryFillbordersOptionalJsonInt(json, 'right'),
      top: deliveryFillbordersOptionalJsonInt(json, 'top'),
      bottom: deliveryFillbordersOptionalJsonInt(json, 'bottom'),
      modeId: deliveryFillbordersOptionalJsonString(json, 'modeId'),
      outputPixelFormat:
          deliveryFillbordersOptionalJsonString(json, 'outputPixelFormat') ??
          deliveryFillbordersDefaultOutputPixelFormat,
    );
  }

  final int width;
  final int height;
  final double fps;
  final int durationMs;
  final String presetId;

  /// Optional explicit left fill width. When all four of
  /// [left]/[right]/[top]/[bottom] are null, the planner uses the
  /// preset fixture (if any).
  final int? left;

  /// Optional explicit right fill width.
  final int? right;

  /// Optional explicit top fill width.
  final int? top;

  /// Optional explicit bottom fill width.
  final int? bottom;

  /// Optional explicit mode id (`smear` / `mirror` / `fixed`).
  /// When omitted, the planner uses the catalogued preset mode
  /// (apply presets only).
  final String? modeId;

  final String outputPixelFormat;

  DeliveryFillbordersPreset get preset =>
      DeliveryFillbordersPreset.fromId(presetId);

  /// True when the caller supplied a complete explicit border.
  bool get hasExplicitSides =>
      left != null && right != null && top != null && bottom != null;

  /// True when the caller supplied at least one explicit side.
  bool get hasAnyExplicitSide =>
      left != null || right != null || top != null || bottom != null;

  Map<String, Object?> toJson() => <String, Object?>{
    if (bottom != null) 'bottom': bottom,
    'durationMs': durationMs,
    'fps': fps,
    'height': height,
    if (left != null) 'left': left,
    if (modeId != null) 'modeId': modeId,
    'outputPixelFormat': outputPixelFormat,
    'presetId': presetId,
    if (right != null) 'right': right,
    if (top != null) 'top': top,
    'width': width,
  };

  String toCanonicalJsonString() =>
      deliveryFillbordersEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryFillbordersRequest &&
      other.width == width &&
      other.height == height &&
      other.fps == fps &&
      other.durationMs == durationMs &&
      other.presetId == presetId &&
      other.left == left &&
      other.right == right &&
      other.top == top &&
      other.bottom == bottom &&
      other.modeId == modeId &&
      other.outputPixelFormat == outputPixelFormat;

  @override
  int get hashCode => Object.hash(
    width,
    height,
    fps,
    durationMs,
    presetId,
    left,
    right,
    top,
    bottom,
    modeId,
    outputPixelFormat,
  );
}
