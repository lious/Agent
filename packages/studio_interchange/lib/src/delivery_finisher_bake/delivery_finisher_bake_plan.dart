/// Compiled delivery finisher bake plan and canonical JSON.
/// Web-safe: no dart:io.
///
/// This module only plans a bake filter graph by stitching locked
/// short graphs from already-landed delivery planners. It does not
/// invent crop/tpad semantics or emit `stop_mode=clone`. When [ok]
/// is false, [filterGraph] is empty: the planner never pretends the
/// source was baked. [DeliveryFinisherBakePreset.reportOnly] may be
/// OK with an empty filter graph while still echoing the declared
/// segment list and source geometry.
library;

import 'delivery_finisher_bake_config.dart';
import 'delivery_finisher_bake_json.dart';
import 'delivery_finisher_bake_models.dart';

/// One applied bake segment: the delivery preset id, its domain
/// kind, the child planner's locked short graph, and the extracted
/// core filter used for stitching.
final class PlannedDeliveryFinisherBakeSegment {
  factory PlannedDeliveryFinisherBakeSegment({
    required String segmentId,
    required DeliveryFinisherBakeSegmentKind kind,
    required String childFilterGraph,
    required String coreFilter,
    required int inputWidth,
    required int inputHeight,
    required int outputWidth,
    required int outputHeight,
    required int outputDurationMs,
    required List<String> filterNames,
  }) {
    deliveryFinisherBakeRequireNonEmptyString(segmentId, 'segmentId');
    if (kind == DeliveryFinisherBakeSegmentKind.skip) {
      throw ArgumentError('planned bake segment kind must not be skip');
    }
    deliveryFinisherBakeRequireNonEmptyString(
      childFilterGraph,
      'childFilterGraph',
    );
    deliveryFinisherBakeRequireNonEmptyString(coreFilter, 'coreFilter');
    deliveryFinisherBakeRequireSafePositiveInt(inputWidth, 'inputWidth');
    deliveryFinisherBakeRequireSafePositiveInt(inputHeight, 'inputHeight');
    deliveryFinisherBakeRequireSafePositiveInt(outputWidth, 'outputWidth');
    deliveryFinisherBakeRequireSafePositiveInt(outputHeight, 'outputHeight');
    deliveryFinisherBakeRequireSafePositiveInt(
      outputDurationMs,
      'outputDurationMs',
    );
    return PlannedDeliveryFinisherBakeSegment._(
      segmentId: segmentId,
      kind: kind,
      childFilterGraph: childFilterGraph,
      coreFilter: coreFilter,
      inputWidth: inputWidth,
      inputHeight: inputHeight,
      outputWidth: outputWidth,
      outputHeight: outputHeight,
      outputDurationMs: outputDurationMs,
      filterNames: deliveryFinisherBakeUnmodifiableList(filterNames),
    );
  }

  const PlannedDeliveryFinisherBakeSegment._({
    required this.segmentId,
    required this.kind,
    required this.childFilterGraph,
    required this.coreFilter,
    required this.inputWidth,
    required this.inputHeight,
    required this.outputWidth,
    required this.outputHeight,
    required this.outputDurationMs,
    required this.filterNames,
  });

  factory PlannedDeliveryFinisherBakeSegment.fromJson(
    Map<String, Object?> json,
  ) {
    final namesRaw = deliveryFinisherBakeRequireJsonList(json, 'filterNames');
    final kindId = deliveryFinisherBakeRequireJsonString(json, 'kind');
    DeliveryFinisherBakeSegmentKind? kind;
    for (final value in DeliveryFinisherBakeSegmentKind.values) {
      if (value.name == kindId) {
        kind = value;
        break;
      }
    }
    if (kind == null) {
      throw ArgumentError.value(kindId, 'kind', 'unknown bake segment kind');
    }
    return PlannedDeliveryFinisherBakeSegment(
      segmentId: deliveryFinisherBakeRequireJsonString(json, 'segmentId'),
      kind: kind,
      childFilterGraph: deliveryFinisherBakeRequireJsonString(
        json,
        'childFilterGraph',
      ),
      coreFilter: deliveryFinisherBakeRequireJsonString(json, 'coreFilter'),
      inputWidth: deliveryFinisherBakeRequireJsonInt(json, 'inputWidth'),
      inputHeight: deliveryFinisherBakeRequireJsonInt(json, 'inputHeight'),
      outputWidth: deliveryFinisherBakeRequireJsonInt(json, 'outputWidth'),
      outputHeight: deliveryFinisherBakeRequireJsonInt(json, 'outputHeight'),
      outputDurationMs: deliveryFinisherBakeRequireJsonInt(
        json,
        'outputDurationMs',
      ),
      filterNames: [
        for (final item in namesRaw)
          item is String
              ? item
              : (throw ArgumentError.value(
                  item,
                  'filterNames[]',
                  'must be a string',
                )),
      ],
    );
  }

