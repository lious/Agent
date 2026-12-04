/// Request models, rectangles, and structured issues for the
/// Increment 25.02 privacy blur / mosaic planner.
/// Web-safe: no dart:io.
///
/// Inputs are caller-provided rectangles and time windows. This
/// module does not detect faces, license plates, or any other
/// objects, and never invents regions.
library;

import 'privacy_blur_config.dart';
import 'privacy_blur_json.dart';

/// Inclusive upper bound used when validating frame rate.
const double privacyBlurMaxFps = 240.0;

/// Working pixel format used inside the compiled filter graph.
const String privacyBlurWorkingPixelFormat = 'gbrp';

/// Default delivery pixel format written at the end of the graph.
const String privacyBlurDefaultOutputPixelFormat = 'yuv420p';

/// Schema id written into privacy-blur plans (Increment 25.02).
const String privacyBlurSchemaVersion = 'studio.privacyBlur.v1';

/// Coordinate space of a [PrivacyBlurRect].
enum PrivacyBlurCoordinateSpace {
  /// `x`, `y`, `width`, `height` are fractions of the frame, typically
  /// in `0..1`. Values outside that range are clamped at plan time.
  normalized('normalized'),

  /// `x`, `y`, `width`, `height` are in pixels.
  pixel('pixel');

  const PrivacyBlurCoordinateSpace(this.id);
  final String id;

  static PrivacyBlurCoordinateSpace fromId(String id) {
    for (final value in PrivacyBlurCoordinateSpace.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'coordinateSpace',
      'unknown privacy blur coordinate space',
    );
  }

  String toJson() => id;
}

/// Severity of a [PrivacyBlurIssue].
enum PrivacyBlurIssueSeverity {
  info,
  warning,
  error;

  static PrivacyBlurIssueSeverity fromId(String id) {
    for (final value in PrivacyBlurIssueSeverity.values) {
      if (value.name == id) return value;
    }
    throw ArgumentError.value(id, 'severity', 'unknown issue severity');
  }

  String toJson() => name;
}

/// Stable issue codes. [insufficientPrivacyRegions] is the required
/// error when the caller provides no usable cover region: the planner
/// must not emit a pass-through graph that pretends the picture was
/// covered.
enum PrivacyBlurIssueCode {
  /// No caller-provided region survived clamping. The plan is not
  /// OK and [PrivacyBlurPlan.filterGraph] is empty.
  insufficientPrivacyRegions('insufficientPrivacyRegions'),

  /// A rectangle was clamped to the frame and/or snapped to integer
  /// pixels. The applied size is never negative.
  regionClamped('regionClamped'),

  /// A rectangle collapsed to empty after clamping (fully outside the
  /// frame, or zero area) and was dropped.
  regionDroppedEmpty('regionDroppedEmpty'),

  /// A rectangle had a negative width or height and was normalized
  /// (origin/size swapped) before clamping.
  regionInverted('regionInverted'),

  /// The time window was clamped to `[0, duration]`.
  timeWindowClamped('timeWindowClamped'),

  /// The time window was empty after clamping and the region was
  /// dropped.
  timeWindowDroppedEmpty('timeWindowDroppedEmpty'),

  /// `startMs` was after `endMs` and the two were swapped.
  timeWindowInverted('timeWindowInverted'),

  /// `boxblur` radius was reduced so it stays `<= min(w,h)/2`.
  boxblurRadiusClamped('boxblurRadiusClamped'),

  /// Mosaic block size was reduced to fit the clamped rectangle.
  mosaicBlockClamped('mosaicBlockClamped');

  const PrivacyBlurIssueCode(this.id);
  final String id;

  static PrivacyBlurIssueCode fromId(String id) {
    for (final value in PrivacyBlurIssueCode.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'code', 'unknown privacy blur issue code');
  }

  String toJson() => id;
}

/// Axis-aligned rectangle in either normalized or pixel space.
///
/// Negative width/height are allowed on input; the planner normalizes
/// them (and warns) rather than emitting a negative crop size.
final class PrivacyBlurRect {
  factory PrivacyBlurRect({
    required double x,
    required double y,
    required double width,
    required double height,
  }) {
    return PrivacyBlurRect._(
      x: canonicalDouble(x, 'x'),
      y: canonicalDouble(y, 'y'),
      width: canonicalDouble(width, 'width'),
      height: canonicalDouble(height, 'height'),
    );
  }

