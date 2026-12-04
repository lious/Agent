/// Request, diagnostics and plan types for the Increment 32.03
/// chroma-denoise planner. Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'chromanr_codes.dart';
import 'chromanr_hash.dart';
import 'chromanr_preset.dart';

export 'chromanr_hash.dart' show chromanrCanonicalHash;

/// Whether a finite threshold sits inside the inclusive FFmpeg
/// 7.1.5 range `[1, 200]`.
bool isLegalChromanrThreshold(double threshold) {
  return threshold.isFinite &&
      threshold >= chromanrMinThreshold &&
      threshold <= chromanrMaxThreshold;
}

/// Immutable planner input for Increment 32.03.
///
/// Accepts a catalog preset id and/or a caller `thres` (plus optional
/// supporting-key overrides). This type never invents a chroma-noise
/// detection intensity and never reads a denoise diagnostic sidecar.
/// An unknown preset id or out-of-range parameter is stored as
/// given so [ChromanrPlanner.plan] can return
/// [invalidChromanrSpec] plus an empty graph; it is not rejected
/// here (except non-finite numbers and illegal frame geometry).
final class ChromanrRequest {
  factory ChromanrRequest({
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    String? presetId,
    double? thres,
    int? sizew,
    int? sizeh,
    int? stepw,
    int? steph,
    double? threy,
    double? threu,
    double? threv,
    String? distance,
  }) {
    requireIntInRange(
      width,
      'width',
      code: chromanrInvalid,
      min: 1,
      max: chromanrMaxDimension,
    );
    requireIntInRange(
      height,
      'height',
      code: chromanrInvalid,
      min: 1,
      max: chromanrMaxDimension,
    );
    requireFiniteNumber(frameRate, 'frameRate', code: chromanrInvalid);
    if (frameRate < chromanrMinFrameRate || frameRate > chromanrMaxFrameRate) {
      throwInvalid(chromanrInvalid, 'frameRate');
    }
    requireFiniteNumber(
      durationSeconds,
      'durationSeconds',
      code: chromanrInvalid,
    );
    if (durationSeconds < chromanrMinDurationSeconds ||
        durationSeconds > chromanrMaxDurationSeconds) {
      throwInvalid(chromanrInvalid, 'durationSeconds');
    }
    final frames = countChromanrFrames(
      durationSeconds: durationSeconds,
      frameRate: frameRate,
    );
    if (frames < 2 || frames > chromanrMaxFrameCount) {
      throwInvalid(chromanrInvalid, 'frameCount');
    }
    if (presetId != null && presetId.isEmpty) {
      throwInvalid(chromanrInvalid, 'presetId');
    }
    if (thres != null) {
      requireFiniteNumber(thres, 'thres', code: chromanrInvalid);
    }
    if (threy != null) {
      requireFiniteNumber(threy, 'threy', code: chromanrInvalid);
    }
    if (threu != null) {
      requireFiniteNumber(threu, 'threu', code: chromanrInvalid);
    }
    if (threv != null) {
      requireFiniteNumber(threv, 'threv', code: chromanrInvalid);
    }
    if (sizew != null) {
      requireIntInRange(
        sizew,
        'sizew',
        code: chromanrInvalid,
        min: -chromanrMaxSafeInt,
        max: chromanrMaxSafeInt,
      );
    }
    if (sizeh != null) {
      requireIntInRange(
        sizeh,
        'sizeh',
        code: chromanrInvalid,
        min: -chromanrMaxSafeInt,
        max: chromanrMaxSafeInt,
      );
    }
    if (stepw != null) {
      requireIntInRange(
        stepw,
        'stepw',
        code: chromanrInvalid,
        min: -chromanrMaxSafeInt,
        max: chromanrMaxSafeInt,
      );
    }
    if (steph != null) {
      requireIntInRange(
        steph,
        'steph',
        code: chromanrInvalid,
        min: -chromanrMaxSafeInt,
        max: chromanrMaxSafeInt,
      );
    }
    if (distance != null && distance.isEmpty) {
      throwInvalid(chromanrInvalid, 'distance');
    }
    return ChromanrRequest._(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: presetId,
      thres: thres,
      sizew: sizew,
      sizeh: sizeh,
      stepw: stepw,
      steph: steph,
      threy: threy,
      threu: threu,
      threv: threv,
      distance: distance,
    );
  }