  final String segmentId;
  final DeliveryFinisherBakeSegmentKind kind;
  final String childFilterGraph;
  final String coreFilter;
  final int inputWidth;
  final int inputHeight;
  final int outputWidth;
  final int outputHeight;
  final int outputDurationMs;
  final List<String> filterNames;

  Map<String, Object?> toJson() => <String, Object?>{
    'childFilterGraph': childFilterGraph,
    'coreFilter': coreFilter,
    'filterNames': filterNames,
    'inputHeight': inputHeight,
    'inputWidth': inputWidth,
    'kind': kind.name,
    'outputDurationMs': outputDurationMs,
    'outputHeight': outputHeight,
    'outputWidth': outputWidth,
    'segmentId': segmentId,
  };

  String toCanonicalJsonString() =>
      deliveryFinisherBakeEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlannedDeliveryFinisherBakeSegment &&
      other.segmentId == segmentId &&
      other.kind == kind &&
      other.childFilterGraph == childFilterGraph &&
      other.coreFilter == coreFilter &&
      other.inputWidth == inputWidth &&
      other.inputHeight == inputHeight &&
      other.outputWidth == outputWidth &&
      other.outputHeight == outputHeight &&
      other.outputDurationMs == outputDurationMs &&
      deliveryFinisherBakeListEquals(other.filterNames, filterNames);

  @override
  int get hashCode => Object.hash(
    segmentId,
    kind,
    childFilterGraph,
    coreFilter,
    inputWidth,
    inputHeight,
    outputWidth,
    outputHeight,
    outputDurationMs,
    Object.hashAll(filterNames),
  );
}

/// Resolved bake parameters that survived planning, including the
/// ordered applied segments and the final output size / duration.
final class PlannedDeliveryFinisherBake {
  factory PlannedDeliveryFinisherBake({
    required int sourceWidth,
    required int sourceHeight,
    required int sourceDurationMs,
    required List<String> segmentIds,
    required List<PlannedDeliveryFinisherBakeSegment> segments,
    required int outputWidth,
    required int outputHeight,
    required int outputDurationMs,
    required bool fromPresetDefaults,
  }) {
    deliveryFinisherBakeRequireSafePositiveInt(sourceWidth, 'sourceWidth');
    deliveryFinisherBakeRequireSafePositiveInt(sourceHeight, 'sourceHeight');
    deliveryFinisherBakeRequireSafePositiveInt(
      sourceDurationMs,
      'sourceDurationMs',
    );
    if (segments.isEmpty) {
      throw ArgumentError('planned bake must include at least one segment');
    }
    deliveryFinisherBakeRequireSafePositiveInt(outputWidth, 'outputWidth');
    deliveryFinisherBakeRequireSafePositiveInt(outputHeight, 'outputHeight');
    deliveryFinisherBakeRequireSafePositiveInt(
      outputDurationMs,
      'outputDurationMs',
    );
    return PlannedDeliveryFinisherBake._(
      sourceWidth: sourceWidth,
      sourceHeight: sourceHeight,
      sourceDurationMs: sourceDurationMs,
      segmentIds: deliveryFinisherBakeUnmodifiableList(segmentIds),
      segments: deliveryFinisherBakeUnmodifiableList(segments),
      outputWidth: outputWidth,
      outputHeight: outputHeight,
      outputDurationMs: outputDurationMs,
      fromPresetDefaults: fromPresetDefaults,
    );
  }

  const PlannedDeliveryFinisherBake._({
    required this.sourceWidth,
    required this.sourceHeight,
    required this.sourceDurationMs,
    required this.segmentIds,
    required this.segments,
    required this.outputWidth,
    required this.outputHeight,
    required this.outputDurationMs,
    required this.fromPresetDefaults,
  });

