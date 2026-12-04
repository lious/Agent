/// Request models, rectangles, and structured issues for the
/// Increment 31.02 delivery delogo planner. Web-safe: no dart:io.
///
/// Inputs are a caller-declared `x` / `y` / `w` / `h` rectangle (or
/// a catalogued fixture default). This module does not analyze
/// frames or invent logo detection.
library;

import 'delivery_delogo_config.dart';
import 'delivery_delogo_json.dart';

export 'delivery_delogo_json.dart'
    show
        deliveryDelogoExpandAndClamp,
        deliveryDelogoFilterToken,
        deliveryDelogoFixtureH,
        deliveryDelogoFixtureW,
        deliveryDelogoFixtureX,
        deliveryDelogoFixtureY,
        deliveryDelogoIllegalRectReason,
        deliveryDelogoMaxDimension,
        deliveryDelogoMaxSafeInt,
        deliveryDelogoPadPx2,
        deliveryDelogoPadPx4;

/// Inclusive upper bound used when validating frame rate.
const double deliveryDelogoMaxFps = 240.0;

/// Default delivery pixel format written at the end of the graph.
const String deliveryDelogoDefaultOutputPixelFormat = 'yuv420p';

/// Schema id written into delivery-delogo plans (Increment 31.02).
const String deliveryDelogoSchemaVersion = 'studio.deliveryDelogo.v1';

/// Axis-aligned pixel rectangle in source-frame coordinates.
///
/// [x] and [y] are the inclusive top-left origin; [w] and [h] are
/// the width and height in pixels. This type does not invent a
/// logo location — every field must come from the caller or a
/// catalogued fixture.
final class DeliveryDelogoRect {
  factory DeliveryDelogoRect({
    required int x,
    required int y,
    required int w,
    required int h,
  }) {
    deliveryDelogoRequireSafeInt(x, 'x');
    deliveryDelogoRequireSafeInt(y, 'y');
    deliveryDelogoRequireSafeInt(w, 'w');
    deliveryDelogoRequireSafeInt(h, 'h');
    return DeliveryDelogoRect._(x: x, y: y, w: w, h: h);
  }

  const DeliveryDelogoRect._({
    required this.x,
    required this.y,
    required this.w,
    required this.h,
  });

  factory DeliveryDelogoRect.fromJson(Map<String, Object?> json) {
    return DeliveryDelogoRect(
      x: deliveryDelogoRequireJsonInt(json, 'x'),
      y: deliveryDelogoRequireJsonInt(json, 'y'),
      w: deliveryDelogoRequireJsonInt(json, 'w'),
      h: deliveryDelogoRequireJsonInt(json, 'h'),
    );
  }

  /// Inclusive left origin, in pixels.
  final int x;

  /// Inclusive top origin, in pixels.
  final int y;

  /// Width in pixels.
  final int w;

  /// Height in pixels.
  final int h;

  /// Exclusive right edge (`x + w`).
  int get right => x + w;

  /// Exclusive bottom edge (`y + h`).
  int get bottom => y + h;

  bool get hasPositiveSize => w > 0 && h > 0;

  Map<String, Object?> toJson() => <String, Object?>{
    'h': h,
    'w': w,
    'x': x,
    'y': y,
  };

  String toCanonicalJsonString() => deliveryDelogoEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryDelogoRect &&
      other.x == x &&
      other.y == y &&
      other.w == w &&
      other.h == h;

  @override
  int get hashCode => Object.hash(x, y, w, h);

  @override
  String toString() => 'DeliveryDelogoRect(x=$x, y=$y, w=$w, h=$h)';
}

/// Severity of a [DeliveryDelogoIssue].
enum DeliveryDelogoIssueSeverity {
  info,
  warning,
  error;

  static DeliveryDelogoIssueSeverity fromId(String id) {
    for (final value in DeliveryDelogoIssueSeverity.values) {
      if (value.name == id) return value;
    }
    throw ArgumentError.value(id, 'severity', 'unknown issue severity');
  }

  String toJson() => name;
}