  const ChromanrRequest._({
    required this.width,
    required this.height,
    required this.frameRate,
    required this.durationSeconds,
    required this.presetId,
    required this.thres,
    required this.sizew,
    required this.sizeh,
    required this.stepw,
    required this.steph,
    required this.threy,
    required this.threu,
    required this.threv,
    required this.distance,
  });

  static const jsonKeys = <String>[
    'distance',
    'durationSeconds',
    'frameRate',
    'height',
    'presetId',
    'sizeh',
    'sizew',
    'steph',
    'stepw',
    'thres',
    'threu',
    'threv',
    'threy',
    'width',
  ];

  final int width;
  final int height;
  final double frameRate;
  final double durationSeconds;

  /// Optional catalog identifier. Null means plan from a caller
  /// `thres` (and optional supporting keys) alone. Unknown ids are
  /// kept so the planner can return [invalidChromanrSpec].
  final String? presetId;

  /// Optional caller `thres` (pre-validation). Null means use the
  /// catalog preset (when one is provided).
  final double? thres;

  /// Optional caller `sizew` (pre-validation).
  final int? sizew;

  /// Optional caller `sizeh` (pre-validation).
  final int? sizeh;

  /// Optional caller `stepw` (pre-validation).
  final int? stepw;

  /// Optional caller `steph` (pre-validation).
  final int? steph;

  /// Optional caller `threy` (pre-validation).
  final double? threy;

  /// Optional caller `threu` (pre-validation).
  final double? threu;

  /// Optional caller `threv` (pre-validation).
  final double? threv;

  /// Optional caller `distance` token (pre-validation).
  final String? distance;

  /// Frame count implied by duration × frame rate, rounded to nearest.
  int get frameCount => countChromanrFrames(
    durationSeconds: durationSeconds,
    frameRate: frameRate,
  );

