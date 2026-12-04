/// Compiled delivery even-crop plan and canonical JSON.
/// Web-safe: no dart:io.
///
/// This module only plans a delivery `crop` filter graph from a
/// caller-declared even target and optional origin (or a catalogued
/// apply-preset size and origin). It does not invent a target size
/// or auto-fit a platform. When [ok] is false, [filterGraph] is
/// empty: the planner never emits a bare `crop` that could be
/// mistaken for a cropped master.
/// [DeliveryCropPreset.reportOnly] may be OK with an empty
/// filter graph while still echoing the legal even target, origin,
/// and source size. Output width and height equal the crop window
/// for apply presets and the source size for a successful
/// report_only plan (frames are not changed).
library;

import 'delivery_crop_config.dart';
import 'delivery_crop_json.dart';
import 'delivery_crop_models.dart';

/// Resolved even-crop parameters that survived planning,
/// including the applied target size, integer-literal origin, and
/// the output size.
final class PlannedDeliveryCrop {
  factory PlannedDeliveryCrop({
    required int sourceWidth,
    required int sourceHeight,
    required int targetWidth,
    required int targetHeight,
    required int x,
    required int y,
    required int outputWidth,
    required int outputHeight,
    required bool fromPresetDefaults,
    required String cropFilter,
  }) {
    deliveryCropRequireSafePositiveInt(sourceWidth, 'sourceWidth');
    deliveryCropRequireSafePositiveInt(sourceHeight, 'sourceHeight');
    deliveryCropRequireSafePositiveInt(targetWidth, 'targetWidth');
    deliveryCropRequireSafePositiveInt(targetHeight, 'targetHeight');
    deliveryCropRequireSafeNonNegativeInt(x, 'x');
    deliveryCropRequireSafeNonNegativeInt(y, 'y');
    deliveryCropRequireSafePositiveInt(outputWidth, 'outputWidth');
    deliveryCropRequireSafePositiveInt(outputHeight, 'outputHeight');
    if (!deliveryCropIsLegalEvenDimension(targetWidth) ||
        !deliveryCropIsLegalEvenDimension(targetHeight)) {
      throw ArgumentError(
        'planned delivery crop target must be a legal even size',
      );
    }
    return PlannedDeliveryCrop._(
      sourceWidth: sourceWidth,
      sourceHeight: sourceHeight,
      targetWidth: targetWidth,
      targetHeight: targetHeight,
      x: x,
      y: y,
      outputWidth: outputWidth,
      outputHeight: outputHeight,
      fromPresetDefaults: fromPresetDefaults,
      cropFilter: cropFilter,
    );
  }

  const PlannedDeliveryCrop._({
    required this.sourceWidth,
    required this.sourceHeight,
    required this.targetWidth,
    required this.targetHeight,
    required this.x,
    required this.y,
    required this.outputWidth,
    required this.outputHeight,
    required this.fromPresetDefaults,
    required this.cropFilter,
  });

  factory PlannedDeliveryCrop.fromJson(Map<String, Object?> json) {
    return PlannedDeliveryCrop(
      sourceWidth: deliveryCropRequireJsonInt(json, 'sourceWidth'),
      sourceHeight: deliveryCropRequireJsonInt(json, 'sourceHeight'),
      targetWidth: deliveryCropRequireJsonInt(json, 'targetWidth'),
      targetHeight: deliveryCropRequireJsonInt(json, 'targetHeight'),
      x: deliveryCropRequireJsonInt(json, 'x'),
      y: deliveryCropRequireJsonInt(json, 'y'),
      outputWidth: deliveryCropRequireJsonInt(json, 'outputWidth'),
      outputHeight: deliveryCropRequireJsonInt(json, 'outputHeight'),
      fromPresetDefaults: deliveryCropRequireJsonBool(
        json,
        'fromPresetDefaults',
      ),
      cropFilter: deliveryCropRequireJsonString(json, 'cropFilter'),
    );
  }

  final int sourceWidth;
  final int sourceHeight;

  /// Legal even crop size written into the plan (and, for apply
  /// presets, into the `crop` token).
  final int targetWidth;
  final int targetHeight;

  /// Integer-literal origin x written into the plan. Origin `0`
  /// is legal.
  final int x;

  /// Integer-literal origin y written into the plan. Odd origins
  /// are legal (a 160×90 window on a 320×180 source is centered
  /// at `y=45`).
  final int y;

  final int outputWidth;
  final int outputHeight;

  final bool fromPresetDefaults;

  /// Locked `crop=W:H:X:Y` token. Empty when a report_only plan
  /// echoes a target without emitting a graph. Never a bare
  /// `crop` or `crop=W:H` without `X:Y`, and never includes
  /// graph labels, `format=`, expressions, `keep_aspect`, or
  /// `enable=`.
  final String cropFilter;

  Map<String, Object?> toJson() => <String, Object?>{
    'cropFilter': cropFilter,
    'fromPresetDefaults': fromPresetDefaults,
    'outputHeight': outputHeight,
    'outputWidth': outputWidth,
    'sourceHeight': sourceHeight,
    'sourceWidth': sourceWidth,
    'targetHeight': targetHeight,
    'targetWidth': targetWidth,
    'x': x,
    'y': y,
  };

  String toCanonicalJsonString() => deliveryCropEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlannedDeliveryCrop &&
      other.sourceWidth == sourceWidth &&
      other.sourceHeight == sourceHeight &&
      other.targetWidth == targetWidth &&
      other.targetHeight == targetHeight &&
      other.x == x &&
      other.y == y &&
      other.outputWidth == outputWidth &&
      other.outputHeight == outputHeight &&
      other.fromPresetDefaults == fromPresetDefaults &&
      other.cropFilter == cropFilter;

