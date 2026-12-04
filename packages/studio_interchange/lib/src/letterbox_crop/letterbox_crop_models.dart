/// Request models, insets, rectangles, and structured issues for the
/// Increment 26.02 known-matte delivery-crop planner.
/// Web-safe: no dart:io.
///
/// Inputs are caller-provided crop rectangles or insets (or catalogued
/// preset ratios × frame size). This module does not invent
/// `cropdetect` results or black-bar detection boxes.
library;

import 'letterbox_crop_config.dart';
import 'letterbox_crop_json.dart';

/// Inclusive upper bound used when validating frame rate.
const double letterboxCropMaxFps = 240.0;

/// Default delivery pixel format written at the end of the graph.
const String letterboxCropDefaultOutputPixelFormat = 'yuv420p';

/// Schema id written into letterbox-crop plans (Increment 26.02).
const String letterboxCropSchemaVersion = 'studio.letterboxCrop.v1';

/// Severity of a [LetterboxCropIssue].
enum LetterboxCropIssueSeverity {
  info,
  warning,
  error;

  static LetterboxCropIssueSeverity fromId(String id) {
    for (final value in LetterboxCropIssueSeverity.values) {
      if (value.name == id) return value;
    }
    throw ArgumentError.value(id, 'severity', 'unknown issue severity');
  }

  String toJson() => name;
}

/// Stable issue codes. [insufficientCropGeometry] is the required
/// error when no usable crop remains: the planner must not emit a
/// pass-through graph that pretends the picture was cropped.
enum LetterboxCropIssueCode {
  /// No usable crop geometry survived clamping / even-edge snap. The
  /// plan is not OK and [LetterboxCropPlan.filterGraph] is empty.
  insufficientCropGeometry('insufficientCropGeometry'),

  /// Insets or the crop rectangle were clamped to the frame. Applied
  /// sizes are never negative.
  geometryClamped('geometryClamped'),

  /// Crop width/height were reduced to the nearest positive even
  /// integers for delivery (yuv420 / libx264 friendly).
  geometrySnappedEven('geometrySnappedEven'),

  /// A crop rectangle had a negative width or height and was
  /// normalized before clamping.
  geometryInverted('geometryInverted'),

  /// Geometry came from catalogued preset ratios because the request
  /// did not supply explicit insets or a crop rectangle.
  geometryFromPresetDefaults('geometryFromPresetDefaults'),

  /// Explicit geometry produced a full-frame crop (no bars removed).
  /// Treated as unusable so the planner never pretends a master was
  /// cropped.
  geometryNoOpFullFrame('geometryNoOpFullFrame');

  const LetterboxCropIssueCode(this.id);
  final String id;

  static LetterboxCropIssueCode fromId(String id) {
    for (final value in LetterboxCropIssueCode.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'code',
      'unknown letterbox crop issue code',
    );
  }

  String toJson() => id;
}

/// Pixel insets from each frame edge. Negative values are allowed on
/// input; the planner clamps them (and warns) rather than emitting a
/// negative crop size.
final class LetterboxCropInsets {
  factory LetterboxCropInsets({
    double top = 0,
    double bottom = 0,
    double left = 0,
    double right = 0,
  }) {
    return LetterboxCropInsets._(
      top: letterboxCropCanonicalDouble(top, 'top'),
      bottom: letterboxCropCanonicalDouble(bottom, 'bottom'),
      left: letterboxCropCanonicalDouble(left, 'left'),
      right: letterboxCropCanonicalDouble(right, 'right'),
    );
  }

  const LetterboxCropInsets._({
    required this.top,
    required this.bottom,
    required this.left,
    required this.right,
  });

  factory LetterboxCropInsets.fromJson(Map<String, Object?> json) {
    return LetterboxCropInsets(
      top: letterboxCropRequireJsonFinite(json, 'top'),
      bottom: letterboxCropRequireJsonFinite(json, 'bottom'),
      left: letterboxCropRequireJsonFinite(json, 'left'),
      right: letterboxCropRequireJsonFinite(json, 'right'),
    );
  }

  final double top;
  final double bottom;
  final double left;
  final double right;

  Map<String, Object?> toJson() => <String, Object?>{
        'bottom': bottom,
        'left': left,
        'right': right,
        'top': top,
      };

  String toCanonicalJsonString() => letterboxCropEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is LetterboxCropInsets &&
      other.top == top &&
      other.bottom == bottom &&
      other.left == left &&
      other.right == right;

  @override
  int get hashCode => Object.hash(top, bottom, left, right);
}

