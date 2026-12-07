/// Compiled motion finisher-bake plan, canonical JSON and Markdown.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'finisher_bake_enums.dart';
import 'finisher_bake_exceptions.dart';
import 'finisher_bake_json.dart';
import 'finisher_bake_preset.dart';
import 'finisher_bake_request.dart';

/// Schema version written into [MotionFinisherBakePlan] JSON.
const int motionFinisherBakePlanSchemaVersion = 1;

/// Honesty statement attached to every bake plan.
const String motionFinisherBakeHonesty =
    'Deterministic motion finisher-bake graph that chains already-landed '
    'in-package planners (SmartblurPlanner / DblurPlanner) by their locked '
    'short graphs. Intermediate pads use the mf0/mf1/… prefix; the final '
    'video pad is always [vout]. report_only, empty, and insufficient '
    'segment plans are skipped. When every segment is skipped the bake '
    'graph is empty (insufficientBakeSpec). Unknown or forbidden segment '
    'ids (including social_fit and any frame-count-changing operator) yield '
    'an empty graph (invalidBakeSpec). The default chain '
    'motion_bake_smartblur_mild is bit-identical to the Phase 35.01 mild '
    'smartblur export graph. This planner never hand-writes a second '
    'smartblur=/dblur= semantic, never emits enable=, never launches '
    'FFmpeg, and never substitutes gblur, avgblur, boxblur, or hqdn3d. '
    'Output size, frame rate, frame count and duration stay equal to the '
    'source. Package-local ids stay isolated from smartBlur*/p35-smartblur-* '
    'and directionalBlur*/p34-dblur-* workbench keys.';

/// One applied (non-skipped) segment contribution inside a bake plan.
final class MotionFinisherBakeAppliedSegment {
  /// Creates an applied segment record.
  factory MotionFinisherBakeAppliedSegment({
    required String segmentPresetId,
    required MotionFinisherBakeSegmentFamily family,
    required String coreFilter,
    required String body,
    required List<String> filterNames,
  }) {
    final id = segmentPresetId.trim();
    if (id.isEmpty) {
      throw const MotionFinisherBakeException(
        MotionFinisherBakeErrorCode.invalidField,
        'segmentPresetId must be a non-empty string',
      );
    }
    final core = coreFilter.trim();
    if (core.isEmpty) {
      throw const MotionFinisherBakeException(
        MotionFinisherBakeErrorCode.invalidField,
        'coreFilter must be a non-empty string',
      );
    }
    final trimmedBody = body.trim();
    if (trimmedBody.isEmpty) {
      throw const MotionFinisherBakeException(
        MotionFinisherBakeErrorCode.invalidField,
        'body must be a non-empty string',
      );
    }
    return MotionFinisherBakeAppliedSegment._(
      segmentPresetId: id,
      family: family,
      coreFilter: core,
      body: trimmedBody,
      filterNames: List<String>.unmodifiable(filterNames),
    );
  }

  const MotionFinisherBakeAppliedSegment._({
    required this.segmentPresetId,
    required this.family,
    required this.coreFilter,
    required this.body,
    required this.filterNames,
  });

  /// Original in-package planner preset id.
  final String segmentPresetId;

  /// Which planner produced this segment.
  final MotionFinisherBakeSegmentFamily family;

  /// Underlying planner `coreFilter` (no pads / format).
  final String coreFilter;

  /// Pad-free labeled body including trailing `format=…`.
  final String body;

