/// Deterministic FFmpeg keep-edge soft blur graph compiler.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'smartblur_enums.dart';
import 'smartblur_exceptions.dart';
import 'smartblur_plan.dart';
import 'smartblur_preset.dart';
import 'smartblur_request.dart';

/// Compiles a [SmartblurRequest] into deterministic preview and export
/// FFmpeg filter graphs.
///
/// The compiler never launches FFmpeg, never invents automatic
/// radius or strength detection, and never emits `gblur`, `dblur`,
/// `boxblur`, `hqdn3d`, or `avgblur` as a substitute for keep-edge
/// soft blur. Locked options are explicit `lr`, `ls`, `lt`, `cr`,
/// `cs` and `ct` (never a bare `smartblur`, never `enable=`). A
/// missing strength, `ls=0`, an out-of-range option, and
/// `report_only` emit an empty graph. Repeated calls with equal
/// input are byte-identical. Web-safe: no `dart:io`.
final class SmartblurPlanner {
  /// Creates a stateless planner.
  const SmartblurPlanner();

  /// Delivery pixel format written at the end of the export graph.
  static const exportPixelFormat = 'yuv420p';

  /// Preview working pixel format.
  static const previewPixelFormat = 'rgb24';

  /// Compiles [request] into a deterministic [SmartblurPlan].
  SmartblurPlan plan(SmartblurRequest request) {
    final warnings = <SmartblurWarning>[];
    final preset = request.preset;
    final lr = request.effectiveLumaRadius;
    final ls = request.effectiveLumaStrength;
    final lt = request.effectiveLumaThreshold;
    final cr = request.effectiveChromaRadius;
    final cs = request.effectiveChromaStrength;
    final ct = request.effectiveChromaThreshold;

    if (preset.reportOnly) {
      warnings.add(
        SmartblurWarning(
          code: SmartblurWarningCode.reportOnlyEmpty,
          message:
              'report_only emits an empty filter graph; pixels, the '
              'frame count and the frame rate stay unchanged. Echoed '
              'declaration: lr=${formatSmartblurNumber(lr, 'lumaRadius')}, '
              'ls=${formatSmartblurNumber(ls, 'lumaStrength')}, '
              'lt=${formatSmartblurInt(lt)}, '
              'cr=${formatSmartblurNumber(cr, 'chromaRadius')}, '
              'cs=${formatSmartblurNumber(cs, 'chromaStrength')}, '
              'ct=${formatSmartblurInt(ct)} on ${request.sizeToken}. A '
              'bare smartblur is not emitted, because a bare smartblur '
              'is not identity on this host.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        lumaRadius: lr,
        lumaStrength: ls,
        lumaThreshold: lt,
        chromaRadius: cr,
        chromaStrength: cs,
        chromaThreshold: ct,
        reportOnly: true,
        ok: true,
        errorCode: null,
      );
    }

    // ls=0 is identity and wins over out-of-range when both apply.
    if (request.hasZeroLumaStrength) {
      warnings.add(
        SmartblurWarning(
          code: SmartblurWarningCode.insufficientSmartblurSpec,
          message:
              'A complete keep-edge smartblur declaration requires a '
              'luma strength in [-1, 1] excluding zero. A missing '
              'strength or ls=0 yields an empty graph; a bare '
              'smartblur and an ls=0 graph are not emitted, because '
              'ls=0 is identity and cannot be claimed as an applied '
              'blur. Echoed frame: ${request.sizeToken}, '
              'lr=${formatSmartblurNumber(lr, 'lumaRadius')}, '
              'ls=${formatSmartblurNumber(ls, 'lumaStrength')}, '
              'lt=${formatSmartblurInt(lt)}, '
              'cr=${formatSmartblurNumber(cr, 'chromaRadius')}, '
              'cs=${formatSmartblurNumber(cs, 'chromaStrength')}, '
              'ct=${formatSmartblurInt(ct)}.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        lumaRadius: lr,
        lumaStrength: ls,
        lumaThreshold: lt,
        chromaRadius: cr,
        chromaStrength: cs,
        chromaThreshold: ct,
        reportOnly: false,
        ok: false,
        errorCode: SmartblurErrorCode.insufficientSmartblurSpec,
      );
    }

    if (!request.hasInRangeDeclaration) {
      final reason = !request.hasInRangeLumaRadius
          ? 'lr=${formatSmartblurNumber(lr, 'lumaRadius')} is outside [0.1, 5]'
          : !request.hasInRangeLumaStrength
              ? 'ls=${formatSmartblurNumber(ls, 'lumaStrength')} is outside [-1, 1]'
              : !request.hasInRangeLumaThreshold
                  ? 'lt=${formatSmartblurInt(lt)} is outside [-30, 30]'
                  : !request.hasInRangeChromaRadius
                      ? 'cr=${formatSmartblurNumber(cr, 'chromaRadius')} is outside [-0.9, 5]'
                      : !request.hasInRangeChromaStrength
                          ? 'cs=${formatSmartblurNumber(cs, 'chromaStrength')} is outside [-2, 1]'
                          : 'ct=${formatSmartblurInt(ct)} is outside [-31, 30]';
      warnings.add(
        SmartblurWarning(
          code: SmartblurWarningCode.invalidSmartblurSpec,
          message:
              '$reason. The graph is empty; values are not clamped. '
              'Echoed frame: ${request.sizeToken}, '
              'lr=${formatSmartblurNumber(lr, 'lumaRadius')}, '
              'ls=${formatSmartblurNumber(ls, 'lumaStrength')}, '
              'lt=${formatSmartblurInt(lt)}, '
              'cr=${formatSmartblurNumber(cr, 'chromaRadius')}, '
              'cs=${formatSmartblurNumber(cs, 'chromaStrength')}, '
              'ct=${formatSmartblurInt(ct)}.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        lumaRadius: lr,
        lumaStrength: ls,
        lumaThreshold: lt,
        chromaRadius: cr,
        chromaStrength: cs,
        chromaThreshold: ct,
        reportOnly: false,
        ok: false,
        errorCode: SmartblurErrorCode.invalidSmartblurSpec,
      );
    }

    if (request.hasDeclarationOverride) {
      warnings.add(
        SmartblurWarning(
          code: SmartblurWarningCode.declarationOverride,
          message:
              'Request declaration overrides the preset '
              '(preset lr=${formatSmartblurNumber(preset.lumaRadius, 'lumaRadius')}, '
              'ls=${formatSmartblurNumber(preset.lumaStrength, 'lumaStrength')}, '
              'lt=${formatSmartblurInt(preset.lumaThreshold)}, '
              'cr=${formatSmartblurNumber(preset.chromaRadius, 'chromaRadius')}, '
              'cs=${formatSmartblurNumber(preset.chromaStrength, 'chromaStrength')}, '
              'ct=${formatSmartblurInt(preset.chromaThreshold)}). The graph '
              'honours the caller declaration and does not auto-detect '
              'radius or strength.',
        ),
      );
    }

    final core = compileSmartblurCore(
      lumaRadius: lr,
      lumaStrength: ls,
      lumaThreshold: lt,
      chromaRadius: cr,
      chromaStrength: cs,
      chromaThreshold: ct,
    );
    final exportGraph = compileSmartblurGraph(
      lumaRadius: lr,
      lumaStrength: ls,
      lumaThreshold: lt,
      chromaRadius: cr,
      chromaStrength: cs,
      chromaThreshold: ct,
      pixelFormat: exportPixelFormat,
    );
    final previewGraph = compileSmartblurGraph(
      lumaRadius: lr,
      lumaStrength: ls,
      lumaThreshold: lt,
      chromaRadius: cr,
      chromaStrength: cs,
      chromaThreshold: ct,
      pixelFormat: previewPixelFormat,
      selectPreviewFrame: request.generatePreviewFrame,
      previewFrameIndex: request.previewFrameIndex,
    );
    final selected = request.intent == SmartblurOutputIntent.preview
        ? previewGraph
        : exportGraph;
    final outputFormat = request.intent == SmartblurOutputIntent.preview
        ? previewPixelFormat
        : exportPixelFormat;
    final names = <String>[
      'smartblur',
      'format',
      if (request.intent == SmartblurOutputIntent.preview &&
          request.generatePreviewFrame)
        'select',
    ];

    return SmartblurPlan(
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
      lumaRadius: lr,
      lumaStrength: ls,
      lumaThreshold: lt,
      chromaRadius: cr,
      chromaStrength: cs,
      chromaThreshold: ct,
      appliedFilter: true,
      reportOnly: false,
      pixelsUnchanged: false,
      ok: true,
      errorCode: null,
      filterNames: names,
      honesty: smartblurHonesty,
      warnings: warnings,
    );
  }

  /// Convenience: plan one of the built-in presets by id.
  SmartblurPlan planPreset(
    String presetId, {
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 24.0,
    double? lumaRadius,
    double? lumaStrength,
    int? lumaThreshold,
    double? chromaRadius,
    double? chromaStrength,
    int? chromaThreshold,
    SmartblurOutputIntent intent = SmartblurOutputIntent.export,
  }) {
    return plan(
      SmartblurRequest(
        preset: SmartblurPreset.byId(presetId),
        width: width,
        height: height,
        durationSeconds: durationSeconds,
        frameRate: frameRate,
        lumaRadius: lumaRadius,
        lumaStrength: lumaStrength,
        lumaThreshold: lumaThreshold,
        chromaRadius: chromaRadius,
        chromaStrength: chromaStrength,
        chromaThreshold: chromaThreshold,
        intent: intent,
      ),
    );
  }
}

SmartblurPlan _emptyPlan({
  required SmartblurRequest request,
  required List<SmartblurWarning> warnings,
  required double lumaRadius,
  required double lumaStrength,
  required int lumaThreshold,
  required double chromaRadius,
  required double chromaStrength,
  required int chromaThreshold,
  required bool reportOnly,
  required bool ok,
  required SmartblurErrorCode? errorCode,
}) {
  return SmartblurPlan(
    request: request,
    coreFilter: '',
    filterGraph: '',
    exportFilterGraph: '',
    previewFilterGraph: '',
    outputPixelFormat: request.intent == SmartblurOutputIntent.preview
        ? SmartblurPlanner.previewPixelFormat
        : SmartblurPlanner.exportPixelFormat,
    exportPixelFormat: SmartblurPlanner.exportPixelFormat,
    previewPixelFormat: SmartblurPlanner.previewPixelFormat,
    sourceDurationSeconds: request.durationSeconds,
    outputDurationSeconds: request.durationSeconds,
    sourceFrameRate: request.frameRate,
    outputFrameRate: request.frameRate,
    sourceWidth: request.width,
    sourceHeight: request.height,
    outputWidth: request.width,
    outputHeight: request.height,
    lumaRadius: lumaRadius,
    lumaStrength: lumaStrength,
    lumaThreshold: lumaThreshold,
    chromaRadius: chromaRadius,
    chromaStrength: chromaStrength,
    chromaThreshold: chromaThreshold,
    appliedFilter: false,
    reportOnly: reportOnly,
    pixelsUnchanged: true,
    ok: ok,
    errorCode: errorCode,
    filterNames: const [],
    honesty: smartblurHonesty,
    warnings: warnings,
  );
}
