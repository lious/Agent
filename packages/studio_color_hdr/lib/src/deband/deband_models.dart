/// Request, diagnostics and plan types for the Increment 29.03
/// deband planner. Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'deband_codes.dart';
import 'deband_hash.dart';
import 'deband_preset.dart';

export 'deband_hash.dart' show debandCanonicalHash;

/// Clamp a finite plane threshold into the inclusive FFmpeg 7.1.5
/// range `[3e-05, 0.5]`.
double clampDebandThreshold(double threshold, String path) {
  requireFiniteNumber(threshold, path, code: debandInvalid);
  if (threshold < debandMinThreshold) return debandMinThreshold;
  if (threshold > debandMaxThreshold) return debandMaxThreshold;
  return threshold;
}

/// Clamp a `range` into the documented dart2js-safe window
/// `[-65535, 65535]`. Native FFmpeg 7.1.5 accepts `INT_MIN`–
/// `INT_MAX`; this tighter window is a verified-accepted subset
/// aligned with [debandMaxDimension].
int clampDebandRange(int range) {
  if (range < debandMinRange) return debandMinRange;
  if (range > debandMaxRange) return debandMaxRange;
  return range;
}

/// Immutable planner input for Increment 29.03.
///
/// Accepts a catalog preset id plus optional plane-threshold /
/// range / blur / coupling overrides. Numeric overrides are clamped
/// into the documented FFmpeg-legal ranges; this type never invents
/// a banding detection intensity.
final class DebandRequest {
  factory DebandRequest({
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    required String presetId,
    double? planeThr1,
    double? planeThr2,
    double? planeThr3,
    double? planeThr4,
    int? range,
    bool? blur,
    bool? coupling,
  }) {
    requireIntInRange(
      width,
      'width',
      code: debandInvalid,
      min: 1,
      max: debandMaxDimension,
    );
    requireIntInRange(
      height,
      'height',
      code: debandInvalid,
      min: 1,
      max: debandMaxDimension,
    );
    requireFiniteNumber(frameRate, 'frameRate', code: debandInvalid);
    if (frameRate < debandMinFrameRate || frameRate > debandMaxFrameRate) {
      throwInvalid(debandInvalid, 'frameRate');
    }
    requireFiniteNumber(
      durationSeconds,
      'durationSeconds',
      code: debandInvalid,
    );
    if (durationSeconds < debandMinDurationSeconds ||
        durationSeconds > debandMaxDurationSeconds) {
      throwInvalid(debandInvalid, 'durationSeconds');
    }
    final frames = countDebandFrames(
      durationSeconds: durationSeconds,
      frameRate: frameRate,
    );
    if (frames < 2 || frames > debandMaxFrameCount) {
      throwInvalid(debandInvalid, 'frameCount');
    }
    DebandPresetId.fromId(presetId);
    if (planeThr1 != null) {
      requireFiniteNumber(planeThr1, 'planeThr1', code: debandInvalid);
    }
    if (planeThr2 != null) {
      requireFiniteNumber(planeThr2, 'planeThr2', code: debandInvalid);
    }
    if (planeThr3 != null) {
      requireFiniteNumber(planeThr3, 'planeThr3', code: debandInvalid);
    }
    if (planeThr4 != null) {
      requireFiniteNumber(planeThr4, 'planeThr4', code: debandInvalid);
    }
    if (range != null) {
      requireIntInRange(
        range,
        'range',
        code: debandInvalid,
        min: -debandMaxSafeInt,
        max: debandMaxSafeInt,
      );
    }
    return DebandRequest._(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: presetId,
      planeThr1: planeThr1,
      planeThr2: planeThr2,
      planeThr3: planeThr3,
      planeThr4: planeThr4,
      range: range,
      blur: blur,
      coupling: coupling,
    );
  }