  Map<String, dynamic> toJson() => {
    'distance': distance,
    'durationSeconds': durationSeconds,
    'frameRate': frameRate,
    'height': height,
    'presetId': presetId,
    'sizeh': sizeh,
    'sizew': sizew,
    'steph': steph,
    'stepw': stepw,
    'thres': thres,
    'threu': threu,
    'threv': threv,
    'threy': threy,
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => chromanrCanonicalHash(toJson());

  factory ChromanrRequest.fromJson(Map<String, dynamic> json) {
    return ChromanrRequest(
      width: requireIntInRange(
        json['width'],
        'width',
        code: chromanrInvalid,
        min: 1,
        max: chromanrMaxDimension,
      ),
      height: requireIntInRange(
        json['height'],
        'height',
        code: chromanrInvalid,
        min: 1,
        max: chromanrMaxDimension,
      ),
      frameRate: requireFinite(
        json['frameRate'],
        'frameRate',
        code: chromanrInvalid,
      ),
      durationSeconds: requireFinite(
        json['durationSeconds'],
        'durationSeconds',
        code: chromanrInvalid,
      ),
      presetId: _optionalNonEmpty(json['presetId'], 'presetId'),
      thres: _optionalFinite(json['thres'], 'thres'),
      sizew: _optionalInt(json['sizew'], 'sizew'),
      sizeh: _optionalInt(json['sizeh'], 'sizeh'),
      stepw: _optionalInt(json['stepw'], 'stepw'),
      steph: _optionalInt(json['steph'], 'steph'),
      threy: _optionalFinite(json['threy'], 'threy'),
      threu: _optionalFinite(json['threu'], 'threu'),
      threv: _optionalFinite(json['threv'], 'threv'),
      distance: _optionalNonEmpty(json['distance'], 'distance'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChromanrRequest && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

int? _optionalInt(Object? value, String path) {
  if (value == null) return null;
  return requireIntInRange(
    value,
    path,
    code: chromanrInvalid,
    min: -chromanrMaxSafeInt,
    max: chromanrMaxSafeInt,
  );
}

double? _optionalFinite(Object? value, String path) {
  if (value == null) return null;
  return requireFinite(value, path, code: chromanrInvalid);
}

String? _optionalNonEmpty(Object? value, String path) {
  if (value == null) return null;
  return requireNonEmptyString(value, path, code: chromanrInvalid);
}

/// Diagnostic severity on a chromanr plan.
enum ChromanrSeverity { info, warning, error }

/// A single planner diagnostic with a stable [code] and bilingual
/// messages.
final class ChromanrDiagnostic {
  factory ChromanrDiagnostic({
    required String code,
    required ChromanrSeverity severity,
    required String messageZh,
    required String messageEn,
  }) {
    if (code.isEmpty) {
      throwInvalid(chromanrInvalid, 'code');
    }
    if (messageZh.isEmpty) {
      throwInvalid(chromanrInvalid, 'messageZh');
    }
    if (messageEn.isEmpty) {
      throwInvalid(chromanrInvalid, 'messageEn');
    }
    return ChromanrDiagnostic._(
      code: code,
      severity: severity,
      messageZh: messageZh,
      messageEn: messageEn,
    );
  }

  const ChromanrDiagnostic._({
    required this.code,
    required this.severity,
    required this.messageZh,
    required this.messageEn,
  });

  static const jsonKeys = <String>[
    'code',
    'messageEn',
    'messageZh',
    'severity',
  ];

  final String code;
  final ChromanrSeverity severity;
  final String messageZh;
  final String messageEn;

  Map<String, dynamic> toJson() => {
    'code': code,
    'messageEn': messageEn,
    'messageZh': messageZh,
    'severity': severity.name,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => chromanrCanonicalHash(toJson());

  factory ChromanrDiagnostic.fromJson(Map<String, dynamic> json) {
    return ChromanrDiagnostic(
      code: requireNonEmptyString(json['code'], 'code', code: chromanrInvalid),
      severity: requireEnum(
        json['severity'],
        'severity',
        ChromanrSeverity.values,
        code: chromanrInvalid,
      ),
      messageZh: requireNonEmptyString(
        json['messageZh'],
        'messageZh',
        code: chromanrInvalid,
      ),
      messageEn: requireNonEmptyString(
        json['messageEn'],
        'messageEn',
        code: chromanrInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChromanrDiagnostic && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable result of [ChromanrPlanner.plan].
///
/// Never carries a chroma-noise detection intensity; only the
/// caller-supplied (or catalogued) threshold / size / step /
/// distance contract plus the compiled `chromanr` graph (or an
/// empty graph on [invalidChromanrSpec] / `report_only`).
final class ChromanrPlan {
  factory ChromanrPlan({
    required bool ok,
    String? errorCode,
    required ChromanrRequest request,
    required ChromanrPreset? preset,
    required String filterGraph,
    required List<String> filterNames,
    required double? thres,
    required int? sizew,
    required int? sizeh,
    required int? stepw,
    required int? steph,
    required double? threy,
    required double? threu,
    required double? threv,
    required String? distance,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required int frameCount,
    required List<ChromanrDiagnostic> diagnostics,
  }) {
    if (ok && errorCode != null) {
      throwInvalid(chromanrInvalid, 'errorCode');
    }
    if (!ok && errorCode != null && errorCode.isEmpty) {
      throwInvalid(chromanrInvalid, 'errorCode');
    }
    if (appliedFilter && filterGraph.isEmpty) {
      throwInvalid(chromanrInvalid, 'filterGraph');
    }
    if (!appliedFilter && filterGraph.isNotEmpty) {
      throwInvalid(chromanrInvalid, 'filterGraph');
    }
    if (appliedFilter && pixelsUnchanged) {
      throwInvalid(chromanrInvalid, 'pixelsUnchanged');
    }
    if (!appliedFilter && !pixelsUnchanged) {
      throwInvalid(chromanrInvalid, 'pixelsUnchanged');
    }
    if (reportOnly && appliedFilter) {
      throwInvalid(chromanrInvalid, 'appliedFilter');
    }
    if (ok) {
      _requireLegalThreshold('thres', thres);
      _requireLegalThreshold('threy', threy);
      _requireLegalThreshold('threu', threu);
      _requireLegalThreshold('threv', threv);
      requireIntInRange(
        sizew,
        'sizew',
        code: chromanrInvalid,
        min: chromanrMinPatchSize,
        max: chromanrMaxPatchSize,
      );
      requireIntInRange(
        sizeh,
        'sizeh',
        code: chromanrInvalid,
        min: chromanrMinPatchSize,
        max: chromanrMaxPatchSize,
      );
      requireIntInRange(
        stepw,
        'stepw',
        code: chromanrInvalid,
        min: chromanrMinStep,
        max: chromanrMaxStep,
      );
      requireIntInRange(
        steph,
        'steph',
        code: chromanrInvalid,
        min: chromanrMinStep,
        max: chromanrMaxStep,
      );
      if (distance == null || distance.isEmpty) {
        throwInvalid(chromanrInvalid, 'distance');
      }
      ChromanrDistance.fromId(distance);
    } else if (distance != null && distance.isNotEmpty) {
      // Failed plans may echo a caller token even if it is unknown;
      // only reject a non-string-shaped value, which we already have.
    }
    requireIntInRange(
      frameCount,
      'frameCount',
      code: chromanrInvalid,
      min: 2,
      max: chromanrMaxFrameCount,
    );
    if (appliedFilter) {
      if (filterNames.length != 1 || filterNames.first != 'chromanr') {
        throwInvalid(chromanrInvalid, 'filterNames');
      }
    } else if (filterNames.isNotEmpty) {
      throwInvalid(chromanrInvalid, 'filterNames');
    }
    return ChromanrPlan._(
      ok: ok,
      errorCode: errorCode,
      request: request,
      preset: preset,
      filterGraph: filterGraph,
      filterNames: List<String>.unmodifiable(filterNames),
      thres: thres,
      sizew: sizew,
      sizeh: sizeh,
      stepw: stepw,
      steph: steph,
      threy: threy,
      threu: threu,
      threv: threv,
      distance: distance,
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: frameCount,
      diagnostics: List<ChromanrDiagnostic>.unmodifiable(diagnostics),
    );
  }

  const ChromanrPlan._({
    required this.ok,
    required this.errorCode,
    required this.request,
    required this.preset,
    required this.filterGraph,
    required this.filterNames,
    required this.thres,
    required this.sizew,
    required this.sizeh,
    required this.stepw,
    required this.steph,
    required this.threy,
    required this.threu,
    required this.threv,
    required this.distance,
    required this.appliedFilter,
    required this.reportOnly,
    required this.pixelsUnchanged,
    required this.frameCount,
    required this.diagnostics,
  });

  static const jsonKeys = <String>[
    'appliedFilter',
    'diagnostics',
    'distance',
    'errorCode',
    'filterGraph',
    'filterNames',
    'frameCount',
    'height',
    'ok',
    'pixelsUnchanged',
    'preset',
    'reportOnly',
    'request',
    'schemaVersion',
    'sizeh',
    'sizew',
    'steph',
    'stepw',
    'thres',
    'threu',
    'threv',
    'threy',
    'width',
  ];

  final bool ok;
  final String? errorCode;
  final ChromanrRequest request;
  final ChromanrPreset? preset;
  final String filterGraph;
  final List<String> filterNames;
  final double? thres;
  final int? sizew;
  final int? sizeh;
  final int? stepw;
  final int? steph;
  final double? threy;
  final double? threu;
  final double? threv;
  final String? distance;
  final bool appliedFilter;
  final bool reportOnly;
  final bool pixelsUnchanged;
  final int frameCount;
  final List<ChromanrDiagnostic> diagnostics;

  /// Resolved catalog identifier, if any.
  String? get presetId => preset?.id.id ?? request.presetId;

  /// Frame width echoed on the plan (report-only "size").
  int get width => request.width;

  /// Frame height echoed on the plan (report-only "size").
  int get height => request.height;

  Map<String, dynamic> toJson() => {
    'appliedFilter': appliedFilter,
    'diagnostics': [for (final item in diagnostics) item.toJson()],
    'distance': distance,
    'errorCode': errorCode,
    'filterGraph': filterGraph,
    'filterNames': List<String>.from(filterNames),
    'frameCount': frameCount,
    'height': height,
    'ok': ok,
    'pixelsUnchanged': pixelsUnchanged,
    'preset': preset?.toJson(),
    'reportOnly': reportOnly,
    'request': request.toJson(),
    'schemaVersion': chromanrSchemaVersion,
    'sizeh': sizeh,
    'sizew': sizew,
    'steph': steph,
    'stepw': stepw,
    'thres': thres,
    'threu': threu,
    'threv': threv,
    'threy': threy,
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => chromanrCanonicalHash(toJson());

  factory ChromanrPlan.fromJson(Map<String, dynamic> json) {
    final schema = requireNonEmptyString(
      json['schemaVersion'],
      'schemaVersion',
      code: chromanrInvalid,
    );
    if (schema != chromanrSchemaVersion) {
      throwInvalid(chromanrInvalid, 'schemaVersion');
    }
    final ok = json['ok'];
    if (ok is! bool) {
      throwInvalid(chromanrInvalid, 'ok');
    }
    final appliedFilter = json['appliedFilter'];
    if (appliedFilter is! bool) {
      throwInvalid(chromanrInvalid, 'appliedFilter');
    }
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(chromanrInvalid, 'reportOnly');
    }
    final pixelsUnchanged = json['pixelsUnchanged'];
    if (pixelsUnchanged is! bool) {
      throwInvalid(chromanrInvalid, 'pixelsUnchanged');
    }
    final rawError = json['errorCode'];
    final errorCode = rawError == null
        ? null
        : requireNonEmptyString(rawError, 'errorCode', code: chromanrInvalid);
    final rawNames = requireList(
      json['filterNames'],
      'filterNames',
      code: chromanrInvalid,
    );
    final filterNames = <String>[
      for (var i = 0; i < rawNames.length; i++)
        requireNonEmptyString(
          rawNames[i],
          'filterNames[$i]',
          code: chromanrInvalid,
        ),
    ];
    final rawDiagnostics = requireList(
      json['diagnostics'],
      'diagnostics',
      code: chromanrInvalid,
    );
    final rawPreset = json['preset'];
    final request = ChromanrRequest.fromJson(
      requireObject(json['request'], 'request', code: chromanrInvalid),
    );
    if (json.containsKey('width') && json['width'] != request.width) {
      throwInvalid(chromanrInvalid, 'width');
    }
    if (json.containsKey('height') && json['height'] != request.height) {
      throwInvalid(chromanrInvalid, 'height');
    }
    return ChromanrPlan(
      ok: ok,
      errorCode: errorCode,
      request: request,
      preset: rawPreset == null
          ? null
          : ChromanrPreset.fromJson(
              requireObject(rawPreset, 'preset', code: chromanrInvalid),
            ),
      filterGraph: json['filterGraph'] is String
          ? json['filterGraph'] as String
          : throwInvalid(chromanrInvalid, 'filterGraph'),
      filterNames: filterNames,
      thres: _optionalFinite(json['thres'], 'thres'),
      sizew: _optionalInt(json['sizew'], 'sizew'),
      sizeh: _optionalInt(json['sizeh'], 'sizeh'),
      stepw: _optionalInt(json['stepw'], 'stepw'),
      steph: _optionalInt(json['steph'], 'steph'),
      threy: _optionalFinite(json['threy'], 'threy'),
      threu: _optionalFinite(json['threu'], 'threu'),
      threv: _optionalFinite(json['threv'], 'threv'),
      distance: _optionalNonEmpty(json['distance'], 'distance'),
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: requireIntInRange(
        json['frameCount'],
        'frameCount',
        code: chromanrInvalid,
        min: 2,
        max: chromanrMaxFrameCount,
      ),
      diagnostics: [
        for (var i = 0; i < rawDiagnostics.length; i++)
          ChromanrDiagnostic.fromJson(
            requireObject(
              rawDiagnostics[i],
              'diagnostics[$i]',
              code: chromanrInvalid,
            ),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChromanrPlan && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

void _requireLegalThreshold(String path, double? value) {
  if (value == null) {
    throwInvalid(chromanrInvalid, path);
  }
  requireFiniteNumber(value, path, code: chromanrInvalid);
  if (!isLegalChromanrThreshold(value)) {
    throwInvalid(chromanrInvalid, path);
  }
}

/// Rounded frame count implied by [durationSeconds] × [frameRate].
int countChromanrFrames({
  required double durationSeconds,
  required double frameRate,
}) {
  requireFiniteNumber(
    durationSeconds,
    'durationSeconds',
    code: chromanrInvalid,
  );
  requireFiniteNumber(frameRate, 'frameRate', code: chromanrInvalid);
  final product = durationSeconds * frameRate;
  if (!product.isFinite || product > chromanrMaxSafeInt) {
    throwInvalid(chromanrInvalid, 'frameCount');
  }
  return product.round();
}
