/// Compiled delivery black-frame pad plan and canonical JSON.
/// Web-safe: no dart:io.
///
/// This module only plans a delivery `tpad` filter graph from a
/// caller-declared positive `stop_duration` and color (or a
/// catalogued apply-preset duration and color). It does not invent
/// a pad duration or emit `stop_mode=clone`. When [ok] is false,
/// [filterGraph] is empty: the planner never emits a bare `tpad`
/// that could be mistaken for a padded master.
/// [DeliveryBlackPadPreset.reportOnly] may be OK with an empty
/// filter graph while still echoing the declared stop_duration,
/// color, and source duration. Output size equals the source size;
/// output duration equals source + stop_duration for apply presets
/// and the source duration for a successful report_only plan
/// (frames are not changed).
library;

import 'delivery_black_pad_config.dart';
import 'delivery_black_pad_json.dart';
import 'delivery_black_pad_models.dart';

/// Resolved black-pad parameters that survived planning, including
/// the applied stop_duration, color, stop_mode=add, and the
/// output duration.
final class PlannedDeliveryBlackPad {
  factory PlannedDeliveryBlackPad({
    required int sourceWidth,
    required int sourceHeight,
    required int sourceDurationMs,
    required double stopDuration,
    required String color,
    required String stopMode,
    required int outputDurationMs,
    required bool fromPresetDefaults,
    required String tpadFilter,
  }) {
    deliveryBlackPadRequireSafePositiveInt(sourceWidth, 'sourceWidth');
    deliveryBlackPadRequireSafePositiveInt(sourceHeight, 'sourceHeight');
    deliveryBlackPadRequireSafePositiveInt(
      sourceDurationMs,
      'sourceDurationMs',
    );
    if (!deliveryBlackPadIsLegalStopDuration(stopDuration)) {
      throw ArgumentError(
        'planned delivery black pad stop_duration must be a legal '
        'finite duration > 0',
      );
    }
    deliveryBlackPadRequireNonEmptyString(color, 'color');
    if (stopMode != deliveryBlackPadStopModeAdd) {
      throw ArgumentError(
        'planned delivery black pad stop_mode must be '
        '$deliveryBlackPadStopModeAdd',
      );
    }
    deliveryBlackPadRequireSafePositiveInt(
      outputDurationMs,
      'outputDurationMs',
    );
    return PlannedDeliveryBlackPad._(
      sourceWidth: sourceWidth,
      sourceHeight: sourceHeight,
      sourceDurationMs: sourceDurationMs,
      stopDuration: stopDuration,
      color: color,
      stopMode: stopMode,
      outputDurationMs: outputDurationMs,
      fromPresetDefaults: fromPresetDefaults,
      tpadFilter: tpadFilter,
    );
  }

  const PlannedDeliveryBlackPad._({
    required this.sourceWidth,
    required this.sourceHeight,
    required this.sourceDurationMs,
    required this.stopDuration,
    required this.color,
    required this.stopMode,
    required this.outputDurationMs,
    required this.fromPresetDefaults,
    required this.tpadFilter,
  });

  factory PlannedDeliveryBlackPad.fromJson(Map<String, Object?> json) {
    return PlannedDeliveryBlackPad(
      sourceWidth: deliveryBlackPadRequireJsonInt(json, 'sourceWidth'),
      sourceHeight: deliveryBlackPadRequireJsonInt(json, 'sourceHeight'),
      sourceDurationMs: deliveryBlackPadRequireJsonInt(
        json,
        'sourceDurationMs',
      ),
      stopDuration: deliveryBlackPadRequireJsonFinite(json, 'stopDuration'),
      color: deliveryBlackPadRequireJsonString(json, 'color'),
      stopMode: deliveryBlackPadRequireJsonString(json, 'stopMode'),
      outputDurationMs: deliveryBlackPadRequireJsonInt(
        json,
        'outputDurationMs',
      ),
      fromPresetDefaults: deliveryBlackPadRequireJsonBool(
        json,
        'fromPresetDefaults',
      ),
      tpadFilter: deliveryBlackPadRequireJsonString(json, 'tpadFilter'),
    );
  }

