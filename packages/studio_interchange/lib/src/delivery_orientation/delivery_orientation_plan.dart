/// Compiled delivery orientation-correction plan and canonical JSON.
/// Web-safe: no dart:io.
///
/// This module only plans orientation correction for a caller-declared
/// orientation enum (or a catalogued preset default). It does not
/// invent automatic landscape / portrait detection or read EXIF.
/// When [ok] is false, [filterGraph] is empty: the planner never
/// emits a pass-through that could be mistaken for a corrected
/// master. [DeliveryOrientationPreset.reportOnly] may be OK with an
/// empty filter graph while still echoing the clamped orientation
/// summary, including output width/height after the swap rules.
///
/// Width/height swap rules (FFmpeg 7.1.5 `transpose`):
/// - `clock` / `cclock` / `clock_flip` / `cclock_flip`: one 90°-class
///   transpose; output width = source height, output height = source
///   width (unless an explicit passthrough would skip the filter).
/// - Documented 180° chain (`transpose=dir=clock` twice): two swaps,
///   so output width/height equal the source.
library;

import 'delivery_orientation_config.dart';
import 'delivery_orientation_json.dart';
import 'delivery_orientation_models.dart';

/// Resolved orientation that survived planning, including the output
/// size after the documented swap rules.
final class PlannedDeliveryOrientation {
  factory PlannedDeliveryOrientation({
    required DeliveryOrientationKind kind,
    required List<DeliveryOrientationDir> dirs,
    required int sourceWidth,
    required int sourceHeight,
    required int outputWidth,
    required int outputHeight,
    required bool swapsDimensions,
    required DeliveryOrientationPassthrough? passthrough,
    required bool passthroughWouldSkip,
    required bool fromPresetDefaults,
    required String transposeFilter,
  }) {
    deliveryOrientationRequireSafePositiveInt(sourceWidth, 'sourceWidth');
    deliveryOrientationRequireSafePositiveInt(sourceHeight, 'sourceHeight');
    deliveryOrientationRequireSafePositiveInt(outputWidth, 'outputWidth');
    deliveryOrientationRequireSafePositiveInt(outputHeight, 'outputHeight');
    deliveryOrientationRequireNonEmptyString(
      transposeFilter,
      'transposeFilter',
    );
    if (dirs.isEmpty) {
      throw ArgumentError('planned orientation must include at least one dir');
    }
    return PlannedDeliveryOrientation._(
      kind: kind,
      dirs: deliveryOrientationUnmodifiableList(dirs),
      sourceWidth: sourceWidth,
      sourceHeight: sourceHeight,
      outputWidth: outputWidth,
      outputHeight: outputHeight,
      swapsDimensions: swapsDimensions,
      passthrough: passthrough,
      passthroughWouldSkip: passthroughWouldSkip,
      fromPresetDefaults: fromPresetDefaults,
      transposeFilter: transposeFilter,
    );
  }

  const PlannedDeliveryOrientation._({
    required this.kind,
    required this.dirs,
    required this.sourceWidth,
    required this.sourceHeight,
    required this.outputWidth,
    required this.outputHeight,
    required this.swapsDimensions,
    required this.passthrough,
    required this.passthroughWouldSkip,
    required this.fromPresetDefaults,
    required this.transposeFilter,
  });

  factory PlannedDeliveryOrientation.fromJson(Map<String, Object?> json) {
    return PlannedDeliveryOrientation(
      kind: DeliveryOrientationKind.fromId(
        deliveryOrientationRequireJsonString(json, 'kind'),
      ),
      dirs: [
        for (final item in deliveryOrientationRequireJsonList(json, 'dirs'))
          switch (item) {
            final String value => DeliveryOrientationDir.fromId(value),
            _ => throw ArgumentError.value(item, 'dirs[]', 'must be a string'),
          },
      ],
      sourceWidth: deliveryOrientationRequireJsonInt(json, 'sourceWidth'),
      sourceHeight: deliveryOrientationRequireJsonInt(json, 'sourceHeight'),
      outputWidth: deliveryOrientationRequireJsonInt(json, 'outputWidth'),
      outputHeight: deliveryOrientationRequireJsonInt(json, 'outputHeight'),
      swapsDimensions: deliveryOrientationRequireJsonBool(
        json,
        'swapsDimensions',
      ),
      passthrough: () {
        final raw = deliveryOrientationOptionalJsonString(json, 'passthrough');
        return raw == null ? null : DeliveryOrientationPassthrough.fromId(raw);
      }(),
      passthroughWouldSkip: deliveryOrientationRequireJsonBool(
        json,
        'passthroughWouldSkip',
      ),
      fromPresetDefaults: deliveryOrientationRequireJsonBool(
        json,
        'fromPresetDefaults',
      ),
      transposeFilter: deliveryOrientationRequireJsonString(
        json,
        'transposeFilter',
      ),
    );
  }

