/// Compiled keystone-perspective plan, canonical JSON and Markdown.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'keystone_perspective_enums.dart';
import 'keystone_perspective_exceptions.dart';
import 'keystone_perspective_json.dart';
import 'keystone_perspective_request.dart';

/// Schema version written into [KeystonePerspectivePlan] JSON.
const int keystonePerspectivePlanSchemaVersion = 1;

/// Honesty statement attached to every plan: no forged corner
/// detection; empty graph when report-only, the corners are missing,
/// or the quad is illegal.
const String keystonePerspectiveHonesty =
    'Deterministic single-stream FFmpeg perspective keystone graph '
    'from the caller-supplied four source corners (or a documented '
    'inset preset). Locked options are sense=source and eval=init; '
    'interpolation is linear unless the caller asks for cubic. '
    'Corner tokens are decimal numeric literals; this planner never '
    'emits W, H, W-1 or H-1 expressions. The output-frame corners '
    'correspond to (0,0), (width,0), (0,height), (width,height) '
    'using the source width and height literals, not width-1 or '
    'height-1. Output size, duration and frame rate stay equal to '
    'the source. This planner does not invent corner detection, '
    'does not read EXIF, gravity or gyroscope metadata, does not '
    'run FFmpeg, and never emits rotate, transpose, pad, crop, '
    'lenscorrection, or titles perspectiveDepth, as a substitute '
    'for a keystone perspective. report_only and a missing or '
    'incomplete four-corner specification emit an empty graph so a '
    'silent identity perspective cannot masquerade as a completed '
    'keystone correction.';

