/// Deterministic export bitrate budget and quality tradeoff planner.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:math' as math;

import 'export_budget_json.dart';
import 'export_budget_plan.dart';
import 'export_budget_preset.dart';
import 'export_budget_report.dart';
import 'export_budget_request.dart';
import 'export_budget_types.dart';
import 'export_budget_validate.dart';

/// Bytes in one mebibyte. Written as a product of small literals so
/// dart2js never sees a 64-bit integer constant.
const double _bytesPerMebibyte = 1024.0 * 1024.0;

/// H.264-equivalent bits-per-pixel at which additional bitrate yields
/// diminishing visual returns for a delivery encode.
const double _h264SaturationBpp = 0.32;

/// Target bits-per-pixel for Apple ProRes 422 (standard) at 1920x1080
/// 29.97 fps ≈ 147 Mbps, used as the mezzanine operating point.
const double _prores422TargetBpp = 2.366;

/// Descending "p" ladder applied to the short-side-equivalent dimension
/// (height for landscape, width for portrait).
const List<int> _resolutionLadder = [2160, 1440, 1080, 720, 540, 480, 360];

/// Frame-rate floor used when a first BPP tradeoff step drops a
/// high-frame-rate source (for example 60 → 30).
const double _bppTradeoffFpsFloor = 30.0;

/// Plans a single codec, or a ranked multi-codec comparison, under a
/// file-size budget.
final class ExportBudgetPlanner {
  const ExportBudgetPlanner();

  /// Compute a deterministic plan for a single [codec].
  ExportBudgetPlan plan({
    required ExportBudgetRequest request,
    required ExportVideoCodec codec,
  }) {
    return _planCodec(request, codec);
  }

  /// Compare every candidate codec in [request] and pick a recommended
  /// plan using a deterministic ranking.
  ExportQualityComparisonReport compare(ExportBudgetRequest request) {
    final plans = [
      for (final codec in request.candidateCodecs) _planCodec(request, codec),
    ];
    final recommendedIndex = _recommendIndex(plans);
    final recommended = plans[recommendedIndex];
    return ExportQualityComparisonReport(
      request: request,
      plans: plans,
      recommendedPlanIndex: recommendedIndex,
      recommendationReason: _recommendationReason(
        request: request,
        plans: plans,
        recommendedIndex: recommendedIndex,
        recommended: recommended,
      ),
    );
  }
}

