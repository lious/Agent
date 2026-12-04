/// Deterministic FFmpeg bwdif / yadif graph compiler.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'deinterlace_enums.dart';
import 'deinterlace_plan.dart';
import 'deinterlace_preset.dart';
import 'deinterlace_request.dart';

/// Compiles a [DeinterlaceRequest] into deterministic preview and
/// export FFmpeg filter graphs.
///
/// The compiler never launches FFmpeg, never invents a field-order
/// detection timestamp, and never emits blur or denoise filters as a
/// substitute for deinterlace. Built-in repair presets prefer `bwdif`
/// with `mode=send_frame` so duration and frame rate match the source.
/// Repeated calls with equal input are byte-identical. Web-safe: no
/// `dart:io`.
final class DeinterlacePlanner {
  /// Creates a stateless planner.
  const DeinterlacePlanner();

  /// Delivery pixel format written at the end of the export graph.
  static const exportPixelFormat = 'yuv420p';

  /// Preview working pixel format.
  static const previewPixelFormat = 'rgb24';

  /// Compiles [request] into a deterministic [DeinterlacePlan].
  DeinterlacePlan plan(DeinterlaceRequest request) {
    final warnings = <DeinterlaceWarning>[];
    final preset = request.preset;
    final parity = request.effectiveParity;
    final deint = request.effectiveDeint;

    if (preset.reportOnly) {
      warnings.add(
        DeinterlaceWarning(
          code: DeinterlaceWarningCode.reportOnlyEmpty,
          message:
              'report_only emits an empty filter graph; pixels stay unchanged.',
        ),
      );
      if (!request.interlacedDeclared) {
        warnings.add(
          DeinterlaceWarning(
            code: DeinterlaceWarningCode.interlacedUndeclared,
            message:
                'Caller did not declare the source as interlaced; '
                'report_only still emits an empty graph and does not '
                'forge a field-order detection timestamp.',
          ),
        );
      }
      return _emptyPlan(request, warnings);
    }

    if (!request.interlacedDeclared) {
      warnings.add(
        DeinterlaceWarning(
          code: DeinterlaceWarningCode.interlacedUndeclared,
          message:
              'Caller did not declare the source as interlaced; the '
              'repair preset still emits a deterministic ${preset.engine.id} '
              'graph from the preset/parity hint and does not forge a '
              'detection timestamp.',
        ),
      );
    }
    if (request.fieldParity != null &&
        request.fieldParity != preset.parity) {
      warnings.add(
        DeinterlaceWarning(
          code: DeinterlaceWarningCode.parityOverride,
          message:
              'Request parity ${request.fieldParity!.id} overrides preset '
              'parity ${preset.parity.id}.',
        ),
      );
    }
    if (request.deintMarkedOnly && preset.deint != DeinterlaceDeint.interlaced) {
      warnings.add(
        DeinterlaceWarning(
          code: DeinterlaceWarningCode.deintMarkedOnly,
          message:
              'Request forced deint=interlaced; only frames marked '
              'interlaced will be processed.',
        ),
      );
    }

    final core = compileFilterExpression(
      engine: preset.engine,
      mode: preset.mode,
      parity: parity,
      deint: deint,
    );
    final exportGraph = '$core,format=$exportPixelFormat';
    final previewParts = <String>[core, 'format=$previewPixelFormat'];
    if (request.generatePreviewFrame) {
      previewParts.add('select=eq(n\\,${request.previewFrameIndex})');
    }
    final previewGraph = previewParts.join(',');
    final selected = request.intent == DeinterlaceOutputIntent.preview
        ? previewGraph
        : exportGraph;
    final outputFormat = request.intent == DeinterlaceOutputIntent.preview
        ? previewPixelFormat
        : exportPixelFormat;
    final names = <String>[
      preset.engine.id,
      'format',
      if (request.intent == DeinterlaceOutputIntent.preview &&
          request.generatePreviewFrame)
        'select',
    ];

    return DeinterlacePlan(
      request: request,
      coreFilter: core,
      filterGraph: selected,
      exportFilterGraph: exportGraph,
      previewFilterGraph: previewGraph,
      outputPixelFormat: outputFormat,
      exportPixelFormat: exportPixelFormat,
      previewPixelFormat: previewPixelFormat,
      outputDurationSeconds: request.durationSeconds,
      engine: preset.engine,
      mode: preset.mode,
      parity: parity,
      deint: deint,
      appliedFilter: true,
      reportOnly: false,
      pixelsUnchanged: false,
      filterNames: names,
      honesty: deinterlaceHonesty,
      warnings: warnings,
    );
  }

  /// Convenience: plan one of the four built-in presets by id.
  DeinterlacePlan planPreset(
    String presetId, {
    required int width,
    required int height,
    double durationSeconds = 1.0,
    double frameRate = 30.0,
    bool interlacedDeclared = true,
    DeinterlaceParity? fieldParity,
    bool deintMarkedOnly = false,
    DeinterlaceOutputIntent intent = DeinterlaceOutputIntent.export,
  }) {
    return plan(
      DeinterlaceRequest(
        preset: DeinterlacePreset.byId(presetId),
        width: width,
        height: height,
        durationSeconds: durationSeconds,
        frameRate: frameRate,
        interlacedDeclared: interlacedDeclared,
        fieldParity: fieldParity,
        deintMarkedOnly: deintMarkedOnly,
        intent: intent,
      ),
    );
  }
}

DeinterlacePlan _emptyPlan(
  DeinterlaceRequest request,
  List<DeinterlaceWarning> warnings,
) {
  return DeinterlacePlan(
    request: request,
    coreFilter: '',
    filterGraph: '',
    exportFilterGraph: '',
    previewFilterGraph: '',
    outputPixelFormat: request.intent == DeinterlaceOutputIntent.preview
        ? DeinterlacePlanner.previewPixelFormat
        : DeinterlacePlanner.exportPixelFormat,
    exportPixelFormat: DeinterlacePlanner.exportPixelFormat,
    previewPixelFormat: DeinterlacePlanner.previewPixelFormat,
    outputDurationSeconds: request.durationSeconds,
    engine: request.preset.engine,
    mode: request.preset.mode,
    parity: request.effectiveParity,
    deint: request.effectiveDeint,
    appliedFilter: false,
    reportOnly: true,
    pixelsUnchanged: true,
    filterNames: const <String>[],
    honesty: deinterlaceHonesty,
    warnings: warnings,
  );
}