  const DebandRequest._({
    required this.width,
    required this.height,
    required this.frameRate,
    required this.durationSeconds,
    required this.presetId,
    required this.planeThr1,
    required this.planeThr2,
    required this.planeThr3,
    required this.planeThr4,
    required this.range,
    required this.blur,
    required this.coupling,
  });

  static const jsonKeys = <String>[
    'blur',
    'coupling',
    'durationSeconds',
    'frameRate',
    'height',
    'planeThr1',
    'planeThr2',
    'planeThr3',
    'planeThr4',
    'presetId',
    'range',
    'width',
  ];

  final int width;
  final int height;
  final double frameRate;
  final double durationSeconds;
  final String presetId;

  /// Optional caller `1thr` (pre-clamp). Null means use the catalog
  /// preset.
  final double? planeThr1;

  /// Optional caller `2thr` (pre-clamp).
  final double? planeThr2;

  /// Optional caller `3thr` (pre-clamp).
  final double? planeThr3;

  /// Optional caller `4thr` (pre-clamp).
  final double? planeThr4;

  /// Optional caller `range` (pre-clamp).
  final int? range;

  /// Optional caller `blur`. Null means use the catalog preset.
  final bool? blur;

  /// Optional caller `coupling`. Null means use the catalog preset.
  final bool? coupling;

  /// Frame count implied by duration × frame rate, rounded to nearest.
  int get frameCount =>
      countDebandFrames(durationSeconds: durationSeconds, frameRate: frameRate);

