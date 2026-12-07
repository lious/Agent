/// Request, diagnostics and plan types for the Increment 36.03
/// color finisher-bake planner. Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'finisher_bake_codes.dart';
import 'finisher_bake_hash.dart';
import 'finisher_bake_preset.dart';

export 'finisher_bake_hash.dart' show colorFinisherBakeCanonicalHash;

/// Immutable planner input for Increment 36.03.
///
/// Accepts a catalog bake-chain [presetId] and/or an explicit
/// ordered [segmentPresetIds] list of already-landed exposure /
/// colorhold preset ids. Unknown bake preset ids and illegal
/// frame geometry are handled so the planner can return
/// [invalidBakeSpec] / [insufficientBakeSpec] plus an empty graph
/// (except illegal frame geometry, which throws
/// [colorFinisherBakeInvalid] at construction).
final class ColorFinisherBakeRequest {
  factory ColorFinisherBakeRequest({
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    String? presetId,
    List<String>? segmentPresetIds,
  }) {
    requireIntInRange(
      width,
      'width',
      code: colorFinisherBakeInvalid,
      min: 1,
      max: colorFinisherBakeMaxDimension,
    );
    requireIntInRange(
      height,
      'height',
      code: colorFinisherBakeInvalid,
      min: 1,
      max: colorFinisherBakeMaxDimension,
    );
    requireFiniteNumber(
      frameRate,
      'frameRate',
      code: colorFinisherBakeInvalid,
    );
    if (frameRate < colorFinisherBakeMinFrameRate ||
        frameRate > colorFinisherBakeMaxFrameRate) {
      throwInvalid(colorFinisherBakeInvalid, 'frameRate');
    }
    requireFiniteNumber(
      durationSeconds,
      'durationSeconds',
      code: colorFinisherBakeInvalid,
    );
    if (durationSeconds < colorFinisherBakeMinDurationSeconds ||
        durationSeconds > colorFinisherBakeMaxDurationSeconds) {
      throwInvalid(colorFinisherBakeInvalid, 'durationSeconds');
    }
    final frames = countColorFinisherBakeFrames(
      durationSeconds: durationSeconds,
      frameRate: frameRate,
    );
    if (frames < 2 || frames > colorFinisherBakeMaxFrameCount) {
      throwInvalid(colorFinisherBakeInvalid, 'frameCount');
    }
    if (presetId != null && presetId.isEmpty) {
      throwInvalid(colorFinisherBakeInvalid, 'presetId');
    }
    List<String>? segments;
    if (segmentPresetIds != null) {
      segments = <String>[
        for (final raw in segmentPresetIds) raw,
      ];
      for (final segment in segments) {
        if (segment.isEmpty) {
          throwInvalid(colorFinisherBakeInvalid, 'segmentPresetIds');
        }
      }
    }
    return ColorFinisherBakeRequest._(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: presetId,
      segmentPresetIds: segments == null
          ? null
          : List<String>.unmodifiable(segments),
    );
  }

  const ColorFinisherBakeRequest._({
    required this.width,
    required this.height,
    required this.frameRate,
    required this.durationSeconds,
    required this.presetId,
    required this.segmentPresetIds,
  });

  static const jsonKeys = <String>[
    'durationSeconds',
    'frameRate',
    'height',
    'presetId',
    'segmentPresetIds',
    'width',
  ];

  final int width;
  final int height;
  final double frameRate;
  final double durationSeconds;

  /// Optional catalog bake-chain identifier.
  final String? presetId;

  /// Optional explicit ordered child segment preset ids.
  final List<String>? segmentPresetIds;

  int get frameCount => countColorFinisherBakeFrames(
    durationSeconds: durationSeconds,
    frameRate: frameRate,
  );