  factory PlannedDeliveryFinisherBake.fromJson(Map<String, Object?> json) {
    final segmentIdsRaw = deliveryFinisherBakeRequireJsonList(
      json,
      'segmentIds',
    );
    final segmentsRaw = deliveryFinisherBakeRequireJsonList(json, 'segments');
    return PlannedDeliveryFinisherBake(
      sourceWidth: deliveryFinisherBakeRequireJsonInt(json, 'sourceWidth'),
      sourceHeight: deliveryFinisherBakeRequireJsonInt(json, 'sourceHeight'),
      sourceDurationMs: deliveryFinisherBakeRequireJsonInt(
        json,
        'sourceDurationMs',
      ),
      segmentIds: [
        for (final item in segmentIdsRaw)
          item is String
              ? item
              : (throw ArgumentError.value(
                  item,
                  'segmentIds[]',
                  'must be a string',
                )),
      ],
      segments: [
        for (final item in segmentsRaw)
          PlannedDeliveryFinisherBakeSegment.fromJson(
            deliveryFinisherBakeAsJsonMap(item, 'segments[]'),
          ),
      ],
      outputWidth: deliveryFinisherBakeRequireJsonInt(json, 'outputWidth'),
      outputHeight: deliveryFinisherBakeRequireJsonInt(json, 'outputHeight'),
      outputDurationMs: deliveryFinisherBakeRequireJsonInt(
        json,
        'outputDurationMs',
      ),
      fromPresetDefaults: deliveryFinisherBakeRequireJsonBool(
        json,
        'fromPresetDefaults',
      ),
    );
  }

  final int sourceWidth;
  final int sourceHeight;
  final int sourceDurationMs;
  final List<String> segmentIds;
  final List<PlannedDeliveryFinisherBakeSegment> segments;
  final int outputWidth;
  final int outputHeight;
  final int outputDurationMs;
  final bool fromPresetDefaults;

  Map<String, Object?> toJson() => <String, Object?>{
    'fromPresetDefaults': fromPresetDefaults,
    'outputDurationMs': outputDurationMs,
    'outputHeight': outputHeight,
    'outputWidth': outputWidth,
    'segmentIds': segmentIds,
    'segments': [for (final segment in segments) segment.toJson()],
    'sourceDurationMs': sourceDurationMs,
    'sourceHeight': sourceHeight,
    'sourceWidth': sourceWidth,
  };

  String toCanonicalJsonString() =>
      deliveryFinisherBakeEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlannedDeliveryFinisherBake &&
      other.sourceWidth == sourceWidth &&
      other.sourceHeight == sourceHeight &&
      other.sourceDurationMs == sourceDurationMs &&
      deliveryFinisherBakeListEquals(other.segmentIds, segmentIds) &&
      deliveryFinisherBakeListEquals(other.segments, segments) &&
      other.outputWidth == outputWidth &&
      other.outputHeight == outputHeight &&
      other.outputDurationMs == outputDurationMs &&
      other.fromPresetDefaults == fromPresetDefaults;

  @override
  int get hashCode => Object.hash(
    sourceWidth,
    sourceHeight,
    sourceDurationMs,
    Object.hashAll(segmentIds),
    Object.hashAll(segments),
    outputWidth,
    outputHeight,
    outputDurationMs,
    fromPresetDefaults,
  );
}