  @override
  int get hashCode => Object.hash(
    sourceWidth,
    sourceHeight,
    targetWidth,
    targetHeight,
    x,
    y,
    outputWidth,
    outputHeight,
    fromPresetDefaults,
    cropFilter,
  );
}

/// Deterministic delivery even-crop plan.
///
/// When [ok] is false, [filterGraph] is empty. When the preset is
/// [DeliveryCropPreset.reportOnly] and a legal even target
/// resolved, [ok] is true with an empty [filterGraph] so callers
/// can inspect the declared W/H/X/Y and source size without
/// applying crop. This plan never contains an invented platform
/// target or a bare `crop` identity graph.
final class DeliveryCropPlan {
  factory DeliveryCropPlan({
    required bool ok,
    required DeliveryCropRequest request,
    required DeliveryCropConfig config,
    required String filterGraph,
    required String outputPixelFormat,
    required PlannedDeliveryCrop? applied,
    required List<DeliveryCropIssue> issues,
    required List<String> filterNames,
    String schemaVersion = deliveryCropSchemaVersion,
  }) {
    deliveryCropRequireNonEmptyString(outputPixelFormat, 'outputPixelFormat');
    deliveryCropRequireNonEmptyString(schemaVersion, 'schemaVersion');
    final issueList = deliveryCropUnmodifiableList(issues);
    final names = deliveryCropUnmodifiableList(filterNames);
    if (ok) {
      if (applied == null) {
        throw ArgumentError(
          'an OK delivery crop plan must include applied parameters',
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
      if (config.preset.emitsCropGraph) {
        if (!RegExp(r'crop=\d+:\d+:-?\d+:-?\d+').hasMatch(filterGraph)) {
          throw ArgumentError(
            'an OK crop graph must write crop=W:H:X:Y with integer literals',
          );
        }
        if (RegExp(r'crop=\d+:\d+(,|\[|$)').hasMatch(filterGraph)) {
          throw ArgumentError(
            'an OK crop graph must not omit the origin as crop=W:H',
          );
        }
      }
    } else if (filterGraph.isNotEmpty) {
      throw ArgumentError(
        'a rejected delivery crop plan must not include a filter graph',
      );
    }
    return DeliveryCropPlan._(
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

  const DeliveryCropPlan._({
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

  factory DeliveryCropPlan.fromJson(Map<String, Object?> json) {
    return DeliveryCropPlan(
      ok: deliveryCropRequireJsonBool(json, 'ok'),
      request: DeliveryCropRequest.fromJson(
        deliveryCropRequireJsonMap(json, 'request'),
      ),
      config: DeliveryCropConfig.fromJson(
        deliveryCropRequireJsonMap(json, 'config'),
      ),
      filterGraph: deliveryCropRequireJsonString(json, 'filterGraph'),
      outputPixelFormat: deliveryCropRequireJsonString(
        json,
        'outputPixelFormat',
      ),
      applied: json.containsKey('applied') && json['applied'] != null
          ? PlannedDeliveryCrop.fromJson(
              deliveryCropRequireJsonMap(json, 'applied'),
            )
          : null,
      issues: [
        for (final item in deliveryCropRequireJsonList(json, 'issues'))
          DeliveryCropIssue.fromJson(deliveryCropAsJsonMap(item, 'issues[]')),
      ],
      filterNames: [
        for (final item in deliveryCropRequireJsonList(json, 'filterNames'))
          switch (item) {
            final String value => value,
            _ => throw ArgumentError.value(
              item,
              'filterNames[]',
              'must be a string',
            ),
          },
      ],
      schemaVersion: deliveryCropRequireJsonString(json, 'schemaVersion'),
    );
  }

  /// Whether a legal even-crop window was produced. False when
  /// the caller (and preset) supplied none, or the window was
  /// illegal.
  final bool ok;

  final DeliveryCropRequest request;
  final DeliveryCropConfig config;

  /// FFmpeg `-filter_complex` graph ending in `[vout]`, or empty
  /// when [ok] is false or the preset is
  /// [DeliveryCropPreset.reportOnly].
  final String filterGraph;

  final String outputPixelFormat;
  final PlannedDeliveryCrop? applied;
  final List<DeliveryCropIssue> issues;
  final List<String> filterNames;
  final String schemaVersion;

  DeliveryCropPreset get preset => config.preset;

  bool get hasErrors =>
      issues.any((issue) => issue.severity == DeliveryCropIssueSeverity.error);

  DeliveryCropIssue? get insufficientCropIssue {
    for (final issue in issues) {
      if (issue.code == DeliveryCropIssueCode.insufficientCropSpec) {
        return issue;
      }
    }
    return null;
  }

  DeliveryCropIssue? get invalidCropIssue {
    for (final issue in issues) {
      if (issue.code == DeliveryCropIssueCode.invalidCropSpec) {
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

  String toCanonicalJsonString() => deliveryCropEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryCropPlan &&
      other.ok == ok &&
      other.request == request &&
      other.config == config &&
      other.filterGraph == filterGraph &&
      other.outputPixelFormat == outputPixelFormat &&
      other.applied == applied &&
      deliveryCropListEquals(other.issues, issues) &&
      deliveryCropListEquals(other.filterNames, filterNames) &&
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
