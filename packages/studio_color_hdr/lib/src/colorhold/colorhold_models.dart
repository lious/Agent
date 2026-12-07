/// Request, diagnostics and plan types for the Increment 35.03
/// selective color-hold planner. Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'colorhold_codes.dart';
import 'colorhold_hash.dart';
import 'colorhold_preset.dart';

export 'colorhold_hash.dart' show colorholdCanonicalHash;

/// Whether a non-empty color token is safe to embed in the locked
/// filter-graph grammar (no `:`, `,`, `[`, `]`, `=`, or whitespace).
bool isLegalColorholdColor(String color) {
  if (color.isEmpty) return false;
  for (var i = 0; i < color.length; i++) {
    final ch = color.codeUnitAt(i);
    if (ch == 0x3a /* : */ ||
        ch == 0x2c /* , */ ||
        ch == 0x5b /* [ */ ||
        ch == 0x5d /* ] */ ||
        ch == 0x3d /* = */ ||
        ch == 0x20 /* space */ ||
        ch == 0x09 /* tab */ ||
        ch == 0x0a ||
        ch == 0x0d) {
      return false;
    }
  }
  return true;
}

/// Whether a finite similarity sits inside the exclusive-open
/// plan window `(0, 1]`.
bool isLegalColorholdSimilarity(double similarity) {
  return similarity.isFinite &&
      similarity > colorholdMinSimilarityExclusive &&
      similarity <= colorholdMaxSimilarity;
}

/// Whether a finite blend sits inside the inclusive FFmpeg 7.1.5
/// range `[0, 1]`.
bool isLegalColorholdBlend(double blend) {
  return blend.isFinite &&
      blend >= colorholdMinBlend &&
      blend <= colorholdMaxBlend;
}

/// Immutable planner input for Increment 35.03.
///
/// Accepts a catalog preset id and/or a caller key color plus
/// optional `similarity` / `blend` overrides. This type never
/// invents an automatic key-color detector. An unknown preset id
/// or out-of-range / non-finite / illegal-color parameter is
/// stored as given so [ColorholdPlanner.plan] can return
/// [invalidColorholdSpec] or [insufficientColorholdSpec] plus an
/// empty graph; it is not rejected here (except illegal frame
/// geometry and empty tokens for presetId).
final class ColorholdRequest {
  factory ColorholdRequest({
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    String? presetId,
    String? color,
    double? similarity,
    double? blend,
  }) {
    requireIntInRange(
      width,
      'width',
      code: colorholdInvalid,
      min: 1,
      max: colorholdMaxDimension,
    );
    requireIntInRange(
      height,
      'height',
      code: colorholdInvalid,
      min: 1,
      max: colorholdMaxDimension,
    );
    requireFiniteNumber(frameRate, 'frameRate', code: colorholdInvalid);
    if (frameRate < colorholdMinFrameRate ||
        frameRate > colorholdMaxFrameRate) {
      throwInvalid(colorholdInvalid, 'frameRate');
    }
    requireFiniteNumber(
      durationSeconds,
      'durationSeconds',
      code: colorholdInvalid,
    );
    if (durationSeconds < colorholdMinDurationSeconds ||
        durationSeconds > colorholdMaxDurationSeconds) {
      throwInvalid(colorholdInvalid, 'durationSeconds');
    }
    final frames = countColorholdFrames(
      durationSeconds: durationSeconds,
      frameRate: frameRate,
    );
    if (frames < 2 || frames > colorholdMaxFrameCount) {
      throwInvalid(colorholdInvalid, 'frameCount');
    }
    if (presetId != null && presetId.isEmpty) {
      throwInvalid(colorholdInvalid, 'presetId');
    }
    // Out-of-range / non-finite / illegal color are kept so the
    // planner can return [invalidColorholdSpec] plus an empty
    // graph rather than clamping or throwing here. An explicitly
    // empty color string is stored as empty so the planner can
    // treat it as missing / invalid.
    return ColorholdRequest._(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: presetId,
      color: color,
      similarity: similarity,
      blend: blend,
    );
  }

  const ColorholdRequest._({
    required this.width,
    required this.height,
    required this.frameRate,
    required this.durationSeconds,
    required this.presetId,
    required this.color,
    required this.similarity,
    required this.blend,
  });

  static const jsonKeys = <String>[
    'blend',
    'color',
    'durationSeconds',
    'frameRate',
    'height',
    'presetId',
    'similarity',
    'width',
  ];

  final int width;
  final int height;
  final double frameRate;
  final double durationSeconds;

