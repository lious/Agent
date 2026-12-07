/// Compiled keep-edge soft blur plan, canonical JSON and Markdown.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'smartblur_enums.dart';
import 'smartblur_exceptions.dart';
import 'smartblur_json.dart';
import 'smartblur_preset.dart';
import 'smartblur_request.dart';

/// Schema version written into [SmartblurPlan] JSON.
const int smartblurPlanSchemaVersion = 1;

/// Honesty statement attached to every plan: no forged radius /
/// strength detection; empty graph when report-only, the strength is
/// missing or zero, or a value is out of range.
const String smartblurHonesty =
    'Deterministic single-stream FFmpeg keep-edge soft blur '
    'graph from the caller-declared luma_radius / lr (closed interval '
    '[0.1, 5]) and luma_strength / ls (closed interval [-1, 1]), plus '
    'optional chroma / threshold options. Locked option order is lr, '
    'ls, lt, cr, cs, ct. The export graphs are '
    '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout] '
    'and '
    '[0:v]smartblur=lr=2.5:ls=1:lt=0:cr=1:cs=0.8:ct=0,format=yuv420p[vout]. '
    'All six keys are always written; a bare smartblur and enable= are '
    'never emitted. Output size, frame rate, frame count and duration '
    'stay equal to the source. This planner does not invent automatic '
    'radius or strength detection, does not run FFmpeg, and never emits '
    'gblur, dblur, boxblur, hqdn3d, or avgblur as a substitute for '
    'keep-edge smartblur. report_only, a missing strength, and ls=0 emit '
    'an empty graph so a bare smartblur (which is bit-identical to '
    'lr=1:ls=1:lt=0:cr=-0.9:cs=-2:ct=-31 on this host, and is not '
    'identity) cannot masquerade as report_only, and so ls=0 (which is '
    'identity) cannot be claimed as an applied blur. An out-of-range '
    'radius, strength or threshold also yields an empty graph '
    '(invalidSmartblurSpec) instead of clamping.';

