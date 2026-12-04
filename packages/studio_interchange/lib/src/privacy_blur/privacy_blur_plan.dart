/// Compiled privacy-cover plan, applied regions, and canonical JSON.
/// Web-safe: no dart:io.
///
/// This module only plans privacy covering for caller-provided
/// rectangles and time windows. It does not detect faces, license
/// plates, or any other objects, and never invents regions.
library;

import 'privacy_blur_config.dart';
import 'privacy_blur_json.dart';
import 'privacy_blur_models.dart';

/// One region that survived clamping and will appear in the filter
/// graph. All pixel sizes are non-negative (and at least 1x1).
final class PlannedPrivacyBlurRegion {
  factory PlannedPrivacyBlurRegion({
    required String id,
    required int x,
    required int y,
    required int width,
    required int height,
    required int startMs,
    required int endMs,
    required bool clampedGeometry,
    required bool clampedTime,
    required bool clampedEffect,
    required int boxblurRadius,
    required int boxblurPower,
    required int mosaicBlockSize,
    required String coverFilter,
    required String enableExpr,
  }) {
    requireNonEmptyString(id, 'id');
    requireSafeNonNegativeInt(x, 'x');
    requireSafeNonNegativeInt(y, 'y');
    requireSafePositiveInt(width, 'width');
    requireSafePositiveInt(height, 'height');
    requireSafeNonNegativeInt(startMs, 'startMs');
    requireSafeNonNegativeInt(endMs, 'endMs');
    if (endMs < startMs) {
      throw ArgumentError.value(endMs, 'endMs', 'must be >= startMs');
    }
    requireSafeNonNegativeInt(boxblurRadius, 'boxblurRadius');
    requireSafeNonNegativeInt(boxblurPower, 'boxblurPower');
    requireSafePositiveInt(mosaicBlockSize, 'mosaicBlockSize');
    requireNonEmptyString(coverFilter, 'coverFilter');
    requireNonEmptyString(enableExpr, 'enableExpr');
    return PlannedPrivacyBlurRegion._(
      id: id,
      x: x,
      y: y,
      width: width,
      height: height,
      startMs: startMs,
      endMs: endMs,
      clampedGeometry: clampedGeometry,
      clampedTime: clampedTime,
      clampedEffect: clampedEffect,
      boxblurRadius: boxblurRadius,
      boxblurPower: boxblurPower,
      mosaicBlockSize: mosaicBlockSize,
      coverFilter: coverFilter,
      enableExpr: enableExpr,
    );
  }

  const PlannedPrivacyBlurRegion._({
    required this.id,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.startMs,
    required this.endMs,
    required this.clampedGeometry,
    required this.clampedTime,
    required this.clampedEffect,
    required this.boxblurRadius,
    required this.boxblurPower,
    required this.mosaicBlockSize,
    required this.coverFilter,
    required this.enableExpr,
  });

  factory PlannedPrivacyBlurRegion.fromJson(Map<String, Object?> json) {
    return PlannedPrivacyBlurRegion(
      id: requireJsonString(json, 'id'),
      x: requireJsonInt(json, 'x'),
      y: requireJsonInt(json, 'y'),
      width: requireJsonInt(json, 'width'),
      height: requireJsonInt(json, 'height'),
      startMs: requireJsonInt(json, 'startMs'),
      endMs: requireJsonInt(json, 'endMs'),
      clampedGeometry: requireJsonBool(json, 'clampedGeometry'),
      clampedTime: requireJsonBool(json, 'clampedTime'),
      clampedEffect: requireJsonBool(json, 'clampedEffect'),
      boxblurRadius: requireJsonInt(json, 'boxblurRadius'),
      boxblurPower: requireJsonInt(json, 'boxblurPower'),
      mosaicBlockSize: requireJsonInt(json, 'mosaicBlockSize'),
      coverFilter: requireJsonString(json, 'coverFilter'),
      enableExpr: requireJsonString(json, 'enableExpr'),
    );
  }

