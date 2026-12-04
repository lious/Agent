/// Deterministic unsharp sharpen planner.
/// Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import 'sharpen_codes.dart';
import 'sharpen_models.dart';
import 'sharpen_preset.dart';

/// Compiles a catalogued [SharpenPreset] plus optional matrix /
/// amount overrides into a deterministic FFmpeg 7.1.5 `unsharp`
/// graph.
///
/// The planner never mutates its inputs, never reads the clock, never
/// uses a RNG, never imports `dart:io`, and never invents a sharpen
/// detection intensity. It never emits `hqdn3d`, `nlmeans`, `eq`,
/// `curves`, `colorbalance`, LUT, tone-map, look-match, optical CPU
/// looks, white-balance, denoise or deflicker filters. A negative
/// amount is mild soften on this same `unsharp` path, not a new
/// denoise planner.
final class SharpenPlanner {
  const SharpenPlanner();

  /// Plan sharpen from [request] (and an optional already-resolved
  /// [preset]; when omitted the request preset id is used).
  SharpenPlan plan(SharpenRequest request, {SharpenPreset? preset}) {
    final target = preset ?? SharpenPreset.fromId(request.presetId);
    if (preset != null && preset.id.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id.id}',
      );
    }

    final rawLx = request.lumaMsizeX ?? target.lumaMsizeX;
    final rawLy = request.lumaMsizeY ?? target.lumaMsizeY;
    final luma = clampSharpenMatrixPair(rawLx, rawLy);

    final rawCx = request.chromaMsizeX ?? target.chromaMsizeX;
    final rawCy = request.chromaMsizeY ?? target.chromaMsizeY;
    final chroma = clampSharpenMatrixPair(rawCx, rawCy);

    final matrixClamped =
        luma.rangeOrParityClamped || chroma.rangeOrParityClamped;
    final matrixSpanClamped = luma.spanClamped || chroma.spanClamped;

    final rawLa = request.lumaAmount ?? target.lumaAmount;
    final lumaAmount = clampSharpenAmount(rawLa, 'lumaAmount');
    final rawCa = request.chromaAmount ?? target.chromaAmount;
    final chromaAmount = clampSharpenAmount(rawCa, 'chromaAmount');
    final amountClamped =
        (rawLa - lumaAmount).abs() > sharpenEpsilon ||
        (rawCa - chromaAmount).abs() > sharpenEpsilon;

    final applyFilter = !target.reportOnly;

    return SharpenPlan(
      ok: true,
      request: request,
      preset: target,
      filterGraph: applyFilter
          ? _compileFilter(
              lumaMsizeX: luma.msizeX,
              lumaMsizeY: luma.msizeY,
              lumaAmount: lumaAmount,
              chromaMsizeX: chroma.msizeX,
              chromaMsizeY: chroma.msizeY,
              chromaAmount: chromaAmount,
            )
          : '',
      filterNames: applyFilter ? const <String>['unsharp'] : const <String>[],
      lumaMsizeX: luma.msizeX,
      lumaMsizeY: luma.msizeY,
      lumaAmount: lumaAmount,
      chromaMsizeX: chroma.msizeX,
      chromaMsizeY: chroma.msizeY,
      chromaAmount: chromaAmount,
      matrixClamped: matrixClamped,
      matrixSpanClamped: matrixSpanClamped,
      amountClamped: amountClamped,
      appliedFilter: applyFilter,
      reportOnly: target.reportOnly,
      pixelsUnchanged: !applyFilter,
      frameCount: request.frameCount,
      diagnostics: _diagnostics(
        target: target,
        matrixClamped: matrixClamped,
        matrixSpanClamped: matrixSpanClamped,
        amountClamped: amountClamped,
        applyFilter: applyFilter,
        lumaMsizeX: luma.msizeX,
        lumaMsizeY: luma.msizeY,
        lumaAmount: lumaAmount,
        chromaMsizeX: chroma.msizeX,
        chromaMsizeY: chroma.msizeY,
        chromaAmount: chromaAmount,
      ),
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  SharpenPlan planPreset(
    SharpenPresetId presetId, {
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    int? lumaMsizeX,
    int? lumaMsizeY,
    double? lumaAmount,
    int? chromaMsizeX,
    int? chromaMsizeY,
    double? chromaAmount,
  }) {
    return plan(
      SharpenRequest(
        width: width,
        height: height,
        frameRate: frameRate,
        durationSeconds: durationSeconds,
        presetId: presetId.id,
        lumaMsizeX: lumaMsizeX,
        lumaMsizeY: lumaMsizeY,
        lumaAmount: lumaAmount,
        chromaMsizeX: chromaMsizeX,
        chromaMsizeY: chromaMsizeY,
        chromaAmount: chromaAmount,
      ),
    );
  }
}

