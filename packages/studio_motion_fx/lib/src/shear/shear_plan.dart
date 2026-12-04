/// Compiled keep-size shear plan, canonical JSON and Markdown.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'shear_enums.dart';
import 'shear_exceptions.dart';
import 'shear_json.dart';
import 'shear_preset.dart';
import 'shear_request.dart';

/// Schema version written into [ShearPlan] JSON.
const int shearPlanSchemaVersion = 1;

/// Honesty statement attached to every plan: no forged skew
/// detection; empty graph when report-only, the declaration is
/// missing or zero, or a factor / option is illegal.
const String shearHonesty =
    'Deterministic single-stream FFmpeg keep-size shear graph from the '
    'caller-declared shx and shy factors (closed interval [-2, 2]). Locked '
    'option order is shx, shy, fillcolor, interp; fillcolor is written, '
    'never the c alias. The export graphs are '
    '[0:v]shear=shx=0.15:shy=0:fillcolor=black:interp=bilinear,format=yuv420p[vout] '
    'and '
    '[0:v]shear=shx=0:shy=0.10:fillcolor=black:interp=bilinear,format=yuv420p[vout]. '
    'All four keys are always written; a bare shear, enable=, and an omitted '
    'interp are never emitted. Output size, frame rate, frame count and '
    'duration stay equal to the source. This planner does not invent '
    'automatic skew detection, does not read a stabilization rolling-shutter '
    'shear field, does not run FFmpeg, and never emits rotate, perspective, '
    'pad, crop, or setsar as a substitute for keep-size shear. report_only, '
    'a missing complete declaration, and shx=0 with shy=0 emit an empty '
    'graph so a zero-factor shear (which is bit-identical to a bare shear '
    'on this host, but is not identity) cannot masquerade as report_only '
    'or as an applied shear with unchanged pixels. An out-of-range factor '
    'or an illegal interp / fillcolor also yields an empty graph '
    '(invalidShearSpec) instead of clamping.';