  final DeliveryOrientationKind kind;

  /// Ordered `dir` values that implement [kind].
  final List<DeliveryOrientationDir> dirs;

  final int sourceWidth;
  final int sourceHeight;
  final int outputWidth;
  final int outputHeight;

  /// Whether the planned (possibly skipped) transform changes the
  /// output size relative to the source.
  final bool swapsDimensions;

  /// Passthrough that will actually be emitted, if any.
  final DeliveryOrientationPassthrough? passthrough;

  /// True when FFmpeg would skip the transpose because the source
  /// already matches [passthrough].
  final bool passthroughWouldSkip;

  final bool fromPresetDefaults;

  /// `transpose=dir=...` tokens joined by commas (no graph labels).
  final String transposeFilter;

  Map<String, Object?> toJson() => <String, Object?>{
    'dirs': [for (final dir in dirs) dir.toJson()],
    'fromPresetDefaults': fromPresetDefaults,
    'kind': kind.toJson(),
    'outputHeight': outputHeight,
    'outputWidth': outputWidth,
    if (passthrough != null) 'passthrough': passthrough!.toJson(),
    'passthroughWouldSkip': passthroughWouldSkip,
    'sourceHeight': sourceHeight,
    'sourceWidth': sourceWidth,
    'swapsDimensions': swapsDimensions,
    'transposeFilter': transposeFilter,
  };

  String toCanonicalJsonString() =>
      deliveryOrientationEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlannedDeliveryOrientation &&
      other.kind == kind &&
      deliveryOrientationListEquals(other.dirs, dirs) &&
      other.sourceWidth == sourceWidth &&
      other.sourceHeight == sourceHeight &&
      other.outputWidth == outputWidth &&
      other.outputHeight == outputHeight &&
      other.swapsDimensions == swapsDimensions &&
      other.passthrough == passthrough &&
      other.passthroughWouldSkip == passthroughWouldSkip &&
      other.fromPresetDefaults == fromPresetDefaults &&
      other.transposeFilter == transposeFilter;

  @override
  int get hashCode => Object.hash(
    kind,
    Object.hashAll(dirs),
    sourceWidth,
    sourceHeight,
    outputWidth,
    outputHeight,
    swapsDimensions,
    passthrough,
    passthroughWouldSkip,
    fromPresetDefaults,
    transposeFilter,
  );
}

/// Deterministic delivery orientation-correction plan.
///
/// When [ok] is false, [filterGraph] is empty. When the preset is
/// [DeliveryOrientationPreset.reportOnly] and a legal orientation
/// resolved, [ok] is true with an empty [filterGraph] so callers can
/// inspect the clamped summary without applying a transpose. This
/// plan never contains invented EXIF or auto-detect results.
final class DeliveryOrientationPlan {
  factory DeliveryOrientationPlan({
    required bool ok,
    required DeliveryOrientationRequest request,
    required DeliveryOrientationConfig config,
    required String filterGraph,
    required String outputPixelFormat,
    required PlannedDeliveryOrientation? appliedOrientation,
    required List<DeliveryOrientationIssue> issues,
    required List<String> filterNames,
    String schemaVersion = deliveryOrientationSchemaVersion,
  }) {
    deliveryOrientationRequireNonEmptyString(
      outputPixelFormat,
      'outputPixelFormat',
    );
    deliveryOrientationRequireNonEmptyString(schemaVersion, 'schemaVersion');
    final issueList = deliveryOrientationUnmodifiableList(issues);
    final names = deliveryOrientationUnmodifiableList(filterNames);
    if (ok) {
      if (appliedOrientation == null) {
        throw ArgumentError(
          'an OK delivery orientation plan must include applied '
          'orientation geometry',
        );
      }
      if (config.preset.emitsTransposeGraph && filterGraph.isEmpty) {
        throw ArgumentError(
          'an OK orientation preset plan must include a filter graph',
        );
      }
      if (!config.preset.emitsTransposeGraph && filterGraph.isNotEmpty) {
        throw ArgumentError(
          'a report_only plan must not include a filter graph',
        );
      }
    } else if (filterGraph.isNotEmpty) {
      throw ArgumentError(
        'a rejected delivery orientation plan must not include a '
        'filter graph',
      );
    }
    return DeliveryOrientationPlan._(
      ok: ok,
      request: request,
      config: config,
      filterGraph: filterGraph,
      outputPixelFormat: outputPixelFormat,
      appliedOrientation: appliedOrientation,
      issues: issueList,
      filterNames: names,
      schemaVersion: schemaVersion,
    );
  }

