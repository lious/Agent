/// Deterministic selective color-hold planner.
/// Web-safe: no `dart:io`.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'colorhold_codes.dart';
import 'colorhold_models.dart';
import 'colorhold_preset.dart';

/// Compiles a catalogued [ColorholdPreset] or caller-declared
/// color / similarity / blend into a deterministic FFmpeg 7.1.5
/// `colorhold` sandwich.
///
/// The planner never mutates its inputs, never reads the clock,
/// never uses a RNG, never imports `dart:io`, never launches
/// FFmpeg, and never invents an automatic key-color detector. It
/// never emits `selectivecolor`, `eq`, `hue`, `vibrance`,
/// `colorbalance`, `chromashift`, a bare `colorhold` or `enable=`,
/// and it never shares state keys with `exposureComp*`,
/// `chromaShift*`, `chromaNr*` or `denoise*`. The sandwich always
/// includes both `format=gbrp` and `format=yuv420p`.
final class ColorholdPlanner {
  const ColorholdPlanner();

  /// Plan color-hold from [request] (and an optional already-
  /// resolved [preset]; when omitted the request preset id is
  /// used, if any).
  ColorholdPlan plan(
    ColorholdRequest request, {
    ColorholdPreset? preset,
  }) {
    ColorholdPreset? target = preset;
    if (preset != null && preset.id.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${preset.id.id}',
      );
    }
    if (target == null && request.presetId != null) {
      try {
        target = ColorholdPreset.fromId(request.presetId!);
      } on StudioException catch (error) {
        if (error.code == colorholdUnknownPreset) {
          return _failedPlan(
            request: request,
            preset: null,
            color: request.color,
            similarity: request.similarity,
            blend: request.blend,
            errorCode: invalidColorholdSpec,
            messageZh:
                '未知选色保留预设 “${request.presetId}”。已返回空滤镜图，不会伪造自动键色检测，也不会夹紧后发出滤镜。',
            messageEn:
                'Unknown colorhold preset "${request.presetId}". An empty filter graph was returned; no automatic key-color detection is invented and values are not clamped into a graph.',
          );
        }
        rethrow;
      }
    }

    final declaredColor = request.color != null && request.color!.isNotEmpty;

    if (target == null && !declaredColor) {
      return _failedPlan(
        request: request,
        preset: target,
        color: request.color,
        similarity: request.similarity,
        blend: request.blend,
        errorCode: insufficientColorholdSpec,
        messageZh:
            '声明不完整：缺少键色 color 或已知预设。已返回空滤镜图，不会伪造自动键色检测，也不会把裸 colorhold 或 black/1/1 当作已施加且画面不变。',
        messageEn:
            'Incomplete declaration: missing key color or a known preset. An empty filter graph was returned; no automatic key-color detection is invented and a bare colorhold or black/1/1 is not treated as already applied with an unchanged picture.',
      );
    }

    // Missing optional keys fall back to the catalog preset, then
    // to the documented FFmpeg 7.1.5 defaults (similarity=0.01,
    // blend=0) so a caller who supplies a color still writes every
    // locked key. A legal black/1/1 is emitted as a sandwich — it
    // is not identity and is never treated as report_only.
    final color = request.color ?? target?.color ?? colorholdDefaultColor;
    final similarity = request.similarity ??
        target?.similarity ??
        colorholdDefaultSimilarity;
    final blend =
        request.blend ?? target?.blend ?? colorholdDefaultBlend;

    final illegal = _illegalSpec(
      color: color,
      similarity: similarity,
      blend: blend,
    );
    if (illegal != null) {
      return _failedPlan(
        request: request,
        preset: target,
        color: color,
        similarity: similarity,
        blend: blend,
        errorCode: invalidColorholdSpec,
        messageZh:
            '非法选色保留参数（$illegal）。已返回空滤镜图，不会夹紧后发出滤镜，也不会伪造自动键色检测。',
        messageEn:
            'Illegal colorhold parameter ($illegal). An empty filter graph was returned; values are not clamped into a graph and no automatic key-color detection is invented.',
      );
    }