ExportBudgetPlan _planCodec(
  ExportBudgetRequest request,
  ExportVideoCodec codec,
) {
  final warnings = <String>[];
  final preset = request.preset;
  final requiredBpp = request.requiredEffectiveBpp;

  var width = request.sourceWidth;
  var height = request.sourceHeight;
  var fps = request.sourceFps;

  final fitted = _fitInside(
    width: width,
    height: height,
    maxWidth: preset.maxWidth,
    maxHeight: preset.maxHeight,
  );
  if (fitted.width != width || fitted.height != height) {
    warnings.add(
      'Source ${width}x$height exceeds the preset cap of '
      '${preset.maxWidth}x${preset.maxHeight}; output starts at '
      '${fitted.width}x${fitted.height}.',
    );
    width = fitted.width;
    height = fitted.height;
  } else {
    // Even-align odd source dimensions without leaving the source box.
    final aligned = _fitInside(
      width: width,
      height: height,
      maxWidth: width,
      maxHeight: height,
    );
    width = aligned.width;
    height = aligned.height;
  }

  if (fps > preset.maxFps) {
    warnings.add(
      'Source frame rate ${formatCanonicalDouble(fps)} fps exceeds the '
      'preset cap of ${formatCanonicalDouble(preset.maxFps)} fps; output '
      'starts at ${formatCanonicalDouble(preset.maxFps)} fps.',
    );
    fps = preset.maxFps;
  }

  final startWidth = width;
  final startHeight = height;
  final startFps = fps;

  final container = codec.isMezzanine
      ? ExportContainerFormat.mov
      : preset.container;
  if (container != preset.container) {
    warnings.add(
      '${codec.displayName} is packaged as ${container.displayName} '
      'instead of ${preset.container.displayName}.',
    );
  }

  var allocation = _allocateBitrate(
    durationSeconds: request.durationSeconds,
    targetFileSizeMb: request.targetFileSizeMb,
    preferredAudioKbps: request.audioBitrateKbps,
    minAudioKbps: math.min(
      request.audioBitrateKbps,
      preset.minAudioBitrateKbps,
    ),
    muxingOverheadRatio: preset.muxingOverheadRatio,
    width: width,
    height: height,
    fps: fps,
    codec: codec,
  );
  _recordAllocationWarnings(allocation, warnings, request, preset);

  var bppDrivenFpsDrop = false;
  var bppDrivenResDrop = false;

  if (!_meetsRequiredBpp(allocation, codec, width, height, fps, requiredBpp) &&
      fps > _bppTradeoffFpsFloor) {
    fps = _bppTradeoffFpsFloor;
    bppDrivenFpsDrop = true;
    allocation = _allocateBitrate(
      durationSeconds: request.durationSeconds,
      targetFileSizeMb: request.targetFileSizeMb,
      preferredAudioKbps: request.audioBitrateKbps,
      minAudioKbps: math.min(
        request.audioBitrateKbps,
        preset.minAudioBitrateKbps,
      ),
      muxingOverheadRatio: preset.muxingOverheadRatio,
      width: width,
      height: height,
      fps: fps,
      codec: codec,
    );
  }

  while (!_meetsRequiredBpp(
    allocation,
    codec,
    width,
    height,
    fps,
    requiredBpp,
  )) {
    final next = _nextLadderSize(
      currentWidth: width,
      currentHeight: height,
      sourceWidth: request.sourceWidth,
      sourceHeight: request.sourceHeight,
    );
    if (next == null) {
      break;
    }
    width = next.width;
    height = next.height;
    bppDrivenResDrop = true;
    allocation = _allocateBitrate(
      durationSeconds: request.durationSeconds,
      targetFileSizeMb: request.targetFileSizeMb,
      preferredAudioKbps: request.audioBitrateKbps,
      minAudioKbps: math.min(
        request.audioBitrateKbps,
        preset.minAudioBitrateKbps,
      ),
      muxingOverheadRatio: preset.muxingOverheadRatio,
      width: width,
      height: height,
      fps: fps,
      codec: codec,
    );
  }

  final rawBpp = _rawBpp(
    videoBitrateKbps: allocation.videoBitrateKbps,
    width: width,
    height: height,
    fps: fps,
  );
  final effectiveBpp = canonicalizeFinite(
    rawBpp * _effectiveEfficiency(codec),
    'effectiveBpp',
  );
  final meetsMin = effectiveBpp + 1e-12 >= requiredBpp;
  if (!meetsMin) {
    warnings.add(
      'Effective BPP ${formatCanonicalDouble(effectiveBpp)} is still '
      'below the scene-adjusted minimum '
      '${formatCanonicalDouble(requiredBpp)} even at '
      '${width}x$height @ ${formatCanonicalDouble(fps)} fps.',
    );
  }

  final downscaled =
      width < request.sourceWidth || height < request.sourceHeight;
  final reducedFps = fps + 1e-12 < request.sourceFps;
  final tradeoffReason = _tradeoffReason(
    request: request,
    startWidth: startWidth,
    startHeight: startHeight,
    startFps: startFps,
    width: width,
    height: height,
    fps: fps,
    bppDrivenFpsDrop: bppDrivenFpsDrop,
    bppDrivenResDrop: bppDrivenResDrop,
    downscaled: downscaled,
    reducedFps: reducedFps,
  );

  final quality = _qualityScore(
    effectiveBpp: effectiveBpp,
    requiredEffectiveBpp: requiredBpp,
    outputWidth: width,
    outputHeight: height,
    sourceWidth: request.sourceWidth,
    sourceHeight: request.sourceHeight,
    outputFps: fps,
    sourceFps: request.sourceFps,
    scene: request.sceneComplexity,
  );
  final vmaf = _vmafProxy(
    effectiveBpp: effectiveBpp,
    requiredEffectiveBpp: requiredBpp,
    outputWidth: width,
    outputHeight: height,
    sourceWidth: request.sourceWidth,
    sourceHeight: request.sourceHeight,
    outputFps: fps,
    sourceFps: request.sourceFps,
    scene: request.sceneComplexity,
  );

  final nearCap =
      allocation.estimatedTotalSizeMb + 1e-9 >= 0.92 * request.targetFileSizeMb;
  final saturation = _saturationBitrateKbps(codec, width, height, fps);
  final tightness = saturation > 0
      ? allocation.videoBitrateKbps / saturation
      : 1.0;
  final twoPass = _twoPassAdvice(
    codec: codec,
    isFeasible:
        allocation.isFeasible &&
        (allocation.fitsBudget || !allocation.budgetImpossible),
    videoBitrateKbps: allocation.videoBitrateKbps,
    tightness: tightness,
    nearCap: nearCap,
    highMotion:
        request.sceneComplexity == ExportSceneComplexity.highMotionGaming,
    budgetImpossible: allocation.budgetImpossible,
  );

  if (allocation.fitsBudget) {
    // already recorded
  } else if (!warnings.any((w) => w.contains('exceeds the target budget'))) {
    warnings.add(
      'Estimated size ${formatCanonicalDouble(allocation.estimatedTotalSizeMb)} '
      'MB exceeds the target budget of '
      '${formatCanonicalDouble(request.targetFileSizeMb)} MB.',
    );
  }

  final isFeasible = allocation.isFeasible && allocation.fitsBudget && meetsMin;

  return ExportBudgetPlan(
    codec: codec,
    container: container,
    outputWidth: width,
    outputHeight: height,
    outputFps: fps,
    videoBitrateKbps: allocation.videoBitrateKbps,
    audioBitrateKbps: allocation.audioBitrateKbps,
    audioBytes: allocation.audioBytes,
    videoBytes: allocation.videoBytes,
    muxingOverheadBytes: allocation.muxingOverheadBytes,
    muxingOverheadMb: allocation.muxingOverheadMb,
    estimatedTotalSizeMb: allocation.estimatedTotalSizeMb,
    rawBpp: rawBpp,
    effectiveBpp: effectiveBpp,
    requiredEffectiveBpp: requiredBpp,
    qualityScore: quality,
    estimatedVmafLow: vmaf.low,
    estimatedVmafHigh: vmaf.high,
    recommendTwoPass: twoPass.recommend,
    twoPassReason: twoPass.reason,
    downscaledResolution: downscaled,
    reducedFrameRate: reducedFps,
    tradeoffReason: tradeoffReason,
    isFeasible: isFeasible,
    meetsMinAcceptableBpp: meetsMin,
    warnings: warnings,
  );
}

