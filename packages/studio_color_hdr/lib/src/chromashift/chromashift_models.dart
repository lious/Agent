/// Request, diagnostics and plan types for the Increment 33.03
/// chroma-shift planner. Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'chromashift_codes.dart';
import 'chromashift_hash.dart';
import 'chromashift_preset.dart';

export 'chromashift_hash.dart' show chromashiftCanonicalHash;

/// Whether an integer shift sits inside the inclusive FFmpeg
/// 7.1.5 range `[-255, 255]`.
bool isLegalChromashiftShift(int shift) {
  return shift >= chromashiftMinShift && shift <= chromashiftMaxShift;
}

/// Whether [edge] is one of the two FFmpeg 7.1.5 tokens.
bool isLegalChromashiftEdge(String edge) {
  return edge == ChromashiftEdge.smear.id || edge == ChromashiftEdge.wrap.id;
}

/// Immutable planner input for Increment 33.03.
///
/// Accepts a catalog preset id and/or caller `cbh` / `cbv` / `crh`
/// / `crv` (plus an optional `edge` override). This type never
/// invents an automatic chromatic-aberration detection. An unknown
/// preset id or out-of-range parameter is stored as given so
/// [ChromashiftPlanner.plan] can return [invalidChromashiftSpec]
/// or [insufficientChromashiftSpec] plus an empty graph; it is not
/// rejected here (except illegal frame geometry and empty tokens).
final class ChromashiftRequest {
  factory ChromashiftRequest({
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    String? presetId,
    int? cbh,
    int? cbv,
    int? crh,
    int? crv,
    String? edge,
  }) {
    requireIntInRange(
      width,
      'width',
      code: chromashiftInvalid,
      min: 1,
      max: chromashiftMaxDimension,
    );
    requireIntInRange(
      height,
      'height',
      code: chromashiftInvalid,
      min: 1,
      max: chromashiftMaxDimension,
    );
    requireFiniteNumber(frameRate, 'frameRate', code: chromashiftInvalid);
    if (frameRate < chromashiftMinFrameRate ||
        frameRate > chromashiftMaxFrameRate) {
      throwInvalid(chromashiftInvalid, 'frameRate');
    }
    requireFiniteNumber(
      durationSeconds,
      'durationSeconds',
      code: chromashiftInvalid,
    );
    if (durationSeconds < chromashiftMinDurationSeconds ||
        durationSeconds > chromashiftMaxDurationSeconds) {
      throwInvalid(chromashiftInvalid, 'durationSeconds');
    }
    final frames = countChromashiftFrames(
      durationSeconds: durationSeconds,
      frameRate: frameRate,
    );
    if (frames < 2 || frames > chromashiftMaxFrameCount) {
      throwInvalid(chromashiftInvalid, 'frameCount');
    }
    if (presetId != null && presetId.isEmpty) {
      throwInvalid(chromashiftInvalid, 'presetId');
    }
    if (cbh != null) {
      requireIntInRange(
        cbh,
        'cbh',
        code: chromashiftInvalid,
        min: -chromashiftMaxSafeInt,
        max: chromashiftMaxSafeInt,
      );
    }
    if (cbv != null) {
      requireIntInRange(
        cbv,
        'cbv',
        code: chromashiftInvalid,
        min: -chromashiftMaxSafeInt,
        max: chromashiftMaxSafeInt,
      );
    }
    if (crh != null) {
      requireIntInRange(
        crh,
        'crh',
        code: chromashiftInvalid,
        min: -chromashiftMaxSafeInt,
        max: chromashiftMaxSafeInt,
      );
    }
    if (crv != null) {
      requireIntInRange(
        crv,
        'crv',
        code: chromashiftInvalid,
        min: -chromashiftMaxSafeInt,
        max: chromashiftMaxSafeInt,
      );
    }
    if (edge != null && edge.isEmpty) {
      throwInvalid(chromashiftInvalid, 'edge');
    }
    return ChromashiftRequest._(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: presetId,
      cbh: cbh,
      cbv: cbv,
      crh: crh,
      crv: crv,
      edge: edge,
    );
  }

  const ChromashiftRequest._({
    required this.width,
    required this.height,
    required this.frameRate,
    required this.durationSeconds,
    required this.presetId,
    required this.cbh,
    required this.cbv,
    required this.crh,
    required this.crv,
    required this.edge,
  });

  static const jsonKeys = <String>[
    'cbh',
    'cbv',
    'crh',
    'crv',
    'durationSeconds',
    'edge',
    'frameRate',
    'height',
    'presetId',
    'width',
  ];

  final int width;
  final int height;
  final double frameRate;
  final double durationSeconds;

