/// Compiled deinterlace plan, canonical JSON and Markdown.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'deinterlace_enums.dart';
import 'deinterlace_exceptions.dart';
import 'deinterlace_json.dart';
import 'deinterlace_request.dart';

/// Schema version written into [DeinterlacePlan] JSON.
const int deinterlacePlanSchemaVersion = 1;

/// Honesty statement attached to every plan: no forged field-order
/// detection timestamps; empty graph when report-only.
const String deinterlaceHonesty =
    'Deterministic bwdif/yadif filter graph from the caller-supplied '
    'preset, parity hint and interlacedDeclared flag. This planner does '
    'not invent field-order detection timestamps, does not run FFmpeg, '
    'and never substitutes blur or denoise for deinterlace. report_only '
    'emits an empty graph so pixels stay unchanged.';

/// A single structured warning attached to a plan.
final class DeinterlaceWarning {
  /// Creates a warning with a stable [code] and human-readable [message].
  factory DeinterlaceWarning({
    required DeinterlaceWarningCode code,
    required String message,
  }) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw const DeinterlaceException(
        DeinterlaceErrorCode.invalidField,
        'message must be a non-empty string',
      );
    }
    return DeinterlaceWarning._(code: code, message: trimmed);
  }

  const DeinterlaceWarning._({required this.code, required this.message});

  /// Machine-readable reason.
  final DeinterlaceWarningCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {'code': code.id, 'message': message};

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a warning from JSON.
  factory DeinterlaceWarning.fromJson(
    Object? json, [
    String name = 'warning',
  ]) {
    final object = requireObject(json, name);
    return DeinterlaceWarning(
      code: DeinterlaceWarningCode.fromId(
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
      other is DeinterlaceWarning &&
      other.code == code &&
      other.message == message;

  @override
  int get hashCode => Object.hash(code, message);
}

/// Compiled, deterministic deinterlace plan.
final class DeinterlacePlan {
  /// Creates a plan after validating graphs and duration.
  factory DeinterlacePlan({
    required DeinterlaceRequest request,
    required String coreFilter,
    required String filterGraph,
    required String exportFilterGraph,
    required String previewFilterGraph,
    required String outputPixelFormat,
    required String exportPixelFormat,
    required String previewPixelFormat,
    required double outputDurationSeconds,
    required DeinterlaceEngine engine,
    required DeinterlaceMode mode,
    required DeinterlaceParity parity,
    required DeinterlaceDeint deint,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required List<String> filterNames,
    required String honesty,
    required List<DeinterlaceWarning> warnings,
  }) {
    _requireGraph(coreFilter, 'coreFilter', allowEmpty: true);
    _requireGraph(filterGraph, 'filterGraph', allowEmpty: true);
    _requireGraph(exportFilterGraph, 'exportFilterGraph', allowEmpty: true);
    _requireGraph(previewFilterGraph, 'previewFilterGraph', allowEmpty: true);
    final exportFmt = _requireToken(exportPixelFormat, 'exportPixelFormat');
    final previewFmt = _requireToken(previewPixelFormat, 'previewPixelFormat');
    final outputFmt = _requireToken(outputPixelFormat, 'outputPixelFormat');
    final honestyText = _requireToken(honesty, 'honesty');
    if (reportOnly && appliedFilter) {
      throw const DeinterlaceException(
        DeinterlaceErrorCode.invalidField,
        'reportOnly plans must not apply a filter',
      );
    }
    if (appliedFilter == pixelsUnchanged) {
      throw const DeinterlaceException(
        DeinterlaceErrorCode.invalidField,
        'appliedFilter and pixelsUnchanged must disagree',
      );
    }
    if (!appliedFilter &&
        (coreFilter.isNotEmpty ||
            filterNames.isNotEmpty ||
            exportFilterGraph.isNotEmpty ||
            previewFilterGraph.isNotEmpty)) {
      throw const DeinterlaceException(
        DeinterlaceErrorCode.invalidField,
        'non-applied plans must emit empty filter graphs',
      );
    }
    return DeinterlacePlan._(
      request: request,
      coreFilter: coreFilter,
      filterGraph: filterGraph,
      exportFilterGraph: exportFilterGraph,
      previewFilterGraph: previewFilterGraph,
      outputPixelFormat: outputFmt,
      exportPixelFormat: exportFmt,
      previewPixelFormat: previewFmt,
      outputDurationSeconds: requireRange(
        outputDurationSeconds,
        'outputDurationSeconds',
        deinterlaceMinDurationSeconds,
        deinterlaceMaxDurationSeconds,
      ),
      engine: engine,
      mode: mode,
      parity: parity,
      deint: deint,
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      filterNames: unmodifiableList(filterNames),
      honesty: honestyText,
      warnings: unmodifiableList(warnings),
    );
  }

  const DeinterlacePlan._({
    required this.request,
    required this.coreFilter,
    required this.filterGraph,
    required this.exportFilterGraph,
    required this.previewFilterGraph,
    required this.outputPixelFormat,
    required this.exportPixelFormat,
    required this.previewPixelFormat,
    required this.outputDurationSeconds,
    required this.engine,
    required this.mode,
    required this.parity,
    required this.deint,
    required this.appliedFilter,
    required this.reportOnly,
    required this.pixelsUnchanged,
    required this.filterNames,
    required this.honesty,
    required this.warnings,
  });

  /// Request that produced this plan.
  final DeinterlaceRequest request;

  /// Bare `bwdif=...` / `yadif=...` expression (empty when unused).
  final String coreFilter;

  /// Filter graph selected by [DeinterlaceRequest.intent].
  final String filterGraph;

  /// Export `-vf` / `-filter_complex` graph ending in `yuv420p`.
  final String exportFilterGraph;

  /// Preview graph ending in `rgb24`, optionally a single `select` frame.
  final String previewFilterGraph;

  /// Pixel format of [filterGraph].
  final String outputPixelFormat;

  /// Delivery pixel format (`yuv420p`).
  final String exportPixelFormat;

  /// Preview pixel format (`rgb24`).
  final String previewPixelFormat;

  /// Output duration, always equal to the source duration.
  final double outputDurationSeconds;

  /// Applied FFmpeg engine.
  final DeinterlaceEngine engine;

  /// Applied FFmpeg mode.
  final DeinterlaceMode mode;

  /// Applied FFmpeg parity.
  final DeinterlaceParity parity;

  /// Applied FFmpeg deint scope.
  final DeinterlaceDeint deint;

  /// Whether a pixel-changing filter was emitted.
  final bool appliedFilter;

  /// Whether the selected preset is report-only.
  final bool reportOnly;

  /// Whether pixels are guaranteed unchanged (empty graph).
  final bool pixelsUnchanged;

  /// Ordered FFmpeg filter names in the applied graph.
  final List<String> filterNames;

  /// Honesty statement (no forged detection timestamps).
  final String honesty;

  /// Structured warnings.
  final List<DeinterlaceWarning> warnings;

  /// Output width (same as source).
  int get width => request.width;

  /// Output height (same as source).
  int get height => request.height;

  /// Preset id for quick logging.
  String get presetId => request.preset.id;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
        'appliedFilter': appliedFilter,
        'coreFilter': coreFilter,
        'deint': deint.id,
        'engine': engine.id,
        'exportFilterGraph': exportFilterGraph,
        'exportPixelFormat': exportPixelFormat,
        'filterGraph': filterGraph,
        'filterNames': filterNames,
        'honesty': honesty,
        'mode': mode.id,
        'outputDurationSeconds': outputDurationSeconds,
        'outputPixelFormat': outputPixelFormat,
        'parity': parity.id,
        'pixelsUnchanged': pixelsUnchanged,
        'previewFilterGraph': previewFilterGraph,
        'previewPixelFormat': previewPixelFormat,
        'reportOnly': reportOnly,
        'request': request.toJson(),
        'schemaVersion': deinterlacePlanSchemaVersion,
        'warnings': [for (final warning in warnings) warning.toJson()],
      };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a plan from JSON.
  factory DeinterlacePlan.fromJson(Object? json, [String name = 'plan']) {
    final object = requireObject(json, name);
    final schema = requireInt(
      requireField(object, 'schemaVersion'),
      '$name.schemaVersion',
    );
    if (schema != deinterlacePlanSchemaVersion) {
      throw DeinterlaceException(
        DeinterlaceErrorCode.invalidField,
        '$name.schemaVersion must be $deinterlacePlanSchemaVersion, got $schema',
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
    return DeinterlacePlan(
      request: DeinterlaceRequest.fromJson(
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
      outputDurationSeconds: requireFinite(
        requireField(object, 'outputDurationSeconds'),
        '$name.outputDurationSeconds',
      ),
      engine: DeinterlaceEngine.fromId(
        requireNonEmptyString(requireField(object, 'engine'), '$name.engine'),
        '$name.engine',
      ),
      mode: DeinterlaceMode.fromId(
        requireNonEmptyString(requireField(object, 'mode'), '$name.mode'),
        '$name.mode',
      ),
      parity: DeinterlaceParity.fromId(
        requireNonEmptyString(requireField(object, 'parity'), '$name.parity'),
        '$name.parity',
      ),
      deint: DeinterlaceDeint.fromId(
        requireNonEmptyString(requireField(object, 'deint'), '$name.deint'),
        '$name.deint',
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
          DeinterlaceWarning.fromJson(
            warningJson[i],
            '$name.warnings[$i]',
          ),
      ],
    );
  }

  /// Human-readable Markdown rundown for workbench / E2E logs.
  String toMarkdown() {
    final buffer = StringBuffer()
      ..writeln('# Deinterlace plan')
      ..writeln()
      ..writeln('- Preset: `${request.preset.id}` (${request.preset.nameEn} / '
          '${request.preset.nameZh})')
      ..writeln('- Size: `${request.sizeToken}`')
      ..writeln('- Duration: `${outputDurationSeconds.toStringAsFixed(3)}s` '
          '@ `${request.frameRate.toStringAsFixed(3)} fps`')
      ..writeln('- Interlaced declared: `$interlacedDeclaredToken`')
      ..writeln('- Engine / mode / parity / deint: '
          '`${engine.id}` / `${mode.id}` / `${parity.id}` / `${deint.id}`')
      ..writeln('- Applied filter: `$appliedFilter`')
      ..writeln('- Report only: `$reportOnly`')
      ..writeln('- Pixels unchanged: `$pixelsUnchanged`')
      ..writeln('- Core filter: `${coreFilter.isEmpty ? '(empty)' : coreFilter}`')
      ..writeln('- Export graph: '
          '`${exportFilterGraph.isEmpty ? '(empty)' : exportFilterGraph}`')
      ..writeln('- Preview graph: '
          '`${previewFilterGraph.isEmpty ? '(empty)' : previewFilterGraph}`')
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

  String get interlacedDeclaredToken =>
      request.interlacedDeclared ? 'true' : 'false';

  @override
  bool operator ==(Object other) =>
      other is DeinterlacePlan &&
      other.request == request &&
      other.coreFilter == coreFilter &&
      other.filterGraph == filterGraph &&
      other.exportFilterGraph == exportFilterGraph &&
      other.previewFilterGraph == previewFilterGraph &&
      other.outputPixelFormat == outputPixelFormat &&
      other.exportPixelFormat == exportPixelFormat &&
      other.previewPixelFormat == previewPixelFormat &&
      other.outputDurationSeconds == outputDurationSeconds &&
      other.engine == engine &&
      other.mode == mode &&
      other.parity == parity &&
      other.deint == deint &&
      other.appliedFilter == appliedFilter &&
      other.reportOnly == reportOnly &&
      other.pixelsUnchanged == pixelsUnchanged &&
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
        outputDurationSeconds,
        engine,
        mode,
        parity,
        deint,
        appliedFilter,
        reportOnly,
        pixelsUnchanged,
        Object.hashAll(filterNames),
        honesty,
        Object.hashAll(warnings),
      );
}

void _requireGraph(String value, String name, {required bool allowEmpty}) {
  if (!allowEmpty && value.trim().isEmpty) {
    throw DeinterlaceException(
      DeinterlaceErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  if (value.contains('\u0000')) {
    throw DeinterlaceException(
      DeinterlaceErrorCode.invalidField,
      '$name must not contain NUL',
    );
  }
}

String _requireToken(String value, String name) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw DeinterlaceException(
      DeinterlaceErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  return trimmed;
}