class _Allocation {
  const _Allocation({
    required this.videoBitrateKbps,
    required this.audioBitrateKbps,
    required this.audioReduced,
    required this.audioBytes,
    required this.videoBytes,
    required this.muxingOverheadBytes,
    required this.muxingOverheadMb,
    required this.estimatedTotalSizeMb,
    required this.fitsBudget,
    required this.hitSaturation,
    required this.budgetImpossible,
    required this.isFeasible,
  });

  final int videoBitrateKbps;
  final int audioBitrateKbps;
  final bool audioReduced;
  final double audioBytes;
  final double videoBytes;
  final double muxingOverheadBytes;
  final double muxingOverheadMb;
  final double estimatedTotalSizeMb;
  final bool fitsBudget;
  final bool hitSaturation;
  final bool budgetImpossible;
  final bool isFeasible;
}

class _Size {
  const _Size(this.width, this.height);

  final int width;
  final int height;
}

class _VmafInterval {
  const _VmafInterval(this.low, this.high);

  final double low;
  final double high;
}

class _TwoPassAdvice {
  const _TwoPassAdvice({required this.recommend, required this.reason});

  final bool recommend;
  final String reason;
}

_Allocation _allocateBitrate({
  required double durationSeconds,
  required double targetFileSizeMb,
  required int preferredAudioKbps,
  required int minAudioKbps,
  required double muxingOverheadRatio,
  required int width,
  required int height,
  required double fps,
  required ExportVideoCodec codec,
}) {
  final targetBytes = targetFileSizeMb * _bytesPerMebibyte;
  final mediaBudgetBytes = targetBytes / (1.0 + muxingOverheadRatio);

  var audioKbps = preferredAudioKbps;
  var audioBytes = _bytesForKbps(audioKbps, durationSeconds);
  var videoBudgetBytes = mediaBudgetBytes - audioBytes;
  var audioReduced = false;

  if (videoBudgetBytes <= 0.0) {
    audioKbps = minAudioKbps;
    audioBytes = _bytesForKbps(audioKbps, durationSeconds);
    videoBudgetBytes = mediaBudgetBytes - audioBytes;
    audioReduced = audioKbps < preferredAudioKbps;
  }

  var budgetImpossible = false;
  var videoKbps = 0;
  if (videoBudgetBytes <= 0.0) {
    budgetImpossible = true;
    videoKbps = 0;
  } else {
    final rawKbps = videoBudgetBytes * 8.0 / durationSeconds / 1000.0;
    videoKbps = rawKbps.isFinite ? rawKbps.floor() : 0;
    if (videoKbps < 0) {
      videoKbps = 0;
    }
  }

  final saturation = _saturationBitrateKbps(codec, width, height, fps);
  var hitSaturation = false;
  if (!budgetImpossible && videoKbps > saturation) {
    videoKbps = saturation;
    hitSaturation = true;
  }

  // Recompute elementary-stream and mux sizes from the integer rates
  // actually used, so rounding cannot produce a negative rate.
  audioBytes = _bytesForKbps(audioKbps, durationSeconds);
  final videoBytes = _bytesForKbps(videoKbps, durationSeconds);
  final muxBytes = (audioBytes + videoBytes) * muxingOverheadRatio;
  final totalBytes = audioBytes + videoBytes + muxBytes;
  final totalMb = canonicalizeFinite(
    totalBytes / _bytesPerMebibyte,
    'estimatedTotalSizeMb',
  );
  final fitsBudget = totalMb <= targetFileSizeMb + 1e-9;
  final isFeasible = !budgetImpossible && videoKbps > 0 && fitsBudget;

  return _Allocation(
    videoBitrateKbps: videoKbps,
    audioBitrateKbps: audioKbps,
    audioReduced: audioReduced,
    audioBytes: canonicalizeFinite(audioBytes, 'audioBytes'),
    videoBytes: canonicalizeFinite(videoBytes, 'videoBytes'),
    muxingOverheadBytes: canonicalizeFinite(muxBytes, 'muxingOverheadBytes'),
    muxingOverheadMb: canonicalizeFinite(
      muxBytes / _bytesPerMebibyte,
      'muxingOverheadMb',
    ),
    estimatedTotalSizeMb: totalMb,
    fitsBudget: fitsBudget,
    hitSaturation: hitSaturation,
    budgetImpossible: budgetImpossible,
    isFeasible: isFeasible,
  );
}