  /// Optional catalog identifier. Null means plan from caller
  /// shifts (and optional `edge`) alone. Unknown ids are kept so
  /// the planner can return [invalidChromashiftSpec].
  final String? presetId;

  /// Optional caller `cbh` (pre-validation).
  final int? cbh;

  /// Optional caller `cbv` (pre-validation).
  final int? cbv;

  /// Optional caller `crh` (pre-validation).
  final int? crh;

  /// Optional caller `crv` (pre-validation).
  final int? crv;

  /// Optional caller `edge` token (pre-validation).
  final String? edge;

  /// Frame count implied by duration × frame rate, rounded to nearest.
  int get frameCount => countChromashiftFrames(
    durationSeconds: durationSeconds,
    frameRate: frameRate,
  );

  Map<String, dynamic> toJson() => {
    'cbh': cbh,
    'cbv': cbv,
    'crh': crh,
    'crv': crv,
    'durationSeconds': durationSeconds,
    'edge': edge,
    'frameRate': frameRate,
    'height': height,
    'presetId': presetId,
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => chromashiftCanonicalHash(toJson());

  factory ChromashiftRequest.fromJson(Map<String, dynamic> json) {
    return ChromashiftRequest(
      width: requireIntInRange(
        json['width'],
        'width',
        code: chromashiftInvalid,
        min: 1,
        max: chromashiftMaxDimension,
      ),
      height: requireIntInRange(
        json['height'],
        'height',
        code: chromashiftInvalid,
        min: 1,
        max: chromashiftMaxDimension,
      ),
      frameRate: requireFinite(
        json['frameRate'],
        'frameRate',
        code: chromashiftInvalid,
      ),
      durationSeconds: requireFinite(
        json['durationSeconds'],
        'durationSeconds',
        code: chromashiftInvalid,
      ),
      presetId: _optionalNonEmpty(json['presetId'], 'presetId'),
      cbh: _optionalInt(json['cbh'], 'cbh'),
      cbv: _optionalInt(json['cbv'], 'cbv'),
      crh: _optionalInt(json['crh'], 'crh'),
      crv: _optionalInt(json['crv'], 'crv'),
      edge: _optionalNonEmpty(json['edge'], 'edge'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChromashiftRequest && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

int? _optionalInt(Object? value, String path) {
  if (value == null) return null;
  return requireIntInRange(
    value,
    path,
    code: chromashiftInvalid,
    min: -chromashiftMaxSafeInt,
    max: chromashiftMaxSafeInt,
  );
}

String? _optionalNonEmpty(Object? value, String path) {
  if (value == null) return null;
  return requireNonEmptyString(value, path, code: chromashiftInvalid);
}

/// Diagnostic severity on a chromashift plan.
enum ChromashiftSeverity { info, warning, error }

/// A single planner diagnostic with a stable [code] and bilingual
/// messages.
final class ChromashiftDiagnostic {
  factory ChromashiftDiagnostic({
    required String code,
    required ChromashiftSeverity severity,
    required String messageZh,
    required String messageEn,
  }) {
    if (code.isEmpty) {
      throwInvalid(chromashiftInvalid, 'code');
    }
    if (messageZh.isEmpty) {
      throwInvalid(chromashiftInvalid, 'messageZh');
    }
    if (messageEn.isEmpty) {
      throwInvalid(chromashiftInvalid, 'messageEn');
    }
    return ChromashiftDiagnostic._(
      code: code,
      severity: severity,
      messageZh: messageZh,
      messageEn: messageEn,
    );
  }

  const ChromashiftDiagnostic._({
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
  final ChromashiftSeverity severity;
  final String messageZh;
  final String messageEn;

  Map<String, dynamic> toJson() => {
    'code': code,
    'messageEn': messageEn,
    'messageZh': messageZh,
    'severity': severity.name,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => chromashiftCanonicalHash(toJson());

  factory ChromashiftDiagnostic.fromJson(Map<String, dynamic> json) {
    return ChromashiftDiagnostic(
      code: requireNonEmptyString(
        json['code'],
        'code',
        code: chromashiftInvalid,
      ),
      severity: requireEnum(
        json['severity'],
        'severity',
        ChromashiftSeverity.values,
        code: chromashiftInvalid,
      ),
      messageZh: requireNonEmptyString(
        json['messageZh'],
        'messageZh',
        code: chromashiftInvalid,
      ),
      messageEn: requireNonEmptyString(
        json['messageEn'],
        'messageEn',
        code: chromashiftInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChromashiftDiagnostic && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable result of [ChromashiftPlanner.plan].
///
/// Never carries an automatic chromatic-aberration detection
/// score; only the caller-supplied (or catalogued) `cbh` / `cbv` /
/// `crh` / `crv` / `edge` contract plus the compiled `chromashift`
/// graph (or an empty graph on [invalidChromashiftSpec] /
/// [insufficientChromashiftSpec] / `report_only`).
final class ChromashiftPlan {
  factory ChromashiftPlan({
    required bool ok,
    String? errorCode,
    required ChromashiftRequest request,
    required ChromashiftPreset? preset,
    required String filterGraph,
    required List<String> filterNames,
    required int? cbh,
    required int? cbv,
    required int? crh,
    required int? crv,
    required String? edge,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required int frameCount,
    required List<ChromashiftDiagnostic> diagnostics,
  }) {
    if (ok && errorCode != null) {
      throwInvalid(chromashiftInvalid, 'errorCode');
    }
    if (!ok && errorCode != null && errorCode.isEmpty) {
      throwInvalid(chromashiftInvalid, 'errorCode');
    }
    if (appliedFilter && filterGraph.isEmpty) {
      throwInvalid(chromashiftInvalid, 'filterGraph');
    }
    if (!appliedFilter && filterGraph.isNotEmpty) {
      throwInvalid(chromashiftInvalid, 'filterGraph');
    }
    if (appliedFilter && pixelsUnchanged) {
      throwInvalid(chromashiftInvalid, 'pixelsUnchanged');
    }
    if (!appliedFilter && !pixelsUnchanged) {
      throwInvalid(chromashiftInvalid, 'pixelsUnchanged');
    }
    if (reportOnly && appliedFilter) {
      throwInvalid(chromashiftInvalid, 'appliedFilter');
    }
    if (appliedFilter) {
      if (filterGraph.contains('format=yuv420p') ||
          filterGraph.contains('enable=') ||
          filterGraph == 'chromashift' ||
          filterGraph.endsWith(']chromashift') ||
          !filterGraph.contains('chromashift=')) {
        throwInvalid(chromashiftInvalid, 'filterGraph');
      }
      if (cbh == 0 && cbv == 0 && crh == 0 && crv == 0) {
        throwInvalid(chromashiftInvalid, 'filterGraph');
      }
    }
    if (ok) {
      _requireLegalShift('cbh', cbh);
      _requireLegalShift('cbv', cbv);
      _requireLegalShift('crh', crh);
      _requireLegalShift('crv', crv);
      if (edge == null || !isLegalChromashiftEdge(edge)) {
        throwInvalid(chromashiftInvalid, 'edge');
      }
    }
    requireIntInRange(
      frameCount,
      'frameCount',
      code: chromashiftInvalid,
      min: 2,
      max: chromashiftMaxFrameCount,
    );
    if (appliedFilter) {
      if (filterNames.length != 1 || filterNames.first != 'chromashift') {
        throwInvalid(chromashiftInvalid, 'filterNames');
      }
    } else if (filterNames.isNotEmpty) {
      throwInvalid(chromashiftInvalid, 'filterNames');
    }
    return ChromashiftPlan._(
      ok: ok,
      errorCode: errorCode,
      request: request,
      preset: preset,
      filterGraph: filterGraph,
      filterNames: List<String>.unmodifiable(filterNames),
      cbh: cbh,
      cbv: cbv,
      crh: crh,
      crv: crv,
      edge: edge,
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: frameCount,
      diagnostics: List<ChromashiftDiagnostic>.unmodifiable(diagnostics),
    );
  }

  const ChromashiftPlan._({
    required this.ok,
    required this.errorCode,
    required this.request,
    required this.preset,
    required this.filterGraph,
    required this.filterNames,
    required this.cbh,
    required this.cbv,
    required this.crh,
    required this.crv,
    required this.edge,
    required this.appliedFilter,
    required this.reportOnly,
    required this.pixelsUnchanged,
    required this.frameCount,
    required this.diagnostics,
  });

  static const jsonKeys = <String>[
    'appliedFilter',
    'cbh',
    'cbv',
    'crh',
    'crv',
    'diagnostics',
    'edge',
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
    'width',
  ];

  final bool ok;
  final String? errorCode;
  final ChromashiftRequest request;
  final ChromashiftPreset? preset;
  final String filterGraph;
  final List<String> filterNames;
  final int? cbh;
  final int? cbv;
  final int? crh;
  final int? crv;
  final String? edge;
  final bool appliedFilter;
  final bool reportOnly;
  final bool pixelsUnchanged;
  final int frameCount;
  final List<ChromashiftDiagnostic> diagnostics;

  /// Resolved catalog identifier, if any.
  String? get presetId => preset?.id.id ?? request.presetId;

  /// Frame width echoed on the plan (report-only frame size).
  int get width => request.width;

  /// Frame height echoed on the plan (report-only frame size).
  int get height => request.height;

  Map<String, dynamic> toJson() => {
    'appliedFilter': appliedFilter,
    'cbh': cbh,
    'cbv': cbv,
    'crh': crh,
    'crv': crv,
    'diagnostics': [for (final item in diagnostics) item.toJson()],
    'edge': edge,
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
    'schemaVersion': chromashiftSchemaVersion,
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => chromashiftCanonicalHash(toJson());

  factory ChromashiftPlan.fromJson(Map<String, dynamic> json) {
    final schema = requireNonEmptyString(
      json['schemaVersion'],
      'schemaVersion',
      code: chromashiftInvalid,
    );
    if (schema != chromashiftSchemaVersion) {
      throwInvalid(chromashiftInvalid, 'schemaVersion');
    }
    final ok = json['ok'];
    if (ok is! bool) {
      throwInvalid(chromashiftInvalid, 'ok');
    }
    final appliedFilter = json['appliedFilter'];
    if (appliedFilter is! bool) {
      throwInvalid(chromashiftInvalid, 'appliedFilter');
    }
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(chromashiftInvalid, 'reportOnly');
    }
    final pixelsUnchanged = json['pixelsUnchanged'];
    if (pixelsUnchanged is! bool) {
      throwInvalid(chromashiftInvalid, 'pixelsUnchanged');
    }
    final rawError = json['errorCode'];
    final errorCode = rawError == null
        ? null
        : requireNonEmptyString(
            rawError,
            'errorCode',
            code: chromashiftInvalid,
          );
    final rawNames = requireList(
      json['filterNames'],
      'filterNames',
      code: chromashiftInvalid,
    );
    final filterNames = <String>[
      for (var i = 0; i < rawNames.length; i++)
        requireNonEmptyString(
          rawNames[i],
          'filterNames[$i]',
          code: chromashiftInvalid,
        ),
    ];
    final rawDiagnostics = requireList(
      json['diagnostics'],
      'diagnostics',
      code: chromashiftInvalid,
    );
    final rawPreset = json['preset'];
    final request = ChromashiftRequest.fromJson(
      requireObject(json['request'], 'request', code: chromashiftInvalid),
    );
    if (json.containsKey('width') && json['width'] != request.width) {
      throwInvalid(chromashiftInvalid, 'width');
    }
    if (json.containsKey('height') && json['height'] != request.height) {
      throwInvalid(chromashiftInvalid, 'height');
    }
    return ChromashiftPlan(
      ok: ok,
      errorCode: errorCode,
      request: request,
      preset: rawPreset == null
          ? null
          : ChromashiftPreset.fromJson(
              requireObject(rawPreset, 'preset', code: chromashiftInvalid),
            ),
      filterGraph: json['filterGraph'] is String
          ? json['filterGraph'] as String
          : throwInvalid(chromashiftInvalid, 'filterGraph'),
      filterNames: filterNames,
      cbh: _optionalInt(json['cbh'], 'cbh'),
      cbv: _optionalInt(json['cbv'], 'cbv'),
      crh: _optionalInt(json['crh'], 'crh'),
      crv: _optionalInt(json['crv'], 'crv'),
      edge: _optionalNonEmpty(json['edge'], 'edge'),
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: requireIntInRange(
        json['frameCount'],
        'frameCount',
        code: chromashiftInvalid,
        min: 2,
        max: chromashiftMaxFrameCount,
      ),
      diagnostics: [
        for (var i = 0; i < rawDiagnostics.length; i++)
          ChromashiftDiagnostic.fromJson(
            requireObject(
              rawDiagnostics[i],
              'diagnostics[$i]',
              code: chromashiftInvalid,
            ),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChromashiftPlan && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

void _requireLegalShift(String path, int? value) {
  if (value == null || !isLegalChromashiftShift(value)) {
    throwInvalid(chromashiftInvalid, path);
  }
}

/// Rounded frame count implied by [durationSeconds] × [frameRate].
int countChromashiftFrames({
  required double durationSeconds,
  required double frameRate,
}) {
  requireFiniteNumber(
    durationSeconds,
    'durationSeconds',
    code: chromashiftInvalid,
  );
  requireFiniteNumber(frameRate, 'frameRate', code: chromashiftInvalid);
  final product = durationSeconds * frameRate;
  if (!product.isFinite || product > chromashiftMaxSafeInt) {
    throwInvalid(chromashiftInvalid, 'frameCount');
  }
  return product.round();
}
