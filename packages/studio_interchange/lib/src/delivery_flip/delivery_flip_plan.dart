/// Compiled delivery mirror-flip plan and canonical JSON.
/// Web-safe: no dart:io.
///
/// This module only plans a delivery mirror flip for a caller-declared
/// flip enum (or a catalogued preset default). It does not invent
/// selfie-mirror detection or read EXIF / orientation mirror flags.
/// When [ok] is false, [filterGraph] is empty: the planner never
/// emits a pass-through that could be mistaken for a flipped master.
/// [DeliveryFlipPreset.reportOnly] may be OK with an empty filter
/// graph while still echoing the clamped flip summary. Output width
/// and height always equal the source size (flip never swaps
/// dimensions).
library;

import 'delivery_flip_config.dart';
import 'delivery_flip_json.dart';
import 'delivery_flip_models.dart';

/// Resolved flip that survived planning, including the output size
/// (always equal to the source size).
final class PlannedDeliveryFlip {
  factory PlannedDeliveryFlip({
    required DeliveryFlipKind kind,
    required bool hflip,
    required bool vflip,
    required int sourceWidth,
    required int sourceHeight,
    required int outputWidth,
    required int outputHeight,
    required bool swapsDimensions,
    required bool fromPresetDefaults,
    required String flipFilter,
  }) {
    deliveryFlipRequireSafePositiveInt(sourceWidth, 'sourceWidth');
    deliveryFlipRequireSafePositiveInt(sourceHeight, 'sourceHeight');
    deliveryFlipRequireSafePositiveInt(outputWidth, 'outputWidth');
    deliveryFlipRequireSafePositiveInt(outputHeight, 'outputHeight');
    deliveryFlipRequireNonEmptyString(flipFilter, 'flipFilter');
    if (!hflip && !vflip) {
      throw ArgumentError('planned flip must apply hflip and/or vflip');
    }
    if (swapsDimensions) {
      throw ArgumentError('delivery flip must not swap width and height');
    }
    if (outputWidth != sourceWidth || outputHeight != sourceHeight) {
      throw ArgumentError(
        'delivery flip output size must equal the source size',
      );
    }
    return PlannedDeliveryFlip._(
      kind: kind,
      hflip: hflip,
      vflip: vflip,
      sourceWidth: sourceWidth,
      sourceHeight: sourceHeight,
      outputWidth: outputWidth,
      outputHeight: outputHeight,
      swapsDimensions: swapsDimensions,
      fromPresetDefaults: fromPresetDefaults,
      flipFilter: flipFilter,
    );
  }

  const PlannedDeliveryFlip._({
    required this.kind,
    required this.hflip,
    required this.vflip,
    required this.sourceWidth,
    required this.sourceHeight,
    required this.outputWidth,
    required this.outputHeight,
    required this.swapsDimensions,
    required this.fromPresetDefaults,
    required this.flipFilter,
  });

  factory PlannedDeliveryFlip.fromJson(Map<String, Object?> json) {
    return PlannedDeliveryFlip(
      kind: DeliveryFlipKind.fromId(
        deliveryFlipRequireJsonString(json, 'kind'),
      ),
      hflip: deliveryFlipRequireJsonBool(json, 'hflip'),
      vflip: deliveryFlipRequireJsonBool(json, 'vflip'),
      sourceWidth: deliveryFlipRequireJsonInt(json, 'sourceWidth'),
      sourceHeight: deliveryFlipRequireJsonInt(json, 'sourceHeight'),
      outputWidth: deliveryFlipRequireJsonInt(json, 'outputWidth'),
      outputHeight: deliveryFlipRequireJsonInt(json, 'outputHeight'),
      swapsDimensions: deliveryFlipRequireJsonBool(json, 'swapsDimensions'),
      fromPresetDefaults: deliveryFlipRequireJsonBool(
        json,
        'fromPresetDefaults',
      ),
      flipFilter: deliveryFlipRequireJsonString(json, 'flipFilter'),
    );
  }