  const PrivacyBlurRect._({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  factory PrivacyBlurRect.fromJson(Map<String, Object?> json) {
    return PrivacyBlurRect(
      x: requireJsonFinite(json, 'x'),
      y: requireJsonFinite(json, 'y'),
      width: requireJsonFinite(json, 'width'),
      height: requireJsonFinite(json, 'height'),
    );
  }

  /// Left edge. May lie outside the frame; the planner clamps it.
  final double x;

  /// Top edge. May lie outside the frame; the planner clamps it.
  final double y;

  /// Width in the region's coordinate space. May be negative.
  final double width;

  /// Height in the region's coordinate space. May be negative.
  final double height;

  double get right => canonicalDouble(x + width, 'right');

  double get bottom => canonicalDouble(y + height, 'bottom');

  Map<String, Object?> toJson() => <String, Object?>{
    'height': height,
    'width': width,
    'x': x,
    'y': y,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PrivacyBlurRect &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(x, y, width, height);
}

/// One caller-provided privacy region. The planner never invents
/// additional regions, including faces or license plates.
final class PrivacyBlurRegion {
  factory PrivacyBlurRegion({
    required String id,
    required PrivacyBlurRect rect,
    required int startMs,
    required int endMs,
    PrivacyBlurCoordinateSpace coordinateSpace =
        PrivacyBlurCoordinateSpace.pixel,
  }) {
    requireNonEmptyString(id, 'id');
    requireSafeInt(startMs, 'startMs');
    requireSafeInt(endMs, 'endMs');
    return PrivacyBlurRegion._(
      id: id,
      rect: rect,
      startMs: startMs,
      endMs: endMs,
      coordinateSpace: coordinateSpace,
    );
  }

  const PrivacyBlurRegion._({
    required this.id,
    required this.rect,
    required this.startMs,
    required this.endMs,
    required this.coordinateSpace,
  });

  factory PrivacyBlurRegion.fromJson(Map<String, Object?> json) {
    return PrivacyBlurRegion(
      id: requireJsonString(json, 'id'),
      rect: PrivacyBlurRect.fromJson(requireJsonMap(json, 'rect')),
      startMs: requireJsonInt(json, 'startMs'),
      endMs: requireJsonInt(json, 'endMs'),
      coordinateSpace: PrivacyBlurCoordinateSpace.fromId(
        requireJsonString(json, 'coordinateSpace'),
      ),
    );
  }

  /// Caller-provided stable id. Must be unique within a request.
  final String id;

  /// Rectangle to cover. Not detected; provided by the caller.
  final PrivacyBlurRect rect;

  /// Inclusive window start, in milliseconds. May lie outside the
  /// clip; the planner clamps it.
  final int startMs;

  /// Inclusive window end, in milliseconds. May lie outside the
  /// clip; the planner clamps it.
  final int endMs;

  /// Whether [rect] is normalized to the frame or in pixels.
  final PrivacyBlurCoordinateSpace coordinateSpace;

  Map<String, Object?> toJson() => <String, Object?>{
    'coordinateSpace': coordinateSpace.toJson(),
    'endMs': endMs,
    'id': id,
    'rect': rect.toJson(),
    'startMs': startMs,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PrivacyBlurRegion &&
      other.id == id &&
      other.rect == rect &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.coordinateSpace == coordinateSpace;

  @override
  int get hashCode => Object.hash(id, rect, startMs, endMs, coordinateSpace);
}

/// A structured planner issue or error.
final class PrivacyBlurIssue {
  factory PrivacyBlurIssue({
    required PrivacyBlurIssueCode code,
    required PrivacyBlurIssueSeverity severity,
    required String message,
    String? regionId,
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    requireNonEmptyString(message, 'message');
    final id = regionId;
    if (id != null) {
      requireNonEmptyString(id, 'regionId');
    }
    return PrivacyBlurIssue._(
      code: code,
      severity: severity,
      message: message,
      regionId: id,
      details: unmodifiableMap(details),
    );
  }

  const PrivacyBlurIssue._({
    required this.code,
    required this.severity,
    required this.message,
    required this.regionId,
    required this.details,
  });

  factory PrivacyBlurIssue.fromJson(Map<String, Object?> json) {
    return PrivacyBlurIssue(
      code: PrivacyBlurIssueCode.fromId(requireJsonString(json, 'code')),
      severity: PrivacyBlurIssueSeverity.fromId(
        requireJsonString(json, 'severity'),
      ),
      message: requireJsonString(json, 'message'),
      regionId: optionalJsonString(json, 'regionId'),
      details: json.containsKey('details') && json['details'] != null
          ? requireJsonMap(json, 'details')
          : const <String, Object?>{},
    );
  }

  final PrivacyBlurIssueCode code;
  final PrivacyBlurIssueSeverity severity;
  final String message;
  final String? regionId;
  final Map<String, Object?> details;

  Map<String, Object?> toJson() => <String, Object?>{
    'code': code.toJson(),
    if (details.isNotEmpty) 'details': details,
    'message': message,
    if (regionId != null) 'regionId': regionId,
    'severity': severity.toJson(),
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PrivacyBlurIssue &&
      other.code == code &&
      other.severity == severity &&
      other.message == message &&
      other.regionId == regionId &&
      mapEquals(other.details, details);

  @override
  int get hashCode =>
      Object.hash(code, severity, message, regionId, details.length);
}

/// Caller request: frame geometry plus explicit privacy regions.
///
/// There is no detector on this request. An empty [regions] list is
/// valid to construct, but the planner returns
/// [PrivacyBlurIssueCode.insufficientPrivacyRegions] and does not
/// emit a cover graph.
final class PrivacyBlurRequest {
  factory PrivacyBlurRequest({
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required String presetId,
    List<PrivacyBlurRegion> regions = const <PrivacyBlurRegion>[],
    int? barRed,
    int? barGreen,
    int? barBlue,
    String outputPixelFormat = privacyBlurDefaultOutputPixelFormat,
  }) {
    requireDimension(width, 'width');
    requireDimension(height, 'height');
    final rate = canonicalDouble(fps, 'fps');
    if (rate <= 0.0 || rate > privacyBlurMaxFps) {
      throw ArgumentError.value(
        fps,
        'fps',
        'must be in 0 (exclusive)..$privacyBlurMaxFps',
      );
    }
    requireSafePositiveInt(durationMs, 'durationMs');
    requireNonEmptyString(presetId, 'presetId');
    PrivacyBlurPreset.fromId(presetId);
    requireNonEmptyString(outputPixelFormat, 'outputPixelFormat');
    if (barRed != null) requireByte(barRed, 'barRed');
    if (barGreen != null) requireByte(barGreen, 'barGreen');
    if (barBlue != null) requireByte(barBlue, 'barBlue');
    final copied = unmodifiableList(regions);
    final seen = <String>{};
    for (final region in copied) {
      if (!seen.add(region.id)) {
        throw ArgumentError.value(region.id, 'regions', 'duplicate region id');
      }
    }
    return PrivacyBlurRequest._(
      width: width,
      height: height,
      fps: rate,
      durationMs: durationMs,
      presetId: presetId,
      regions: copied,
      barRed: barRed,
      barGreen: barGreen,
      barBlue: barBlue,
      outputPixelFormat: outputPixelFormat,
    );
  }

  const PrivacyBlurRequest._({
    required this.width,
    required this.height,
    required this.fps,
    required this.durationMs,
    required this.presetId,
    required this.regions,
    required this.barRed,
    required this.barGreen,
    required this.barBlue,
    required this.outputPixelFormat,
  });

  factory PrivacyBlurRequest.fromJson(Map<String, Object?> json) {
    return PrivacyBlurRequest(
      width: requireJsonInt(json, 'width'),
      height: requireJsonInt(json, 'height'),
      fps: requireJsonFinite(json, 'fps'),
      durationMs: requireJsonInt(json, 'durationMs'),
      presetId: requireJsonString(json, 'presetId'),
      regions: [
        for (final item in requireJsonList(json, 'regions'))
          PrivacyBlurRegion.fromJson(asJsonMap(item, 'regions[]')),
      ],
      barRed: optionalJsonInt(json, 'barRed'),
      barGreen: optionalJsonInt(json, 'barGreen'),
      barBlue: optionalJsonInt(json, 'barBlue'),
      outputPixelFormat:
          optionalJsonString(json, 'outputPixelFormat') ??
          privacyBlurDefaultOutputPixelFormat,
    );
  }

  final int width;
  final int height;
  final double fps;
  final int durationMs;
  final String presetId;
  final List<PrivacyBlurRegion> regions;
  final int? barRed;
  final int? barGreen;
  final int? barBlue;
  final String outputPixelFormat;

  /// Resolved catalogued preset. Throws if [presetId] is unknown,
  /// which the constructor already rejects.
  PrivacyBlurPreset get preset => PrivacyBlurPreset.fromId(presetId);

  Map<String, Object?> toJson() => <String, Object?>{
    if (barBlue != null) 'barBlue': barBlue,
    if (barGreen != null) 'barGreen': barGreen,
    if (barRed != null) 'barRed': barRed,
    'durationMs': durationMs,
    'fps': fps,
    'height': height,
    'outputPixelFormat': outputPixelFormat,
    'presetId': presetId,
    'regions': [for (final region in regions) region.toJson()],
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PrivacyBlurRequest &&
      other.width == width &&
      other.height == height &&
      other.fps == fps &&
      other.durationMs == durationMs &&
      other.presetId == presetId &&
      listEquals(other.regions, regions) &&
      other.barRed == barRed &&
      other.barGreen == barGreen &&
      other.barBlue == barBlue &&
      other.outputPixelFormat == outputPixelFormat;

  @override
  int get hashCode => Object.hash(
    width,
    height,
    fps,
    durationMs,
    presetId,
    Object.hashAll(regions),
    barRed,
    barGreen,
    barBlue,
    outputPixelFormat,
  );
}
