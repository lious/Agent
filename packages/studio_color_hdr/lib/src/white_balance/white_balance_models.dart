/// Request, diagnostics and plan types for the Increment 27.03 kelvin
/// white-balance apply planner. Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'white_balance_codes.dart';
import 'white_balance_hash.dart';
import 'white_balance_preset.dart';

export 'white_balance_hash.dart' show whiteBalanceCanonicalHash;

/// Clamp a finite Kelvin into the inclusive FFmpeg 7.1.5
/// `colortemperature` range `[1000, 40000]`.
double clampWhiteBalanceKelvin(double kelvin) {
  requireFiniteNumber(kelvin, 'temperatureKelvin', code: whiteBalanceInvalid);
  if (kelvin < whiteBalanceMinKelvin) return whiteBalanceMinKelvin;
  if (kelvin > whiteBalanceMaxKelvin) return whiteBalanceMaxKelvin;
  return kelvin;
}

/// Clamp a finite mix / pl into the inclusive FFmpeg 7.1.5 range
/// `[0, 1]`.
double clampWhiteBalanceMixPl(double value, String path) {
  requireFiniteNumber(value, path, code: whiteBalanceInvalid);
  if (value < whiteBalanceMinMixPl) return whiteBalanceMinMixPl;
  if (value > whiteBalanceMaxMixPl) return whiteBalanceMaxMixPl;
  return value;
}

/// Immutable planner input for Increment 27.03.
///
/// Accepts a catalog preset id plus optional Kelvin / mix / pl
/// overrides. Overrides are clamped into FFmpeg-legal ranges; this
/// type never invents an AWB detection timestamp.
final class WhiteBalanceRequest {
  factory WhiteBalanceRequest({
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    required String presetId,
    double? temperatureKelvin,
    double? mix,
    double? pl,
  }) {
    requireIntInRange(
      width,
      'width',
      code: whiteBalanceInvalid,
      min: 1,
      max: whiteBalanceMaxDimension,
    );
    requireIntInRange(
      height,
      'height',
      code: whiteBalanceInvalid,
      min: 1,
      max: whiteBalanceMaxDimension,
    );
    requireFiniteNumber(frameRate, 'frameRate', code: whiteBalanceInvalid);
    if (frameRate < whiteBalanceMinFrameRate ||
        frameRate > whiteBalanceMaxFrameRate) {
      throwInvalid(whiteBalanceInvalid, 'frameRate');
    }
    requireFiniteNumber(
      durationSeconds,
      'durationSeconds',
      code: whiteBalanceInvalid,
    );
    if (durationSeconds < whiteBalanceMinDurationSeconds ||
        durationSeconds > whiteBalanceMaxDurationSeconds) {
      throwInvalid(whiteBalanceInvalid, 'durationSeconds');
    }
    final frames = countWhiteBalanceFrames(
      durationSeconds: durationSeconds,
      frameRate: frameRate,
    );
    if (frames < 2 || frames > whiteBalanceMaxFrameCount) {
      throwInvalid(whiteBalanceInvalid, 'frameCount');
    }
    // Validates the identifier even when the caller only wants a
    // request object (the planner also resolves the preset).
    WhiteBalancePresetId.fromId(presetId);
    if (temperatureKelvin != null) {
      requireFiniteNumber(
        temperatureKelvin,
        'temperatureKelvin',
        code: whiteBalanceInvalid,
      );
    }
    if (mix != null) {
      requireFiniteNumber(mix, 'mix', code: whiteBalanceInvalid);
    }
    if (pl != null) {
      requireFiniteNumber(pl, 'pl', code: whiteBalanceInvalid);
    }
    return WhiteBalanceRequest._(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: presetId,
      temperatureKelvin: temperatureKelvin,
      mix: mix,
      pl: pl,
    );
  }

  const WhiteBalanceRequest._({
    required this.width,
    required this.height,
    required this.frameRate,
    required this.durationSeconds,
    required this.presetId,
    required this.temperatureKelvin,
    required this.mix,
    required this.pl,
  });

  static const jsonKeys = <String>[
    'durationSeconds',
    'frameRate',
    'height',
    'mix',
    'pl',
    'presetId',
    'temperatureKelvin',
    'width',
  ];

  final int width;
  final int height;
  final double frameRate;
  final double durationSeconds;
  final String presetId;

  /// Optional caller Kelvin override (pre-clamp). Null means use the
  /// catalog preset temperature.
  final double? temperatureKelvin;

