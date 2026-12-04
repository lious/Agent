/// Deterministic FFmpeg fieldmatch + decimate graph compiler.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'inverse_telecine_enums.dart';
import 'inverse_telecine_exceptions.dart';
import 'inverse_telecine_plan.dart';
import 'inverse_telecine_preset.dart';
import 'inverse_telecine_request.dart';

/// Compiles an [InverseTelecineRequest] into deterministic preview
/// and export FFmpeg filter graphs.
///
/// The compiler never launches FFmpeg, never invents field-order or
/// telecine detection, never reads a container `field_order`, and
/// never emits `detelecine`, `bwdif`, `yadif`, `fps`, `setpts`, or
/// `minterpolate` as a substitute for 2:3 inverse telecine. Locked
/// options are explicit `order=tff` or `order=bff`, `mode=pc`, and
/// `decimate=cycle=5`. A missing declaration, an illegal field-order
/// token, and `report_only` emit an empty graph. Repeated calls with
/// equal input are byte-identical. Web-safe: no `dart:io`.
final class InverseTelecinePlanner {
  /// Creates a stateless planner.
  const InverseTelecinePlanner();

  /// Delivery pixel format written at the end of the export graph.
  static const exportPixelFormat = 'yuv420p';

  /// Preview working pixel format.
  static const previewPixelFormat = 'rgb24';