/// Deterministic delivery finisher bake plan.
///
/// When [ok] is false, [filterGraph] is empty. When the preset is
/// [DeliveryFinisherBakePreset.reportOnly] and the request is
/// well-formed, [ok] may be true with an empty [filterGraph] so
/// callers can inspect the declared segment list without applying
/// a bake. This plan never contains hand-written crop/tpad
/// semantics or `stop_mode=clone`.
final class DeliveryFinisherBakePlan {
  factory DeliveryFinisherBakePlan({
    required bool ok,
    required DeliveryFinisherBakeRequest request,
    required DeliveryFinisherBakeConfig config,
    required String filterGraph,
    required String outputPixelFormat,
    required PlannedDeliveryFinisherBake? applied,
    required List<DeliveryFinisherBakeIssue> issues,
    required List<String> filterNames,
    String schemaVersion = deliveryFinisherBakeSchemaVersion,
  }) {
    deliveryFinisherBakeRequireNonEmptyString(
      outputPixelFormat,
      'outputPixelFormat',
    );
    deliveryFinisherBakeRequireNonEmptyString(schemaVersion, 'schemaVersion');
    final issueList = deliveryFinisherBakeUnmodifiableList(issues);
    final names = deliveryFinisherBakeUnmodifiableList(filterNames);
    if (ok) {
      if (config.preset.emitsBakeGraph) {
        if (applied == null) {
          throw ArgumentError(
            'an OK delivery finisher bake plan must include applied '
            'parameters',
          );
        }
        if (filterGraph.isEmpty) {
          throw ArgumentError(
            'an OK bake preset plan must include a filter graph',
          );
        }
        if (!filterGraph.contains('[vout]')) {
          throw ArgumentError(
            'an OK bake graph must end at [vout]',
          );
        }
        if (filterGraph.contains('stop_mode=clone')) {
          throw ArgumentError(
            'an OK bake graph must not emit stop_mode=clone',
          );
        }
      } else {
        if (filterGraph.isNotEmpty) {
          throw ArgumentError(
            'a report_only bake plan must not include a filter graph',
          );
        }
      }
    } else if (filterGraph.isNotEmpty) {
      throw ArgumentError(
        'a rejected delivery finisher bake plan must use an empty '
        'filter graph',
      );
    }
    return DeliveryFinisherBakePlan._(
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

  const DeliveryFinisherBakePlan._({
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

  factory DeliveryFinisherBakePlan.fromJson(Map<String, Object?> json) {
    final issuesRaw = deliveryFinisherBakeRequireJsonList(json, 'issues');
    final namesRaw = deliveryFinisherBakeRequireJsonList(json, 'filterNames');
    return DeliveryFinisherBakePlan(
      ok: deliveryFinisherBakeRequireJsonBool(json, 'ok'),
      request: DeliveryFinisherBakeRequest.fromJson(
        deliveryFinisherBakeRequireJsonMap(json, 'request'),
      ),
      config: DeliveryFinisherBakeConfig.fromJson(
        deliveryFinisherBakeRequireJsonMap(json, 'config'),
      ),
      filterGraph: deliveryFinisherBakeRequireJsonString(json, 'filterGraph'),
      outputPixelFormat: deliveryFinisherBakeRequireJsonString(
        json,
        'outputPixelFormat',
      ),
      applied: json.containsKey('applied') && json['applied'] != null
          ? PlannedDeliveryFinisherBake.fromJson(
              deliveryFinisherBakeRequireJsonMap(json, 'applied'),
            )
          : null,
      issues: [
        for (final item in issuesRaw)
          DeliveryFinisherBakeIssue.fromJson(
            deliveryFinisherBakeAsJsonMap(item, 'issues[]'),
          ),
      ],
      filterNames: [
        for (final item in namesRaw)
          item is String
              ? item
              : (throw ArgumentError.value(
                  item,
                  'filterNames[]',
                  'must be a string',
                )),
      ],
      schemaVersion: deliveryFinisherBakeOptionalJsonString(
            json,
            'schemaVersion',
          ) ??
          deliveryFinisherBakeSchemaVersion,
    );
  }

  final bool ok;
  final DeliveryFinisherBakeRequest request;
  final DeliveryFinisherBakeConfig config;
  final String filterGraph;
  final String outputPixelFormat;
  final PlannedDeliveryFinisherBake? applied;
  final List<DeliveryFinisherBakeIssue> issues;
  final List<String> filterNames;
  final String schemaVersion;

  DeliveryFinisherBakePreset get preset => config.preset;

  DeliveryFinisherBakeIssue? get insufficientBakeIssue {
    for (final issue in issues) {
      if (issue.code == DeliveryFinisherBakeIssueCode.insufficientBakeSpec) {
        return issue;
      }
    }
    return null;
  }

  DeliveryFinisherBakeIssue? get invalidBakeIssue {
    for (final issue in issues) {
      if (issue.code == DeliveryFinisherBakeIssueCode.invalidBakeSpec) {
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
      deliveryFinisherBakeEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryFinisherBakePlan &&
      other.ok == ok &&
      other.request == request &&
      other.config == config &&
      other.filterGraph == filterGraph &&
      other.outputPixelFormat == outputPixelFormat &&
      other.applied == applied &&
      deliveryFinisherBakeListEquals(other.issues, issues) &&
      deliveryFinisherBakeListEquals(other.filterNames, filterNames) &&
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
