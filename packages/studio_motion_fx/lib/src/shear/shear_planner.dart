/// Deterministic FFmpeg keep-size shear graph compiler.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'shear_enums.dart';
import 'shear_exceptions.dart';
import 'shear_plan.dart';
import 'shear_preset.dart';
import 'shear_request.dart';

/// Compiles a [ShearRequest] into deterministic preview and export
/// FFmpeg filter graphs.
///
/// The compiler never launches FFmpeg, never invents automatic skew
/// detection, never reads a stabilization rolling-shutter field, and
/// never emits `rotate`, `perspective`, `pad`, `crop`, or `setsar`
/// as a substitute for keep-size shear. Locked options are explicit
/// `shx`, `shy`, `fillcolor` and `interp` (never the `c` alias, never
/// a bare `shear`, never `enable=`). A missing declaration, both
/// factors equal to zero, an out-of-range factor, an illegal
/// `interp` / `fillcolor`, and `report_only` emit an empty graph.
/// Repeated calls with equal input are byte-identical. Web-safe: no
/// `dart:io`.
final class ShearPlanner {
  /// Creates a stateless planner.
  const ShearPlanner();

  /// Delivery pixel format written at the end of the export graph.
  static const exportPixelFormat = 'yuv420p';

  /// Preview working pixel format.
  static const previewPixelFormat = 'rgb24';

