/// Deterministic SDR colorspace-matrix planner.
/// Web-safe: no `dart:io`.
library;

import '../optical/optical_validate.dart';
import 'colorspace_matrix_codes.dart';
import 'colorspace_matrix_models.dart';
import 'colorspace_matrix_preset.dart';

/// Compiles a catalogued [ColorspaceMatrixPreset] or a complete
/// caller declaration into a deterministic FFmpeg 7.1.5
/// `colorspace` graph.
///
/// The planner never mutates its inputs, never reads the clock, never
/// uses a RNG, never imports `dart:io`, never launches FFmpeg, never
/// reads container `colorspace` / `color_primaries` tags, and never
/// invents an "auto-detect 601" path. It never emits `colormatrix`,
/// `zscale`, `tonemap`, `limiter`, `eq`, `curves`, `hue`,
/// `colorbalance`, LUT, look-match, optical CPU looks, white-balance,
/// `deband` or `deblock` filters, and it never emits `enable=` or a
/// bare `colorspace` filter.
final class ColorspaceMatrixPlanner {
  const ColorspaceMatrixPlanner();

  /// Plan a colorspace-matrix conversion from [request] (and an
  /// optional already-resolved [preset]; when omitted the request
  /// preset id is used, if any).
  ColorspaceMatrixPlan plan(
    ColorspaceMatrixRequest request, {
    ColorspaceMatrixPreset? preset,
  }) {
    final target = preset ??
        (request.presetId == null
            ? null
            : ColorspaceMatrixPreset.fromId(request.presetId!));
    if (preset != null && preset.id.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target!.id.id}',
      );
    }

    if (target != null && !target.reportOnly) {
      _requireDeclarationMatchesPreset(request, target);
      return _appliedPlan(
        request: request,
        preset: target,
        inputMatrix: target.inputMatrix!.id,
        outputMatrix: target.outputMatrix!.id,
        inputRange: target.inputRange.id,
        outputRange: target.outputRange.id,
      );
    }

    if (target != null && target.reportOnly) {
      if (!request.hasCompleteDeclaration) {
        return _failedPlan(
          request: request,
          preset: target,
          reportOnly: true,
          errorCode: insufficientColorspaceSpec,
          inputMatrix: request.inputMatrix,
          outputMatrix: request.outputMatrix,
          inputRange: request.inputRange,
          outputRange: request.outputRange,
          diagnostic: ColorspaceMatrixDiagnostic(
            code: insufficientColorspaceSpec,
            severity: ColorspaceMatrixSeverity.error,
            messageZh:
                '声明不完整：缺少输入/输出矩阵或 range。已返回空滤镜图，不会发出裸 colorspace（本机会失败：Please specify output colorspace）。未读取容器标签，也未自动识别 601。',
            messageEn:
                'Incomplete declaration: missing input/output matrix or range. An empty filter graph was returned; a bare colorspace filter is never emitted (local FFmpeg fails with "Please specify output colorspace"). No container tag was read and no auto-detect 601 path was invented.',
          ),
        );
      }
      return _reportOnlyPlan(
        request: request,
        preset: target,
        inputMatrix: request.inputMatrix!,
        outputMatrix: request.outputMatrix!,
        inputRange: request.inputRange!,
        outputRange: request.outputRange!,
      );
    }

    // Declaration-only path (no catalog preset).
    if (!request.hasCompleteDeclaration) {
      return _failedPlan(
        request: request,
        preset: null,
        reportOnly: false,
        errorCode: insufficientColorspaceSpec,
        inputMatrix: request.inputMatrix,
        outputMatrix: request.outputMatrix,
        inputRange: request.inputRange,
        outputRange: request.outputRange,
        diagnostic: ColorspaceMatrixDiagnostic(
          code: insufficientColorspaceSpec,
          severity: ColorspaceMatrixSeverity.error,
          messageZh:
              '声明不完整：缺少输入/输出矩阵或 range。已返回空滤镜图，不会发出裸 colorspace（本机会失败：Please specify output colorspace）。未读取容器标签，也未自动识别 601。',
          messageEn:
              'Incomplete declaration: missing input/output matrix or range. An empty filter graph was returned; a bare colorspace filter is never emitted (local FFmpeg fails with "Please specify output colorspace"). No container tag was read and no auto-detect 601 path was invented.',
        ),
      );
    }

    if (request.inputRange != ColorspaceRangeToken.tv.id ||
        request.outputRange != ColorspaceRangeToken.tv.id) {
      return _failedPlan(
        request: request,
        preset: null,
        reportOnly: false,
        errorCode: colorspaceMatrixInvalid,
        inputMatrix: request.inputMatrix,
        outputMatrix: request.outputMatrix,
        inputRange: request.inputRange,
        outputRange: request.outputRange,
        diagnostic: ColorspaceMatrixDiagnostic(
          code: colorspaceMatrixInvalid,
          severity: ColorspaceMatrixSeverity.error,
          messageZh:
              '本阶段不提供 TV↔PC range 拉伸预设，也不对非 TV/TV 声明发出 colorspace 滤镜。已返回空图。',
          messageEn:
              'This increment does not provide a TV↔PC range-stretch preset and does not emit a colorspace filter for a non-TV/TV declaration. An empty graph was returned.',
        ),
      );
    }

    return _appliedPlan(
      request: request,
      preset: null,
      inputMatrix: request.inputMatrix!,
      outputMatrix: request.outputMatrix!,
      inputRange: request.inputRange!,
      outputRange: request.outputRange!,
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  ColorspaceMatrixPlan planPreset(
    ColorspaceMatrixPresetId presetId, {
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    String? inputMatrix,
    String? outputMatrix,
    String? inputRange,
    String? outputRange,
  }) {
    return plan(
      ColorspaceMatrixRequest(
        width: width,
        height: height,
        frameRate: frameRate,
        durationSeconds: durationSeconds,
        presetId: presetId.id,
        inputMatrix: inputMatrix,
        outputMatrix: outputMatrix,
        inputRange: inputRange,
        outputRange: outputRange,
      ),
    );
  }
}

