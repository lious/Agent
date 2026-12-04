/// Compiled inverse-telecine plan, canonical JSON and Markdown.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'inverse_telecine_enums.dart';
import 'inverse_telecine_exceptions.dart';
import 'inverse_telecine_json.dart';
import 'inverse_telecine_preset.dart';
import 'inverse_telecine_request.dart';

/// Schema version written into [InverseTelecinePlan] JSON.
const int inverseTelecinePlanSchemaVersion = 1;

/// Honesty statement attached to every plan: no forged field-order
/// or telecine detection; empty graph when report-only, the
/// declaration is missing, or the field-order token is illegal.
const String inverseTelecineHonesty =
    'Deterministic single-stream FFmpeg fieldmatch+decimate 2:3 inverse '
    'telecine graph from the caller-declared field order (tff or bff) '
    'and a 2:3 telecine preset or equivalent flag. Locked options are '
    'fieldmatch order (always explicit tff or bff, never auto or omitted), '
    'fieldmatch mode=pc, and decimate cycle=5. The export graph is '
    '[0:v]fieldmatch=order=tff:mode=pc,decimate=cycle=5,format=yuv420p[vout] '
    'or the same graph with order=bff. Output size stays equal to the '
    'source; duration stays equal to the source; applied graphs drop one '
    'frame in every five so a 30 fps telecine plate becomes 24 fps. This '
    'planner does not invent field-order or telecine detection, does not '
    'read a container field_order, does not run FFmpeg, and never emits '
    'detelecine, bwdif, yadif, fps, setpts, minterpolate, or enable= as a '
    'substitute for inverse telecine. report_only and a missing complete '
    'declaration emit an empty graph so a silent fieldmatch with the '
    'default order=auto cannot masquerade as a completed inverse telecine. '
    'An illegal field-order token also yields an empty graph '
    '(invalidIvtcSpec) instead of guessing parity.';

