/// Compiled delivery photosensitivity plan and canonical JSON.
/// Web-safe: no dart:io.
///
/// This module only plans a delivery photosensitivity filter graph
/// from caller-declared `frames` / `threshold` / `skip` values (or a
/// catalogued preset default). It does not analyze frames, invent
/// flash detection, or emit a "judged safe" conclusion. When [ok]
/// is false, [filterGraph] is empty: the planner never emits a
/// pass-through that could be mistaken for a suppressed master.
/// [DeliveryPhotosensitivityPreset.reportOnly] may be OK with an
/// empty filter graph while still echoing the clamped parameter
/// summary and source size. Output width and height always equal
/// the source size.
library;

import 'delivery_photosensitivity_config.dart';
import 'delivery_photosensitivity_json.dart';
import 'delivery_photosensitivity_models.dart';

/// Resolved photosensitivity parameters that survived planning,
/// including the output size (always equal to the source size).
final class PlannedDeliveryPhotosensitivity {
  factory PlannedDeliveryPhotosensitivity({
    required int frames,
    required double threshold,
    required int skip,
    required int sourceWidth,
    required int sourceHeight,
    required int outputWidth,
    required int outputHeight,
    required bool fromPresetDefaults,
    required bool clamped,
    required String photosensitivityFilter,
  }) {
    deliveryPhotosensitivityRequireSafePositiveInt(frames, 'frames');
    deliveryPhotosensitivityRequireSafePositiveInt(skip, 'skip');
    deliveryPhotosensitivityRequireSafePositiveInt(sourceWidth, 'sourceWidth');
    deliveryPhotosensitivityRequireSafePositiveInt(
      sourceHeight,
      'sourceHeight',
    );
    deliveryPhotosensitivityRequireSafePositiveInt(outputWidth, 'outputWidth');
    deliveryPhotosensitivityRequireSafePositiveInt(
      outputHeight,
      'outputHeight',
    );
    final canonicalThreshold = deliveryPhotosensitivityCanonicalDouble(
      threshold,
      'threshold',
    );
    deliveryPhotosensitivityRequireNonEmptyString(
      photosensitivityFilter,
      'photosensitivityFilter',
    );
    if (frames < deliveryPhotosensitivityMinFrames ||
        frames > deliveryPhotosensitivityMaxFrames) {
      throw ArgumentError.value(
        frames,
        'frames',
        'must be in $deliveryPhotosensitivityMinFrames..'
            '$deliveryPhotosensitivityMaxFrames',
      );
    }
    if (canonicalThreshold < deliveryPhotosensitivityMinThreshold ||
        canonicalThreshold > deliveryPhotosensitivityMaxThreshold.toDouble()) {
      throw ArgumentError.value(
        threshold,
        'threshold',
        'must be in $deliveryPhotosensitivityMinThreshold..'
            '$deliveryPhotosensitivityMaxThreshold',
      );
    }
    if (skip < deliveryPhotosensitivityMinSkip ||
        skip > deliveryPhotosensitivityMaxSkip) {
      throw ArgumentError.value(
        skip,
        'skip',
        'must be in $deliveryPhotosensitivityMinSkip..'
            '$deliveryPhotosensitivityMaxSkip',
      );
    }
    if (outputWidth != sourceWidth || outputHeight != sourceHeight) {
      throw ArgumentError(
        'delivery photosensitivity output size must equal the source size',
      );
    }
    return PlannedDeliveryPhotosensitivity._(
      frames: frames,
      threshold: canonicalThreshold,
      skip: skip,
      sourceWidth: sourceWidth,
      sourceHeight: sourceHeight,
      outputWidth: outputWidth,
      outputHeight: outputHeight,
      fromPresetDefaults: fromPresetDefaults,
      clamped: clamped,
      photosensitivityFilter: photosensitivityFilter,
    );
  }

  const PlannedDeliveryPhotosensitivity._({
    required this.frames,
    required this.threshold,
    required this.skip,
    required this.sourceWidth,
    required this.sourceHeight,
    required this.outputWidth,
    required this.outputHeight,
    required this.fromPresetDefaults,
    required this.clamped,
    required this.photosensitivityFilter,
  });