/// A single structured warning attached to a plan.
final class SmartblurWarning {
  /// Creates a warning with a stable [code] and human-readable [message].
  factory SmartblurWarning({
    required SmartblurWarningCode code,
    required String message,
  }) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'message must be a non-empty string',
      );
    }
    return SmartblurWarning._(code: code, message: trimmed);
  }

  const SmartblurWarning._({required this.code, required this.message});

  /// Machine-readable reason.
  final SmartblurWarningCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {'code': code.id, 'message': message};

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a warning from JSON.
  factory SmartblurWarning.fromJson(Object? json, [String name = 'warning']) {
    final object = requireObject(json, name);
    return SmartblurWarning(
      code: SmartblurWarningCode.fromId(
        requireNonEmptyString(requireField(object, 'code'), '$name.code'),
      ),
      message: requireNonEmptyString(
        requireField(object, 'message'),
        '$name.message',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SmartblurWarning &&
      other.code == code &&
      other.message == message;

  @override
  int get hashCode => Object.hash(code, message);
}

/// Compiled, deterministic keep-edge soft blur plan.
final class SmartblurPlan {
  /// Creates a plan after validating graphs, size and rates.
  factory SmartblurPlan({
    required SmartblurRequest request,
    required String coreFilter,
    required String filterGraph,
    required String exportFilterGraph,
    required String previewFilterGraph,
    required String outputPixelFormat,
    required String exportPixelFormat,
    required String previewPixelFormat,
    required double sourceDurationSeconds,
    required double outputDurationSeconds,
    required double sourceFrameRate,
    required double outputFrameRate,
    required int sourceWidth,
    required int sourceHeight,
    required int outputWidth,
    required int outputHeight,
    required double lumaRadius,
    required double lumaStrength,
    required int lumaThreshold,
    required double chromaRadius,
    required double chromaStrength,
    required int chromaThreshold,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required bool ok,
    required SmartblurErrorCode? errorCode,
    required List<String> filterNames,
    required String honesty,
    required List<SmartblurWarning> warnings,
  }) {
    final exportFmt = _requireToken(exportPixelFormat, 'exportPixelFormat');
    final previewFmt = _requireToken(previewPixelFormat, 'previewPixelFormat');
    final outputFmt = _requireToken(outputPixelFormat, 'outputPixelFormat');
    final honestyText = _requireToken(honesty, 'honesty');
    final finiteLr = canonicalDouble(lumaRadius, 'lumaRadius');
    final finiteLs = canonicalDouble(lumaStrength, 'lumaStrength');
    final finiteCr = canonicalDouble(chromaRadius, 'chromaRadius');
    final finiteCs = canonicalDouble(chromaStrength, 'chromaStrength');
    final srcW = requireIntRange(
      sourceWidth,
      'sourceWidth',
      smartblurMinDimension,
      smartblurMaxDimension,
    );
    final srcH = requireIntRange(
      sourceHeight,
      'sourceHeight',
      smartblurMinDimension,
      smartblurMaxDimension,
    );
    final outW = requireIntRange(
      outputWidth,
      'outputWidth',
      smartblurMinDimension,
      smartblurMaxDimension,
    );
    final outH = requireIntRange(
      outputHeight,
      'outputHeight',
      smartblurMinDimension,
      smartblurMaxDimension,
    );
    if (srcW.isOdd || srcH.isOdd || outW.isOdd || outH.isOdd) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'source and output width and height must be even',
      );
    }
    if (sourceWidth != request.width || sourceHeight != request.height) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'sourceWidth and sourceHeight must match the request',
      );
    }
    if (outputWidth != request.width || outputHeight != request.height) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'output width and height must stay equal to the source',
      );
    }
    if (reportOnly && appliedFilter) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'reportOnly plans must not apply a filter',
      );
    }
    if (appliedFilter == pixelsUnchanged) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'appliedFilter and pixelsUnchanged must disagree',
      );
    }
    if (!appliedFilter &&
        (coreFilter.isNotEmpty ||
            filterNames.isNotEmpty ||
            exportFilterGraph.isNotEmpty ||
            previewFilterGraph.isNotEmpty)) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'non-applied plans must emit empty filter graphs',
      );
    }
    if (!ok && errorCode == null) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'failed plans must carry an errorCode',
      );
    }
    if (ok && errorCode != null) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'successful plans must not carry an errorCode',
      );
    }
    if (appliedFilter) {
      if (finiteLs == 0.0) {
        throw const SmartblurException(
          SmartblurErrorCode.invalidField,
          'applied plans must not emit an ls=0 smartblur graph; '
          'ls=0 is identity and cannot be claimed as an applied blur',
        );
      }
      if (finiteLr < smartblurLumaRadiusMin ||
          finiteLr > smartblurLumaRadiusMax ||
          finiteLs < smartblurLumaStrengthMin ||
          finiteLs > smartblurLumaStrengthMax ||
          lumaThreshold < smartblurLumaThresholdMin ||
          lumaThreshold > smartblurLumaThresholdMax ||
          finiteCr < smartblurChromaRadiusMin ||
          finiteCr > smartblurChromaRadiusMax ||
          finiteCs < smartblurChromaStrengthMin ||
          finiteCs > smartblurChromaStrengthMax ||
          chromaThreshold < smartblurChromaThresholdMin ||
          chromaThreshold > smartblurChromaThresholdMax) {
        throw const SmartblurException(
          SmartblurErrorCode.invalidField,
          'applied plans must use in-range lr/ls/lt/cr/cs/ct',
        );
      }
      _requireAppliedGraph(
        coreFilter,
        exportFilterGraph,
        previewFilterGraph,
        lumaRadius: finiteLr,
        lumaStrength: finiteLs,
        lumaThreshold: lumaThreshold,
        chromaRadius: finiteCr,
        chromaStrength: finiteCs,
        chromaThreshold: chromaThreshold,
      );
    }
    final duration = requireRange(
      sourceDurationSeconds,
      'sourceDurationSeconds',
      smartblurMinDurationSeconds,
      smartblurMaxDurationSeconds,
    );
    final outDuration = requireRange(
      outputDurationSeconds,
      'outputDurationSeconds',
      smartblurMinDurationSeconds,
      smartblurMaxDurationSeconds,
    );
    if (duration != request.durationSeconds) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'sourceDurationSeconds must match the request',
      );
    }
    if (outDuration != request.durationSeconds) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'outputDurationSeconds must stay equal to the source',
      );
    }
    final srcRate = requireRange(
      sourceFrameRate,
      'sourceFrameRate',
      smartblurMinFrameRate,
      smartblurMaxFrameRate,
    );
    final outRate = requireRange(
      outputFrameRate,
      'outputFrameRate',
      smartblurMinFrameRate,
      smartblurMaxFrameRate,
    );
    if (srcRate != request.frameRate) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'sourceFrameRate must match the request',
      );
    }
    if (outRate != request.frameRate) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'outputFrameRate must stay equal to the source',
      );
    }
    return SmartblurPlan._(
      request: request,
      coreFilter: coreFilter,
      filterGraph: filterGraph,
      exportFilterGraph: exportFilterGraph,
      previewFilterGraph: previewFilterGraph,
      outputPixelFormat: outputFmt,
      exportPixelFormat: exportFmt,
      previewPixelFormat: previewFmt,
      sourceDurationSeconds: duration,
      outputDurationSeconds: outDuration,
      sourceFrameRate: srcRate,
      outputFrameRate: outRate,
      sourceWidth: srcW,
      sourceHeight: srcH,
      outputWidth: outW,
      outputHeight: outH,
      lumaRadius: finiteLr,
      lumaStrength: finiteLs,
      lumaThreshold: lumaThreshold,
      chromaRadius: finiteCr,
      chromaStrength: finiteCs,
      chromaThreshold: chromaThreshold,
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      ok: ok,
      errorCode: errorCode,
      filterNames: unmodifiableList(filterNames),
      honesty: honestyText,
      warnings: unmodifiableList(warnings),
    );
  }

  const SmartblurPlan._({
    required this.request,
    required this.coreFilter,
    required this.filterGraph,
    required this.exportFilterGraph,
    required this.previewFilterGraph,
    required this.outputPixelFormat,
    required this.exportPixelFormat,
    required this.previewPixelFormat,
    required this.sourceDurationSeconds,
    required this.outputDurationSeconds,
    required this.sourceFrameRate,
    required this.outputFrameRate,
    required this.sourceWidth,
    required this.sourceHeight,
    required this.outputWidth,
    required this.outputHeight,
    required this.lumaRadius,
    required this.lumaStrength,
    required this.lumaThreshold,
    required this.chromaRadius,
    required this.chromaStrength,
    required this.chromaThreshold,
    required this.appliedFilter,
    required this.reportOnly,
    required this.pixelsUnchanged,
    required this.ok,
    required this.errorCode,
    required this.filterNames,
    required this.honesty,
    required this.warnings,
  });

  /// Original planner input.
  final SmartblurRequest request;

  /// `smartblur=lr=…:ls=…:lt=…:cr=…:cs=…:ct=…` core, or empty.
  final String coreFilter;

  /// Graph selected by [request.intent].
  final String filterGraph;

  /// Export graph (locked labeled `smartblur` + `yuv420p`).
  final String exportFilterGraph;

  /// Preview graph (`rgb24`, optional `select`), or empty.
  final String previewFilterGraph;

  /// Pixel format of [filterGraph].
  final String outputPixelFormat;

  /// Delivery pixel format (`yuv420p`).
  final String exportPixelFormat;

  /// Preview pixel format (`rgb24`).
  final String previewPixelFormat;

  /// Source duration in seconds.
  final double sourceDurationSeconds;

  /// Output duration in seconds (always equal to the source).
  final double outputDurationSeconds;

  /// Source frame rate in frames per second.
  final double sourceFrameRate;

  /// Output frame rate (always equal to the source).
  final double outputFrameRate;

  /// Source width in pixels.
  final int sourceWidth;

  /// Source height in pixels.
  final int sourceHeight;

  /// Output width in pixels (always equal to the source).
  final int outputWidth;

  /// Output height in pixels (always equal to the source).
  final int outputHeight;

  /// Echoed `lr` (effective request / preset value).
  final double lumaRadius;

  /// Echoed `ls` (effective request / preset value).
  final double lumaStrength;

  /// Echoed `lt` (effective request / preset value).
  final int lumaThreshold;

  /// Echoed `cr` (effective request / preset value).
  final double chromaRadius;

  /// Echoed `cs` (effective request / preset value).
  final double chromaStrength;

  /// Echoed `ct` (effective request / preset value).
  final int chromaThreshold;

  /// Whether a pixel-changing smartblur graph was emitted.
  final bool appliedFilter;

  /// Whether this plan came from the report-only preset.
  final bool reportOnly;

  /// Whether the rendered pixels are intended to stay unchanged.
  final bool pixelsUnchanged;

  /// Whether the request was accepted (empty report-only is still ok).
  final bool ok;

  /// Structured error when [ok] is false.
  final SmartblurErrorCode? errorCode;

  /// Ordered FFmpeg filter names in the applied graph.
  final List<String> filterNames;

  /// Honesty statement (no forged detection; bare smartblur is not identity).
  final String honesty;

  /// Structured warnings.
  final List<SmartblurWarning> warnings;

  /// Planned output width (same as the source).
  int get width => outputWidth;

  /// Planned output height (same as the source).
  int get height => outputHeight;

  /// Preset id for quick logging.
  String get presetId => request.preset.id;

  /// `outputWidthxoutputHeight` token for logs and Markdown.
  String get outputSizeToken => '${outputWidth}x$outputHeight';

  /// lr / ls / lt / cr / cs / ct summary echoed even when the graph is empty.
  String get declarationSummary =>
      'lr=${formatSmartblurNumber(lumaRadius, 'lumaRadius')}, '
      'ls=${formatSmartblurNumber(lumaStrength, 'lumaStrength')}, '
      'lt=${formatSmartblurInt(lumaThreshold)}, '
      'cr=${formatSmartblurNumber(chromaRadius, 'chromaRadius')}, '
      'cs=${formatSmartblurNumber(chromaStrength, 'chromaStrength')}, '
      'ct=${formatSmartblurInt(chromaThreshold)}';

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
        'appliedFilter': appliedFilter,
        'chromaRadius': chromaRadius,
        'chromaStrength': chromaStrength,
        'chromaThreshold': chromaThreshold,
        'coreFilter': coreFilter,
        'declarationSummary': declarationSummary,
        'errorCode': errorCode?.name,
        'exportFilterGraph': exportFilterGraph,
        'exportPixelFormat': exportPixelFormat,
        'filterGraph': filterGraph,
        'filterNames': filterNames,
        'honesty': honesty,
        'lumaRadius': lumaRadius,
        'lumaStrength': lumaStrength,
        'lumaThreshold': lumaThreshold,
        'ok': ok,
        'outputDurationSeconds': outputDurationSeconds,
        'outputFrameRate': outputFrameRate,
        'outputHeight': outputHeight,
        'outputPixelFormat': outputPixelFormat,
        'outputWidth': outputWidth,
        'pixelsUnchanged': pixelsUnchanged,
        'previewFilterGraph': previewFilterGraph,
        'previewPixelFormat': previewPixelFormat,
        'reportOnly': reportOnly,
        'request': request.toJson(),
        'schemaVersion': smartblurPlanSchemaVersion,
        'sourceDurationSeconds': sourceDurationSeconds,
        'sourceFrameRate': sourceFrameRate,
        'sourceHeight': sourceHeight,
        'sourceWidth': sourceWidth,
        'warnings': [for (final warning in warnings) warning.toJson()],
      };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a plan from JSON.
  factory SmartblurPlan.fromJson(Object? json, [String name = 'plan']) {
    final object = requireObject(json, name);
    final schema = requireInt(
      requireField(object, 'schemaVersion'),
      '$name.schemaVersion',
    );
    if (schema != smartblurPlanSchemaVersion) {
      throw SmartblurException(
        SmartblurErrorCode.invalidField,
        '$name.schemaVersion must be $smartblurPlanSchemaVersion, got $schema',
      );
    }
    final warningJson = requireList(
      requireField(object, 'warnings'),
      '$name.warnings',
    );
    final nameJson = requireList(
      requireField(object, 'filterNames'),
      '$name.filterNames',
    );
    final errorJson = object['errorCode'];
    return SmartblurPlan(
      request: SmartblurRequest.fromJson(
        requireField(object, 'request'),
        '$name.request',
      ),
      coreFilter: requireString(
        requireField(object, 'coreFilter'),
        '$name.coreFilter',
      ),
      filterGraph: requireString(
        requireField(object, 'filterGraph'),
        '$name.filterGraph',
      ),
      exportFilterGraph: requireString(
        requireField(object, 'exportFilterGraph'),
        '$name.exportFilterGraph',
      ),
      previewFilterGraph: requireString(
        requireField(object, 'previewFilterGraph'),
        '$name.previewFilterGraph',
      ),
      outputPixelFormat: requireNonEmptyString(
        requireField(object, 'outputPixelFormat'),
        '$name.outputPixelFormat',
      ),
      exportPixelFormat: requireNonEmptyString(
        requireField(object, 'exportPixelFormat'),
        '$name.exportPixelFormat',
      ),
      previewPixelFormat: requireNonEmptyString(
        requireField(object, 'previewPixelFormat'),
        '$name.previewPixelFormat',
      ),
      sourceDurationSeconds: requireFinite(
        requireField(object, 'sourceDurationSeconds'),
        '$name.sourceDurationSeconds',
      ),
      outputDurationSeconds: requireFinite(
        requireField(object, 'outputDurationSeconds'),
        '$name.outputDurationSeconds',
      ),
      sourceFrameRate: requireFinite(
        requireField(object, 'sourceFrameRate'),
        '$name.sourceFrameRate',
      ),
      outputFrameRate: requireFinite(
        requireField(object, 'outputFrameRate'),
        '$name.outputFrameRate',
      ),
      sourceWidth: requireInt(
        requireField(object, 'sourceWidth'),
        '$name.sourceWidth',
      ),
      sourceHeight: requireInt(
        requireField(object, 'sourceHeight'),
        '$name.sourceHeight',
      ),
      outputWidth: requireInt(
        requireField(object, 'outputWidth'),
        '$name.outputWidth',
      ),
      outputHeight: requireInt(
        requireField(object, 'outputHeight'),
        '$name.outputHeight',
      ),
      lumaRadius: requireFinite(
        requireField(object, 'lumaRadius'),
        '$name.lumaRadius',
      ),
      lumaStrength: requireFinite(
        requireField(object, 'lumaStrength'),
        '$name.lumaStrength',
      ),
      lumaThreshold: requireInt(
        requireField(object, 'lumaThreshold'),
        '$name.lumaThreshold',
      ),
      chromaRadius: requireFinite(
        requireField(object, 'chromaRadius'),
        '$name.chromaRadius',
      ),
      chromaStrength: requireFinite(
        requireField(object, 'chromaStrength'),
        '$name.chromaStrength',
      ),
      chromaThreshold: requireInt(
        requireField(object, 'chromaThreshold'),
        '$name.chromaThreshold',
      ),
      appliedFilter: requireBool(
        requireField(object, 'appliedFilter'),
        '$name.appliedFilter',
      ),
      reportOnly: requireBool(
        requireField(object, 'reportOnly'),
        '$name.reportOnly',
      ),
      pixelsUnchanged: requireBool(
        requireField(object, 'pixelsUnchanged'),
        '$name.pixelsUnchanged',
      ),
      ok: requireBool(requireField(object, 'ok'), '$name.ok'),
      errorCode: errorJson == null
          ? null
          : _errorCodeFromName(
              requireNonEmptyString(errorJson, '$name.errorCode'),
              '$name.errorCode',
            ),
      filterNames: [
        for (var i = 0; i < nameJson.length; i++)
          requireNonEmptyString(nameJson[i], '$name.filterNames[$i]'),
      ],
      honesty: requireNonEmptyString(
        requireField(object, 'honesty'),
        '$name.honesty',
      ),
      warnings: [
        for (var i = 0; i < warningJson.length; i++)
          SmartblurWarning.fromJson(warningJson[i], '$name.warnings[$i]'),
      ],
    );
  }

  /// Human-readable Markdown rundown for workbench / E2E logs.
  String toMarkdown() {
    final buffer = StringBuffer()
      ..writeln('# Keep-edge soft blur plan')
      ..writeln()
      ..writeln(
        '- Preset: `${request.preset.id}` (${request.preset.nameEn} / '
        '${request.preset.nameZh})',
      )
      ..writeln('- Source size: `${request.sizeToken}`')
      ..writeln('- Planned output size: `$outputSizeToken` (same as source)')
      ..writeln(
        '- Source duration: `${sourceDurationSeconds.toStringAsFixed(3)}s` '
        '@ `${sourceFrameRate.toStringAsFixed(3)} fps`',
      )
      ..writeln(
        '- Output duration: `${outputDurationSeconds.toStringAsFixed(3)}s` '
        '@ `${outputFrameRate.toStringAsFixed(3)} fps`',
      )
      ..writeln('- Declaration: `$declarationSummary`')
      ..writeln('- Applied filter: `$appliedFilter`')
      ..writeln('- Report only: `$reportOnly`')
      ..writeln('- Pixels unchanged: `$pixelsUnchanged`')
      ..writeln('- OK: `$ok`')
      ..writeln(
        '- Error code: `${errorCode == null ? '(none)' : errorCode!.name}`',
      )
      ..writeln(
        '- Core filter: `${coreFilter.isEmpty ? '(empty)' : coreFilter}`',
      )
      ..writeln(
        '- Export graph: '
        '`${exportFilterGraph.isEmpty ? '(empty)' : exportFilterGraph}`',
      )
      ..writeln(
        '- Preview graph: '
        '`${previewFilterGraph.isEmpty ? '(empty)' : previewFilterGraph}`',
      )
      ..writeln('- Honesty: $honesty');
    if (warnings.isEmpty) {
      buffer.writeln('- Warnings: none');
    } else {
      buffer.writeln('- Warnings:');
      for (final warning in warnings) {
        buffer.writeln('  - `${warning.code.id}`: ${warning.message}');
      }
    }
    return buffer.toString().trimRight();
  }

  @override
  bool operator ==(Object other) =>
      other is SmartblurPlan &&
      other.request == request &&
      other.coreFilter == coreFilter &&
      other.filterGraph == filterGraph &&
      other.exportFilterGraph == exportFilterGraph &&
      other.previewFilterGraph == previewFilterGraph &&
      other.outputPixelFormat == outputPixelFormat &&
      other.exportPixelFormat == exportPixelFormat &&
      other.previewPixelFormat == previewPixelFormat &&
      other.sourceDurationSeconds == sourceDurationSeconds &&
      other.outputDurationSeconds == outputDurationSeconds &&
      other.sourceFrameRate == sourceFrameRate &&
      other.outputFrameRate == outputFrameRate &&
      other.sourceWidth == sourceWidth &&
      other.sourceHeight == sourceHeight &&
      other.outputWidth == outputWidth &&
      other.outputHeight == outputHeight &&
      other.lumaRadius == lumaRadius &&
      other.lumaStrength == lumaStrength &&
      other.lumaThreshold == lumaThreshold &&
      other.chromaRadius == chromaRadius &&
      other.chromaStrength == chromaStrength &&
      other.chromaThreshold == chromaThreshold &&
      other.appliedFilter == appliedFilter &&
      other.reportOnly == reportOnly &&
      other.pixelsUnchanged == pixelsUnchanged &&
      other.ok == ok &&
      other.errorCode == errorCode &&
      listEquals(other.filterNames, filterNames) &&
      other.honesty == honesty &&
      listEquals(other.warnings, warnings);

  @override
  int get hashCode => Object.hash(
        request,
        coreFilter,
        filterGraph,
        exportFilterGraph,
        previewFilterGraph,
        outputPixelFormat,
        exportPixelFormat,
        previewPixelFormat,
        Object.hash(
          sourceDurationSeconds,
          outputDurationSeconds,
          sourceFrameRate,
          outputFrameRate,
          sourceWidth,
          sourceHeight,
          outputWidth,
          outputHeight,
          lumaRadius,
          lumaStrength,
          lumaThreshold,
        ),
        Object.hash(
          chromaRadius,
          chromaStrength,
          chromaThreshold,
          appliedFilter,
          reportOnly,
          pixelsUnchanged,
          ok,
          errorCode,
          Object.hashAll(filterNames),
          honesty,
          Object.hashAll(warnings),
        ),
      );
}

