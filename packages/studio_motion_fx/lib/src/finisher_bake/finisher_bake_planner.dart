/// Deterministic motion finisher-bake graph compiler.
/// Web-safe pure Dart: no dart IO imports.
library;

import '../dblur/dblur.dart';
import '../smartblur/smartblur.dart';
import 'finisher_bake_enums.dart';
import 'finisher_bake_exceptions.dart';
import 'finisher_bake_plan.dart';
import 'finisher_bake_preset.dart';
import 'finisher_bake_request.dart';

/// Compiles a [MotionFinisherBakeRequest] into a deterministic bake graph.
///
/// The compiler only chains already-landed in-package planners
/// ([SmartblurPlanner], [DblurPlanner]). It never hand-writes a second
/// `smartblur=` / `dblur=` semantic, never launches FFmpeg, never emits
/// `enable=`, and never substitutes `gblur` / `avgblur` / `boxblur` /
/// `hqdn3d`. Skipped segments do not consume pads. Web-safe: no `dart:io`.
final class MotionFinisherBakePlanner {
  /// Creates a planner with optional underlying planner overrides (tests).
  const MotionFinisherBakePlanner({
    this.smartblurPlanner = const SmartblurPlanner(),
    this.dblurPlanner = const DblurPlanner(),
  });

  /// Underlying keep-edge soft blur planner.
  final SmartblurPlanner smartblurPlanner;

  /// Underlying keep-size directional blur planner.
  final DblurPlanner dblurPlanner;

  /// Delivery pixel format written at the end of each export segment.
  static const exportPixelFormat = 'yuv420p';

  /// Preview working pixel format.
  static const previewPixelFormat = 'rgb24';

