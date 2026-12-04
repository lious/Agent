/// Request models, text/logo payloads, and structured issues for the
/// Increment 27.02 persistent delivery-watermark planner.
/// Web-safe: no dart:io.
///
/// Inputs are caller-provided text and/or logo geometry (or catalogued
/// preset defaults). This module does not invent logo detection boxes
/// or auto-find corner bugs.
library;

import 'delivery_watermark_config.dart';
import 'delivery_watermark_json.dart';

/// Inclusive upper bound used when validating frame rate.
const double deliveryWatermarkMaxFps = 240.0;

/// Default delivery pixel format written at the end of the graph.
const String deliveryWatermarkDefaultOutputPixelFormat = 'yuv420p';

/// Schema id written into delivery-watermark plans (Increment 27.02).
const String deliveryWatermarkSchemaVersion = 'studio.deliveryWatermark.v1';

/// Severity of a [DeliveryWatermarkIssue].
enum DeliveryWatermarkIssueSeverity {
  info,
  warning,
  error;

  static DeliveryWatermarkIssueSeverity fromId(String id) {
    for (final value in DeliveryWatermarkIssueSeverity.values) {
      if (value.name == id) return value;
    }
    throw ArgumentError.value(id, 'severity', 'unknown issue severity');
  }

  String toJson() => name;
}

/// Stable issue codes. [insufficientWatermarkPayload] is the required
/// error when no usable text and no usable logo geometry remain: the
/// planner must not emit a pass-through graph that pretends a
/// watermark was burned in.
enum DeliveryWatermarkIssueCode {
  /// No usable text and no usable logo geometry. The plan is not OK
  /// and [DeliveryWatermarkPlan.filterGraph] is empty.
  insufficientWatermarkPayload('insufficientWatermarkPayload'),

  /// Logo placement was clamped to the frame. Applied sizes are never
  /// negative.
  geometryClamped('geometryClamped'),

  /// Logo reported width/height were reduced to positive even integers.
  geometrySnappedEven('geometrySnappedEven'),

  /// Logo geometry came from catalogued preset insets because the
  /// request did not supply explicit logo geometry.
  geometryFromPresetDefaults('geometryFromPresetDefaults'),

  /// Text styling / copy came from catalogued preset defaults because
  /// the request did not supply an explicit text payload.
  payloadFromPresetDefaults('payloadFromPresetDefaults'),

  /// A normalized or pixel logo rectangle had a negative width/height
  /// and was normalized before clamping.
  geometryInverted('geometryInverted');

  const DeliveryWatermarkIssueCode(this.id);
  final String id;

  static DeliveryWatermarkIssueCode fromId(String id) {
    for (final value in DeliveryWatermarkIssueCode.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'code',
      'unknown delivery watermark issue code',
    );
  }

  String toJson() => id;
}

/// Caller-provided text watermark payload. Empty [text] is allowed on
/// construction so the planner can reject it with
/// [DeliveryWatermarkIssueCode.insufficientWatermarkPayload] rather
/// than inventing copy.
final class DeliveryWatermarkTextPayload {
  factory DeliveryWatermarkTextPayload({
    required String text,
    DeliveryWatermarkAnchor? anchor,
    int? fontSize,
    String? fontColor,
    double? alpha,
    String? font,
    String? fontfile,
    bool? drawBox,
    String? boxColor,
    int? boxBorderW,
  }) {
    if (fontSize != null) {
      deliveryWatermarkRequireSafePositiveInt(fontSize, 'fontSize');
    }
    if (fontColor != null) {
      deliveryWatermarkRequireNonEmptyString(fontColor, 'fontColor');
    }
    if (alpha != null) {
      deliveryWatermarkRequireUnitInterval(alpha, 'alpha');
    }
    if (font != null) {
      deliveryWatermarkRequireNonEmptyString(font, 'font');
    }
    if (fontfile != null) {
      deliveryWatermarkRequireNonEmptyString(fontfile, 'fontfile');
    }
    if (boxColor != null) {
      deliveryWatermarkRequireNonEmptyString(boxColor, 'boxColor');
    }
    if (boxBorderW != null) {
      deliveryWatermarkRequireSafeNonNegativeInt(boxBorderW, 'boxBorderW');
    }
    return DeliveryWatermarkTextPayload._(
      text: text,
      anchor: anchor,
      fontSize: fontSize,
      fontColor: fontColor,
      alpha: alpha == null
          ? null
          : deliveryWatermarkCanonicalDouble(alpha, 'alpha'),
      font: font,
      fontfile: fontfile,
      drawBox: drawBox,
      boxColor: boxColor,
      boxBorderW: boxBorderW,
    );
  }

