/// Compiled delivery delogo plan and canonical JSON.
/// Web-safe: no dart:io.
///
/// This module only plans a delivery `delogo` filter graph from a
/// caller-declared rectangle (or a catalogued fixture). It does
/// not analyze frames, invent logo detection, or read a cover
/// bitmap. When [ok] is false, [filterGraph] is empty: the planner
/// never emits a pass-through that could be mistaken for a
/// delogo'd master. [DeliveryDelogoPreset.reportOnly] may be OK
/// with an empty filter graph while still echoing the legal
/// rectangle and source size. Output width and height always equal
/// the source size.
library;

import 'delivery_delogo_config.dart';
import 'delivery_delogo_json.dart';
import 'delivery_delogo_models.dart';

/// Resolved delogo rectangle that survived planning, including the
/// source rectangle (before padding), the applied rectangle (after
/// pad-and-clamp), and the output size (always equal to the source
/// size).
final class PlannedDeliveryDelogo {
  factory PlannedDeliveryDelogo({
    required DeliveryDelogoRect sourceRect,
    required DeliveryDelogoRect appliedRect,
    required int padPx,
    required int sourceWidth,
    required int sourceHeight,
    required int outputWidth,
    required int outputHeight,
    required bool fromPresetDefaults,
    required bool padded,
    required bool clamped,
    required String delogoFilter,
  }) {
    deliveryDelogoRequireSafeNonNegativeInt(padPx, 'padPx');
    deliveryDelogoRequireSafePositiveInt(sourceWidth, 'sourceWidth');
    deliveryDelogoRequireSafePositiveInt(sourceHeight, 'sourceHeight');
    deliveryDelogoRequireSafePositiveInt(outputWidth, 'outputWidth');
    deliveryDelogoRequireSafePositiveInt(outputHeight, 'outputHeight');
    deliveryDelogoRequireNonEmptyString(delogoFilter, 'delogoFilter');
    if (!sourceRect.hasPositiveSize) {
      throw ArgumentError.value(
        sourceRect,
        'sourceRect',
        'must have positive width and height',
      );
    }
    if (!appliedRect.hasPositiveSize) {
      throw ArgumentError.value(
        appliedRect,
        'appliedRect',
        'must have positive width and height',
      );
    }
    if (outputWidth != sourceWidth || outputHeight != sourceHeight) {
      throw ArgumentError(
        'delivery delogo output size must equal the source size',
      );
    }
    return PlannedDeliveryDelogo._(
      sourceRect: sourceRect,
      appliedRect: appliedRect,
      padPx: padPx,
      sourceWidth: sourceWidth,
      sourceHeight: sourceHeight,
      outputWidth: outputWidth,
      outputHeight: outputHeight,
      fromPresetDefaults: fromPresetDefaults,
      padded: padded,
      clamped: clamped,
      delogoFilter: delogoFilter,
    );
  }

  const PlannedDeliveryDelogo._({
    required this.sourceRect,
    required this.appliedRect,
    required this.padPx,
    required this.sourceWidth,
    required this.sourceHeight,
    required this.outputWidth,
    required this.outputHeight,
    required this.fromPresetDefaults,
    required this.padded,
    required this.clamped,
    required this.delogoFilter,
  });

  factory PlannedDeliveryDelogo.fromJson(Map<String, Object?> json) {
    return PlannedDeliveryDelogo(
      sourceRect: DeliveryDelogoRect.fromJson(
        deliveryDelogoRequireJsonMap(json, 'sourceRect'),
      ),
      appliedRect: DeliveryDelogoRect.fromJson(
        deliveryDelogoRequireJsonMap(json, 'appliedRect'),
      ),
      padPx: deliveryDelogoRequireJsonInt(json, 'padPx'),
      sourceWidth: deliveryDelogoRequireJsonInt(json, 'sourceWidth'),
      sourceHeight: deliveryDelogoRequireJsonInt(json, 'sourceHeight'),
      outputWidth: deliveryDelogoRequireJsonInt(json, 'outputWidth'),
      outputHeight: deliveryDelogoRequireJsonInt(json, 'outputHeight'),
      fromPresetDefaults: deliveryDelogoRequireJsonBool(
        json,
        'fromPresetDefaults',
      ),
      padded: deliveryDelogoRequireJsonBool(json, 'padded'),
      clamped: deliveryDelogoRequireJsonBool(json, 'clamped'),
      delogoFilter: deliveryDelogoRequireJsonString(json, 'delogoFilter'),
    );
  }