void _recordAllocationWarnings(
  _Allocation allocation,
  List<String> warnings,
  ExportBudgetRequest request,
  ExportBudgetPreset preset,
) {
  if (allocation.audioReduced) {
    warnings.add(
      'Audio bitrate reduced from ${request.audioBitrateKbps} to '
      '${allocation.audioBitrateKbps} kbps to leave room for video under '
      'the ${formatCanonicalDouble(request.targetFileSizeMb)} MB budget.',
    );
  }
  if (allocation.budgetImpossible) {
    warnings.add(
      'Target budget of ${formatCanonicalDouble(request.targetFileSizeMb)} MB '
      'cannot accommodate minimum audio (${preset.minAudioBitrateKbps} kbps) '
      'plus container overhead for '
      '${formatCanonicalDouble(request.durationSeconds)} s; video bitrate '
      'is clamped to 0 kbps.',
    );
  }
}

double _bytesForKbps(int kbps, double durationSeconds) =>
    kbps * 1000.0 / 8.0 * durationSeconds;

int _saturationBitrateKbps(
  ExportVideoCodec codec,
  int width,
  int height,
  double fps,
) {
  final pixelsPerSecond = width.toDouble() * height.toDouble() * fps;
  final bpp = codec.isMezzanine
      ? _prores422TargetBpp
      : _h264SaturationBpp / codec.efficiency;
  final kbps = bpp * pixelsPerSecond / 1000.0;
  if (!kbps.isFinite || kbps <= 0.0) {
    return 0;
  }
  return math.max(1, kbps.floor());
}

