/// Compiled bookend fade plan, canonical JSON and Markdown.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'bookend_fade_enums.dart';
import 'bookend_fade_exceptions.dart';
import 'bookend_fade_json.dart';
import 'bookend_fade_preset.dart';
import 'bookend_fade_request.dart';

/// Schema version written into [BookendFadePlan] JSON.
const int bookendFadePlanSchemaVersion = 1;

/// Honesty statement attached to every plan: no forged fade detection
/// timestamps; empty graph when report-only or insufficient room.
const String bookendFadeHonesty =
    'Deterministic single-stream FFmpeg fade bookend graph from the '
    'caller-supplied preset, durations and color. This planner does not '
    'invent fade detection timestamps, does not run FFmpeg, and never '
    'substitutes xfade / fadeblack two-input transitions or delivery '
    'bumper cards for a single-stream bookend. report_only and '
    'insufficientBookendRoom emit an empty graph so pixels stay '
    'unchanged.';

/// A single structured warning attached to a plan.
final class BookendFadeWarning {
  /// Creates a warning with a stable [code] and human-readable [message].
  factory BookendFadeWarning({
    required BookendFadeWarningCode code,
    required String message,
  }) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw const BookendFadeException(
        BookendFadeErrorCode.invalidField,
        'message must be a non-empty string',
      );
    }
    return BookendFadeWarning._(code: code, message: trimmed);
  }

  const BookendFadeWarning._({required this.code, required this.message});

  /// Machine-readable reason.
  final BookendFadeWarningCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {'code': code.id, 'message': message};

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a warning from JSON.
  factory BookendFadeWarning.fromJson(
    Object? json, [
    String name = 'warning',
  ]) {
    final object = requireObject(json, name);
    return BookendFadeWarning(
      code: BookendFadeWarningCode.fromId(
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
      other is BookendFadeWarning &&
      other.code == code &&
      other.message == message;

  @override
  int get hashCode => Object.hash(code, message);
}

/// Compiled, deterministic bookend fade plan.
final class BookendFadePlan {
  /// Creates a plan after validating graphs and duration.
  factory BookendFadePlan({
    required BookendFadeRequest request,
    required String coreFilter,
    required String filterGraph,
    required String exportFilterGraph,
    required String previewFilterGraph,
    required String outputPixelFormat,
    required String exportPixelFormat,
    required String previewPixelFormat,
    required double outputDurationSeconds,
    required double appliedFadeInSeconds,
    required double appliedFadeOutSeconds,
    required double fadeOutStartSeconds,
    required String color,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required bool ok,
    BookendFadeErrorCode? errorCode,
    required List<String> filterNames,
    required String honesty,
    required List<BookendFadeWarning> warnings,
  }) {
    _requireGraph(coreFilter, 'coreFilter', allowEmpty: true);
    _requireGraph(filterGraph, 'filterGraph', allowEmpty: true);
    _requireGraph(exportFilterGraph, 'exportFilterGraph', allowEmpty: true);
    _requireGraph(previewFilterGraph, 'previewFilterGraph', allowEmpty: true);
    final exportFmt = _requireToken(exportPixelFormat, 'exportPixelFormat');
    final previewFmt = _requireToken(previewPixelFormat, 'previewPixelFormat');
    final outputFmt = _requireToken(outputPixelFormat, 'outputPixelFormat');
    final honestyText = _requireToken(honesty, 'honesty');
    final colorToken = _requireToken(color, 'color');
    if (reportOnly && appliedFilter) {
      throw const BookendFadeException(
        BookendFadeErrorCode.invalidField,
        'reportOnly plans must not apply a filter',
      );
    }
    if (appliedFilter == pixelsUnchanged) {
      throw const BookendFadeException(
        BookendFadeErrorCode.invalidField,
        'appliedFilter and pixelsUnchanged must disagree',
      );
    }
    if (!appliedFilter &&
        (coreFilter.isNotEmpty ||
            filterNames.isNotEmpty ||
            exportFilterGraph.isNotEmpty ||
            previewFilterGraph.isNotEmpty)) {
      throw const BookendFadeException(
        BookendFadeErrorCode.invalidField,
        'non-applied plans must emit empty filter graphs',
      );
    }
    if (!ok && errorCode == null) {
      throw const BookendFadeException(
        BookendFadeErrorCode.invalidField,
        'failed plans must carry an errorCode',
      );
    }
    if (ok && errorCode != null) {
      throw const BookendFadeException(
        BookendFadeErrorCode.invalidField,
        'ok plans must not carry an errorCode',
      );
    }
    if (!ok && appliedFilter) {
      throw const BookendFadeException(
        BookendFadeErrorCode.invalidField,
        'failed plans must not apply a filter',
      );
    }
    return BookendFadePlan._(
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
        bookendFadeMinDurationSeconds,
        bookendFadeMaxDurationSeconds,
      ),
      appliedFadeInSeconds: requireRange(
        appliedFadeInSeconds,
        'appliedFadeInSeconds',
        0.0,
        bookendFadeMaxFadeSeconds,
      ),
      appliedFadeOutSeconds: requireRange(
        appliedFadeOutSeconds,
        'appliedFadeOutSeconds',
        0.0,
        bookendFadeMaxFadeSeconds,
      ),
      fadeOutStartSeconds: requireRange(
        fadeOutStartSeconds,
        'fadeOutStartSeconds',
        0.0,
        bookendFadeMaxDurationSeconds,
      ),
      color: colorToken,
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

  const BookendFadePlan._({
    required this.request,
    required this.coreFilter,
    required this.filterGraph,
    required this.exportFilterGraph,
    required this.previewFilterGraph,
    required this.outputPixelFormat,
    required this.exportPixelFormat,
    required this.previewPixelFormat,
    required this.outputDurationSeconds,
    required this.appliedFadeInSeconds,
    required this.appliedFadeOutSeconds,
    required this.fadeOutStartSeconds,
    required this.color,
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
  final BookendFadeRequest request;

  /// Bare chained `fade=...` expression (empty when unused).
  final String coreFilter;

  /// Filter graph selected by [BookendFadeRequest.intent].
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

  /// Output duration, always equal to the program duration.
  final double outputDurationSeconds;

  /// Applied fade-in duration in seconds after clamping.
  final double appliedFadeInSeconds;

  /// Applied fade-out duration in seconds after clamping.
  final double appliedFadeOutSeconds;

  /// Absolute start time of the fade-out (`st`), equal to
  /// `outputDurationSeconds - appliedFadeOutSeconds` when a fade-out
  /// is present, otherwise `0`.
  final double fadeOutStartSeconds;

  /// Applied FFmpeg fade color.
  final String color;

  /// Whether a pixel-changing filter was emitted.
  final bool appliedFilter;

  /// Whether the selected preset is report-only.
  final bool reportOnly;

  /// Whether pixels are guaranteed unchanged (empty graph).
  final bool pixelsUnchanged;

  /// Whether the plan is usable for delivery (false on
  /// [BookendFadeErrorCode.insufficientBookendRoom]).
  final bool ok;

  /// Soft-failure code when [ok] is false; otherwise null.
  final BookendFadeErrorCode? errorCode;

  /// Ordered FFmpeg filter names in the applied graph.
  final List<String> filterNames;

  /// Honesty statement (no forged detection timestamps).
  final String honesty;

  /// Structured warnings.
  final List<BookendFadeWarning> warnings;

  /// Output width (same as source).
  int get width => request.width;

  /// Output height (same as source).
  int get height => request.height;

  /// Preset id for quick logging.
  String get presetId => request.preset.id;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
        'appliedFadeInSeconds': appliedFadeInSeconds,
        'appliedFadeOutSeconds': appliedFadeOutSeconds,
        'appliedFilter': appliedFilter,
        'color': color,
        'coreFilter': coreFilter,
        'errorCode': errorCode?.name,
        'exportFilterGraph': exportFilterGraph,
        'exportPixelFormat': exportPixelFormat,
        'fadeOutStartSeconds': fadeOutStartSeconds,
        'filterGraph': filterGraph,
        'filterNames': filterNames,
        'honesty': honesty,
        'ok': ok,
        'outputDurationSeconds': outputDurationSeconds,
        'outputPixelFormat': outputPixelFormat,
        'pixelsUnchanged': pixelsUnchanged,
        'previewFilterGraph': previewFilterGraph,
        'previewPixelFormat': previewPixelFormat,
        'reportOnly': reportOnly,
        'request': request.toJson(),
        'schemaVersion': bookendFadePlanSchemaVersion,
        'warnings': [for (final warning in warnings) warning.toJson()],
      };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a plan from JSON.
  factory BookendFadePlan.fromJson(Object? json, [String name = 'plan']) {
    final object = requireObject(json, name);
    final schema = requireInt(
      requireField(object, 'schemaVersion'),
      '$name.schemaVersion',
    );
    if (schema != bookendFadePlanSchemaVersion) {
      throw BookendFadeException(
        BookendFadeErrorCode.invalidField,
        '$name.schemaVersion must be $bookendFadePlanSchemaVersion, '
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
    return BookendFadePlan(
      request: BookendFadeRequest.fromJson(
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
      appliedFadeInSeconds: requireFinite(
        requireField(object, 'appliedFadeInSeconds'),
        '$name.appliedFadeInSeconds',
      ),
      appliedFadeOutSeconds: requireFinite(
        requireField(object, 'appliedFadeOutSeconds'),
        '$name.appliedFadeOutSeconds',
      ),
      fadeOutStartSeconds: requireFinite(
        requireField(object, 'fadeOutStartSeconds'),
        '$name.fadeOutStartSeconds',
      ),
      color: requireNonEmptyString(requireField(object, 'color'), '$name.color'),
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
          BookendFadeWarning.fromJson(
            warningJson[i],
            '$name.warnings[$i]',
          ),
      ],
    );
  }

  /// Human-readable Markdown rundown for workbench / E2E logs.
  String toMarkdown() {
    final buffer = StringBuffer()
      ..writeln('# Bookend fade plan')
      ..writeln()
      ..writeln('- Preset: `${request.preset.id}` (${request.preset.nameEn} / '
          '${request.preset.nameZh})')
      ..writeln('- Size: `${request.sizeToken}`')
      ..writeln('- Duration: `${outputDurationSeconds.toStringAsFixed(3)}s` '
          '@ `${request.frameRate.toStringAsFixed(3)} fps`')
      ..writeln('- Fade in / out: '
          '`${appliedFadeInSeconds.toStringAsFixed(3)}s` / '
          '`${appliedFadeOutSeconds.toStringAsFixed(3)}s` '
          '(out starts at `${fadeOutStartSeconds.toStringAsFixed(3)}s`)')
      ..writeln('- Color: `$color`')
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
      other is BookendFadePlan &&
      other.request == request &&
      other.coreFilter == coreFilter &&
      other.filterGraph == filterGraph &&
      other.exportFilterGraph == exportFilterGraph &&
      other.previewFilterGraph == previewFilterGraph &&
      other.outputPixelFormat == outputPixelFormat &&
      other.exportPixelFormat == exportPixelFormat &&
      other.previewPixelFormat == previewPixelFormat &&
      other.outputDurationSeconds == outputDurationSeconds &&
      other.appliedFadeInSeconds == appliedFadeInSeconds &&
      other.appliedFadeOutSeconds == appliedFadeOutSeconds &&
      other.fadeOutStartSeconds == fadeOutStartSeconds &&
      other.color == color &&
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
        outputDurationSeconds,
        Object.hash(
          appliedFadeInSeconds,
          appliedFadeOutSeconds,
          fadeOutStartSeconds,
          color,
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
    throw BookendFadeException(
      BookendFadeErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  if (value.contains('\u0000')) {
    throw BookendFadeException(
      BookendFadeErrorCode.invalidField,
      '$name must not contain NUL',
    );
  }
}

String _requireToken(String value, String name) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw BookendFadeException(
      BookendFadeErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  return trimmed;
}

BookendFadeErrorCode _errorCodeFromName(String name, String field) {
  for (final value in BookendFadeErrorCode.values) {
    if (value.name == name) {
      return value;
    }
  }
  throw BookendFadeException(
    BookendFadeErrorCode.invalidField,
    '$field "$name" is not a supported bookend fade error code',
  );
}
