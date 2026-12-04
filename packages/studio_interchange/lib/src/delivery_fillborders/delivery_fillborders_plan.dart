/// Compiled delivery fillborders plan and canonical JSON.
/// Web-safe: no dart:io.
///
/// This module only plans a delivery `fillborders` filter graph
/// from caller-declared border widths (or a catalogued fixture).
/// It does not analyze frames or invent dirty-edge / overscan
/// detection. When [ok] is false, [filterGraph] is empty: the
/// planner never emits a bare `fillborders` that could be
/// mistaken for a filled master. [DeliveryFillbordersPreset.reportOnly]
/// may be OK with an empty filter graph while still echoing the
/// legal four sides and source size. Output width and height
/// always equal the source size.
library;

import 'delivery_fillborders_config.dart';
import 'delivery_fillborders_json.dart';
import 'delivery_fillborders_models.dart';

/// Resolved fillborders parameters that survived planning,
/// including the applied four sides, the resolved mode (when
/// known), and the output size (always equal to the source size).
final class PlannedDeliveryFillborders {
  factory PlannedDeliveryFillborders({
    required DeliveryFillbordersSides sides,
    required int sourceWidth,
    required int sourceHeight,
    required int outputWidth,
    required int outputHeight,
    required bool fromPresetDefaults,
    DeliveryFillbordersMode? mode,
    String? color,
    required String fillbordersFilter,
  }) {
    deliveryFillbordersRequireSafePositiveInt(sourceWidth, 'sourceWidth');
    deliveryFillbordersRequireSafePositiveInt(sourceHeight, 'sourceHeight');
    deliveryFillbordersRequireSafePositiveInt(outputWidth, 'outputWidth');
    deliveryFillbordersRequireSafePositiveInt(outputHeight, 'outputHeight');
    if (outputWidth != sourceWidth || outputHeight != sourceHeight) {
      throw ArgumentError(
        'delivery fillborders output size must equal the source size',
      );
    }
    if (color != null) {
      deliveryFillbordersRequireNonEmptyString(color, 'color');
    }
    return PlannedDeliveryFillborders._(
      sides: sides,
      sourceWidth: sourceWidth,
      sourceHeight: sourceHeight,
      outputWidth: outputWidth,
      outputHeight: outputHeight,
      fromPresetDefaults: fromPresetDefaults,
      mode: mode,
      color: color,
      fillbordersFilter: fillbordersFilter,
    );
  }

  const PlannedDeliveryFillborders._({
    required this.sides,
    required this.sourceWidth,
    required this.sourceHeight,
    required this.outputWidth,
    required this.outputHeight,
    required this.fromPresetDefaults,
    required this.mode,
    required this.color,
    required this.fillbordersFilter,
  });

  factory PlannedDeliveryFillborders.fromJson(Map<String, Object?> json) {
    final modeJson = deliveryFillbordersOptionalJsonString(json, 'mode');
    return PlannedDeliveryFillborders(
      sides: DeliveryFillbordersSides.fromJson(
        deliveryFillbordersRequireJsonMap(json, 'sides'),
      ),
      sourceWidth: deliveryFillbordersRequireJsonInt(json, 'sourceWidth'),
      sourceHeight: deliveryFillbordersRequireJsonInt(json, 'sourceHeight'),
      outputWidth: deliveryFillbordersRequireJsonInt(json, 'outputWidth'),
      outputHeight: deliveryFillbordersRequireJsonInt(json, 'outputHeight'),
      fromPresetDefaults: deliveryFillbordersRequireJsonBool(
        json,
        'fromPresetDefaults',
      ),
      mode: modeJson == null ? null : DeliveryFillbordersMode.fromId(modeJson),
      color: deliveryFillbordersOptionalJsonString(json, 'color'),
      fillbordersFilter: deliveryFillbordersRequireJsonString(
        json,
        'fillbordersFilter',
      ),
    );
  }

  /// Legal four sides written into the plan (and, for apply
  /// presets, into the `fillborders` token).
  final DeliveryFillbordersSides sides;

  final int sourceWidth;
  final int sourceHeight;
  final int outputWidth;
  final int outputHeight;

  final bool fromPresetDefaults;

  /// Resolved fill mode, or `null` when [DeliveryFillbordersPreset.reportOnly] did not
  /// receive an explicit mode and does not invent one.
  final DeliveryFillbordersMode? mode;

  /// Explicit `color` written for fixed mode, otherwise `null`.
  final String? color;

  /// Locked `fillborders=left=…:right=…:top=…:bottom=…:mode=…`
  /// token, with `:color=black` when [mode] is fixed. Empty when
  /// a report_only plan echoes sides without a resolved mode.
  /// Never includes graph labels, `format=`, or `enable=`.
  final String fillbordersFilter;

  int get left => sides.left;
  int get right => sides.right;
  int get top => sides.top;
  int get bottom => sides.bottom;

  Map<String, Object?> toJson() => <String, Object?>{
    if (color != null) 'color': color,
    'fillbordersFilter': fillbordersFilter,
    'fromPresetDefaults': fromPresetDefaults,
    if (mode != null) 'mode': mode!.toJson(),
    'outputHeight': outputHeight,
    'outputWidth': outputWidth,
    'sides': sides.toJson(),
    'sourceHeight': sourceHeight,
    'sourceWidth': sourceWidth,
  };

