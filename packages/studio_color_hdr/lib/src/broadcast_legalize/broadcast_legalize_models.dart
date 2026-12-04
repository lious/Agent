/// Request, optional scopes summary, diagnostics and plan types for
/// the Increment 24.03 broadcast legalize planner. Web-safe: no
/// `dart:io`.
library;

import '../color_space.dart';
import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import '../scopes/video_scope_report.dart';
import 'broadcast_legalize_codes.dart';
import 'broadcast_legalize_hash.dart';
import 'broadcast_legalize_preset.dart';

export 'broadcast_legalize_hash.dart'
    show broadcastLegalizeCanonicalHash, sha256Hex;

/// Lightweight, optional scopes excerpt consumed by the planner.
/// Built from an existing [BroadcastGamutAudit] or [VideoScopeReport]
/// without modifying the scopes module.
final class BroadcastLegalizeScopeSummary {
  factory BroadcastLegalizeScopeSummary({
    required double superBlackRatio,
    required double superWhiteRatio,
    required double outOfGamutRatio,
    required double legalMin,
    required double legalMax,
    required bool isBroadcastLegal,
  }) {
    requireUnitRange(
      superBlackRatio,
      'superBlackRatio',
      code: broadcastLegalizeInvalid,
    );
    requireUnitRange(
      superWhiteRatio,
      'superWhiteRatio',
      code: broadcastLegalizeInvalid,
    );
    requireUnitRange(
      outOfGamutRatio,
      'outOfGamutRatio',
      code: broadcastLegalizeInvalid,
    );
    requireFiniteNumber(legalMin, 'legalMin', code: broadcastLegalizeInvalid);
    requireFiniteNumber(legalMax, 'legalMax', code: broadcastLegalizeInvalid);
    if (!(legalMin < legalMax)) {
      throwInvalid(broadcastLegalizeInvalid, 'legalRange');
    }
    return BroadcastLegalizeScopeSummary._(
      superBlackRatio: superBlackRatio,
      superWhiteRatio: superWhiteRatio,
      outOfGamutRatio: outOfGamutRatio,
      legalMin: legalMin,
      legalMax: legalMax,
      isBroadcastLegal: isBroadcastLegal,
    );
  }

  const BroadcastLegalizeScopeSummary._({
    required this.superBlackRatio,
    required this.superWhiteRatio,
    required this.outOfGamutRatio,
    required this.legalMin,
    required this.legalMax,
    required this.isBroadcastLegal,
  });

  factory BroadcastLegalizeScopeSummary.fromGamutAudit(
    BroadcastGamutAudit audit,
  ) {
    return BroadcastLegalizeScopeSummary(
      superBlackRatio: audit.superBlackRatio,
      superWhiteRatio: audit.superWhiteRatio,
      outOfGamutRatio: audit.outOfGamutRatio,
      legalMin: audit.legalMin,
      legalMax: audit.legalMax,
      isBroadcastLegal: audit.isBroadcastLegal,
    );
  }

  factory BroadcastLegalizeScopeSummary.fromReport(VideoScopeReport report) {
    return BroadcastLegalizeScopeSummary.fromGamutAudit(report.gamutAudit);
  }

  static const jsonKeys = <String>[
    'isBroadcastLegal',
    'legalMax',
    'legalMin',
    'outOfGamutRatio',
    'superBlackRatio',
    'superWhiteRatio',
  ];

  final double superBlackRatio;
  final double superWhiteRatio;
  final double outOfGamutRatio;
  final double legalMin;
  final double legalMax;
  final bool isBroadcastLegal;

  /// Combined illegal-sample ratio used for the unsafe-clip guard.
  double get combinedIllegalRatio =>
      superBlackRatio + superWhiteRatio + outOfGamutRatio;