  /// Compiles [request] into a deterministic [InverseTelecinePlan].
  InverseTelecinePlan plan(InverseTelecineRequest request) {
    final warnings = <InverseTelecineWarning>[];
    final preset = request.preset;
    final illegal = request.illegalFieldOrderToken;

    if (illegal != null) {
      warnings.add(
        InverseTelecineWarning(
          code: InverseTelecineWarningCode.invalidIvtcSpec,
          message:
              'Field order "$illegal" is not tff or bff. The graph is '
              'empty; order=auto is not emitted and field order is not '
              'guessed. Echoed cycle=$inverseTelecineCycle, '
              'pattern=$inverseTelecinePattern on ${request.sizeToken}.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        fieldOrder: null,
        reportOnly: preset.reportOnly,
        ok: false,
        errorCode: InverseTelecineErrorCode.invalidIvtcSpec,
      );
    }

    if (preset.reportOnly) {
      final echoed = request.effectiveFieldOrder;
      final orderText = echoed?.id ?? '(undeclared)';
      warnings.add(
        InverseTelecineWarning(
          code: InverseTelecineWarningCode.reportOnlyEmpty,
          message:
              'report_only emits an empty filter graph; pixels, the '
              'frame count and the frame rate stay unchanged. Echoed '
              'declaration: fieldOrder=$orderText, '
              'cycle=$inverseTelecineCycle, '
              'pattern=$inverseTelecinePattern on ${request.sizeToken}.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        fieldOrder: echoed,
        reportOnly: true,
        ok: true,
        errorCode: null,
      );
    }

    final declaredTelecine = request.effectiveTelecineDeclared;
    final order = request.effectiveFieldOrder;
    if (!declaredTelecine || order == null) {
      warnings.add(
        InverseTelecineWarning(
          code: InverseTelecineWarningCode.insufficientIvtcSpec,
          message:
              'A complete 2:3 inverse-telecine declaration is required '
              '(a 2:3 telecine preset or equivalent flag, and a field '
              'order of tff or bff). The graph is empty; fieldmatch '
              'with the default order=auto, an omitted order, and '
              'detelecine are not emitted. Echoed frame: '
              '${request.sizeToken}, cycle=$inverseTelecineCycle, '
              'pattern=$inverseTelecinePattern, fieldOrder='
              '${order?.id ?? '(undeclared)'}, telecineDeclared='
              '$declaredTelecine.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        fieldOrder: order,
        reportOnly: false,
        ok: false,
        errorCode: InverseTelecineErrorCode.insufficientIvtcSpec,
      );
    }

    if (request.fieldOrder != null &&
        preset.fieldOrder != null &&
        request.fieldOrder != preset.fieldOrder) {
      warnings.add(
        InverseTelecineWarning(
          code: InverseTelecineWarningCode.fieldOrderOverride,
          message:
              'Request field order ${request.fieldOrder!.id} overrides '
              'preset field order ${preset.fieldOrder!.id}. The graph '
              'honours the caller declaration and does not auto-guess.',
        ),
      );
    }

    final core = compileInverseTelecineCore(fieldOrder: order);
    final exportGraph = compileInverseTelecineGraph(
      fieldOrder: order,
      pixelFormat: exportPixelFormat,
    );
    final previewGraph = compileInverseTelecineGraph(
      fieldOrder: order,
      pixelFormat: previewPixelFormat,
      selectPreviewFrame: request.generatePreviewFrame,
      previewFrameIndex: request.previewFrameIndex,
    );
    final selected = request.intent == InverseTelecineOutputIntent.preview
        ? previewGraph
        : exportGraph;
    final outputFormat = request.intent == InverseTelecineOutputIntent.preview
        ? previewPixelFormat
        : exportPixelFormat;
    final names = <String>[
      'fieldmatch',
      'decimate',
      'format',
      if (request.intent == InverseTelecineOutputIntent.preview &&
          request.generatePreviewFrame)
        'select',
    ];

    return InverseTelecinePlan(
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
      outputFrameRate: inverseTelecineOutputFrameRate(request.frameRate),
      sourceWidth: request.width,
      sourceHeight: request.height,
      outputWidth: request.width,
      outputHeight: request.height,
      fieldOrder: order,
      matchMode: inverseTelecineLockedMode,
      cycle: inverseTelecineCycle,
      pattern: inverseTelecinePattern,
      appliedFilter: true,
      reportOnly: false,
      pixelsUnchanged: false,
      ok: true,
      errorCode: null,
      filterNames: names,
      honesty: inverseTelecineHonesty,
      warnings: warnings,
    );
  }

  /// Convenience: plan one of the built-in presets by id.
  InverseTelecinePlan planPreset(
    String presetId, {
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    bool telecineDeclared = false,
    InverseTelecineFieldOrder? fieldOrder,
    String? declaredFieldOrder,
    InverseTelecineOutputIntent intent = InverseTelecineOutputIntent.export,
  }) {
    return plan(
      InverseTelecineRequest(
        preset: InverseTelecinePreset.byId(presetId),
        width: width,
        height: height,
        durationSeconds: durationSeconds,
        frameRate: frameRate,
        telecineDeclared: telecineDeclared,
        fieldOrder: fieldOrder,
        declaredFieldOrder: declaredFieldOrder,
        intent: intent,
      ),
    );
  }
}

InverseTelecinePlan _emptyPlan({
  required InverseTelecineRequest request,
  required List<InverseTelecineWarning> warnings,
  required InverseTelecineFieldOrder? fieldOrder,
  required bool reportOnly,
  required bool ok,
  required InverseTelecineErrorCode? errorCode,
}) {
  return InverseTelecinePlan(
    request: request,
    coreFilter: '',
    filterGraph: '',
    exportFilterGraph: '',
    previewFilterGraph: '',
    outputPixelFormat: request.intent == InverseTelecineOutputIntent.preview
        ? InverseTelecinePlanner.previewPixelFormat
        : InverseTelecinePlanner.exportPixelFormat,
    exportPixelFormat: InverseTelecinePlanner.exportPixelFormat,
    previewPixelFormat: InverseTelecinePlanner.previewPixelFormat,
    sourceDurationSeconds: request.durationSeconds,
    outputDurationSeconds: request.durationSeconds,
    sourceFrameRate: request.frameRate,
    outputFrameRate: request.frameRate,
    sourceWidth: request.width,
    sourceHeight: request.height,
    outputWidth: request.width,
    outputHeight: request.height,
    fieldOrder: fieldOrder,
    matchMode: inverseTelecineLockedMode,
    cycle: inverseTelecineCycle,
    pattern: inverseTelecinePattern,
    appliedFilter: false,
    reportOnly: reportOnly,
    pixelsUnchanged: true,
    ok: ok,
    errorCode: errorCode,
    filterNames: const [],
    honesty: inverseTelecineHonesty,
    warnings: warnings,
  );
}
