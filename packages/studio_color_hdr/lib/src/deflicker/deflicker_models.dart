/// Request, optional luma metrics, diagnostics and plan types for
/// the Increment 25.03 deflicker planner. Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'deflicker_codes.dart';
import 'deflicker_hash.dart';
import 'deflicker_preset.dart';

export 'deflicker_hash.dart' show deflickerCanonicalHash;

/// Measured flicker statistics derived from an optional per-frame
/// luma series (normalized 0..1, Rec.709 style mean luminance).
final class DeflickerLumaMetrics {
  factory DeflickerLumaMetrics({
    required double meanLuma,
    required double lumaRange,
    required double lumaVariance,
    required double meanAbsDelta,
    required double deltaVariance,
    required int sampleCount,
  }) {
    requireUnitRange(meanLuma, 'meanLuma', code: deflickerInvalid);
    requireUnitRange(lumaRange, 'lumaRange', code: deflickerInvalid);
    requireNonNegative(lumaVariance, 'lumaVariance', code: deflickerInvalid);
    requireUnitRange(meanAbsDelta, 'meanAbsDelta', code: deflickerInvalid);
    requireNonNegative(deltaVariance, 'deltaVariance', code: deflickerInvalid);
    requireIntInRange(
      sampleCount,
      'sampleCount',
      code: deflickerInvalid,
      min: 2,
      max: deflickerMaxFrameCount,
    );
    return DeflickerLumaMetrics._(
      meanLuma: meanLuma,
      lumaRange: lumaRange,
      lumaVariance: lumaVariance,
      meanAbsDelta: meanAbsDelta,
      deltaVariance: deltaVariance,
      sampleCount: sampleCount,
    );
  }

  const DeflickerLumaMetrics._({
    required this.meanLuma,
    required this.lumaRange,
    required this.lumaVariance,
    required this.meanAbsDelta,
    required this.deltaVariance,
    required this.sampleCount,
  });

  static const jsonKeys = <String>[
    'deltaVariance',
    'lumaRange',
    'lumaVariance',
    'meanAbsDelta',
    'meanLuma',
    'sampleCount',
  ];

  final double meanLuma;
  final double lumaRange;
  final double lumaVariance;
  final double meanAbsDelta;
  final double deltaVariance;
  final int sampleCount;

  /// Primary flicker score: mean absolute frame-to-frame luma delta.
  double get flickerScore => meanAbsDelta;

  /// True when the mean absolute delta is at or below the weak
  /// threshold (one 8-bit code of average change).
  bool get isWeak =>
      meanAbsDelta <= deflickerWeakFlickerThreshold + deflickerEpsilon;

