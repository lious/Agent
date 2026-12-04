/// Request, diagnostics and plan types for the Increment 30.03
/// deblock planner. Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'deblock_codes.dart';
import 'deblock_hash.dart';
import 'deblock_preset.dart';

export 'deblock_hash.dart' show deblockCanonicalHash;
export 'deblock_preset.dart' show DeblockFilterType;

/// Clamp a `block` into the inclusive FFmpeg 7.1.5 range `[4, 512]`.
int clampDeblockBlock(int block) {
  if (block < deblockMinBlock) return deblockMinBlock;
  if (block > deblockMaxBlock) return deblockMaxBlock;
  return block;
}

/// Clamp a finite `alpha` / `beta` / `gamma` / `delta` into the
/// inclusive FFmpeg 7.1.5 range `[0, 1]`.
double clampDeblockThreshold(double threshold, String path) {
  requireFiniteNumber(threshold, path, code: deblockInvalid);
  if (threshold < deblockMinThreshold) return deblockMinThreshold;
  if (threshold > deblockMaxThreshold) return deblockMaxThreshold;
  return threshold;
}

/// Clamp a `planes` mask into the inclusive FFmpeg 7.1.5 range
/// `[0, 15]`.
int clampDeblockPlanes(int planes) {
  if (planes < deblockMinPlanes) return deblockMinPlanes;
  if (planes > deblockMaxPlanes) return deblockMaxPlanes;
  return planes;
}

/// Immutable planner input for Increment 30.03.
///
/// Accepts a catalog preset id plus optional filter / block /
/// threshold / planes overrides. Numeric overrides are clamped
/// into the documented FFmpeg-legal ranges; this type never invents
/// a block-artifact detection intensity.
final class DeblockRequest {
  factory DeblockRequest({
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    required String presetId,
    String? filter,
    int? block,
    double? alpha,
    double? beta,
    double? gamma,
    double? delta,
    int? planes,
  }) {
    requireIntInRange(
      width,
      'width',
      code: deblockInvalid,
      min: 1,
      max: deblockMaxDimension,
    );
    requireIntInRange(
      height,
      'height',
      code: deblockInvalid,
      min: 1,
      max: deblockMaxDimension,
    );
    requireFiniteNumber(frameRate, 'frameRate', code: deblockInvalid);
    if (frameRate < deblockMinFrameRate || frameRate > deblockMaxFrameRate) {
      throwInvalid(deblockInvalid, 'frameRate');
    }
    requireFiniteNumber(
      durationSeconds,
      'durationSeconds',
      code: deblockInvalid,
    );
    if (durationSeconds < deblockMinDurationSeconds ||
        durationSeconds > deblockMaxDurationSeconds) {
      throwInvalid(deblockInvalid, 'durationSeconds');
    }
    final frames = countDeblockFrames(
      durationSeconds: durationSeconds,
      frameRate: frameRate,
    );
    if (frames < 2 || frames > deblockMaxFrameCount) {
      throwInvalid(deblockInvalid, 'frameCount');
    }
    DeblockPresetId.fromId(presetId);
    if (filter != null) {
      DeblockFilterType.fromId(filter);
    }
    if (alpha != null) {
      requireFiniteNumber(alpha, 'alpha', code: deblockInvalid);
    }
    if (beta != null) {
      requireFiniteNumber(beta, 'beta', code: deblockInvalid);
    }
    if (gamma != null) {
      requireFiniteNumber(gamma, 'gamma', code: deblockInvalid);
    }
    if (delta != null) {
      requireFiniteNumber(delta, 'delta', code: deblockInvalid);
    }
    if (block != null) {
      requireIntInRange(
        block,
        'block',
        code: deblockInvalid,
        min: -deblockMaxSafeInt,
        max: deblockMaxSafeInt,
      );
    }
    if (planes != null) {
      requireIntInRange(
        planes,
        'planes',
        code: deblockInvalid,
        min: -deblockMaxSafeInt,
        max: deblockMaxSafeInt,
      );
    }
    return DeblockRequest._(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: presetId,
      filter: filter,
      block: block,
      alpha: alpha,
      beta: beta,
      gamma: gamma,
      delta: delta,
      planes: planes,
    );
  }