  /// Optional catalog identifier. Null means plan from caller
  /// color / similarity / blend alone. Unknown ids are kept so
  /// the planner can return [invalidColorholdSpec].
  final String? presetId;

  /// Optional caller key color (pre-validation).
  final String? color;

  /// Optional caller `similarity` (pre-validation).
  final double? similarity;

  /// Optional caller `blend` (pre-validation). Default is 0 when
  /// omitted at plan time.
  final double? blend;

  /// Frame count implied by duration × frame rate, rounded to nearest.
  int get frameCount => countColorholdFrames(
    durationSeconds: durationSeconds,
    frameRate: frameRate,
  );

  Map<String, dynamic> toJson() => {
    'blend': blend,
    'color': color,
    'durationSeconds': durationSeconds,
    'frameRate': frameRate,
    'height': height,
    'presetId': presetId,
    'similarity': similarity,
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => colorholdCanonicalHash(toJson());

  factory ColorholdRequest.fromJson(Map<String, dynamic> json) {
    return ColorholdRequest(
      width: requireIntInRange(
        json['width'],
        'width',
        code: colorholdInvalid,
        min: 1,
        max: colorholdMaxDimension,
      ),
      height: requireIntInRange(
        json['height'],
        'height',
        code: colorholdInvalid,
        min: 1,
        max: colorholdMaxDimension,
      ),
      frameRate: requireFinite(
        json['frameRate'],
        'frameRate',
        code: colorholdInvalid,
      ),
      durationSeconds: requireFinite(
        json['durationSeconds'],
        'durationSeconds',
        code: colorholdInvalid,
      ),
      presetId: _optionalNonEmpty(json['presetId'], 'presetId'),
      color: _optionalString(json['color'], 'color'),
      similarity: _optionalNumber(json['similarity'], 'similarity'),
      blend: _optionalNumber(json['blend'], 'blend'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ColorholdRequest && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

double? _optionalNumber(Object? value, String path) {
  if (value == null) return null;
  if (value is! num) {
    throwInvalid(colorholdInvalid, path);
  }
  return value.toDouble();
}

String? _optionalNonEmpty(Object? value, String path) {
  if (value == null) return null;
  return requireNonEmptyString(value, path, code: colorholdInvalid);
}

String? _optionalString(Object? value, String path) {
  if (value == null) return null;
  if (value is! String) {
    throwInvalid(colorholdInvalid, path);
  }
  return value;
}

/// Diagnostic severity on a colorhold plan.
enum ColorholdSeverity { info, warning, error }

/// A single planner diagnostic with a stable [code] and bilingual
/// messages.
final class ColorholdDiagnostic {
  factory ColorholdDiagnostic({
    required String code,
    required ColorholdSeverity severity,
    required String messageZh,
    required String messageEn,
  }) {
    if (code.isEmpty) {
      throwInvalid(colorholdInvalid, 'code');
    }
    if (messageZh.isEmpty) {
      throwInvalid(colorholdInvalid, 'messageZh');
    }
    if (messageEn.isEmpty) {
      throwInvalid(colorholdInvalid, 'messageEn');
    }
    return ColorholdDiagnostic._(
      code: code,
      severity: severity,
      messageZh: messageZh,
      messageEn: messageEn,
    );
  }

  const ColorholdDiagnostic._({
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
  final ColorholdSeverity severity;
  final String messageZh;
  final String messageEn;

  Map<String, dynamic> toJson() => {
    'code': code,
    'messageEn': messageEn,
    'messageZh': messageZh,
    'severity': severity.name,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => colorholdCanonicalHash(toJson());

  factory ColorholdDiagnostic.fromJson(Map<String, dynamic> json) {
    return ColorholdDiagnostic(
      code: requireNonEmptyString(
        json['code'],
        'code',
        code: colorholdInvalid,
      ),
      severity: requireEnum(
        json['severity'],
        'severity',
        ColorholdSeverity.values,
        code: colorholdInvalid,
      ),
      messageZh: requireNonEmptyString(
        json['messageZh'],
        'messageZh',
        code: colorholdInvalid,
      ),
      messageEn: requireNonEmptyString(
        json['messageEn'],
        'messageEn',
        code: colorholdInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ColorholdDiagnostic && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable result of [ColorholdPlanner.plan].
///
/// Never carries an automatic key-color score; only the
/// caller-supplied (or catalogued) color / similarity / blend
/// contract plus the compiled `colorhold` sandwich (or an empty
/// graph on [invalidColorholdSpec] / [insufficientColorholdSpec]
/// / `report_only`).
final class ColorholdPlan {
  factory ColorholdPlan({
    required bool ok,
    String? errorCode,
    required ColorholdRequest request,
    required ColorholdPreset? preset,
    required String filterGraph,
    required List<String> filterNames,
    required String? color,
    required double? similarity,
    required double? blend,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required int frameCount,
    required List<ColorholdDiagnostic> diagnostics,
  }) {
    if (ok && errorCode != null) {
      throwInvalid(colorholdInvalid, 'errorCode');
    }
    if (!ok && errorCode != null && errorCode.isEmpty) {
      throwInvalid(colorholdInvalid, 'errorCode');
    }
    if (appliedFilter && filterGraph.isEmpty) {
      throwInvalid(colorholdInvalid, 'filterGraph');
    }
    if (!appliedFilter && filterGraph.isNotEmpty) {
      throwInvalid(colorholdInvalid, 'filterGraph');
    }
    if (appliedFilter && pixelsUnchanged) {
      throwInvalid(colorholdInvalid, 'pixelsUnchanged');
    }
    if (!appliedFilter && !pixelsUnchanged) {
      throwInvalid(colorholdInvalid, 'pixelsUnchanged');
    }
    if (reportOnly && appliedFilter) {
      throwInvalid(colorholdInvalid, 'appliedFilter');
    }
    if (appliedFilter) {
      if (!filterGraph.contains('format=gbrp') ||
          !filterGraph.contains('format=yuv420p') ||
          filterGraph.contains('enable=') ||
          filterGraph.contains('selectivecolor') ||
          filterGraph.contains('eq=') ||
          filterGraph.contains('vibrance') ||
          filterGraph.contains('hue=') ||
          filterGraph.contains('colorbalance') ||
          filterGraph.contains('chromashift') ||
          filterGraph == 'colorhold' ||
          filterGraph.endsWith(']colorhold') ||
          !filterGraph.contains('colorhold=color=') ||
          !filterGraph.contains('similarity=') ||
          !filterGraph.contains('blend=')) {
        throwInvalid(colorholdInvalid, 'filterGraph');
      }
    }
    if (ok) {
      _requireLegalColor('color', color);
      _requireLegalSimilarity('similarity', similarity);
      _requireLegalBlend('blend', blend);
    }
    requireIntInRange(
      frameCount,
      'frameCount',
      code: colorholdInvalid,
      min: 2,
      max: colorholdMaxFrameCount,
    );
    if (appliedFilter) {
      if (filterNames.length != 1 || filterNames.first != 'colorhold') {
        throwInvalid(colorholdInvalid, 'filterNames');
      }
    } else if (filterNames.isNotEmpty) {
      throwInvalid(colorholdInvalid, 'filterNames');
    }
    return ColorholdPlan._(
      ok: ok,
      errorCode: errorCode,
      request: request,
      preset: preset,
      filterGraph: filterGraph,
      filterNames: List<String>.unmodifiable(filterNames),
      color: color,
      similarity: similarity,
      blend: blend,
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: frameCount,
      diagnostics: List<ColorholdDiagnostic>.unmodifiable(diagnostics),
    );
  }

  const ColorholdPlan._({
    required this.ok,
    required this.errorCode,
    required this.request,
    required this.preset,
    required this.filterGraph,
    required this.filterNames,
    required this.color,
    required this.similarity,
    required this.blend,
    required this.appliedFilter,
    required this.reportOnly,
    required this.pixelsUnchanged,
    required this.frameCount,
    required this.diagnostics,
  });

  static const jsonKeys = <String>[
    'appliedFilter',
    'blend',
    'color',
    'diagnostics',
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
    'similarity',
    'width',
  ];

  final bool ok;
  final String? errorCode;
  final ColorholdRequest request;
  final ColorholdPreset? preset;
  final String filterGraph;
  final List<String> filterNames;
  final String? color;
  final double? similarity;
  final double? blend;
  final bool appliedFilter;
  final bool reportOnly;
  final bool pixelsUnchanged;
  final int frameCount;
  final List<ColorholdDiagnostic> diagnostics;

  /// Resolved catalog identifier, if any.
  String? get presetId => preset?.id.id ?? request.presetId;

  /// Frame width echoed on the plan (report-only frame size).
  int get width => request.width;

  /// Frame height echoed on the plan (report-only frame size).
  int get height => request.height;

  Map<String, dynamic> toJson() => {
    'appliedFilter': appliedFilter,
    'blend': blend,
    'color': color,
    'diagnostics': [for (final item in diagnostics) item.toJson()],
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
    'schemaVersion': colorholdSchemaVersion,
    'similarity': similarity,
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => colorholdCanonicalHash(toJson());

  factory ColorholdPlan.fromJson(Map<String, dynamic> json) {
    final schema = requireNonEmptyString(
      json['schemaVersion'],
      'schemaVersion',
      code: colorholdInvalid,
    );
    if (schema != colorholdSchemaVersion) {
      throwInvalid(colorholdInvalid, 'schemaVersion');
    }
    final ok = json['ok'];
    if (ok is! bool) {
      throwInvalid(colorholdInvalid, 'ok');
    }
    final appliedFilter = json['appliedFilter'];
    if (appliedFilter is! bool) {
      throwInvalid(colorholdInvalid, 'appliedFilter');
    }
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(colorholdInvalid, 'reportOnly');
    }
    final pixelsUnchanged = json['pixelsUnchanged'];
    if (pixelsUnchanged is! bool) {
      throwInvalid(colorholdInvalid, 'pixelsUnchanged');
    }
    final rawError = json['errorCode'];
    final errorCode = rawError == null
        ? null
        : requireNonEmptyString(
            rawError,
            'errorCode',
            code: colorholdInvalid,
          );
    final rawNames = requireList(
      json['filterNames'],
      'filterNames',
      code: colorholdInvalid,
    );
    final filterNames = <String>[
      for (var i = 0; i < rawNames.length; i++)
        requireNonEmptyString(
          rawNames[i],
          'filterNames[$i]',
          code: colorholdInvalid,
        ),
    ];
    final rawDiagnostics = requireList(
      json['diagnostics'],
      'diagnostics',
      code: colorholdInvalid,
    );
    final rawPreset = json['preset'];
    final request = ColorholdRequest.fromJson(
      requireObject(json['request'], 'request', code: colorholdInvalid),
    );
    if (json.containsKey('width') && json['width'] != request.width) {
      throwInvalid(colorholdInvalid, 'width');
    }
    if (json.containsKey('height') && json['height'] != request.height) {
      throwInvalid(colorholdInvalid, 'height');
    }
    return ColorholdPlan(
      ok: ok,
      errorCode: errorCode,
      request: request,
      preset: rawPreset == null
          ? null
          : ColorholdPreset.fromJson(
              requireObject(rawPreset, 'preset', code: colorholdInvalid),
            ),
      filterGraph: json['filterGraph'] is String
          ? json['filterGraph'] as String
          : throwInvalid(colorholdInvalid, 'filterGraph'),
      filterNames: filterNames,
      color: _optionalString(json['color'], 'color'),
      similarity: _optionalNumber(json['similarity'], 'similarity'),
      blend: _optionalNumber(json['blend'], 'blend'),
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: requireIntInRange(
        json['frameCount'],
        'frameCount',
        code: colorholdInvalid,
        min: 2,
        max: colorholdMaxFrameCount,
      ),
      diagnostics: [
        for (var i = 0; i < rawDiagnostics.length; i++)
          ColorholdDiagnostic.fromJson(
            requireObject(
              rawDiagnostics[i],
              'diagnostics[$i]',
              code: colorholdInvalid,
            ),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ColorholdPlan && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

void _requireLegalColor(String path, String? value) {
  if (value == null || !isLegalColorholdColor(value)) {
    throwInvalid(colorholdInvalid, path);
  }
}

void _requireLegalSimilarity(String path, double? value) {
  if (value == null || !isLegalColorholdSimilarity(value)) {
    throwInvalid(colorholdInvalid, path);
  }
}

void _requireLegalBlend(String path, double? value) {
  if (value == null || !isLegalColorholdBlend(value)) {
    throwInvalid(colorholdInvalid, path);
  }
}

/// Rounded frame count implied by [durationSeconds] × [frameRate].
int countColorholdFrames({
  required double durationSeconds,
  required double frameRate,
}) {
  requireFiniteNumber(
    durationSeconds,
    'durationSeconds',
    code: colorholdInvalid,
  );
  requireFiniteNumber(frameRate, 'frameRate', code: colorholdInvalid);
  final product = durationSeconds * frameRate;
  if (!product.isFinite || product > colorholdMaxSafeInt) {
    throwInvalid(colorholdInvalid, 'frameCount');
  }
  return product.round();
}
