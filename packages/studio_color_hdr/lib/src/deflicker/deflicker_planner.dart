/// Deterministic frame-to-frame deflicker planner.
/// Web-safe: no `dart:io`.
library;

import 'deflicker_codes.dart';
import 'deflicker_models.dart';
import 'deflicker_preset.dart';

/// Compiles a catalogued [DeflickerPreset] plus an optional per-frame
/// luma series into a deterministic FFmpeg 7.1.5 `deflicker` graph.
///
/// The planner never mutates its inputs, never reads the clock, never
/// uses a RNG, and never imports `dart:io`. It never emits `limiter`,
/// LUT, tone-map, `hqdn3d` or `nlmeans` filters.
final class DeflickerPlanner {
  const DeflickerPlanner();

  /// Plan deflicker from [request] (and an optional already-resolved
  /// [preset]; when omitted the request preset id is used).
  DeflickerPlan plan(DeflickerRequest request, {DeflickerPreset? preset}) {
    final target = preset ?? DeflickerPreset.fromId(request.presetId);
    if (preset != null && preset.id.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id.id}',
      );
    }

    final metrics = request.frameLuma == null
        ? null
        : DeflickerLumaMetrics.fromFrameLuma(request.frameLuma!);
    final lumaMismatch =
        metrics != null && metrics.sampleCount != request.frameCount;
    final weak = metrics?.isWeak ?? false;
    final applyFilter = !target.reportOnly && !weak;

    return DeflickerPlan(
      ok: true,
      request: request,
      preset: target,
      filterGraph: applyFilter ? _compileFilter(target) : '',
      filterNames: applyFilter ? const <String>['deflicker'] : const <String>[],
      size: target.size,
      mode: target.mode,
      appliedFilter: applyFilter,
      reportOnly: target.reportOnly,
      pixelsUnchanged: !applyFilter,
      frameCount: request.frameCount,
      metrics: metrics,
      diagnostics: _diagnostics(
        target: target,
        metrics: metrics,
        lumaMismatch: lumaMismatch,
        applyFilter: applyFilter,
      ),
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  DeflickerPlan planPreset(
    DeflickerPresetId presetId, {
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    List<double>? frameLuma,
  }) {
    return plan(
      DeflickerRequest(
        width: width,
        height: height,
        frameRate: frameRate,
        durationSeconds: durationSeconds,
        presetId: presetId.id,
        frameLuma: frameLuma,
      ),
    );
  }
}

/// Canonical FFmpeg 7.1.5 graph: long option names in help order
/// (`size`, then `mode`).
String _compileFilter(DeflickerPreset target) =>
    'deflicker=size=${target.size}:mode=${target.mode.id}';

List<DeflickerDiagnostic> _diagnostics({
  required DeflickerPreset target,
  required DeflickerLumaMetrics? metrics,
  required bool lumaMismatch,
  required bool applyFilter,
}) {
  final diagnostics = <DeflickerDiagnostic>[];
  if (metrics == null) {
    diagnostics.add(
      DeflickerDiagnostic(
        code: deflickerNoLumaSeries,
        severity: DeflickerSeverity.info,
        messageZh: '未提供逐帧亮度摘要，已按预设决定是否输出确定性 deflicker 滤镜，未宣称已测量闪烁。',
        messageEn: 'No per-frame luma series was supplied; the catalogued deflicker filter is still emitted for a repair preset, and this is not a claim that flicker was measured.',
      ),
    );
  }
  if (lumaMismatch) {
    diagnostics.add(
      DeflickerDiagnostic(
        code: deflickerLumaCountMismatch,
        severity: DeflickerSeverity.warning,
        messageZh: '逐帧亮度样本数与时长×帧率推得的帧数不一致，已按所给样本计算闪烁度量。',
        messageEn: 'The luma series length does not match the frame count implied by duration × frame rate; flicker metrics use the supplied samples as-is.',
      ),
    );
  }
  if (target.reportOnly) {
    diagnostics.add(
      DeflickerDiagnostic(
        code: deflickerReportOnly,
        severity: DeflickerSeverity.info,
        messageZh: '仅报告预设只度量闪烁，不输出滤镜，也不改变像素。',
        messageEn: 'The report-only preset measures flicker and emits no filter, so pixels stay unchanged.',
      ),
    );
  }
  if (metrics != null && metrics.isWeak) {
    diagnostics.add(
      DeflickerDiagnostic(
        code: deflickerFlickerWeak,
        severity: DeflickerSeverity.info,
        messageZh: '测得的帧间亮度变化低于弱闪烁阈值，已省略修复滤镜以免改动画面。',
        messageEn: 'Measured frame-to-frame luma change is below the weak-flicker threshold; the repair filter is withheld so the picture is left untouched.',
      ),
    );
  }
  if (metrics != null && !metrics.isWeak && applyFilter) {
    diagnostics.add(
      DeflickerDiagnostic(
        code: deflickerFlickerDetected,
        severity: DeflickerSeverity.warning,
        messageZh: '测得明显的帧间亮度闪烁，已规划 FFmpeg deflicker 滤镜。',
        messageEn: 'Measurable frame-to-frame luma flicker was reported; the plan emits an FFmpeg deflicker filter.',
      ),
    );
  }
  return List<DeflickerDiagnostic>.unmodifiable(diagnostics);
}
