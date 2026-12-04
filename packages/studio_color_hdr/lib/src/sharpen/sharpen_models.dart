/// Request, diagnostics and plan types for the Increment 28.03
/// unsharp sharpen planner. Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'sharpen_codes.dart';
import 'sharpen_hash.dart';
import 'sharpen_preset.dart';

export 'sharpen_hash.dart' show sharpenCanonicalHash;

/// Clamp a matrix size into the inclusive FFmpeg 7.1.5 unsharp range
/// `[3, 23]`, then snap an even value down to the previous odd.
///
/// Native FFmpeg 7.1.5 help lists 3–23, but init then rejects even
/// sizes with `Invalid even size for luma/chroma matrix size`. The
/// planner therefore always emits an odd size. Values below 3 become
/// 3; values above 23 become 23 (already odd).
int clampSharpenMatrixSize(int size) {
  var value = size;
  if (value < sharpenMinMatrixSize) value = sharpenMinMatrixSize;
  if (value > sharpenMaxMatrixSize) value = sharpenMaxMatrixSize;
  if (value.isEven) value -= 1;
  return value;
}

/// Clamp a finite luma / chroma amount into the inclusive FFmpeg
/// 7.1.5 range `[-2, 5]`.
double clampSharpenAmount(double amount, String path) {
  requireFiniteNumber(amount, path, code: sharpenInvalid);
  if (amount < sharpenMinAmount) return sharpenMinAmount;
  if (amount > sharpenMaxAmount) return sharpenMaxAmount;
  return amount;
}

/// `floor(x/2)+floor(y/2)` as evaluated by FFmpeg 7.1.5 integer
/// arithmetic. The native init cap is this value times two, at most
/// 25, so the half-span itself must stay `<= 12`.
int sharpenMatrixHalfSpan(int x, int y) => (x ~/ 2) + (y ~/ 2);

/// A luma or chroma matrix pair after odd-range clamping and, when
/// needed, the native half-span shrink.
final class SharpenClampedMatrix {
  const SharpenClampedMatrix({
    required this.msizeX,
    required this.msizeY,
    required this.rangeOrParityClamped,
    required this.spanClamped,
  });

  final int msizeX;
  final int msizeY;
  final bool rangeOrParityClamped;
  final bool spanClamped;
}

/// Clamp each axis with [clampSharpenMatrixSize], then shrink the
/// larger side (Y when tied) by 2 until the FFmpeg 7.1.5 half-span
/// cap holds. For two already-odd sizes this is equivalent to
/// `x + y <= 26`.
SharpenClampedMatrix clampSharpenMatrixPair(int msizeX, int msizeY) {
  final oddX = clampSharpenMatrixSize(msizeX);
  final oddY = clampSharpenMatrixSize(msizeY);
  final rangeOrParityClamped = oddX != msizeX || oddY != msizeY;
  var x = oddX;
  var y = oddY;
  var spanClamped = false;
  while (sharpenMatrixHalfSpan(x, y) > sharpenMaxMatrixHalfSpan) {
    spanClamped = true;
    if (x > y) {
      x -= 2;
    } else {
      y -= 2;
    }
  }
  return SharpenClampedMatrix(
    msizeX: x,
    msizeY: y,
    rangeOrParityClamped: rangeOrParityClamped,
    spanClamped: spanClamped,
  );
}