    if (target != null && target.reportOnly) {
      return ColorholdPlan(
        ok: true,
        request: request,
        preset: target,
        filterGraph: '',
        filterNames: const <String>[],
        color: color,
        similarity: similarity,
        blend: blend,
        appliedFilter: false,
        reportOnly: true,
        pixelsUnchanged: true,
        frameCount: request.frameCount,
        diagnostics: List<ColorholdDiagnostic>.unmodifiable([
          ColorholdDiagnostic(
            code: colorholdReportOnly,
            severity: ColorholdSeverity.info,
            messageZh:
                '仅报告预设不输出滤镜，也不改变像素；回显已声明的 color/similarity/blend 与画幅：color=$color，similarity=${formatColorholdNumber(similarity)}，blend=${formatColorholdNumber(blend)}，画幅=${request.width}x${request.height}。未伪造自动键色检测。',
            messageEn:
                'The report-only preset emits no filter and leaves pixels unchanged; echoing the declared color/similarity/blend and frame size: color=$color, similarity=${formatColorholdNumber(similarity)}, blend=${formatColorholdNumber(blend)}, frame=${request.width}x${request.height}. No automatic key-color detection is invented.',
          ),
        ]),
      );
    }

    final graph = compileColorholdFilter(
      color: color,
      similarity: similarity,
      blend: blend,
    );
    return ColorholdPlan(
      ok: true,
      request: request,
      preset: target,
      filterGraph: graph,
      filterNames: const <String>['colorhold'],
      color: color,
      similarity: similarity,
      blend: blend,
      appliedFilter: true,
      reportOnly: false,
      pixelsUnchanged: false,
      frameCount: request.frameCount,
      diagnostics: List<ColorholdDiagnostic>.unmodifiable([
        ColorholdDiagnostic(
          code: colorholdApplied,
          severity: ColorholdSeverity.info,
          messageZh:
              '已按调用方/预设声明的键色规划确定性 FFmpeg colorhold 夹心滤镜，未运行自动键色检测。color=$color，similarity=${formatColorholdNumber(similarity)}，blend=${formatColorholdNumber(blend)}。',
          messageEn:
              'A deterministic FFmpeg colorhold sandwich was planned from the caller/preset key color; no automatic key-color detection was run. color=$color, similarity=${formatColorholdNumber(similarity)}, blend=${formatColorholdNumber(blend)}.',
        ),
      ]),
    );
  }

  /// Convenience: plan one of the three catalogued presets by id.
  ColorholdPlan planPreset(
    ColorholdPresetId presetId, {
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    String? color,
    double? similarity,
    double? blend,
  }) {
    return plan(
      ColorholdRequest(
        width: width,
        height: height,
        frameRate: frameRate,
        durationSeconds: durationSeconds,
        presetId: presetId.id,
        color: color,
        similarity: similarity,
        blend: blend,
      ),
    );
  }
}

/// Compile the locked-order FFmpeg 7.1.5 `colorhold` sandwich,
/// including the `[0:v]` / `[vout]` labels, both `format=`
/// wrappers, and every key. A bare `colorhold` is never emitted.
String compileColorholdFilter({
  required String color,
  required double similarity,
  required double blend,
}) =>
    '[0:v]format=gbrp,colorhold='
    'color=$color:'
    'similarity=${formatColorholdNumber(similarity)}:'
    'blend=${formatColorholdNumber(blend)}'
    ',format=yuv420p[vout]';

/// Format a `colorhold` numeric option. Always keeps at least one
/// decimal place so locked graphs emit `blend=0.0` and
/// `similarity=0.3` rather than bare integers.
String formatColorholdNumber(double value) {
  var text = value.toStringAsFixed(12);
  while (text.contains('.') && text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.endsWith('.')) {
    text = '${text}0';
  }
  if (!text.contains('.')) {
    text = '$text.0';
  }
  return text;
}

String? _illegalSpec({
  required String color,
  required double similarity,
  required double blend,
}) {
  if (!isLegalColorholdColor(color)) {
    return 'color';
  }
  if (!isLegalColorholdSimilarity(similarity)) {
    return 'similarity';
  }
  if (!isLegalColorholdBlend(blend)) {
    return 'blend';
  }
  return null;
}

ColorholdPlan _failedPlan({
  required ColorholdRequest request,
  required ColorholdPreset? preset,
  required String? color,
  required double? similarity,
  required double? blend,
  required String errorCode,
  required String messageZh,
  required String messageEn,
}) {
  return ColorholdPlan(
    ok: false,
    errorCode: errorCode,
    request: request,
    preset: preset,
    filterGraph: '',
    filterNames: const <String>[],
    color: color,
    similarity: similarity,
    blend: blend,
    appliedFilter: false,
    reportOnly: false,
    pixelsUnchanged: true,
    frameCount: request.frameCount,
    diagnostics: List<ColorholdDiagnostic>.unmodifiable([
      ColorholdDiagnostic(
        code: errorCode,
        severity: ColorholdSeverity.error,
        messageZh: messageZh,
        messageEn: messageEn,
      ),
    ]),
  );
}