  /// Compiles [request] into a deterministic [ShearPlan].
  ShearPlan plan(ShearRequest request) {
    final warnings = <ShearWarning>[];
    final preset = request.preset;
    final shx = request.effectiveShx;
    final shy = request.effectiveShy;
    final fillColor = request.effectiveFillColor;
    final interpolationToken = request.effectiveInterpolationToken;
    final interpolation = request.effectiveInterpolation;

    if (preset.reportOnly) {
      warnings.add(
        ShearWarning(
          code: ShearWarningCode.reportOnlyEmpty,
          message:
              'report_only emits an empty filter graph; pixels, the '
              'frame count and the frame rate stay unchanged. Echoed '
              'declaration: shx=${formatShearFactor(shx)}, '
              'shy=${formatShearFactor(shy)}, fillcolor=$fillColor, '
              'interp=$interpolationToken on ${request.sizeToken}.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        shx: shx,
        shy: shy,
        fillColor: fillColor,
        interpolationToken: interpolationToken,
        interpolation: interpolation,
        reportOnly: true,
        ok: true,
        errorCode: null,
      );
    }

    if (request.hasZeroFactors) {
      warnings.add(
        ShearWarning(
          code: ShearWarningCode.insufficientShearSpec,
          message:
              'A complete keep-size shear declaration requires a '
              'non-zero shx or shy in [-2, 2]. shx=0 and shy=0 yield '
              'an empty graph; a bare shear and a zero-factor shear '
              'graph are not emitted, because zero-factor shear is '
              'not identity on this host. Echoed frame: '
              '${request.sizeToken}, shx=${formatShearFactor(shx)}, '
              'shy=${formatShearFactor(shy)}, fillcolor=$fillColor, '
              'interp=$interpolationToken.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        shx: shx,
        shy: shy,
        fillColor: fillColor,
        interpolationToken: interpolationToken,
        interpolation: interpolation,
        reportOnly: false,
        ok: false,
        errorCode: ShearErrorCode.insufficientShearSpec,
      );
    }

    if (!request.hasInRangeFactors ||
        !request.hasLegalFillColor ||
        !request.hasLegalInterpolation) {
      final reason = !request.hasInRangeFactors
          ? 'shx=${formatShearFactor(shx)} or '
                'shy=${formatShearFactor(shy)} is outside [-2, 2]'
          : !request.hasLegalInterpolation
          ? 'interp="$interpolationToken" is not bilinear or nearest'
          : 'fillcolor="$fillColor" is not a legal FFmpeg color token';
      warnings.add(
        ShearWarning(
          code: ShearWarningCode.invalidShearSpec,
          message:
              '$reason. The graph is empty; factors are not clamped '
              'and illegal options are not rewritten. Echoed frame: '
              '${request.sizeToken}, shx=${formatShearFactor(shx)}, '
              'shy=${formatShearFactor(shy)}, fillcolor=$fillColor, '
              'interp=$interpolationToken.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        shx: shx,
        shy: shy,
        fillColor: fillColor,
        interpolationToken: interpolationToken,
        interpolation: interpolation,
        reportOnly: false,
        ok: false,
        errorCode: ShearErrorCode.invalidShearSpec,
      );
    }

    if (request.hasDeclarationOverride) {
      warnings.add(
        ShearWarning(
          code: ShearWarningCode.declarationOverride,
          message:
              'Request declaration overrides the preset '
              '(preset shx=${formatShearFactor(preset.shx)}, '
              'shy=${formatShearFactor(preset.shy)}, '
              'fillcolor=${preset.fillColor}, '
              'interp=${preset.interpolationToken}). The graph honours '
              'the caller declaration and does not auto-detect skew.',
        ),
      );
    }

    final core = compileShearCore(
      shx: shx,
      shy: shy,
      fillColor: fillColor,
      interpolation: interpolation!,
    );
    final exportGraph = compileShearGraph(
      shx: shx,
      shy: shy,
      fillColor: fillColor,
      interpolation: interpolation,
      pixelFormat: exportPixelFormat,
    );
    final previewGraph = compileShearGraph(
      shx: shx,
      shy: shy,
      fillColor: fillColor,
      interpolation: interpolation,
      pixelFormat: previewPixelFormat,
      selectPreviewFrame: request.generatePreviewFrame,
      previewFrameIndex: request.previewFrameIndex,
    );
    final selected = request.intent == ShearOutputIntent.preview
        ? previewGraph
        : exportGraph;
    final outputFormat = request.intent == ShearOutputIntent.preview
        ? previewPixelFormat
        : exportPixelFormat;
    final names = <String>[
      'shear',
      'format',
      if (request.intent == ShearOutputIntent.preview &&
          request.generatePreviewFrame)
        'select',
    ];

    return ShearPlan(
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
      shx: shx,
      shy: shy,
      fillColor: fillColor,
      interpolationToken: interpolationToken,
      interpolation: interpolation,
      appliedFilter: true,
      reportOnly: false,
      pixelsUnchanged: false,
      ok: true,
      errorCode: null,
      filterNames: names,
      honesty: shearHonesty,
      warnings: warnings,
    );
  }

  /// Convenience: plan one of the built-in presets by id.
  ShearPlan planPreset(
    String presetId, {
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 24.0,
    double? shx,
    double? shy,
    String? fillColor,
    String? interpolation,
    ShearOutputIntent intent = ShearOutputIntent.export,
  }) {
    return plan(
      ShearRequest(
        preset: ShearPreset.byId(presetId),
        width: width,
        height: height,
        durationSeconds: durationSeconds,
        frameRate: frameRate,
        shx: shx,
        shy: shy,
        fillColor: fillColor,
        interpolation: interpolation,
        intent: intent,
      ),
    );
  }
}

ShearPlan _emptyPlan({
  required ShearRequest request,
  required List<ShearWarning> warnings,
  required double shx,
  required double shy,
  required String fillColor,
  required String interpolationToken,
  required ShearInterpolation? interpolation,
  required bool reportOnly,
  required bool ok,
  required ShearErrorCode? errorCode,
}) {
  return ShearPlan(
    request: request,
    coreFilter: '',
    filterGraph: '',
    exportFilterGraph: '',
    previewFilterGraph: '',
    outputPixelFormat: request.intent == ShearOutputIntent.preview
        ? ShearPlanner.previewPixelFormat
        : ShearPlanner.exportPixelFormat,
    exportPixelFormat: ShearPlanner.exportPixelFormat,
    previewPixelFormat: ShearPlanner.previewPixelFormat,
    sourceDurationSeconds: request.durationSeconds,
    outputDurationSeconds: request.durationSeconds,
    sourceFrameRate: request.frameRate,
    outputFrameRate: request.frameRate,
    sourceWidth: request.width,
    sourceHeight: request.height,
    outputWidth: request.width,
    outputHeight: request.height,
    shx: shx,
    shy: shy,
    fillColor: fillColor,
    interpolationToken: interpolationToken,
    interpolation: interpolation,
    appliedFilter: false,
    reportOnly: reportOnly,
    pixelsUnchanged: true,
    ok: ok,
    errorCode: errorCode,
    filterNames: const [],
    honesty: shearHonesty,
    warnings: warnings,
  );
}