  const DeblockRequest._({
    required this.width,
    required this.height,
    required this.frameRate,
    required this.durationSeconds,
    required this.presetId,
    required this.filter,
    required this.block,
    required this.alpha,
    required this.beta,
    required this.gamma,
    required this.delta,
    required this.planes,
  });

  static const jsonKeys = <String>[
    'alpha',
    'beta',
    'block',
    'delta',
    'durationSeconds',
    'filter',
    'frameRate',
    'gamma',
    'height',
    'planes',
    'presetId',
    'width',
  ];

  final int width;
  final int height;
  final double frameRate;
  final double durationSeconds;
  final String presetId;

  /// Optional caller `filter` (`weak` or `strong`, pre-resolution).
  /// Null means use the catalog preset.
  final String? filter;

  /// Optional caller `block` (pre-clamp).
  final int? block;

  /// Optional caller `alpha` (pre-clamp).
  final double? alpha;

  /// Optional caller `beta` (pre-clamp).
  final double? beta;

  /// Optional caller `gamma` (pre-clamp).
  final double? gamma;

  /// Optional caller `delta` (pre-clamp).
  final double? delta;

  /// Optional caller `planes` (pre-clamp).
  final int? planes;

  /// Frame count implied by duration × frame rate, rounded to nearest.
  int get frameCount => countDeblockFrames(
    durationSeconds: durationSeconds,
    frameRate: frameRate,
  );