/// A single structured warning attached to a plan.
final class KeystonePerspectiveWarning {
  /// Creates a warning with a stable [code] and human-readable [message].
  factory KeystonePerspectiveWarning({
    required KeystonePerspectiveWarningCode code,
    required String message,
  }) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw const KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'message must be a non-empty string',
      );
    }
    return KeystonePerspectiveWarning._(code: code, message: trimmed);
  }

  const KeystonePerspectiveWarning._({
    required this.code,
    required this.message,
  });

  /// Machine-readable reason.
  final KeystonePerspectiveWarningCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {'code': code.id, 'message': message};

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a warning from JSON.
  factory KeystonePerspectiveWarning.fromJson(
    Object? json, [
    String name = 'warning',
  ]) {
    final object = requireObject(json, name);
    return KeystonePerspectiveWarning(
      code: KeystonePerspectiveWarningCode.fromId(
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
      other is KeystonePerspectiveWarning &&
      other.code == code &&
      other.message == message;

  @override
  int get hashCode => Object.hash(code, message);
}

/// Compiled, deterministic keystone-perspective plan.
final class KeystonePerspectivePlan {
  /// Creates a plan after validating graphs, size and corners.
  factory KeystonePerspectivePlan({
    required KeystonePerspectiveRequest request,
    required String coreFilter,
    required String filterGraph,
    required String exportFilterGraph,
    required String previewFilterGraph,
    required String outputPixelFormat,
    required String exportPixelFormat,
    required String previewPixelFormat,
    required double sourceDurationSeconds,
    required double outputDurationSeconds,
    required int sourceWidth,
    required int sourceHeight,
    required int outputWidth,
    required int outputHeight,
    required KeystoneQuad? requestedCorners,
    required KeystoneQuad appliedCorners,
    required KeystonePerspectiveInterpolation interpolation,
    required String sense,
    required String eval,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required bool ok,
    required KeystonePerspectiveErrorCode? errorCode,
    required List<String> filterNames,
    required String honesty,
    required List<KeystonePerspectiveWarning> warnings,
  }) {
    final exportFmt = _requireToken(exportPixelFormat, 'exportPixelFormat');
    final previewFmt = _requireToken(previewPixelFormat, 'previewPixelFormat');
    final outputFmt = _requireToken(outputPixelFormat, 'outputPixelFormat');
    final honestyText = _requireToken(honesty, 'honesty');
    final senseToken = _requireToken(sense, 'sense');
    final evalToken = _requireToken(eval, 'eval');
    if (senseToken != keystonePerspectiveSense) {
      throw KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'sense must be $keystonePerspectiveSense, got $senseToken',
      );
    }
    if (evalToken != keystonePerspectiveEval) {
      throw KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'eval must be $keystonePerspectiveEval, got $evalToken',
      );
    }
    final srcW = requireIntRange(
      sourceWidth,
      'sourceWidth',
      keystonePerspectiveMinDimension,
      keystonePerspectiveMaxDimension,
    );
    final srcH = requireIntRange(
      sourceHeight,
      'sourceHeight',
      keystonePerspectiveMinDimension,
      keystonePerspectiveMaxDimension,
    );
    final outW = requireIntRange(
      outputWidth,
      'outputWidth',
      keystonePerspectiveMinDimension,
      keystonePerspectiveMaxDimension,
    );
    final outH = requireIntRange(
      outputHeight,
      'outputHeight',
      keystonePerspectiveMinDimension,
      keystonePerspectiveMaxDimension,
    );
    if (srcW.isOdd || srcH.isOdd || outW.isOdd || outH.isOdd) {
      throw const KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'source and output width and height must be even',
      );
    }
    if (sourceWidth != request.width || sourceHeight != request.height) {
      throw const KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'sourceWidth and sourceHeight must match the request',
      );
    }
    if (outputWidth != request.width || outputHeight != request.height) {
      throw const KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'output width and height must stay equal to the source',
      );
    }
    if (reportOnly && appliedFilter) {
      throw const KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'reportOnly plans must not apply a filter',
      );
    }
    if (appliedFilter == pixelsUnchanged) {
      throw const KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'appliedFilter and pixelsUnchanged must disagree',
      );
    }
    if (!appliedFilter &&
        (coreFilter.isNotEmpty ||
            filterNames.isNotEmpty ||
            exportFilterGraph.isNotEmpty ||
            previewFilterGraph.isNotEmpty)) {
      throw const KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'non-applied plans must emit empty filter graphs',
      );
    }
    if (!ok && errorCode == null) {
      throw const KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'failed plans must carry an errorCode',
      );
    }
    if (ok && errorCode != null) {
      throw const KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'successful plans must not carry an errorCode',
      );
    }
    if (appliedFilter) {
      if (!coreFilter.startsWith('perspective=')) {
        throw const KeystonePerspectiveException(
          KeystonePerspectiveErrorCode.invalidField,
          'applied coreFilter must start with perspective=',
        );
      }
      if (_containsForbiddenExpression(coreFilter) ||
          _containsForbiddenExpression(exportFilterGraph) ||
          _containsForbiddenExpression(previewFilterGraph)) {
        throw const KeystonePerspectiveException(
          KeystonePerspectiveErrorCode.invalidField,
          'perspective graphs must use decimal literals, never W, H, '
          'W-1 or H-1 expressions',
        );
      }
    }
    final duration = requireRange(
      sourceDurationSeconds,
      'sourceDurationSeconds',
      keystonePerspectiveMinDurationSeconds,
      keystonePerspectiveMaxDurationSeconds,
    );
    final outDuration = requireRange(
      outputDurationSeconds,
      'outputDurationSeconds',
      keystonePerspectiveMinDurationSeconds,
      keystonePerspectiveMaxDurationSeconds,
    );
    if (duration != request.durationSeconds) {
      throw const KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'sourceDurationSeconds must match the request',
      );
    }
    if (outDuration != request.durationSeconds) {
      throw const KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'outputDurationSeconds must stay equal to the source',
      );
    }
    return KeystonePerspectivePlan._(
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
      sourceWidth: srcW,
      sourceHeight: srcH,
      outputWidth: outW,
      outputHeight: outH,
      requestedCorners: requestedCorners,
      appliedCorners: appliedCorners,
      interpolation: interpolation,
      sense: senseToken,
      eval: evalToken,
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

  const KeystonePerspectivePlan._({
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
    required this.sourceWidth,
    required this.sourceHeight,
    required this.outputWidth,
    required this.outputHeight,
    required this.requestedCorners,
    required this.appliedCorners,
    required this.interpolation,
    required this.sense,
    required this.eval,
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
  final KeystonePerspectiveRequest request;

  /// Single-stream `perspective=…` expression, or empty.
  final String coreFilter;

  /// Graph selected by [request.intent].
  final String filterGraph;

  /// Export graph (`perspective,format=yuv420p`), or empty.
  final String exportFilterGraph;

  /// Preview graph (`perspective,format=rgb24` plus optional `select`).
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

  /// Source width in pixels.
  final int sourceWidth;

  /// Source height in pixels.
  final int sourceHeight;

  /// Output width in pixels (always equal to the source).
  final int outputWidth;

  /// Output height in pixels (always equal to the source).
  final int outputHeight;

  /// Corners the planner tried to apply; null when the spec was missing.
  final KeystoneQuad? requestedCorners;

  /// Corners echoed on the plan (applied, or identity when missing).
  final KeystoneQuad appliedCorners;

  /// Locked interpolation used in the graph (or echoed when empty).
  final KeystonePerspectiveInterpolation interpolation;

  /// Locked FFmpeg `sense=` token (`source`).
  final String sense;

  /// Locked FFmpeg `eval=` token (`init`).
  final String eval;

  /// Whether a pixel-changing `perspective` graph was emitted.
  final bool appliedFilter;

  /// Whether this plan came from the report-only preset.
  final bool reportOnly;

  /// Whether the rendered pixels are intended to stay unchanged.
  final bool pixelsUnchanged;

  /// Whether the request was accepted (empty report-only is still ok).
  final bool ok;

  /// Structured error when [ok] is false.
  final KeystonePerspectiveErrorCode? errorCode;

  /// Ordered FFmpeg filter names in the applied graph.
  final List<String> filterNames;

  /// Honesty statement (no forged corner / EXIF detection).
  final String honesty;

  /// Structured warnings.
  final List<KeystonePerspectiveWarning> warnings;

  /// Planned output width (same as the source).
  int get width => outputWidth;

  /// Planned output height (same as the source).
  int get height => outputHeight;

  /// Preset id for quick logging.
  String get presetId => request.preset.id;

  /// `outputWidthxoutputHeight` token for logs and Markdown.
  String get outputSizeToken => '${outputWidth}x$outputHeight';

  /// Corner / interpolation summary echoed even when the graph is empty.
  String get cornerSummary =>
      '${keystonePerspectiveCornerSummary(appliedCorners)}, '
      'interpolation=${interpolation.id}, '
      'sense=$sense, eval=$eval, planned $outputSizeToken';

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'appliedCorners': appliedCorners.toJson(),
    'appliedFilter': appliedFilter,
    'coreFilter': coreFilter,
    'cornerSummary': cornerSummary,
    'errorCode': errorCode?.name,
    'eval': eval,
    'exportFilterGraph': exportFilterGraph,
    'exportPixelFormat': exportPixelFormat,
    'filterGraph': filterGraph,
    'filterNames': filterNames,
    'honesty': honesty,
    'interpolation': interpolation.id,
    'ok': ok,
    'outputDurationSeconds': outputDurationSeconds,
    'outputHeight': outputHeight,
    'outputPixelFormat': outputPixelFormat,
    'outputWidth': outputWidth,
    'pixelsUnchanged': pixelsUnchanged,
    'previewFilterGraph': previewFilterGraph,
    'previewPixelFormat': previewPixelFormat,
    'reportOnly': reportOnly,
    'request': request.toJson(),
    'requestedCorners': requestedCorners?.toJson(),
    'schemaVersion': keystonePerspectivePlanSchemaVersion,
    'sense': sense,
    'sourceDurationSeconds': sourceDurationSeconds,
    'sourceHeight': sourceHeight,
    'sourceWidth': sourceWidth,
    'warnings': [for (final warning in warnings) warning.toJson()],
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a plan from JSON.
  factory KeystonePerspectivePlan.fromJson(
    Object? json, [
    String name = 'plan',
  ]) {
    final object = requireObject(json, name);
    final schema = requireInt(
      requireField(object, 'schemaVersion'),
      '$name.schemaVersion',
    );
    if (schema != keystonePerspectivePlanSchemaVersion) {
      throw KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        '$name.schemaVersion must be $keystonePerspectivePlanSchemaVersion, '
        'got $schema',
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
    final requestedJson = object['requestedCorners'];
    return KeystonePerspectivePlan(
      request: KeystonePerspectiveRequest.fromJson(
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
      requestedCorners: requestedJson == null
          ? null
          : KeystoneQuad.fromJson(requestedJson, '$name.requestedCorners'),
      appliedCorners: KeystoneQuad.fromJson(
        requireField(object, 'appliedCorners'),
        '$name.appliedCorners',
      ),
      interpolation: KeystonePerspectiveInterpolation.fromId(
        requireNonEmptyString(
          requireField(object, 'interpolation'),
          '$name.interpolation',
        ),
        '$name.interpolation',
      ),
      sense: requireNonEmptyString(
        requireField(object, 'sense'),
        '$name.sense',
      ),
      eval: requireNonEmptyString(requireField(object, 'eval'), '$name.eval'),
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
          KeystonePerspectiveWarning.fromJson(
            warningJson[i],
            '$name.warnings[$i]',
          ),
      ],
    );
  }

  /// Human-readable Markdown rundown for workbench / E2E logs.
  String toMarkdown() {
    final buffer = StringBuffer()
      ..writeln('# Keystone-perspective plan')
      ..writeln()
      ..writeln(
        '- Preset: `${request.preset.id}` (${request.preset.nameEn} / '
        '${request.preset.nameZh})',
      )
      ..writeln('- Source size: `${request.sizeToken}`')
      ..writeln('- Planned output size: `$outputSizeToken` (same as source)')
      ..writeln(
        '- Source duration: `${sourceDurationSeconds.toStringAsFixed(3)}s` '
        '@ `${request.frameRate.toStringAsFixed(3)} fps`',
      )
      ..writeln(
        '- Output duration: `${outputDurationSeconds.toStringAsFixed(3)}s`',
      )
      ..writeln('- Corners: `$cornerSummary`')
      ..writeln('- Sense: `$sense` (caller corners land on output corners)')
      ..writeln('- Eval: `$eval`')
      ..writeln('- Interpolation: `${interpolation.id}`')
      ..writeln('- Applied filter: `$appliedFilter`')
      ..writeln('- Report only: `$reportOnly`')
      ..writeln('- Pixels unchanged: `$pixelsUnchanged`')
      ..writeln('- OK: `$ok`')
      ..writeln(
        '- Error code: '
        '`${errorCode == null ? '(none)' : errorCode!.name}`',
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
      other is KeystonePerspectivePlan &&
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
      other.sourceWidth == sourceWidth &&
      other.sourceHeight == sourceHeight &&
      other.outputWidth == outputWidth &&
      other.outputHeight == outputHeight &&
      other.requestedCorners == requestedCorners &&
      other.appliedCorners == appliedCorners &&
      other.interpolation == interpolation &&
      other.sense == sense &&
      other.eval == eval &&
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
      sourceWidth,
      sourceHeight,
      outputWidth,
      outputHeight,
      requestedCorners,
      appliedCorners,
    ),
    Object.hash(
      interpolation,
      sense,
      eval,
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
    throw KeystonePerspectiveException(
      KeystonePerspectiveErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  return trimmed;
}

KeystonePerspectiveErrorCode _errorCodeFromName(String name, String field) {
  for (final value in KeystonePerspectiveErrorCode.values) {
    if (value.name == name) {
      return value;
    }
  }
  throw KeystonePerspectiveException(
    KeystonePerspectiveErrorCode.invalidField,
    '$field "$name" is not a supported keystone-perspective error',
  );
}

bool _containsForbiddenExpression(String graph) {
  if (graph.contains('W-1') || graph.contains('H-1')) {
    return true;
  }
  return RegExp(r'(=|:)[WH](?=:|,|$)').hasMatch(graph);
}
