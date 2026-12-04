/// Compiled keep-size directional blur plan, canonical JSON and Markdown.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dblur_enums.dart';
import 'dblur_exceptions.dart';
import 'dblur_json.dart';
import 'dblur_preset.dart';
import 'dblur_request.dart';

/// Schema version written into [DblurPlan] JSON.
const int dblurPlanSchemaVersion = 1;

/// Honesty statement attached to every plan: no forged angle
/// detection; empty graph when report-only, the radius is missing
/// or zero, or a value is out of range.
const String dblurHonesty =
    'Deterministic single-stream FFmpeg keep-size directional blur '
    'graph from the caller-declared angle (degrees, closed interval '
    '[0, 360]) and radius (closed interval [0, 8192]). Locked option '
    'order is angle, radius, planes; planes is always written as 15. '
    'The export graphs are '
    '[0:v]dblur=angle=0:radius=5:planes=15,format=yuv420p[vout], '
    '[0:v]dblur=angle=45:radius=5:planes=15,format=yuv420p[vout], '
    '[0:v]dblur=angle=90:radius=5:planes=15,format=yuv420p[vout], '
    'and '
    '[0:v]dblur=angle=45:radius=12:planes=15,format=yuv420p[vout]. '
    'All three keys are always written; a bare dblur and enable= are '
    'never emitted. Output size, frame rate, frame count and duration '
    'stay equal to the source. This planner does not invent automatic '
    'angle or radius detection, does not run FFmpeg, and never emits '
    'gblur, avgblur, boxblur, tmix, or mpdecimate as a substitute for '
    'keep-size dblur. report_only, a missing radius, and radius=0 emit '
    'an empty graph so a bare dblur (which is bit-identical to '
    'angle=45:radius=5:planes=15 on this host, and is not identity) '
    'cannot masquerade as report_only, and so radius=0 (which is '
    'identity) cannot be claimed as an applied blur. An out-of-range '
    'angle or radius also yields an empty graph (invalidDblurSpec) '
    'instead of clamping.';