  Map<String, dynamic> toJson() => {
    'deltaVariance': deltaVariance,
    'lumaRange': lumaRange,
    'lumaVariance': lumaVariance,
    'meanAbsDelta': meanAbsDelta,
    'meanLuma': meanLuma,
    'sampleCount': sampleCount,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => deflickerCanonicalHash(toJson());

  factory DeflickerLumaMetrics.fromJson(Map<String, dynamic> json) {
    return DeflickerLumaMetrics(
      meanLuma: requireFinite(
        json['meanLuma'],
        'meanLuma',
        code: deflickerInvalid,
      ),
      lumaRange: requireFinite(
        json['lumaRange'],
        'lumaRange',
        code: deflickerInvalid,
      ),
      lumaVariance: requireFinite(
        json['lumaVariance'],
        'lumaVariance',
        code: deflickerInvalid,
      ),
      meanAbsDelta: requireFinite(
        json['meanAbsDelta'],
        'meanAbsDelta',
        code: deflickerInvalid,
      ),
      deltaVariance: requireFinite(
        json['deltaVariance'],
        'deltaVariance',
        code: deflickerInvalid,
      ),
      sampleCount: requireIntInRange(
        json['sampleCount'],
        'sampleCount',
        code: deflickerInvalid,
        min: 2,
        max: deflickerMaxFrameCount,
      ),
    );
  }

  /// Build metrics from a validated normalized luma series.
  static DeflickerLumaMetrics fromFrameLuma(List<double> frameLuma) {
    if (frameLuma.length < 2) {
      throwInvalid(deflickerInvalid, 'frameLuma');
    }
    var sum = 0.0;
    var minLuma = frameLuma.first;
    var maxLuma = frameLuma.first;
    for (final value in frameLuma) {
      requireUnitRange(value, 'frameLuma', code: deflickerInvalid);
      sum += value;
      if (value < minLuma) minLuma = value;
      if (value > maxLuma) maxLuma = value;
    }
    final count = frameLuma.length;
    final mean = sum / count;
    var lumaSq = 0.0;
    for (final value in frameLuma) {
      final d = value - mean;
      lumaSq += d * d;
    }
    var deltaSum = 0.0;
    final deltas = <double>[];
    for (var i = 1; i < count; i++) {
      final delta = (frameLuma[i] - frameLuma[i - 1]).abs();
      deltas.add(delta);
      deltaSum += delta;
    }
    final meanAbs = deltaSum / deltas.length;
    var deltaSq = 0.0;
    for (final delta in deltas) {
      final d = delta - meanAbs;
      deltaSq += d * d;
    }
    return DeflickerLumaMetrics(
      meanLuma: mean,
      lumaRange: maxLuma - minLuma,
      lumaVariance: lumaSq / count,
      meanAbsDelta: meanAbs,
      deltaVariance: deltaSq / deltas.length,
      sampleCount: count,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DeflickerLumaMetrics && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable planner input: frame size, rate, duration, preset and
/// an optional per-frame luma series.
final class DeflickerRequest {
  factory DeflickerRequest({
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    required String presetId,
    List<double>? frameLuma,
  }) {
    requireIntInRange(
      width,
      'width',
      code: deflickerInvalid,
      min: 1,
      max: deflickerMaxDimension,
    );
    requireIntInRange(
      height,
      'height',
      code: deflickerInvalid,
      min: 1,
      max: deflickerMaxDimension,
    );
    requireFiniteNumber(frameRate, 'frameRate', code: deflickerInvalid);
    if (frameRate < deflickerMinFrameRate ||
        frameRate > deflickerMaxFrameRate) {
      throwInvalid(deflickerInvalid, 'frameRate');
    }
    requireFiniteNumber(
      durationSeconds,
      'durationSeconds',
      code: deflickerInvalid,
    );
    if (durationSeconds < deflickerMinDurationSeconds ||
        durationSeconds > deflickerMaxDurationSeconds) {
      throwInvalid(deflickerInvalid, 'durationSeconds');
    }
    final frames = countDeflickerFrames(
      durationSeconds: durationSeconds,
      frameRate: frameRate,
    );
    if (frames < 2 || frames > deflickerMaxFrameCount) {
      throwInvalid(deflickerInvalid, 'frameCount');
    }
    final luma = _copyFrameLuma(frameLuma);
    // Validates the identifier even when the caller only wants a
    // request object (the planner also resolves the preset).
    DeflickerPresetId.fromId(presetId);
    return DeflickerRequest._(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: presetId,
      frameLuma: luma,
    );
  }

  const DeflickerRequest._({
    required this.width,
    required this.height,
    required this.frameRate,
    required this.durationSeconds,
    required this.presetId,
    required this.frameLuma,
  });

  static const jsonKeys = <String>[
    'durationSeconds',
    'frameLuma',
    'frameRate',
    'height',
    'presetId',
    'width',
  ];

  final int width;
  final int height;
  final double frameRate;
  final double durationSeconds;
  final String presetId;
  final List<double>? frameLuma;

  /// Frame count implied by duration × frame rate, rounded to nearest.
  int get frameCount => countDeflickerFrames(
    durationSeconds: durationSeconds,
    frameRate: frameRate,
  );

  Map<String, dynamic> toJson() => {
    'durationSeconds': durationSeconds,
    'frameLuma': frameLuma == null ? null : List<double>.from(frameLuma!),
    'frameRate': frameRate,
    'height': height,
    'presetId': presetId,
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => deflickerCanonicalHash(toJson());

  factory DeflickerRequest.fromJson(Map<String, dynamic> json) {
    final rawLuma = json['frameLuma'];
    return DeflickerRequest(
      width: requireIntInRange(
        json['width'],
        'width',
        code: deflickerInvalid,
        min: 1,
        max: deflickerMaxDimension,
      ),
      height: requireIntInRange(
        json['height'],
        'height',
        code: deflickerInvalid,
        min: 1,
        max: deflickerMaxDimension,
      ),
      frameRate: requireFinite(
        json['frameRate'],
        'frameRate',
        code: deflickerInvalid,
      ),
      durationSeconds: requireFinite(
        json['durationSeconds'],
        'durationSeconds',
        code: deflickerInvalid,
      ),
      presetId: requireNonEmptyString(
        json['presetId'],
        'presetId',
        code: deflickerInvalid,
      ),
      frameLuma: _frameLumaFromJson(rawLuma),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DeflickerRequest && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Diagnostic severity on a deflicker plan.
enum DeflickerSeverity { info, warning, error }

/// A single planner diagnostic with a stable [code] and bilingual
/// messages.
final class DeflickerDiagnostic {
  factory DeflickerDiagnostic({
    required String code,
    required DeflickerSeverity severity,
    required String messageZh,
    required String messageEn,
  }) {
    if (code.isEmpty) {
      throwInvalid(deflickerInvalid, 'code');
    }
    if (messageZh.isEmpty) {
      throwInvalid(deflickerInvalid, 'messageZh');
    }
    if (messageEn.isEmpty) {
      throwInvalid(deflickerInvalid, 'messageEn');
    }
    return DeflickerDiagnostic._(
      code: code,
      severity: severity,
      messageZh: messageZh,
      messageEn: messageEn,
    );
  }

  const DeflickerDiagnostic._({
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
  final DeflickerSeverity severity;
  final String messageZh;
  final String messageEn;

  Map<String, dynamic> toJson() => {
    'code': code,
    'messageEn': messageEn,
    'messageZh': messageZh,
    'severity': severity.name,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => deflickerCanonicalHash(toJson());

  factory DeflickerDiagnostic.fromJson(Map<String, dynamic> json) {
    return DeflickerDiagnostic(
      code: requireNonEmptyString(json['code'], 'code', code: deflickerInvalid),
      severity: requireEnum(
        json['severity'],
        'severity',
        DeflickerSeverity.values,
        code: deflickerInvalid,
      ),
      messageZh: requireNonEmptyString(
        json['messageZh'],
        'messageZh',
        code: deflickerInvalid,
      ),
      messageEn: requireNonEmptyString(
        json['messageEn'],
        'messageEn',
        code: deflickerInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DeflickerDiagnostic && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable result of [DeflickerPlanner.plan].
final class DeflickerPlan {
  factory DeflickerPlan({
    required bool ok,
    String? errorCode,
    required DeflickerRequest request,
    required DeflickerPreset preset,
    required String filterGraph,
    required List<String> filterNames,
    required int size,
    required DeflickerMode mode,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required int frameCount,
    required DeflickerLumaMetrics? metrics,
    required List<DeflickerDiagnostic> diagnostics,
  }) {
    if (ok && errorCode != null) {
      throwInvalid(deflickerInvalid, 'errorCode');
    }
    if (!ok && errorCode != null && errorCode.isEmpty) {
      throwInvalid(deflickerInvalid, 'errorCode');
    }
    if (appliedFilter && filterGraph.isEmpty) {
      throwInvalid(deflickerInvalid, 'filterGraph');
    }
    if (!appliedFilter && filterGraph.isNotEmpty) {
      throwInvalid(deflickerInvalid, 'filterGraph');
    }
    if (appliedFilter && pixelsUnchanged) {
      throwInvalid(deflickerInvalid, 'pixelsUnchanged');
    }
    if (!appliedFilter && !pixelsUnchanged) {
      throwInvalid(deflickerInvalid, 'pixelsUnchanged');
    }
    if (reportOnly && appliedFilter) {
      throwInvalid(deflickerInvalid, 'appliedFilter');
    }
    requireIntInRange(
      size,
      'size',
      code: deflickerInvalid,
      min: deflickerMinWindowSize,
      max: deflickerMaxWindowSize,
    );
    requireIntInRange(
      frameCount,
      'frameCount',
      code: deflickerInvalid,
      min: 2,
      max: deflickerMaxFrameCount,
    );
    if (appliedFilter) {
      if (filterNames.length != 1 || filterNames.first != 'deflicker') {
        throwInvalid(deflickerInvalid, 'filterNames');
      }
    } else if (filterNames.isNotEmpty) {
      throwInvalid(deflickerInvalid, 'filterNames');
    }
    return DeflickerPlan._(
      ok: ok,
      errorCode: errorCode,
      request: request,
      preset: preset,
      filterGraph: filterGraph,
      filterNames: List<String>.unmodifiable(filterNames),
      size: size,
      mode: mode,
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: frameCount,
      metrics: metrics,
      diagnostics: List<DeflickerDiagnostic>.unmodifiable(diagnostics),
    );
  }

  const DeflickerPlan._({
    required this.ok,
    required this.errorCode,
    required this.request,
    required this.preset,
    required this.filterGraph,
    required this.filterNames,
    required this.size,
    required this.mode,
    required this.appliedFilter,
    required this.reportOnly,
    required this.pixelsUnchanged,
    required this.frameCount,
    required this.metrics,
    required this.diagnostics,
  });

  static const jsonKeys = <String>[
    'appliedFilter',
    'diagnostics',
    'errorCode',
    'filterGraph',
    'filterNames',
    'frameCount',
    'metrics',
    'mode',
    'ok',
    'pixelsUnchanged',
    'preset',
    'reportOnly',
    'request',
    'schemaVersion',
    'size',
  ];

  final bool ok;
  final String? errorCode;
  final DeflickerRequest request;
  final DeflickerPreset preset;
  final String filterGraph;
  final List<String> filterNames;
  final int size;
  final DeflickerMode mode;
  final bool appliedFilter;
  final bool reportOnly;
  final bool pixelsUnchanged;
  final int frameCount;
  final DeflickerLumaMetrics? metrics;
  final List<DeflickerDiagnostic> diagnostics;

  String get presetId => preset.id.id;

  /// Mean absolute frame-to-frame luma delta, or `0` when unmeasured.
  double get flickerScore => metrics?.flickerScore ?? 0.0;

  Map<String, dynamic> toJson() => {
    'appliedFilter': appliedFilter,
    'diagnostics': [for (final item in diagnostics) item.toJson()],
    'errorCode': errorCode,
    'filterGraph': filterGraph,
    'filterNames': List<String>.from(filterNames),
    'frameCount': frameCount,
    'metrics': metrics?.toJson(),
    'mode': mode.id,
    'ok': ok,
    'pixelsUnchanged': pixelsUnchanged,
    'preset': preset.toJson(),
    'reportOnly': reportOnly,
    'request': request.toJson(),
    'schemaVersion': deflickerSchemaVersion,
    'size': size,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => deflickerCanonicalHash(toJson());

  factory DeflickerPlan.fromJson(Map<String, dynamic> json) {
    final schema = requireNonEmptyString(
      json['schemaVersion'],
      'schemaVersion',
      code: deflickerInvalid,
    );
    if (schema != deflickerSchemaVersion) {
      throwInvalid(deflickerInvalid, 'schemaVersion');
    }
    final rawNames = json['filterNames'];
    if (rawNames is! List) {
      throwInvalid(deflickerInvalid, 'filterNames');
    }
    final rawDiagnostics = json['diagnostics'];
    if (rawDiagnostics is! List) {
      throwInvalid(deflickerInvalid, 'diagnostics');
    }
    final ok = json['ok'];
    final appliedFilter = json['appliedFilter'];
    final reportOnly = json['reportOnly'];
    final pixelsUnchanged = json['pixelsUnchanged'];
    if (ok is! bool) {
      throwInvalid(deflickerInvalid, 'ok');
    }
    if (appliedFilter is! bool) {
      throwInvalid(deflickerInvalid, 'appliedFilter');
    }
    if (reportOnly is! bool) {
      throwInvalid(deflickerInvalid, 'reportOnly');
    }
    if (pixelsUnchanged is! bool) {
      throwInvalid(deflickerInvalid, 'pixelsUnchanged');
    }
    final rawError = json['errorCode'];
    final rawMetrics = json['metrics'];
    final rawGraph = json['filterGraph'];
    if (rawGraph is! String) {
      throwInvalid(deflickerInvalid, 'filterGraph');
    }
    return DeflickerPlan(
      ok: ok,
      errorCode: rawError == null
          ? null
          : requireNonEmptyString(
              rawError,
              'errorCode',
              code: deflickerInvalid,
            ),
      request: DeflickerRequest.fromJson(
        requireObject(json['request'], 'request', code: deflickerInvalid),
      ),
      preset: DeflickerPreset.fromJson(
        requireObject(json['preset'], 'preset', code: deflickerInvalid),
      ),
      filterGraph: rawGraph,
      filterNames: [
        for (var i = 0; i < rawNames.length; i++)
          requireNonEmptyString(
            rawNames[i],
            'filterNames[$i]',
            code: deflickerInvalid,
          ),
      ],
      size: requireIntInRange(
        json['size'],
        'size',
        code: deflickerInvalid,
        min: deflickerMinWindowSize,
        max: deflickerMaxWindowSize,
      ),
      mode: DeflickerMode.fromId(
        requireNonEmptyString(json['mode'], 'mode', code: deflickerInvalid),
      ),
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: requireIntInRange(
        json['frameCount'],
        'frameCount',
        code: deflickerInvalid,
        min: 2,
        max: deflickerMaxFrameCount,
      ),
      metrics: rawMetrics == null
          ? null
          : DeflickerLumaMetrics.fromJson(
              requireObject(rawMetrics, 'metrics', code: deflickerInvalid),
            ),
      diagnostics: [
        for (var i = 0; i < rawDiagnostics.length; i++)
          DeflickerDiagnostic.fromJson(
            requireObject(
              rawDiagnostics[i],
              'diagnostics[$i]',
              code: deflickerInvalid,
            ),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DeflickerPlan && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Rounded frame count implied by [durationSeconds] × [frameRate].
int countDeflickerFrames({
  required double durationSeconds,
  required double frameRate,
}) {
  requireFiniteNumber(
    durationSeconds,
    'durationSeconds',
    code: deflickerInvalid,
  );
  requireFiniteNumber(frameRate, 'frameRate', code: deflickerInvalid);
  final product = durationSeconds * frameRate;
  if (!product.isFinite || product > deflickerMaxSafeInt) {
    throwInvalid(deflickerInvalid, 'frameCount');
  }
  return product.round();
}

List<double>? _copyFrameLuma(List<double>? frameLuma) {
  if (frameLuma == null) return null;
  if (frameLuma.length < 2 || frameLuma.length > deflickerMaxFrameCount) {
    throwInvalid(deflickerInvalid, 'frameLuma');
  }
  final copy = <double>[];
  for (var i = 0; i < frameLuma.length; i++) {
    requireUnitRange(frameLuma[i], 'frameLuma[$i]', code: deflickerInvalid);
    copy.add(frameLuma[i]);
  }
  return List<double>.unmodifiable(copy);
}

List<double>? _frameLumaFromJson(Object? rawLuma) {
  if (rawLuma == null) return null;
  if (rawLuma is! List) {
    throwInvalid(deflickerInvalid, 'frameLuma');
  }
  return [
    for (var i = 0; i < rawLuma.length; i++)
      requireFinite(rawLuma[i], 'frameLuma[$i]', code: deflickerInvalid),
  ];
}