  Map<String, dynamic> toJson() => {
    'durationSeconds': durationSeconds,
    'frameRate': frameRate,
    'height': height,
    'presetId': presetId,
    'segmentPresetIds': segmentPresetIds == null
        ? null
        : List<String>.from(segmentPresetIds!),
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => colorFinisherBakeCanonicalHash(toJson());

  factory ColorFinisherBakeRequest.fromJson(Map<String, dynamic> json) {
    final rawSegments = json['segmentPresetIds'];
    List<String>? segments;
    if (rawSegments != null) {
      final list = requireList(
        rawSegments,
        'segmentPresetIds',
        code: colorFinisherBakeInvalid,
      );
      segments = <String>[
        for (var i = 0; i < list.length; i++)
          requireNonEmptyString(
            list[i],
            'segmentPresetIds[$i]',
            code: colorFinisherBakeInvalid,
          ),
      ];
    }
    return ColorFinisherBakeRequest(
      width: requireIntInRange(
        json['width'],
        'width',
        code: colorFinisherBakeInvalid,
        min: 1,
        max: colorFinisherBakeMaxDimension,
      ),
      height: requireIntInRange(
        json['height'],
        'height',
        code: colorFinisherBakeInvalid,
        min: 1,
        max: colorFinisherBakeMaxDimension,
      ),
      frameRate: requireFinite(
        json['frameRate'],
        'frameRate',
        code: colorFinisherBakeInvalid,
      ),
      durationSeconds: requireFinite(
        json['durationSeconds'],
        'durationSeconds',
        code: colorFinisherBakeInvalid,
      ),
      presetId: _optionalNonEmpty(json['presetId'], 'presetId'),
      segmentPresetIds: segments,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ColorFinisherBakeRequest &&
      other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

String? _optionalNonEmpty(Object? value, String path) {
  if (value == null) return null;
  return requireNonEmptyString(value, path, code: colorFinisherBakeInvalid);
}

/// Diagnostic severity on a color finisher-bake plan.
enum ColorFinisherBakeSeverity { info, warning, error }

/// A single planner diagnostic with a stable [code] and bilingual
/// messages.
final class ColorFinisherBakeDiagnostic {
  factory ColorFinisherBakeDiagnostic({
    required String code,
    required ColorFinisherBakeSeverity severity,
    required String messageZh,
    required String messageEn,
  }) {
    if (code.isEmpty) {
      throwInvalid(colorFinisherBakeInvalid, 'code');
    }
    if (messageZh.isEmpty) {
      throwInvalid(colorFinisherBakeInvalid, 'messageZh');
    }
    if (messageEn.isEmpty) {
      throwInvalid(colorFinisherBakeInvalid, 'messageEn');
    }
    return ColorFinisherBakeDiagnostic._(
      code: code,
      severity: severity,
      messageZh: messageZh,
      messageEn: messageEn,
    );
  }

  const ColorFinisherBakeDiagnostic._({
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
  final ColorFinisherBakeSeverity severity;
  final String messageZh;
  final String messageEn;

  Map<String, dynamic> toJson() => {
    'code': code,
    'messageEn': messageEn,
    'messageZh': messageZh,
    'severity': severity.name,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => colorFinisherBakeCanonicalHash(toJson());

  factory ColorFinisherBakeDiagnostic.fromJson(Map<String, dynamic> json) {
    return ColorFinisherBakeDiagnostic(
      code: requireNonEmptyString(
        json['code'],
        'code',
        code: colorFinisherBakeInvalid,
      ),
      severity: requireEnum(
        json['severity'],
        'severity',
        ColorFinisherBakeSeverity.values,
        code: colorFinisherBakeInvalid,
      ),
      messageZh: requireNonEmptyString(
        json['messageZh'],
        'messageZh',
        code: colorFinisherBakeInvalid,
      ),
      messageEn: requireNonEmptyString(
        json['messageEn'],
        'messageEn',
        code: colorFinisherBakeInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ColorFinisherBakeDiagnostic &&
      other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// One applied (non-skipped) segment contribution after pad rewrite.
final class ColorFinisherBakeSegment {
  factory ColorFinisherBakeSegment({
    required String segmentPresetId,
    required ColorFinisherBakeSegmentFamily family,
    required String sourceFilterGraph,
    required String rewrittenFilterGraph,
    required List<String> filterNames,
  }) {
    if (segmentPresetId.isEmpty) {
      throwInvalid(colorFinisherBakeInvalid, 'segmentPresetId');
    }
    if (sourceFilterGraph.isEmpty || rewrittenFilterGraph.isEmpty) {
      throwInvalid(colorFinisherBakeInvalid, 'filterGraph');
    }
    if (filterNames.isEmpty) {
      throwInvalid(colorFinisherBakeInvalid, 'filterNames');
    }
    return ColorFinisherBakeSegment._(
      segmentPresetId: segmentPresetId,
      family: family,
      sourceFilterGraph: sourceFilterGraph,
      rewrittenFilterGraph: rewrittenFilterGraph,
      filterNames: List<String>.unmodifiable(filterNames),
    );
  }

  const ColorFinisherBakeSegment._({
    required this.segmentPresetId,
    required this.family,
    required this.sourceFilterGraph,
    required this.rewrittenFilterGraph,
    required this.filterNames,
  });

  static const jsonKeys = <String>[
    'family',
    'filterNames',
    'rewrittenFilterGraph',
    'segmentPresetId',
    'sourceFilterGraph',
  ];

  final String segmentPresetId;
  final ColorFinisherBakeSegmentFamily family;
  final String sourceFilterGraph;
  final String rewrittenFilterGraph;
  final List<String> filterNames;

  Map<String, dynamic> toJson() => {
    'family': family.id,
    'filterNames': List<String>.from(filterNames),
    'rewrittenFilterGraph': rewrittenFilterGraph,
    'segmentPresetId': segmentPresetId,
    'sourceFilterGraph': sourceFilterGraph,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => colorFinisherBakeCanonicalHash(toJson());

  factory ColorFinisherBakeSegment.fromJson(Map<String, dynamic> json) {
    final familyId = requireNonEmptyString(
      json['family'],
      'family',
      code: colorFinisherBakeInvalid,
    );
    final family = ColorFinisherBakeSegmentFamily.values.firstWhere(
      (value) => value.id == familyId,
      orElse: () => throwInvalid(colorFinisherBakeInvalid, 'family'),
    );
    final rawNames = requireList(
      json['filterNames'],
      'filterNames',
      code: colorFinisherBakeInvalid,
    );
    return ColorFinisherBakeSegment(
      segmentPresetId: requireNonEmptyString(
        json['segmentPresetId'],
        'segmentPresetId',
        code: colorFinisherBakeInvalid,
      ),
      family: family,
      sourceFilterGraph: json['sourceFilterGraph'] is String
          ? json['sourceFilterGraph'] as String
          : throwInvalid(colorFinisherBakeInvalid, 'sourceFilterGraph'),
      rewrittenFilterGraph: json['rewrittenFilterGraph'] is String
          ? json['rewrittenFilterGraph'] as String
          : throwInvalid(colorFinisherBakeInvalid, 'rewrittenFilterGraph'),
      filterNames: <String>[
        for (var i = 0; i < rawNames.length; i++)
          requireNonEmptyString(
            rawNames[i],
            'filterNames[$i]',
            code: colorFinisherBakeInvalid,
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ColorFinisherBakeSegment &&
      other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable result of [ColorFinisherBakePlanner.plan].
final class ColorFinisherBakePlan {
  factory ColorFinisherBakePlan({
    required bool ok,
    String? errorCode,
    required ColorFinisherBakeRequest request,
    required ColorFinisherBakePreset? preset,
    required List<String> requestedSegmentPresetIds,
    required List<String> appliedSegmentPresetIds,
    required List<String> skippedSegmentPresetIds,
    required List<ColorFinisherBakeSegment> segments,
    required String filterGraph,
    required List<String> filterNames,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required int frameCount,
    required List<ColorFinisherBakeDiagnostic> diagnostics,
  }) {
    if (ok && errorCode != null) {
      throwInvalid(colorFinisherBakeInvalid, 'errorCode');
    }
    if (!ok && errorCode != null && errorCode.isEmpty) {
      throwInvalid(colorFinisherBakeInvalid, 'errorCode');
    }
    if (appliedFilter && filterGraph.isEmpty) {
      throwInvalid(colorFinisherBakeInvalid, 'filterGraph');
    }
    if (!appliedFilter && filterGraph.isNotEmpty) {
      throwInvalid(colorFinisherBakeInvalid, 'filterGraph');
    }
    if (appliedFilter && pixelsUnchanged) {
      throwInvalid(colorFinisherBakeInvalid, 'pixelsUnchanged');
    }
    if (!appliedFilter && !pixelsUnchanged) {
      throwInvalid(colorFinisherBakeInvalid, 'pixelsUnchanged');
    }
    if (reportOnly && appliedFilter) {
      throwInvalid(colorFinisherBakeInvalid, 'appliedFilter');
    }
    if (appliedFilter) {
      if (!filterGraph.endsWith('[$colorFinisherBakeOutputPad]')) {
        throwInvalid(colorFinisherBakeInvalid, 'filterGraph');
      }
      if (filterGraph.contains('selectivecolor') ||
          filterGraph.contains('eq=') ||
          filterGraph.contains('vibrance') ||
          filterGraph.contains('hue=') ||
          filterGraph.contains('chromashift') ||
          filterGraph.contains('enable=')) {
        throwInvalid(colorFinisherBakeInvalid, 'filterGraph');
      }
      // Any colorhold contribution must keep the gbrp sandwich.
      final hasColorhold = segments.any(
        (segment) =>
            segment.family == ColorFinisherBakeSegmentFamily.colorhold,
      );
      if (hasColorhold) {
        if (!filterGraph.contains('format=gbrp') ||
            !filterGraph.contains('format=yuv420p') ||
            !filterGraph.contains('colorhold=color=')) {
          throwInvalid(colorFinisherBakeInvalid, 'filterGraph');
        }
      }
      // Exposure contributions must not append trailing format=.
      for (final segment in segments) {
        if (segment.family == ColorFinisherBakeSegmentFamily.exposure) {
          final body = segment.rewrittenFilterGraph;
          if (body.contains('format=yuv420p') ||
              body.contains('format=gbrp')) {
            throwInvalid(colorFinisherBakeInvalid, 'filterGraph');
          }
        }
      }
    }
    requireIntInRange(
      frameCount,
      'frameCount',
      code: colorFinisherBakeInvalid,
      min: 2,
      max: colorFinisherBakeMaxFrameCount,
    );
    if (appliedFilter) {
      if (filterNames.isEmpty || segments.isEmpty) {
        throwInvalid(colorFinisherBakeInvalid, 'filterNames');
      }
    } else if (filterNames.isNotEmpty || segments.isNotEmpty) {
      throwInvalid(colorFinisherBakeInvalid, 'filterNames');
    }
    return ColorFinisherBakePlan._(
      ok: ok,
      errorCode: errorCode,
      request: request,
      preset: preset,
      requestedSegmentPresetIds:
          List<String>.unmodifiable(requestedSegmentPresetIds),
      appliedSegmentPresetIds:
          List<String>.unmodifiable(appliedSegmentPresetIds),
      skippedSegmentPresetIds:
          List<String>.unmodifiable(skippedSegmentPresetIds),
      segments: List<ColorFinisherBakeSegment>.unmodifiable(segments),
      filterGraph: filterGraph,
      filterNames: List<String>.unmodifiable(filterNames),
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: frameCount,
      diagnostics:
          List<ColorFinisherBakeDiagnostic>.unmodifiable(diagnostics),
    );
  }

  const ColorFinisherBakePlan._({
    required this.ok,
    required this.errorCode,
    required this.request,
    required this.preset,
    required this.requestedSegmentPresetIds,
    required this.appliedSegmentPresetIds,
    required this.skippedSegmentPresetIds,
    required this.segments,
    required this.filterGraph,
    required this.filterNames,
    required this.appliedFilter,
    required this.reportOnly,
    required this.pixelsUnchanged,
    required this.frameCount,
    required this.diagnostics,
  });

  static const jsonKeys = <String>[
    'appliedFilter',
    'appliedSegmentPresetIds',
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
    'requestedSegmentPresetIds',
    'schemaVersion',
    'segments',
    'skippedSegmentPresetIds',
    'width',
  ];

  final bool ok;
  final String? errorCode;
  final ColorFinisherBakeRequest request;
  final ColorFinisherBakePreset? preset;
  final List<String> requestedSegmentPresetIds;
  final List<String> appliedSegmentPresetIds;
  final List<String> skippedSegmentPresetIds;
  final List<ColorFinisherBakeSegment> segments;
  final String filterGraph;
  final List<String> filterNames;
  final bool appliedFilter;
  final bool reportOnly;
  final bool pixelsUnchanged;
  final int frameCount;
  final List<ColorFinisherBakeDiagnostic> diagnostics;

  String? get presetId => preset?.id.id ?? request.presetId;
  int get width => request.width;
  int get height => request.height;

  Map<String, dynamic> toJson() => {
    'appliedFilter': appliedFilter,
    'appliedSegmentPresetIds':
        List<String>.from(appliedSegmentPresetIds),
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
    'requestedSegmentPresetIds':
        List<String>.from(requestedSegmentPresetIds),
    'schemaVersion': colorFinisherBakeSchemaVersion,
    'segments': [for (final item in segments) item.toJson()],
    'skippedSegmentPresetIds':
        List<String>.from(skippedSegmentPresetIds),
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => colorFinisherBakeCanonicalHash(toJson());

  factory ColorFinisherBakePlan.fromJson(Map<String, dynamic> json) {
    final schema = requireNonEmptyString(
      json['schemaVersion'],
      'schemaVersion',
      code: colorFinisherBakeInvalid,
    );
    if (schema != colorFinisherBakeSchemaVersion) {
      throwInvalid(colorFinisherBakeInvalid, 'schemaVersion');
    }
    final ok = json['ok'];
    if (ok is! bool) {
      throwInvalid(colorFinisherBakeInvalid, 'ok');
    }
    final appliedFilter = json['appliedFilter'];
    if (appliedFilter is! bool) {
      throwInvalid(colorFinisherBakeInvalid, 'appliedFilter');
    }
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(colorFinisherBakeInvalid, 'reportOnly');
    }
    final pixelsUnchanged = json['pixelsUnchanged'];
    if (pixelsUnchanged is! bool) {
      throwInvalid(colorFinisherBakeInvalid, 'pixelsUnchanged');
    }
    final rawError = json['errorCode'];
    final errorCode = rawError == null
        ? null
        : requireNonEmptyString(
            rawError,
            'errorCode',
            code: colorFinisherBakeInvalid,
          );
    final rawNames = requireList(
      json['filterNames'],
      'filterNames',
      code: colorFinisherBakeInvalid,
    );
    final filterNames = <String>[
      for (var i = 0; i < rawNames.length; i++)
        requireNonEmptyString(
          rawNames[i],
          'filterNames[$i]',
          code: colorFinisherBakeInvalid,
        ),
    ];
    final rawDiagnostics = requireList(
      json['diagnostics'],
      'diagnostics',
      code: colorFinisherBakeInvalid,
    );
    final rawRequested = requireList(
      json['requestedSegmentPresetIds'],
      'requestedSegmentPresetIds',
      code: colorFinisherBakeInvalid,
    );
    final rawApplied = requireList(
      json['appliedSegmentPresetIds'],
      'appliedSegmentPresetIds',
      code: colorFinisherBakeInvalid,
    );
    final rawSkipped = requireList(
      json['skippedSegmentPresetIds'],
      'skippedSegmentPresetIds',
      code: colorFinisherBakeInvalid,
    );
    final rawSegments = requireList(
      json['segments'],
      'segments',
      code: colorFinisherBakeInvalid,
    );
    final rawPreset = json['preset'];
    final request = ColorFinisherBakeRequest.fromJson(
      requireObject(
        json['request'],
        'request',
        code: colorFinisherBakeInvalid,
      ),
    );
    if (json.containsKey('width') && json['width'] != request.width) {
      throwInvalid(colorFinisherBakeInvalid, 'width');
    }
    if (json.containsKey('height') && json['height'] != request.height) {
      throwInvalid(colorFinisherBakeInvalid, 'height');
    }
    return ColorFinisherBakePlan(
      ok: ok,
      errorCode: errorCode,
      request: request,
      preset: rawPreset == null
          ? null
          : ColorFinisherBakePreset.fromJson(
              requireObject(
                rawPreset,
                'preset',
                code: colorFinisherBakeInvalid,
              ),
            ),
      requestedSegmentPresetIds: <String>[
        for (var i = 0; i < rawRequested.length; i++)
          requireNonEmptyString(
            rawRequested[i],
            'requestedSegmentPresetIds[$i]',
            code: colorFinisherBakeInvalid,
          ),
      ],
      appliedSegmentPresetIds: <String>[
        for (var i = 0; i < rawApplied.length; i++)
          requireNonEmptyString(
            rawApplied[i],
            'appliedSegmentPresetIds[$i]',
            code: colorFinisherBakeInvalid,
          ),
      ],
      skippedSegmentPresetIds: <String>[
        for (var i = 0; i < rawSkipped.length; i++)
          requireNonEmptyString(
            rawSkipped[i],
            'skippedSegmentPresetIds[$i]',
            code: colorFinisherBakeInvalid,
          ),
      ],
      segments: <ColorFinisherBakeSegment>[
        for (var i = 0; i < rawSegments.length; i++)
          ColorFinisherBakeSegment.fromJson(
            requireObject(
              rawSegments[i],
              'segments[$i]',
              code: colorFinisherBakeInvalid,
            ),
          ),
      ],
      filterGraph: json['filterGraph'] is String
          ? json['filterGraph'] as String
          : throwInvalid(colorFinisherBakeInvalid, 'filterGraph'),
      filterNames: filterNames,
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      frameCount: requireIntInRange(
        json['frameCount'],
        'frameCount',
        code: colorFinisherBakeInvalid,
        min: 2,
        max: colorFinisherBakeMaxFrameCount,
      ),
      diagnostics: <ColorFinisherBakeDiagnostic>[
        for (var i = 0; i < rawDiagnostics.length; i++)
          ColorFinisherBakeDiagnostic.fromJson(
            requireObject(
              rawDiagnostics[i],
              'diagnostics[$i]',
              code: colorFinisherBakeInvalid,
            ),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ColorFinisherBakePlan &&
      other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Rounded frame count implied by [durationSeconds] × [frameRate].
int countColorFinisherBakeFrames({
  required double durationSeconds,
  required double frameRate,
}) {
  requireFiniteNumber(
    durationSeconds,
    'durationSeconds',
    code: colorFinisherBakeInvalid,
  );
  requireFiniteNumber(
    frameRate,
    'frameRate',
    code: colorFinisherBakeInvalid,
  );
  final product = durationSeconds * frameRate;
  if (!product.isFinite || product > colorFinisherBakeMaxSafeInt) {
    throwInvalid(colorFinisherBakeInvalid, 'frameCount');
  }
  return product.round();
}
