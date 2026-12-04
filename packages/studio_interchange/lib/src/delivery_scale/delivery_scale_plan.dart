/// Compiled delivery even-scale plan and canonical JSON.
/// Web-safe: no dart:io.
///
/// This module only plans a delivery `scale` + `setsar=1` filter
/// graph from a caller-declared even target (or a catalogued
/// apply-preset size). It does not invent a target size or
/// auto-fit a platform. When [ok] is false, [filterGraph] is
/// empty: the planner never emits a bare `scale` that could be
/// mistaken for a stretched master.
/// [DeliveryScalePreset.reportOnly] may be OK with an empty
/// filter graph while still echoing the legal even target, flags,
/// and source size. Output width and height equal the target for
/// apply presets and the source size for a successful report_only
/// plan (frames are not changed).
library;

import 'delivery_scale_config.dart';
import 'delivery_scale_json.dart';
import 'delivery_scale_models.dart';

/// Resolved even-scale parameters that survived planning,
/// including the applied target size, flags (when known), and the
/// output size.
final class PlannedDeliveryScale {
  factory PlannedDeliveryScale({
    required int sourceWidth,
    required int sourceHeight,
    required int targetWidth,
    required int targetHeight,
    required int outputWidth,
    required int outputHeight,
    required bool fromPresetDefaults,
    DeliveryScaleFlags? flags,
    required String scaleFilter,
  }) {
    deliveryScaleRequireSafePositiveInt(sourceWidth, 'sourceWidth');
    deliveryScaleRequireSafePositiveInt(sourceHeight, 'sourceHeight');
    deliveryScaleRequireSafePositiveInt(targetWidth, 'targetWidth');
    deliveryScaleRequireSafePositiveInt(targetHeight, 'targetHeight');
    deliveryScaleRequireSafePositiveInt(outputWidth, 'outputWidth');
    deliveryScaleRequireSafePositiveInt(outputHeight, 'outputHeight');
    if (!deliveryScaleIsLegalEvenDimension(targetWidth) ||
        !deliveryScaleIsLegalEvenDimension(targetHeight)) {
      throw ArgumentError(
        'planned delivery scale target must be a legal even size',
      );
    }
    return PlannedDeliveryScale._(
      sourceWidth: sourceWidth,
      sourceHeight: sourceHeight,
      targetWidth: targetWidth,
      targetHeight: targetHeight,
      outputWidth: outputWidth,
      outputHeight: outputHeight,
      fromPresetDefaults: fromPresetDefaults,
      flags: flags,
      scaleFilter: scaleFilter,
    );
  }

  const PlannedDeliveryScale._({
    required this.sourceWidth,
    required this.sourceHeight,
    required this.targetWidth,
    required this.targetHeight,
    required this.outputWidth,
    required this.outputHeight,
    required this.fromPresetDefaults,
    required this.flags,
    required this.scaleFilter,
  });

  factory PlannedDeliveryScale.fromJson(Map<String, Object?> json) {
    final flagsJson = deliveryScaleOptionalJsonString(json, 'flags');
    return PlannedDeliveryScale(
      sourceWidth: deliveryScaleRequireJsonInt(json, 'sourceWidth'),
      sourceHeight: deliveryScaleRequireJsonInt(json, 'sourceHeight'),
      targetWidth: deliveryScaleRequireJsonInt(json, 'targetWidth'),
      targetHeight: deliveryScaleRequireJsonInt(json, 'targetHeight'),
      outputWidth: deliveryScaleRequireJsonInt(json, 'outputWidth'),
      outputHeight: deliveryScaleRequireJsonInt(json, 'outputHeight'),
      fromPresetDefaults: deliveryScaleRequireJsonBool(
        json,
        'fromPresetDefaults',
      ),
      flags: flagsJson == null ? null : DeliveryScaleFlags.fromId(flagsJson),
      scaleFilter: deliveryScaleRequireJsonString(json, 'scaleFilter'),
    );
  }

  final int sourceWidth;
  final int sourceHeight;

  /// Legal even target written into the plan (and, for apply
  /// presets, into the `scale` token).
  final int targetWidth;
  final int targetHeight;