  final int sourceWidth;
  final int sourceHeight;
  final int sourceDurationMs;

  /// Positive finite pad duration in seconds written into the plan
  /// (and, for apply presets, into the `tpad` token).
  final double stopDuration;

  /// Pad color written into the plan (and apply token).
  final String color;

  /// Always [deliveryBlackPadStopModeAdd] when applied.
  final String stopMode;

  /// Output duration in milliseconds. For apply presets this is
  /// source + stop_duration; for report_only it equals the source.
  final int outputDurationMs;

  final bool fromPresetDefaults;

  /// Locked `tpad=stop_mode=add:stop_duration=…:color=…` token.
  /// Empty when a report_only plan echoes a pad without emitting a
  /// graph. Never a bare `tpad`, never includes graph labels,
  /// `format=`, `enable=`, `start_mode`, `start_duration`, or
  /// `clone`.
  final String tpadFilter;

  Map<String, Object?> toJson() => <String, Object?>{
    'color': color,
    'fromPresetDefaults': fromPresetDefaults,
    'outputDurationMs': outputDurationMs,
    'sourceDurationMs': sourceDurationMs,
    'sourceHeight': sourceHeight,
    'sourceWidth': sourceWidth,
    'stopDuration': stopDuration,
    'stopMode': stopMode,
    'tpadFilter': tpadFilter,
  };

  String toCanonicalJsonString() =>
      deliveryBlackPadEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlannedDeliveryBlackPad &&
      other.sourceWidth == sourceWidth &&
      other.sourceHeight == sourceHeight &&
      other.sourceDurationMs == sourceDurationMs &&
      other.stopDuration == stopDuration &&
      other.color == color &&
      other.stopMode == stopMode &&
      other.outputDurationMs == outputDurationMs &&
      other.fromPresetDefaults == fromPresetDefaults &&
      other.tpadFilter == tpadFilter;

  @override
  int get hashCode => Object.hash(
    sourceWidth,
    sourceHeight,
    sourceDurationMs,
    stopDuration,
    color,
    stopMode,
    outputDurationMs,
    fromPresetDefaults,
    tpadFilter,
  );
}

