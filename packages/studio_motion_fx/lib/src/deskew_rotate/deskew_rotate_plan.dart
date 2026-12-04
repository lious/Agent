/// Compiled deskew-rotate plan, canonical JSON and Markdown.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'deskew_rotate_enums.dart';
import 'deskew_rotate_exceptions.dart';
import 'deskew_rotate_json.dart';
import 'deskew_rotate_preset.dart';
import 'deskew_rotate_request.dart';

/// Schema version written into [DeskewRotatePlan] JSON.
const int deskewRotatePlanSchemaVersion = 1;

/// Honesty statement attached to every plan: no forged horizon or
/// EXIF detection; empty graph when report-only or the angle is 0°.
const String deskewRotateHonesty =
    'Deterministic single-stream FFmpeg rotate deskew graph from the '
    'caller-supplied angle in degrees. Caller-facing angles use the '
    'mathematical / visual convention (positive = counterclockwise). '
    'The locked a= spelling is PI*<ffmpeg_deg>/180 with '
    'ffmpeg_deg = -api_deg because FFmpeg 7.1.5 rotate treats a '
    'positive a as visual clockwise. This planner does not invent '
    'horizon detection, does not read EXIF or gravity metadata, does '
    'not run FFmpeg, does not change playback rate, and never emits '
    'transpose, hflip, vflip, setpts, atempo, or an expanded ow/oh as '
    'a substitute for a same-size rotate. Output size is locked to '
    'ow=iw:oh=ih with cut corners filled by c=. report_only and a 0 '
    'degree request emit an empty graph so a silent rotate=a=0 cannot '
    'masquerade as a completed deskew.';