/// A single structured warning attached to a plan.
final class InverseTelecineWarning {
  /// Creates a warning with a stable [code] and human-readable [message].
  factory InverseTelecineWarning({
    required InverseTelecineWarningCode code,
    required String message,
  }) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'message must be a non-empty string',
      );
    }
    return InverseTelecineWarning._(code: code, message: trimmed);
  }

  const InverseTelecineWarning._({required this.code, required this.message});

  /// Machine-readable reason.
  final InverseTelecineWarningCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {'code': code.id, 'message': message};

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a warning from JSON.
  factory InverseTelecineWarning.fromJson(
    Object? json, [
    String name = 'warning',
  ]) {
    final object = requireObject(json, name);
    return InverseTelecineWarning(
      code: InverseTelecineWarningCode.fromId(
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
      other is InverseTelecineWarning &&
      other.code == code &&
      other.message == message;

  @override
  int get hashCode => Object.hash(code, message);
}

/// Compiled, deterministic inverse-telecine plan.
final class InverseTelecinePlan {
  /// Creates a plan after validating graphs, size and rates.
  factory InverseTelecinePlan({
    required InverseTelecineRequest request,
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
    required InverseTelecineFieldOrder? fieldOrder,
    required InverseTelecineMatchMode matchMode,
    required int cycle,
    required String pattern,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required bool ok,
    required InverseTelecineErrorCode? errorCode,
    required List<String> filterNames,
    required String honesty,
    required List<InverseTelecineWarning> warnings,
  }) {
    final exportFmt = _requireToken(exportPixelFormat, 'exportPixelFormat');
    final previewFmt = _requireToken(previewPixelFormat, 'previewPixelFormat');
    final outputFmt = _requireToken(outputPixelFormat, 'outputPixelFormat');
    final honestyText = _requireToken(honesty, 'honesty');
    final patternToken = _requireToken(pattern, 'pattern');
    if (patternToken != inverseTelecinePattern) {
      throw InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'pattern must be $inverseTelecinePattern, got $patternToken',
      );
    }
    if (matchMode != inverseTelecineLockedMode) {
      throw InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'matchMode must be ${inverseTelecineLockedMode.id}, got ${matchMode.id}',
      );
    }
    if (cycle != inverseTelecineCycle) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'cycle must be $inverseTelecineCycle',
      );
    }
    final srcW = requireIntRange(
      sourceWidth,
      'sourceWidth',
      inverseTelecineMinDimension,
      inverseTelecineMaxDimension,
    );
    final srcH = requireIntRange(
      sourceHeight,
      'sourceHeight',
      inverseTelecineMinDimension,
      inverseTelecineMaxDimension,
    );
    final outW = requireIntRange(
      outputWidth,
      'outputWidth',
      inverseTelecineMinDimension,
      inverseTelecineMaxDimension,
    );
    final outH = requireIntRange(
      outputHeight,
      'outputHeight',
      inverseTelecineMinDimension,
      inverseTelecineMaxDimension,
    );
    if (srcW.isOdd || srcH.isOdd || outW.isOdd || outH.isOdd) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'source and output width and height must be even',
      );
    }
    if (sourceWidth != request.width || sourceHeight != request.height) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'sourceWidth and sourceHeight must match the request',
      );
    }
    if (outputWidth != request.width || outputHeight != request.height) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'output width and height must stay equal to the source',
      );
    }
    if (reportOnly && appliedFilter) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'reportOnly plans must not apply a filter',
      );
    }
    if (appliedFilter == pixelsUnchanged) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'appliedFilter and pixelsUnchanged must disagree',
      );
    }
    if (!appliedFilter &&
        (coreFilter.isNotEmpty ||
            filterNames.isNotEmpty ||
            exportFilterGraph.isNotEmpty ||
            previewFilterGraph.isNotEmpty)) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'non-applied plans must emit empty filter graphs',
      );
    }
    if (!ok && errorCode == null) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'failed plans must carry an errorCode',
      );
    }
    if (ok && errorCode != null) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'successful plans must not carry an errorCode',
      );
    }
    if (appliedFilter) {
      _requireAppliedGraph(coreFilter, exportFilterGraph, previewFilterGraph);
    }
    final duration = requireRange(
      sourceDurationSeconds,
      'sourceDurationSeconds',
      inverseTelecineMinDurationSeconds,
      inverseTelecineMaxDurationSeconds,
    );
    final outDuration = requireRange(
      outputDurationSeconds,
      'outputDurationSeconds',
      inverseTelecineMinDurationSeconds,
      inverseTelecineMaxDurationSeconds,
    );
    if (duration != request.durationSeconds) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'sourceDurationSeconds must match the request',
      );
    }
    if (outDuration != request.durationSeconds) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'outputDurationSeconds must stay equal to the source',
      );
    }
    final srcRate = requireRange(
      sourceFrameRate,
      'sourceFrameRate',
      inverseTelecineMinFrameRate,
      inverseTelecineMaxFrameRate,
    );
    final outRate = requireRange(
      outputFrameRate,
      'outputFrameRate',
      inverseTelecineMinFrameRate,
      inverseTelecineMaxFrameRate,
    );
    if (srcRate != request.frameRate) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'sourceFrameRate must match the request',
      );
    }
    if (appliedFilter) {
      final expected = inverseTelecineOutputFrameRate(request.frameRate);
      if (outRate != expected) {
        throw const InverseTelecineException(
          InverseTelecineErrorCode.invalidField,
          'applied outputFrameRate must be 4/5 of the source frame rate',
        );
      }
    } else if (outRate != request.frameRate) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'empty plans must keep the source frame rate',
      );
    }
    return InverseTelecinePlan._(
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
      fieldOrder: fieldOrder,
      matchMode: matchMode,
      cycle: cycle,
      pattern: patternToken,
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

  const InverseTelecinePlan._({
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
    required this.fieldOrder,
    required this.matchMode,
    required this.cycle,
    required this.pattern,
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
  final InverseTelecineRequest request;

  /// `fieldmatch=…,decimate=…` core, or empty.
  final String coreFilter;

  /// Graph selected by [request.intent].
  final String filterGraph;

  /// Export graph (locked labeled `fieldmatch` + `decimate` + `yuv420p`).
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

  /// Output frame rate. `4/5` of the source when applied; otherwise
  /// equal to the source.
  final double outputFrameRate;

  /// Source width in pixels.
  final int sourceWidth;

  /// Source height in pixels.
  final int sourceHeight;

  /// Output width in pixels (always equal to the source).
  final int outputWidth;

  /// Output height in pixels (always equal to the source).
  final int outputHeight;

  /// Field order echoed on the plan (null when undeclared or illegal).
  final InverseTelecineFieldOrder? fieldOrder;

  /// Locked `fieldmatch` match mode (`pc`).
  final InverseTelecineMatchMode matchMode;

  /// Locked `decimate` cycle (`5`).
  final int cycle;

  /// Documented 2:3 pattern token (`23`).
  final String pattern;

  /// Whether a pixel-changing IVTC graph was emitted.
  final bool appliedFilter;

  /// Whether this plan came from the report-only preset.
  final bool reportOnly;

  /// Whether the rendered pixels / frame count are intended to stay
  /// unchanged.
  final bool pixelsUnchanged;

  /// Whether the request was accepted (empty report-only is still ok).
  final bool ok;

  /// Structured error when [ok] is false.
  final InverseTelecineErrorCode? errorCode;

  /// Ordered FFmpeg filter names in the applied graph.
  final List<String> filterNames;

  /// Honesty statement (no forged field-order / telecine detection).
  final String honesty;

  /// Structured warnings.
  final List<InverseTelecineWarning> warnings;

  /// Planned output width (same as the source).
  int get width => outputWidth;

  /// Planned output height (same as the source).
  int get height => outputHeight;

  /// Preset id for quick logging.
  String get presetId => request.preset.id;

  /// `outputWidthxoutputHeight` token for logs and Markdown.
  String get outputSizeToken => '${outputWidth}x$outputHeight';

  /// Field-order / cycle summary echoed even when the graph is empty.
  String get declarationSummary {
    final order =
        fieldOrder?.id ??
        (request.illegalFieldOrderToken == null
            ? '(undeclared)'
            : request.illegalFieldOrderToken!);
    return 'fieldOrder=$order, mode=${matchMode.id}, '
        'cycle=$cycle, pattern=$pattern';
  }

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'appliedFilter': appliedFilter,
    'coreFilter': coreFilter,
    'cycle': cycle,
    'declarationSummary': declarationSummary,
    'errorCode': errorCode?.name,
    'exportFilterGraph': exportFilterGraph,
    'exportPixelFormat': exportPixelFormat,
    'fieldOrder': fieldOrder?.id,
    'filterGraph': filterGraph,
    'filterNames': filterNames,
    'honesty': honesty,
    'matchMode': matchMode.id,
    'ok': ok,
    'outputDurationSeconds': outputDurationSeconds,
    'outputFrameRate': outputFrameRate,
    'outputHeight': outputHeight,
    'outputPixelFormat': outputPixelFormat,
    'outputWidth': outputWidth,
    'pattern': pattern,
    'pixelsUnchanged': pixelsUnchanged,
    'previewFilterGraph': previewFilterGraph,
    'previewPixelFormat': previewPixelFormat,
    'reportOnly': reportOnly,
    'request': request.toJson(),
    'schemaVersion': inverseTelecinePlanSchemaVersion,
    'sourceDurationSeconds': sourceDurationSeconds,
    'sourceFrameRate': sourceFrameRate,
    'sourceHeight': sourceHeight,
    'sourceWidth': sourceWidth,
    'warnings': [for (final warning in warnings) warning.toJson()],
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a plan from JSON.
  factory InverseTelecinePlan.fromJson(Object? json, [String name = 'plan']) {
    final object = requireObject(json, name);
    final schema = requireInt(
      requireField(object, 'schemaVersion'),
      '$name.schemaVersion',
    );
    if (schema != inverseTelecinePlanSchemaVersion) {
      throw InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        '$name.schemaVersion must be $inverseTelecinePlanSchemaVersion, '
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
    final orderJson = object['fieldOrder'];
    return InverseTelecinePlan(
      request: InverseTelecineRequest.fromJson(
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
      fieldOrder: orderJson == null
          ? null
          : InverseTelecineFieldOrder.fromId(
              requireNonEmptyString(orderJson, '$name.fieldOrder'),
              '$name.fieldOrder',
            ),
      matchMode: InverseTelecineMatchMode.fromId(
        requireNonEmptyString(
          requireField(object, 'matchMode'),
          '$name.matchMode',
        ),
        '$name.matchMode',
      ),
      cycle: requireInt(requireField(object, 'cycle'), '$name.cycle'),
      pattern: requireNonEmptyString(
        requireField(object, 'pattern'),
        '$name.pattern',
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
          InverseTelecineWarning.fromJson(warningJson[i], '$name.warnings[$i]'),
      ],
    );
  }

  /// Human-readable Markdown rundown for workbench / E2E logs.
  String toMarkdown() {
    final buffer = StringBuffer()
      ..writeln('# Inverse-telecine plan')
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
      other is InverseTelecinePlan &&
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
      other.fieldOrder == fieldOrder &&
      other.matchMode == matchMode &&
      other.cycle == cycle &&
      other.pattern == pattern &&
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
      fieldOrder,
      matchMode,
      cycle,
      pattern,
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
    throw InverseTelecineException(
      InverseTelecineErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  return trimmed;
}

InverseTelecineErrorCode _errorCodeFromName(String name, String field) {
  for (final value in InverseTelecineErrorCode.values) {
    if (value.name == name) {
      return value;
    }
  }
  throw InverseTelecineException(
    InverseTelecineErrorCode.invalidField,
    '$field "$name" is not a supported inverse-telecine error',
  );
}

void _requireAppliedGraph(
  String coreFilter,
  String exportFilterGraph,
  String previewFilterGraph,
) {
  if (!coreFilter.startsWith('fieldmatch=order=')) {
    throw const InverseTelecineException(
      InverseTelecineErrorCode.invalidField,
      'applied coreFilter must start with fieldmatch=order=',
    );
  }
  for (final graph in [coreFilter, exportFilterGraph, previewFilterGraph]) {
    if (_containsForbiddenFilter(graph)) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'inverse-telecine graphs must not contain fps, setpts, '
        'minterpolate, bwdif, yadif, detelecine, enable=, or order=auto',
      );
    }
    if (!graph.contains('order=tff') && !graph.contains('order=bff')) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'applied graphs must write order=tff or order=bff explicitly',
      );
    }
    if (!graph.contains('mode=pc')) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'applied graphs must write mode=pc explicitly',
      );
    }
    if (!graph.contains('decimate=cycle=5')) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'applied graphs must write decimate=cycle=5',
      );
    }
  }
  if (!exportFilterGraph.startsWith('[$inverseTelecineInputPad]') ||
      !exportFilterGraph.endsWith('[$inverseTelecineOutputPad]') ||
      !previewFilterGraph.startsWith('[$inverseTelecineInputPad]') ||
      !previewFilterGraph.endsWith('[$inverseTelecineOutputPad]')) {
    throw const InverseTelecineException(
      InverseTelecineErrorCode.invalidField,
      'applied labeled graphs must start at [0:v] and end at [vout]',
    );
  }
}

/// Returns true when [graph] contains a forbidden filter or `order=auto`.
bool _containsForbiddenFilter(String graph) {
  if (graph.contains('order=auto')) {
    return true;
  }
  if (graph.contains('enable=')) {
    return true;
  }
  final forbidden = RegExp(
    r'(^|[,;[\]])(fps|setpts|minterpolate|bwdif|yadif|detelecine)(=|,|\[|$)',
  );
  return forbidden.hasMatch(graph);
}