/// Immutable planner input for Increment 28.03.
///
/// Accepts a catalog preset id plus optional matrix / amount
/// overrides. Overrides are clamped into FFmpeg-legal ranges; this
/// type never invents a sharpen detection intensity.
final class SharpenRequest {
  factory SharpenRequest({
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    required String presetId,
    int? lumaMsizeX,
    int? lumaMsizeY,
    double? lumaAmount,
    int? chromaMsizeX,
    int? chromaMsizeY,
    double? chromaAmount,
  }) {
    requireIntInRange(
      width,
      'width',
      code: sharpenInvalid,
      min: 1,
      max: sharpenMaxDimension,
    );
    requireIntInRange(
      height,
      'height',
      code: sharpenInvalid,
      min: 1,
      max: sharpenMaxDimension,
    );
    requireFiniteNumber(frameRate, 'frameRate', code: sharpenInvalid);
    if (frameRate < sharpenMinFrameRate || frameRate > sharpenMaxFrameRate) {
      throwInvalid(sharpenInvalid, 'frameRate');
    }
    requireFiniteNumber(
      durationSeconds,
      'durationSeconds',
      code: sharpenInvalid,
    );
    if (durationSeconds < sharpenMinDurationSeconds ||
        durationSeconds > sharpenMaxDurationSeconds) {
      throwInvalid(sharpenInvalid, 'durationSeconds');
    }
    final frames = countSharpenFrames(
      durationSeconds: durationSeconds,
      frameRate: frameRate,
    );
    if (frames < 2 || frames > sharpenMaxFrameCount) {
      throwInvalid(sharpenInvalid, 'frameCount');
    }
    SharpenPresetId.fromId(presetId);
    if (lumaMsizeX != null) {
      requireIntInRange(
        lumaMsizeX,
        'lumaMsizeX',
        code: sharpenInvalid,
        min: -sharpenMaxSafeInt,
        max: sharpenMaxSafeInt,
      );
    }
    if (lumaMsizeY != null) {
      requireIntInRange(
        lumaMsizeY,
        'lumaMsizeY',
        code: sharpenInvalid,
        min: -sharpenMaxSafeInt,
        max: sharpenMaxSafeInt,
      );
    }
    if (chromaMsizeX != null) {
      requireIntInRange(
        chromaMsizeX,
        'chromaMsizeX',
        code: sharpenInvalid,
        min: -sharpenMaxSafeInt,
        max: sharpenMaxSafeInt,
      );
    }
    if (chromaMsizeY != null) {
      requireIntInRange(
        chromaMsizeY,
        'chromaMsizeY',
        code: sharpenInvalid,
        min: -sharpenMaxSafeInt,
        max: sharpenMaxSafeInt,
      );
    }
    if (lumaAmount != null) {
      requireFiniteNumber(lumaAmount, 'lumaAmount', code: sharpenInvalid);
    }
    if (chromaAmount != null) {
      requireFiniteNumber(chromaAmount, 'chromaAmount', code: sharpenInvalid);
    }
    return SharpenRequest._(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: presetId,
      lumaMsizeX: lumaMsizeX,
      lumaMsizeY: lumaMsizeY,
      lumaAmount: lumaAmount,
      chromaMsizeX: chromaMsizeX,
      chromaMsizeY: chromaMsizeY,
      chromaAmount: chromaAmount,
    );
  }

  const SharpenRequest._({
    required this.width,
    required this.height,
    required this.frameRate,
    required this.durationSeconds,
    required this.presetId,
    required this.lumaMsizeX,
    required this.lumaMsizeY,
    required this.lumaAmount,
    required this.chromaMsizeX,
    required this.chromaMsizeY,
    required this.chromaAmount,
  });

  static const jsonKeys = <String>[
    'chromaAmount',
    'chromaMsizeX',
    'chromaMsizeY',
    'durationSeconds',
    'frameRate',
    'height',
    'lumaAmount',
    'lumaMsizeX',
    'lumaMsizeY',
    'presetId',
    'width',
  ];

  final int width;
  final int height;
  final double frameRate;
  final double durationSeconds;
  final String presetId;

  /// Optional caller luma matrix width (pre-clamp). Null means use
  /// the catalog preset.
  final int? lumaMsizeX;

  /// Optional caller luma matrix height (pre-clamp).
  final int? lumaMsizeY;

  /// Optional caller luma amount `la` (pre-clamp).
  final double? lumaAmount;

  /// Optional caller chroma matrix width (pre-clamp).
  final int? chromaMsizeX;

  /// Optional caller chroma matrix height (pre-clamp).
  final int? chromaMsizeY;

  /// Optional caller chroma amount `ca` (pre-clamp).
  final double? chromaAmount;

  /// Frame count implied by duration × frame rate, rounded to nearest.
  int get frameCount => countSharpenFrames(
    durationSeconds: durationSeconds,
    frameRate: frameRate,
  );

