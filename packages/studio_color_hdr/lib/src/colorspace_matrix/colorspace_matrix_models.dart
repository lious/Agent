/// Request, diagnostics and plan types for the Increment 31.03
/// colorspace-matrix planner. Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'colorspace_matrix_codes.dart';
import 'colorspace_matrix_hash.dart';
import 'colorspace_matrix_preset.dart';

export 'colorspace_matrix_hash.dart' show colorspaceMatrixCanonicalHash;
export 'colorspace_matrix_preset.dart'
    show
        ColorspaceMatrixToken,
        ColorspaceRangeToken,
        compileColorspaceMatrixFilter;

/// Immutable planner input for Increment 31.03.
///
/// Accepts an optional catalog preset id plus optional caller-declared
/// input/output matrix and range. This type never reads a container
/// tag and never invents an "auto-detect 601" path. Incomplete
/// declarations are allowed here; the planner returns
/// [insufficientColorspaceSpec] plus an empty graph instead of
/// emitting a bare `colorspace` filter.
final class ColorspaceMatrixRequest {
  factory ColorspaceMatrixRequest({
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    String? presetId,
    String? inputMatrix,
    String? outputMatrix,
    String? inputRange,
    String? outputRange,
  }) {
    requireIntInRange(
      width,
      'width',
      code: colorspaceMatrixInvalid,
      min: 1,
      max: colorspaceMatrixMaxDimension,
    );
    requireIntInRange(
      height,
      'height',
      code: colorspaceMatrixInvalid,
      min: 1,
      max: colorspaceMatrixMaxDimension,
    );
    requireFiniteNumber(frameRate, 'frameRate', code: colorspaceMatrixInvalid);
    if (frameRate < colorspaceMatrixMinFrameRate ||
        frameRate > colorspaceMatrixMaxFrameRate) {
      throwInvalid(colorspaceMatrixInvalid, 'frameRate');
    }
    requireFiniteNumber(
      durationSeconds,
      'durationSeconds',
      code: colorspaceMatrixInvalid,
    );
    if (durationSeconds < colorspaceMatrixMinDurationSeconds ||
        durationSeconds > colorspaceMatrixMaxDurationSeconds) {
      throwInvalid(colorspaceMatrixInvalid, 'durationSeconds');
    }
    final frames = countColorspaceMatrixFrames(
      durationSeconds: durationSeconds,
      frameRate: frameRate,
    );
    if (frames < 2 || frames > colorspaceMatrixMaxFrameCount) {
      throwInvalid(colorspaceMatrixInvalid, 'frameCount');
    }
    if (presetId != null) {
      ColorspaceMatrixPresetId.fromId(presetId);
    }
    if (inputMatrix != null) {
      ColorspaceMatrixToken.fromId(inputMatrix, 'inputMatrix');
    }
    if (outputMatrix != null) {
      ColorspaceMatrixToken.fromId(outputMatrix, 'outputMatrix');
    }
    if (inputRange != null) {
      ColorspaceRangeToken.fromId(inputRange, 'inputRange');
    }
    if (outputRange != null) {
      ColorspaceRangeToken.fromId(outputRange, 'outputRange');
    }
    return ColorspaceMatrixRequest._(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: presetId,
      inputMatrix: inputMatrix,
      outputMatrix: outputMatrix,
      inputRange: inputRange,
      outputRange: outputRange,
    );
  }

  const ColorspaceMatrixRequest._({
    required this.width,
    required this.height,
    required this.frameRate,
    required this.durationSeconds,
    required this.presetId,
    required this.inputMatrix,
    required this.outputMatrix,
    required this.inputRange,
    required this.outputRange,
  });

  static const jsonKeys = <String>[
    'durationSeconds',
    'frameRate',
    'height',
    'inputMatrix',
    'inputRange',
    'outputMatrix',
    'outputRange',
    'presetId',
    'width',
  ];

  final int width;
  final int height;
  final double frameRate;
  final double durationSeconds;

  /// Optional catalog identifier. Null means plan from the
  /// declaration alone.
  final String? presetId;

  /// Optional caller-declared input matrix (`iall`), pre-resolution.
  final String? inputMatrix;

  /// Optional caller-declared output matrix (`all`), pre-resolution.
  final String? outputMatrix;

  /// Optional caller-declared input range (`irange`), pre-resolution.
  final String? inputRange;

  /// Optional caller-declared output range (`range`), pre-resolution.
  final String? outputRange;

  /// True when input matrix, output matrix, input range and output
  /// range are all present.
  bool get hasCompleteDeclaration =>
      inputMatrix != null &&
      outputMatrix != null &&
      inputRange != null &&
      outputRange != null;

  /// Frame count implied by duration × frame rate, rounded to nearest.
  int get frameCount => countColorspaceMatrixFrames(
    durationSeconds: durationSeconds,
    frameRate: frameRate,
  );

