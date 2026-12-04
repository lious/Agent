/// Compiled known-matte delivery-crop plan and canonical JSON.
/// Web-safe: no dart:io.
///
/// This module only plans delivery crops for caller-provided geometry
/// (or catalogued preset ratios × frame size). It does not invent
/// `cropdetect` results. When [ok] is false, [filterGraph] is empty:
/// the planner never emits a pass-through that could be mistaken for
/// a cropped master. [LetterboxCropPreset.reportOnly] may be OK with
/// an empty filter graph while still echoing clamped geometry.
library;

import 'letterbox_crop_config.dart';
import 'letterbox_crop_json.dart';
import 'letterbox_crop_models.dart';

/// Resolved crop rectangle that survived clamping and even-edge snap.
/// Width and height are always positive even integers when
/// [LetterboxCropConfig.ensureEvenEdges] is true.
final class PlannedLetterboxCrop {
  factory PlannedLetterboxCrop({
    required int x,
    required int y,
    required int width,
    required int height,
    required int topInset,
    required int bottomInset,
    required int leftInset,
    required int rightInset,
    required bool clampedGeometry,
    required bool snappedEven,
    required bool fromPresetDefaults,
    required String cropFilter,
  }) {
    letterboxCropRequireSafeNonNegativeInt(x, 'x');
    letterboxCropRequireSafeNonNegativeInt(y, 'y');
    letterboxCropRequireSafePositiveInt(width, 'width');
    letterboxCropRequireSafePositiveInt(height, 'height');
    letterboxCropRequireSafeNonNegativeInt(topInset, 'topInset');
    letterboxCropRequireSafeNonNegativeInt(bottomInset, 'bottomInset');
    letterboxCropRequireSafeNonNegativeInt(leftInset, 'leftInset');
    letterboxCropRequireSafeNonNegativeInt(rightInset, 'rightInset');
    letterboxCropRequireNonEmptyString(cropFilter, 'cropFilter');
    return PlannedLetterboxCrop._(
      x: x,
      y: y,
      width: width,
      height: height,
      topInset: topInset,
      bottomInset: bottomInset,
      leftInset: leftInset,
      rightInset: rightInset,
      clampedGeometry: clampedGeometry,
      snappedEven: snappedEven,
      fromPresetDefaults: fromPresetDefaults,
      cropFilter: cropFilter,
    );
  }

  const PlannedLetterboxCrop._({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.topInset,
    required this.bottomInset,
    required this.leftInset,
    required this.rightInset,
    required this.clampedGeometry,
    required this.snappedEven,
    required this.fromPresetDefaults,
    required this.cropFilter,
  });

  factory PlannedLetterboxCrop.fromJson(Map<String, Object?> json) {
    return PlannedLetterboxCrop(
      x: letterboxCropRequireJsonInt(json, 'x'),
      y: letterboxCropRequireJsonInt(json, 'y'),
      width: letterboxCropRequireJsonInt(json, 'width'),
      height: letterboxCropRequireJsonInt(json, 'height'),
      topInset: letterboxCropRequireJsonInt(json, 'topInset'),
      bottomInset: letterboxCropRequireJsonInt(json, 'bottomInset'),
      leftInset: letterboxCropRequireJsonInt(json, 'leftInset'),
      rightInset: letterboxCropRequireJsonInt(json, 'rightInset'),
      clampedGeometry: letterboxCropRequireJsonBool(json, 'clampedGeometry'),
      snappedEven: letterboxCropRequireJsonBool(json, 'snappedEven'),
      fromPresetDefaults: letterboxCropRequireJsonBool(
        json,
        'fromPresetDefaults',
      ),
      cropFilter: letterboxCropRequireJsonString(json, 'cropFilter'),
    );
  }

  final int x;
  final int y;
  final int width;
  final int height;
  final int topInset;
  final int bottomInset;
  final int leftInset;
  final int rightInset;
  final bool clampedGeometry;
  final bool snappedEven;
  final bool fromPresetDefaults;

  /// `crop=w:h:x:y` token (no graph labels).
  final String cropFilter;

  int get right => x + width;

  int get bottom => y + height;

  Map<String, Object?> toJson() => <String, Object?>{
        'bottomInset': bottomInset,
        'clampedGeometry': clampedGeometry,
        'cropFilter': cropFilter,
        'fromPresetDefaults': fromPresetDefaults,
        'height': height,
        'leftInset': leftInset,
        'rightInset': rightInset,
        'snappedEven': snappedEven,
        'topInset': topInset,
        'width': width,
        'x': x,
        'y': y,
      };

  String toCanonicalJsonString() => letterboxCropEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlannedLetterboxCrop &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.height == height &&
      other.topInset == topInset &&
      other.bottomInset == bottomInset &&
      other.leftInset == leftInset &&
      other.rightInset == rightInset &&
      other.clampedGeometry == clampedGeometry &&
      other.snappedEven == snappedEven &&
      other.fromPresetDefaults == fromPresetDefaults &&
      other.cropFilter == cropFilter;

  @override
  int get hashCode => Object.hash(
        x,
        y,
        width,
        height,
        topInset,
        bottomInset,
        leftInset,
        rightInset,
        clampedGeometry,
        snappedEven,
        fromPresetDefaults,
        cropFilter,
      );
}

