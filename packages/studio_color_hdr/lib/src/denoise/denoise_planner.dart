/// Deterministic video denoise planner.
/// Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import 'denoise_codes.dart';
import 'denoise_models.dart';
import 'denoise_preset.dart';

/// Compiles a catalogued [DenoisePreset] plus an optional noise
/// intensity hint into a deterministic FFmpeg 7.1.5 denoise graph.
///
/// The planner never mutates its inputs, never reads the clock, never
/// uses a RNG, and never imports `dart:io`. It never emits `deflicker`,
/// legalize/`limiter`, LUT, tone-map, `avgblur` or `boxblur` filters.
final class DenoisePlanner {
  const DenoisePlanner();

  /// Plan denoise from [request] (and an optional already-resolved
  /// [preset]; when omitted the request preset id is used).
  DenoisePlan plan(DenoiseRequest request, {DenoisePreset? preset}) {
    final target = preset ?? DenoisePreset.fromId(request.presetId);
    if (preset != null && preset.id.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id.id}',
      );
    }

    final hint = request.noiseHint;
    final weak = hint?.isWeak ?? false;
    final applyFilter = !target.reportOnly && !weak;

    return DenoisePlan(
      ok: true,
      request: request,
      preset: target,
      filterGraph: applyFilter ? _compileFilter(target) : '',
      filterNames: applyFilter
          ? <String>[target.filterKind.id]
          : const <String>[],
      filterKind: target.filterKind,
      lumaSpatial: target.lumaSpatial,
      chromaSpatial: target.chromaSpatial,
      lumaTmp: target.lumaTmp,
      chromaTmp: target.chromaTmp,
      nlmeansStrength: target.nlmeansStrength,
      nlmeansPatch: target.nlmeansPatch,
      nlmeansPatchChroma: target.nlmeansPatchChroma,
      nlmeansResearch: target.nlmeansResearch,
      nlmeansResearchChroma: target.nlmeansResearchChroma,
      appliedFilter: applyFilter,
      reportOnly: target.reportOnly,
      pixelsUnchanged: !applyFilter,
      frameCount: request.frameCount,
      noiseHint: hint,
      diagnostics: _diagnostics(
        target: target,
        hint: hint,
        applyFilter: applyFilter,
      ),
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  DenoisePlan planPreset(
    DenoisePresetId presetId, {
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    double? noiseIntensity,
  }) {
    return plan(
      DenoiseRequest(
        width: width,
        height: height,
        frameRate: frameRate,
        durationSeconds: durationSeconds,
        presetId: presetId.id,
        noiseIntensity: noiseIntensity,
      ),
    );
  }
}

/// Canonical FFmpeg 7.1.5 graph using long option names in help order.
String _compileFilter(DenoisePreset target) {
  switch (target.filterKind) {
    case DenoiseFilterKind.hqdn3d:
      return 'hqdn3d='
          'luma_spatial=${formatCanonicalDouble(target.lumaSpatial)}:'
          'chroma_spatial=${formatCanonicalDouble(target.chromaSpatial)}:'
          'luma_tmp=${formatCanonicalDouble(target.lumaTmp)}:'
          'chroma_tmp=${formatCanonicalDouble(target.chromaTmp)}';
    case DenoiseFilterKind.nlmeans:
      return 'nlmeans='
          's=${formatCanonicalDouble(target.nlmeansStrength)}:'
          'p=${target.nlmeansPatch}:'
          'pc=${target.nlmeansPatchChroma}:'
          'r=${target.nlmeansResearch}:'
          'rc=${target.nlmeansResearchChroma}';
    case DenoiseFilterKind.none:
      return '';
  }
}

List<DenoiseDiagnostic> _diagnostics({
  required DenoisePreset target,
  required DenoiseNoiseHint? hint,
  required bool applyFilter,
}) {
  final diagnostics = <DenoiseDiagnostic>[];
  if (hint == null) {
    diagnostics.add(
      DenoiseDiagnostic(
        code: denoiseNoNoiseHint,
        severity: DenoiseSeverity.info,
        messageZh: '未提供噪声强度提示，已按预设输出确定性降噪滤镜，未宣称已测量噪声。',
        messageEn:
            'No noise-intensity hint was supplied; the catalogued denoise filter is still emitted for a repair preset, and this is not a claim that noise was measured.',
      ),
    );
  }
  if (target.reportOnly) {
    diagnostics.add(
      DenoiseDiagnostic(
        code: denoiseReportOnly,
        severity: DenoiseSeverity.info,
        messageZh: '仅报告预设只回显噪声提示，不输出滤镜，也不改变像素。',
        messageEn:
            'The report-only preset reports the noise hint and emits no filter, so pixels stay unchanged.',
      ),
    );
  }
  if (hint != null && hint.isWeak) {
    diagnostics.add(
      DenoiseDiagnostic(
        code: denoiseNoiseWeak,
        severity: DenoiseSeverity.info,
        messageZh: '噪声强度提示低于弱噪声阈值，已省略修复滤镜以免改动画面。',
        messageEn:
            'The noise-intensity hint is below the weak-noise threshold; the repair filter is withheld so the picture is left untouched.',
      ),
    );
  }
  if (hint != null && !hint.isWeak && applyFilter) {
    diagnostics.add(
      DenoiseDiagnostic(
        code: denoiseNoiseDetected,
        severity: DenoiseSeverity.warning,
        messageZh: '噪声强度提示表明存在可测噪声，已规划 FFmpeg 降噪滤镜。',
        messageEn:
            'The noise-intensity hint reports measurable noise; the plan emits an FFmpeg denoise filter.',
      ),
    );
  }
  return List<DenoiseDiagnostic>.unmodifiable(diagnostics);
}