  Map<String, dynamic> toJson() => {
    'chromaAmount': chromaAmount,
    'chromaMsizeX': chromaMsizeX,
    'chromaMsizeY': chromaMsizeY,
    'durationSeconds': durationSeconds,
    'frameRate': frameRate,
    'height': height,
    'lumaAmount': lumaAmount,
    'lumaMsizeX': lumaMsizeX,
    'lumaMsizeY': lumaMsizeY,
    'presetId': presetId,
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => sharpenCanonicalHash(toJson());

  factory SharpenRequest.fromJson(Map<String, dynamic> json) {
    return SharpenRequest(
      width: requireIntInRange(
        json['width'],
        'width',
        code: sharpenInvalid,
        min: 1,
        max: sharpenMaxDimension,
      ),
      height: requireIntInRange(
        json['height'],
        'height',
        code: sharpenInvalid,
        min: 1,
        max: sharpenMaxDimension,
      ),
      frameRate: requireFinite(
        json['frameRate'],
        'frameRate',
        code: sharpenInvalid,
      ),
      durationSeconds: requireFinite(
        json['durationSeconds'],
        'durationSeconds',
        code: sharpenInvalid,
      ),
      presetId: requireNonEmptyString(
        json['presetId'],
        'presetId',
        code: sharpenInvalid,
      ),
      lumaMsizeX: _optionalInt(json['lumaMsizeX'], 'lumaMsizeX'),
      lumaMsizeY: _optionalInt(json['lumaMsizeY'], 'lumaMsizeY'),
      lumaAmount: _optionalFinite(json['lumaAmount'], 'lumaAmount'),
      chromaMsizeX: _optionalInt(json['chromaMsizeX'], 'chromaMsizeX'),
      chromaMsizeY: _optionalInt(json['chromaMsizeY'], 'chromaMsizeY'),
      chromaAmount: _optionalFinite(json['chromaAmount'], 'chromaAmount'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SharpenRequest && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

int? _optionalInt(Object? value, String path) {
  if (value == null) return null;
  return requireIntInRange(
    value,
    path,
    code: sharpenInvalid,
    min: -sharpenMaxSafeInt,
    max: sharpenMaxSafeInt,
  );
}

double? _optionalFinite(Object? value, String path) {
  if (value == null) return null;
  return requireFinite(value, path, code: sharpenInvalid);
}

/// Diagnostic severity on a sharpen plan.
enum SharpenSeverity { info, warning, error }

/// A single planner diagnostic with a stable [code] and bilingual
/// messages.
final class SharpenDiagnostic {
  factory SharpenDiagnostic({
    required String code,
    required SharpenSeverity severity,
    required String messageZh,
    required String messageEn,
  }) {
    if (code.isEmpty) {
      throwInvalid(sharpenInvalid, 'code');
    }
    if (messageZh.isEmpty) {
      throwInvalid(sharpenInvalid, 'messageZh');
    }
    if (messageEn.isEmpty) {
      throwInvalid(sharpenInvalid, 'messageEn');
    }
    return SharpenDiagnostic._(
      code: code,
      severity: severity,
      messageZh: messageZh,
      messageEn: messageEn,
    );
  }

  const SharpenDiagnostic._({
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
  final SharpenSeverity severity;
  final String messageZh;
  final String messageEn;

  Map<String, dynamic> toJson() => {
    'code': code,
    'messageEn': messageEn,
    'messageZh': messageZh,
    'severity': severity.name,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => sharpenCanonicalHash(toJson());

  factory SharpenDiagnostic.fromJson(Map<String, dynamic> json) {
    return SharpenDiagnostic(
      code: requireNonEmptyString(json['code'], 'code', code: sharpenInvalid),
      severity: requireEnum(
        json['severity'],
        'severity',
        SharpenSeverity.values,
        code: sharpenInvalid,
      ),
      messageZh: requireNonEmptyString(
        json['messageZh'],
        'messageZh',
        code: sharpenInvalid,
      ),
      messageEn: requireNonEmptyString(
        json['messageEn'],
        'messageEn',
        code: sharpenInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SharpenDiagnostic && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable result of [SharpenPlanner.plan].
///
/// Never carries a sharpen detection intensity; only the
/// caller-supplied (or catalogued) matrix / amount contract plus the
/// compiled `unsharp` graph.
final class SharpenPlan {
  factory SharpenPlan({
    required bool ok,
    String? errorCode,
    required SharpenRequest request,
    required SharpenPreset preset,
    required String filterGraph,
    required List<String> filterNames,
    required int lumaMsizeX,
    required int lumaMsizeY,
    required double lumaAmount,
    required int chromaMsizeX,
    required int chromaMsizeY,
    required double chromaAmount,
    required bool matrixClamped,
    required bool matrixSpanClamped,
    required bool amountClamped,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required int frameCount,
    required List<SharpenDiagnostic> diagnostics,
  }) {
    if (ok && errorCode != null) {
      throwInvalid(sharpenInvalid, 'errorCode');
    }
    if (!ok && errorCode != null && errorCode.isEmpty) {
      throwInvalid(sharpenInvalid, 'errorCode');
    }
    if (appliedFilter && filterGraph.isEmpty) {
      throwInvalid(sharpenInvalid, 'filterGraph');
    }
    if (!appliedFilter && filterGraph.isNotEmpty) {
      throwInvalid(sharpenInvalid, 'filterGraph');
    }
    if (appliedFilter && pixelsUnchanged) {
      throwInvalid(sharpenInvalid, 'pixelsUnchanged');
    }
    if (!appliedFilter && !pixelsUnchanged) {
      throwInvalid(sharpenInvalid, 'pixelsUnchanged');
    }
    if (reportOnly && appliedFilter) {
      throwInvalid(sharpenInvalid, 'appliedFilter');
    }
    _requireLegalMatrix('lumaMsizeX', lumaMsizeX);
    _requireLegalMatrix('lumaMsizeY', lumaMsizeY);
    _requireLegalMatrix('chromaMsizeX', chromaMsizeX);
    _requireLegalMatrix('chromaMsizeY', chromaMsizeY);
    if (sharpenMatrixHalfSpan(lumaMsizeX, lumaMsizeY) >
        sharpenMaxMatrixHalfSpan) {
      throwInvalid(sharpenInvalid, 'lumaMatrixSpan');
    }
    if (sharpenMatrixHalfSpan(chromaMsizeX, chromaMsizeY) >
        sharpenMaxMatrixHalfSpan) {
      throwInvalid(sharpenInvalid, 'chromaMatrixSpan');
    }
    requireFiniteNumber(lumaAmount, 'lumaAmount', code: sharpenInvalid);
    if (lumaAmount < sharpenMinAmount || lumaAmount > sharpenMaxAmount) {
      throwInvalid(sharpenInvalid, 'lumaAmount');
    }
    requireFiniteNumber(chromaAmount, 'chromaAmount', code: sharpenInvalid);
    if (chromaAmount < sharpenMinAmount || chromaAmount > sharpenMaxAmount) {
      throwInvalid(sharpenInvalid, 'chromaAmount');
    }
    requireIntInRange(
      frameCount,
      'frameCount',
      code: sharpenInvalid,
      min: 2,
      max: sharpenMaxFrameCount,
    );
    if (appliedFilter) {
      if (filterNames.length != 1 || filterNames.first != 'unsharp') {
        throwInvalid(sharpenInvalid, 'filterNames');
      }
    } else if (filterNames.isNotEmpty) {
      throwInvalid(sharpenInvalid, 'filterNames');
    }
    return SharpenPlan._(
      ok: ok,
      errorCode: errorCode,
      request: request,
      preset: preset,
      filterGraph: filterGraph,
      filterNames: List<String>.unmodifiable(filterNames),
      lumaMsizeX: lumaMsizeX,
      lumaMsizeY: lumaMsizeY,
      lumaAmount: lumaAmount,
      chromaMsizeX: chromaMsizeX,
      chromaMsizeY: chromaMsizeY,
      chromaAmount: chromaAmount,
      matrixClamped: matrixClamped,
      matrixSpanClamped: matrixSpanClamped,
      amountClamped: amountClamped,
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: frameCount,
      diagnostics: List<SharpenDiagnostic>.unmodifiable(diagnostics),
    );
  }

  const SharpenPlan._({
    required this.ok,
    required this.errorCode,
    required this.request,
    required this.preset,
    required this.filterGraph,
    required this.filterNames,
    required this.lumaMsizeX,
    required this.lumaMsizeY,
    required this.lumaAmount,
    required this.chromaMsizeX,
    required this.chromaMsizeY,
    required this.chromaAmount,
    required this.matrixClamped,
    required this.matrixSpanClamped,
    required this.amountClamped,
    required this.appliedFilter,
    required this.reportOnly,
    required this.pixelsUnchanged,
    required this.frameCount,
    required this.diagnostics,
  });

  static const jsonKeys = <String>[
    'amountClamped',
    'appliedFilter',
    'chromaAmount',
    'chromaMsizeX',
    'chromaMsizeY',
    'diagnostics',
    'errorCode',
    'filterGraph',
    'filterNames',
    'frameCount',
    'lumaAmount',
    'lumaMsizeX',
    'lumaMsizeY',
    'matrixClamped',
    'matrixSpanClamped',
    'ok',
    'pixelsUnchanged',
    'preset',
    'reportOnly',
    'request',
    'schemaVersion',
  ];

  final bool ok;
  final String? errorCode;
  final SharpenRequest request;
  final SharpenPreset preset;
  final String filterGraph;
  final List<String> filterNames;
  final int lumaMsizeX;
  final int lumaMsizeY;
  final double lumaAmount;
  final int chromaMsizeX;
  final int chromaMsizeY;
  final double chromaAmount;
  final bool matrixClamped;
  final bool matrixSpanClamped;
  final bool amountClamped;
  final bool appliedFilter;
  final bool reportOnly;
  final bool pixelsUnchanged;
  final int frameCount;
  final List<SharpenDiagnostic> diagnostics;

  String get presetId => preset.id.id;

  Map<String, dynamic> toJson() => {
    'amountClamped': amountClamped,
    'appliedFilter': appliedFilter,
    'chromaAmount': chromaAmount,
    'chromaMsizeX': chromaMsizeX,
    'chromaMsizeY': chromaMsizeY,
    'diagnostics': [for (final item in diagnostics) item.toJson()],
    'errorCode': errorCode,
    'filterGraph': filterGraph,
    'filterNames': List<String>.from(filterNames),
    'frameCount': frameCount,
    'lumaAmount': lumaAmount,
    'lumaMsizeX': lumaMsizeX,
    'lumaMsizeY': lumaMsizeY,
    'matrixClamped': matrixClamped,
    'matrixSpanClamped': matrixSpanClamped,
    'ok': ok,
    'pixelsUnchanged': pixelsUnchanged,
    'preset': preset.toJson(),
    'reportOnly': reportOnly,
    'request': request.toJson(),
    'schemaVersion': sharpenSchemaVersion,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => sharpenCanonicalHash(toJson());

  factory SharpenPlan.fromJson(Map<String, dynamic> json) {
    final schema = requireNonEmptyString(
      json['schemaVersion'],
      'schemaVersion',
      code: sharpenInvalid,
    );
    if (schema != sharpenSchemaVersion) {
      throwInvalid(sharpenInvalid, 'schemaVersion');
    }
    final ok = json['ok'];
    if (ok is! bool) {
      throwInvalid(sharpenInvalid, 'ok');
    }
    final appliedFilter = json['appliedFilter'];
    if (appliedFilter is! bool) {
      throwInvalid(sharpenInvalid, 'appliedFilter');
    }
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(sharpenInvalid, 'reportOnly');
    }
    final pixelsUnchanged = json['pixelsUnchanged'];
    if (pixelsUnchanged is! bool) {
      throwInvalid(sharpenInvalid, 'pixelsUnchanged');
    }
    final matrixClamped = json['matrixClamped'];
    if (matrixClamped is! bool) {
      throwInvalid(sharpenInvalid, 'matrixClamped');
    }
    final matrixSpanClamped = json['matrixSpanClamped'];
    if (matrixSpanClamped is! bool) {
      throwInvalid(sharpenInvalid, 'matrixSpanClamped');
    }
    final amountClamped = json['amountClamped'];
    if (amountClamped is! bool) {
      throwInvalid(sharpenInvalid, 'amountClamped');
    }
    final rawError = json['errorCode'];
    final errorCode = rawError == null
        ? null
        : requireNonEmptyString(rawError, 'errorCode', code: sharpenInvalid);
    final rawNames = requireList(
      json['filterNames'],
      'filterNames',
      code: sharpenInvalid,
    );
    final filterNames = <String>[
      for (var i = 0; i < rawNames.length; i++)
        requireNonEmptyString(
          rawNames[i],
          'filterNames[$i]',
          code: sharpenInvalid,
        ),
    ];
    final rawDiagnostics = requireList(
      json['diagnostics'],
      'diagnostics',
      code: sharpenInvalid,
    );
    return SharpenPlan(
      ok: ok,
      errorCode: errorCode,
      request: SharpenRequest.fromJson(
        requireObject(json['request'], 'request', code: sharpenInvalid),
      ),
      preset: SharpenPreset.fromJson(
        requireObject(json['preset'], 'preset', code: sharpenInvalid),
      ),
      filterGraph: json['filterGraph'] is String
          ? json['filterGraph'] as String
          : throwInvalid(sharpenInvalid, 'filterGraph'),
      filterNames: filterNames,
      lumaMsizeX: requireIntInRange(
        json['lumaMsizeX'],
        'lumaMsizeX',
        code: sharpenInvalid,
        min: sharpenMinMatrixSize,
        max: sharpenMaxMatrixSize,
      ),
      lumaMsizeY: requireIntInRange(
        json['lumaMsizeY'],
        'lumaMsizeY',
        code: sharpenInvalid,
        min: sharpenMinMatrixSize,
        max: sharpenMaxMatrixSize,
      ),
      lumaAmount: requireFinite(
        json['lumaAmount'],
        'lumaAmount',
        code: sharpenInvalid,
      ),
      chromaMsizeX: requireIntInRange(
        json['chromaMsizeX'],
        'chromaMsizeX',
        code: sharpenInvalid,
        min: sharpenMinMatrixSize,
        max: sharpenMaxMatrixSize,
      ),
      chromaMsizeY: requireIntInRange(
        json['chromaMsizeY'],
        'chromaMsizeY',
        code: sharpenInvalid,
        min: sharpenMinMatrixSize,
        max: sharpenMaxMatrixSize,
      ),
      chromaAmount: requireFinite(
        json['chromaAmount'],
        'chromaAmount',
        code: sharpenInvalid,
      ),
      matrixClamped: matrixClamped,
      matrixSpanClamped: matrixSpanClamped,
      amountClamped: amountClamped,
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: requireIntInRange(
        json['frameCount'],
        'frameCount',
        code: sharpenInvalid,
        min: 2,
        max: sharpenMaxFrameCount,
      ),
      diagnostics: [
        for (var i = 0; i < rawDiagnostics.length; i++)
          SharpenDiagnostic.fromJson(
            requireObject(
              rawDiagnostics[i],
              'diagnostics[$i]',
              code: sharpenInvalid,
            ),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SharpenPlan && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

void _requireLegalMatrix(String path, int size) {
  requireIntInRange(
    size,
    path,
    code: sharpenInvalid,
    min: sharpenMinMatrixSize,
    max: sharpenMaxMatrixSize,
  );
  if (size.isEven) {
    throwInvalid(sharpenInvalid, path);
  }
}

/// Rounded frame count implied by [durationSeconds] × [frameRate].
int countSharpenFrames({
  required double durationSeconds,
  required double frameRate,
}) {
  requireFiniteNumber(durationSeconds, 'durationSeconds', code: sharpenInvalid);
  requireFiniteNumber(frameRate, 'frameRate', code: sharpenInvalid);
  final product = durationSeconds * frameRate;
  if (!product.isFinite || product > sharpenMaxSafeInt) {
    throwInvalid(sharpenInvalid, 'frameCount');
  }
  return product.round();
}