double _rawBpp({
  required int videoBitrateKbps,
  required int width,
  required int height,
  required double fps,
}) {
  final pixelsPerSecond = width.toDouble() * height.toDouble() * fps;
  if (pixelsPerSecond <= 0.0) {
    return 0.0;
  }
  return canonicalizeFinite(
    (videoBitrateKbps * 1000.0) / pixelsPerSecond,
    'rawBpp',
  );
}

double _effectiveEfficiency(ExportVideoCodec codec) =>
    codec.isMezzanine ? 1.0 : codec.efficiency;

bool _meetsRequiredBpp(
  _Allocation allocation,
  ExportVideoCodec codec,
  int width,
  int height,
  double fps,
  double requiredBpp,
) {
  final raw = _rawBpp(
    videoBitrateKbps: allocation.videoBitrateKbps,
    width: width,
    height: height,
    fps: fps,
  );
  return raw * _effectiveEfficiency(codec) + 1e-12 >= requiredBpp;
}

int _evenFloor(int value) {
  if (value <= 2) {
    return 2;
  }
  return value.isEven ? value : value - 1;
}

_Size _fitInside({
  required int width,
  required int height,
  required int maxWidth,
  required int maxHeight,
}) {
  final boxW = _evenFloor(maxWidth);
  final boxH = _evenFloor(maxHeight);
  final scale = math.min(1.0, math.min(boxW / width, boxH / height));
  var outW = _evenFloor((width * scale).floor());
  var outH = _evenFloor((height * scale).floor());
  if (outW > boxW) {
    outW = boxW;
  }
  if (outH > boxH) {
    outH = boxH;
  }
  if (outW < 2) {
    outW = 2;
  }
  if (outH < 2) {
    outH = 2;
  }
  return _Size(outW, outH);
}

_Size? _nextLadderSize({
  required int currentWidth,
  required int currentHeight,
  required int sourceWidth,
  required int sourceHeight,
}) {
  final portrait = sourceHeight > sourceWidth;
  final currentMajor = portrait ? currentWidth : currentHeight;
  for (final rung in _resolutionLadder) {
    if (rung >= currentMajor) {
      continue;
    }
    final scale = portrait ? rung / sourceWidth : rung / sourceHeight;
    var width = _evenFloor((sourceWidth * scale).round());
    var height = _evenFloor((sourceHeight * scale).round());
    if (width > currentWidth) {
      width = _evenFloor(currentWidth);
    }
    if (height > currentHeight) {
      height = _evenFloor(currentHeight);
    }
    if (width < 2) {
      width = 2;
    }
    if (height < 2) {
      height = 2;
    }
    if (width * height < currentWidth * currentHeight &&
        (width < currentWidth || height < currentHeight)) {
      return _Size(width, height);
    }
  }
  return null;
}

String _tradeoffReason({
  required ExportBudgetRequest request,
  required int startWidth,
  required int startHeight,
  required double startFps,
  required int width,
  required int height,
  required double fps,
  required bool bppDrivenFpsDrop,
  required bool bppDrivenResDrop,
  required bool downscaled,
  required bool reducedFps,
}) {
  if (bppDrivenFpsDrop && bppDrivenResDrop) {
    return 'Frame rate reduced from '
        '${formatCanonicalDouble(startFps)} to ${formatCanonicalDouble(fps)} '
        'fps and resolution reduced from ${startWidth}x$startHeight to '
        '${width}x$height to keep effective bits-per-pixel at or above the '
        'scene-adjusted minimum.';
  }
  if (bppDrivenResDrop) {
    return 'Resolution reduced from ${startWidth}x$startHeight to '
        '${width}x$height to keep effective bits-per-pixel at or above the '
        'scene-adjusted minimum.';
  }
  if (bppDrivenFpsDrop) {
    return 'Frame rate reduced from '
        '${formatCanonicalDouble(startFps)} to ${formatCanonicalDouble(fps)} '
        'fps to keep effective bits-per-pixel at or above the '
        'scene-adjusted minimum.';
  }
  if (downscaled && reducedFps) {
    return 'Output clamped to the preset maximum of ${width}x$height @ '
        '${formatCanonicalDouble(fps)} fps.';
  }
  if (downscaled) {
    return 'Output clamped to the preset maximum resolution of '
        '${width}x$height, keeping ${formatCanonicalDouble(fps)} fps.';
  }
  if (reducedFps) {
    return 'Output clamped to the preset maximum of '
        '${formatCanonicalDouble(fps)} fps.';
  }
  return '';
}