/// A single structured warning attached to a plan.
final class DeskewRotateWarning {
  /// Creates a warning with a stable [code] and human-readable [message].
  factory DeskewRotateWarning({
    required DeskewRotateWarningCode code,
    required String message,
  }) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw const DeskewRotateException(
        DeskewRotateErrorCode.invalidField,
        'message must be a non-empty string',
      );
    }
    return DeskewRotateWarning._(code: code, message: trimmed);
  }

  const DeskewRotateWarning._({required this.code, required this.message});

  /// Machine-readable reason.
  final DeskewRotateWarningCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {'code': code.id, 'message': message};

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a warning from JSON.
  factory DeskewRotateWarning.fromJson(
    Object? json, [
    String name = 'warning',
  ]) {
    final object = requireObject(json, name);
    return DeskewRotateWarning(
      code: DeskewRotateWarningCode.fromId(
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
      other is DeskewRotateWarning &&
      other.code == code &&
      other.message == message;

  @override
  int get hashCode => Object.hash(code, message);
}

/// Compiled, deterministic deskew-rotate plan.
final class DeskewRotatePlan {
  /// Creates a plan after validating graphs and angle.
  factory DeskewRotatePlan({
    required DeskewRotateRequest request,
    required String coreFilter,
    required String filterGraph,
    required String exportFilterGraph,
    required String previewFilterGraph,
    required String outputPixelFormat,
    required String exportPixelFormat,
    required String previewPixelFormat,
    required double sourceDurationSeconds,
    required double outputDurationSeconds,
    required double requestedAngleDegrees,
    required double appliedAngleDegrees,
    required double appliedAngleRadians,
    required String angleExpression,
    required String fillColor,
    required bool bilinear,
    required DeskewRotateDirection direction,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required bool ok,
    DeskewRotateErrorCode? errorCode,
    required List<String> filterNames,
    required String honesty,
    required List<DeskewRotateWarning> warnings,
  }) {
    _requireGraph(coreFilter, 'coreFilter', allowEmpty: true);
    _requireGraph(filterGraph, 'filterGraph', allowEmpty: true);
    _requireGraph(exportFilterGraph, 'exportFilterGraph', allowEmpty: true);
    _requireGraph(previewFilterGraph, 'previewFilterGraph', allowEmpty: true);
    final exportFmt = _requireToken(exportPixelFormat, 'exportPixelFormat');
    final previewFmt = _requireToken(previewPixelFormat, 'previewPixelFormat');
    final outputFmt = _requireToken(outputPixelFormat, 'outputPixelFormat');
    final honestyText = _requireToken(honesty, 'honesty');
    final expression = angleExpression.trim();
    final color = requireFillColor(fillColor, 'fillColor');
    if (reportOnly && appliedFilter) {
      throw const DeskewRotateException(
        DeskewRotateErrorCode.invalidField,
        'reportOnly plans must not apply a filter',
      );
    }
    if (appliedFilter == pixelsUnchanged) {
      throw const DeskewRotateException(
        DeskewRotateErrorCode.invalidField,
        'appliedFilter and pixelsUnchanged must disagree',
      );
    }
    if (!appliedFilter &&
        (coreFilter.isNotEmpty ||
            filterNames.isNotEmpty ||
            exportFilterGraph.isNotEmpty ||
            previewFilterGraph.isNotEmpty)) {
      throw const DeskewRotateException(
        DeskewRotateErrorCode.invalidField,
        'non-applied plans must emit empty filter graphs',
      );
    }
    if (!ok && errorCode == null) {
      throw const DeskewRotateException(
        DeskewRotateErrorCode.invalidField,
        'failed plans must carry an errorCode',
      );
    }
    if (ok && errorCode != null) {
      throw const DeskewRotateException(
        DeskewRotateErrorCode.invalidField,
        'ok plans must not carry an errorCode',
      );
    }
    if (!ok && appliedFilter) {
      throw const DeskewRotateException(
        DeskewRotateErrorCode.invalidField,
        'failed plans must not apply a filter',
      );
    }
    if (appliedFilter) {
      if (!coreFilter.startsWith('rotate=')) {
        throw const DeskewRotateException(
          DeskewRotateErrorCode.invalidField,
          'applied coreFilter must be a rotate expression',
        );
      }
      if (!coreFilter.contains('a=PI*') ||
          !coreFilter.contains('/180') ||
          coreFilter.contains('transpose') ||
          coreFilter.contains('hflip') ||
          coreFilter.contains('vflip') ||
          coreFilter.contains('setpts') ||
          coreFilter.contains('atempo')) {
        throw const DeskewRotateException(
          DeskewRotateErrorCode.invalidField,
          'coreFilter must use the locked a=PI*<deg>/180 spelling and '
          'must not contain transpose, hflip, vflip, setpts, or atempo',
        );
      }
      if (!coreFilter.contains('ow=iw') || !coreFilter.contains('oh=ih')) {
        throw const DeskewRotateException(
          DeskewRotateErrorCode.invalidField,
          'coreFilter must keep the source size with ow=iw:oh=ih',
        );
      }
      if (expression.isEmpty ||
          !expression.startsWith('PI*') ||
          !expression.endsWith('/180')) {
        throw const DeskewRotateException(
          DeskewRotateErrorCode.invalidField,
          'angleExpression must be the locked PI*<deg>/180 spelling',
        );
      }
    } else if (coreFilter.contains('rotate=')) {
      throw const DeskewRotateException(
        DeskewRotateErrorCode.invalidField,
        'non-applied plans must not emit rotate=a=0',
      );
    }
    return DeskewRotatePlan._(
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
        deskewRotateMinDurationSeconds,
        deskewRotateMaxDurationSeconds,
      ),
      outputDurationSeconds: requireRange(
        outputDurationSeconds,
        'outputDurationSeconds',
        deskewRotateMinDurationSeconds,
        deskewRotateMaxDurationSeconds,
      ),
      requestedAngleDegrees: canonicalDouble(
        requestedAngleDegrees,
        'requestedAngleDegrees',
      ),
      appliedAngleDegrees: requireRange(
        appliedAngleDegrees,
        'appliedAngleDegrees',
        deskewRotateMinAngleDegrees,
        deskewRotateMaxAngleDegrees,
      ),
      appliedAngleRadians: canonicalDouble(
        appliedAngleRadians,
        'appliedAngleRadians',
      ),
      angleExpression: expression,
      fillColor: color,
      bilinear: bilinear,
      direction: direction,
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

  const DeskewRotatePlan._({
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
    required this.requestedAngleDegrees,
    required this.appliedAngleDegrees,
    required this.appliedAngleRadians,
    required this.angleExpression,
    required this.fillColor,
    required this.bilinear,
    required this.direction,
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
  final DeskewRotateRequest request;

  /// Bare `rotate=...` expression (empty when unused).
  final String coreFilter;

  /// Filter graph selected by [DeskewRotateRequest.intent].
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

  /// Source duration in seconds (unchanged by the rotate).
  final double sourceDurationSeconds;

  /// Output duration in seconds, always equal to the source duration.
  final double outputDurationSeconds;

  /// Angle requested by the caller, in degrees, before clamping.
  final double requestedAngleDegrees;

  /// Angle applied (or echoed) after clamping, in degrees.
  final double appliedAngleDegrees;

  /// Applied angle converted to radians for the plan summary only.
  ///
  /// The FFmpeg `a=` token never uses this decimal; it always uses
  /// the locked [angleExpression] spelling `PI*<deg>/180`.
  final double appliedAngleRadians;

  /// Locked FFmpeg `a=` expression, for example `PI*-1/180` for a
  /// +1° counterclockwise deskew. Empty when no rotate filter is
  /// emitted.
  final String angleExpression;

  /// FFmpeg `c=` fill token used for cut corners.
  final String fillColor;

  /// FFmpeg `bilinear` flag emitted on the rotate filter.
  final bool bilinear;

  /// Sign of [appliedAngleDegrees].
  final DeskewRotateDirection direction;

  /// Whether a pixel-changing filter was emitted.
  final bool appliedFilter;

  /// Whether the selected preset is report-only.
  final bool reportOnly;

  /// Whether pixels are guaranteed unchanged (empty graph).
  final bool pixelsUnchanged;

  /// Whether the plan is usable for delivery (false on
  /// [DeskewRotateErrorCode.invalidDeskewSpec]).
  final bool ok;

  /// Soft-failure code when [ok] is false; otherwise null.
  final DeskewRotateErrorCode? errorCode;

  /// Ordered FFmpeg filter names in the applied graph.
  final List<String> filterNames;

  /// Honesty statement (no forged horizon / EXIF detection).
  final String honesty;

  /// Structured warnings.
  final List<DeskewRotateWarning> warnings;

  /// Output width (same as source).
  int get width => request.width;

  /// Output height (same as source).
  int get height => request.height;

  /// Preset id for quick logging.
  String get presetId => request.preset.id;

  /// Clamped angle summary echoed even when the graph is empty.
  String get angleSummary =>
      'requested=${requestedAngleDegrees}deg, '
      'applied=${appliedAngleDegrees}deg '
      '(${angleExpression.isEmpty ? 'empty' : angleExpression}, '
      '${direction.id}), fill=$fillColor, bilinear=${bilinear ? 1 : 0}';

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
        'angleExpression': angleExpression,
        'angleSummary': angleSummary,
        'appliedAngleDegrees': appliedAngleDegrees,
        'appliedAngleRadians': appliedAngleRadians,
        'appliedFilter': appliedFilter,
        'bilinear': bilinear,
        'coreFilter': coreFilter,
        'direction': direction.id,
        'errorCode': errorCode?.name,
        'exportFilterGraph': exportFilterGraph,
        'exportPixelFormat': exportPixelFormat,
        'fillColor': fillColor,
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
        'requestedAngleDegrees': requestedAngleDegrees,
        'schemaVersion': deskewRotatePlanSchemaVersion,
        'sourceDurationSeconds': sourceDurationSeconds,
        'warnings': [for (final warning in warnings) warning.toJson()],
      };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a plan from JSON.
  factory DeskewRotatePlan.fromJson(Object? json, [String name = 'plan']) {
    final object = requireObject(json, name);
    final schema = requireInt(
      requireField(object, 'schemaVersion'),
      '$name.schemaVersion',
    );
    if (schema != deskewRotatePlanSchemaVersion) {
      throw DeskewRotateException(
        DeskewRotateErrorCode.invalidField,
        '$name.schemaVersion must be $deskewRotatePlanSchemaVersion, '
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
    return DeskewRotatePlan(
      request: DeskewRotateRequest.fromJson(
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
      requestedAngleDegrees: requireFinite(
        requireField(object, 'requestedAngleDegrees'),
        '$name.requestedAngleDegrees',
      ),
      appliedAngleDegrees: requireFinite(
        requireField(object, 'appliedAngleDegrees'),
        '$name.appliedAngleDegrees',
      ),
      appliedAngleRadians: requireFinite(
        requireField(object, 'appliedAngleRadians'),
        '$name.appliedAngleRadians',
      ),
      angleExpression: requireString(
        requireField(object, 'angleExpression'),
        '$name.angleExpression',
      ),
      fillColor: requireNonEmptyString(
        requireField(object, 'fillColor'),
        '$name.fillColor',
      ),
      bilinear: requireBool(
        requireField(object, 'bilinear'),
        '$name.bilinear',
      ),
      direction: DeskewRotateDirection.fromId(
        requireNonEmptyString(
          requireField(object, 'direction'),
          '$name.direction',
        ),
        '$name.direction',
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
          DeskewRotateWarning.fromJson(
            warningJson[i],
            '$name.warnings[$i]',
          ),
      ],
    );
  }

  /// Human-readable Markdown rundown for workbench / E2E logs.
  String toMarkdown() {
    final buffer = StringBuffer()
      ..writeln('# Deskew-rotate plan')
      ..writeln()
      ..writeln('- Preset: `${request.preset.id}` (${request.preset.nameEn} / '
          '${request.preset.nameZh})')
      ..writeln('- Size: `${request.sizeToken}` (locked ow=iw:oh=ih)')
      ..writeln('- Source duration: `${sourceDurationSeconds.toStringAsFixed(3)}s` '
          '@ `${request.frameRate.toStringAsFixed(3)} fps`')
      ..writeln('- Output duration: `${outputDurationSeconds.toStringAsFixed(3)}s`')
      ..writeln('- Angle: `$angleSummary`')
      ..writeln('- Direction: `${direction.id}` (positive = counterclockwise)')
      ..writeln('- Locked a= spelling: `'
          '${angleExpression.isEmpty ? '(empty)' : 'a=$angleExpression'}`')
      ..writeln('- Fill color: `$fillColor`')
      ..writeln('- Bilinear: `$bilinear`')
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
      other is DeskewRotatePlan &&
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
      other.requestedAngleDegrees == requestedAngleDegrees &&
      other.appliedAngleDegrees == appliedAngleDegrees &&
      other.appliedAngleRadians == appliedAngleRadians &&
      other.angleExpression == angleExpression &&
      other.fillColor == fillColor &&
      other.bilinear == bilinear &&
      other.direction == direction &&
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
          requestedAngleDegrees,
          appliedAngleDegrees,
          appliedAngleRadians,
          angleExpression,
          fillColor,
          bilinear,
          direction,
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
    throw DeskewRotateException(
      DeskewRotateErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  if (value.contains('\u0000')) {
    throw DeskewRotateException(
      DeskewRotateErrorCode.invalidField,
      '$name must not contain NUL',
    );
  }
}

String _requireToken(String value, String name) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw DeskewRotateException(
      DeskewRotateErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  return trimmed;
}

DeskewRotateErrorCode _errorCodeFromName(String name, String field) {
  for (final value in DeskewRotateErrorCode.values) {
    if (value.name == name) {
      return value;
    }
  }
  throw DeskewRotateException(
    DeskewRotateErrorCode.invalidField,
    '$field "$name" is not a supported deskew-rotate error code',
  );
}
