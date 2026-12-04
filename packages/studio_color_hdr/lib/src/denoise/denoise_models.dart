/// Request, optional noise hint, diagnostics and plan types for
/// the Increment 26.03 denoise planner. Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'denoise_codes.dart';
import 'denoise_hash.dart';
import 'denoise_preset.dart';

export 'denoise_hash.dart' show denoiseCanonicalHash;

/// Optional caller-supplied noise intensity (normalized 0..1).
final class DenoiseNoiseHint {
  factory DenoiseNoiseHint({required double intensity}) {
    requireUnitRange(intensity, 'intensity', code: denoiseInvalid);
    return DenoiseNoiseHint._(intensity: intensity);
  }

  const DenoiseNoiseHint._({required this.intensity});

  static const jsonKeys = <String>['intensity'];

  /// Normalized noise intensity in `0..1`.
  final double intensity;

  /// Primary noise score forwarded onto the plan.
  double get noiseScore => intensity;

  /// True when the intensity is at or below the weak threshold
  /// (one 8-bit code of noise).
  bool get isWeak =>
      intensity <= denoiseWeakNoiseThreshold + denoiseEpsilon;

  Map<String, dynamic> toJson() => {'intensity': intensity};

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => denoiseCanonicalHash(toJson());

  factory DenoiseNoiseHint.fromJson(Map<String, dynamic> json) {
    return DenoiseNoiseHint(
      intensity: requireFinite(
        json['intensity'],
        'intensity',
        code: denoiseInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DenoiseNoiseHint && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable planner input for Increment 26.03.
final class DenoiseRequest {
  factory DenoiseRequest({
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    required String presetId,
    double? noiseIntensity,
  }) {
    requireIntInRange(
      width,
      'width',
      code: denoiseInvalid,
      min: 1,
      max: denoiseMaxDimension,
    );
    requireIntInRange(
      height,
      'height',
      code: denoiseInvalid,
      min: 1,
      max: denoiseMaxDimension,
    );
    requireFiniteNumber(frameRate, 'frameRate', code: denoiseInvalid);
    if (frameRate < denoiseMinFrameRate || frameRate > denoiseMaxFrameRate) {
      throwInvalid(denoiseInvalid, 'frameRate');
    }
    requireFiniteNumber(
      durationSeconds,
      'durationSeconds',
      code: denoiseInvalid,
    );
    if (durationSeconds < denoiseMinDurationSeconds ||
        durationSeconds > denoiseMaxDurationSeconds) {
      throwInvalid(denoiseInvalid, 'durationSeconds');
    }
    final frames = countDenoiseFrames(
      durationSeconds: durationSeconds,
      frameRate: frameRate,
    );
    if (frames < 2 || frames > denoiseMaxFrameCount) {
      throwInvalid(denoiseInvalid, 'frameCount');
    }
    // Validates the identifier even when the caller only wants a
    // request object (the planner also resolves the preset).
    DenoisePresetId.fromId(presetId);
    final hint = noiseIntensity == null
        ? null
        : DenoiseNoiseHint(intensity: noiseIntensity);
    return DenoiseRequest._(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: presetId,
      noiseHint: hint,
    );
  }

  const DenoiseRequest._({
    required this.width,
    required this.height,
    required this.frameRate,
    required this.durationSeconds,
    required this.presetId,
    required this.noiseHint,
  });

  static const jsonKeys = <String>[
    'durationSeconds',
    'frameRate',
    'height',
    'noiseIntensity',
    'presetId',
    'width',
  ];

  final int width;
  final int height;
  final double frameRate;
  final double durationSeconds;
  final String presetId;
  final DenoiseNoiseHint? noiseHint;

  /// Optional noise intensity mirrored from [noiseHint].
  double? get noiseIntensity => noiseHint?.intensity;

  /// Frame count implied by duration × frame rate, rounded to nearest.
  int get frameCount => countDenoiseFrames(
    durationSeconds: durationSeconds,
    frameRate: frameRate,
  );

  Map<String, dynamic> toJson() => {
    'durationSeconds': durationSeconds,
    'frameRate': frameRate,
    'height': height,
    'noiseIntensity': noiseIntensity,
    'presetId': presetId,
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => denoiseCanonicalHash(toJson());

  factory DenoiseRequest.fromJson(Map<String, dynamic> json) {
    final rawIntensity = json['noiseIntensity'];
    return DenoiseRequest(
      width: requireIntInRange(
        json['width'],
        'width',
        code: denoiseInvalid,
        min: 1,
        max: denoiseMaxDimension,
      ),
      height: requireIntInRange(
        json['height'],
        'height',
        code: denoiseInvalid,
        min: 1,
        max: denoiseMaxDimension,
      ),
      frameRate: requireFinite(
        json['frameRate'],
        'frameRate',
        code: denoiseInvalid,
      ),
      durationSeconds: requireFinite(
        json['durationSeconds'],
        'durationSeconds',
        code: denoiseInvalid,
      ),
      presetId: requireNonEmptyString(
        json['presetId'],
        'presetId',
        code: denoiseInvalid,
      ),
      noiseIntensity: rawIntensity == null
          ? null
          : requireFinite(
              rawIntensity,
              'noiseIntensity',
              code: denoiseInvalid,
            ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DenoiseRequest && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Diagnostic severity on a denoise plan.
enum DenoiseSeverity { info, warning, error }

/// A single planner diagnostic with a stable [code] and bilingual
/// messages.
final class DenoiseDiagnostic {
  factory DenoiseDiagnostic({
    required String code,
    required DenoiseSeverity severity,
    required String messageZh,
    required String messageEn,
  }) {
    if (code.isEmpty) {
      throwInvalid(denoiseInvalid, 'code');
    }
    if (messageZh.isEmpty) {
      throwInvalid(denoiseInvalid, 'messageZh');
    }
    if (messageEn.isEmpty) {
      throwInvalid(denoiseInvalid, 'messageEn');
    }
    return DenoiseDiagnostic._(
      code: code,
      severity: severity,
      messageZh: messageZh,
      messageEn: messageEn,
    );
  }

  const DenoiseDiagnostic._({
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
  final DenoiseSeverity severity;
  final String messageZh;
  final String messageEn;

  Map<String, dynamic> toJson() => {
    'code': code,
    'messageEn': messageEn,
    'messageZh': messageZh,
    'severity': severity.name,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => denoiseCanonicalHash(toJson());

  factory DenoiseDiagnostic.fromJson(Map<String, dynamic> json) {
    return DenoiseDiagnostic(
      code: requireNonEmptyString(json['code'], 'code', code: denoiseInvalid),
      severity: requireEnum(
        json['severity'],
        'severity',
        DenoiseSeverity.values,
        code: denoiseInvalid,
      ),
      messageZh: requireNonEmptyString(
        json['messageZh'],
        'messageZh',
        code: denoiseInvalid,
      ),
      messageEn: requireNonEmptyString(
        json['messageEn'],
        'messageEn',
        code: denoiseInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DenoiseDiagnostic && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable result of [DenoisePlanner.plan].
final class DenoisePlan {
  factory DenoisePlan({
    required bool ok,
    String? errorCode,
    required DenoiseRequest request,
    required DenoisePreset preset,
    required String filterGraph,
    required List<String> filterNames,
    required DenoiseFilterKind filterKind,
    required double lumaSpatial,
    required double chromaSpatial,
    required double lumaTmp,
    required double chromaTmp,
    required double nlmeansStrength,
    required int nlmeansPatch,
    required int nlmeansPatchChroma,
    required int nlmeansResearch,
    required int nlmeansResearchChroma,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required int frameCount,
    required DenoiseNoiseHint? noiseHint,
    required List<DenoiseDiagnostic> diagnostics,
  }) {
    if (ok && errorCode != null) {
      throwInvalid(denoiseInvalid, 'errorCode');
    }
    if (!ok && errorCode != null && errorCode.isEmpty) {
      throwInvalid(denoiseInvalid, 'errorCode');
    }
    if (appliedFilter && filterGraph.isEmpty) {
      throwInvalid(denoiseInvalid, 'filterGraph');
    }
    if (!appliedFilter && filterGraph.isNotEmpty) {
      throwInvalid(denoiseInvalid, 'filterGraph');
    }
    if (appliedFilter && pixelsUnchanged) {
      throwInvalid(denoiseInvalid, 'pixelsUnchanged');
    }
    if (!appliedFilter && !pixelsUnchanged) {
      throwInvalid(denoiseInvalid, 'pixelsUnchanged');
    }
    if (reportOnly && appliedFilter) {
      throwInvalid(denoiseInvalid, 'appliedFilter');
    }
    requireIntInRange(
      frameCount,
      'frameCount',
      code: denoiseInvalid,
      min: 2,
      max: denoiseMaxFrameCount,
    );
    if (appliedFilter) {
      if (filterNames.length != 1) {
        throwInvalid(denoiseInvalid, 'filterNames');
      }
      final name = filterNames.first;
      if (filterKind == DenoiseFilterKind.hqdn3d && name != 'hqdn3d') {
        throwInvalid(denoiseInvalid, 'filterNames');
      }
      if (filterKind == DenoiseFilterKind.nlmeans && name != 'nlmeans') {
        throwInvalid(denoiseInvalid, 'filterNames');
      }
      if (filterKind == DenoiseFilterKind.none) {
        throwInvalid(denoiseInvalid, 'filterKind');
      }
    } else if (filterNames.isNotEmpty) {
      throwInvalid(denoiseInvalid, 'filterNames');
    }
    return DenoisePlan._(
      ok: ok,
      errorCode: errorCode,
      request: request,
      preset: preset,
      filterGraph: filterGraph,
      filterNames: List<String>.unmodifiable(filterNames),
      filterKind: filterKind,
      lumaSpatial: lumaSpatial,
      chromaSpatial: chromaSpatial,
      lumaTmp: lumaTmp,
      chromaTmp: chromaTmp,
      nlmeansStrength: nlmeansStrength,
      nlmeansPatch: nlmeansPatch,
      nlmeansPatchChroma: nlmeansPatchChroma,
      nlmeansResearch: nlmeansResearch,
      nlmeansResearchChroma: nlmeansResearchChroma,
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: frameCount,
      noiseHint: noiseHint,
      diagnostics: List<DenoiseDiagnostic>.unmodifiable(diagnostics),
    );
  }

  const DenoisePlan._({
    required this.ok,
    required this.errorCode,
    required this.request,
    required this.preset,
    required this.filterGraph,
    required this.filterNames,
    required this.filterKind,
    required this.lumaSpatial,
    required this.chromaSpatial,
    required this.lumaTmp,
    required this.chromaTmp,
    required this.nlmeansStrength,
    required this.nlmeansPatch,
    required this.nlmeansPatchChroma,
    required this.nlmeansResearch,
    required this.nlmeansResearchChroma,
    required this.appliedFilter,
    required this.reportOnly,
    required this.pixelsUnchanged,
    required this.frameCount,
    required this.noiseHint,
    required this.diagnostics,
  });

  static const jsonKeys = <String>[
    'appliedFilter',
    'chromaSpatial',
    'chromaTmp',
    'diagnostics',
    'errorCode',
    'filterGraph',
    'filterKind',
    'filterNames',
    'frameCount',
    'lumaSpatial',
    'lumaTmp',
    'nlmeansPatch',
    'nlmeansPatchChroma',
    'nlmeansResearch',
    'nlmeansResearchChroma',
    'nlmeansStrength',
    'noiseHint',
    'ok',
    'pixelsUnchanged',
    'preset',
    'reportOnly',
    'request',
    'schemaVersion',
  ];

  final bool ok;
  final String? errorCode;
  final DenoiseRequest request;
  final DenoisePreset preset;
  final String filterGraph;
  final List<String> filterNames;
  final DenoiseFilterKind filterKind;
  final double lumaSpatial;
  final double chromaSpatial;
  final double lumaTmp;
  final double chromaTmp;
  final double nlmeansStrength;
  final int nlmeansPatch;
  final int nlmeansPatchChroma;
  final int nlmeansResearch;
  final int nlmeansResearchChroma;
  final bool appliedFilter;
  final bool reportOnly;
  final bool pixelsUnchanged;
  final int frameCount;
  final DenoiseNoiseHint? noiseHint;
  final List<DenoiseDiagnostic> diagnostics;

  String get presetId => preset.id.id;

  /// Noise intensity from the optional hint, or `0` when unmeasured.
  double get noiseScore => noiseHint?.noiseScore ?? 0.0;

  Map<String, dynamic> toJson() => {
    'appliedFilter': appliedFilter,
    'chromaSpatial': chromaSpatial,
    'chromaTmp': chromaTmp,
    'diagnostics': [for (final item in diagnostics) item.toJson()],
    'errorCode': errorCode,
    'filterGraph': filterGraph,
    'filterKind': filterKind.id,
    'filterNames': List<String>.from(filterNames),
    'frameCount': frameCount,
    'lumaSpatial': lumaSpatial,
    'lumaTmp': lumaTmp,
    'nlmeansPatch': nlmeansPatch,
    'nlmeansPatchChroma': nlmeansPatchChroma,
    'nlmeansResearch': nlmeansResearch,
    'nlmeansResearchChroma': nlmeansResearchChroma,
    'nlmeansStrength': nlmeansStrength,
    'noiseHint': noiseHint?.toJson(),
    'ok': ok,
    'pixelsUnchanged': pixelsUnchanged,
    'preset': preset.toJson(),
    'reportOnly': reportOnly,
    'request': request.toJson(),
    'schemaVersion': denoiseSchemaVersion,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => denoiseCanonicalHash(toJson());

  factory DenoisePlan.fromJson(Map<String, dynamic> json) {
    final schema = requireNonEmptyString(
      json['schemaVersion'],
      'schemaVersion',
      code: denoiseInvalid,
    );
    if (schema != denoiseSchemaVersion) {
      throwInvalid(denoiseInvalid, 'schemaVersion');
    }
    final rawNames = json['filterNames'];
    if (rawNames is! List) {
      throwInvalid(denoiseInvalid, 'filterNames');
    }
    final rawDiagnostics = json['diagnostics'];
    if (rawDiagnostics is! List) {
      throwInvalid(denoiseInvalid, 'diagnostics');
    }
    final ok = json['ok'];
    final appliedFilter = json['appliedFilter'];
    final reportOnly = json['reportOnly'];
    final pixelsUnchanged = json['pixelsUnchanged'];
    if (ok is! bool) {
      throwInvalid(denoiseInvalid, 'ok');
    }
    if (appliedFilter is! bool) {
      throwInvalid(denoiseInvalid, 'appliedFilter');
    }
    if (reportOnly is! bool) {
      throwInvalid(denoiseInvalid, 'reportOnly');
    }
    if (pixelsUnchanged is! bool) {
      throwInvalid(denoiseInvalid, 'pixelsUnchanged');
    }
    final rawError = json['errorCode'];
    final rawHint = json['noiseHint'];
    final rawGraph = json['filterGraph'];
    if (rawGraph is! String) {
      throwInvalid(denoiseInvalid, 'filterGraph');
    }
    return DenoisePlan(
      ok: ok,
      errorCode: rawError == null
          ? null
          : requireNonEmptyString(
              rawError,
              'errorCode',
              code: denoiseInvalid,
            ),
      request: DenoiseRequest.fromJson(
        requireObject(json['request'], 'request', code: denoiseInvalid),
      ),
      preset: DenoisePreset.fromJson(
        requireObject(json['preset'], 'preset', code: denoiseInvalid),
      ),
      filterGraph: rawGraph,
      filterNames: [
        for (var i = 0; i < rawNames.length; i++)
          requireNonEmptyString(
            rawNames[i],
            'filterNames[$i]',
            code: denoiseInvalid,
          ),
      ],
      filterKind: DenoiseFilterKind.fromId(
        requireNonEmptyString(
          json['filterKind'],
          'filterKind',
          code: denoiseInvalid,
        ),
      ),
      lumaSpatial: requireFinite(
        json['lumaSpatial'],
        'lumaSpatial',
        code: denoiseInvalid,
      ),
      chromaSpatial: requireFinite(
        json['chromaSpatial'],
        'chromaSpatial',
        code: denoiseInvalid,
      ),
      lumaTmp: requireFinite(json['lumaTmp'], 'lumaTmp', code: denoiseInvalid),
      chromaTmp: requireFinite(
        json['chromaTmp'],
        'chromaTmp',
        code: denoiseInvalid,
      ),
      nlmeansStrength: requireFinite(
        json['nlmeansStrength'],
        'nlmeansStrength',
        code: denoiseInvalid,
      ),
      nlmeansPatch: requireIntInRange(
        json['nlmeansPatch'],
        'nlmeansPatch',
        code: denoiseInvalid,
        min: denoiseNlmeansMinWindow,
        max: denoiseNlmeansMaxWindow,
      ),
      nlmeansPatchChroma: requireIntInRange(
        json['nlmeansPatchChroma'],
        'nlmeansPatchChroma',
        code: denoiseInvalid,
        min: denoiseNlmeansMinWindow,
        max: denoiseNlmeansMaxWindow,
      ),
      nlmeansResearch: requireIntInRange(
        json['nlmeansResearch'],
        'nlmeansResearch',
        code: denoiseInvalid,
        min: denoiseNlmeansMinWindow,
        max: denoiseNlmeansMaxWindow,
      ),
      nlmeansResearchChroma: requireIntInRange(
        json['nlmeansResearchChroma'],
        'nlmeansResearchChroma',
        code: denoiseInvalid,
        min: denoiseNlmeansMinWindow,
        max: denoiseNlmeansMaxWindow,
      ),
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: requireIntInRange(
        json['frameCount'],
        'frameCount',
        code: denoiseInvalid,
        min: 2,
        max: denoiseMaxFrameCount,
      ),
      noiseHint: rawHint == null
          ? null
          : DenoiseNoiseHint.fromJson(
              requireObject(rawHint, 'noiseHint', code: denoiseInvalid),
            ),
      diagnostics: [
        for (var i = 0; i < rawDiagnostics.length; i++)
          DenoiseDiagnostic.fromJson(
            requireObject(
              rawDiagnostics[i],
              'diagnostics[$i]',
              code: denoiseInvalid,
            ),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DenoisePlan && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Rounded frame count implied by [durationSeconds] × [frameRate].
int countDenoiseFrames({
  required double durationSeconds,
  required double frameRate,
}) {
  requireFiniteNumber(
    durationSeconds,
    'durationSeconds',
    code: denoiseInvalid,
  );
  requireFiniteNumber(frameRate, 'frameRate', code: denoiseInvalid);
  final product = durationSeconds * frameRate;
  if (!product.isFinite || product > denoiseMaxSafeInt) {
    throwInvalid(denoiseInvalid, 'frameCount');
  }
  return product.round();
}