  final String id;
  final int x;
  final int y;
  final int width;
  final int height;
  final int startMs;
  final int endMs;
  final bool clampedGeometry;
  final bool clampedTime;
  final bool clampedEffect;
  final int boxblurRadius;
  final int boxblurPower;
  final int mosaicBlockSize;

  /// `crop=...` plus the cover effect (`boxblur` or `geq`).
  final String coverFilter;

  /// `between(t,START,END)` expression used on `overlay`.
  final String enableExpr;

  int get right => x + width;

  int get bottom => y + height;

  Map<String, Object?> toJson() => <String, Object?>{
    'boxblurPower': boxblurPower,
    'boxblurRadius': boxblurRadius,
    'clampedEffect': clampedEffect,
    'clampedGeometry': clampedGeometry,
    'clampedTime': clampedTime,
    'coverFilter': coverFilter,
    'enableExpr': enableExpr,
    'endMs': endMs,
    'height': height,
    'id': id,
    'mosaicBlockSize': mosaicBlockSize,
    'startMs': startMs,
    'width': width,
    'x': x,
    'y': y,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlannedPrivacyBlurRegion &&
      other.id == id &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.height == height &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.clampedGeometry == clampedGeometry &&
      other.clampedTime == clampedTime &&
      other.clampedEffect == clampedEffect &&
      other.boxblurRadius == boxblurRadius &&
      other.boxblurPower == boxblurPower &&
      other.mosaicBlockSize == mosaicBlockSize &&
      other.coverFilter == coverFilter &&
      other.enableExpr == enableExpr;

  @override
  int get hashCode => Object.hash(
    id,
    x,
    y,
    width,
    height,
    startMs,
    endMs,
    clampedGeometry,
    clampedTime,
    clampedEffect,
    boxblurRadius,
    boxblurPower,
    mosaicBlockSize,
    coverFilter,
    enableExpr,
  );
}

/// Deterministic privacy-cover plan.
///
/// When [ok] is false, [filterGraph] is empty: the planner never
/// emits a pass-through graph that could be mistaken for a covered
/// picture. This plan never contains detected (invented) regions.
final class PrivacyBlurPlan {
  factory PrivacyBlurPlan({
    required bool ok,
    required PrivacyBlurRequest request,
    required PrivacyBlurConfig config,
    required String filterGraph,
    required String outputPixelFormat,
    required String workingPixelFormat,
    required List<PlannedPrivacyBlurRegion> appliedRegions,
    required List<PrivacyBlurIssue> issues,
    required List<String> filterNames,
    String schemaVersion = privacyBlurSchemaVersion,
  }) {
    requireNonEmptyString(outputPixelFormat, 'outputPixelFormat');
    requireNonEmptyString(workingPixelFormat, 'workingPixelFormat');
    requireNonEmptyString(schemaVersion, 'schemaVersion');
    final applied = unmodifiableList(appliedRegions);
    final issueList = unmodifiableList(issues);
    final names = unmodifiableList(filterNames);
    if (ok) {
      if (applied.isEmpty) {
        throw ArgumentError(
          'an OK privacy blur plan must include at least one applied region',
        );
      }
      if (filterGraph.isEmpty) {
        throw ArgumentError(
          'an OK privacy blur plan must include a filter graph',
        );
      }
    } else if (filterGraph.isNotEmpty) {
      throw ArgumentError(
        'a rejected privacy blur plan must not include a filter graph',
      );
    }
    return PrivacyBlurPlan._(
      ok: ok,
      request: request,
      config: config,
      filterGraph: filterGraph,
      outputPixelFormat: outputPixelFormat,
      workingPixelFormat: workingPixelFormat,
      appliedRegions: applied,
      issues: issueList,
      filterNames: names,
      schemaVersion: schemaVersion,
    );
  }

  const PrivacyBlurPlan._({
    required this.ok,
    required this.request,
    required this.config,
    required this.filterGraph,
    required this.outputPixelFormat,
    required this.workingPixelFormat,
    required this.appliedRegions,
    required this.issues,
    required this.filterNames,
    required this.schemaVersion,
  });