/// Axis-aligned crop rectangle in pixel space.
///
/// Negative width/height are allowed on input; the planner normalizes
/// them (and warns) rather than emitting a negative crop size.
final class LetterboxCropRect {
  factory LetterboxCropRect({
    required double x,
    required double y,
    required double width,
    required double height,
  }) {
    return LetterboxCropRect._(
      x: letterboxCropCanonicalDouble(x, 'x'),
      y: letterboxCropCanonicalDouble(y, 'y'),
      width: letterboxCropCanonicalDouble(width, 'width'),
      height: letterboxCropCanonicalDouble(height, 'height'),
    );
  }

  const LetterboxCropRect._({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  factory LetterboxCropRect.fromJson(Map<String, Object?> json) {
    return LetterboxCropRect(
      x: letterboxCropRequireJsonFinite(json, 'x'),
      y: letterboxCropRequireJsonFinite(json, 'y'),
      width: letterboxCropRequireJsonFinite(json, 'width'),
      height: letterboxCropRequireJsonFinite(json, 'height'),
    );
  }

  final double x;
  final double y;
  final double width;
  final double height;

  double get right => letterboxCropCanonicalDouble(x + width, 'right');

  double get bottom => letterboxCropCanonicalDouble(y + height, 'bottom');

  Map<String, Object?> toJson() => <String, Object?>{
        'height': height,
        'width': width,
        'x': x,
        'y': y,
      };

  String toCanonicalJsonString() => letterboxCropEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is LetterboxCropRect &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(x, y, width, height);
}

/// Structured planner issue.
final class LetterboxCropIssue {
  factory LetterboxCropIssue({
    required LetterboxCropIssueCode code,
    required LetterboxCropIssueSeverity severity,
    required String message,
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    letterboxCropRequireNonEmptyString(message, 'message');
    return LetterboxCropIssue._(
      code: code,
      severity: severity,
      message: message,
      details: letterboxCropUnmodifiableMap(details),
    );
  }

  const LetterboxCropIssue._({
    required this.code,
    required this.severity,
    required this.message,
    required this.details,
  });

  factory LetterboxCropIssue.fromJson(Map<String, Object?> json) {
    return LetterboxCropIssue(
      code: LetterboxCropIssueCode.fromId(
        letterboxCropRequireJsonString(json, 'code'),
      ),
      severity: LetterboxCropIssueSeverity.fromId(
        letterboxCropRequireJsonString(json, 'severity'),
      ),
      message: letterboxCropRequireJsonString(json, 'message'),
      details: json.containsKey('details') && json['details'] != null
          ? letterboxCropRequireJsonMap(json, 'details')
          : const <String, Object?>{},
    );
  }

  final LetterboxCropIssueCode code;
  final LetterboxCropIssueSeverity severity;
  final String message;
  final Map<String, Object?> details;

  Map<String, Object?> toJson() => <String, Object?>{
        'code': code.toJson(),
        if (details.isNotEmpty) 'details': details,
        'message': message,
        'severity': severity.toJson(),
      };

  String toCanonicalJsonString() => letterboxCropEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is LetterboxCropIssue &&
      other.code == code &&
      other.severity == severity &&
      other.message == message &&
      letterboxCropMapEquals(other.details, details);

  @override
  int get hashCode =>
      Object.hash(code, severity, message, details.length);
}

/// Caller request: frame geometry plus optional explicit crop / insets.
///
/// There is no detector on this request. When neither [cropRect] nor
/// [insets] / inset ratios are provided, the planner multiplies the
/// catalogued preset ratios by the frame size and writes the resolved
/// geometry into the plan. A request that still yields no usable crop
/// after clamping returns
/// [LetterboxCropIssueCode.insufficientCropGeometry].
final class LetterboxCropRequest {
  factory LetterboxCropRequest({
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required String presetId,
    LetterboxCropRect? cropRect,
    LetterboxCropInsets? insets,
    double? topRatio,
    double? bottomRatio,
    double? leftRatio,
    double? rightRatio,
    String outputPixelFormat = letterboxCropDefaultOutputPixelFormat,
  }) {
    letterboxCropRequireDimension(width, 'width');
    letterboxCropRequireDimension(height, 'height');
    final rate = letterboxCropCanonicalDouble(fps, 'fps');
    if (rate <= 0.0 || rate > letterboxCropMaxFps) {
      throw ArgumentError.value(
        fps,
        'fps',
        'must be in 0 (exclusive)..$letterboxCropMaxFps',
      );
    }
    letterboxCropRequireSafePositiveInt(durationMs, 'durationMs');
    letterboxCropRequireNonEmptyString(presetId, 'presetId');
    LetterboxCropPreset.fromId(presetId);
    letterboxCropRequireNonEmptyString(outputPixelFormat, 'outputPixelFormat');
    if (topRatio != null) {
      letterboxCropRequireNonNegative(topRatio, 'topRatio');
    }
    if (bottomRatio != null) {
      letterboxCropRequireNonNegative(bottomRatio, 'bottomRatio');
    }
    if (leftRatio != null) {
      letterboxCropRequireNonNegative(leftRatio, 'leftRatio');
    }
    if (rightRatio != null) {
      letterboxCropRequireNonNegative(rightRatio, 'rightRatio');
    }
    return LetterboxCropRequest._(
      width: width,
      height: height,
      fps: rate,
      durationMs: durationMs,
      presetId: presetId,
      cropRect: cropRect,
      insets: insets,
      topRatio: topRatio == null
          ? null
          : letterboxCropCanonicalDouble(topRatio, 'topRatio'),
      bottomRatio: bottomRatio == null
          ? null
          : letterboxCropCanonicalDouble(bottomRatio, 'bottomRatio'),
      leftRatio: leftRatio == null
          ? null
          : letterboxCropCanonicalDouble(leftRatio, 'leftRatio'),
      rightRatio: rightRatio == null
          ? null
          : letterboxCropCanonicalDouble(rightRatio, 'rightRatio'),
      outputPixelFormat: outputPixelFormat,
    );
  }

  const LetterboxCropRequest._({
    required this.width,
    required this.height,
    required this.fps,
    required this.durationMs,
    required this.presetId,
    required this.cropRect,
    required this.insets,
    required this.topRatio,
    required this.bottomRatio,
    required this.leftRatio,
    required this.rightRatio,
    required this.outputPixelFormat,
  });

  factory LetterboxCropRequest.fromJson(Map<String, Object?> json) {
    return LetterboxCropRequest(
      width: letterboxCropRequireJsonInt(json, 'width'),
      height: letterboxCropRequireJsonInt(json, 'height'),
      fps: letterboxCropRequireJsonFinite(json, 'fps'),
      durationMs: letterboxCropRequireJsonInt(json, 'durationMs'),
      presetId: letterboxCropRequireJsonString(json, 'presetId'),
      cropRect: json.containsKey('cropRect') && json['cropRect'] != null
          ? LetterboxCropRect.fromJson(
              letterboxCropRequireJsonMap(json, 'cropRect'),
            )
          : null,
      insets: json.containsKey('insets') && json['insets'] != null
          ? LetterboxCropInsets.fromJson(
              letterboxCropRequireJsonMap(json, 'insets'),
            )
          : null,
      topRatio: letterboxCropOptionalJsonFinite(json, 'topRatio'),
      bottomRatio: letterboxCropOptionalJsonFinite(json, 'bottomRatio'),
      leftRatio: letterboxCropOptionalJsonFinite(json, 'leftRatio'),
      rightRatio: letterboxCropOptionalJsonFinite(json, 'rightRatio'),
      outputPixelFormat: letterboxCropOptionalJsonString(
            json,
            'outputPixelFormat',
          ) ??
          letterboxCropDefaultOutputPixelFormat,
    );
  }

  final int width;
  final int height;
  final double fps;
  final int durationMs;
  final String presetId;
  final LetterboxCropRect? cropRect;
  final LetterboxCropInsets? insets;
  final double? topRatio;
  final double? bottomRatio;
  final double? leftRatio;
  final double? rightRatio;
  final String outputPixelFormat;

  LetterboxCropPreset get preset => LetterboxCropPreset.fromId(presetId);

  /// True when the caller supplied an explicit crop rectangle, pixel
  /// insets, or at least one inset ratio.
  bool get hasExplicitGeometry =>
      cropRect != null ||
      insets != null ||
      topRatio != null ||
      bottomRatio != null ||
      leftRatio != null ||
      rightRatio != null;

  Map<String, Object?> toJson() => <String, Object?>{
        if (bottomRatio != null) 'bottomRatio': bottomRatio,
        if (cropRect != null) 'cropRect': cropRect!.toJson(),
        'durationMs': durationMs,
        'fps': fps,
        'height': height,
        if (insets != null) 'insets': insets!.toJson(),
        if (leftRatio != null) 'leftRatio': leftRatio,
        'outputPixelFormat': outputPixelFormat,
        'presetId': presetId,
        if (rightRatio != null) 'rightRatio': rightRatio,
        if (topRatio != null) 'topRatio': topRatio,
        'width': width,
      };

  String toCanonicalJsonString() => letterboxCropEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is LetterboxCropRequest &&
      other.width == width &&
      other.height == height &&
      other.fps == fps &&
      other.durationMs == durationMs &&
      other.presetId == presetId &&
      other.cropRect == cropRect &&
      other.insets == insets &&
      other.topRatio == topRatio &&
      other.bottomRatio == bottomRatio &&
      other.leftRatio == leftRatio &&
      other.rightRatio == rightRatio &&
      other.outputPixelFormat == outputPixelFormat;

  @override
  int get hashCode => Object.hash(
        width,
        height,
        fps,
        durationMs,
        presetId,
        cropRect,
        insets,
        topRatio,
        bottomRatio,
        leftRatio,
        rightRatio,
        outputPixelFormat,
      );
}