  /// Compiles [request] into a deterministic [MotionFinisherBakePlan].
  MotionFinisherBakePlan plan(MotionFinisherBakeRequest request) {
    final warnings = <MotionFinisherBakeWarning>[];
    final skipped = <String>[];
    final applied = <MotionFinisherBakeAppliedSegment>[];

    if (request.preset.reportOnly) {
      warnings.add(
        MotionFinisherBakeWarning(
          code: MotionFinisherBakeWarningCode.reportOnlySkipped,
          message:
              'report_only bake preset emits an empty filter graph; pixels, '
              'the frame count and the frame rate stay unchanged on '
              '${request.sizeToken}.',
        ),
      );
      for (final id in request.segmentPresetIds) {
        skipped.add(id);
      }
      return _emptyPlan(
        request: request,
        warnings: warnings,
        skippedSegmentIds: skipped,
        reportOnly: true,
        ok: true,
        errorCode: null,
      );
    }

    for (final rawId in request.segmentPresetIds) {
      final id = rawId.trim();
      MotionFinisherBakeSegmentFamily? family;
      try {
        family = tryResolveMotionFinisherBakeSegmentFamily(id);
      } on MotionFinisherBakeException catch (error) {
        if (error.code == MotionFinisherBakeErrorCode.invalidBakeSpec) {
          warnings.add(
            MotionFinisherBakeWarning(
              code: MotionFinisherBakeWarningCode.invalidBakeSpec,
              message: error.message,
            ),
          );
          return _emptyPlan(
            request: request,
            warnings: warnings,
            skippedSegmentIds: skipped,
            reportOnly: false,
            ok: false,
            errorCode: MotionFinisherBakeErrorCode.invalidBakeSpec,
          );
        }
        rethrow;
      }

      if (family == null) {
        skipped.add(id);
        warnings.add(
          MotionFinisherBakeWarning(
            code: MotionFinisherBakeWarningCode.reportOnlySkipped,
            message:
                'Skipped report_only segment `$id` (empty contribution; no pad).',
          ),
        );
        continue;
      }

      final segment = _planSegment(
        family: family,
        segmentId: id,
        request: request,
      );
      if (segment == null) {
        skipped.add(id);
        warnings.add(
          MotionFinisherBakeWarning(
            code: MotionFinisherBakeWarningCode.segmentSkipped,
            message:
                'Skipped segment `$id` because the underlying planner '
                'returned report_only, an empty graph, or an insufficient / '
                'invalid spec.',
          ),
        );
        continue;
      }
      applied.add(segment);
    }

    if (applied.isEmpty) {
      warnings.add(
        MotionFinisherBakeWarning(
          code: MotionFinisherBakeWarningCode.insufficientBakeSpec,
          message:
              'No applied motion finisher-bake segments remained after '
              'skipping report_only / empty / insufficient plans on '
              '${request.sizeToken}. The bake graph is empty.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        skippedSegmentIds: skipped,
        reportOnly: false,
        ok: false,
        errorCode: MotionFinisherBakeErrorCode.insufficientBakeSpec,
      );
    }

    final exportGraph = compileMotionFinisherBakeGraph(
      segments: applied,
      pixelFormat: exportPixelFormat,
    );
    final previewGraph = compileMotionFinisherBakeGraph(
      segments: applied,
      pixelFormat: previewPixelFormat,
    );
    final selected = request.intent == MotionFinisherBakeOutputIntent.preview
        ? previewGraph
        : exportGraph;
    final outputFormat =
        request.intent == MotionFinisherBakeOutputIntent.preview
            ? previewPixelFormat
            : exportPixelFormat;
    final names = <String>[
      for (final segment in applied) ...segment.filterNames,
    ];
    final core = applied.map((segment) => segment.coreFilter).join(';');

    return MotionFinisherBakePlan(
      request: request,
      coreFilter: core,
      filterGraph: selected,
      exportFilterGraph: exportGraph,
      previewFilterGraph: previewGraph,
      outputPixelFormat: outputFormat,
      exportPixelFormat: exportPixelFormat,
      previewPixelFormat: previewPixelFormat,
      sourceDurationSeconds: request.durationSeconds,
      outputDurationSeconds: request.durationSeconds,
      sourceFrameRate: request.frameRate,
      outputFrameRate: request.frameRate,
      sourceWidth: request.width,
      sourceHeight: request.height,
      outputWidth: request.width,
      outputHeight: request.height,
      appliedSegments: applied,
      skippedSegmentIds: skipped,
      appliedFilter: true,
      reportOnly: false,
      pixelsUnchanged: false,
      ok: true,
      errorCode: null,
      filterNames: names,
      honesty: motionFinisherBakeHonesty,
      warnings: warnings,
    );
  }

  /// Convenience: plan one of the built-in bake presets by id.
  MotionFinisherBakePlan planPreset(
    String presetId, {
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 24.0,
    List<String>? segmentPresetIds,
    MotionFinisherBakeOutputIntent intent =
        MotionFinisherBakeOutputIntent.export,
  }) {
    return plan(
      MotionFinisherBakeRequest(
        preset: MotionFinisherBakePreset.byId(presetId),
        width: width,
        height: height,
        durationSeconds: durationSeconds,
        frameRate: frameRate,
        segmentPresetIds: segmentPresetIds,
        intent: intent,
      ),
    );
  }

  MotionFinisherBakeAppliedSegment? _planSegment({
    required MotionFinisherBakeSegmentFamily family,
    required String segmentId,
    required MotionFinisherBakeRequest request,
  }) {
    switch (family) {
      case MotionFinisherBakeSegmentFamily.smartblur:
        final plan = smartblurPlanner.planPreset(
          segmentId,
          width: request.width,
          height: request.height,
          durationSeconds: request.durationSeconds,
          frameRate: request.frameRate,
          intent: request.intent == MotionFinisherBakeOutputIntent.preview
              ? SmartblurOutputIntent.preview
              : SmartblurOutputIntent.export,
        );
        if (!plan.ok ||
            plan.reportOnly ||
            !plan.appliedFilter ||
            plan.filterGraph.isEmpty ||
            plan.coreFilter.isEmpty) {
          return null;
        }
        return MotionFinisherBakeAppliedSegment(
          segmentPresetId: segmentId,
          family: family,
          coreFilter: plan.coreFilter,
          body: extractMotionFinisherBakeBody(plan.exportFilterGraph),
          filterNames: plan.filterNames,
        );
      case MotionFinisherBakeSegmentFamily.dblur:
        final plan = dblurPlanner.planPreset(
          segmentId,
          width: request.width,
          height: request.height,
          durationSeconds: request.durationSeconds,
          frameRate: request.frameRate,
          intent: request.intent == MotionFinisherBakeOutputIntent.preview
              ? DblurOutputIntent.preview
              : DblurOutputIntent.export,
        );
        if (!plan.ok ||
            plan.reportOnly ||
            !plan.appliedFilter ||
            plan.filterGraph.isEmpty ||
            plan.coreFilter.isEmpty) {
          return null;
        }
        return MotionFinisherBakeAppliedSegment(
          segmentPresetId: segmentId,
          family: family,
          coreFilter: plan.coreFilter,
          body: extractMotionFinisherBakeBody(plan.exportFilterGraph),
          filterNames: plan.filterNames,
        );
    }
  }
}

MotionFinisherBakePlan _emptyPlan({
  required MotionFinisherBakeRequest request,
  required List<MotionFinisherBakeWarning> warnings,
  required List<String> skippedSegmentIds,
  required bool reportOnly,
  required bool ok,
  required MotionFinisherBakeErrorCode? errorCode,
}) {
  return MotionFinisherBakePlan(
    request: request,
    coreFilter: '',
    filterGraph: '',
    exportFilterGraph: '',
    previewFilterGraph: '',
    outputPixelFormat: request.intent == MotionFinisherBakeOutputIntent.preview
        ? MotionFinisherBakePlanner.previewPixelFormat
        : MotionFinisherBakePlanner.exportPixelFormat,
    exportPixelFormat: MotionFinisherBakePlanner.exportPixelFormat,
    previewPixelFormat: MotionFinisherBakePlanner.previewPixelFormat,
    sourceDurationSeconds: request.durationSeconds,
    outputDurationSeconds: request.durationSeconds,
    sourceFrameRate: request.frameRate,
    outputFrameRate: request.frameRate,
    sourceWidth: request.width,
    sourceHeight: request.height,
    outputWidth: request.width,
    outputHeight: request.height,
    appliedSegments: const [],
    skippedSegmentIds: skippedSegmentIds,
    appliedFilter: false,
    reportOnly: reportOnly,
    pixelsUnchanged: true,
    ok: ok,
    errorCode: errorCode,
    filterNames: const [],
    honesty: motionFinisherBakeHonesty,
    warnings: warnings,
  );
}

/// Strips `[0:v]` / `[vout]` labels from an underlying planner export graph.
String extractMotionFinisherBakeBody(String labeledGraph) {
  final trimmed = labeledGraph.trim();
  if (!trimmed.startsWith('[$motionFinisherBakeInputPad]') ||
      !trimmed.endsWith('[$motionFinisherBakeOutputPad]')) {
    throw MotionFinisherBakeException(
      MotionFinisherBakeErrorCode.invalidField,
      'underlying export graph must be labeled [0:v]…[vout], got: $trimmed',
    );
  }
  return trimmed.substring(
    motionFinisherBakeInputPad.length + 2,
    trimmed.length - (motionFinisherBakeOutputPad.length + 2),
  );
}

/// Rewrites applied segment bodies onto stable `mf*` pads ending in `[vout]`.
///
/// Each segment body is re-emitted with the requested [pixelFormat] replacing
/// a trailing `format=yuv420p` or `format=rgb24` from the underlying export
/// body when present. A single-segment chain keeps the exact Phase 35/34
/// labeled shape (`[0:v]…[vout]` with no intermediate pads).
String compileMotionFinisherBakeGraph({
  required List<MotionFinisherBakeAppliedSegment> segments,
  required String pixelFormat,
}) {
  if (segments.isEmpty) {
    return '';
  }
  final bodies = <String>[
    for (final segment in segments)
      _rewriteBodyPixelFormat(segment.body, pixelFormat),
  ];
  final buffer = StringBuffer();
  for (var i = 0; i < bodies.length; i++) {
    final input = i == 0
        ? '[$motionFinisherBakeInputPad]'
        : '[$motionFinisherBakePadPrefix${i - 1}]';
    final output = i == bodies.length - 1
        ? '[$motionFinisherBakeOutputPad]'
        : '[$motionFinisherBakePadPrefix$i]';
    if (i > 0) {
      buffer.write(';');
    }
    buffer
      ..write(input)
      ..write(bodies[i])
      ..write(output);
  }
  return buffer.toString();
}

String _rewriteBodyPixelFormat(String body, String pixelFormat) {
  const exportSuffix = ',format=yuv420p';
  const previewSuffix = ',format=rgb24';
  if (body.endsWith(exportSuffix)) {
    return '${body.substring(0, body.length - exportSuffix.length)},format=$pixelFormat';
  }
  if (body.endsWith(previewSuffix)) {
    return '${body.substring(0, body.length - previewSuffix.length)},format=$pixelFormat';
  }
  return '$body,format=$pixelFormat';
}