String _requireToken(String value, String name) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw SmartblurException(
      SmartblurErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  return trimmed;
}

SmartblurErrorCode _errorCodeFromName(String name, String field) {
  for (final code in SmartblurErrorCode.values) {
    if (code.name == name) {
      return code;
    }
  }
  throw SmartblurException(
    SmartblurErrorCode.invalidField,
    '$field "$name" is not a supported smartblur error code',
  );
}

void _requireAppliedGraph(
  String coreFilter,
  String exportFilterGraph,
  String previewFilterGraph, {
  required double lumaRadius,
  required double lumaStrength,
  required int lumaThreshold,
  required double chromaRadius,
  required double chromaStrength,
  required int chromaThreshold,
}) {
  final expectedCore = compileSmartblurCore(
    lumaRadius: lumaRadius,
    lumaStrength: lumaStrength,
    lumaThreshold: lumaThreshold,
    chromaRadius: chromaRadius,
    chromaStrength: chromaStrength,
    chromaThreshold: chromaThreshold,
  );
  if (coreFilter != expectedCore) {
    throw const SmartblurException(
      SmartblurErrorCode.invalidField,
      'applied coreFilter must match compileSmartblurCore',
    );
  }
  if (!coreFilter.startsWith('smartblur=lr=')) {
    throw const SmartblurException(
      SmartblurErrorCode.invalidField,
      'applied coreFilter must start with smartblur=lr=',
    );
  }
  for (final graph in [coreFilter, exportFilterGraph, previewFilterGraph]) {
    if (_containsForbiddenFilter(graph)) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'smartblur graphs must not contain gblur, dblur, boxblur, '
        'hqdn3d, avgblur, enable=, or a bare smartblur',
      );
    }
    if (!graph.contains('lr=') ||
        !graph.contains('ls=') ||
        !graph.contains('lt=') ||
        !graph.contains('cr=') ||
        !graph.contains('cs=') ||
        !graph.contains('ct=')) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'applied graphs must write lr, ls, lt, cr, cs and ct',
      );
    }
  }
  if (!exportFilterGraph.startsWith('[$smartblurInputPad]') ||
      !exportFilterGraph.endsWith('[$smartblurOutputPad]') ||
      !previewFilterGraph.startsWith('[$smartblurInputPad]') ||
      !previewFilterGraph.endsWith('[$smartblurOutputPad]')) {
    throw const SmartblurException(
      SmartblurErrorCode.invalidField,
      'applied labeled graphs must start at [0:v] and end at [vout]',
    );
  }
}

/// Returns true when [graph] contains a forbidden substitute or a bare smartblur.
bool _containsForbiddenFilter(String graph) {
  if (graph.contains('enable=')) {
    return true;
  }
  if (RegExp(r'(^|[,;[\]])smartblur(,|\[|$)').hasMatch(graph)) {
    return true;
  }
  final forbidden = RegExp(
    r'(^|[,;[\]])(gblur|dblur|boxblur|hqdn3d|avgblur)(=|,|\[|$)',
  );
  return forbidden.hasMatch(graph);
}