  factory PlannedDeliveryPhotosensitivity.fromJson(Map<String, Object?> json) {
    return PlannedDeliveryPhotosensitivity(
      frames: deliveryPhotosensitivityRequireJsonInt(json, 'frames'),
      threshold: deliveryPhotosensitivityRequireJsonFinite(json, 'threshold'),
      skip: deliveryPhotosensitivityRequireJsonInt(json, 'skip'),
      sourceWidth: deliveryPhotosensitivityRequireJsonInt(json, 'sourceWidth'),
      sourceHeight: deliveryPhotosensitivityRequireJsonInt(
        json,
        'sourceHeight',
      ),
      outputWidth: deliveryPhotosensitivityRequireJsonInt(json, 'outputWidth'),
      outputHeight: deliveryPhotosensitivityRequireJsonInt(
        json,
        'outputHeight',
      ),
      fromPresetDefaults: deliveryPhotosensitivityRequireJsonBool(
        json,
        'fromPresetDefaults',
      ),
      clamped: deliveryPhotosensitivityRequireJsonBool(json, 'clamped'),
      photosensitivityFilter: deliveryPhotosensitivityRequireJsonString(
        json,
        'photosensitivityFilter',
      ),
    );
  }

  /// Clamped analysis window, in frames.
  final int frames;

  /// Clamped detection threshold. Smaller is stricter.
  final double threshold;

  /// Clamped pixel-sample skip.
  final int skip;

  final int sourceWidth;
  final int sourceHeight;
  final int outputWidth;
  final int outputHeight;

  final bool fromPresetDefaults;

  /// True when at least one parameter was clamped into range.
  final bool clamped;

  /// Locked `photosensitivity=frames=…:threshold=…:skip=…` token.
  /// No graph labels and no `format=` suffix.
  final String photosensitivityFilter;

  Map<String, Object?> toJson() => <String, Object?>{
    'clamped': clamped,
    'frames': frames,
    'fromPresetDefaults': fromPresetDefaults,
    'outputHeight': outputHeight,
    'outputWidth': outputWidth,
    'photosensitivityFilter': photosensitivityFilter,
    'skip': skip,
    'sourceHeight': sourceHeight,
    'sourceWidth': sourceWidth,
    'threshold': threshold,
  };

  String toCanonicalJsonString() =>
      deliveryPhotosensitivityEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlannedDeliveryPhotosensitivity &&
      other.frames == frames &&
      other.threshold == threshold &&
      other.skip == skip &&
      other.sourceWidth == sourceWidth &&
      other.sourceHeight == sourceHeight &&
      other.outputWidth == outputWidth &&
      other.outputHeight == outputHeight &&
      other.fromPresetDefaults == fromPresetDefaults &&
      other.clamped == clamped &&
      other.photosensitivityFilter == photosensitivityFilter;

  @override
  int get hashCode => Object.hash(
    frames,
    threshold,
    skip,
    sourceWidth,
    sourceHeight,
    outputWidth,
    outputHeight,
    fromPresetDefaults,
    clamped,
    photosensitivityFilter,
  );
}