  final DeliveryFlipKind kind;

  /// Whether the planned transform includes `hflip`.
  final bool hflip;

  /// Whether the planned transform includes `vflip`.
  final bool vflip;

  final int sourceWidth;
  final int sourceHeight;
  final int outputWidth;
  final int outputHeight;

  /// Always false: flip never swaps width and height.
  final bool swapsDimensions;

  final bool fromPresetDefaults;

  /// Locked flip tokens joined by commas (`hflip`, `vflip`, or
  /// `hflip,vflip`). No graph labels and no `format=` suffix.
  final String flipFilter;

  Map<String, Object?> toJson() => <String, Object?>{
    'flipFilter': flipFilter,
    'fromPresetDefaults': fromPresetDefaults,
    'hflip': hflip,
    'kind': kind.toJson(),
    'outputHeight': outputHeight,
    'outputWidth': outputWidth,
    'sourceHeight': sourceHeight,
    'sourceWidth': sourceWidth,
    'swapsDimensions': swapsDimensions,
    'vflip': vflip,
  };

  String toCanonicalJsonString() => deliveryFlipEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlannedDeliveryFlip &&
      other.kind == kind &&
      other.hflip == hflip &&
      other.vflip == vflip &&
      other.sourceWidth == sourceWidth &&
      other.sourceHeight == sourceHeight &&
      other.outputWidth == outputWidth &&
      other.outputHeight == outputHeight &&
      other.swapsDimensions == swapsDimensions &&
      other.fromPresetDefaults == fromPresetDefaults &&
      other.flipFilter == flipFilter;

  @override
  int get hashCode => Object.hash(
    kind,
    hflip,
    vflip,
    sourceWidth,
    sourceHeight,
    outputWidth,
    outputHeight,
    swapsDimensions,
    fromPresetDefaults,
    flipFilter,
  );
}

/// Deterministic delivery mirror-flip plan.
///
/// When [ok] is false, [filterGraph] is empty. When the preset is
/// [DeliveryFlipPreset.reportOnly] and a legal flip resolved, [ok]
/// is true with an empty [filterGraph] so callers can inspect the
/// clamped summary without applying a flip. This plan never contains
/// invented EXIF or auto-detect results.
final class DeliveryFlipPlan {
  factory DeliveryFlipPlan({
    required bool ok,
    required DeliveryFlipRequest request,
    required DeliveryFlipConfig config,
    required String filterGraph,
    required String outputPixelFormat,
    required PlannedDeliveryFlip? appliedFlip,
    required List<DeliveryFlipIssue> issues,
    required List<String> filterNames,
    String schemaVersion = deliveryFlipSchemaVersion,
  }) {
    deliveryFlipRequireNonEmptyString(outputPixelFormat, 'outputPixelFormat');
    deliveryFlipRequireNonEmptyString(schemaVersion, 'schemaVersion');
    final issueList = deliveryFlipUnmodifiableList(issues);
    final names = deliveryFlipUnmodifiableList(filterNames);
    if (ok) {
      if (appliedFlip == null) {
        throw ArgumentError(
          'an OK delivery flip plan must include applied flip geometry',
        );
      }
      if (config.preset.emitsFlipGraph && filterGraph.isEmpty) {
        throw ArgumentError(
          'an OK flip preset plan must include a filter graph',
        );
      }
      if (!config.preset.emitsFlipGraph && filterGraph.isNotEmpty) {
        throw ArgumentError(
          'a report_only plan must not include a filter graph',
        );
      }
    } else if (filterGraph.isNotEmpty) {
      throw ArgumentError(
        'a rejected delivery flip plan must not include a filter graph',
      );
    }
    return DeliveryFlipPlan._(
      ok: ok,
      request: request,
      config: config,
      filterGraph: filterGraph,
      outputPixelFormat: outputPixelFormat,
      appliedFlip: appliedFlip,
      issues: issueList,
      filterNames: names,
      schemaVersion: schemaVersion,
    );
  }

