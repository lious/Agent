/// Deterministic deblock planner.
/// Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import 'deblock_codes.dart';
import 'deblock_models.dart';
import 'deblock_preset.dart';

/// Compiles a catalogued [DeblockPreset] plus optional filter /
/// block / threshold / planes overrides into a deterministic
/// FFmpeg 7.1.5 `deblock` graph.
///
/// The planner never mutates its inputs, never reads the clock, never
/// uses a RNG, never imports `dart:io`, never launches FFmpeg, and
/// never invents a block-artifact detection intensity. It never emits
/// `deband`, `hqdn3d`, `nlmeans`, `unsharp`, `eq`, `curves`, `hue`,
/// `colorbalance`, `deflicker`, LUT, tone-map, look-match, optical
/// CPU looks or white-balance filters.
final class DeblockPlanner {
  const DeblockPlanner();

  /// Plan deblock from [request] (and an optional already-resolved
  /// [preset]; when omitted the request preset id is used).
  DeblockPlan plan(DeblockRequest request, {DeblockPreset? preset}) {
    final target = preset ?? DeblockPreset.fromId(request.presetId);
    if (preset != null && preset.id.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id.id}',
      );
    }

    final filter = request.filter == null
        ? target.filter
        : DeblockFilterType.fromId(request.filter!);

    final rawBlock = request.block ?? target.block;
    final block = clampDeblockBlock(rawBlock);
    final blockClamped = block != rawBlock;

    final rawAlpha = request.alpha ?? target.alpha;
    final rawBeta = request.beta ?? target.beta;
    final rawGamma = request.gamma ?? target.gamma;
    final rawDelta = request.delta ?? target.delta;
    final alpha = clampDeblockThreshold(rawAlpha, 'alpha');
    final beta = clampDeblockThreshold(rawBeta, 'beta');
    final gamma = clampDeblockThreshold(rawGamma, 'gamma');
    final delta = clampDeblockThreshold(rawDelta, 'delta');
    final thresholdClamped =
        (rawAlpha - alpha).abs() > deblockEpsilon ||
        (rawBeta - beta).abs() > deblockEpsilon ||
        (rawGamma - gamma).abs() > deblockEpsilon ||
        (rawDelta - delta).abs() > deblockEpsilon;

    final rawPlanes = request.planes ?? target.planes;
    final planes = clampDeblockPlanes(rawPlanes);
    final planesClamped = planes != rawPlanes;

    final applyFilter = !target.reportOnly;

    return DeblockPlan(
      ok: true,
      request: request,
      preset: target,
      filterGraph: applyFilter
          ? _compileDeblockFilter(
              filter: filter,
              block: block,
              alpha: alpha,
              beta: beta,
              gamma: gamma,
              delta: delta,
              planes: planes,
            )
          : '',
      filterNames: applyFilter ? const <String>['deblock'] : const <String>[],
      filter: filter,
      block: block,
      alpha: alpha,
      beta: beta,
      gamma: gamma,
      delta: delta,
      planes: planes,
      blockClamped: blockClamped,
      thresholdClamped: thresholdClamped,
      planesClamped: planesClamped,
      appliedFilter: applyFilter,
      reportOnly: target.reportOnly,
      pixelsUnchanged: !applyFilter,
      frameCount: request.frameCount,
      diagnostics: _diagnostics(
        target: target,
        filter: filter,
        block: block,
        alpha: alpha,
        beta: beta,
        gamma: gamma,
        delta: delta,
        planes: planes,
        blockClamped: blockClamped,
        thresholdClamped: thresholdClamped,
        planesClamped: planesClamped,
        applyFilter: applyFilter,
      ),
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  DeblockPlan planPreset(
    DeblockPresetId presetId, {
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    String? filter,
    int? block,
    double? alpha,
    double? beta,
    double? gamma,
    double? delta,
    int? planes,
  }) {
    return plan(
      DeblockRequest(
        width: width,
        height: height,
        frameRate: frameRate,
        durationSeconds: durationSeconds,
        presetId: presetId.id,
        filter: filter,
        block: block,
        alpha: alpha,
        beta: beta,
        gamma: gamma,
        delta: delta,
        planes: planes,
      ),
    );
  }
}