  factory PrivacyBlurPlan.fromJson(Map<String, Object?> json) {
    return PrivacyBlurPlan(
      ok: requireJsonBool(json, 'ok'),
      request: PrivacyBlurRequest.fromJson(requireJsonMap(json, 'request')),
      config: PrivacyBlurConfig.fromJson(requireJsonMap(json, 'config')),
      filterGraph: requireJsonString(json, 'filterGraph'),
      outputPixelFormat: requireJsonString(json, 'outputPixelFormat'),
      workingPixelFormat: requireJsonString(json, 'workingPixelFormat'),
      appliedRegions: [
        for (final item in requireJsonList(json, 'appliedRegions'))
          PlannedPrivacyBlurRegion.fromJson(
            asJsonMap(item, 'appliedRegions[]'),
          ),
      ],
      issues: [
        for (final item in requireJsonList(json, 'issues'))
          PrivacyBlurIssue.fromJson(asJsonMap(item, 'issues[]')),
      ],
      filterNames: [
        for (final item in requireJsonList(json, 'filterNames'))
          switch (item) {
            final String value => value,
            _ => throw ArgumentError.value(
              item,
              'filterNames[]',
              'must be a string',
            ),
          },
      ],
      schemaVersion: requireJsonString(json, 'schemaVersion'),
    );
  }

  /// Whether a cover graph was produced. False when no usable
  /// caller-provided region remains.
  final bool ok;

  /// Request that produced this plan.
  final PrivacyBlurRequest request;

  /// Resolved preset parameters.
  final PrivacyBlurConfig config;

  /// FFmpeg `-filter_complex` graph ending in `[vout]`, or empty when
  /// [ok] is false.
  final String filterGraph;

  /// Pixel format written at the end of [filterGraph].
  final String outputPixelFormat;

  /// Pixel format used for crop / cover / overlay (`gbrp`).
  final String workingPixelFormat;

  /// Regions that appear in [filterGraph], in caller order.
  final List<PlannedPrivacyBlurRegion> appliedRegions;

  /// Warnings and errors produced while planning.
  final List<PrivacyBlurIssue> issues;

  /// Distinct FFmpeg filter names used in [filterGraph], in first-
  /// appearance order. Empty when [ok] is false.
  final List<String> filterNames;

  /// Schema id, currently [privacyBlurSchemaVersion].
  final String schemaVersion;

  /// Catalogued preset this plan applied.
  PrivacyBlurPreset get preset => config.preset;

  /// True when any issue is an error.
  bool get hasErrors =>
      issues.any((issue) => issue.severity == PrivacyBlurIssueSeverity.error);

  /// The insufficient-regions error, if this plan was rejected for
  /// having no usable caller-provided rectangle.
  PrivacyBlurIssue? get insufficientRegionsIssue {
    for (final issue in issues) {
      if (issue.code == PrivacyBlurIssueCode.insufficientPrivacyRegions) {
        return issue;
      }
    }
    return null;
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'appliedRegions': [for (final region in appliedRegions) region.toJson()],
    'config': config.toJson(),
    'filterGraph': filterGraph,
    'filterNames': filterNames,
    'issues': [for (final issue in issues) issue.toJson()],
    'ok': ok,
    'outputPixelFormat': outputPixelFormat,
    'request': request.toJson(),
    'schemaVersion': schemaVersion,
    'workingPixelFormat': workingPixelFormat,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PrivacyBlurPlan &&
      other.ok == ok &&
      other.request == request &&
      other.config == config &&
      other.filterGraph == filterGraph &&
      other.outputPixelFormat == outputPixelFormat &&
      other.workingPixelFormat == workingPixelFormat &&
      listEquals(other.appliedRegions, appliedRegions) &&
      listEquals(other.issues, issues) &&
      listEquals(other.filterNames, filterNames) &&
      other.schemaVersion == schemaVersion;

  @override
  int get hashCode => Object.hash(
    ok,
    request,
    config,
    filterGraph,
    outputPixelFormat,
    workingPixelFormat,
    Object.hashAll(appliedRegions),
    Object.hashAll(issues),
    Object.hashAll(filterNames),
    schemaVersion,
  );
}