/// A single structured warning attached to a plan.
final class ShearWarning {
  /// Creates a warning with a stable [code] and human-readable [message].
  factory ShearWarning({
    required ShearWarningCode code,
    required String message,
  }) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'message must be a non-empty string',
      );
    }
    return ShearWarning._(code: code, message: trimmed);
  }

  const ShearWarning._({required this.code, required this.message});

  /// Machine-readable reason.
  final ShearWarningCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {'code': code.id, 'message': message};

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a warning from JSON.
  factory ShearWarning.fromJson(Object? json, [String name = 'warning']) {
    final object = requireObject(json, name);
    return ShearWarning(
      code: ShearWarningCode.fromId(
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
      other is ShearWarning && other.code == code && other.message == message;

  @override
  int get hashCode => Object.hash(code, message);
}

/// Compiled, deterministic keep-size shear plan.
final class ShearPlan {
  /// Creates a plan after validating graphs, size and rates.
  factory ShearPlan({
    required ShearRequest request,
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
    required double shx,
    required double shy,
    required String fillColor,
    required String interpolationToken,
    required ShearInterpolation? interpolation,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required bool ok,
    required ShearErrorCode? errorCode,
    required List<String> filterNames,
    required String honesty,
    required List<ShearWarning> warnings,
  }) {
    final exportFmt = _requireToken(exportPixelFormat, 'exportPixelFormat');
    final previewFmt = _requireToken(previewPixelFormat, 'previewPixelFormat');
    final outputFmt = _requireToken(outputPixelFormat, 'outputPixelFormat');
    final honestyText = _requireToken(honesty, 'honesty');
    final fill = fillColor; // may be illegal; echoed even on empty graphs
    final interpToken = interpolationToken;
    final finiteShx = canonicalDouble(shx, 'shx');
    final finiteShy = canonicalDouble(shy, 'shy');
    final srcW = requireIntRange(
      sourceWidth,
      'sourceWidth',
      shearMinDimension,
      shearMaxDimension,
    );
    final srcH = requireIntRange(
      sourceHeight,
      'sourceHeight',
      shearMinDimension,
      shearMaxDimension,
    );
    final outW = requireIntRange(
      outputWidth,
      'outputWidth',
      shearMinDimension,
      shearMaxDimension,
    );
    final outH = requireIntRange(
      outputHeight,
      'outputHeight',
      shearMinDimension,
      shearMaxDimension,
    );
    if (srcW.isOdd || srcH.isOdd || outW.isOdd || outH.isOdd) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'source and output width and height must be even',
      );
    }
    if (sourceWidth != request.width || sourceHeight != request.height) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'sourceWidth and sourceHeight must match the request',
      );
    }
    if (outputWidth != request.width || outputHeight != request.height) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'output width and height must stay equal to the source',
      );
    }
    if (reportOnly && appliedFilter) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'reportOnly plans must not apply a filter',
      );
    }
    if (appliedFilter == pixelsUnchanged) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'appliedFilter and pixelsUnchanged must disagree',
      );
    }
    if (!appliedFilter &&
        (coreFilter.isNotEmpty ||
            filterNames.isNotEmpty ||
            exportFilterGraph.isNotEmpty ||
            previewFilterGraph.isNotEmpty)) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'non-applied plans must emit empty filter graphs',
      );
    }
    if (!ok && errorCode == null) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'failed plans must carry an errorCode',
      );
    }
    if (ok && errorCode != null) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'successful plans must not carry an errorCode',
      );
    }
    if (appliedFilter) {
      if (finiteShx == 0.0 && finiteShy == 0.0) {
        throw const ShearException(
          ShearErrorCode.invalidField,
          'applied plans must not emit a zero-factor shear graph; '
          'zero-factor shear is not identity',
        );
      }
      if (finiteShx < shearFactorMin ||
          finiteShx > shearFactorMax ||
          finiteShy < shearFactorMin ||
          finiteShy > shearFactorMax) {
        throw const ShearException(
          ShearErrorCode.invalidField,
          'applied plans must use shx and shy in [-2, 2]',
        );
      }
      if (interpolation == null || !isLegalShearFillColor(fill)) {
        throw const ShearException(
          ShearErrorCode.invalidField,
          'applied plans must use a legal fillcolor and interp',
        );
      }
      _requireAppliedGraph(
        coreFilter,
        exportFilterGraph,
        previewFilterGraph,
        shx: finiteShx,
        shy: finiteShy,
        fillColor: fill,
        interpolation: interpolation,
      );
    }
    final duration = requireRange(
      sourceDurationSeconds,
      'sourceDurationSeconds',
      shearMinDurationSeconds,
      shearMaxDurationSeconds,
    );
    final outDuration = requireRange(
      outputDurationSeconds,
      'outputDurationSeconds',
      shearMinDurationSeconds,
      shearMaxDurationSeconds,
    );
    if (duration != request.durationSeconds) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'sourceDurationSeconds must match the request',
      );
    }
    if (outDuration != request.durationSeconds) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'outputDurationSeconds must stay equal to the source',
      );
    }
    final srcRate = requireRange(
      sourceFrameRate,
      'sourceFrameRate',
      shearMinFrameRate,
      shearMaxFrameRate,
    );
    final outRate = requireRange(
      outputFrameRate,
      'outputFrameRate',
      shearMinFrameRate,
      shearMaxFrameRate,
    );
    if (srcRate != request.frameRate) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'sourceFrameRate must match the request',
      );
    }
    if (outRate != request.frameRate) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'outputFrameRate must stay equal to the source',
      );
    }
    return ShearPlan._(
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
      shx: finiteShx,
      shy: finiteShy,
      fillColor: fill,
      interpolationToken: interpToken,
      interpolation: interpolation,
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

  const ShearPlan._({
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
    required this.shx,
    required this.shy,
    required this.fillColor,
    required this.interpolationToken,
    required this.interpolation,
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
  final ShearRequest request;

  /// `shear=shx=…:shy=…:fillcolor=…:interp=…` core, or empty.
  final String coreFilter;

  /// Graph selected by [request.intent].
  final String filterGraph;

  /// Export graph (locked labeled `shear` + `yuv420p`).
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

  /// Echoed `shx` (effective request / preset value).
  final double shx;

  /// Echoed `shy` (effective request / preset value).
  final double shy;

  /// Echoed `fillcolor` (may be illegal on an empty graph).
  final String fillColor;

  /// Echoed raw `interp` token (may be illegal on an empty graph).
  final String interpolationToken;

  /// Parsed interpolation, or `null` when the token is illegal.
  final ShearInterpolation? interpolation;

  /// Whether a pixel-changing shear graph was emitted.
  final bool appliedFilter;

  /// Whether this plan came from the report-only preset.
  final bool reportOnly;

  /// Whether the rendered pixels are intended to stay unchanged.
  final bool pixelsUnchanged;

  /// Whether the request was accepted (empty report-only is still ok).
  final bool ok;

  /// Structured error when [ok] is false.
  final ShearErrorCode? errorCode;

  /// Ordered FFmpeg filter names in the applied graph.
  final List<String> filterNames;

  /// Honesty statement (no forged skew detection; zero-factor is not identity).
  final String honesty;

  /// Structured warnings.
  final List<ShearWarning> warnings;

  /// Planned output width (same as the source).
  int get width => outputWidth;

  /// Planned output height (same as the source).
  int get height => outputHeight;

  /// Preset id for quick logging.
  String get presetId => request.preset.id;

  /// `outputWidthxoutputHeight` token for logs and Markdown.
  String get outputSizeToken => '${outputWidth}x$outputHeight';

  /// Factor / fill / interpolation summary echoed even when the graph is empty.
  String get declarationSummary =>
      'shx=${formatShearFactor(shx)}, shy=${formatShearFactor(shy)}, '
      'fillcolor=$fillColor, interp=$interpolationToken, '
      'size=$outputSizeToken';

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'appliedFilter': appliedFilter,
    'coreFilter': coreFilter,
    'declarationSummary': declarationSummary,
    'errorCode': errorCode?.name,
    'exportFilterGraph': exportFilterGraph,
    'exportPixelFormat': exportPixelFormat,
    'fillColor': fillColor,
    'filterGraph': filterGraph,
    'filterNames': filterNames,
    'honesty': honesty,
    'interpolation': interpolationToken,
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
    'schemaVersion': shearPlanSchemaVersion,
    'shx': shx,
    'shy': shy,
    'sourceDurationSeconds': sourceDurationSeconds,
    'sourceFrameRate': sourceFrameRate,
    'sourceHeight': sourceHeight,
    'sourceWidth': sourceWidth,
    'warnings': [for (final warning in warnings) warning.toJson()],
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a plan from JSON.
  factory ShearPlan.fromJson(Object? json, [String name = 'plan']) {
    final object = requireObject(json, name);
    final schema = requireInt(
      requireField(object, 'schemaVersion'),
      '$name.schemaVersion',
    );
    if (schema != shearPlanSchemaVersion) {
      throw ShearException(
        ShearErrorCode.invalidField,
        '$name.schemaVersion must be $shearPlanSchemaVersion, got $schema',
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
    final interpToken = requireString(
      requireField(object, 'interpolation'),
      '$name.interpolation',
    );
    return ShearPlan(
      request: ShearRequest.fromJson(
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
      shx: requireFinite(requireField(object, 'shx'), '$name.shx'),
      shy: requireFinite(requireField(object, 'shy'), '$name.shy'),
      fillColor: requireString(
        requireField(object, 'fillColor'),
        '$name.fillColor',
      ),
      interpolationToken: interpToken,
      interpolation: ShearInterpolation.tryFromId(interpToken),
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
          ShearWarning.fromJson(warningJson[i], '$name.warnings[$i]'),
      ],
    );
  }

  /// Human-readable Markdown rundown for workbench / E2E logs.
  String toMarkdown() {
    final buffer = StringBuffer()
      ..writeln('# Keep-size shear plan')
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
      other is ShearPlan &&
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
      other.shx == shx &&
      other.shy == shy &&
      other.fillColor == fillColor &&
      other.interpolationToken == interpolationToken &&
      other.interpolation == interpolation &&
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
      shx,
      shy,
      fillColor,
      interpolationToken,
      interpolation,
    ),
    Object.hash(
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
    throw ShearException(
      ShearErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  return trimmed;
}

ShearErrorCode _errorCodeFromName(String name, String field) {
  for (final code in ShearErrorCode.values) {
    if (code.name == name) {
      return code;
    }
  }
  throw ShearException(
    ShearErrorCode.invalidField,
    '$field "$name" is not a supported shear error code',
  );
}

void _requireAppliedGraph(
  String coreFilter,
  String exportFilterGraph,
  String previewFilterGraph, {
  required double shx,
  required double shy,
  required String fillColor,
  required ShearInterpolation interpolation,
}) {
  final expectedCore = compileShearCore(
    shx: shx,
    shy: shy,
    fillColor: fillColor,
    interpolation: interpolation,
  );
  if (coreFilter != expectedCore) {
    throw const ShearException(
      ShearErrorCode.invalidField,
      'applied coreFilter must be the locked four-key shear expression',
    );
  }
  if (!coreFilter.startsWith('shear=shx=')) {
    throw const ShearException(
      ShearErrorCode.invalidField,
      'applied coreFilter must start with shear=shx=',
    );
  }
  for (final graph in [coreFilter, exportFilterGraph, previewFilterGraph]) {
    if (_containsForbiddenFilter(graph)) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'shear graphs must not contain rotate, perspective, pad, crop, '
        'setsar, enable=, a bare shear, or the c= alias',
      );
    }
    if (!graph.contains('shx=') ||
        !graph.contains('shy=') ||
        !graph.contains('fillcolor=') ||
        !graph.contains('interp=')) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'applied graphs must write shx, shy, fillcolor and interp',
      );
    }
  }
  if (!exportFilterGraph.startsWith('[$shearInputPad]') ||
      !exportFilterGraph.endsWith('[$shearOutputPad]') ||
      !previewFilterGraph.startsWith('[$shearInputPad]') ||
      !previewFilterGraph.endsWith('[$shearOutputPad]')) {
    throw const ShearException(
      ShearErrorCode.invalidField,
      'applied labeled graphs must start at [0:v] and end at [vout]',
    );
  }
}

/// Returns true when [graph] contains a forbidden substitute or alias.
bool _containsForbiddenFilter(String graph) {
  if (graph.contains('enable=')) {
    return true;
  }
  if (RegExp(r'(^|[,:])c=').hasMatch(graph)) {
    return true;
  }
  if (RegExp(r'(^|[,;[\]])shear(,|\[|$)').hasMatch(graph)) {
    return true;
  }
  final forbidden = RegExp(
    r'(^|[,;[\]])(rotate|perspective|pad|crop|setsar)(=|,|\[|$)',
  );
  return forbidden.hasMatch(graph);
}