  Map<String, dynamic> toJson() => {
    'isBroadcastLegal': isBroadcastLegal,
    'legalMax': legalMax,
    'legalMin': legalMin,
    'outOfGamutRatio': outOfGamutRatio,
    'superBlackRatio': superBlackRatio,
    'superWhiteRatio': superWhiteRatio,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => broadcastLegalizeCanonicalHash(toJson());

  factory BroadcastLegalizeScopeSummary.fromJson(Map<String, dynamic> json) {
    final isBroadcastLegal = json['isBroadcastLegal'];
    if (isBroadcastLegal is! bool) {
      throwInvalid(broadcastLegalizeInvalid, 'isBroadcastLegal');
    }
    return BroadcastLegalizeScopeSummary(
      superBlackRatio: requireFinite(
        json['superBlackRatio'],
        'superBlackRatio',
        code: broadcastLegalizeInvalid,
      ),
      superWhiteRatio: requireFinite(
        json['superWhiteRatio'],
        'superWhiteRatio',
        code: broadcastLegalizeInvalid,
      ),
      outOfGamutRatio: requireFinite(
        json['outOfGamutRatio'],
        'outOfGamutRatio',
        code: broadcastLegalizeInvalid,
      ),
      legalMin: requireFinite(
        json['legalMin'],
        'legalMin',
        code: broadcastLegalizeInvalid,
      ),
      legalMax: requireFinite(
        json['legalMax'],
        'legalMax',
        code: broadcastLegalizeInvalid,
      ),
      isBroadcastLegal: isBroadcastLegal,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BroadcastLegalizeScopeSummary &&
      other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable planner input: frame size, source range, Rec.709 SDR
/// color space, bit depth, preset and optional scopes excerpt.
final class BroadcastLegalizeRequest {
  factory BroadcastLegalizeRequest({
    required int width,
    required int height,
    required String presetId,
    SampleRangeKind sourceRange = SampleRangeKind.full,
    ColorSpaceKind colorSpace = ColorSpaceKind.rec709Srgb,
    BitDepth bitDepth = BitDepth.bit8,
    BroadcastLegalizeScopeSummary? scopeSummary,
  }) {
    requireIntInRange(
      width,
      'width',
      code: broadcastLegalizeInvalid,
      min: 1,
      max: broadcastLegalizeMaxDimension,
    );
    requireIntInRange(
      height,
      'height',
      code: broadcastLegalizeInvalid,
      min: 1,
      max: broadcastLegalizeMaxDimension,
    );
    if (colorSpace != ColorSpaceKind.rec709Srgb) {
      throwInvalid(broadcastLegalizeUnsupportedColorSpace, 'colorSpace');
    }
    // Validates the identifier even when the caller only wants a
    // request object (the planner also resolves the preset).
    BroadcastLegalizePresetId.fromId(presetId);
    return BroadcastLegalizeRequest._(
      width: width,
      height: height,
      presetId: presetId,
      sourceRange: sourceRange,
      colorSpace: colorSpace,
      bitDepth: bitDepth,
      scopeSummary: scopeSummary,
    );
  }

  const BroadcastLegalizeRequest._({
    required this.width,
    required this.height,
    required this.presetId,
    required this.sourceRange,
    required this.colorSpace,
    required this.bitDepth,
    required this.scopeSummary,
  });

  static const jsonKeys = <String>[
    'bitDepth',
    'colorSpace',
    'height',
    'presetId',
    'scopeSummary',
    'sourceRange',
    'width',
  ];

  final int width;
  final int height;
  final String presetId;
  final SampleRangeKind sourceRange;
  final ColorSpaceKind colorSpace;
  final BitDepth bitDepth;
  final BroadcastLegalizeScopeSummary? scopeSummary;

  Map<String, dynamic> toJson() => {
    'bitDepth': bitDepth.name,
    'colorSpace': colorSpace.name,
    'height': height,
    'presetId': presetId,
    'scopeSummary': scopeSummary?.toJson(),
    'sourceRange': sourceRange.name,
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => broadcastLegalizeCanonicalHash(toJson());

  factory BroadcastLegalizeRequest.fromJson(Map<String, dynamic> json) {
    final rawSummary = json['scopeSummary'];
    return BroadcastLegalizeRequest(
      width: requireIntInRange(
        json['width'],
        'width',
        code: broadcastLegalizeInvalid,
        min: 1,
        max: broadcastLegalizeMaxDimension,
      ),
      height: requireIntInRange(
        json['height'],
        'height',
        code: broadcastLegalizeInvalid,
        min: 1,
        max: broadcastLegalizeMaxDimension,
      ),
      presetId: requireNonEmptyString(
        json['presetId'],
        'presetId',
        code: broadcastLegalizeInvalid,
      ),
      sourceRange: requireEnum(
        json['sourceRange'],
        'sourceRange',
        SampleRangeKind.values,
        code: broadcastLegalizeInvalid,
      ),
      colorSpace: requireEnum(
        json['colorSpace'],
        'colorSpace',
        ColorSpaceKind.values,
        code: broadcastLegalizeInvalid,
      ),
      bitDepth: requireEnum(
        json['bitDepth'],
        'bitDepth',
        BitDepth.values,
        code: broadcastLegalizeInvalid,
      ),
      scopeSummary: rawSummary == null
          ? null
          : BroadcastLegalizeScopeSummary.fromJson(
              requireObject(
                rawSummary,
                'scopeSummary',
                code: broadcastLegalizeInvalid,
              ),
            ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BroadcastLegalizeRequest && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Diagnostic severity on a legalize plan.
enum BroadcastLegalizeSeverity { info, warning, error }

/// A single planner diagnostic with a stable [code] and bilingual
/// messages.
final class BroadcastLegalizeDiagnostic {
  factory BroadcastLegalizeDiagnostic({
    required String code,
    required BroadcastLegalizeSeverity severity,
    required String messageZh,
    required String messageEn,
  }) {
    if (code.isEmpty) {
      throwInvalid(broadcastLegalizeInvalid, 'code');
    }
    if (messageZh.isEmpty) {
      throwInvalid(broadcastLegalizeInvalid, 'messageZh');
    }
    if (messageEn.isEmpty) {
      throwInvalid(broadcastLegalizeInvalid, 'messageEn');
    }
    return BroadcastLegalizeDiagnostic._(
      code: code,
      severity: severity,
      messageZh: messageZh,
      messageEn: messageEn,
    );
  }

  const BroadcastLegalizeDiagnostic._({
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
  final BroadcastLegalizeSeverity severity;
  final String messageZh;
  final String messageEn;

  Map<String, dynamic> toJson() => {
    'code': code,
    'messageEn': messageEn,
    'messageZh': messageZh,
    'severity': severity.name,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => broadcastLegalizeCanonicalHash(toJson());

  factory BroadcastLegalizeDiagnostic.fromJson(Map<String, dynamic> json) {
    return BroadcastLegalizeDiagnostic(
      code: requireNonEmptyString(
        json['code'],
        'code',
        code: broadcastLegalizeInvalid,
      ),
      severity: requireEnum(
        json['severity'],
        'severity',
        BroadcastLegalizeSeverity.values,
        code: broadcastLegalizeInvalid,
      ),
      messageZh: requireNonEmptyString(
        json['messageZh'],
        'messageZh',
        code: broadcastLegalizeInvalid,
      ),
      messageEn: requireNonEmptyString(
        json['messageEn'],
        'messageEn',
        code: broadcastLegalizeInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BroadcastLegalizeDiagnostic &&
      other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable result of [BroadcastLegalizePlanner.plan].
final class BroadcastLegalizePlan {
  factory BroadcastLegalizePlan({
    required bool ok,
    String? errorCode,
    required BroadcastLegalizeRequest request,
    required BroadcastLegalizePreset preset,
    required String filterGraph,
    required List<String> filterNames,
    required int legalMinCode,
    required int legalMaxCode,
    required int midGrayCode,
    required bool alreadyLegal,
    required bool appliedHardLimit,
    required bool appliedSoftShoulder,
    required bool midGrayPreserved,
    required List<BroadcastLegalizeDiagnostic> diagnostics,
  }) {
    if (filterGraph.isEmpty) {
      throwInvalid(broadcastLegalizeInvalid, 'filterGraph');
    }
    if (ok && errorCode != null) {
      throwInvalid(broadcastLegalizeInvalid, 'errorCode');
    }
    if (!ok && errorCode != null && errorCode.isEmpty) {
      throwInvalid(broadcastLegalizeInvalid, 'errorCode');
    }
    requireIntInRange(
      legalMinCode,
      'legalMinCode',
      code: broadcastLegalizeInvalid,
      min: 0,
      max: BroadcastLegalizePreset.maxCodeForBitDepth(request.bitDepth),
    );
    requireIntInRange(
      legalMaxCode,
      'legalMaxCode',
      code: broadcastLegalizeInvalid,
      min: 0,
      max: BroadcastLegalizePreset.maxCodeForBitDepth(request.bitDepth),
    );
    if (legalMinCode >= legalMaxCode) {
      throwInvalid(broadcastLegalizeInvalid, 'legalRange');
    }
    return BroadcastLegalizePlan._(
      ok: ok,
      errorCode: errorCode,
      request: request,
      preset: preset,
      filterGraph: filterGraph,
      filterNames: List<String>.unmodifiable(filterNames),
      legalMinCode: legalMinCode,
      legalMaxCode: legalMaxCode,
      midGrayCode: midGrayCode,
      alreadyLegal: alreadyLegal,
      appliedHardLimit: appliedHardLimit,
      appliedSoftShoulder: appliedSoftShoulder,
      midGrayPreserved: midGrayPreserved,
      diagnostics: List<BroadcastLegalizeDiagnostic>.unmodifiable(diagnostics),
    );
  }

  const BroadcastLegalizePlan._({
    required this.ok,
    required this.errorCode,
    required this.request,
    required this.preset,
    required this.filterGraph,
    required this.filterNames,
    required this.legalMinCode,
    required this.legalMaxCode,
    required this.midGrayCode,
    required this.alreadyLegal,
    required this.appliedHardLimit,
    required this.appliedSoftShoulder,
    required this.midGrayPreserved,
    required this.diagnostics,
  });

  static const jsonKeys = <String>[
    'alreadyLegal',
    'appliedHardLimit',
    'appliedSoftShoulder',
    'diagnostics',
    'errorCode',
    'filterGraph',
    'filterNames',
    'legalMaxCode',
    'legalMinCode',
    'midGrayCode',
    'midGrayPreserved',
    'ok',
    'preset',
    'request',
    'schemaVersion',
    'targetRange',
  ];

  final bool ok;
  final String? errorCode;
  final BroadcastLegalizeRequest request;
  final BroadcastLegalizePreset preset;
  final String filterGraph;
  final List<String> filterNames;
  final int legalMinCode;
  final int legalMaxCode;
  final int midGrayCode;
  final bool alreadyLegal;
  final bool appliedHardLimit;
  final bool appliedSoftShoulder;
  final bool midGrayPreserved;
  final List<BroadcastLegalizeDiagnostic> diagnostics;

  String get presetId => preset.id.id;

  SampleRangeKind get targetRange => preset.targetRange;

  /// Map an integer code through the planned legalize curve.
  ///
  /// Hard limiter is a clamp to [[legalMinCode], [legalMaxCode]].
  /// Soft shoulder is piecewise-linear through the documented
  /// `curves` anchors (FFmpeg `pchip` may differ by a code or two
  /// at the tails; mid-gray is exact).
  int mapCode(int code) {
    final maxCode = BroadcastLegalizePreset.maxCodeForBitDepth(
      request.bitDepth,
    );
    requireIntInRange(
      code,
      'code',
      code: broadcastLegalizeInvalid,
      min: 0,
      max: maxCode,
    );
    if (appliedHardLimit) {
      if (code < legalMinCode) return legalMinCode;
      if (code > legalMaxCode) return legalMaxCode;
      return code;
    }
    if (appliedSoftShoulder) {
      final y = mapNormalized(code / maxCode);
      final mapped = (y * maxCode).round();
      if (mapped < 0) return 0;
      if (mapped > maxCode) return maxCode;
      return mapped;
    }
    return code;
  }

  /// Map a display-referred normalized channel through the planned
  /// curve. Mid-gray `0.5` is always unchanged when
  /// [midGrayPreserved] is true.
  double mapNormalized(double value) {
    requireFiniteNumber(value, 'value', code: broadcastLegalizeInvalid);
    final maxCode = BroadcastLegalizePreset.maxCodeForBitDepth(
      request.bitDepth,
    );
    if (appliedHardLimit) {
      final minN = legalMinCode / maxCode;
      final maxN = legalMaxCode / maxCode;
      if (value < minN) return minN;
      if (value > maxN) return maxN;
      return value;
    }
    if (appliedSoftShoulder) {
      return _mapSoftShoulder(value);
    }
    return value;
  }

  Map<String, dynamic> toJson() => {
    'alreadyLegal': alreadyLegal,
    'appliedHardLimit': appliedHardLimit,
    'appliedSoftShoulder': appliedSoftShoulder,
    'diagnostics': [for (final item in diagnostics) item.toJson()],
    'errorCode': errorCode,
    'filterGraph': filterGraph,
    'filterNames': List<String>.from(filterNames),
    'legalMaxCode': legalMaxCode,
    'legalMinCode': legalMinCode,
    'midGrayCode': midGrayCode,
    'midGrayPreserved': midGrayPreserved,
    'ok': ok,
    'preset': preset.toJson(),
    'request': request.toJson(),
    'schemaVersion': broadcastLegalizeSchemaVersion,
    'targetRange': targetRange.name,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => broadcastLegalizeCanonicalHash(toJson());

  factory BroadcastLegalizePlan.fromJson(Map<String, dynamic> json) {
    final schema = requireNonEmptyString(
      json['schemaVersion'],
      'schemaVersion',
      code: broadcastLegalizeInvalid,
    );
    if (schema != broadcastLegalizeSchemaVersion) {
      throwInvalid(broadcastLegalizeInvalid, 'schemaVersion');
    }
    final rawNames = json['filterNames'];
    if (rawNames is! List) {
      throwInvalid(broadcastLegalizeInvalid, 'filterNames');
    }
    final rawDiagnostics = json['diagnostics'];
    if (rawDiagnostics is! List) {
      throwInvalid(broadcastLegalizeInvalid, 'diagnostics');
    }
    final ok = json['ok'];
    final alreadyLegal = json['alreadyLegal'];
    final appliedHardLimit = json['appliedHardLimit'];
    final appliedSoftShoulder = json['appliedSoftShoulder'];
    final midGrayPreserved = json['midGrayPreserved'];
    if (ok is! bool) {
      throwInvalid(broadcastLegalizeInvalid, 'ok');
    }
    if (alreadyLegal is! bool) {
      throwInvalid(broadcastLegalizeInvalid, 'alreadyLegal');
    }
    if (appliedHardLimit is! bool) {
      throwInvalid(broadcastLegalizeInvalid, 'appliedHardLimit');
    }
    if (appliedSoftShoulder is! bool) {
      throwInvalid(broadcastLegalizeInvalid, 'appliedSoftShoulder');
    }
    if (midGrayPreserved is! bool) {
      throwInvalid(broadcastLegalizeInvalid, 'midGrayPreserved');
    }
    final rawError = json['errorCode'];
    final request = BroadcastLegalizeRequest.fromJson(
      requireObject(json['request'], 'request', code: broadcastLegalizeInvalid),
    );
    return BroadcastLegalizePlan(
      ok: ok,
      errorCode: rawError == null
          ? null
          : requireNonEmptyString(
              rawError,
              'errorCode',
              code: broadcastLegalizeInvalid,
            ),
      request: request,
      preset: BroadcastLegalizePreset.fromJson(
        requireObject(json['preset'], 'preset', code: broadcastLegalizeInvalid),
      ),
      filterGraph: requireNonEmptyString(
        json['filterGraph'],
        'filterGraph',
        code: broadcastLegalizeInvalid,
      ),
      filterNames: [
        for (var i = 0; i < rawNames.length; i++)
          requireNonEmptyString(
            rawNames[i],
            'filterNames[$i]',
            code: broadcastLegalizeInvalid,
          ),
      ],
      legalMinCode: requireIntInRange(
        json['legalMinCode'],
        'legalMinCode',
        code: broadcastLegalizeInvalid,
        min: 0,
        max: BroadcastLegalizePreset.maxCodeForBitDepth(request.bitDepth),
      ),
      legalMaxCode: requireIntInRange(
        json['legalMaxCode'],
        'legalMaxCode',
        code: broadcastLegalizeInvalid,
        min: 0,
        max: BroadcastLegalizePreset.maxCodeForBitDepth(request.bitDepth),
      ),
      midGrayCode: requireIntInRange(
        json['midGrayCode'],
        'midGrayCode',
        code: broadcastLegalizeInvalid,
        min: 0,
        max: BroadcastLegalizePreset.maxCodeForBitDepth(request.bitDepth),
      ),
      alreadyLegal: alreadyLegal,
      appliedHardLimit: appliedHardLimit,
      appliedSoftShoulder: appliedSoftShoulder,
      midGrayPreserved: midGrayPreserved,
      diagnostics: [
        for (var i = 0; i < rawDiagnostics.length; i++)
          BroadcastLegalizeDiagnostic.fromJson(
            requireObject(
              rawDiagnostics[i],
              'diagnostics[$i]',
              code: broadcastLegalizeInvalid,
            ),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BroadcastLegalizePlan && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

double _mapSoftShoulder(double value) {
  final points = broadcastLegalizeSoftShoulderPoints;
  if (value <= points.first.$1) return points.first.$2;
  if (value >= points.last.$1) return points.last.$2;
  for (var i = 1; i < points.length; i++) {
    final (x0, y0) = points[i - 1];
    final (x1, y1) = points[i];
    if (value <= x1) {
      final t = (value - x0) / (x1 - x0);
      return y0 + (y1 - y0) * t;
    }
  }
  return points.last.$2;
}