  const DeliveryWatermarkTextPayload._({
    required this.text,
    required this.anchor,
    required this.fontSize,
    required this.fontColor,
    required this.alpha,
    required this.font,
    required this.fontfile,
    required this.drawBox,
    required this.boxColor,
    required this.boxBorderW,
  });

  factory DeliveryWatermarkTextPayload.fromJson(Map<String, Object?> json) {
    return DeliveryWatermarkTextPayload(
      text: deliveryWatermarkRequireJsonString(json, 'text'),
      anchor: json.containsKey('anchor') && json['anchor'] != null
          ? DeliveryWatermarkAnchor.fromJson(json['anchor'])
          : null,
      fontSize: deliveryWatermarkOptionalJsonInt(json, 'fontSize'),
      fontColor: deliveryWatermarkOptionalJsonString(json, 'fontColor'),
      alpha: deliveryWatermarkOptionalJsonFinite(json, 'alpha'),
      font: deliveryWatermarkOptionalJsonString(json, 'font'),
      fontfile: deliveryWatermarkOptionalJsonString(json, 'fontfile'),
      drawBox: deliveryWatermarkOptionalJsonBool(json, 'drawBox'),
      boxColor: deliveryWatermarkOptionalJsonString(json, 'boxColor'),
      boxBorderW: deliveryWatermarkOptionalJsonInt(json, 'boxBorderW'),
    );
  }

  /// Watermark copy. May be empty; empty text is not usable.
  final String text;
  final DeliveryWatermarkAnchor? anchor;
  final int? fontSize;
  final String? fontColor;
  final double? alpha;

  /// Portable fontconfig family name. Prefer this over [fontfile] for
  /// library defaults.
  final String? font;

  /// Optional absolute font file path supplied by the caller / E2E.
  /// The planner never invents a host path.
  final String? fontfile;
  final bool? drawBox;
  final String? boxColor;
  final int? boxBorderW;

  bool get hasUsableText => text.isNotEmpty;

  Map<String, Object?> toJson() => <String, Object?>{
        if (alpha != null) 'alpha': alpha,
        if (anchor != null) 'anchor': anchor!.toJson(),
        if (boxBorderW != null) 'boxBorderW': boxBorderW,
        if (boxColor != null) 'boxColor': boxColor,
        if (drawBox != null) 'drawBox': drawBox,
        if (font != null) 'font': font,
        if (fontColor != null) 'fontColor': fontColor,
        if (fontSize != null) 'fontSize': fontSize,
        if (fontfile != null) 'fontfile': fontfile,
        'text': text,
      };

  String toCanonicalJsonString() =>
      deliveryWatermarkEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryWatermarkTextPayload &&
      other.text == text &&
      other.anchor == anchor &&
      other.fontSize == fontSize &&
      other.fontColor == fontColor &&
      other.alpha == alpha &&
      other.font == font &&
      other.fontfile == fontfile &&
      other.drawBox == drawBox &&
      other.boxColor == boxColor &&
      other.boxBorderW == boxBorderW;

  @override
  int get hashCode => Object.hash(
        text,
        anchor,
        fontSize,
        fontColor,
        alpha,
        font,
        fontfile,
        drawBox,
        boxColor,
        boxBorderW,
      );
}