/// Deterministic known-matte delivery-crop plan.
///
/// When [ok] is false, [filterGraph] is empty. When the preset is
/// [LetterboxCropPreset.reportOnly] and geometry resolved, [ok] is
/// true with an empty [filterGraph] so callers can inspect clamped
/// insets without applying a crop. This plan never contains invented
/// `cropdetect` boxes.
final class LetterboxCropPlan {
  factory LetterboxCropPlan({
    required bool ok,
    required LetterboxCropRequest request,
    required LetterboxCropConfig config,
    required String filterGraph,
    required String outputPixelFormat,
    required PlannedLetterboxCrop? appliedCrop,
    required List<LetterboxCropIssue> issues,
    required List<String> filterNames,
    String schemaVersion = letterboxCropSchemaVersion,
  }) {
    letterboxCropRequireNonEmptyString(outputPixelFormat, 'outputPixelFormat');
    letterboxCropRequireNonEmptyString(schemaVersion, 'schemaVersion');
    final issueList = letterboxCropUnmodifiableList(issues);
    final names = letterboxCropUnmodifiableList(filterNames);
    if (ok) {
      if (appliedCrop == null) {
        throw ArgumentError(
          'an OK letterbox crop plan must include applied crop geometry',
        );
      }
      if (config.preset.emitsCropGraph && filterGraph.isEmpty) {
        throw ArgumentError(
          'an OK crop preset plan must include a filter graph',
        );
      }
      if (!config.preset.emitsCropGraph && filterGraph.isNotEmpty) {
        throw ArgumentError(
          'a report_only plan must not include a filter graph',
        );
      }
    } else if (filterGraph.isNotEmpty) {
      throw ArgumentError(
        'a rejected letterbox crop plan must not include a filter graph',
      );
    }
    return LetterboxCropPlan._(
      ok: ok,
      request: request,
      config: config,
      filterGraph: filterGraph,
      outputPixelFormat: outputPixelFormat,
      appliedCrop: appliedCrop,
      issues: issueList,
      filterNames: names,
      schemaVersion: schemaVersion,
    );
  }

  const LetterboxCropPlan._({
    required this.ok,
    required this.request,
    required this.config,
    required this.filterGraph,
    required this.outputPixelFormat,
    required this.appliedCrop,
    required this.issues,
    required this.filterNames,
    required this.schemaVersion,
  });

  factory LetterboxCropPlan.fromJson(Map<String, Object?> json) {
    return LetterboxCropPlan(
      ok: letterboxCropRequireJsonBool(json, 'ok'),
      request: LetterboxCropRequest.fromJson(
        letterboxCropRequireJsonMap(json, 'request'),
      ),
      config: LetterboxCropConfig.fromJson(
        letterboxCropRequireJsonMap(json, 'config'),
      ),
      filterGraph: letterboxCropRequireJsonString(json, 'filterGraph'),
      outputPixelFormat: letterboxCropRequireJsonString(
        json,
        'outputPixelFormat',
      ),
      appliedCrop:
          json.containsKey('appliedCrop') && json['appliedCrop'] != null
              ? PlannedLetterboxCrop.fromJson(
                  letterboxCropRequireJsonMap(json, 'appliedCrop'),
                )
              : null,
      issues: [
        for (final item in letterboxCropRequireJsonList(json, 'issues'))
          LetterboxCropIssue.fromJson(
            letterboxCropAsJsonMap(item, 'issues[]'),
          ),
      ],
      filterNames: [
        for (final item in letterboxCropRequireJsonList(json, 'filterNames'))
          switch (item) {
            final String value => value,
            _ => throw ArgumentError.value(
                item,
                'filterNames[]',
                'must be a string',
              ),
          },
      ],
      schemaVersion: letterboxCropRequireJsonString(json, 'schemaVersion'),
    );
  }

  /// Whether usable crop geometry was produced. False when geometry
  /// collapsed or was a no-op full-frame crop.
  final bool ok;

  final LetterboxCropRequest request;
  final LetterboxCropConfig config;

  /// FFmpeg `-filter_complex` graph ending in `[vout]`, or empty when
  /// [ok] is false or the preset is [LetterboxCropPreset.reportOnly].
  final String filterGraph;

  final String outputPixelFormat;
  final PlannedLetterboxCrop? appliedCrop;
  final List<LetterboxCropIssue> issues;
  final List<String> filterNames;
  final String schemaVersion;

  LetterboxCropPreset get preset => config.preset;

  bool get hasErrors => issues.any(
        (issue) => issue.severity == LetterboxCropIssueSeverity.error,
      );

  LetterboxCropIssue? get insufficientGeometryIssue {
    for (final issue in issues) {
      if (issue.code == LetterboxCropIssueCode.insufficientCropGeometry) {
        return issue;
      }
    }
    return null;
  }

  Map<String, Object?> toJson() => <String, Object?>{
        if (appliedCrop != null) 'appliedCrop': appliedCrop!.toJson(),
        'config': config.toJson(),
        'filterGraph': filterGraph,
        'filterNames': filterNames,
        'issues': [for (final issue in issues) issue.toJson()],
        'ok': ok,
        'outputPixelFormat': outputPixelFormat,
        'request': request.toJson(),
        'schemaVersion': schemaVersion,
      };

  String toCanonicalJsonString() => letterboxCropEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is LetterboxCropPlan &&
      other.ok == ok &&
      other.request == request &&
      other.config == config &&
      other.filterGraph == filterGraph &&
      other.outputPixelFormat == outputPixelFormat &&
      other.appliedCrop == appliedCrop &&
      letterboxCropListEquals(other.issues, issues) &&
      letterboxCropListEquals(other.filterNames, filterNames) &&
      other.schemaVersion == schemaVersion;

  @override
  int get hashCode => Object.hash(
        ok,
        request,
        config,
        filterGraph,
        outputPixelFormat,
        appliedCrop,
        Object.hashAll(issues),
        Object.hashAll(filterNames),
        schemaVersion,
      );
}