void _requireDeclarationMatchesPreset(
  ColorspaceMatrixRequest request,
  ColorspaceMatrixPreset target,
) {
  if (request.inputMatrix != null &&
      request.inputMatrix != target.inputMatrix!.id) {
    throwInvalid(colorspaceMatrixInvalid, 'inputMatrix');
  }
  if (request.outputMatrix != null &&
      request.outputMatrix != target.outputMatrix!.id) {
    throwInvalid(colorspaceMatrixInvalid, 'outputMatrix');
  }
  if (request.inputRange != null &&
      request.inputRange != target.inputRange.id) {
    throwInvalid(colorspaceMatrixInvalid, 'inputRange');
  }
  if (request.outputRange != null &&
      request.outputRange != target.outputRange.id) {
    throwInvalid(colorspaceMatrixInvalid, 'outputRange');
  }
}

ColorspaceMatrixPlan _appliedPlan({
  required ColorspaceMatrixRequest request,
  required ColorspaceMatrixPreset? preset,
  required String inputMatrix,
  required String outputMatrix,
  required String inputRange,
  required String outputRange,
}) {
  final graph = compileColorspaceMatrixFilter(
    outputMatrix: outputMatrix,
    inputMatrix: inputMatrix,
    outputRange: outputRange,
    inputRange: inputRange,
  );
  return ColorspaceMatrixPlan(
    ok: true,
    request: request,
    preset: preset,
    filterGraph: graph,
    filterNames: const <String>['colorspace'],
    inputMatrix: inputMatrix,
    outputMatrix: outputMatrix,
    inputRange: inputRange,
    outputRange: outputRange,
    outputFormat: colorspaceMatrixOutputFormat,
    appliedFilter: true,
    reportOnly: false,
    pixelsUnchanged: false,
    frameCount: request.frameCount,
    diagnostics: List<ColorspaceMatrixDiagnostic>.unmodifiable([
      ColorspaceMatrixDiagnostic(
        code: colorspaceMatrixApplied,
        severity: ColorspaceMatrixSeverity.info,
        messageZh:
            '已按调用方声明或目录预设规划确定性 FFmpeg colorspace 滤镜，未读取容器 colorspace/color_primaries 标签，也未自动识别 601。iall=$inputMatrix，all=$outputMatrix，irange=$inputRange，range=$outputRange。',
        messageEn:
            'A deterministic FFmpeg colorspace filter was planned from the caller declaration or catalog preset; no container colorspace/color_primaries tag was read and no auto-detect 601 path was invented. iall=$inputMatrix, all=$outputMatrix, irange=$inputRange, range=$outputRange.',
      ),
    ]),
  );
}

ColorspaceMatrixPlan _reportOnlyPlan({
  required ColorspaceMatrixRequest request,
  required ColorspaceMatrixPreset preset,
  required String inputMatrix,
  required String outputMatrix,
  required String inputRange,
  required String outputRange,
}) {
  return ColorspaceMatrixPlan(
    ok: true,
    request: request,
    preset: preset,
    filterGraph: '',
    filterNames: const <String>[],
    inputMatrix: inputMatrix,
    outputMatrix: outputMatrix,
    inputRange: inputRange,
    outputRange: outputRange,
    outputFormat: colorspaceMatrixOutputFormat,
    appliedFilter: false,
    reportOnly: true,
    pixelsUnchanged: true,
    frameCount: request.frameCount,
    diagnostics: List<ColorspaceMatrixDiagnostic>.unmodifiable([
      ColorspaceMatrixDiagnostic(
        code: colorspaceMatrixReportOnly,
        severity: ColorspaceMatrixSeverity.info,
        messageZh:
            '仅报告预设不输出滤镜，也不改变像素；回显声明的矩阵与 range：iall=$inputMatrix，all=$outputMatrix，irange=$inputRange，range=$outputRange。',
        messageEn:
            'The report-only preset emits no filter and leaves pixels unchanged; echoing the declared matrix and range: iall=$inputMatrix, all=$outputMatrix, irange=$inputRange, range=$outputRange.',
      ),
    ]),
  );
}

ColorspaceMatrixPlan _failedPlan({
  required ColorspaceMatrixRequest request,
  required ColorspaceMatrixPreset? preset,
  required bool reportOnly,
  required String errorCode,
  required String? inputMatrix,
  required String? outputMatrix,
  required String? inputRange,
  required String? outputRange,
  required ColorspaceMatrixDiagnostic diagnostic,
}) {
  return ColorspaceMatrixPlan(
    ok: false,
    errorCode: errorCode,
    request: request,
    preset: preset,
    filterGraph: '',
    filterNames: const <String>[],
    inputMatrix: inputMatrix,
    outputMatrix: outputMatrix,
    inputRange: inputRange,
    outputRange: outputRange,
    outputFormat: colorspaceMatrixOutputFormat,
    appliedFilter: false,
    reportOnly: reportOnly,
    pixelsUnchanged: true,
    frameCount: request.frameCount,
    diagnostics: List<ColorspaceMatrixDiagnostic>.unmodifiable([
      diagnostic,
    ]),
  );
}
