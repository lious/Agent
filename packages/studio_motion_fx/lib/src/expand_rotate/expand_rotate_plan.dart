/// Compiled expand-rotate plan, canonical JSON and Markdown.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'expand_rotate_enums.dart';
import 'expand_rotate_exceptions.dart';
import 'expand_rotate_json.dart';
import 'expand_rotate_request.dart';

/// Schema version written into [ExpandRotatePlan] JSON.
const int expandRotatePlanSchemaVersion = 1;

/// Honesty statement attached to every plan: no forged horizon or
/// EXIF detection; empty graph when report-only, the angle is 0°,
/// or the angle is a right angle or beyond.
const String expandRotateHonesty =
    'Deterministic single-stream FFmpeg rotate expand graph from the '
    'caller-supplied angle in degrees. Caller-facing angles use the '
    'mathematical / visual convention (positive = counterclockwise). '
    'The locked a= spelling is PI*<ffmpeg_deg>/180 with '
    'ffmpeg_deg = -api_deg because FFmpeg 7.1.5 rotate treats a '
    'positive a as visual clockwise. Output size is the even '
    'axis-aligned bounding box ow=evenCeil(iw*|cos θ| + ih*|sin θ|), '
    'oh=evenCeil(iw*|sin θ| + ih*|cos θ|) written as decimal integer '
    'literals; this planner never emits rotw, roth, hypot, ow=iw or '
    'oh=ih. This planner does not invent horizon detection, does not '
    'read EXIF or gravity metadata, does not run FFmpeg, does not '
    'change playback rate, and never emits transpose, hflip, vflip, '
    'setpts or atempo, or a same-size cut-corner deskew, as a '
    'substitute for an expanding rotate. report_only and a 0 degree '
    'request emit an empty graph so a silent rotate=a=0 cannot '
    'masquerade as a completed expand-rotate. An absolute angle of '
    '90 degrees or more is rejected with '
    'right_angle_use_orientation_or_flip and is not clamped to 89 '
    'degrees or emitted as a swapped frame.';