/// Caller-provided logo placement. Never invents a detection box.
final class DeliveryWatermarkLogoGeometry {
  factory DeliveryWatermarkLogoGeometry({
    required DeliveryWatermarkLogoPlacementKind placementKind,
    double x = 0,
    double y = 0,
    double width = 0,
    double height = 0,
    double leftInset = 0,
    double rightInset = 0,
    double topInset = 0,
    double bottomInset = 0,
    String padName = deliveryWatermarkDefaultLogoPadName,
  }) {
    deliveryWatermarkRequireNonEmptyString(padName, 'padName');
    return DeliveryWatermarkLogoGeometry._(
      placementKind: placementKind,
      x: deliveryWatermarkCanonicalDouble(x, 'x'),
      y: deliveryWatermarkCanonicalDouble(y, 'y'),
      width: deliveryWatermarkCanonicalDouble(width, 'width'),
      height: deliveryWatermarkCanonicalDouble(height, 'height'),
      leftInset: deliveryWatermarkCanonicalDouble(leftInset, 'leftInset'),
      rightInset: deliveryWatermarkCanonicalDouble(rightInset, 'rightInset'),
      topInset: deliveryWatermarkCanonicalDouble(topInset, 'topInset'),
      bottomInset: deliveryWatermarkCanonicalDouble(bottomInset, 'bottomInset'),
      padName: padName,
    );
  }

  /// Pixel insets from frame edges. Overlay uses
  /// `main_w-overlay_w-right` / `main_h-overlay_h-bottom` when right /
  /// bottom dominate; left/top become absolute pixel origins when set
  /// without right/bottom preference for upper/left corners.
  factory DeliveryWatermarkLogoGeometry.inset({
    double leftInset = 0,
    double rightInset = 0,
    double topInset = 0,
    double bottomInset = 0,
    String padName = deliveryWatermarkDefaultLogoPadName,
  }) {
    return DeliveryWatermarkLogoGeometry(
      placementKind: DeliveryWatermarkLogoPlacementKind.inset,
      leftInset: leftInset,
      rightInset: rightInset,
      topInset: topInset,
      bottomInset: bottomInset,
      padName: padName,
    );
  }

  /// Normalized `0..1` placement rectangle.
  factory DeliveryWatermarkLogoGeometry.normalized({
    required double x,
    required double y,
    required double width,
    required double height,
    String padName = deliveryWatermarkDefaultLogoPadName,
  }) {
    return DeliveryWatermarkLogoGeometry(
      placementKind: DeliveryWatermarkLogoPlacementKind.normalized,
      x: x,
      y: y,
      width: width,
      height: height,
      padName: padName,
    );
  }

  /// Absolute pixel origin (optional reported size).
  factory DeliveryWatermarkLogoGeometry.pixel({
    required double x,
    required double y,
    double width = 0,
    double height = 0,
    String padName = deliveryWatermarkDefaultLogoPadName,
  }) {
    return DeliveryWatermarkLogoGeometry(
      placementKind: DeliveryWatermarkLogoPlacementKind.pixel,
      x: x,
      y: y,
      width: width,
      height: height,
      padName: padName,
    );
  }

  const DeliveryWatermarkLogoGeometry._({
    required this.placementKind,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.leftInset,
    required this.rightInset,
    required this.topInset,
    required this.bottomInset,
    required this.padName,
  });

  factory DeliveryWatermarkLogoGeometry.fromJson(Map<String, Object?> json) {
    return DeliveryWatermarkLogoGeometry(
      placementKind: DeliveryWatermarkLogoPlacementKind.fromId(
        deliveryWatermarkRequireJsonString(json, 'placementKind'),
      ),
      x: deliveryWatermarkOptionalJsonFinite(json, 'x') ?? 0,
      y: deliveryWatermarkOptionalJsonFinite(json, 'y') ?? 0,
      width: deliveryWatermarkOptionalJsonFinite(json, 'width') ?? 0,
      height: deliveryWatermarkOptionalJsonFinite(json, 'height') ?? 0,
      leftInset: deliveryWatermarkOptionalJsonFinite(json, 'leftInset') ?? 0,
      rightInset: deliveryWatermarkOptionalJsonFinite(json, 'rightInset') ?? 0,
      topInset: deliveryWatermarkOptionalJsonFinite(json, 'topInset') ?? 0,
      bottomInset:
          deliveryWatermarkOptionalJsonFinite(json, 'bottomInset') ?? 0,
      padName: deliveryWatermarkOptionalJsonString(json, 'padName') ??
          deliveryWatermarkDefaultLogoPadName,
    );
  }