  final int outputWidth;
  final int outputHeight;

  final bool fromPresetDefaults;

  /// Resolved libswscale flags, or `null` when
  /// [DeliveryScalePreset.reportOnly] did not receive an explicit
  /// flags value and does not invent one.
  final DeliveryScaleFlags? flags;

  /// Locked `scale=W:H:flags=…` token. Empty when a report_only
  /// plan echoes a target without emitting a graph. Never a bare
  /// `scale` or `scale=W:H` without `flags=`, and never includes
  /// graph labels, `setsar`, `format=`, or `enable=`.
  final String scaleFilter;

  Map<String, Object?> toJson() => <String, Object?>{
    if (flags != null) 'flags': flags!.toJson(),
    'fromPresetDefaults': fromPresetDefaults,
    'outputHeight': outputHeight,
    'outputWidth': outputWidth,
    'scaleFilter': scaleFilter,
    'sourceHeight': sourceHeight,
    'sourceWidth': sourceWidth,
    'targetHeight': targetHeight,
    'targetWidth': targetWidth,
  };

  String toCanonicalJsonString() => deliveryScaleEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlannedDeliveryScale &&
      other.sourceWidth == sourceWidth &&
      other.sourceHeight == sourceHeight &&
      other.targetWidth == targetWidth &&
      other.targetHeight == targetHeight &&
      other.outputWidth == outputWidth &&
      other.outputHeight == outputHeight &&
      other.fromPresetDefaults == fromPresetDefaults &&
      other.flags == flags &&
      other.scaleFilter == scaleFilter;

  @override
  int get hashCode => Object.hash(
    sourceWidth,
    sourceHeight,
    targetWidth,
    targetHeight,
    outputWidth,
    outputHeight,
    fromPresetDefaults,
    flags,
    scaleFilter,
  );
}

/// Deterministic delivery even-scale plan.
///
/// When [ok] is false, [filterGraph] is empty. When the preset is
/// [DeliveryScalePreset.reportOnly] and a legal even target
/// resolved, [ok] is true with an empty [filterGraph] so callers
/// can inspect the declared W/H, flags, and source size without
/// applying scale. This plan never contains an invented platform
/// target or a bare `scale` identity graph.
final class DeliveryScalePlan {
  factory DeliveryScalePlan({
    required bool ok,
    required DeliveryScaleRequest request,
    required DeliveryScaleConfig config,
    required String filterGraph,
    required String outputPixelFormat,
    required PlannedDeliveryScale? applied,
    required List<DeliveryScaleIssue> issues,
    required List<String> filterNames,
    String schemaVersion = deliveryScaleSchemaVersion,
  }) {
    deliveryScaleRequireNonEmptyString(outputPixelFormat, 'outputPixelFormat');
    deliveryScaleRequireNonEmptyString(schemaVersion, 'schemaVersion');
    final issueList = deliveryScaleUnmodifiableList(issues);
    final names = deliveryScaleUnmodifiableList(filterNames);
    if (ok) {
      if (applied == null) {
        throw ArgumentError(
          'an OK delivery scale plan must include applied parameters',
        );
      }
      if (config.preset.emitsScaleGraph && filterGraph.isEmpty) {
        throw ArgumentError(
          'an OK scale preset plan must include a filter graph',
        );
      }
      if (!config.preset.emitsScaleGraph && filterGraph.isNotEmpty) {
        throw ArgumentError(
          'a report_only plan must not include a filter graph',
        );
      }
      if (config.preset.emitsScaleGraph) {
        if (!filterGraph.contains('flags=')) {
          throw ArgumentError('an OK scale graph must write flags= explicitly');
        }
        if (filterGraph.contains(deliveryScaleSetsarFilter) == false) {
          throw ArgumentError('an OK scale graph must include setsar=1');
        }
      }
    } else if (filterGraph.isNotEmpty) {
      throw ArgumentError(
        'a rejected delivery scale plan must not include a filter graph',
      );
    }
    return DeliveryScalePlan._(
      ok: ok,
      request: request,
      config: config,
      filterGraph: filterGraph,
      outputPixelFormat: outputPixelFormat,
      applied: applied,
      issues: issueList,
      filterNames: names,
      schemaVersion: schemaVersion,
    );
  }