/// Stable issue codes. [insufficientDelogoSpec] is the required
/// error when no legal rectangle remains: the planner must not
/// emit a pass-through graph that pretends the logo was removed,
/// and must not hand FFmpeg a `-1` sentinel.
enum DeliveryDelogoIssueCode {
  /// No complete legal `x`/`y`/`w`/`h` rectangle was declared
  /// (missing field, negative value including the `-1` sentinel,
  /// zero width/height, a rect outside the frame, or an empty
  /// rectangle after pad-and-clamp). The plan is not OK and
  /// [DeliveryDelogoPlan.filterGraph] is empty.
  insufficientDelogoSpec('insufficientDelogoSpec'),

  /// The rectangle was taken from the catalogued fixture default
  /// because the request omitted all four fields.
  delogoFromPresetDefaults('delogoFromPresetDefaults'),

  /// A padded preset expanded the legal source rectangle before
  /// emit.
  delogoRectanglePadded('delogoRectanglePadded'),

  /// Padding overflowed the frame and the expanded rectangle was
  /// clamped to the frame bounds.
  delogoRectangleClamped('delogoRectangleClamped');

  const DeliveryDelogoIssueCode(this.id);
  final String id;

  static DeliveryDelogoIssueCode fromId(String id) {
    for (final value in DeliveryDelogoIssueCode.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'code', 'unknown delivery delogo issue code');
  }

  String toJson() => id;
}

/// Structured planner issue.
final class DeliveryDelogoIssue {
  factory DeliveryDelogoIssue({
    required DeliveryDelogoIssueCode code,
    required DeliveryDelogoIssueSeverity severity,
    required String message,
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    deliveryDelogoRequireNonEmptyString(message, 'message');
    return DeliveryDelogoIssue._(
      code: code,
      severity: severity,
      message: message,
      details: deliveryDelogoUnmodifiableMap(details),
    );
  }

  const DeliveryDelogoIssue._({
    required this.code,
    required this.severity,
    required this.message,
    required this.details,
  });

  factory DeliveryDelogoIssue.fromJson(Map<String, Object?> json) {
    return DeliveryDelogoIssue(
      code: DeliveryDelogoIssueCode.fromId(
        deliveryDelogoRequireJsonString(json, 'code'),
      ),
      severity: DeliveryDelogoIssueSeverity.fromId(
        deliveryDelogoRequireJsonString(json, 'severity'),
      ),
      message: deliveryDelogoRequireJsonString(json, 'message'),
      details: json.containsKey('details') && json['details'] != null
          ? deliveryDelogoRequireJsonMap(json, 'details')
          : const <String, Object?>{},
    );
  }

  final DeliveryDelogoIssueCode code;
  final DeliveryDelogoIssueSeverity severity;
  final String message;
  final Map<String, Object?> details;

  Map<String, Object?> toJson() => <String, Object?>{
    'code': code.toJson(),
    if (details.isNotEmpty) 'details': details,
    'message': message,
    'severity': severity.toJson(),
  };

  String toCanonicalJsonString() => deliveryDelogoEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryDelogoIssue &&
      other.code == code &&
      other.severity == severity &&
      other.message == message &&
      deliveryDelogoMapEquals(other.details, details);

  @override
  int get hashCode => Object.hash(code, severity, message, details.length);
}

/// Caller request: frame geometry plus a declared delogo rectangle
/// (or a catalogued fixture preset).
///
/// There is no detector and no cover-bitmap field on this request.
/// When [x], [y], [w], and [h] are all omitted, the planner uses
/// the catalogued fixture (if the preset supplies one). A partial
/// rectangle is never mixed with fixture defaults.
/// [DeliveryDelogoPreset.reportOnly] does not supply a fixture: a
/// request that still has no complete legal rectangle returns
/// [DeliveryDelogoIssueCode.insufficientDelogoSpec].
///
/// This request has no `show` or `enable` field; the compiler never
/// emits `show=1` or `enable=`.
final class DeliveryDelogoRequest {
  factory DeliveryDelogoRequest({
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required String presetId,
    int? x,
    int? y,
    int? w,
    int? h,
    String outputPixelFormat = deliveryDelogoDefaultOutputPixelFormat,
  }) {
    deliveryDelogoRequireDimension(width, 'width');
    deliveryDelogoRequireDimension(height, 'height');
    final rate = deliveryDelogoCanonicalDouble(fps, 'fps');
    if (rate <= 0.0 || rate > deliveryDelogoMaxFps) {
      throw ArgumentError.value(
        fps,
        'fps',
        'must be in 0 (exclusive)..$deliveryDelogoMaxFps',
      );
    }
    deliveryDelogoRequireSafePositiveInt(durationMs, 'durationMs');
    deliveryDelogoRequireNonEmptyString(presetId, 'presetId');
    DeliveryDelogoPreset.fromId(presetId);
    if (x != null) {
      deliveryDelogoRequireSafeInt(x, 'x');
    }
    if (y != null) {
      deliveryDelogoRequireSafeInt(y, 'y');
    }
    if (w != null) {
      deliveryDelogoRequireSafeInt(w, 'w');
    }
    if (h != null) {
      deliveryDelogoRequireSafeInt(h, 'h');
    }
    deliveryDelogoRequireNonEmptyString(outputPixelFormat, 'outputPixelFormat');
    return DeliveryDelogoRequest._(
      width: width,
      height: height,
      fps: rate,
      durationMs: durationMs,
      presetId: presetId,
      x: x,
      y: y,
      w: w,
      h: h,
      outputPixelFormat: outputPixelFormat,
    );
  }