double _qualityScore({
  required double effectiveBpp,
  required double requiredEffectiveBpp,
  required int outputWidth,
  required int outputHeight,
  required int sourceWidth,
  required int sourceHeight,
  required double outputFps,
  required double sourceFps,
  required ExportSceneComplexity scene,
}) {
  final bppRatio = requiredEffectiveBpp > 0.0
      ? effectiveBpp / requiredEffectiveBpp
      : 1.0;
  // Meeting the scene-adjusted minimum is "enough bits". Extra BPP
  // earned only by downscaling further is lightly rewarded so that
  // retaining resolution remains the dominant tight-budget lever.
  final adequacy = 100.0 * (1.0 - math.exp(-2.5 * math.min(bppRatio, 1.0)));
  final headroom =
      100.0 * (1.0 - math.exp(-0.35 * math.max(0.0, bppRatio - 1.0)));
  final sourcePixels = sourceWidth.toDouble() * sourceHeight.toDouble();
  final outputPixels = outputWidth.toDouble() * outputHeight.toDouble();
  final scaleRetention = sourcePixels > 0.0
      ? math.sqrt((outputPixels / sourcePixels).clamp(0.0, 1.0))
      : 1.0;
  final fpsRetention = sourceFps > 0.0
      ? (outputFps / sourceFps).clamp(0.0, 1.0)
      : 1.0;
  final sceneEase = ((1.60 - scene.bppDemandFactor) / 1.20 * 100.0).clamp(
    0.0,
    100.0,
  );
  final score =
      0.36 * adequacy +
      0.10 * headroom +
      0.34 * (100.0 * scaleRetention) +
      0.10 * (100.0 * fpsRetention) +
      0.10 * sceneEase;
  return canonicalizeFinite(score.clamp(0.0, 100.0), 'qualityScore');
}

_VmafInterval _vmafProxy({
  required double effectiveBpp,
  required double requiredEffectiveBpp,
  required int outputWidth,
  required int outputHeight,
  required int sourceWidth,
  required int sourceHeight,
  required double outputFps,
  required double sourceFps,
  required ExportSceneComplexity scene,
}) {
  final bppRatio = requiredEffectiveBpp > 0.0
      ? effectiveBpp / requiredEffectiveBpp
      : 1.0;
  final sourcePixels = sourceWidth.toDouble() * sourceHeight.toDouble();
  final outputPixels = outputWidth.toDouble() * outputHeight.toDouble();
  final scaleRetention = sourcePixels > 0.0
      ? math.sqrt((outputPixels / sourcePixels).clamp(0.0, 1.0))
      : 1.0;
  final fpsRetention = sourceFps > 0.0
      ? (outputFps / sourceFps).clamp(0.0, 1.0)
      : 1.0;
  final sceneEase = ((1.60 - scene.bppDemandFactor) / 1.20).clamp(0.0, 1.0);
  final adequacy = 1.0 - math.exp(-2.5 * math.min(bppRatio, 1.0));
  final headroom = 1.0 - math.exp(-0.35 * math.max(0.0, bppRatio - 1.0));
  final center =
      18.0 +
      36.0 * adequacy +
      6.0 * headroom +
      14.0 * sceneEase +
      28.0 * scaleRetention +
      8.0 * fpsRetention;
  final spread =
      3.5 +
      6.0 * (1.0 - math.min(bppRatio, 1.0)) +
      3.0 * (1.0 - scaleRetention);
  var low = canonicalizeFinite(
    (center - spread).clamp(0.0, 100.0),
    'estimatedVmafLow',
  );
  var high = canonicalizeFinite(
    (center + spread).clamp(0.0, 100.0),
    'estimatedVmafHigh',
  );
  if (low > high) {
    low = high;
  }
  return _VmafInterval(low, high);
}