  const DeliveryScalePlan._({
    required this.ok,
    required this.request,
    required this.config,
    required this.filterGraph,
    required this.outputPixelFormat,
    required this.applied,
    required this.issues,
    required this.filterNames,
    required this.schemaVersion,
  });

  factory DeliveryScalePlan.fromJson(Map<String, Object?> json) {
    return DeliveryScalePlan(
      ok: deliveryScaleRequireJsonBool(json, 'ok'),
      request: DeliveryScaleRequest.fromJson(
        deliveryScaleRequireJsonMap(json, 'request'),
      ),
      config: DeliveryScaleConfig.fromJson(
        deliveryScaleRequireJsonMap(json, 'config'),
      ),
      filterGraph: deliveryScaleRequireJsonString(json, 'filterGraph'),
      outputPixelFormat: deliveryScaleRequireJsonString(
        json,
        'outputPixelFormat',
      ),
      applied: json.containsKey('applied') && json['applied'] != null
          ? PlannedDeliveryScale.fromJson(
              deliveryScaleRequireJsonMap(json, 'applied'),
            )
          : null,
      issues: [
        for (final item in deliveryScaleRequireJsonList(json, 'issues'))
          DeliveryScaleIssue.fromJson(deliveryScaleAsJsonMap(item, 'issues[]')),
      ],
      filterNames: [
        for (final item in deliveryScaleRequireJsonList(json, 'filterNames'))
          switch (item) {
            final String value => value,
            _ => throw ArgumentError.value(
              item,
              'filterNames[]',
              'must be a string',
            ),
          },
      ],
      schemaVersion: deliveryScaleRequireJsonString(json, 'schemaVersion'),
    );
  }

  /// Whether a legal even-scale target was produced. False when
  /// the caller (and preset) supplied none, or the target was
  /// illegal.
  final bool ok;

  final DeliveryScaleRequest request;
  final DeliveryScaleConfig config;

  /// FFmpeg `-filter_complex` graph ending in `[vout]`, or empty
  /// when [ok] is false or the preset is
  /// [DeliveryScalePreset.reportOnly].
  final String filterGraph;

  final String outputPixelFormat;
  final PlannedDeliveryScale? applied;
  final List<DeliveryScaleIssue> issues;
  final List<String> filterNames;
  final String schemaVersion;

  DeliveryScalePreset get preset => config.preset;

  bool get hasErrors =>
      issues.any((issue) => issue.severity == DeliveryScaleIssueSeverity.error);

  DeliveryScaleIssue? get insufficientScaleIssue {
    for (final issue in issues) {
      if (issue.code == DeliveryScaleIssueCode.insufficientScaleSpec) {
        return issue;
      }
    }
    return null;
  }

  DeliveryScaleIssue? get invalidScaleIssue {
    for (final issue in issues) {
      if (issue.code == DeliveryScaleIssueCode.invalidScaleSpec) {
        return issue;
      }
    }
    return null;
  }

  Map<String, Object?> toJson() => <String, Object?>{
    if (applied != null) 'applied': applied!.toJson(),
    'config': config.toJson(),
    'filterGraph': filterGraph,
    'filterNames': filterNames,
    'issues': [for (final issue in issues) issue.toJson()],
    'ok': ok,
    'outputPixelFormat': outputPixelFormat,
    'request': request.toJson(),
    'schemaVersion': schemaVersion,
  };

  String toCanonicalJsonString() => deliveryScaleEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryScalePlan &&
      other.ok == ok &&
      other.request == request &&
      other.config == config &&
      other.filterGraph == filterGraph &&
      other.outputPixelFormat == outputPixelFormat &&
      other.applied == applied &&
      deliveryScaleListEquals(other.issues, issues) &&
      deliveryScaleListEquals(other.filterNames, filterNames) &&
      other.schemaVersion == schemaVersion;

  @override
  int get hashCode => Object.hash(
    ok,
    request,
    config,
    filterGraph,
    outputPixelFormat,
    applied,
    Object.hashAll(issues),
    Object.hashAll(filterNames),
    schemaVersion,
  );
}