  const DeliveryFlipPlan._({
    required this.ok,
    required this.request,
    required this.config,
    required this.filterGraph,
    required this.outputPixelFormat,
    required this.appliedFlip,
    required this.issues,
    required this.filterNames,
    required this.schemaVersion,
  });

  factory DeliveryFlipPlan.fromJson(Map<String, Object?> json) {
    return DeliveryFlipPlan(
      ok: deliveryFlipRequireJsonBool(json, 'ok'),
      request: DeliveryFlipRequest.fromJson(
        deliveryFlipRequireJsonMap(json, 'request'),
      ),
      config: DeliveryFlipConfig.fromJson(
        deliveryFlipRequireJsonMap(json, 'config'),
      ),
      filterGraph: deliveryFlipRequireJsonString(json, 'filterGraph'),
      outputPixelFormat: deliveryFlipRequireJsonString(
        json,
        'outputPixelFormat',
      ),
      appliedFlip:
          json.containsKey('appliedFlip') && json['appliedFlip'] != null
          ? PlannedDeliveryFlip.fromJson(
              deliveryFlipRequireJsonMap(json, 'appliedFlip'),
            )
          : null,
      issues: [
        for (final item in deliveryFlipRequireJsonList(json, 'issues'))
          DeliveryFlipIssue.fromJson(deliveryFlipAsJsonMap(item, 'issues[]')),
      ],
      filterNames: [
        for (final item in deliveryFlipRequireJsonList(json, 'filterNames'))
          switch (item) {
            final String value => value,
            _ => throw ArgumentError.value(
              item,
              'filterNames[]',
              'must be a string',
            ),
          },
      ],
      schemaVersion: deliveryFlipRequireJsonString(json, 'schemaVersion'),
    );
  }

  /// Whether a legal flip spec was produced. False when the caller
  /// (and preset) supplied none.
  final bool ok;

  final DeliveryFlipRequest request;
  final DeliveryFlipConfig config;

  /// FFmpeg `-filter_complex` graph ending in `[vout]`, or empty when
  /// [ok] is false or the preset is [DeliveryFlipPreset.reportOnly].
  final String filterGraph;

  final String outputPixelFormat;
  final PlannedDeliveryFlip? appliedFlip;
  final List<DeliveryFlipIssue> issues;
  final List<String> filterNames;
  final String schemaVersion;

  DeliveryFlipPreset get preset => config.preset;

  bool get hasErrors =>
      issues.any((issue) => issue.severity == DeliveryFlipIssueSeverity.error);

  DeliveryFlipIssue? get insufficientFlipIssue {
    for (final issue in issues) {
      if (issue.code == DeliveryFlipIssueCode.insufficientFlipSpec) {
        return issue;
      }
    }
    return null;
  }

  Map<String, Object?> toJson() => <String, Object?>{
    if (appliedFlip != null) 'appliedFlip': appliedFlip!.toJson(),
    'config': config.toJson(),
    'filterGraph': filterGraph,
    'filterNames': filterNames,
    'issues': [for (final issue in issues) issue.toJson()],
    'ok': ok,
    'outputPixelFormat': outputPixelFormat,
    'request': request.toJson(),
    'schemaVersion': schemaVersion,
  };

  String toCanonicalJsonString() => deliveryFlipEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryFlipPlan &&
      other.ok == ok &&
      other.request == request &&
      other.config == config &&
      other.filterGraph == filterGraph &&
      other.outputPixelFormat == outputPixelFormat &&
      other.appliedFlip == appliedFlip &&
      deliveryFlipListEquals(other.issues, issues) &&
      deliveryFlipListEquals(other.filterNames, filterNames) &&
      other.schemaVersion == schemaVersion;

  @override
  int get hashCode => Object.hash(
    ok,
    request,
    config,
    filterGraph,
    outputPixelFormat,
    appliedFlip,
    Object.hashAll(issues),
    Object.hashAll(filterNames),
    schemaVersion,
  );
}