_TwoPassAdvice _twoPassAdvice({
  required ExportVideoCodec codec,
  required bool isFeasible,
  required int videoBitrateKbps,
  required double tightness,
  required bool nearCap,
  required bool highMotion,
  required bool budgetImpossible,
}) {
  if (codec.isMezzanine) {
    return const _TwoPassAdvice(
      recommend: false,
      reason: 'ProRes is an intra-frame mezzanine codec; two-pass VBR does not apply.',
    );
  }
  if (budgetImpossible || videoBitrateKbps <= 0) {
    return const _TwoPassAdvice(
      recommend: false,
      reason:
          'The budget cannot allocate a positive video bitrate, so two-pass '
          'encoding is not applicable.',
    );
  }
  if (highMotion && nearCap && tightness < 0.90) {
    return const _TwoPassAdvice(
      recommend: true,
      reason:
          'High-motion content under a tight size cap strongly benefits '
          'from two-pass rate control to hold the budget without stressing '
          'action peaks.',
    );
  }
  if (nearCap && tightness < 0.85) {
    return const _TwoPassAdvice(
      recommend: true,
      reason:
          'The size cap is binding and the allocated video bitrate is well '
          'below the codec saturation point, so two-pass VBR is recommended '
          'to hit the budget accurately.',
    );
  }
  if (nearCap && tightness < 0.95) {
    return const _TwoPassAdvice(
      recommend: true,
      reason:
          'A strict file-size cap with a constrained bitrate benefits from '
          'two-pass rate control.',
    );
  }
  if (!nearCap && tightness >= 0.95) {
    return const _TwoPassAdvice(
      recommend: false,
      reason:
          'The budget is generous enough to operate at the codec saturation '
          'bitrate, so two-pass rate control is unnecessary.',
    );
  }
  return const _TwoPassAdvice(
    recommend: false,
    reason:
        'The allocated bitrate and remaining size headroom do not require '
        'two-pass rate control.',
  );
}

int _recommendIndex(List<ExportBudgetPlan> plans) {
  var best = 0;
  for (var i = 1; i < plans.length; i++) {
    if (_rank(plans[i], plans[best]) > 0) {
      best = i;
    }
  }
  return best;
}

/// Positive when [a] should outrank [b].
int _rank(ExportBudgetPlan a, ExportBudgetPlan b) {
  final feasible = (a.isFeasible ? 1 : 0) - (b.isFeasible ? 1 : 0);
  if (feasible != 0) {
    return feasible;
  }
  if (a.qualityScore != b.qualityScore) {
    return a.qualityScore > b.qualityScore ? 1 : -1;
  }
  final minBpp =
      (a.meetsMinAcceptableBpp ? 1 : 0) - (b.meetsMinAcceptableBpp ? 1 : 0);
  if (minBpp != 0) {
    return minBpp;
  }
  final aPixels = a.outputWidth.toDouble() * a.outputHeight.toDouble();
  final bPixels = b.outputWidth.toDouble() * b.outputHeight.toDouble();
  if (aPixels != bPixels) {
    return aPixels > bPixels ? 1 : -1;
  }
  if (a.outputFps != b.outputFps) {
    return a.outputFps > b.outputFps ? 1 : -1;
  }
  if (a.codec.efficiency != b.codec.efficiency) {
    return a.codec.efficiency > b.codec.efficiency ? 1 : -1;
  }
  return 0;
}

String _recommendationReason({
  required ExportBudgetRequest request,
  required List<ExportBudgetPlan> plans,
  required int recommendedIndex,
  required ExportBudgetPlan recommended,
}) {
  final others = <String>[
    for (var i = 0; i < plans.length; i++)
      if (i != recommendedIndex)
        '${plans[i].codec.displayName} '
            '(${formatCanonicalDouble(plans[i].qualityScore)})',
  ];
  final scorePhrase = others.isEmpty
      ? 'quality score ${formatCanonicalDouble(recommended.qualityScore)}'
      : 'quality score ${formatCanonicalDouble(recommended.qualityScore)} versus ${others.join(', ')}';
  final feasibility = recommended.isFeasible
      ? 'it fits the ${formatCanonicalDouble(request.targetFileSizeMb)} MB budget'
      : 'it is the least-compromised option under a budget that cannot fully be met';
  return '${recommended.codec.displayName} is recommended because $feasibility, '
      'retains ${recommended.outputResolutionLabel} at '
      '${formatCanonicalDouble(recommended.outputFps)} fps, and has $scorePhrase.';
}