/// A single structured warning attached to a plan.
final class DblurWarning {
  /// Creates a warning with a stable [code] and human-readable [message].
  factory DblurWarning({
    required DblurWarningCode code,
    required String message,
  }) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'message must be a non-empty string',
      );
    }
    return DblurWarning._(code: code, message: trimmed);
  }

  const DblurWarning._({required this.code, required this.message});

  /// Machine-readable reason.
  final DblurWarningCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {'code': code.id, 'message': message};

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a warning from JSON.
  factory DblurWarning.fromJson(Object? json, [String name = 'warning']) {
    final object = requireObject(json, name);
    return DblurWarning(
      code: DblurWarningCode.fromId(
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
      other is DblurWarning && other.code == code && other.message == message;

  @override
  int get hashCode => Object.hash(code, message);
}

/// Compiled, deterministic keep-size directional blur plan.
final class DblurPlan {
  /// Creates a plan after validating graphs, size and rates.
  factory DblurPlan({
    required DblurRequest request,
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
    required double angle,
    required double radius,
    required int planes,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required bool ok,
    required DblurErrorCode? errorCode,
    required List<String> filterNames,
    required String honesty,
    required List<DblurWarning> warnings,
  }) {
    final exportFmt = _requireToken(exportPixelFormat, 'exportPixelFormat');
    final previewFmt = _requireToken(previewPixelFormat, 'previewPixelFormat');
    final outputFmt = _requireToken(outputPixelFormat, 'outputPixelFormat');
    final honestyText = _requireToken(honesty, 'honesty');
    final finiteAngle = canonicalDouble(angle, 'angle');
    final finiteRadius = canonicalDouble(radius, 'radius');
    final srcW = requireIntRange(
      sourceWidth,
      'sourceWidth',
      dblurMinDimension,
      dblurMaxDimension,
    );
    final srcH = requireIntRange(
      sourceHeight,
      'sourceHeight',
      dblurMinDimension,
      dblurMaxDimension,
    );
    final outW = requireIntRange(
      outputWidth,
      'outputWidth',
      dblurMinDimension,
      dblurMaxDimension,
    );
    final outH = requireIntRange(
      outputHeight,
      'outputHeight',
      dblurMinDimension,
      dblurMaxDimension,
    );
    if (srcW.isOdd || srcH.isOdd || outW.isOdd || outH.isOdd) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'source and output width and height must be even',
      );
    }
    if (sourceWidth != request.width || sourceHeight != request.height) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'sourceWidth and sourceHeight must match the request',
      );
    }
    if (outputWidth != request.width || outputHeight != request.height) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'output width and height must stay equal to the source',
      );
    }
    if (reportOnly && appliedFilter) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'reportOnly plans must not apply a filter',
      );
    }
    if (appliedFilter == pixelsUnchanged) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'appliedFilter and pixelsUnchanged must disagree',
      );
    }
    if (!appliedFilter &&
        (coreFilter.isNotEmpty ||
            filterNames.isNotEmpty ||
            exportFilterGraph.isNotEmpty ||
            previewFilterGraph.isNotEmpty)) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'non-applied plans must emit empty filter graphs',
      );
    }
    if (!ok && errorCode == null) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'failed plans must carry an errorCode',
      );
    }
    if (ok && errorCode != null) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'successful plans must not carry an errorCode',
      );
    }
    if (appliedFilter) {
      if (finiteRadius == 0.0) {
        throw const DblurException(
          DblurErrorCode.invalidField,
          'applied plans must not emit a radius=0 dblur graph; '
          'radius=0 is identity and cannot be claimed as an applied blur',
        );
      }
      if (finiteAngle < dblurAngleMin ||
          finiteAngle > dblurAngleMax ||
          finiteRadius < dblurRadiusMin ||
          finiteRadius > dblurRadiusMax) {
        throw const DblurException(
          DblurErrorCode.invalidField,
          'applied plans must use angle in [0, 360] and radius in [0, 8192]',
        );
      }
      if (planes != dblurLockedPlanes) {
        throw const DblurException(
          DblurErrorCode.invalidField,
          'applied plans must write planes=15',
        );
      }
      _requireAppliedGraph(
        coreFilter,
        exportFilterGraph,
        previewFilterGraph,
        angle: finiteAngle,
        radius: finiteRadius,
        planes: planes,
      );
    }
    final duration = requireRange(
      sourceDurationSeconds,
      'sourceDurationSeconds',
      dblurMinDurationSeconds,
      dblurMaxDurationSeconds,
    );
    final outDuration = requireRange(
      outputDurationSeconds,
      'outputDurationSeconds',
      dblurMinDurationSeconds,
      dblurMaxDurationSeconds,
    );
    if (duration != request.durationSeconds) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'sourceDurationSeconds must match the request',
      );
    }
    if (outDuration != request.durationSeconds) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'outputDurationSeconds must stay equal to the source',
      );
    }
    final srcRate = requireRange(
      sourceFrameRate,
      'sourceFrameRate',
      dblurMinFrameRate,
      dblurMaxFrameRate,
    );
    final outRate = requireRange(
      outputFrameRate,
      'outputFrameRate',
      dblurMinFrameRate,
      dblurMaxFrameRate,
    );
    if (srcRate != request.frameRate) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'sourceFrameRate must match the request',
      );
    }
    if (outRate != request.frameRate) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'outputFrameRate must stay equal to the source',
      );
    }
    return DblurPlan._(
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
      angle: finiteAngle,
      radius: finiteRadius,
      planes: planes,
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

  const DblurPlan._({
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
    required this.angle,
    required this.radius,
    required this.planes,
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
  final DblurRequest request;

  /// `dblur=angle=…:radius=…:planes=15` core, or empty.
  final String coreFilter;

  /// Graph selected by [request.intent].
  final String filterGraph;

  /// Export graph (locked labeled `dblur` + `yuv420p`).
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

  /// Echoed `angle` (effective request / preset value).
  final double angle;

  /// Echoed `radius` (effective request / preset value).
  final double radius;

  /// Echoed `planes` (always 15).
  final int planes;

  /// Whether a pixel-changing dblur graph was emitted.
  final bool appliedFilter;

  /// Whether this plan came from the report-only preset.
  final bool reportOnly;

  /// Whether the rendered pixels are intended to stay unchanged.
  final bool pixelsUnchanged;

  /// Whether the request was accepted (empty report-only is still ok).
  final bool ok;

  /// Structured error when [ok] is false.
  final DblurErrorCode? errorCode;

  /// Ordered FFmpeg filter names in the applied graph.
  final List<String> filterNames;

  /// Honesty statement (no forged detection; bare dblur is not identity).
  final String honesty;

  /// Structured warnings.
  final List<DblurWarning> warnings;

  /// Planned output width (same as the source).
  int get width => outputWidth;

  /// Planned output height (same as the source).
  int get height => outputHeight;

  /// Preset id for quick logging.
  String get presetId => request.preset.id;

  /// `outputWidthxoutputHeight` token for logs and Markdown.
  String get outputSizeToken => '${outputWidth}x$outputHeight';

  /// Angle / radius / planes summary echoed even when the graph is empty.
  String get declarationSummary =>
      'angle=${formatDblurNumber(angle, 'angle')}, '
      'radius=${formatDblurNumber(radius, 'radius')}, '
      'planes=$planes, size=$outputSizeToken';

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'angle': angle,
    'appliedFilter': appliedFilter,
    'coreFilter': coreFilter,
    'declarationSummary': declarationSummary,
    'errorCode': errorCode?.name,
    'exportFilterGraph': exportFilterGraph,
    'exportPixelFormat': exportPixelFormat,
    'filterGraph': filterGraph,
    'filterNames': filterNames,
    'honesty': honesty,
    'ok': ok,
    'outputDurationSeconds': outputDurationSeconds,
    'outputFrameRate': outputFrameRate,
    'outputHeight': outputHeight,
    'outputPixelFormat': outputPixelFormat,
    'outputWidth': outputWidth,
    'pixelsUnchanged': pixelsUnchanged,
    'planes': planes,
    'previewFilterGraph': previewFilterGraph,
    'previewPixelFormat': previewPixelFormat,
    'radius': radius,
    'reportOnly': reportOnly,
    'request': request.toJson(),
    'schemaVersion': dblurPlanSchemaVersion,
    'sourceDurationSeconds': sourceDurationSeconds,
    'sourceFrameRate': sourceFrameRate,
    'sourceHeight': sourceHeight,
    'sourceWidth': sourceWidth,
    'warnings': [for (final warning in warnings) warning.toJson()],
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a plan from JSON.
  factory DblurPlan.fromJson(Object? json, [String name = 'plan']) {
    final object = requireObject(json, name);
    final schema = requireInt(
      requireField(object, 'schemaVersion'),
      '$name.schemaVersion',
    );
    if (schema != dblurPlanSchemaVersion) {
      throw DblurException(
        DblurErrorCode.invalidField,
        '$name.schemaVersion must be $dblurPlanSchemaVersion, got $schema',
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
    return DblurPlan(
      request: DblurRequest.fromJson(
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
      angle: requireFinite(requireField(object, 'angle'), '$name.angle'),
      radius: requireFinite(requireField(object, 'radius'), '$name.radius'),
      planes: requireInt(requireField(object, 'planes'), '$name.planes'),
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
          DblurWarning.fromJson(warningJson[i], '$name.warnings[$i]'),
      ],
    );
  }

  /// Human-readable Markdown rundown for workbench / E2E logs.
  String toMarkdown() {
    final buffer = StringBuffer()
      ..writeln('# Keep-size directional blur plan')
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
      other is DblurPlan &&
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
      other.angle == angle &&
      other.radius == radius &&
      other.planes == planes &&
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
      angle,
      radius,
      planes,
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
    throw DblurException(
      DblurErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  return trimmed;
}

DblurErrorCode _errorCodeFromName(String name, String field) {
  for (final code in DblurErrorCode.values) {
    if (code.name == name) {
      return code;
    }
  }
  throw DblurException(
    DblurErrorCode.invalidField,
    '$field "$name" is not a supported dblur error code',
  );
}

void _requireAppliedGraph(
  String coreFilter,
  String exportFilterGraph,
  String previewFilterGraph, {
  required double angle,
  required double radius,
  required int planes,
}) {
  final expectedCore = compileDblurCore(
    angle: angle,
    radius: radius,
    planes: planes,
  );
  if (coreFilter != expectedCore) {
    throw const DblurException(
      DblurErrorCode.invalidField,
      'applied coreFilter must be the locked three-key dblur expression',
    );
  }
  if (!coreFilter.startsWith('dblur=angle=')) {
    throw const DblurException(
      DblurErrorCode.invalidField,
      'applied coreFilter must start with dblur=angle=',
    );
  }
  for (final graph in [coreFilter, exportFilterGraph, previewFilterGraph]) {
    if (_containsForbiddenFilter(graph)) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'dblur graphs must not contain gblur, avgblur, boxblur, tmix, '
        'mpdecimate, enable=, or a bare dblur',
      );
    }
    if (!graph.contains('angle=') ||
        !graph.contains('radius=') ||
        !graph.contains('planes=')) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'applied graphs must write angle, radius and planes',
      );
    }
  }
  if (!exportFilterGraph.startsWith('[$dblurInputPad]') ||
      !exportFilterGraph.endsWith('[$dblurOutputPad]') ||
      !previewFilterGraph.startsWith('[$dblurInputPad]') ||
      !previewFilterGraph.endsWith('[$dblurOutputPad]')) {
    throw const DblurException(
      DblurErrorCode.invalidField,
      'applied labeled graphs must start at [0:v] and end at [vout]',
    );
  }
}

/// Returns true when [graph] contains a forbidden substitute or a bare dblur.
bool _containsForbiddenFilter(String graph) {
  if (graph.contains('enable=')) {
    return true;
  }
  if (RegExp(r'(^|[,;[\]])dblur(,|\[|$)').hasMatch(graph)) {
    return true;
  }
  final forbidden = RegExp(
    r'(^|[,;[\]])(gblur|avgblur|boxblur|tmix|mpdecimate)(=|,|\[|$)',
  );
  return forbidden.hasMatch(graph);
}
