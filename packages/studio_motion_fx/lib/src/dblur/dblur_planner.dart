/// Deterministic FFmpeg keep-size directional blur graph compiler.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dblur_enums.dart';
import 'dblur_exceptions.dart';
import 'dblur_plan.dart';
import 'dblur_preset.dart';
import 'dblur_request.dart';

/// Compiles a [DblurRequest] into deterministic preview and export
/// FFmpeg filter graphs.
///
/// The compiler never launches FFmpeg, never invents automatic
/// angle or radius detection, and never emits `gblur`, `avgblur`,
/// `boxblur`, `tmix`, or `mpdecimate` as a substitute for keep-size
/// directional blur. Locked options are explicit `angle`, `radius`
/// and `planes=15` (never a bare `dblur`, never `enable=`). A
/// missing radius, `radius=0`, an out-of-range angle or radius, and
/// `report_only` emit an empty graph. Repeated calls with equal
/// input are byte-identical. Web-safe: no `dart:io`.
final class DblurPlanner {
  /// Creates a stateless planner.
  const DblurPlanner();

  /// Delivery pixel format written at the end of the export graph.
  static const exportPixelFormat = 'yuv420p';

  /// Preview working pixel format.
  static const previewPixelFormat = 'rgb24';

  /// Compiles [request] into a deterministic [DblurPlan].
  DblurPlan plan(DblurRequest request) {
    final warnings = <DblurWarning>[];
    final preset = request.preset;
    final angle = request.effectiveAngle;
    final radius = request.effectiveRadius;
    final planes = request.effectivePlanes;

    if (preset.reportOnly) {
      warnings.add(
        DblurWarning(
          code: DblurWarningCode.reportOnlyEmpty,
          message:
              'report_only emits an empty filter graph; pixels, the '
              'frame count and the frame rate stay unchanged. Echoed '
              'declaration: angle=${formatDblurNumber(angle, 'angle')}, '
              'radius=${formatDblurNumber(radius, 'radius')}, '
              'planes=$planes on ${request.sizeToken}. A bare dblur is '
              'not emitted, because a bare dblur is not identity on '
              'this host.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        angle: angle,
        radius: radius,
        planes: planes,
        reportOnly: true,
        ok: true,
        errorCode: null,
      );
    }

    if (request.hasZeroRadius) {
      warnings.add(
        DblurWarning(
          code: DblurWarningCode.insufficientDblurSpec,
          message:
              'A complete keep-size dblur declaration requires a '
              'radius in (0, 8192]. A missing radius or radius=0 '
              'yields an empty graph; a bare dblur and a radius=0 '
              'graph are not emitted, because radius=0 is identity '
              'and cannot be claimed as an applied blur. Echoed '
              'frame: ${request.sizeToken}, '
              'angle=${formatDblurNumber(angle, 'angle')}, '
              'radius=${formatDblurNumber(radius, 'radius')}, '
              'planes=$planes.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        angle: angle,
        radius: radius,
        planes: planes,
        reportOnly: false,
        ok: false,
        errorCode: DblurErrorCode.insufficientDblurSpec,
      );
    }

    if (!request.hasInRangeDeclaration) {
      final reason = !request.hasInRangeAngle
          ? 'angle=${formatDblurNumber(angle, 'angle')} is outside [0, 360]'
          : 'radius=${formatDblurNumber(radius, 'radius')} is outside [0, 8192]';
      warnings.add(
        DblurWarning(
          code: DblurWarningCode.invalidDblurSpec,
          message:
              '$reason. The graph is empty; values are not clamped. '
              'Echoed frame: ${request.sizeToken}, '
              'angle=${formatDblurNumber(angle, 'angle')}, '
              'radius=${formatDblurNumber(radius, 'radius')}, '
              'planes=$planes.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        angle: angle,
        radius: radius,
        planes: planes,
        reportOnly: false,
        ok: false,
        errorCode: DblurErrorCode.invalidDblurSpec,
      );
    }

    if (request.hasDeclarationOverride) {
      warnings.add(
        DblurWarning(
          code: DblurWarningCode.declarationOverride,
          message:
              'Request declaration overrides the preset '
              '(preset angle=${formatDblurNumber(preset.angle, 'angle')}, '
              'radius=${formatDblurNumber(preset.radius, 'radius')}, '
              'planes=$dblurLockedPlanes). The graph honours the '
              'caller declaration and does not auto-detect angle or '
              'radius.',
        ),
      );
    }

    final core = compileDblurCore(angle: angle, radius: radius, planes: planes);
    final exportGraph = compileDblurGraph(
      angle: angle,
      radius: radius,
      planes: planes,
      pixelFormat: exportPixelFormat,
    );
    final previewGraph = compileDblurGraph(
      angle: angle,
      radius: radius,
      planes: planes,
      pixelFormat: previewPixelFormat,
      selectPreviewFrame: request.generatePreviewFrame,
      previewFrameIndex: request.previewFrameIndex,
    );
    final selected = request.intent == DblurOutputIntent.preview
        ? previewGraph
        : exportGraph;
    final outputFormat = request.intent == DblurOutputIntent.preview
        ? previewPixelFormat
        : exportPixelFormat;
    final names = <String>[
      'dblur',
      'format',
      if (request.intent == DblurOutputIntent.preview &&
          request.generatePreviewFrame)
        'select',
    ];

    return DblurPlan(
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
      angle: angle,
      radius: radius,
      planes: planes,
      appliedFilter: true,
      reportOnly: false,
      pixelsUnchanged: false,
      ok: true,
      errorCode: null,
      filterNames: names,
      honesty: dblurHonesty,
      warnings: warnings,
    );
  }

  /// Convenience: plan one of the built-in presets by id.
  DblurPlan planPreset(
    String presetId, {
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 24.0,
    double? angle,
    double? radius,
    DblurOutputIntent intent = DblurOutputIntent.export,
  }) {
    return plan(
      DblurRequest(
        preset: DblurPreset.byId(presetId),
        width: width,
        height: height,
        durationSeconds: durationSeconds,
        frameRate: frameRate,
        angle: angle,
        radius: radius,
        intent: intent,
      ),
    );
  }
}

DblurPlan _emptyPlan({
  required DblurRequest request,
  required List<DblurWarning> warnings,
  required double angle,
  required double radius,
  required int planes,
  required bool reportOnly,
  required bool ok,
  required DblurErrorCode? errorCode,
}) {
  return DblurPlan(
    request: request,
    coreFilter: '',
    filterGraph: '',
    exportFilterGraph: '',
    previewFilterGraph: '',
    outputPixelFormat: request.intent == DblurOutputIntent.preview
        ? DblurPlanner.previewPixelFormat
        : DblurPlanner.exportPixelFormat,
    exportPixelFormat: DblurPlanner.exportPixelFormat,
    previewPixelFormat: DblurPlanner.previewPixelFormat,
    sourceDurationSeconds: request.durationSeconds,
    outputDurationSeconds: request.durationSeconds,
    sourceFrameRate: request.frameRate,
    outputFrameRate: request.frameRate,
    sourceWidth: request.width,
    sourceHeight: request.height,
    outputWidth: request.width,
    outputHeight: request.height,
    angle: angle,
    radius: radius,
    planes: planes,
    appliedFilter: false,
    reportOnly: reportOnly,
    pixelsUnchanged: true,
    ok: ok,
    errorCode: errorCode,
    filterNames: const [],
    honesty: dblurHonesty,
    warnings: warnings,
  );
}