  /// Optional caller `mix` override (pre-clamp).
  final double? mix;

  /// Optional caller `pl` override (pre-clamp).
  final double? pl;

  /// Frame count implied by duration × frame rate, rounded to nearest.
  int get frameCount => countWhiteBalanceFrames(
    durationSeconds: durationSeconds,
    frameRate: frameRate,
  );

  Map<String, dynamic> toJson() => {
    'durationSeconds': durationSeconds,
    'frameRate': frameRate,
    'height': height,
    'mix': mix,
    'pl': pl,
    'presetId': presetId,
    'temperatureKelvin': temperatureKelvin,
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => whiteBalanceCanonicalHash(toJson());

  factory WhiteBalanceRequest.fromJson(Map<String, dynamic> json) {
    final rawKelvin = json['temperatureKelvin'];
    final rawMix = json['mix'];
    final rawPl = json['pl'];
    return WhiteBalanceRequest(
      width: requireIntInRange(
        json['width'],
        'width',
        code: whiteBalanceInvalid,
        min: 1,
        max: whiteBalanceMaxDimension,
      ),
      height: requireIntInRange(
        json['height'],
        'height',
        code: whiteBalanceInvalid,
        min: 1,
        max: whiteBalanceMaxDimension,
      ),
      frameRate: requireFinite(
        json['frameRate'],
        'frameRate',
        code: whiteBalanceInvalid,
      ),
      durationSeconds: requireFinite(
        json['durationSeconds'],
        'durationSeconds',
        code: whiteBalanceInvalid,
      ),
      presetId: requireNonEmptyString(
        json['presetId'],
        'presetId',
        code: whiteBalanceInvalid,
      ),
      temperatureKelvin: rawKelvin == null
          ? null
          : requireFinite(
              rawKelvin,
              'temperatureKelvin',
              code: whiteBalanceInvalid,
            ),
      mix: rawMix == null
          ? null
          : requireFinite(rawMix, 'mix', code: whiteBalanceInvalid),
      pl: rawPl == null
          ? null
          : requireFinite(rawPl, 'pl', code: whiteBalanceInvalid),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is WhiteBalanceRequest && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Diagnostic severity on a white-balance plan.
enum WhiteBalanceSeverity { info, warning, error }

/// A single planner diagnostic with a stable [code] and bilingual
/// messages.
final class WhiteBalanceDiagnostic {
  factory WhiteBalanceDiagnostic({
    required String code,
    required WhiteBalanceSeverity severity,
    required String messageZh,
    required String messageEn,
  }) {
    if (code.isEmpty) {
      throwInvalid(whiteBalanceInvalid, 'code');
    }
    if (messageZh.isEmpty) {
      throwInvalid(whiteBalanceInvalid, 'messageZh');
    }
    if (messageEn.isEmpty) {
      throwInvalid(whiteBalanceInvalid, 'messageEn');
    }
    return WhiteBalanceDiagnostic._(
      code: code,
      severity: severity,
      messageZh: messageZh,
      messageEn: messageEn,
    );
  }

  const WhiteBalanceDiagnostic._({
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
  final WhiteBalanceSeverity severity;
  final String messageZh;
  final String messageEn;

  Map<String, dynamic> toJson() => {
    'code': code,
    'messageEn': messageEn,
    'messageZh': messageZh,
    'severity': severity.name,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => whiteBalanceCanonicalHash(toJson());

  factory WhiteBalanceDiagnostic.fromJson(Map<String, dynamic> json) {
    return WhiteBalanceDiagnostic(
      code: requireNonEmptyString(
        json['code'],
        'code',
        code: whiteBalanceInvalid,
      ),
      severity: requireEnum(
        json['severity'],
        'severity',
        WhiteBalanceSeverity.values,
        code: whiteBalanceInvalid,
      ),
      messageZh: requireNonEmptyString(
        json['messageZh'],
        'messageZh',
        code: whiteBalanceInvalid,
      ),
      messageEn: requireNonEmptyString(
        json['messageEn'],
        'messageEn',
        code: whiteBalanceInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is WhiteBalanceDiagnostic && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable result of [WhiteBalancePlanner.plan].
///
/// Never carries an AWB detection timestamp; only the caller-supplied
/// (or catalogued) Kelvin / mix / pl contract plus the compiled
/// `colortemperature` graph.
final class WhiteBalancePlan {
  factory WhiteBalancePlan({
    required bool ok,
    String? errorCode,
    required WhiteBalanceRequest request,
    required WhiteBalancePreset preset,
    required String filterGraph,
    required List<String> filterNames,
    required double temperatureKelvin,
    required double mix,
    required double pl,
    required bool kelvinClamped,
    required bool mixPlClamped,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required int frameCount,
    required List<WhiteBalanceDiagnostic> diagnostics,
  }) {
    if (ok && errorCode != null) {
      throwInvalid(whiteBalanceInvalid, 'errorCode');
    }
    if (!ok && errorCode != null && errorCode.isEmpty) {
      throwInvalid(whiteBalanceInvalid, 'errorCode');
    }
    if (appliedFilter && filterGraph.isEmpty) {
      throwInvalid(whiteBalanceInvalid, 'filterGraph');
    }
    if (!appliedFilter && filterGraph.isNotEmpty) {
      throwInvalid(whiteBalanceInvalid, 'filterGraph');
    }
    if (appliedFilter && pixelsUnchanged) {
      throwInvalid(whiteBalanceInvalid, 'pixelsUnchanged');
    }
    if (!appliedFilter && !pixelsUnchanged) {
      throwInvalid(whiteBalanceInvalid, 'pixelsUnchanged');
    }
    if (reportOnly && appliedFilter) {
      throwInvalid(whiteBalanceInvalid, 'appliedFilter');
    }
    requireFiniteNumber(
      temperatureKelvin,
      'temperatureKelvin',
      code: whiteBalanceInvalid,
    );
    if (temperatureKelvin < whiteBalanceMinKelvin ||
        temperatureKelvin > whiteBalanceMaxKelvin) {
      throwInvalid(whiteBalanceInvalid, 'temperatureKelvin');
    }
    requireUnitRange(mix, 'mix', code: whiteBalanceInvalid);
    requireUnitRange(pl, 'pl', code: whiteBalanceInvalid);
    requireIntInRange(
      frameCount,
      'frameCount',
      code: whiteBalanceInvalid,
      min: 2,
      max: whiteBalanceMaxFrameCount,
    );
    if (appliedFilter) {
      if (filterNames.length != 1 ||
          filterNames.first != 'colortemperature') {
        throwInvalid(whiteBalanceInvalid, 'filterNames');
      }
    } else if (filterNames.isNotEmpty) {
      throwInvalid(whiteBalanceInvalid, 'filterNames');
    }
    return WhiteBalancePlan._(
      ok: ok,
      errorCode: errorCode,
      request: request,
      preset: preset,
      filterGraph: filterGraph,
      filterNames: List<String>.unmodifiable(filterNames),
      temperatureKelvin: temperatureKelvin,
      mix: mix,
      pl: pl,
      kelvinClamped: kelvinClamped,
      mixPlClamped: mixPlClamped,
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: frameCount,
      diagnostics: List<WhiteBalanceDiagnostic>.unmodifiable(diagnostics),
    );
  }

  const WhiteBalancePlan._({
    required this.ok,
    required this.errorCode,
    required this.request,
    required this.preset,
    required this.filterGraph,
    required this.filterNames,
    required this.temperatureKelvin,
    required this.mix,
    required this.pl,
    required this.kelvinClamped,
    required this.mixPlClamped,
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
    'kelvinClamped',
    'mix',
    'mixPlClamped',
    'ok',
    'pixelsUnchanged',
    'pl',
    'preset',
    'reportOnly',
    'request',
    'schemaVersion',
    'temperatureKelvin',
  ];

  final bool ok;
  final String? errorCode;
  final WhiteBalanceRequest request;
  final WhiteBalancePreset preset;
  final String filterGraph;
  final List<String> filterNames;
  final double temperatureKelvin;
  final double mix;
  final double pl;
  final bool kelvinClamped;
  final bool mixPlClamped;
  final bool appliedFilter;
  final bool reportOnly;
  final bool pixelsUnchanged;
  final int frameCount;
  final List<WhiteBalanceDiagnostic> diagnostics;

  String get presetId => preset.id.id;

  Map<String, dynamic> toJson() => {
    'appliedFilter': appliedFilter,
    'diagnostics': [for (final item in diagnostics) item.toJson()],
    'errorCode': errorCode,
    'filterGraph': filterGraph,
    'filterNames': List<String>.from(filterNames),
    'frameCount': frameCount,
    'kelvinClamped': kelvinClamped,
    'mix': mix,
    'mixPlClamped': mixPlClamped,
    'ok': ok,
    'pixelsUnchanged': pixelsUnchanged,
    'pl': pl,
    'preset': preset.toJson(),
    'reportOnly': reportOnly,
    'request': request.toJson(),
    'schemaVersion': whiteBalanceSchemaVersion,
    'temperatureKelvin': temperatureKelvin,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => whiteBalanceCanonicalHash(toJson());

  factory WhiteBalancePlan.fromJson(Map<String, dynamic> json) {
    final schema = requireNonEmptyString(
      json['schemaVersion'],
      'schemaVersion',
      code: whiteBalanceInvalid,
    );
    if (schema != whiteBalanceSchemaVersion) {
      throwInvalid(whiteBalanceInvalid, 'schemaVersion');
    }
    final ok = json['ok'];
    if (ok is! bool) {
      throwInvalid(whiteBalanceInvalid, 'ok');
    }
    final appliedFilter = json['appliedFilter'];
    if (appliedFilter is! bool) {
      throwInvalid(whiteBalanceInvalid, 'appliedFilter');
    }
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(whiteBalanceInvalid, 'reportOnly');
    }
    final pixelsUnchanged = json['pixelsUnchanged'];
    if (pixelsUnchanged is! bool) {
      throwInvalid(whiteBalanceInvalid, 'pixelsUnchanged');
    }
    final kelvinClamped = json['kelvinClamped'];
    if (kelvinClamped is! bool) {
      throwInvalid(whiteBalanceInvalid, 'kelvinClamped');
    }
    final mixPlClamped = json['mixPlClamped'];
    if (mixPlClamped is! bool) {
      throwInvalid(whiteBalanceInvalid, 'mixPlClamped');
    }
    final rawError = json['errorCode'];
    final errorCode = rawError == null
        ? null
        : requireNonEmptyString(
            rawError,
            'errorCode',
            code: whiteBalanceInvalid,
          );
    final rawNames = requireList(
      json['filterNames'],
      'filterNames',
      code: whiteBalanceInvalid,
    );
    final filterNames = <String>[
      for (var i = 0; i < rawNames.length; i++)
        requireNonEmptyString(
          rawNames[i],
          'filterNames[$i]',
          code: whiteBalanceInvalid,
        ),
    ];
    final rawDiagnostics = requireList(
      json['diagnostics'],
      'diagnostics',
      code: whiteBalanceInvalid,
    );
    final pl = requireFinite(json['pl'], 'pl', code: whiteBalanceInvalid);
    return WhiteBalancePlan(
      ok: ok,
      errorCode: errorCode,
      request: WhiteBalanceRequest.fromJson(
        requireObject(json['request'], 'request', code: whiteBalanceInvalid),
      ),
      preset: WhiteBalancePreset.fromJson(
        requireObject(json['preset'], 'preset', code: whiteBalanceInvalid),
      ),
      filterGraph: json['filterGraph'] is String
          ? json['filterGraph'] as String
          : throwInvalid(whiteBalanceInvalid, 'filterGraph'),
      filterNames: filterNames,
      temperatureKelvin: requireFinite(
        json['temperatureKelvin'],
        'temperatureKelvin',
        code: whiteBalanceInvalid,
      ),
      mix: requireFinite(json['mix'], 'mix', code: whiteBalanceInvalid),
      pl: pl,
      kelvinClamped: kelvinClamped,
      mixPlClamped: mixPlClamped,
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: requireIntInRange(
        json['frameCount'],
        'frameCount',
        code: whiteBalanceInvalid,
        min: 2,
        max: whiteBalanceMaxFrameCount,
      ),
      diagnostics: [
        for (var i = 0; i < rawDiagnostics.length; i++)
          WhiteBalanceDiagnostic.fromJson(
            requireObject(
              rawDiagnostics[i],
              'diagnostics[$i]',
              code: whiteBalanceInvalid,
            ),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is WhiteBalancePlan && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Rounded frame count implied by [durationSeconds] × [frameRate].
int countWhiteBalanceFrames({
  required double durationSeconds,
  required double frameRate,
}) {
  requireFiniteNumber(
    durationSeconds,
    'durationSeconds',
    code: whiteBalanceInvalid,
  );
  requireFiniteNumber(frameRate, 'frameRate', code: whiteBalanceInvalid);
  final product = durationSeconds * frameRate;
  if (!product.isFinite || product > whiteBalanceMaxSafeInt) {
    throwInvalid(whiteBalanceInvalid, 'frameCount');
  }
  return product.round();
}
