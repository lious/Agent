/// Compiled freeze-hold plan, canonical JSON and Markdown.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'freeze_hold_enums.dart';
import 'freeze_hold_exceptions.dart';
import 'freeze_hold_json.dart';
import 'freeze_hold_preset.dart';
import 'freeze_hold_request.dart';

/// Schema version written into [FreezeHoldPlan] JSON.
const int freezeHoldPlanSchemaVersion = 1;

/// Honesty statement attached to every plan: no forged freeze detection
/// in/out points; empty graph when report-only or the spec is illegal.
const String freezeHoldHonesty =
    'Deterministic single-stream FFmpeg tpad freeze-hold graph from the '
    'caller-supplied hold position and duration. This planner does not '
    'invent freeze detection in/out points, does not run FFmpeg, does '
    'not change playback rate, and never emits setpts, atempo, fade, '
    'xfade, or loop as a substitute for tpad clone hold. report_only, '
    'insufficientFreezeRoom, and invalidFreezeSpec emit an empty graph '
    'so pixels stay unchanged.';

/// A single structured warning attached to a plan.
final class FreezeHoldWarning {
  /// Creates a warning with a stable [code] and human-readable [message].
  factory FreezeHoldWarning({
    required FreezeHoldWarningCode code,
    required String message,
  }) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw const FreezeHoldException(
        FreezeHoldErrorCode.invalidField,
        'message must be a non-empty string',
      );
    }
    return FreezeHoldWarning._(code: code, message: trimmed);
  }

  const FreezeHoldWarning._({required this.code, required this.message});

  /// Machine-readable reason.
  final FreezeHoldWarningCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {'code': code.id, 'message': message};

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a warning from JSON.
  factory FreezeHoldWarning.fromJson(
    Object? json, [
    String name = 'warning',
  ]) {
    final object = requireObject(json, name);
    return FreezeHoldWarning(
      code: FreezeHoldWarningCode.fromId(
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
      other is FreezeHoldWarning &&
      other.code == code &&
      other.message == message;

  @override
  int get hashCode => Object.hash(code, message);
}

/// Compiled, deterministic freeze-hold plan.
final class FreezeHoldPlan {
  /// Creates a plan after validating graphs and duration.
  factory FreezeHoldPlan({
    required FreezeHoldRequest request,
    required String coreFilter,
    required String filterGraph,
    required String exportFilterGraph,
    required String previewFilterGraph,
    required String outputPixelFormat,
    required String exportPixelFormat,
    required String previewPixelFormat,
    required double sourceDurationSeconds,
    required double outputDurationSeconds,
    required double appliedHeadHoldSeconds,
    required double appliedTailHoldSeconds,
    required int appliedHeadHoldFrames,
    required int appliedTailHoldFrames,
    required FreezeHoldPosition position,
    required FreezeHoldPadMode padMode,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required bool ok,
    FreezeHoldErrorCode? errorCode,
    required List<String> filterNames,
    required String honesty,
    required List<FreezeHoldWarning> warnings,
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
      throw const FreezeHoldException(
        FreezeHoldErrorCode.invalidField,
        'reportOnly plans must not apply a filter',
      );
    }
    if (appliedFilter == pixelsUnchanged) {
      throw const FreezeHoldException(
        FreezeHoldErrorCode.invalidField,
        'appliedFilter and pixelsUnchanged must disagree',
      );
    }
    if (!appliedFilter &&
        (coreFilter.isNotEmpty ||
            filterNames.isNotEmpty ||
            exportFilterGraph.isNotEmpty ||
            previewFilterGraph.isNotEmpty)) {
      throw const FreezeHoldException(
        FreezeHoldErrorCode.invalidField,
        'non-applied plans must emit empty filter graphs',
      );
    }
    if (!ok && errorCode == null) {
      throw const FreezeHoldException(
        FreezeHoldErrorCode.invalidField,
        'failed plans must carry an errorCode',
      );
    }
    if (ok && errorCode != null) {
      throw const FreezeHoldException(
        FreezeHoldErrorCode.invalidField,
        'ok plans must not carry an errorCode',
      );
    }
    if (!ok && appliedFilter) {
      throw const FreezeHoldException(
        FreezeHoldErrorCode.invalidField,
        'failed plans must not apply a filter',
      );
    }
    if (appliedFilter) {
      if (!coreFilter.startsWith('tpad=')) {
        throw const FreezeHoldException(
          FreezeHoldErrorCode.invalidField,
          'applied coreFilter must be a tpad expression',
        );
      }
      if (coreFilter.contains('setpts') ||
          coreFilter.contains('atempo') ||
          coreFilter.contains('xfade') ||
          coreFilter.contains('fade') ||
          coreFilter.contains('loop')) {
        throw const FreezeHoldException(
          FreezeHoldErrorCode.invalidField,
          'coreFilter must not contain setpts, atempo, fade, xfade, or loop',
        );
      }
    }
    return FreezeHoldPlan._(
      request: request,
      coreFilter: coreFilter,
      filterGraph: filterGraph,
      exportFilterGraph: exportFilterGraph,
      previewFilterGraph: previewFilterGraph,
      outputPixelFormat: outputFmt,
      exportPixelFormat: exportFmt,
      previewPixelFormat: previewFmt,
      sourceDurationSeconds: requireRange(
        sourceDurationSeconds,
        'sourceDurationSeconds',
        freezeHoldMinDurationSeconds,
        freezeHoldMaxDurationSeconds,
      ),
      outputDurationSeconds: requireRange(
        outputDurationSeconds,
        'outputDurationSeconds',
        freezeHoldMinDurationSeconds,
        freezeHoldMaxDurationSeconds,
      ),
      appliedHeadHoldSeconds: requireRange(
        appliedHeadHoldSeconds,
        'appliedHeadHoldSeconds',
        0.0,
        freezeHoldMaxHoldSeconds,
      ),
      appliedTailHoldSeconds: requireRange(
        appliedTailHoldSeconds,
        'appliedTailHoldSeconds',
        0.0,
        freezeHoldMaxHoldSeconds,
      ),
      appliedHeadHoldFrames: requireIntRange(
        appliedHeadHoldFrames,
        'appliedHeadHoldFrames',
        0,
        freezeHoldMaxInt,
      ),
      appliedTailHoldFrames: requireIntRange(
        appliedTailHoldFrames,
        'appliedTailHoldFrames',
        0,
        freezeHoldMaxInt,
      ),
      position: position,
      padMode: padMode,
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

  const FreezeHoldPlan._({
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
    required this.appliedHeadHoldSeconds,
    required this.appliedTailHoldSeconds,
    required this.appliedHeadHoldFrames,
    required this.appliedTailHoldFrames,
    required this.position,
    required this.padMode,
    required this.appliedFilter,
    required this.reportOnly,
    required this.pixelsUnchanged,
    required this.ok,
    required this.errorCode,
    required this.filterNames,
    required this.honesty,
    required this.warnings,
  });

  /// Request that produced this plan.
  final FreezeHoldRequest request;

  /// Bare `tpad=...` expression (empty when unused).
  final String coreFilter;

  /// Filter graph selected by [FreezeHoldRequest.intent].
  final String filterGraph;

  /// Export `-vf` graph ending in `yuv420p`.
  final String exportFilterGraph;

  /// Preview graph ending in `rgb24`, optionally a single `select` frame.
  final String previewFilterGraph;

  /// Pixel format of [filterGraph].
  final String outputPixelFormat;

  /// Delivery pixel format (`yuv420p`).
  final String exportPixelFormat;

  /// Preview pixel format (`rgb24`).
  final String previewPixelFormat;

  /// Source duration in seconds (unchanged by the hold).
  final double sourceDurationSeconds;

  /// Output duration in seconds: source plus applied holds when a
  /// filter is emitted, otherwise equal to the source duration.
  final double outputDurationSeconds;

  /// Applied (or report-only echoed) head hold duration in seconds
  /// after clamping.
  final double appliedHeadHoldSeconds;

  /// Applied (or report-only echoed) tail hold duration in seconds
  /// after clamping.
  final double appliedTailHoldSeconds;

  /// Head hold length in frames, rounded from seconds and frame rate.
  final int appliedHeadHoldFrames;

  /// Tail hold length in frames, rounded from seconds and frame rate.
  final int appliedTailHoldFrames;

  /// Resolved hold position after clamping and in-point checks.
  final FreezeHoldPosition position;

  /// Pad mode, always [FreezeHoldPadMode.clone].
  final FreezeHoldPadMode padMode;

  /// Whether a pixel-changing filter was emitted.
  final bool appliedFilter;

  /// Whether the selected preset is report-only.
  final bool reportOnly;

  /// Whether pixels are guaranteed unchanged (empty graph).
  final bool pixelsUnchanged;

  /// Whether the plan is usable for delivery (false on
  /// [FreezeHoldErrorCode.insufficientFreezeRoom] and
  /// [FreezeHoldErrorCode.invalidFreezeSpec]).
  final bool ok;

  /// Soft-failure code when [ok] is false; otherwise null.
  final FreezeHoldErrorCode? errorCode;

  /// Ordered FFmpeg filter names in the applied graph.
  final List<String> filterNames;

  /// Honesty statement (no forged detection timestamps).
  final String honesty;

  /// Structured warnings.
  final List<FreezeHoldWarning> warnings;

  /// Output width (same as source).
  int get width => request.width;

  /// Output height (same as source).
  int get height => request.height;

  /// Preset id for quick logging.
  String get presetId => request.preset.id;

  /// Clamped hold summary echoed even when the graph is empty.
  String get holdSummary =>
      'head=${appliedHeadHoldSeconds}s (${appliedHeadHoldFrames}f), '
      'tail=${appliedTailHoldSeconds}s (${appliedTailHoldFrames}f), '
      'source=${sourceDurationSeconds}s, '
      'output=${outputDurationSeconds}s';

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
        'appliedFilter': appliedFilter,
        'appliedHeadHoldFrames': appliedHeadHoldFrames,
        'appliedHeadHoldSeconds': appliedHeadHoldSeconds,
        'appliedTailHoldFrames': appliedTailHoldFrames,
        'appliedTailHoldSeconds': appliedTailHoldSeconds,
        'coreFilter': coreFilter,
        'errorCode': errorCode?.name,
        'exportFilterGraph': exportFilterGraph,
        'exportPixelFormat': exportPixelFormat,
        'filterGraph': filterGraph,
        'filterNames': filterNames,
        'holdSummary': holdSummary,
        'honesty': honesty,
        'ok': ok,
        'outputDurationSeconds': outputDurationSeconds,
        'outputPixelFormat': outputPixelFormat,
        'padMode': padMode.id,
        'pixelsUnchanged': pixelsUnchanged,
        'position': position.id,
        'previewFilterGraph': previewFilterGraph,
        'previewPixelFormat': previewPixelFormat,
        'reportOnly': reportOnly,
        'request': request.toJson(),
        'schemaVersion': freezeHoldPlanSchemaVersion,
        'sourceDurationSeconds': sourceDurationSeconds,
        'warnings': [for (final warning in warnings) warning.toJson()],
      };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a plan from JSON.
  factory FreezeHoldPlan.fromJson(Object? json, [String name = 'plan']) {
    final object = requireObject(json, name);
    final schema = requireInt(
      requireField(object, 'schemaVersion'),
      '$name.schemaVersion',
    );
    if (schema != freezeHoldPlanSchemaVersion) {
      throw FreezeHoldException(
        FreezeHoldErrorCode.invalidField,
        '$name.schemaVersion must be $freezeHoldPlanSchemaVersion, '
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
    return FreezeHoldPlan(
      request: FreezeHoldRequest.fromJson(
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
      appliedHeadHoldSeconds: requireFinite(
        requireField(object, 'appliedHeadHoldSeconds'),
        '$name.appliedHeadHoldSeconds',
      ),
      appliedTailHoldSeconds: requireFinite(
        requireField(object, 'appliedTailHoldSeconds'),
        '$name.appliedTailHoldSeconds',
      ),
      appliedHeadHoldFrames: requireInt(
        requireField(object, 'appliedHeadHoldFrames'),
        '$name.appliedHeadHoldFrames',
      ),
      appliedTailHoldFrames: requireInt(
        requireField(object, 'appliedTailHoldFrames'),
        '$name.appliedTailHoldFrames',
      ),
      position: FreezeHoldPosition.fromId(
        requireNonEmptyString(
          requireField(object, 'position'),
          '$name.position',
        ),
        '$name.position',
      ),
      padMode: FreezeHoldPadMode.fromId(
        requireNonEmptyString(requireField(object, 'padMode'), '$name.padMode'),
        '$name.padMode',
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
          FreezeHoldWarning.fromJson(
            warningJson[i],
            '$name.warnings[$i]',
          ),
      ],
    );
  }

  /// Human-readable Markdown rundown for workbench / E2E logs.
  String toMarkdown() {
    final buffer = StringBuffer()
      ..writeln('# Freeze-hold plan')
      ..writeln()
      ..writeln('- Preset: `${request.preset.id}` (${request.preset.nameEn} / '
          '${request.preset.nameZh})')
      ..writeln('- Size: `${request.sizeToken}`')
      ..writeln('- Source duration: `${sourceDurationSeconds.toStringAsFixed(3)}s` '
          '@ `${request.frameRate.toStringAsFixed(3)} fps`')
      ..writeln('- Output duration: `${outputDurationSeconds.toStringAsFixed(3)}s`')
      ..writeln('- Hold: `$holdSummary`')
      ..writeln('- Position: `${position.id}`')
      ..writeln('- Pad mode: `${padMode.id}`')
      ..writeln('- Applied filter: `$appliedFilter`')
      ..writeln('- Report only: `$reportOnly`')
      ..writeln('- Pixels unchanged: `$pixelsUnchanged`')
      ..writeln('- OK: `$ok`')
      ..writeln('- Error code: '
          '`${errorCode == null ? '(none)' : errorCode!.name}`')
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

  @override
  bool operator ==(Object other) =>
      other is FreezeHoldPlan &&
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
      other.appliedHeadHoldSeconds == appliedHeadHoldSeconds &&
      other.appliedTailHoldSeconds == appliedTailHoldSeconds &&
      other.appliedHeadHoldFrames == appliedHeadHoldFrames &&
      other.appliedTailHoldFrames == appliedTailHoldFrames &&
      other.position == position &&
      other.padMode == padMode &&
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
        sourceDurationSeconds,
        outputDurationSeconds,
        Object.hash(
          appliedHeadHoldSeconds,
          appliedTailHoldSeconds,
          appliedHeadHoldFrames,
          appliedTailHoldFrames,
          position,
          padMode,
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

void _requireGraph(String value, String name, {required bool allowEmpty}) {
  if (!allowEmpty && value.trim().isEmpty) {
    throw FreezeHoldException(
      FreezeHoldErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  if (value.contains('\u0000')) {
    throw FreezeHoldException(
      FreezeHoldErrorCode.invalidField,
      '$name must not contain NUL',
    );
  }
}

String _requireToken(String value, String name) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw FreezeHoldException(
      FreezeHoldErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  return trimmed;
}

FreezeHoldErrorCode _errorCodeFromName(String name, String field) {
  for (final value in FreezeHoldErrorCode.values) {
    if (value.name == name) {
      return value;
    }
  }
  throw FreezeHoldException(
    FreezeHoldErrorCode.invalidField,
    '$field "$name" is not a supported freeze-hold error code',
  );
}