  /// Legal source rectangle before padding.
  final DeliveryDelogoRect sourceRect;

  /// Rectangle written into the `delogo` token after pad-and-clamp.
  final DeliveryDelogoRect appliedRect;

  /// Padding applied on all four sides before clamp (`0`, `2`, or
  /// `4` for the catalogued presets).
  final int padPx;

  final int sourceWidth;
  final int sourceHeight;
  final int outputWidth;
  final int outputHeight;

  final bool fromPresetDefaults;

  /// True when [padPx] is greater than zero.
  final bool padded;

  /// True when pad-and-clamp clipped the expanded rectangle to the
  /// frame. A legal source rectangle is never rejected solely
  /// because the expansion overflowed.
  final bool clamped;

  /// Locked `delogo=x=…:y=…:w=…:h=…` token. No graph labels, no
  /// `format=` suffix, and never `show` or `enable`.
  final String delogoFilter;

  int get x => appliedRect.x;
  int get y => appliedRect.y;
  int get w => appliedRect.w;
  int get h => appliedRect.h;

  Map<String, Object?> toJson() => <String, Object?>{
    'appliedRect': appliedRect.toJson(),
    'clamped': clamped,
    'delogoFilter': delogoFilter,
    'fromPresetDefaults': fromPresetDefaults,
    'outputHeight': outputHeight,
    'outputWidth': outputWidth,
    'padPx': padPx,
    'padded': padded,
    'sourceHeight': sourceHeight,
    'sourceRect': sourceRect.toJson(),
    'sourceWidth': sourceWidth,
  };

  String toCanonicalJsonString() => deliveryDelogoEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlannedDeliveryDelogo &&
      other.sourceRect == sourceRect &&
      other.appliedRect == appliedRect &&
      other.padPx == padPx &&
      other.sourceWidth == sourceWidth &&
      other.sourceHeight == sourceHeight &&
      other.outputWidth == outputWidth &&
      other.outputHeight == outputHeight &&
      other.fromPresetDefaults == fromPresetDefaults &&
      other.padded == padded &&
      other.clamped == clamped &&
      other.delogoFilter == delogoFilter;

  @override
  int get hashCode => Object.hash(
    sourceRect,
    appliedRect,
    padPx,
    sourceWidth,
    sourceHeight,
    outputWidth,
    outputHeight,
    fromPresetDefaults,
    padded,
    clamped,
    delogoFilter,
  );
}