/// Deterministic delivery black-frame pad plan.
///
/// When [ok] is false, [filterGraph] is empty. When the preset is
/// [DeliveryBlackPadPreset.reportOnly] and a legal positive pad
/// resolved, [ok] is true with an empty [filterGraph] so callers
/// can inspect the declared stop_duration / color and source
/// duration without applying tpad. This plan never contains an
/// invented pad duration, a bare `tpad` identity graph, or
/// `stop_mode=clone`.
final class DeliveryBlackPadPlan {
  factory DeliveryBlackPadPlan({
    required bool ok,
    required DeliveryBlackPadRequest request,
    required DeliveryBlackPadConfig config,
    required String filterGraph,
    required String outputPixelFormat,
    required PlannedDeliveryBlackPad? applied,
    required List<DeliveryBlackPadIssue> issues,
    required List<String> filterNames,
    String schemaVersion = deliveryBlackPadSchemaVersion,
  }) {
    deliveryBlackPadRequireNonEmptyString(
      outputPixelFormat,
      'outputPixelFormat',
    );
    deliveryBlackPadRequireNonEmptyString(schemaVersion, 'schemaVersion');
    final issueList = deliveryBlackPadUnmodifiableList(issues);
    final names = deliveryBlackPadUnmodifiableList(filterNames);
    if (ok) {
      if (applied == null) {
        throw ArgumentError(
          'an OK delivery black pad plan must include applied parameters',
        );
      }
      if (config.preset.emitsBlackPadGraph && filterGraph.isEmpty) {
        throw ArgumentError(
          'an OK black pad preset plan must include a filter graph',
        );
      }
      if (!config.preset.emitsBlackPadGraph && filterGraph.isNotEmpty) {
        throw ArgumentError(
          'a report_only plan must not include a filter graph',
        );
      }
      if (config.preset.emitsBlackPadGraph) {
        if (!filterGraph.contains('tpad=stop_mode=add:')) {
          throw ArgumentError(
            'an OK black pad graph must write tpad=stop_mode=add',
          );
        }
        if (filterGraph.contains('stop_mode=clone') ||
            filterGraph.contains('start_mode') ||
            filterGraph.contains('start_duration') ||
            filterGraph.contains('enable=')) {
          throw ArgumentError(
            'an OK black pad graph must not emit clone, start_*, '
            'or enable=',
          );
        }
        if (RegExp(r'(^|[,\[\]])tpad(,|\[|$)').hasMatch(filterGraph)) {
          throw ArgumentError(
            'an OK black pad graph must not emit a bare tpad',
          );
        }
      }
    } else if (filterGraph.isNotEmpty) {
      throw ArgumentError(
        'a rejected delivery black pad plan must use an empty filter graph',
      );
    }
    return DeliveryBlackPadPlan._(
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

  const DeliveryBlackPadPlan._({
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

  factory DeliveryBlackPadPlan.fromJson(Map<String, Object?> json) {
    final issuesRaw = deliveryBlackPadRequireJsonList(json, 'issues');
    final namesRaw = deliveryBlackPadRequireJsonList(json, 'filterNames');
    return DeliveryBlackPadPlan(
      ok: deliveryBlackPadRequireJsonBool(json, 'ok'),
      request: DeliveryBlackPadRequest.fromJson(
        deliveryBlackPadRequireJsonMap(json, 'request'),
      ),
      config: DeliveryBlackPadConfig.fromJson(
        deliveryBlackPadRequireJsonMap(json, 'config'),
      ),
      filterGraph: deliveryBlackPadRequireJsonString(json, 'filterGraph'),
      outputPixelFormat: deliveryBlackPadRequireJsonString(
        json,
        'outputPixelFormat',
      ),
      applied: json.containsKey('applied') && json['applied'] != null
          ? PlannedDeliveryBlackPad.fromJson(
              deliveryBlackPadRequireJsonMap(json, 'applied'),
            )
          : null,
      issues: [
        for (final item in issuesRaw)
          DeliveryBlackPadIssue.fromJson(
            deliveryBlackPadAsJsonMap(item, 'issues[]'),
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
      schemaVersion: deliveryBlackPadOptionalJsonString(
            json,
            'schemaVersion',
          ) ??
          deliveryBlackPadSchemaVersion,
    );
  }

  final bool ok;
  final DeliveryBlackPadRequest request;
  final DeliveryBlackPadConfig config;
  final String filterGraph;
  final String outputPixelFormat;
  final PlannedDeliveryBlackPad? applied;
  final List<DeliveryBlackPadIssue> issues;
  final List<String> filterNames;
  final String schemaVersion;

  DeliveryBlackPadPreset get preset => config.preset;

  DeliveryBlackPadIssue? get insufficientBlackPadIssue {
    for (final issue in issues) {
      if (issue.code == DeliveryBlackPadIssueCode.insufficientBlackPadSpec) {
        return issue;
      }
    }
    return null;
  }

  DeliveryBlackPadIssue? get invalidBlackPadIssue {
    for (final issue in issues) {
      if (issue.code == DeliveryBlackPadIssueCode.invalidBlackPadSpec) {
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
      deliveryBlackPadEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryBlackPadPlan &&
      other.ok == ok &&
      other.request == request &&
      other.config == config &&
      other.filterGraph == filterGraph &&
      other.outputPixelFormat == outputPixelFormat &&
      other.applied == applied &&
      deliveryBlackPadListEquals(other.issues, issues) &&
      deliveryBlackPadListEquals(other.filterNames, filterNames) &&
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
