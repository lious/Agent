/// Request, diagnostics and plan types for the Increment 34.03
/// exposure-compensation planner. Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'exposure_codes.dart';
import 'exposure_hash.dart';
import 'exposure_preset.dart';

export 'exposure_hash.dart' show exposureCanonicalHash;

/// Whether a finite EV sits inside the inclusive FFmpeg 7.1.5
/// range `[-3, 3]`.
bool isLegalExposureValue(double exposure) {
  return exposure.isFinite &&
      exposure >= exposureMinExposure &&
      exposure <= exposureMaxExposure;
}

/// Whether a finite `black` sits inside the inclusive FFmpeg
/// 7.1.5 range `[-1, 1]`.
bool isLegalExposureBlack(double black) {
  return black.isFinite &&
      black >= exposureMinBlack &&
      black <= exposureMaxBlack;
}

/// Immutable planner input for Increment 34.03.
///
/// Accepts a catalog preset id and/or a caller `exposure` EV plus
/// an optional `black` override. This type never invents an
/// automatic exposure meter. An unknown preset id or out-of-range
/// / non-finite parameter is stored as given so
/// [ExposurePlanner.plan] can return [invalidExposureSpec] or
/// [insufficientExposureSpec] plus an empty graph; it is not
/// rejected here (except illegal frame geometry and empty tokens).
final class ExposureRequest {
  factory ExposureRequest({
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    String? presetId,
    double? exposure,
    double? black,
  }) {
    requireIntInRange(
      width,
      'width',
      code: exposureInvalid,
      min: 1,
      max: exposureMaxDimension,
    );
    requireIntInRange(
      height,
      'height',
      code: exposureInvalid,
      min: 1,
      max: exposureMaxDimension,
    );
    requireFiniteNumber(frameRate, 'frameRate', code: exposureInvalid);
    if (frameRate < exposureMinFrameRate || frameRate > exposureMaxFrameRate) {
      throwInvalid(exposureInvalid, 'frameRate');
    }
    requireFiniteNumber(
      durationSeconds,
      'durationSeconds',
      code: exposureInvalid,
    );
    if (durationSeconds < exposureMinDurationSeconds ||
        durationSeconds > exposureMaxDurationSeconds) {
      throwInvalid(exposureInvalid, 'durationSeconds');
    }
    final frames = countExposureFrames(
      durationSeconds: durationSeconds,
      frameRate: frameRate,
    );
    if (frames < 2 || frames > exposureMaxFrameCount) {
      throwInvalid(exposureInvalid, 'frameCount');
    }
    if (presetId != null && presetId.isEmpty) {
      throwInvalid(exposureInvalid, 'presetId');
    }
    // Out-of-range and non-finite exposure / black are kept so the
    // planner can return [invalidExposureSpec] plus an empty graph
    // rather than clamping or throwing here.
    return ExposureRequest._(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: presetId,
      exposure: exposure,
      black: black,
    );
  }

  const ExposureRequest._({
    required this.width,
    required this.height,
    required this.frameRate,
    required this.durationSeconds,
    required this.presetId,
    required this.exposure,
    required this.black,
  });