/// Deterministic delivery delogo plan.
///
/// When [ok] is false, [filterGraph] is empty. When the preset is
/// [DeliveryDelogoPreset.reportOnly] and a legal rectangle
/// resolved, [ok] is true with an empty [filterGraph] so callers
/// can inspect the rectangle and frame size without applying
/// delogo. This plan never contains invented logo-detection
/// results or a `show=1` preview box.
final class DeliveryDelogoPlan {
  factory DeliveryDelogoPlan({
    required bool ok,
    required DeliveryDelogoRequest request,
    required DeliveryDelogoConfig config,
    required String filterGraph,
    required String outputPixelFormat,
    required PlannedDeliveryDelogo? applied,
    required List<DeliveryDelogoIssue> issues,
    required List<String> filterNames,
    String schemaVersion = deliveryDelogoSchemaVersion,
  }) {
    deliveryDelogoRequireNonEmptyString(outputPixelFormat, 'outputPixelFormat');
    deliveryDelogoRequireNonEmptyString(schemaVersion, 'schemaVersion');
    final issueList = deliveryDelogoUnmodifiableList(issues);
    final names = deliveryDelogoUnmodifiableList(filterNames);
    if (ok) {
      if (applied == null) {
        throw ArgumentError(
          'an OK delivery delogo plan must include applied parameters',
        );
      }
      if (config.preset.emitsDelogoGraph && filterGraph.isEmpty) {
        throw ArgumentError(
          'an OK delogo preset plan must include a filter graph',
        );
      }
      if (!config.preset.emitsDelogoGraph && filterGraph.isNotEmpty) {
        throw ArgumentError(
          'a report_only plan must not include a filter graph',
        );
      }
    } else if (filterGraph.isNotEmpty) {
      throw ArgumentError(
        'a rejected delivery delogo plan must not include a filter graph',
      );
    }
    return DeliveryDelogoPlan._(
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

  const DeliveryDelogoPlan._({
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

  factory DeliveryDelogoPlan.fromJson(Map<String, Object?> json) {
    return DeliveryDelogoPlan(
      ok: deliveryDelogoRequireJsonBool(json, 'ok'),
      request: DeliveryDelogoRequest.fromJson(
        deliveryDelogoRequireJsonMap(json, 'request'),
      ),
      config: DeliveryDelogoConfig.fromJson(
        deliveryDelogoRequireJsonMap(json, 'config'),
      ),
      filterGraph: deliveryDelogoRequireJsonString(json, 'filterGraph'),
      outputPixelFormat: deliveryDelogoRequireJsonString(
        json,
        'outputPixelFormat',
      ),
      applied: json.containsKey('applied') && json['applied'] != null
          ? PlannedDeliveryDelogo.fromJson(
              deliveryDelogoRequireJsonMap(json, 'applied'),
            )
          : null,
      issues: [
        for (final item in deliveryDelogoRequireJsonList(json, 'issues'))
          DeliveryDelogoIssue.fromJson(
            deliveryDelogoAsJsonMap(item, 'issues[]'),
          ),
      ],
      filterNames: [
        for (final item in deliveryDelogoRequireJsonList(json, 'filterNames'))
          switch (item) {
            final String value => value,
            _ => throw ArgumentError.value(
              item,
              'filterNames[]',
              'must be a string',
            ),
          },
      ],
      schemaVersion: deliveryDelogoRequireJsonString(json, 'schemaVersion'),
    );
  }

  /// Whether a legal delogo rectangle was produced. False when the
  /// caller (and preset) supplied none, or the rectangle was
  /// illegal.
  final bool ok;

  final DeliveryDelogoRequest request;
  final DeliveryDelogoConfig config;

  /// FFmpeg `-filter_complex` graph ending in `[vout]`, or empty
  /// when [ok] is false or the preset is
  /// [DeliveryDelogoPreset.reportOnly].
  final String filterGraph;

  final String outputPixelFormat;
  final PlannedDeliveryDelogo? applied;
  final List<DeliveryDelogoIssue> issues;
  final List<String> filterNames;
  final String schemaVersion;

  DeliveryDelogoPreset get preset => config.preset;

  bool get hasErrors => issues.any(
    (issue) => issue.severity == DeliveryDelogoIssueSeverity.error,
  );

  DeliveryDelogoIssue? get insufficientDelogoIssue {
    for (final issue in issues) {
      if (issue.code == DeliveryDelogoIssueCode.insufficientDelogoSpec) {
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

  String toCanonicalJsonString() => deliveryDelogoEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryDelogoPlan &&
      other.ok == ok &&
      other.request == request &&
      other.config == config &&
      other.filterGraph == filterGraph &&
      other.outputPixelFormat == outputPixelFormat &&
      other.applied == applied &&
      deliveryDelogoListEquals(other.issues, issues) &&
      deliveryDelogoListEquals(other.filterNames, filterNames) &&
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