/// Canonical FFmpeg 7.1.5 graph: long option names in locked order
/// (`filter`, `block`, `alpha`, `beta`, `gamma`, `delta`). `planes`
/// is appended only when it is not the native default `15`.
String _compileDeblockFilter({
  required DeblockFilterType filter,
  required int block,
  required double alpha,
  required double beta,
  required double gamma,
  required double delta,
  required int planes,
}) {
  final buffer = StringBuffer(
    'deblock='
    'filter=${filter.id}:'
    'block=$block:'
    'alpha=${formatCanonicalDouble(alpha)}:'
    'beta=${formatCanonicalDouble(beta)}:'
    'gamma=${formatCanonicalDouble(gamma)}:'
    'delta=${formatCanonicalDouble(delta)}',
  );
  if (planes != deblockDefaultPlanes) {
    buffer.write(':planes=$planes');
  }
  return buffer.toString();
}

List<DeblockDiagnostic> _diagnostics({
  required DeblockPreset target,
  required DeblockFilterType filter,
  required int block,
  required double alpha,
  required double beta,
  required double gamma,
  required double delta,
  required int planes,
  required bool blockClamped,
  required bool thresholdClamped,
  required bool planesClamped,
  required bool applyFilter,
}) {
  final diagnostics = <DeblockDiagnostic>[];
  if (blockClamped) {
    diagnostics.add(
      DeblockDiagnostic(
        code: deblockBlockClamped,
        severity: DeblockSeverity.warning,
        messageZh:
            '调用方 block 超出 [4, 512]，已夹紧到本机 FFmpeg 7.1.5 合法范围，当前 block=$block。',
        messageEn:
            'Caller block was outside [4, 512] and was clamped into the native FFmpeg 7.1.5 range; resolved block=$block.',
      ),
    );
  }
  if (thresholdClamped) {
    diagnostics.add(
      DeblockDiagnostic(
        code: deblockThresholdClamped,
        severity: DeblockSeverity.warning,
        messageZh:
            '调用方阈值超出 [0, 1]，已夹紧到本机 FFmpeg 7.1.5 合法范围，当前 alpha=$alpha，beta=$beta，gamma=$gamma，delta=$delta。',
        messageEn:
            'Caller threshold was outside [0, 1] and was clamped into the native FFmpeg 7.1.5 range; resolved alpha=$alpha, beta=$beta, gamma=$gamma, delta=$delta.',
      ),
    );
  }
  if (planesClamped) {
    diagnostics.add(
      DeblockDiagnostic(
        code: deblockPlanesClamped,
        severity: DeblockSeverity.warning,
        messageZh:
            '调用方 planes 超出 [0, 15]，已夹紧到本机 FFmpeg 7.1.5 合法范围，当前 planes=$planes。',
        messageEn:
            'Caller planes was outside [0, 15] and was clamped into the native FFmpeg 7.1.5 range; resolved planes=$planes.',
      ),
    );
  }
  if (target.reportOnly) {
    diagnostics.add(
      DeblockDiagnostic(
        code: deblockReportOnly,
        severity: DeblockSeverity.info,
        messageZh: '仅报告预设不输出滤镜，也不改变像素；未伪造块效应检测强度。',
        messageEn: 'The report-only preset emits no filter and leaves pixels unchanged; no block-artifact detection intensity is invented.',
      ),
    );
  }
  if (applyFilter) {
    diagnostics.add(
      DeblockDiagnostic(
        code: deblockApplied,
        severity: DeblockSeverity.info,
        messageZh:
            '已按调用方/预设类型、块大小与阈值规划确定性 FFmpeg deblock 滤镜，未运行块效应检测。filter=${filter.id}，block=$block，planes=$planes。',
        messageEn:
            'A deterministic FFmpeg deblock filter was planned from the caller/preset type, block size and thresholds; no block-artifact detection was run. filter=${filter.id}, block=$block, planes=$planes.',
      ),
    );
  }
  return List<DeblockDiagnostic>.unmodifiable(diagnostics);
}