  static const jsonKeys = <String>[
    'black',
    'durationSeconds',
    'exposure',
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
  /// `exposure` / `black` alone. Unknown ids are kept so the
  /// planner can return [invalidExposureSpec].
  final String? presetId;

  /// Optional caller `exposure` EV (pre-validation).
  final double? exposure;

  /// Optional caller `black` (pre-validation). Default is 0 when
  /// omitted at plan time.
  final double? black;

  /// Frame count implied by duration × frame rate, rounded to nearest.
  int get frameCount => countExposureFrames(
    durationSeconds: durationSeconds,
    frameRate: frameRate,
  );

  Map<String, dynamic> toJson() => {
    'black': black,
    'durationSeconds': durationSeconds,
    'exposure': exposure,
    'frameRate': frameRate,
    'height': height,
    'presetId': presetId,
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => exposureCanonicalHash(toJson());

  factory ExposureRequest.fromJson(Map<String, dynamic> json) {
    return ExposureRequest(
      width: requireIntInRange(
        json['width'],
        'width',
        code: exposureInvalid,
        min: 1,
        max: exposureMaxDimension,
      ),
      height: requireIntInRange(
        json['height'],
        'height',
        code: exposureInvalid,
        min: 1,
        max: exposureMaxDimension,
      ),
      frameRate: requireFinite(
        json['frameRate'],
        'frameRate',
        code: exposureInvalid,
      ),
      durationSeconds: requireFinite(
        json['durationSeconds'],
        'durationSeconds',
        code: exposureInvalid,
      ),
      presetId: _optionalNonEmpty(json['presetId'], 'presetId'),
      exposure: _optionalNumber(json['exposure'], 'exposure'),
      black: _optionalNumber(json['black'], 'black'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ExposureRequest && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

double? _optionalNumber(Object? value, String path) {
  if (value == null) return null;
  if (value is! num) {
    throwInvalid(exposureInvalid, path);
  }
  return value.toDouble();
}

String? _optionalNonEmpty(Object? value, String path) {
  if (value == null) return null;
  return requireNonEmptyString(value, path, code: exposureInvalid);
}

/// Diagnostic severity on an exposure plan.
enum ExposureSeverity { info, warning, error }

/// A single planner diagnostic with a stable [code] and bilingual
/// messages.
final class ExposureDiagnostic {
  factory ExposureDiagnostic({
    required String code,
    required ExposureSeverity severity,
    required String messageZh,
    required String messageEn,
  }) {
    if (code.isEmpty) {
      throwInvalid(exposureInvalid, 'code');
    }
    if (messageZh.isEmpty) {
      throwInvalid(exposureInvalid, 'messageZh');
    }
    if (messageEn.isEmpty) {
      throwInvalid(exposureInvalid, 'messageEn');
    }
    return ExposureDiagnostic._(
      code: code,
      severity: severity,
      messageZh: messageZh,
      messageEn: messageEn,
    );
  }

  const ExposureDiagnostic._({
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
  final ExposureSeverity severity;
  final String messageZh;
  final String messageEn;

  Map<String, dynamic> toJson() => {
    'code': code,
    'messageEn': messageEn,
    'messageZh': messageZh,
    'severity': severity.name,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => exposureCanonicalHash(toJson());

  factory ExposureDiagnostic.fromJson(Map<String, dynamic> json) {
    return ExposureDiagnostic(
      code: requireNonEmptyString(
        json['code'],
        'code',
        code: exposureInvalid,
      ),
      severity: requireEnum(
        json['severity'],
        'severity',
        ExposureSeverity.values,
        code: exposureInvalid,
      ),
      messageZh: requireNonEmptyString(
        json['messageZh'],
        'messageZh',
        code: exposureInvalid,
      ),
      messageEn: requireNonEmptyString(
        json['messageEn'],
        'messageEn',
        code: exposureInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ExposureDiagnostic && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable result of [ExposurePlanner.plan].
///
/// Never carries an automatic exposure-meter score; only the
/// caller-supplied (or catalogued) `exposure` / `black` contract
/// plus the compiled `exposure` graph (or an empty graph on
/// [invalidExposureSpec] / [insufficientExposureSpec] /
/// `report_only`).
final class ExposurePlan {
  factory ExposurePlan({
    required bool ok,
    String? errorCode,
    required ExposureRequest request,
    required ExposurePreset? preset,
    required String filterGraph,
    required List<String> filterNames,
    required double? exposure,
    required double? black,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required int frameCount,
    required List<ExposureDiagnostic> diagnostics,
  }) {
    if (ok && errorCode != null) {
      throwInvalid(exposureInvalid, 'errorCode');
    }
    if (!ok && errorCode != null && errorCode.isEmpty) {
      throwInvalid(exposureInvalid, 'errorCode');
    }
    if (appliedFilter && filterGraph.isEmpty) {
      throwInvalid(exposureInvalid, 'filterGraph');
    }
    if (!appliedFilter && filterGraph.isNotEmpty) {
      throwInvalid(exposureInvalid, 'filterGraph');
    }
    if (appliedFilter && pixelsUnchanged) {
      throwInvalid(exposureInvalid, 'pixelsUnchanged');
    }
    if (!appliedFilter && !pixelsUnchanged) {
      throwInvalid(exposureInvalid, 'pixelsUnchanged');
    }
    if (reportOnly && appliedFilter) {
      throwInvalid(exposureInvalid, 'appliedFilter');
    }
    if (appliedFilter) {
      if (filterGraph.contains('format=yuv420p') ||
          filterGraph.contains('enable=') ||
          filterGraph.contains('eq=') ||
          filterGraph.contains('vibrance') ||
          filterGraph.contains('curves') ||
          filterGraph.contains('hue=') ||
          filterGraph.contains('colorbalance') ||
          filterGraph == 'exposure' ||
          filterGraph.endsWith(']exposure') ||
          !filterGraph.contains('exposure=exposure=') ||
          !filterGraph.contains('black=')) {
        throwInvalid(exposureInvalid, 'filterGraph');
      }
      if (exposure != null &&
          black != null &&
          exposure == exposureDefaultExposure &&
          black == exposureDefaultBlack) {
        throwInvalid(exposureInvalid, 'filterGraph');
      }
    }
    if (ok) {
      _requireLegalExposure('exposure', exposure);
      _requireLegalBlack('black', black);
    }
    requireIntInRange(
      frameCount,
      'frameCount',
      code: exposureInvalid,
      min: 2,
      max: exposureMaxFrameCount,
    );
    if (appliedFilter) {
      if (filterNames.length != 1 || filterNames.first != 'exposure') {
        throwInvalid(exposureInvalid, 'filterNames');
      }
    } else if (filterNames.isNotEmpty) {
      throwInvalid(exposureInvalid, 'filterNames');
    }
    return ExposurePlan._(
      ok: ok,
      errorCode: errorCode,
      request: request,
      preset: preset,
      filterGraph: filterGraph,
      filterNames: List<String>.unmodifiable(filterNames),
      exposure: exposure,
      black: black,
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: frameCount,
      diagnostics: List<ExposureDiagnostic>.unmodifiable(diagnostics),
    );
  }

  const ExposurePlan._({
    required this.ok,
    required this.errorCode,
    required this.request,
    required this.preset,
    required this.filterGraph,
    required this.filterNames,
    required this.exposure,
    required this.black,
    required this.appliedFilter,
    required this.reportOnly,
    required this.pixelsUnchanged,
    required this.frameCount,
    required this.diagnostics,
  });

  static const jsonKeys = <String>[
    'appliedFilter',
    'black',
    'diagnostics',
    'errorCode',
    'exposure',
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
  final ExposureRequest request;
  final ExposurePreset? preset;
  final String filterGraph;
  final List<String> filterNames;
  final double? exposure;
  final double? black;
  final bool appliedFilter;
  final bool reportOnly;
  final bool pixelsUnchanged;
  final int frameCount;
  final List<ExposureDiagnostic> diagnostics;

  /// Resolved catalog identifier, if any.
  String? get presetId => preset?.id.id ?? request.presetId;

  /// Frame width echoed on the plan (report-only frame size).
  int get width => request.width;

  /// Frame height echoed on the plan (report-only frame size).
  int get height => request.height;

  Map<String, dynamic> toJson() => {
    'appliedFilter': appliedFilter,
    'black': black,
    'diagnostics': [for (final item in diagnostics) item.toJson()],
    'errorCode': errorCode,
    'exposure': exposure,
    'filterGraph': filterGraph,
    'filterNames': List<String>.from(filterNames),
    'frameCount': frameCount,
    'height': height,
    'ok': ok,
    'pixelsUnchanged': pixelsUnchanged,
    'preset': preset?.toJson(),
    'reportOnly': reportOnly,
    'request': request.toJson(),
    'schemaVersion': exposureSchemaVersion,
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => exposureCanonicalHash(toJson());

  factory ExposurePlan.fromJson(Map<String, dynamic> json) {
    final schema = requireNonEmptyString(
      json['schemaVersion'],
      'schemaVersion',
      code: exposureInvalid,
    );
    if (schema != exposureSchemaVersion) {
      throwInvalid(exposureInvalid, 'schemaVersion');
    }
    final ok = json['ok'];
    if (ok is! bool) {
      throwInvalid(exposureInvalid, 'ok');
    }
    final appliedFilter = json['appliedFilter'];
    if (appliedFilter is! bool) {
      throwInvalid(exposureInvalid, 'appliedFilter');
    }
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(exposureInvalid, 'reportOnly');
    }
    final pixelsUnchanged = json['pixelsUnchanged'];
    if (pixelsUnchanged is! bool) {
      throwInvalid(exposureInvalid, 'pixelsUnchanged');
    }
    final rawError = json['errorCode'];
    final errorCode = rawError == null
        ? null
        : requireNonEmptyString(
            rawError,
            'errorCode',
            code: exposureInvalid,
          );
    final rawNames = requireList(
      json['filterNames'],
      'filterNames',
      code: exposureInvalid,
    );
    final filterNames = <String>[
      for (var i = 0; i < rawNames.length; i++)
        requireNonEmptyString(
          rawNames[i],
          'filterNames[$i]',
          code: exposureInvalid,
        ),
    ];
    final rawDiagnostics = requireList(
      json['diagnostics'],
      'diagnostics',
      code: exposureInvalid,
    );
    final rawPreset = json['preset'];
    final request = ExposureRequest.fromJson(
      requireObject(json['request'], 'request', code: exposureInvalid),
    );
    if (json.containsKey('width') && json['width'] != request.width) {
      throwInvalid(exposureInvalid, 'width');
    }
    if (json.containsKey('height') && json['height'] != request.height) {
      throwInvalid(exposureInvalid, 'height');
    }
    return ExposurePlan(
      ok: ok,
      errorCode: errorCode,
      request: request,
      preset: rawPreset == null
          ? null
          : ExposurePreset.fromJson(
              requireObject(rawPreset, 'preset', code: exposureInvalid),
            ),
      filterGraph: json['filterGraph'] is String
          ? json['filterGraph'] as String
          : throwInvalid(exposureInvalid, 'filterGraph'),
      filterNames: filterNames,
      exposure: _optionalNumber(json['exposure'], 'exposure'),
      black: _optionalNumber(json['black'], 'black'),
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: requireIntInRange(
        json['frameCount'],
        'frameCount',
        code: exposureInvalid,
        min: 2,
        max: exposureMaxFrameCount,
      ),
      diagnostics: [
        for (var i = 0; i < rawDiagnostics.length; i++)
          ExposureDiagnostic.fromJson(
            requireObject(
              rawDiagnostics[i],
              'diagnostics[$i]',
              code: exposureInvalid,
            ),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ExposurePlan && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

void _requireLegalExposure(String path, double? value) {
  if (value == null || !isLegalExposureValue(value)) {
    throwInvalid(exposureInvalid, path);
  }
}

void _requireLegalBlack(String path, double? value) {
  if (value == null || !isLegalExposureBlack(value)) {
    throwInvalid(exposureInvalid, path);
  }
}

/// Rounded frame count implied by [durationSeconds] × [frameRate].
int countExposureFrames({
  required double durationSeconds,
  required double frameRate,
}) {
  requireFiniteNumber(
    durationSeconds,
    'durationSeconds',
    code: exposureInvalid,
  );
  requireFiniteNumber(frameRate, 'frameRate', code: exposureInvalid);
  final product = durationSeconds * frameRate;
  if (!product.isFinite || product > exposureMaxSafeInt) {
    throwInvalid(exposureInvalid, 'frameCount');
  }
  return product.round();
}