  Map<String, dynamic> toJson() => {
    'alpha': alpha,
    'beta': beta,
    'block': block,
    'delta': delta,
    'durationSeconds': durationSeconds,
    'filter': filter,
    'frameRate': frameRate,
    'gamma': gamma,
    'height': height,
    'planes': planes,
    'presetId': presetId,
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => deblockCanonicalHash(toJson());

  factory DeblockRequest.fromJson(Map<String, dynamic> json) {
    return DeblockRequest(
      width: requireIntInRange(
        json['width'],
        'width',
        code: deblockInvalid,
        min: 1,
        max: deblockMaxDimension,
      ),
      height: requireIntInRange(
        json['height'],
        'height',
        code: deblockInvalid,
        min: 1,
        max: deblockMaxDimension,
      ),
      frameRate: requireFinite(
        json['frameRate'],
        'frameRate',
        code: deblockInvalid,
      ),
      durationSeconds: requireFinite(
        json['durationSeconds'],
        'durationSeconds',
        code: deblockInvalid,
      ),
      presetId: requireNonEmptyString(
        json['presetId'],
        'presetId',
        code: deblockInvalid,
      ),
      filter: _optionalFilter(json['filter'], 'filter'),
      block: _optionalInt(json['block'], 'block'),
      alpha: _optionalFinite(json['alpha'], 'alpha'),
      beta: _optionalFinite(json['beta'], 'beta'),
      gamma: _optionalFinite(json['gamma'], 'gamma'),
      delta: _optionalFinite(json['delta'], 'delta'),
      planes: _optionalInt(json['planes'], 'planes'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DeblockRequest && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

int? _optionalInt(Object? value, String path) {
  if (value == null) return null;
  return requireIntInRange(
    value,
    path,
    code: deblockInvalid,
    min: -deblockMaxSafeInt,
    max: deblockMaxSafeInt,
  );
}

double? _optionalFinite(Object? value, String path) {
  if (value == null) return null;
  return requireFinite(value, path, code: deblockInvalid);
}

String? _optionalFilter(Object? value, String path) {
  if (value == null) return null;
  return DeblockFilterType.fromId(
    requireNonEmptyString(value, path, code: deblockInvalid),
    path,
  ).id;
}

/// Diagnostic severity on a deblock plan.
enum DeblockSeverity { info, warning, error }

/// A single planner diagnostic with a stable [code] and bilingual
/// messages.
final class DeblockDiagnostic {
  factory DeblockDiagnostic({
    required String code,
    required DeblockSeverity severity,
    required String messageZh,
    required String messageEn,
  }) {
    if (code.isEmpty) {
      throwInvalid(deblockInvalid, 'code');
    }
    if (messageZh.isEmpty) {
      throwInvalid(deblockInvalid, 'messageZh');
    }
    if (messageEn.isEmpty) {
      throwInvalid(deblockInvalid, 'messageEn');
    }
    return DeblockDiagnostic._(
      code: code,
      severity: severity,
      messageZh: messageZh,
      messageEn: messageEn,
    );
  }

  const DeblockDiagnostic._({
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
  final DeblockSeverity severity;
  final String messageZh;
  final String messageEn;

  Map<String, dynamic> toJson() => {
    'code': code,
    'messageEn': messageEn,
    'messageZh': messageZh,
    'severity': severity.name,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => deblockCanonicalHash(toJson());

  factory DeblockDiagnostic.fromJson(Map<String, dynamic> json) {
    return DeblockDiagnostic(
      code: requireNonEmptyString(json['code'], 'code', code: deblockInvalid),
      severity: requireEnum(
        json['severity'],
        'severity',
        DeblockSeverity.values,
        code: deblockInvalid,
      ),
      messageZh: requireNonEmptyString(
        json['messageZh'],
        'messageZh',
        code: deblockInvalid,
      ),
      messageEn: requireNonEmptyString(
        json['messageEn'],
        'messageEn',
        code: deblockInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DeblockDiagnostic && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable result of [DeblockPlanner.plan].
///
/// Never carries a block-artifact detection intensity; only the
/// caller-supplied (or catalogued) type / block / threshold /
/// planes contract plus the compiled `deblock` graph.
final class DeblockPlan {
  factory DeblockPlan({
    required bool ok,
    String? errorCode,
    required DeblockRequest request,
    required DeblockPreset preset,
    required String filterGraph,
    required List<String> filterNames,
    required DeblockFilterType filter,
    required int block,
    required double alpha,
    required double beta,
    required double gamma,
    required double delta,
    required int planes,
    required bool blockClamped,
    required bool thresholdClamped,
    required bool planesClamped,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required int frameCount,
    required List<DeblockDiagnostic> diagnostics,
  }) {
    if (ok && errorCode != null) {
      throwInvalid(deblockInvalid, 'errorCode');
    }
    if (!ok && errorCode != null && errorCode.isEmpty) {
      throwInvalid(deblockInvalid, 'errorCode');
    }
    if (appliedFilter && filterGraph.isEmpty) {
      throwInvalid(deblockInvalid, 'filterGraph');
    }
    if (!appliedFilter && filterGraph.isNotEmpty) {
      throwInvalid(deblockInvalid, 'filterGraph');
    }
    if (appliedFilter && pixelsUnchanged) {
      throwInvalid(deblockInvalid, 'pixelsUnchanged');
    }
    if (!appliedFilter && !pixelsUnchanged) {
      throwInvalid(deblockInvalid, 'pixelsUnchanged');
    }
    if (reportOnly && appliedFilter) {
      throwInvalid(deblockInvalid, 'appliedFilter');
    }
    _requireLegalThreshold('alpha', alpha);
    _requireLegalThreshold('beta', beta);
    _requireLegalThreshold('gamma', gamma);
    _requireLegalThreshold('delta', delta);
    requireIntInRange(
      block,
      'block',
      code: deblockInvalid,
      min: deblockMinBlock,
      max: deblockMaxBlock,
    );
    requireIntInRange(
      planes,
      'planes',
      code: deblockInvalid,
      min: deblockMinPlanes,
      max: deblockMaxPlanes,
    );
    requireIntInRange(
      frameCount,
      'frameCount',
      code: deblockInvalid,
      min: 2,
      max: deblockMaxFrameCount,
    );
    if (appliedFilter) {
      if (filterNames.length != 1 || filterNames.first != 'deblock') {
        throwInvalid(deblockInvalid, 'filterNames');
      }
    } else if (filterNames.isNotEmpty) {
      throwInvalid(deblockInvalid, 'filterNames');
    }
    return DeblockPlan._(
      ok: ok,
      errorCode: errorCode,
      request: request,
      preset: preset,
      filterGraph: filterGraph,
      filterNames: List<String>.unmodifiable(filterNames),
      filter: filter,
      block: block,
      alpha: alpha,
      beta: beta,
      gamma: gamma,
      delta: delta,
      planes: planes,
      blockClamped: blockClamped,
      thresholdClamped: thresholdClamped,
      planesClamped: planesClamped,
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: frameCount,
      diagnostics: List<DeblockDiagnostic>.unmodifiable(diagnostics),
    );
  }

  const DeblockPlan._({
    required this.ok,
    required this.errorCode,
    required this.request,
    required this.preset,
    required this.filterGraph,
    required this.filterNames,
    required this.filter,
    required this.block,
    required this.alpha,
    required this.beta,
    required this.gamma,
    required this.delta,
    required this.planes,
    required this.blockClamped,
    required this.thresholdClamped,
    required this.planesClamped,
    required this.appliedFilter,
    required this.reportOnly,
    required this.pixelsUnchanged,
    required this.frameCount,
    required this.diagnostics,
  });

  static const jsonKeys = <String>[
    'alpha',
    'appliedFilter',
    'beta',
    'block',
    'blockClamped',
    'delta',
    'diagnostics',
    'errorCode',
    'filter',
    'filterGraph',
    'filterNames',
    'frameCount',
    'gamma',
    'ok',
    'pixelsUnchanged',
    'planes',
    'planesClamped',
    'preset',
    'reportOnly',
    'request',
    'schemaVersion',
    'thresholdClamped',
  ];

  final bool ok;
  final String? errorCode;
  final DeblockRequest request;
  final DeblockPreset preset;
  final String filterGraph;
  final List<String> filterNames;
  final DeblockFilterType filter;
  final int block;
  final double alpha;
  final double beta;
  final double gamma;
  final double delta;
  final int planes;
  final bool blockClamped;
  final bool thresholdClamped;
  final bool planesClamped;
  final bool appliedFilter;
  final bool reportOnly;
  final bool pixelsUnchanged;
  final int frameCount;
  final List<DeblockDiagnostic> diagnostics;

  String get presetId => preset.id.id;

  Map<String, dynamic> toJson() => {
    'alpha': alpha,
    'appliedFilter': appliedFilter,
    'beta': beta,
    'block': block,
    'blockClamped': blockClamped,
    'delta': delta,
    'diagnostics': [for (final item in diagnostics) item.toJson()],
    'errorCode': errorCode,
    'filter': filter.id,
    'filterGraph': filterGraph,
    'filterNames': List<String>.from(filterNames),
    'frameCount': frameCount,
    'gamma': gamma,
    'ok': ok,
    'pixelsUnchanged': pixelsUnchanged,
    'planes': planes,
    'planesClamped': planesClamped,
    'preset': preset.toJson(),
    'reportOnly': reportOnly,
    'request': request.toJson(),
    'schemaVersion': deblockSchemaVersion,
    'thresholdClamped': thresholdClamped,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => deblockCanonicalHash(toJson());

  factory DeblockPlan.fromJson(Map<String, dynamic> json) {
    final schema = requireNonEmptyString(
      json['schemaVersion'],
      'schemaVersion',
      code: deblockInvalid,
    );
    if (schema != deblockSchemaVersion) {
      throwInvalid(deblockInvalid, 'schemaVersion');
    }
    final ok = json['ok'];
    if (ok is! bool) {
      throwInvalid(deblockInvalid, 'ok');
    }
    final appliedFilter = json['appliedFilter'];
    if (appliedFilter is! bool) {
      throwInvalid(deblockInvalid, 'appliedFilter');
    }
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(deblockInvalid, 'reportOnly');
    }
    final pixelsUnchanged = json['pixelsUnchanged'];
    if (pixelsUnchanged is! bool) {
      throwInvalid(deblockInvalid, 'pixelsUnchanged');
    }
    final blockClamped = json['blockClamped'];
    if (blockClamped is! bool) {
      throwInvalid(deblockInvalid, 'blockClamped');
    }
    final thresholdClamped = json['thresholdClamped'];
    if (thresholdClamped is! bool) {
      throwInvalid(deblockInvalid, 'thresholdClamped');
    }
    final planesClamped = json['planesClamped'];
    if (planesClamped is! bool) {
      throwInvalid(deblockInvalid, 'planesClamped');
    }
    final rawError = json['errorCode'];
    final errorCode = rawError == null
        ? null
        : requireNonEmptyString(rawError, 'errorCode', code: deblockInvalid);
    final rawNames = requireList(
      json['filterNames'],
      'filterNames',
      code: deblockInvalid,
    );
    final filterNames = <String>[
      for (var i = 0; i < rawNames.length; i++)
        requireNonEmptyString(
          rawNames[i],
          'filterNames[$i]',
          code: deblockInvalid,
        ),
    ];
    final rawDiagnostics = requireList(
      json['diagnostics'],
      'diagnostics',
      code: deblockInvalid,
    );
    return DeblockPlan(
      ok: ok,
      errorCode: errorCode,
      request: DeblockRequest.fromJson(
        requireObject(json['request'], 'request', code: deblockInvalid),
      ),
      preset: DeblockPreset.fromJson(
        requireObject(json['preset'], 'preset', code: deblockInvalid),
      ),
      filterGraph: json['filterGraph'] is String
          ? json['filterGraph'] as String
          : throwInvalid(deblockInvalid, 'filterGraph'),
      filterNames: filterNames,
      filter: DeblockFilterType.fromId(
        requireNonEmptyString(json['filter'], 'filter', code: deblockInvalid),
      ),
      block: requireIntInRange(
        json['block'],
        'block',
        code: deblockInvalid,
        min: deblockMinBlock,
        max: deblockMaxBlock,
      ),
      alpha: requireFinite(json['alpha'], 'alpha', code: deblockInvalid),
      beta: requireFinite(json['beta'], 'beta', code: deblockInvalid),
      gamma: requireFinite(json['gamma'], 'gamma', code: deblockInvalid),
      delta: requireFinite(json['delta'], 'delta', code: deblockInvalid),
      planes: requireIntInRange(
        json['planes'],
        'planes',
        code: deblockInvalid,
        min: deblockMinPlanes,
        max: deblockMaxPlanes,
      ),
      blockClamped: blockClamped,
      thresholdClamped: thresholdClamped,
      planesClamped: planesClamped,
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: requireIntInRange(
        json['frameCount'],
        'frameCount',
        code: deblockInvalid,
        min: 2,
        max: deblockMaxFrameCount,
      ),
      diagnostics: [
        for (var i = 0; i < rawDiagnostics.length; i++)
          DeblockDiagnostic.fromJson(
            requireObject(
              rawDiagnostics[i],
              'diagnostics[$i]',
              code: deblockInvalid,
            ),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DeblockPlan && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

void _requireLegalThreshold(String path, double value) {
  requireFiniteNumber(value, path, code: deblockInvalid);
  if (value < deblockMinThreshold || value > deblockMaxThreshold) {
    throwInvalid(deblockInvalid, path);
  }
}

/// Rounded frame count implied by [durationSeconds] × [frameRate].
int countDeblockFrames({
  required double durationSeconds,
  required double frameRate,
}) {
  requireFiniteNumber(durationSeconds, 'durationSeconds', code: deblockInvalid);
  requireFiniteNumber(frameRate, 'frameRate', code: deblockInvalid);
  final product = durationSeconds * frameRate;
  if (!product.isFinite || product > deblockMaxSafeInt) {
    throwInvalid(deblockInvalid, 'frameCount');
  }
  return product.round();
}