  const DeliveryOrientationPlan._({
    required this.ok,
    required this.request,
    required this.config,
    required this.filterGraph,
    required this.outputPixelFormat,
    required this.appliedOrientation,
    required this.issues,
    required this.filterNames,
    required this.schemaVersion,
  });

  factory DeliveryOrientationPlan.fromJson(Map<String, Object?> json) {
    return DeliveryOrientationPlan(
      ok: deliveryOrientationRequireJsonBool(json, 'ok'),
      request: DeliveryOrientationRequest.fromJson(
        deliveryOrientationRequireJsonMap(json, 'request'),
      ),
      config: DeliveryOrientationConfig.fromJson(
        deliveryOrientationRequireJsonMap(json, 'config'),
      ),
      filterGraph: deliveryOrientationRequireJsonString(json, 'filterGraph'),
      outputPixelFormat: deliveryOrientationRequireJsonString(
        json,
        'outputPixelFormat',
      ),
      appliedOrientation:
          json.containsKey('appliedOrientation') &&
              json['appliedOrientation'] != null
          ? PlannedDeliveryOrientation.fromJson(
              deliveryOrientationRequireJsonMap(json, 'appliedOrientation'),
            )
          : null,
      issues: [
        for (final item in deliveryOrientationRequireJsonList(json, 'issues'))
          DeliveryOrientationIssue.fromJson(
            deliveryOrientationAsJsonMap(item, 'issues[]'),
          ),
      ],
      filterNames: [
        for (final item in deliveryOrientationRequireJsonList(
          json,
          'filterNames',
        ))
          switch (item) {
            final String value => value,
            _ => throw ArgumentError.value(
              item,
              'filterNames[]',
              'must be a string',
            ),
          },
      ],
      schemaVersion: deliveryOrientationRequireJsonString(
        json,
        'schemaVersion',
      ),
    );
  }

  /// Whether a legal orientation spec was produced. False when the
  /// caller (and preset) supplied none.
  final bool ok;

  final DeliveryOrientationRequest request;
  final DeliveryOrientationConfig config;

  /// FFmpeg `-filter_complex` graph ending in `[vout]`, or empty when
  /// [ok] is false or the preset is [DeliveryOrientationPreset.reportOnly].
  final String filterGraph;

  final String outputPixelFormat;
  final PlannedDeliveryOrientation? appliedOrientation;
  final List<DeliveryOrientationIssue> issues;
  final List<String> filterNames;
  final String schemaVersion;

  DeliveryOrientationPreset get preset => config.preset;

  bool get hasErrors => issues.any(
    (issue) => issue.severity == DeliveryOrientationIssueSeverity.error,
  );

  DeliveryOrientationIssue? get insufficientOrientationIssue {
    for (final issue in issues) {
      if (issue.code ==
          DeliveryOrientationIssueCode.insufficientOrientationSpec) {
        return issue;
      }
    }
    return null;
  }

  Map<String, Object?> toJson() => <String, Object?>{
    if (appliedOrientation != null)
      'appliedOrientation': appliedOrientation!.toJson(),
    'config': config.toJson(),
    'filterGraph': filterGraph,
    'filterNames': filterNames,
    'issues': [for (final issue in issues) issue.toJson()],
    'ok': ok,
    'outputPixelFormat': outputPixelFormat,
    'request': request.toJson(),
    'schemaVersion': schemaVersion,
  };

  String toCanonicalJsonString() =>
      deliveryOrientationEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryOrientationPlan &&
      other.ok == ok &&
      other.request == request &&
      other.config == config &&
      other.filterGraph == filterGraph &&
      other.outputPixelFormat == outputPixelFormat &&
      other.appliedOrientation == appliedOrientation &&
      deliveryOrientationListEquals(other.issues, issues) &&
      deliveryOrientationListEquals(other.filterNames, filterNames) &&
      other.schemaVersion == schemaVersion;

  @override
  int get hashCode => Object.hash(
    ok,
    request,
    config,
    filterGraph,
    outputPixelFormat,
    appliedOrientation,
    Object.hashAll(issues),
    Object.hashAll(filterNames),
    schemaVersion,
  );
}