  final DeliveryWatermarkLogoPlacementKind placementKind;
  final double x;
  final double y;
  final double width;
  final double height;
  final double leftInset;
  final double rightInset;
  final double topInset;
  final double bottomInset;
  final String padName;

  Map<String, Object?> toJson() => <String, Object?>{
        'bottomInset': bottomInset,
        'height': height,
        'leftInset': leftInset,
        'padName': padName,
        'placementKind': placementKind.toJson(),
        'rightInset': rightInset,
        'topInset': topInset,
        'width': width,
        'x': x,
        'y': y,
      };

  String toCanonicalJsonString() =>
      deliveryWatermarkEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryWatermarkLogoGeometry &&
      other.placementKind == placementKind &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.height == height &&
      other.leftInset == leftInset &&
      other.rightInset == rightInset &&
      other.topInset == topInset &&
      other.bottomInset == bottomInset &&
      other.padName == padName;

  @override
  int get hashCode => Object.hash(
        placementKind,
        x,
        y,
        width,
        height,
        leftInset,
        rightInset,
        topInset,
        bottomInset,
        padName,
      );
}

/// Structured planner issue.
final class DeliveryWatermarkIssue {
  factory DeliveryWatermarkIssue({
    required DeliveryWatermarkIssueCode code,
    required DeliveryWatermarkIssueSeverity severity,
    required String message,
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    deliveryWatermarkRequireNonEmptyString(message, 'message');
    return DeliveryWatermarkIssue._(
      code: code,
      severity: severity,
      message: message,
      details: deliveryWatermarkUnmodifiableMap(details),
    );
  }

  const DeliveryWatermarkIssue._({
    required this.code,
    required this.severity,
    required this.message,
    required this.details,
  });

  factory DeliveryWatermarkIssue.fromJson(Map<String, Object?> json) {
    return DeliveryWatermarkIssue(
      code: DeliveryWatermarkIssueCode.fromId(
        deliveryWatermarkRequireJsonString(json, 'code'),
      ),
      severity: DeliveryWatermarkIssueSeverity.fromId(
        deliveryWatermarkRequireJsonString(json, 'severity'),
      ),
      message: deliveryWatermarkRequireJsonString(json, 'message'),
      details: json.containsKey('details') && json['details'] != null
          ? deliveryWatermarkRequireJsonMap(json, 'details')
          : const <String, Object?>{},
    );
  }

  final DeliveryWatermarkIssueCode code;
  final DeliveryWatermarkIssueSeverity severity;
  final String message;
  final Map<String, Object?> details;

  Map<String, Object?> toJson() => <String, Object?>{
        'code': code.toJson(),
        if (details.isNotEmpty) 'details': details,
        'message': message,
        'severity': severity.toJson(),
      };

  String toCanonicalJsonString() =>
      deliveryWatermarkEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryWatermarkIssue &&
      other.code == code &&
      other.severity == severity &&
      other.message == message &&
      deliveryWatermarkMapEquals(other.details, details);

  @override
  int get hashCode => Object.hash(code, severity, message, details.length);
}

/// Caller request: frame geometry plus optional text and/or logo.
///
/// There is no logo detector on this request. When text / logo are
/// omitted, catalogued preset defaults may fill them. A request that
/// still yields no usable payload returns
/// [DeliveryWatermarkIssueCode.insufficientWatermarkPayload].
final class DeliveryWatermarkRequest {
  factory DeliveryWatermarkRequest({
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required String presetId,
    DeliveryWatermarkTextPayload? text,
    DeliveryWatermarkLogoGeometry? logo,
    String outputPixelFormat = deliveryWatermarkDefaultOutputPixelFormat,
  }) {
    deliveryWatermarkRequireDimension(width, 'width');
    deliveryWatermarkRequireDimension(height, 'height');
    final rate = deliveryWatermarkCanonicalDouble(fps, 'fps');
    if (rate <= 0.0 || rate > deliveryWatermarkMaxFps) {
      throw ArgumentError.value(
        fps,
        'fps',
        'must be in 0 (exclusive)..$deliveryWatermarkMaxFps',
      );
    }
    deliveryWatermarkRequireSafePositiveInt(durationMs, 'durationMs');
    deliveryWatermarkRequireNonEmptyString(presetId, 'presetId');
    DeliveryWatermarkPreset.fromId(presetId);
    deliveryWatermarkRequireNonEmptyString(
      outputPixelFormat,
      'outputPixelFormat',
    );
    return DeliveryWatermarkRequest._(
      width: width,
      height: height,
      fps: rate,
      durationMs: durationMs,
      presetId: presetId,
      text: text,
      logo: logo,
      outputPixelFormat: outputPixelFormat,
    );
  }