  /// Filter names contributed by the underlying planner.
  final List<String> filterNames;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
        'body': body,
        'coreFilter': coreFilter,
        'family': family.id,
        'filterNames': filterNames,
        'segmentPresetId': segmentPresetId,
      };

  /// Restores an applied segment from JSON.
  factory MotionFinisherBakeAppliedSegment.fromJson(
    Object? json, [
    String name = 'segment',
  ]) {
    final object = requireObject(json, name);
    final names = requireList(
      requireField(object, 'filterNames'),
      '$name.filterNames',
    );
    return MotionFinisherBakeAppliedSegment(
      segmentPresetId: requireNonEmptyString(
        requireField(object, 'segmentPresetId'),
        '$name.segmentPresetId',
      ),
      family: MotionFinisherBakeSegmentFamily.fromId(
        requireNonEmptyString(requireField(object, 'family'), '$name.family'),
      ),
      coreFilter: requireNonEmptyString(
        requireField(object, 'coreFilter'),
        '$name.coreFilter',
      ),
      body: requireNonEmptyString(requireField(object, 'body'), '$name.body'),
      filterNames: [
        for (var i = 0; i < names.length; i++)
          requireNonEmptyString(names[i], '$name.filterNames[$i]'),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MotionFinisherBakeAppliedSegment &&
      other.segmentPresetId == segmentPresetId &&
      other.family == family &&
      other.coreFilter == coreFilter &&
      other.body == body &&
      _stringListEquals(other.filterNames, filterNames);

  @override
  int get hashCode => Object.hash(
        segmentPresetId,
        family,
        coreFilter,
        body,
        Object.hashAll(filterNames),
      );
}

/// A single structured warning attached to a bake plan.
final class MotionFinisherBakeWarning {
  /// Creates a warning with a stable [code] and human-readable [message].
  factory MotionFinisherBakeWarning({
    required MotionFinisherBakeWarningCode code,
    required String message,
  }) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw const MotionFinisherBakeException(
        MotionFinisherBakeErrorCode.invalidField,
        'message must be a non-empty string',
      );
    }
    return MotionFinisherBakeWarning._(code: code, message: trimmed);
  }

  const MotionFinisherBakeWarning._({
    required this.code,
    required this.message,
  });

  /// Machine-readable reason.
  final MotionFinisherBakeWarningCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {'code': code.id, 'message': message};

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a warning from JSON.
  factory MotionFinisherBakeWarning.fromJson(
    Object? json, [
    String name = 'warning',
  ]) {
    final object = requireObject(json, name);
    return MotionFinisherBakeWarning(
      code: MotionFinisherBakeWarningCode.fromId(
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
      other is MotionFinisherBakeWarning &&
      other.code == code &&
      other.message == message;

  @override
  int get hashCode => Object.hash(code, message);
}

/// Compiled, deterministic motion finisher-bake plan.
final class MotionFinisherBakePlan {
  /// Creates a plan after validating graphs, size and rates.
  factory MotionFinisherBakePlan({
    required MotionFinisherBakeRequest request,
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
    required List<MotionFinisherBakeAppliedSegment> appliedSegments,
    required List<String> skippedSegmentIds,
    required bool appliedFilter,
    required bool reportOnly,
    required bool pixelsUnchanged,
    required bool ok,
    required MotionFinisherBakeErrorCode? errorCode,
    required List<String> filterNames,
    required String honesty,
    required List<MotionFinisherBakeWarning> warnings,
  }) {
    if (reportOnly && appliedFilter) {
      throw const MotionFinisherBakeException(
        MotionFinisherBakeErrorCode.invalidField,
        'reportOnly plans must not apply a filter',
      );
    }
    if (appliedFilter &&
        (coreFilter.isEmpty ||
            filterGraph.isEmpty ||
            exportFilterGraph.isEmpty)) {
      throw const MotionFinisherBakeException(
        MotionFinisherBakeErrorCode.invalidField,
        'applied bake plans must include non-empty graphs',
      );
    }
    if (!appliedFilter &&
        (coreFilter.isNotEmpty ||
            filterGraph.isNotEmpty ||
            exportFilterGraph.isNotEmpty ||
            previewFilterGraph.isNotEmpty)) {
      throw const MotionFinisherBakeException(
        MotionFinisherBakeErrorCode.invalidField,
        'empty bake plans must not include filter graphs',
      );
    }
    if (appliedFilter && !filterGraph.endsWith('[$motionFinisherBakeOutputPad]')) {
      throw const MotionFinisherBakeException(
        MotionFinisherBakeErrorCode.invalidField,
        'applied bake filterGraph must end with [vout]',
      );
    }
    if (filterGraph.contains('enable=')) {
      throw const MotionFinisherBakeException(
        MotionFinisherBakeErrorCode.invalidField,
        'bake filterGraph must not contain enable=',
      );
    }
    for (final banned in ['gblur', 'avgblur', 'boxblur', 'hqdn3d']) {
      if (RegExp('(^|[,;\\[\\]])$banned(=|,|\\[|\$)').hasMatch(filterGraph) ||
          RegExp('(^|[,;\\[\\]])$banned(=|,|\\[|\$)')
              .hasMatch(exportFilterGraph)) {
        throw MotionFinisherBakeException(
          MotionFinisherBakeErrorCode.invalidField,
          'bake graphs must not contain $banned',
        );
      }
    }
    return MotionFinisherBakePlan._(
      request: request,
      coreFilter: coreFilter,
      filterGraph: filterGraph,
      exportFilterGraph: exportFilterGraph,
      previewFilterGraph: previewFilterGraph,
      outputPixelFormat: outputPixelFormat,
      exportPixelFormat: exportPixelFormat,
      previewPixelFormat: previewPixelFormat,
      sourceDurationSeconds: sourceDurationSeconds,
      outputDurationSeconds: outputDurationSeconds,
      sourceFrameRate: sourceFrameRate,
      outputFrameRate: outputFrameRate,
      sourceWidth: sourceWidth,
      sourceHeight: sourceHeight,
      outputWidth: outputWidth,
      outputHeight: outputHeight,
      appliedSegments: List<MotionFinisherBakeAppliedSegment>.unmodifiable(
        appliedSegments,
      ),
      skippedSegmentIds: List<String>.unmodifiable(skippedSegmentIds),
      appliedFilter: appliedFilter,
      reportOnly: reportOnly,
      pixelsUnchanged: pixelsUnchanged,
      ok: ok,
      errorCode: errorCode,
      filterNames: List<String>.unmodifiable(filterNames),
      honesty: honesty,
      warnings: List<MotionFinisherBakeWarning>.unmodifiable(warnings),
    );
  }

  const MotionFinisherBakePlan._({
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
    required this.appliedSegments,
    required this.skippedSegmentIds,
    required this.appliedFilter,
    required this.reportOnly,
    required this.pixelsUnchanged,
    required this.ok,
    required this.errorCode,
    required this.filterNames,
    required this.honesty,
    required this.warnings,
  });

  /// Original request.
  final MotionFinisherBakeRequest request;

  /// Joined underlying core filters (`;`-separated when multi-segment).
  final String coreFilter;

  /// Selected labeled bake graph (`filterGraph`).
  final String filterGraph;

  /// Export bake graph (`format=yuv420p` per segment).
  final String exportFilterGraph;

  /// Preview bake graph (`format=rgb24` per segment).
  final String previewFilterGraph;

  /// Pixel format of [filterGraph].
  final String outputPixelFormat;

  /// Export pixel format.
  final String exportPixelFormat;

  /// Preview pixel format.
  final String previewPixelFormat;

  /// Source duration in seconds.
  final double sourceDurationSeconds;

  /// Output duration in seconds (equal to source for this bake).
  final double outputDurationSeconds;

  /// Source frame rate.
  final double sourceFrameRate;

  /// Output frame rate (equal to source).
  final double outputFrameRate;

  /// Source width.
  final int sourceWidth;

  /// Source height.
  final int sourceHeight;

  /// Output width (equal to source).
  final int outputWidth;

  /// Output height (equal to source).
  final int outputHeight;

  /// Applied (non-skipped) segments in order.
  final List<MotionFinisherBakeAppliedSegment> appliedSegments;

  /// Segment ids that were skipped.
  final List<String> skippedSegmentIds;

  /// Whether a pixel-changing bake graph was emitted.
  final bool appliedFilter;

  /// Whether this plan is report-only.
  final bool reportOnly;

  /// Whether pixels are unchanged relative to the source plate.
  final bool pixelsUnchanged;

  /// Whether planning succeeded for an applied bake (or report-only).
  final bool ok;

  /// Stable error code when [ok] is false.
  final MotionFinisherBakeErrorCode? errorCode;

  /// Filter names present in the selected graph.
  final List<String> filterNames;

  /// Honesty statement.
  final String honesty;

  /// Structured warnings.
  final List<MotionFinisherBakeWarning> warnings;

  /// Bake preset id from the request.
  String get presetId => request.preset.id;

  /// Convenience width alias.
  int get width => outputWidth;

  /// Convenience height alias.
  int get height => outputHeight;

  /// Ordered segment ids from the request.
  List<String> get segmentPresetIds => request.segmentPresetIds;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
        'appliedFilter': appliedFilter,
        'appliedSegments': [
          for (final segment in appliedSegments) segment.toJson(),
        ],
        'coreFilter': coreFilter,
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
        'previewFilterGraph': previewFilterGraph,
        'previewPixelFormat': previewPixelFormat,
        'presetId': presetId,
        'reportOnly': reportOnly,
        'request': request.toJson(),
        'schemaVersion': motionFinisherBakePlanSchemaVersion,
        'segmentPresetIds': segmentPresetIds,
        'skippedSegmentIds': skippedSegmentIds,
        'sourceDurationSeconds': sourceDurationSeconds,
        'sourceFrameRate': sourceFrameRate,
        'sourceHeight': sourceHeight,
        'sourceWidth': sourceWidth,
        'warnings': [for (final warning in warnings) warning.toJson()],
      };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a plan from JSON.
  factory MotionFinisherBakePlan.fromJson(
    Object? json, [
    String name = 'plan',
  ]) {
    final object = requireObject(json, name);
    final applied = requireList(
      requireField(object, 'appliedSegments'),
      '$name.appliedSegments',
    );
    final skipped = requireList(
      requireField(object, 'skippedSegmentIds'),
      '$name.skippedSegmentIds',
    );
    final names = requireList(
      requireField(object, 'filterNames'),
      '$name.filterNames',
    );
    final warningItems = requireList(
      requireField(object, 'warnings'),
      '$name.warnings',
    );
    final errorRaw = object['errorCode'];
    MotionFinisherBakeErrorCode? errorCode;
    if (errorRaw != null) {
      final errorName = requireNonEmptyString(errorRaw, '$name.errorCode');
      errorCode = MotionFinisherBakeErrorCode.values.firstWhere(
        (value) => value.name == errorName,
        orElse: () => throw MotionFinisherBakeException(
          MotionFinisherBakeErrorCode.invalidField,
          '$name.errorCode "$errorName" is not supported',
        ),
      );
    }
    return MotionFinisherBakePlan(
      request: MotionFinisherBakeRequest.fromJson(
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
      appliedSegments: [
        for (var i = 0; i < applied.length; i++)
          MotionFinisherBakeAppliedSegment.fromJson(
            applied[i],
            '$name.appliedSegments[$i]',
          ),
      ],
      skippedSegmentIds: [
        for (var i = 0; i < skipped.length; i++)
          requireNonEmptyString(skipped[i], '$name.skippedSegmentIds[$i]'),
      ],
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
      errorCode: errorCode,
      filterNames: [
        for (var i = 0; i < names.length; i++)
          requireNonEmptyString(names[i], '$name.filterNames[$i]'),
      ],
      honesty: requireNonEmptyString(
        requireField(object, 'honesty'),
        '$name.honesty',
      ),
      warnings: [
        for (var i = 0; i < warningItems.length; i++)
          MotionFinisherBakeWarning.fromJson(
            warningItems[i],
            '$name.warnings[$i]',
          ),
      ],
    );
  }

  /// Short Markdown summary for operator logs.
  String toMarkdown() {
    final buffer = StringBuffer()
      ..writeln('# Motion finisher bake plan')
      ..writeln('- Preset: `$presetId`')
      ..writeln('- OK: `$ok`')
      ..writeln('- Error: `${errorCode?.name ?? '(none)'}`')
      ..writeln('- Applied: `$appliedFilter`')
      ..writeln('- Report only: `$reportOnly`')
      ..writeln('- Segments: `${segmentPresetIds.join(', ')}`')
      ..writeln(
        '- Applied segments: `${[
          for (final segment in appliedSegments) segment.segmentPresetId,
        ].join(', ')}`',
      )
      ..writeln('- Skipped: `${skippedSegmentIds.join(', ')}`')
      ..writeln('- Size: `${outputWidth}x$outputHeight`')
      ..writeln('- Frame rate: `$outputFrameRate`')
      ..writeln('- Duration: `$outputDurationSeconds`')
      ..writeln(
        '- Core filter: `${coreFilter.isEmpty ? '(empty)' : coreFilter}`',
      )
      ..writeln(
        '- Filter graph: `${filterGraph.isEmpty ? '(empty)' : filterGraph}`',
      );
    return buffer.toString();
  }

  @override
  bool operator ==(Object other) =>
      other is MotionFinisherBakePlan &&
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
      _appliedEquals(other.appliedSegments, appliedSegments) &&
      _stringListEquals(other.skippedSegmentIds, skippedSegmentIds) &&
      other.appliedFilter == appliedFilter &&
      other.reportOnly == reportOnly &&
      other.pixelsUnchanged == pixelsUnchanged &&
      other.ok == ok &&
      other.errorCode == errorCode &&
      _stringListEquals(other.filterNames, filterNames) &&
      other.honesty == honesty &&
      _warningEquals(other.warnings, warnings);

  @override
  int get hashCode => Object.hashAll([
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
        sourceFrameRate,
        outputFrameRate,
        sourceWidth,
        sourceHeight,
        outputWidth,
        outputHeight,
        Object.hashAll(appliedSegments),
        Object.hashAll(skippedSegmentIds),
        appliedFilter,
        reportOnly,
        pixelsUnchanged,
        ok,
        errorCode,
        Object.hashAll(filterNames),
        honesty,
        Object.hashAll(warnings),
      ]);
}

bool _stringListEquals(List<String> a, List<String> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}

bool _appliedEquals(
  List<MotionFinisherBakeAppliedSegment> a,
  List<MotionFinisherBakeAppliedSegment> b,
) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}

bool _warningEquals(
  List<MotionFinisherBakeWarning> a,
  List<MotionFinisherBakeWarning> b,
) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