/// A single structured warning attached to a plan.
final class ExpandRotateWarning {
  /// Creates a warning with a stable [code] and human-readable [message].
  factory ExpandRotateWarning({
    required ExpandRotateWarningCode code,
    required String message,
  }) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw const ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        'message must be a non-empty string',
      );
    }
    return ExpandRotateWarning._(code: code, message: trimmed);
  }

  const ExpandRotateWarning._({required this.code, required this.message});

  /// Machine-readable reason.
  final ExpandRotateWarningCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {'code': code.id, 'message': message};

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a warning from JSON.
  factory ExpandRotateWarning.fromJson(
    Object? json, [
    String name = 'warning',
  ]) {
    final object = requireObject(json, name);
    return ExpandRotateWarning(
      code: ExpandRotateWarningCode.fromId(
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
      other is ExpandRotateWarning &&
      other.code == code &&
      other.message == message;

  @override
  int get hashCode => Object.hash(code, message);
}

/// Compiled, deterministic expand-rotate plan.
final class ExpandRotatePlan {
  /// Creates a plan after validating graphs, size and angle.
  factory ExpandRotatePlan({
    required ExpandRotateRequest request,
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
    required double requestedAngleDegrees,
    required double appliedAngleDegrees,
    required double appliedAngleRadians,
    required String angleExpression,
    required String fillColor,
    required bool bilinear,
    required ExpandRotateDirection direction,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required bool ok,
    ExpandRotateErrorCode? errorCode,
    required List<String> filterNames,
    required String honesty,
    required List<ExpandRotateWarning> warnings,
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
    final color = requireExpandRotateFillColor(fillColor, 'fillColor');
    final srcW = requireIntRange(
      sourceWidth,
      'sourceWidth',
      expandRotateMinDimension,
      expandRotateMaxDimension,
    );
    final srcH = requireIntRange(
      sourceHeight,
      'sourceHeight',
      expandRotateMinDimension,
      expandRotateMaxDimension,
    );
    final outW = requireIntRange(
      outputWidth,
      'outputWidth',
      expandRotateMinDimension,
      expandRotateMaxOutputDimension,
    );
    final outH = requireIntRange(
      outputHeight,
      'outputHeight',
      expandRotateMinDimension,
      expandRotateMaxOutputDimension,
    );
    if (srcW.isOdd || srcH.isOdd || outW.isOdd || outH.isOdd) {
      throw const ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        'source and output width and height must be even',
      );
    }
    if (sourceWidth != request.width || sourceHeight != request.height) {
      throw const ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        'sourceWidth and sourceHeight must match the request',
      );
    }
    if (reportOnly && appliedFilter) {
      throw const ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        'reportOnly plans must not apply a filter',
      );
    }
    if (appliedFilter == pixelsUnchanged) {
      throw const ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        'appliedFilter and pixelsUnchanged must disagree',
      );
    }
    if (!appliedFilter &&
        (coreFilter.isNotEmpty ||
            filterNames.isNotEmpty ||
            exportFilterGraph.isNotEmpty ||
            previewFilterGraph.isNotEmpty)) {
      throw const ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        'non-applied plans must emit empty filter graphs',
      );
    }
    if (!ok && errorCode == null) {
      throw const ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        'failed plans must carry an errorCode',
      );
    }
    if (ok && errorCode != null) {
      throw const ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        'ok plans must not carry an errorCode',
      );
    }
    if (!ok && appliedFilter) {
      throw const ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        'failed plans must not apply a filter',
      );
    }
    if (appliedFilter) {
      if (!coreFilter.startsWith('rotate=')) {
        throw const ExpandRotateException(
          ExpandRotateErrorCode.invalidField,
          'applied coreFilter must be a rotate expression',
        );
      }
      if (!coreFilter.contains('a=PI*') ||
          !coreFilter.contains('/180') ||
          coreFilter.contains('transpose') ||
          coreFilter.contains('hflip') ||
          coreFilter.contains('vflip') ||
          coreFilter.contains('setpts') ||
          coreFilter.contains('atempo') ||
          coreFilter.contains('rotw') ||
          coreFilter.contains('roth') ||
          coreFilter.contains('hypot') ||
          coreFilter.contains('ow=iw') ||
          coreFilter.contains('oh=ih')) {
        throw const ExpandRotateException(
          ExpandRotateErrorCode.invalidField,
          'coreFilter must use the locked a=PI*<deg>/180 spelling, '
          'literal even ow/oh, and must not contain transpose, hflip, '
          'vflip, setpts, atempo, rotw, roth, hypot, ow=iw or oh=ih',
        );
      }
      if (!coreFilter.contains('ow=$outW') ||
          !coreFilter.contains('oh=$outH')) {
        throw const ExpandRotateException(
          ExpandRotateErrorCode.invalidField,
          'coreFilter must use the planned even ow/oh literals',
        );
      }
      if (expression.isEmpty ||
          !expression.startsWith('PI*') ||
          !expression.endsWith('/180')) {
        throw const ExpandRotateException(
          ExpandRotateErrorCode.invalidField,
          'angleExpression must be the locked PI*<deg>/180 spelling',
        );
      }
    } else if (coreFilter.contains('rotate=')) {
      throw const ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        'non-applied plans must not emit rotate=a=0',
      );
    }
    return ExpandRotatePlan._(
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
        expandRotateMinDurationSeconds,
        expandRotateMaxDurationSeconds,
      ),
      outputDurationSeconds: requireRange(
        outputDurationSeconds,
        'outputDurationSeconds',
        expandRotateMinDurationSeconds,
        expandRotateMaxDurationSeconds,
      ),
      sourceWidth: srcW,
      sourceHeight: srcH,
      outputWidth: outW,
      outputHeight: outH,
      requestedAngleDegrees: canonicalDouble(
        requestedAngleDegrees,
        'requestedAngleDegrees',
      ),
      appliedAngleDegrees: canonicalDouble(
        appliedAngleDegrees,
        'appliedAngleDegrees',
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

  const ExpandRotatePlan._({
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
  final ExpandRotateRequest request;

  /// Bare `rotate=...` expression (empty when unused).
  final String coreFilter;

  /// Filter graph selected by [ExpandRotateRequest.intent].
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

  /// Source width in pixels.
  final int sourceWidth;

  /// Source height in pixels.
  final int sourceHeight;

  /// Planned even output width (bounding box, or source when empty).
  final int outputWidth;

  /// Planned even output height (bounding box, or source when empty).
  final int outputHeight;

  /// Angle requested by the caller, in degrees, before accept / reject.
  final double requestedAngleDegrees;

  /// Angle applied (or echoed after reject), in degrees.
  final double appliedAngleDegrees;

  /// Applied angle converted to radians for the plan summary only.
  ///
  /// The FFmpeg `a=` token never uses this decimal; it always uses
  /// the locked [angleExpression] spelling `PI*<deg>/180`.
  final double appliedAngleRadians;

  /// Locked FFmpeg `a=` expression, for example `PI*-30/180` for a
  /// +30° counterclockwise expand-rotate. Empty when no rotate
  /// filter is emitted.
  final String angleExpression;

  /// FFmpeg `c=` fill token used for the expanded corners.
  final String fillColor;

  /// FFmpeg `bilinear` flag emitted on the rotate filter.
  final bool bilinear;

  /// Sign of [appliedAngleDegrees].
  final ExpandRotateDirection direction;

  /// Whether a pixel-changing filter was emitted.
  final bool appliedFilter;

  /// Whether the selected preset is report-only.
  final bool reportOnly;

  /// Whether pixels are guaranteed unchanged (empty graph).
  final bool pixelsUnchanged;

  /// Whether the plan is usable for delivery (false on
  /// [ExpandRotateErrorCode.rightAngleUseOrientationOrFlip]).
  final bool ok;

  /// Soft-failure code when [ok] is false; otherwise null.
  final ExpandRotateErrorCode? errorCode;

  /// Ordered FFmpeg filter names in the applied graph.
  final List<String> filterNames;

  /// Honesty statement (no forged horizon / EXIF detection).
  final String honesty;

  /// Structured warnings.
  final List<ExpandRotateWarning> warnings;

  /// Planned output width (even bounding box when a filter is applied).
  int get width => outputWidth;

  /// Planned output height (even bounding box when a filter is applied).
  int get height => outputHeight;

  /// Preset id for quick logging.
  String get presetId => request.preset.id;

  /// `outputWidthxoutputHeight` token for logs and Markdown.
  String get outputSizeToken => '${outputWidth}x$outputHeight';

  /// Angle and planned-size summary echoed even when the graph is empty.
  String get angleSummary =>
      'requested=${requestedAngleDegrees}deg, '
      'applied=${appliedAngleDegrees}deg '
      '(${angleExpression.isEmpty ? 'empty' : angleExpression}, '
      '${direction.id}), planned ${outputWidth}x$outputHeight, '
      'fill=$fillColor, bilinear=${bilinear ? 1 : 0}';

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
    'outputHeight': outputHeight,
    'outputPixelFormat': outputPixelFormat,
    'outputWidth': outputWidth,
    'pixelsUnchanged': pixelsUnchanged,
    'previewFilterGraph': previewFilterGraph,
    'previewPixelFormat': previewPixelFormat,
    'reportOnly': reportOnly,
    'request': request.toJson(),
    'requestedAngleDegrees': requestedAngleDegrees,
    'schemaVersion': expandRotatePlanSchemaVersion,
    'sourceDurationSeconds': sourceDurationSeconds,
    'sourceHeight': sourceHeight,
    'sourceWidth': sourceWidth,
    'warnings': [for (final warning in warnings) warning.toJson()],
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a plan from JSON.
  factory ExpandRotatePlan.fromJson(Object? json, [String name = 'plan']) {
    final object = requireObject(json, name);
    final schema = requireInt(
      requireField(object, 'schemaVersion'),
      '$name.schemaVersion',
    );
    if (schema != expandRotatePlanSchemaVersion) {
      throw ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        '$name.schemaVersion must be $expandRotatePlanSchemaVersion, '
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
    return ExpandRotatePlan(
      request: ExpandRotateRequest.fromJson(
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
      bilinear: requireBool(requireField(object, 'bilinear'), '$name.bilinear'),
      direction: ExpandRotateDirection.fromId(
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
          ExpandRotateWarning.fromJson(warningJson[i], '$name.warnings[$i]'),
      ],
    );
  }

  /// Human-readable Markdown rundown for workbench / E2E logs.
  String toMarkdown() {
    final buffer = StringBuffer()
      ..writeln('# Expand-rotate plan')
      ..writeln()
      ..writeln(
        '- Preset: `${request.preset.id}` (${request.preset.nameEn} / '
        '${request.preset.nameZh})',
      )
      ..writeln('- Source size: `${request.sizeToken}`')
      ..writeln(
        '- Planned output size: `$outputSizeToken` '
        '(even bounding-box literals)',
      )
      ..writeln(
        '- Source duration: `${sourceDurationSeconds.toStringAsFixed(3)}s` '
        '@ `${request.frameRate.toStringAsFixed(3)} fps`',
      )
      ..writeln(
        '- Output duration: `${outputDurationSeconds.toStringAsFixed(3)}s`',
      )
      ..writeln('- Angle: `$angleSummary`')
      ..writeln('- Direction: `${direction.id}` (positive = counterclockwise)')
      ..writeln(
        '- Locked a= spelling: `'
        '${angleExpression.isEmpty ? '(empty)' : 'a=$angleExpression'}`',
      )
      ..writeln('- Fill color: `$fillColor`')
      ..writeln('- Bilinear: `$bilinear`')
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
      other is ExpandRotatePlan &&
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
      sourceWidth,
      sourceHeight,
      outputWidth,
      outputHeight,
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
    throw ExpandRotateException(
      ExpandRotateErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  if (value.contains('\u0000')) {
    throw ExpandRotateException(
      ExpandRotateErrorCode.invalidField,
      '$name must not contain NUL',
    );
  }
}

String _requireToken(String value, String name) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw ExpandRotateException(
      ExpandRotateErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  return trimmed;
}

ExpandRotateErrorCode _errorCodeFromName(String name, String field) {
  for (final value in ExpandRotateErrorCode.values) {
    if (value.name == name) {
      return value;
    }
  }
  throw ExpandRotateException(
    ExpandRotateErrorCode.invalidField,
    '$field "$name" is not a supported expand-rotate error code',
  );
}