  const DeliveryWatermarkRequest._({
    required this.width,
    required this.height,
    required this.fps,
    required this.durationMs,
    required this.presetId,
    required this.text,
    required this.logo,
    required this.outputPixelFormat,
  });

  factory DeliveryWatermarkRequest.fromJson(Map<String, Object?> json) {
    return DeliveryWatermarkRequest(
      width: deliveryWatermarkRequireJsonInt(json, 'width'),
      height: deliveryWatermarkRequireJsonInt(json, 'height'),
      fps: deliveryWatermarkRequireJsonFinite(json, 'fps'),
      durationMs: deliveryWatermarkRequireJsonInt(json, 'durationMs'),
      presetId: deliveryWatermarkRequireJsonString(json, 'presetId'),
      text: json.containsKey('text') && json['text'] != null
          ? DeliveryWatermarkTextPayload.fromJson(
              deliveryWatermarkRequireJsonMap(json, 'text'),
            )
          : null,
      logo: json.containsKey('logo') && json['logo'] != null
          ? DeliveryWatermarkLogoGeometry.fromJson(
              deliveryWatermarkRequireJsonMap(json, 'logo'),
            )
          : null,
      outputPixelFormat: deliveryWatermarkOptionalJsonString(
            json,
            'outputPixelFormat',
          ) ??
          deliveryWatermarkDefaultOutputPixelFormat,
    );
  }

  final int width;
  final int height;
  final double fps;
  final int durationMs;
  final String presetId;
  final DeliveryWatermarkTextPayload? text;
  final DeliveryWatermarkLogoGeometry? logo;
  final String outputPixelFormat;

  DeliveryWatermarkPreset get preset =>
      DeliveryWatermarkPreset.fromId(presetId);

  bool get hasExplicitText => text != null;

  bool get hasExplicitLogo => logo != null;

  Map<String, Object?> toJson() => <String, Object?>{
        'durationMs': durationMs,
        'fps': fps,
        'height': height,
        if (logo != null) 'logo': logo!.toJson(),
        'outputPixelFormat': outputPixelFormat,
        'presetId': presetId,
        if (text != null) 'text': text!.toJson(),
        'width': width,
      };

  String toCanonicalJsonString() =>
      deliveryWatermarkEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryWatermarkRequest &&
      other.width == width &&
      other.height == height &&
      other.fps == fps &&
      other.durationMs == durationMs &&
      other.presetId == presetId &&
      other.text == text &&
      other.logo == logo &&
      other.outputPixelFormat == outputPixelFormat;

  @override
  int get hashCode => Object.hash(
        width,
        height,
        fps,
        durationMs,
        presetId,
        text,
        logo,
        outputPixelFormat,
      );
}