  Map<String, dynamic> toJson() => {
    'blur': blur,
    'coupling': coupling,
    'durationSeconds': durationSeconds,
    'frameRate': frameRate,
    'height': height,
    'planeThr1': planeThr1,
    'planeThr2': planeThr2,
    'planeThr3': planeThr3,
    'planeThr4': planeThr4,
    'presetId': presetId,
    'range': range,
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => debandCanonicalHash(toJson());

  factory DebandRequest.fromJson(Map<String, dynamic> json) {
    return DebandRequest(
      width: requireIntInRange(
        json['width'],
        'width',
        code: debandInvalid,
        min: 1,
        max: debandMaxDimension,
      ),
      height: requireIntInRange(
        json['height'],
        'height',
        code: debandInvalid,
        min: 1,
        max: debandMaxDimension,
      ),
      frameRate: requireFinite(
        json['frameRate'],
        'frameRate',
        code: debandInvalid,
      ),
      durationSeconds: requireFinite(
        json['durationSeconds'],
        'durationSeconds',
        code: debandInvalid,
      ),
      presetId: requireNonEmptyString(
        json['presetId'],
        'presetId',
        code: debandInvalid,
      ),
      planeThr1: _optionalFinite(json['planeThr1'], 'planeThr1'),
      planeThr2: _optionalFinite(json['planeThr2'], 'planeThr2'),
      planeThr3: _optionalFinite(json['planeThr3'], 'planeThr3'),
      planeThr4: _optionalFinite(json['planeThr4'], 'planeThr4'),
      range: _optionalInt(json['range'], 'range'),
      blur: _optionalBool(json['blur'], 'blur'),
      coupling: _optionalBool(json['coupling'], 'coupling'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DebandRequest && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

int? _optionalInt(Object? value, String path) {
  if (value == null) return null;
  return requireIntInRange(
    value,
    path,
    code: debandInvalid,
    min: -debandMaxSafeInt,
    max: debandMaxSafeInt,
  );
}

double? _optionalFinite(Object? value, String path) {
  if (value == null) return null;
  return requireFinite(value, path, code: debandInvalid);
}

bool? _optionalBool(Object? value, String path) {
  if (value == null) return null;
  if (value is! bool) {
    throwInvalid(debandInvalid, path);
  }
  return value;
}

/// Diagnostic severity on a deband plan.
enum DebandSeverity { info, warning, error }

/// A single planner diagnostic with a stable [code] and bilingual
/// messages.
final class DebandDiagnostic {
  factory DebandDiagnostic({
    required String code,
    required DebandSeverity severity,
    required String messageZh,
    required String messageEn,
  }) {
    if (code.isEmpty) {
      throwInvalid(debandInvalid, 'code');
    }
    if (messageZh.isEmpty) {
      throwInvalid(debandInvalid, 'messageZh');
    }
    if (messageEn.isEmpty) {
      throwInvalid(debandInvalid, 'messageEn');
    }
    return DebandDiagnostic._(
      code: code,
      severity: severity,
      messageZh: messageZh,
      messageEn: messageEn,
    );
  }

  const DebandDiagnostic._({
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
  final DebandSeverity severity;
  final String messageZh;
  final String messageEn;

  Map<String, dynamic> toJson() => {
    'code': code,
    'messageEn': messageEn,
    'messageZh': messageZh,
    'severity': severity.name,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => debandCanonicalHash(toJson());

  factory DebandDiagnostic.fromJson(Map<String, dynamic> json) {
    return DebandDiagnostic(
      code: requireNonEmptyString(json['code'], 'code', code: debandInvalid),
      severity: requireEnum(
        json['severity'],
        'severity',
        DebandSeverity.values,
        code: debandInvalid,
      ),
      messageZh: requireNonEmptyString(
        json['messageZh'],
        'messageZh',
        code: debandInvalid,
      ),
      messageEn: requireNonEmptyString(
        json['messageEn'],
        'messageEn',
        code: debandInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DebandDiagnostic && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable result of [DebandPlanner.plan].
///
/// Never carries a banding detection intensity; only the
/// caller-supplied (or catalogued) threshold / range / blur /
/// coupling contract plus the compiled `deband` graph.
final class DebandPlan {
  factory DebandPlan({
    required bool ok,
    String? errorCode,
    required DebandRequest request,
    required DebandPreset preset,
    required String filterGraph,
    required List<String> filterNames,
    required double planeThr1,
    required double planeThr2,
    required double planeThr3,
    required double planeThr4,
    required int range,
    required bool blur,
    required bool coupling,
    required bool thresholdClamped,
    required bool rangeClamped,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required int frameCount,
    required List<DebandDiagnostic> diagnostics,
  }) {
    if (ok && errorCode != null) {
      throwInvalid(debandInvalid, 'errorCode');
    }
    if (!ok && errorCode != null && errorCode.isEmpty) {
      throwInvalid(debandInvalid, 'errorCode');
    }
    if (appliedFilter && filterGraph.isEmpty) {
      throwInvalid(debandInvalid, 'filterGraph');
    }
    if (!appliedFilter && filterGraph.isNotEmpty) {
      throwInvalid(debandInvalid, 'filterGraph');
    }
    if (appliedFilter && pixelsUnchanged) {
      throwInvalid(debandInvalid, 'pixelsUnchanged');
    }
    if (!appliedFilter && !pixelsUnchanged) {
      throwInvalid(debandInvalid, 'pixelsUnchanged');
    }
    if (reportOnly && appliedFilter) {
      throwInvalid(debandInvalid, 'appliedFilter');
    }
    _requireLegalThreshold('planeThr1', planeThr1);
    _requireLegalThreshold('planeThr2', planeThr2);
    _requireLegalThreshold('planeThr3', planeThr3);
    _requireLegalThreshold('planeThr4', planeThr4);
    requireIntInRange(
      range,
      'range',
      code: debandInvalid,
      min: debandMinRange,
      max: debandMaxRange,
    );
    requireIntInRange(
      frameCount,
      'frameCount',
      code: debandInvalid,
      min: 2,
      max: debandMaxFrameCount,
    );
    if (appliedFilter) {
      if (filterNames.length != 1 || filterNames.first != 'deband') {
        throwInvalid(debandInvalid, 'filterNames');
      }
    } else if (filterNames.isNotEmpty) {
      throwInvalid(debandInvalid, 'filterNames');
    }
    return DebandPlan._(
      ok: ok,
      errorCode: errorCode,
      request: request,
      preset: preset,
      filterGraph: filterGraph,
      filterNames: List<String>.unmodifiable(filterNames),
      planeThr1: planeThr1,
      planeThr2: planeThr2,
      planeThr3: planeThr3,
      planeThr4: planeThr4,
      range: range,
      blur: blur,
      coupling: coupling,
      thresholdClamped: thresholdClamped,
      rangeClamped: rangeClamped,
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: frameCount,
      diagnostics: List<DebandDiagnostic>.unmodifiable(diagnostics),
    );
  }

  const DebandPlan._({
    required this.ok,
    required this.errorCode,
    required this.request,
    required this.preset,
    required this.filterGraph,
    required this.filterNames,
    required this.planeThr1,
    required this.planeThr2,
    required this.planeThr3,
    required this.planeThr4,
    required this.range,
    required this.blur,
    required this.coupling,
    required this.thresholdClamped,
    required this.rangeClamped,
    required this.appliedFilter,
    required this.reportOnly,
    required this.pixelsUnchanged,
    required this.frameCount,
    required this.diagnostics,
  });

  static const jsonKeys = <String>[
    'appliedFilter',
    'blur',
    'coupling',
    'diagnostics',
    'errorCode',
    'filterGraph',
    'filterNames',
    'frameCount',
    'ok',
    'pixelsUnchanged',
    'planeThr1',
    'planeThr2',
    'planeThr3',
    'planeThr4',
    'preset',
    'range',
    'rangeClamped',
    'reportOnly',
    'request',
    'schemaVersion',
    'thresholdClamped',
  ];

  final bool ok;
  final String? errorCode;
  final DebandRequest request;
  final DebandPreset preset;
  final String filterGraph;
  final List<String> filterNames;
  final double planeThr1;
  final double planeThr2;
  final double planeThr3;
  final double planeThr4;
  final int range;
  final bool blur;
  final bool coupling;
  final bool thresholdClamped;
  final bool rangeClamped;
  final bool appliedFilter;
  final bool reportOnly;
  final bool pixelsUnchanged;
  final int frameCount;
  final List<DebandDiagnostic> diagnostics;

  String get presetId => preset.id.id;

  Map<String, dynamic> toJson() => {
    'appliedFilter': appliedFilter,
    'blur': blur,
    'coupling': coupling,
    'diagnostics': [for (final item in diagnostics) item.toJson()],
    'errorCode': errorCode,
    'filterGraph': filterGraph,
    'filterNames': List<String>.from(filterNames),
    'frameCount': frameCount,
    'ok': ok,
    'pixelsUnchanged': pixelsUnchanged,
    'planeThr1': planeThr1,
    'planeThr2': planeThr2,
    'planeThr3': planeThr3,
    'planeThr4': planeThr4,
    'preset': preset.toJson(),
    'range': range,
    'rangeClamped': rangeClamped,
    'reportOnly': reportOnly,
    'request': request.toJson(),
    'schemaVersion': debandSchemaVersion,
    'thresholdClamped': thresholdClamped,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => debandCanonicalHash(toJson());

  factory DebandPlan.fromJson(Map<String, dynamic> json) {
    final schema = requireNonEmptyString(
      json['schemaVersion'],
      'schemaVersion',
      code: debandInvalid,
    );
    if (schema != debandSchemaVersion) {
      throwInvalid(debandInvalid, 'schemaVersion');
    }
    final ok = json['ok'];
    if (ok is! bool) {
      throwInvalid(debandInvalid, 'ok');
    }
    final appliedFilter = json['appliedFilter'];
    if (appliedFilter is! bool) {
      throwInvalid(debandInvalid, 'appliedFilter');
    }
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(debandInvalid, 'reportOnly');
    }
    final pixelsUnchanged = json['pixelsUnchanged'];
    if (pixelsUnchanged is! bool) {
      throwInvalid(debandInvalid, 'pixelsUnchanged');
    }
    final thresholdClamped = json['thresholdClamped'];
    if (thresholdClamped is! bool) {
      throwInvalid(debandInvalid, 'thresholdClamped');
    }
    final rangeClamped = json['rangeClamped'];
    if (rangeClamped is! bool) {
      throwInvalid(debandInvalid, 'rangeClamped');
    }
    final blur = json['blur'];
    if (blur is! bool) {
      throwInvalid(debandInvalid, 'blur');
    }
    final coupling = json['coupling'];
    if (coupling is! bool) {
      throwInvalid(debandInvalid, 'coupling');
    }
    final rawError = json['errorCode'];
    final errorCode = rawError == null
        ? null
        : requireNonEmptyString(rawError, 'errorCode', code: debandInvalid);
    final rawNames = requireList(
      json['filterNames'],
      'filterNames',
      code: debandInvalid,
    );
    final filterNames = <String>[
      for (var i = 0; i < rawNames.length; i++)
        requireNonEmptyString(
          rawNames[i],
          'filterNames[$i]',
          code: debandInvalid,
        ),
    ];
    final rawDiagnostics = requireList(
      json['diagnostics'],
      'diagnostics',
      code: debandInvalid,
    );
    return DebandPlan(
      ok: ok,
      errorCode: errorCode,
      request: DebandRequest.fromJson(
        requireObject(json['request'], 'request', code: debandInvalid),
      ),
      preset: DebandPreset.fromJson(
        requireObject(json['preset'], 'preset', code: debandInvalid),
      ),
      filterGraph: json['filterGraph'] is String
          ? json['filterGraph'] as String
          : throwInvalid(debandInvalid, 'filterGraph'),
      filterNames: filterNames,
      planeThr1: requireFinite(
        json['planeThr1'],
        'planeThr1',
        code: debandInvalid,
      ),
      planeThr2: requireFinite(
        json['planeThr2'],
        'planeThr2',
        code: debandInvalid,
      ),
      planeThr3: requireFinite(
        json['planeThr3'],
        'planeThr3',
        code: debandInvalid,
      ),
      planeThr4: requireFinite(
        json['planeThr4'],
        'planeThr4',
        code: debandInvalid,
      ),
      range: requireIntInRange(
        json['range'],
        'range',
        code: debandInvalid,
        min: debandMinRange,
        max: debandMaxRange,
      ),
      blur: blur,
      coupling: coupling,
      thresholdClamped: thresholdClamped,
      rangeClamped: rangeClamped,
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: requireIntInRange(
        json['frameCount'],
        'frameCount',
        code: debandInvalid,
        min: 2,
        max: debandMaxFrameCount,
      ),
      diagnostics: [
        for (var i = 0; i < rawDiagnostics.length; i++)
          DebandDiagnostic.fromJson(
            requireObject(
              rawDiagnostics[i],
              'diagnostics[$i]',
              code: debandInvalid,
            ),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DebandPlan && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

void _requireLegalThreshold(String path, double value) {
  requireFiniteNumber(value, path, code: debandInvalid);
  if (value < debandMinThreshold || value > debandMaxThreshold) {
    throwInvalid(debandInvalid, path);
  }
}

/// Rounded frame count implied by [durationSeconds] × [frameRate].
int countDebandFrames({
  required double durationSeconds,
  required double frameRate,
}) {
  requireFiniteNumber(durationSeconds, 'durationSeconds', code: debandInvalid);
  requireFiniteNumber(frameRate, 'frameRate', code: debandInvalid);
  final product = durationSeconds * frameRate;
  if (!product.isFinite || product > debandMaxSafeInt) {
    throwInvalid(debandInvalid, 'frameCount');
  }
  return product.round();
}