  Map<String, dynamic> toJson() => {
    'durationSeconds': durationSeconds,
    'frameRate': frameRate,
    'height': height,
    'inputMatrix': inputMatrix,
    'inputRange': inputRange,
    'outputMatrix': outputMatrix,
    'outputRange': outputRange,
    'presetId': presetId,
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => colorspaceMatrixCanonicalHash(toJson());

  factory ColorspaceMatrixRequest.fromJson(Map<String, dynamic> json) {
    return ColorspaceMatrixRequest(
      width: requireIntInRange(
        json['width'],
        'width',
        code: colorspaceMatrixInvalid,
        min: 1,
        max: colorspaceMatrixMaxDimension,
      ),
      height: requireIntInRange(
        json['height'],
        'height',
        code: colorspaceMatrixInvalid,
        min: 1,
        max: colorspaceMatrixMaxDimension,
      ),
      frameRate: requireFinite(
        json['frameRate'],
        'frameRate',
        code: colorspaceMatrixInvalid,
      ),
      durationSeconds: requireFinite(
        json['durationSeconds'],
        'durationSeconds',
        code: colorspaceMatrixInvalid,
      ),
      presetId: optionalNonEmptyString(
        json['presetId'],
        'presetId',
        code: colorspaceMatrixInvalid,
      ),
      inputMatrix: optionalNonEmptyString(
        json['inputMatrix'],
        'inputMatrix',
        code: colorspaceMatrixInvalid,
      ),
      outputMatrix: optionalNonEmptyString(
        json['outputMatrix'],
        'outputMatrix',
        code: colorspaceMatrixInvalid,
      ),
      inputRange: optionalNonEmptyString(
        json['inputRange'],
        'inputRange',
        code: colorspaceMatrixInvalid,
      ),
      outputRange: optionalNonEmptyString(
        json['outputRange'],
        'outputRange',
        code: colorspaceMatrixInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ColorspaceMatrixRequest && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Diagnostic severity on a colorspace-matrix plan.
enum ColorspaceMatrixSeverity { info, warning, error }

/// A single planner diagnostic with a stable [code] and bilingual
/// messages.
final class ColorspaceMatrixDiagnostic {
  factory ColorspaceMatrixDiagnostic({
    required String code,
    required ColorspaceMatrixSeverity severity,
    required String messageZh,
    required String messageEn,
  }) {
    if (code.isEmpty) {
      throwInvalid(colorspaceMatrixInvalid, 'code');
    }
    if (messageZh.isEmpty) {
      throwInvalid(colorspaceMatrixInvalid, 'messageZh');
    }
    if (messageEn.isEmpty) {
      throwInvalid(colorspaceMatrixInvalid, 'messageEn');
    }
    return ColorspaceMatrixDiagnostic._(
      code: code,
      severity: severity,
      messageZh: messageZh,
      messageEn: messageEn,
    );
  }

  const ColorspaceMatrixDiagnostic._({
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
  final ColorspaceMatrixSeverity severity;
  final String messageZh;
  final String messageEn;

  Map<String, dynamic> toJson() => {
    'code': code,
    'messageEn': messageEn,
    'messageZh': messageZh,
    'severity': severity.name,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => colorspaceMatrixCanonicalHash(toJson());

  factory ColorspaceMatrixDiagnostic.fromJson(Map<String, dynamic> json) {
    return ColorspaceMatrixDiagnostic(
      code: requireNonEmptyString(
        json['code'],
        'code',
        code: colorspaceMatrixInvalid,
      ),
      severity: requireEnum(
        json['severity'],
        'severity',
        ColorspaceMatrixSeverity.values,
        code: colorspaceMatrixInvalid,
      ),
      messageZh: requireNonEmptyString(
        json['messageZh'],
        'messageZh',
        code: colorspaceMatrixInvalid,
      ),
      messageEn: requireNonEmptyString(
        json['messageEn'],
        'messageEn',
        code: colorspaceMatrixInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ColorspaceMatrixDiagnostic &&
      other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable result of [ColorspaceMatrixPlanner.plan].
///
/// Never carries a detected matrix, container tag or auto-601 score;
/// only the caller-supplied (or catalogued) declaration plus the
/// compiled `colorspace` graph (or an empty graph).
final class ColorspaceMatrixPlan {
  factory ColorspaceMatrixPlan({
    required bool ok,
    String? errorCode,
    required ColorspaceMatrixRequest request,
    ColorspaceMatrixPreset? preset,
    required String filterGraph,
    required List<String> filterNames,
    String? inputMatrix,
    String? outputMatrix,
    String? inputRange,
    String? outputRange,
    required String outputFormat,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required int frameCount,
    required List<ColorspaceMatrixDiagnostic> diagnostics,
  }) {
    if (ok && errorCode != null) {
      throwInvalid(colorspaceMatrixInvalid, 'errorCode');
    }
    if (!ok && errorCode != null && errorCode.isEmpty) {
      throwInvalid(colorspaceMatrixInvalid, 'errorCode');
    }
    if (!ok && (errorCode == null || errorCode.isEmpty)) {
      throwInvalid(colorspaceMatrixInvalid, 'errorCode');
    }
    if (appliedFilter && filterGraph.isEmpty) {
      throwInvalid(colorspaceMatrixInvalid, 'filterGraph');
    }
    if (!appliedFilter && filterGraph.isNotEmpty) {
      throwInvalid(colorspaceMatrixInvalid, 'filterGraph');
    }
    if (appliedFilter && pixelsUnchanged) {
      throwInvalid(colorspaceMatrixInvalid, 'pixelsUnchanged');
    }
    if (!appliedFilter && !pixelsUnchanged) {
      throwInvalid(colorspaceMatrixInvalid, 'pixelsUnchanged');
    }
    if (reportOnly && appliedFilter) {
      throwInvalid(colorspaceMatrixInvalid, 'appliedFilter');
    }
    if (appliedFilter && filterGraph == 'colorspace') {
      throwInvalid(colorspaceMatrixInvalid, 'filterGraph');
    }
    if (appliedFilter && filterGraph.contains('enable=')) {
      throwInvalid(colorspaceMatrixInvalid, 'filterGraph');
    }
    if (outputFormat != colorspaceMatrixOutputFormat) {
      throwInvalid(colorspaceMatrixInvalid, 'outputFormat');
    }
    requireIntInRange(
      frameCount,
      'frameCount',
      code: colorspaceMatrixInvalid,
      min: 2,
      max: colorspaceMatrixMaxFrameCount,
    );
    if (appliedFilter) {
      if (filterNames.length != 1 || filterNames.first != 'colorspace') {
        throwInvalid(colorspaceMatrixInvalid, 'filterNames');
      }
      if (inputMatrix == null ||
          outputMatrix == null ||
          inputRange == null ||
          outputRange == null) {
        throwInvalid(colorspaceMatrixInvalid, 'declaration');
      }
    } else if (filterNames.isNotEmpty) {
      throwInvalid(colorspaceMatrixInvalid, 'filterNames');
    }
    return ColorspaceMatrixPlan._(
      ok: ok,
      errorCode: errorCode,
      request: request,
      preset: preset,
      filterGraph: filterGraph,
      filterNames: List<String>.unmodifiable(filterNames),
      inputMatrix: inputMatrix,
      outputMatrix: outputMatrix,
      inputRange: inputRange,
      outputRange: outputRange,
      outputFormat: outputFormat,
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: frameCount,
      diagnostics: List<ColorspaceMatrixDiagnostic>.unmodifiable(diagnostics),
    );
  }

  const ColorspaceMatrixPlan._({
    required this.ok,
    required this.errorCode,
    required this.request,
    required this.preset,
    required this.filterGraph,
    required this.filterNames,
    required this.inputMatrix,
    required this.outputMatrix,
    required this.inputRange,
    required this.outputRange,
    required this.outputFormat,
    required this.appliedFilter,
    required this.reportOnly,
    required this.pixelsUnchanged,
    required this.frameCount,
    required this.diagnostics,
  });

  static const jsonKeys = <String>[
    'appliedFilter',
    'diagnostics',
    'errorCode',
    'filterGraph',
    'filterNames',
    'frameCount',
    'inputMatrix',
    'inputRange',
    'ok',
    'outputFormat',
    'outputMatrix',
    'outputRange',
    'pixelsUnchanged',
    'preset',
    'reportOnly',
    'request',
    'schemaVersion',
  ];

  final bool ok;
  final String? errorCode;
  final ColorspaceMatrixRequest request;
  final ColorspaceMatrixPreset? preset;
  final String filterGraph;
  final List<String> filterNames;

  /// Resolved or echoed input matrix (`iall`).
  final String? inputMatrix;

  /// Resolved or echoed output matrix (`all`).
  final String? outputMatrix;

  /// Resolved or echoed input range (`irange`).
  final String? inputRange;

  /// Resolved or echoed output range (`range`).
  final String? outputRange;

  /// Locked output pixel format (`yuv420p`).
  final String outputFormat;

  final bool appliedFilter;
  final bool reportOnly;
  final bool pixelsUnchanged;
  final int frameCount;
  final List<ColorspaceMatrixDiagnostic> diagnostics;

  String? get presetId => preset?.id.id;

  Map<String, dynamic> toJson() => {
    'appliedFilter': appliedFilter,
    'diagnostics': [for (final item in diagnostics) item.toJson()],
    'errorCode': errorCode,
    'filterGraph': filterGraph,
    'filterNames': List<String>.from(filterNames),
    'frameCount': frameCount,
    'inputMatrix': inputMatrix,
    'inputRange': inputRange,
    'ok': ok,
    'outputFormat': outputFormat,
    'outputMatrix': outputMatrix,
    'outputRange': outputRange,
    'pixelsUnchanged': pixelsUnchanged,
    'preset': preset?.toJson(),
    'reportOnly': reportOnly,
    'request': request.toJson(),
    'schemaVersion': colorspaceMatrixSchemaVersion,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => colorspaceMatrixCanonicalHash(toJson());

  factory ColorspaceMatrixPlan.fromJson(Map<String, dynamic> json) {
    final schema = requireNonEmptyString(
      json['schemaVersion'],
      'schemaVersion',
      code: colorspaceMatrixInvalid,
    );
    if (schema != colorspaceMatrixSchemaVersion) {
      throwInvalid(colorspaceMatrixInvalid, 'schemaVersion');
    }
    final ok = json['ok'];
    if (ok is! bool) {
      throwInvalid(colorspaceMatrixInvalid, 'ok');
    }
    final appliedFilter = json['appliedFilter'];
    if (appliedFilter is! bool) {
      throwInvalid(colorspaceMatrixInvalid, 'appliedFilter');
    }
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(colorspaceMatrixInvalid, 'reportOnly');
    }
    final pixelsUnchanged = json['pixelsUnchanged'];
    if (pixelsUnchanged is! bool) {
      throwInvalid(colorspaceMatrixInvalid, 'pixelsUnchanged');
    }
    final rawError = json['errorCode'];
    final errorCode = rawError == null
        ? null
        : requireNonEmptyString(
            rawError,
            'errorCode',
            code: colorspaceMatrixInvalid,
          );
    final rawNames = requireList(
      json['filterNames'],
      'filterNames',
      code: colorspaceMatrixInvalid,
    );
    final filterNames = <String>[
      for (var i = 0; i < rawNames.length; i++)
        requireNonEmptyString(
          rawNames[i],
          'filterNames[$i]',
          code: colorspaceMatrixInvalid,
        ),
    ];
    final rawDiagnostics = requireList(
      json['diagnostics'],
      'diagnostics',
      code: colorspaceMatrixInvalid,
    );
    final rawPreset = json['preset'];
    return ColorspaceMatrixPlan(
      ok: ok,
      errorCode: errorCode,
      request: ColorspaceMatrixRequest.fromJson(
        requireObject(json['request'], 'request', code: colorspaceMatrixInvalid),
      ),
      preset: rawPreset == null
          ? null
          : ColorspaceMatrixPreset.fromJson(
              requireObject(rawPreset, 'preset', code: colorspaceMatrixInvalid),
            ),
      filterGraph: json['filterGraph'] is String
          ? json['filterGraph'] as String
          : throwInvalid(colorspaceMatrixInvalid, 'filterGraph'),
      filterNames: filterNames,
      inputMatrix: optionalNonEmptyString(
        json['inputMatrix'],
        'inputMatrix',
        code: colorspaceMatrixInvalid,
      ),
      outputMatrix: optionalNonEmptyString(
        json['outputMatrix'],
        'outputMatrix',
        code: colorspaceMatrixInvalid,
      ),
      inputRange: optionalNonEmptyString(
        json['inputRange'],
        'inputRange',
        code: colorspaceMatrixInvalid,
      ),
      outputRange: optionalNonEmptyString(
        json['outputRange'],
        'outputRange',
        code: colorspaceMatrixInvalid,
      ),
      outputFormat: requireNonEmptyString(
        json['outputFormat'],
        'outputFormat',
        code: colorspaceMatrixInvalid,
      ),
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: requireIntInRange(
        json['frameCount'],
        'frameCount',
        code: colorspaceMatrixInvalid,
        min: 2,
        max: colorspaceMatrixMaxFrameCount,
      ),
      diagnostics: [
        for (var i = 0; i < rawDiagnostics.length; i++)
          ColorspaceMatrixDiagnostic.fromJson(
            requireObject(
              rawDiagnostics[i],
              'diagnostics[$i]',
              code: colorspaceMatrixInvalid,
            ),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ColorspaceMatrixPlan && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Rounded frame count implied by [durationSeconds] × [frameRate].
int countColorspaceMatrixFrames({
  required double durationSeconds,
  required double frameRate,
}) {
  requireFiniteNumber(
    durationSeconds,
    'durationSeconds',
    code: colorspaceMatrixInvalid,
  );
  requireFiniteNumber(frameRate, 'frameRate', code: colorspaceMatrixInvalid);
  final product = durationSeconds * frameRate;
  if (!product.isFinite || product > colorspaceMatrixMaxSafeInt) {
    throwInvalid(colorspaceMatrixInvalid, 'frameCount');
  }
  return product.round();
}