  const DeliveryDelogoRequest._({
    required this.width,
    required this.height,
    required this.fps,
    required this.durationMs,
    required this.presetId,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.outputPixelFormat,
  });

  factory DeliveryDelogoRequest.fromJson(Map<String, Object?> json) {
    return DeliveryDelogoRequest(
      width: deliveryDelogoRequireJsonInt(json, 'width'),
      height: deliveryDelogoRequireJsonInt(json, 'height'),
      fps: deliveryDelogoRequireJsonFinite(json, 'fps'),
      durationMs: deliveryDelogoRequireJsonInt(json, 'durationMs'),
      presetId: deliveryDelogoRequireJsonString(json, 'presetId'),
      x: deliveryDelogoOptionalJsonInt(json, 'x'),
      y: deliveryDelogoOptionalJsonInt(json, 'y'),
      w: deliveryDelogoOptionalJsonInt(json, 'w'),
      h: deliveryDelogoOptionalJsonInt(json, 'h'),
      outputPixelFormat:
          deliveryDelogoOptionalJsonString(json, 'outputPixelFormat') ??
          deliveryDelogoDefaultOutputPixelFormat,
    );
  }

  final int width;
  final int height;
  final double fps;
  final int durationMs;
  final String presetId;

  /// Optional explicit left origin. When all four of [x]/[y]/[w]/[h]
  /// are null, the planner uses the preset fixture (if any).
  final int? x;

  /// Optional explicit top origin.
  final int? y;

  /// Optional explicit width.
  final int? w;

  /// Optional explicit height.
  final int? h;

  final String outputPixelFormat;

  DeliveryDelogoPreset get preset => DeliveryDelogoPreset.fromId(presetId);

  /// True when the caller supplied a complete explicit rectangle.
  bool get hasExplicitRect => x != null && y != null && w != null && h != null;

  /// True when the caller supplied at least one explicit field.
  bool get hasAnyExplicitRectField =>
      x != null || y != null || w != null || h != null;

  Map<String, Object?> toJson() => <String, Object?>{
    'durationMs': durationMs,
    'fps': fps,
    if (h != null) 'h': h,
    'height': height,
    'outputPixelFormat': outputPixelFormat,
    'presetId': presetId,
    if (w != null) 'w': w,
    'width': width,
    if (x != null) 'x': x,
    if (y != null) 'y': y,
  };

  String toCanonicalJsonString() => deliveryDelogoEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryDelogoRequest &&
      other.width == width &&
      other.height == height &&
      other.fps == fps &&
      other.durationMs == durationMs &&
      other.presetId == presetId &&
      other.x == x &&
      other.y == y &&
      other.w == w &&
      other.h == h &&
      other.outputPixelFormat == outputPixelFormat;

  @override
  int get hashCode => Object.hash(
    width,
    height,
    fps,
    durationMs,
    presetId,
    x,
    y,
    w,
    h,
    outputPixelFormat,
  );
}