  String toCanonicalJsonString() =>
      deliveryFillbordersEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlannedDeliveryFillborders &&
      other.sides == sides &&
      other.sourceWidth == sourceWidth &&
      other.sourceHeight == sourceHeight &&
      other.outputWidth == outputWidth &&
      other.outputHeight == outputHeight &&
      other.fromPresetDefaults == fromPresetDefaults &&
      other.mode == mode &&
      other.color == color &&
      other.fillbordersFilter == fillbordersFilter;

  @override
  int get hashCode => Object.hash(
    sides,
    sourceWidth,
    sourceHeight,
    outputWidth,
    outputHeight,
    fromPresetDefaults,
    mode,
    color,
    fillbordersFilter,
  );
}

/// Deterministic delivery fillborders plan.
///
/// When [ok] is false, [filterGraph] is empty. When the preset is
/// [DeliveryFillbordersPreset.reportOnly] and a legal border
/// resolved, [ok] is true with an empty [filterGraph] so callers
/// can inspect the four sides and frame size without applying
/// fillborders. This plan never contains invented dirty-edge
/// detection results or a bare `fillborders` identity graph.
final class DeliveryFillbordersPlan {
  factory DeliveryFillbordersPlan({
    required bool ok,
    required DeliveryFillbordersRequest request,
    required DeliveryFillbordersConfig config,
    required String filterGraph,
    required String outputPixelFormat,
    required PlannedDeliveryFillborders? applied,
    required List<DeliveryFillbordersIssue> issues,
    required List<String> filterNames,
    String schemaVersion = deliveryFillbordersSchemaVersion,
  }) {
    deliveryFillbordersRequireNonEmptyString(
      outputPixelFormat,
      'outputPixelFormat',
    );
    deliveryFillbordersRequireNonEmptyString(schemaVersion, 'schemaVersion');
    final issueList = deliveryFillbordersUnmodifiableList(issues);
    final names = deliveryFillbordersUnmodifiableList(filterNames);
    if (ok) {
      if (applied == null) {
        throw ArgumentError(
          'an OK delivery fillborders plan must include applied parameters',
        );
      }
      if (config.preset.emitsFillbordersGraph && filterGraph.isEmpty) {
        throw ArgumentError(
          'an OK fillborders preset plan must include a filter graph',
        );
      }
      if (!config.preset.emitsFillbordersGraph && filterGraph.isNotEmpty) {
        throw ArgumentError(
          'a report_only plan must not include a filter graph',
        );
      }
    } else if (filterGraph.isNotEmpty) {
      throw ArgumentError(
        'a rejected delivery fillborders plan must not include a filter graph',
      );
    }
    return DeliveryFillbordersPlan._(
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

  const DeliveryFillbordersPlan._({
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

  factory DeliveryFillbordersPlan.fromJson(Map<String, Object?> json) {
    return DeliveryFillbordersPlan(
      ok: deliveryFillbordersRequireJsonBool(json, 'ok'),
      request: DeliveryFillbordersRequest.fromJson(
        deliveryFillbordersRequireJsonMap(json, 'request'),
      ),
      config: DeliveryFillbordersConfig.fromJson(
        deliveryFillbordersRequireJsonMap(json, 'config'),
      ),
      filterGraph: deliveryFillbordersRequireJsonString(json, 'filterGraph'),
      outputPixelFormat: deliveryFillbordersRequireJsonString(
        json,
        'outputPixelFormat',
      ),
      applied: json.containsKey('applied') && json['applied'] != null
          ? PlannedDeliveryFillborders.fromJson(
              deliveryFillbordersRequireJsonMap(json, 'applied'),
            )
          : null,
      issues: [
        for (final item in deliveryFillbordersRequireJsonList(json, 'issues'))
          DeliveryFillbordersIssue.fromJson(
            deliveryFillbordersAsJsonMap(item, 'issues[]'),
          ),
      ],
      filterNames: [
        for (final item in deliveryFillbordersRequireJsonList(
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
      schemaVersion: deliveryFillbordersRequireJsonString(
        json,
        'schemaVersion',
      ),
    );
  }

  /// Whether a legal fillborders border was produced. False when
  /// the caller (and preset) supplied none, every side was zero,
  /// or the border was illegal.
  final bool ok;

  final DeliveryFillbordersRequest request;
  final DeliveryFillbordersConfig config;

  /// FFmpeg `-filter_complex` graph ending in `[vout]`, or empty
  /// when [ok] is false or the preset is
  /// [DeliveryFillbordersPreset.reportOnly].
  final String filterGraph;

  final String outputPixelFormat;
  final PlannedDeliveryFillborders? applied;
  final List<DeliveryFillbordersIssue> issues;
  final List<String> filterNames;
  final String schemaVersion;

  DeliveryFillbordersPreset get preset => config.preset;

  bool get hasErrors => issues.any(
    (issue) => issue.severity == DeliveryFillbordersIssueSeverity.error,
  );

  DeliveryFillbordersIssue? get insufficientFillbordersIssue {
    for (final issue in issues) {
      if (issue.code ==
          DeliveryFillbordersIssueCode.insufficientFillbordersSpec) {
        return issue;
      }
    }
    return null;
  }

  DeliveryFillbordersIssue? get invalidFillbordersIssue {
    for (final issue in issues) {
      if (issue.code == DeliveryFillbordersIssueCode.invalidFillbordersSpec) {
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
      deliveryFillbordersEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryFillbordersPlan &&
      other.ok == ok &&
      other.request == request &&
      other.config == config &&
      other.filterGraph == filterGraph &&
      other.outputPixelFormat == outputPixelFormat &&
      other.applied == applied &&
      deliveryFillbordersListEquals(other.issues, issues) &&
      deliveryFillbordersListEquals(other.filterNames, filterNames) &&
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