/// Deterministic delivery photosensitivity plan.
///
/// When [ok] is false, [filterGraph] is empty. When the preset is
/// [DeliveryPhotosensitivityPreset.reportOnly] and a legal spec
/// resolved, [ok] is true with an empty [filterGraph] so callers can
/// inspect the clamped summary without applying suppression. This
/// plan never contains invented flash-detection or "judged safe"
/// results.
final class DeliveryPhotosensitivityPlan {
  factory DeliveryPhotosensitivityPlan({
    required bool ok,
    required DeliveryPhotosensitivityRequest request,
    required DeliveryPhotosensitivityConfig config,
    required String filterGraph,
    required String outputPixelFormat,
    required PlannedDeliveryPhotosensitivity? applied,
    required List<DeliveryPhotosensitivityIssue> issues,
    required List<String> filterNames,
    String schemaVersion = deliveryPhotosensitivitySchemaVersion,
  }) {
    deliveryPhotosensitivityRequireNonEmptyString(
      outputPixelFormat,
      'outputPixelFormat',
    );
    deliveryPhotosensitivityRequireNonEmptyString(
      schemaVersion,
      'schemaVersion',
    );
    final issueList = deliveryPhotosensitivityUnmodifiableList(issues);
    final names = deliveryPhotosensitivityUnmodifiableList(filterNames);
    if (ok) {
      if (applied == null) {
        throw ArgumentError(
          'an OK delivery photosensitivity plan must include applied '
          'parameters',
        );
      }
      if (config.preset.emitsPhotosensitivityGraph && filterGraph.isEmpty) {
        throw ArgumentError(
          'an OK photosensitivity preset plan must include a filter graph',
        );
      }
      if (!config.preset.emitsPhotosensitivityGraph && filterGraph.isNotEmpty) {
        throw ArgumentError(
          'a report_only plan must not include a filter graph',
        );
      }
    } else if (filterGraph.isNotEmpty) {
      throw ArgumentError(
        'a rejected delivery photosensitivity plan must not include a '
        'filter graph',
      );
    }
    return DeliveryPhotosensitivityPlan._(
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

  const DeliveryPhotosensitivityPlan._({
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

  factory DeliveryPhotosensitivityPlan.fromJson(Map<String, Object?> json) {
    return DeliveryPhotosensitivityPlan(
      ok: deliveryPhotosensitivityRequireJsonBool(json, 'ok'),
      request: DeliveryPhotosensitivityRequest.fromJson(
        deliveryPhotosensitivityRequireJsonMap(json, 'request'),
      ),
      config: DeliveryPhotosensitivityConfig.fromJson(
        deliveryPhotosensitivityRequireJsonMap(json, 'config'),
      ),
      filterGraph: deliveryPhotosensitivityRequireJsonString(
        json,
        'filterGraph',
      ),
      outputPixelFormat: deliveryPhotosensitivityRequireJsonString(
        json,
        'outputPixelFormat',
      ),
      applied: json.containsKey('applied') && json['applied'] != null
          ? PlannedDeliveryPhotosensitivity.fromJson(
              deliveryPhotosensitivityRequireJsonMap(json, 'applied'),
            )
          : null,
      issues: [
        for (final item in deliveryPhotosensitivityRequireJsonList(
          json,
          'issues',
        ))
          DeliveryPhotosensitivityIssue.fromJson(
            deliveryPhotosensitivityAsJsonMap(item, 'issues[]'),
          ),
      ],
      filterNames: [
        for (final item in deliveryPhotosensitivityRequireJsonList(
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
      schemaVersion: deliveryPhotosensitivityRequireJsonString(
        json,
        'schemaVersion',
      ),
    );
  }

  /// Whether a legal photosensitivity spec was produced. False when
  /// the caller (and preset) supplied none.
  final bool ok;

  final DeliveryPhotosensitivityRequest request;
  final DeliveryPhotosensitivityConfig config;

  /// FFmpeg `-filter_complex` graph ending in `[vout]`, or empty when
  /// [ok] is false or the preset is
  /// [DeliveryPhotosensitivityPreset.reportOnly].
  final String filterGraph;

  final String outputPixelFormat;
  final PlannedDeliveryPhotosensitivity? applied;
  final List<DeliveryPhotosensitivityIssue> issues;
  final List<String> filterNames;
  final String schemaVersion;

  DeliveryPhotosensitivityPreset get preset => config.preset;

  bool get hasErrors => issues.any(
    (issue) => issue.severity == DeliveryPhotosensitivityIssueSeverity.error,
  );

  DeliveryPhotosensitivityIssue? get insufficientPhotosensitivityIssue {
    for (final issue in issues) {
      if (issue.code ==
          DeliveryPhotosensitivityIssueCode.insufficientPhotosensitivitySpec) {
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

  String toCanonicalJsonString() =>
      deliveryPhotosensitivityEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryPhotosensitivityPlan &&
      other.ok == ok &&
      other.request == request &&
      other.config == config &&
      other.filterGraph == filterGraph &&
      other.outputPixelFormat == outputPixelFormat &&
      other.applied == applied &&
      deliveryPhotosensitivityListEquals(other.issues, issues) &&
      deliveryPhotosensitivityListEquals(other.filterNames, filterNames) &&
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