/// Canonical FFmpeg 7.1.5 graph: short option names in help order
/// (`lx`, `ly`, `la`, `cx`, `cy`, `ca`). Alpha is left at the
/// documented FFmpeg defaults and is not part of this planner.
String _compileFilter({
  required int lumaMsizeX,
  required int lumaMsizeY,
  required double lumaAmount,
  required int chromaMsizeX,
  required int chromaMsizeY,
  required double chromaAmount,
}) =>
    'unsharp='
    'lx=$lumaMsizeX:'
    'ly=$lumaMsizeY:'
    'la=${formatCanonicalDouble(lumaAmount)}:'
    'cx=$chromaMsizeX:'
    'cy=$chromaMsizeY:'
    'ca=${formatCanonicalDouble(chromaAmount)}';

List<SharpenDiagnostic> _diagnostics({
  required SharpenPreset target,
  required bool matrixClamped,
  required bool matrixSpanClamped,
  required bool amountClamped,
  required bool applyFilter,
  required int lumaMsizeX,
  required int lumaMsizeY,
  required double lumaAmount,
  required int chromaMsizeX,
  required int chromaMsizeY,
  required double chromaAmount,
}) {
  final diagnostics = <SharpenDiagnostic>[];
  if (matrixClamped) {
    diagnostics.add(
      SharpenDiagnostic(
        code: sharpenMatrixClamped,
        severity: SharpenSeverity.warning,
        messageZh:
            '调用方矩阵尺寸超出 [3, 23] 或为偶数；已按本机 FFmpeg 7.1.5 行为夹紧为奇数，当前 luma=${lumaMsizeX}x$lumaMsizeY，chroma=${chromaMsizeX}x$chromaMsizeY。',
        messageEn:
            'Caller matrix size was outside [3, 23] or even; it was clamped to an odd size per native FFmpeg 7.1.5 behaviour. Resolved luma=${lumaMsizeX}x$lumaMsizeY, chroma=${chromaMsizeX}x$chromaMsizeY.',
      ),
    );
  }
  if (matrixSpanClamped) {
    diagnostics.add(
      SharpenDiagnostic(
        code: sharpenMatrixSpanClamped,
        severity: SharpenSeverity.warning,
        messageZh:
            '奇数夹紧后矩阵对仍超过本机 (floor(x/2)+floor(y/2))*2 <= 25 上限，已缩小到 luma=${lumaMsizeX}x$lumaMsizeY，chroma=${chromaMsizeX}x$chromaMsizeY。',
        messageEn:
            'After odd-range clamping the matrix pair still exceeded the native (floor(x/2)+floor(y/2))*2 <= 25 cap and was shrunk to luma=${lumaMsizeX}x$lumaMsizeY, chroma=${chromaMsizeX}x$chromaMsizeY.',
      ),
    );
  }
  if (amountClamped) {
    diagnostics.add(
      SharpenDiagnostic(
        code: sharpenAmountClamped,
        severity: SharpenSeverity.warning,
        messageZh:
            '调用方 la/ca 超出 [-2, 5]，已夹紧到合法范围，当前 la=$lumaAmount，ca=$chromaAmount。',
        messageEn:
            'Caller la/ca was outside [-2, 5] and was clamped into the legal range; resolved la=$lumaAmount, ca=$chromaAmount.',
      ),
    );
  }
  if (target.reportOnly) {
    diagnostics.add(
      SharpenDiagnostic(
        code: sharpenReportOnly,
        severity: SharpenSeverity.info,
        messageZh: '仅报告预设不输出滤镜，也不改变像素；未伪造锐化检测强度。',
        messageEn: 'The report-only preset emits no filter and leaves pixels unchanged; no sharpen detection intensity is invented.',
      ),
    );
  }
  if (applyFilter) {
    diagnostics.add(
      SharpenDiagnostic(
        code: sharpenApplied,
        severity: SharpenSeverity.info,
        messageZh: '已按调用方/预设矩阵与强度规划确定性 FFmpeg unsharp 滤镜，未运行锐化检测。',
        messageEn: 'A deterministic FFmpeg unsharp filter was planned from the caller/preset matrix and amount; no sharpen detection was run.',
      ),
    );
  }
  return List<SharpenDiagnostic>.unmodifiable(diagnostics);
}
