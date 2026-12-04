/// Single-codec export budget plan produced by [ExportBudgetPlanner].
/// Web-safe: this library does not import the dart IO library.
library;

import 'export_budget_json.dart';
import 'export_budget_types.dart';
import 'export_budget_validate.dart';

/// Deterministic bitrate, geometry, and quality estimate for one codec.
final class ExportBudgetPlan {
  factory ExportBudgetPlan({
    required ExportVideoCodec codec,
    required ExportContainerFormat container,
    required int outputWidth,
    required int outputHeight,
    required double outputFps,
    required int videoBitrateKbps,
    required int audioBitrateKbps,
    required double audioBytes,
    required double videoBytes,
    required double muxingOverheadBytes,
    required double muxingOverheadMb,
    required double estimatedTotalSizeMb,
    required double rawBpp,
    required double effectiveBpp,
    required double requiredEffectiveBpp,
    required double qualityScore,
    required double estimatedVmafLow,
    required double estimatedVmafHigh,
    required bool recommendTwoPass,
    required String twoPassReason,
    required bool downscaledResolution,
    required bool reducedFrameRate,
    required String tradeoffReason,
    required bool isFeasible,
    required bool meetsMinAcceptableBpp,
    required List<String> warnings,
  }) {
    final width = requireIntArg(outputWidth, 'outputWidth', min: 2);
    final height = requireIntArg(outputHeight, 'outputHeight', min: 2);
    final fps = requirePositiveFinite(outputFps, 'outputFps');
    final videoKbps = requireIntArg(
      videoBitrateKbps,
      'videoBitrateKbps',
      min: 0,
    );
    final audioKbps = requireIntArg(
      audioBitrateKbps,
      'audioBitrateKbps',
      min: 0,
    );
    final audio = requireNonNegativeFinite(audioBytes, 'audioBytes');
    final video = requireNonNegativeFinite(videoBytes, 'videoBytes');
    final muxBytes = requireNonNegativeFinite(
      muxingOverheadBytes,
      'muxingOverheadBytes',
    );
    final muxMb = requireNonNegativeFinite(
      muxingOverheadMb,
      'muxingOverheadMb',
    );
    final totalMb = requireNonNegativeFinite(
      estimatedTotalSizeMb,
      'estimatedTotalSizeMb',
    );
    final raw = requireNonNegativeFinite(rawBpp, 'rawBpp');
    final effective = requireNonNegativeFinite(effectiveBpp, 'effectiveBpp');
    final required = requirePositiveFinite(
      requiredEffectiveBpp,
      'requiredEffectiveBpp',
    );
    final score = _requireUnitScore(qualityScore, 'qualityScore');
    final vmafLow = _requireUnitScore(estimatedVmafLow, 'estimatedVmafLow');
    final vmafHigh = _requireUnitScore(estimatedVmafHigh, 'estimatedVmafHigh');
    if (vmafLow > vmafHigh) {
      throw ArgumentError.value(
        estimatedVmafLow,
        'estimatedVmafLow',
        'must be <= estimatedVmafHigh ($vmafHigh)',
      );
    }
    final twoPass = requireNonEmptyString(twoPassReason, 'twoPassReason');
    final warningsCopy = List<String>.unmodifiable([
      for (final warning in warnings)
        requireNonEmptyString(warning, 'warnings'),
    ]);
    return ExportBudgetPlan._(
      codec: codec,
      container: container,
      outputWidth: width,
      outputHeight: height,
      outputFps: fps,
      videoBitrateKbps: videoKbps,
      audioBitrateKbps: audioKbps,
      audioBytes: audio,
      videoBytes: video,
      muxingOverheadBytes: muxBytes,
      muxingOverheadMb: muxMb,
      estimatedTotalSizeMb: totalMb,
      rawBpp: raw,
      effectiveBpp: effective,
      requiredEffectiveBpp: required,
      qualityScore: score,
      estimatedVmafLow: vmafLow,
      estimatedVmafHigh: vmafHigh,
      recommendTwoPass: recommendTwoPass,
      twoPassReason: twoPass,
      downscaledResolution: downscaledResolution,
      reducedFrameRate: reducedFrameRate,
      tradeoffReason: tradeoffReason.trim(),
      isFeasible: isFeasible,
      meetsMinAcceptableBpp: meetsMinAcceptableBpp,
      warnings: warningsCopy,
    );
  }

  const ExportBudgetPlan._({
    required this.codec,
    required this.container,
    required this.outputWidth,
    required this.outputHeight,
    required this.outputFps,
    required this.videoBitrateKbps,
    required this.audioBitrateKbps,
    required this.audioBytes,
    required this.videoBytes,
    required this.muxingOverheadBytes,
    required this.muxingOverheadMb,
    required this.estimatedTotalSizeMb,
    required this.rawBpp,
    required this.effectiveBpp,
    required this.requiredEffectiveBpp,
    required this.qualityScore,
    required this.estimatedVmafLow,
    required this.estimatedVmafHigh,
    required this.recommendTwoPass,
    required this.twoPassReason,
    required this.downscaledResolution,
    required this.reducedFrameRate,
    required this.tradeoffReason,
    required this.isFeasible,
    required this.meetsMinAcceptableBpp,
    required this.warnings,
  });

  final ExportVideoCodec codec;
  final ExportContainerFormat container;
  final int outputWidth;
  final int outputHeight;
  final double outputFps;
  final int videoBitrateKbps;
  final int audioBitrateKbps;
  final double audioBytes;
  final double videoBytes;
  final double muxingOverheadBytes;
  final double muxingOverheadMb;
  final double estimatedTotalSizeMb;
  final double rawBpp;
  final double effectiveBpp;
  final double requiredEffectiveBpp;

  /// Deterministic 0–100 quality score.
  final double qualityScore;

  /// Lower bound of the deterministic VMAF *proxy* interval (not a
  /// measured VMAF run).
  final double estimatedVmafLow;

  /// Upper bound of the deterministic VMAF *proxy* interval.
  final double estimatedVmafHigh;
  final bool recommendTwoPass;
  final String twoPassReason;
  final bool downscaledResolution;
  final bool reducedFrameRate;

  /// Human-readable explanation of any geometry or frame-rate tradeoff.
  /// Empty when the output matches the source after even alignment and
  /// preset caps only required no additional BPP-driven change.
  final String tradeoffReason;
  final bool isFeasible;
  final bool meetsMinAcceptableBpp;
  final List<String> warnings;

  /// Even-aligned `WIDTHxHEIGHT` label for Markdown and reasons.
  String get outputResolutionLabel => '${outputWidth}x$outputHeight';

  factory ExportBudgetPlan.fromJson(Object? json, {String path = 'plan'}) {
    final map = asJsonMap(json, path);
    return ExportBudgetPlan(
      codec: ExportVideoCodec.fromJson(map['codec'], path: '$path.codec'),
      container: ExportContainerFormat.fromJson(
        map['container'],
        path: '$path.container',
      ),
      outputWidth: requireJsonInt(
        map['outputWidth'],
        '$path.outputWidth',
        min: 2,
      ),
      outputHeight: requireJsonInt(
        map['outputHeight'],
        '$path.outputHeight',
        min: 2,
      ),
      outputFps: requireJsonPositiveFinite(map['outputFps'], '$path.outputFps'),
      videoBitrateKbps: requireJsonInt(
        map['videoBitrateKbps'],
        '$path.videoBitrateKbps',
        min: 0,
      ),
      audioBitrateKbps: requireJsonInt(
        map['audioBitrateKbps'],
        '$path.audioBitrateKbps',
        min: 0,
      ),
      audioBytes: requireJsonNonNegativeFinite(
        map['audioBytes'],
        '$path.audioBytes',
      ),
      videoBytes: requireJsonNonNegativeFinite(
        map['videoBytes'],
        '$path.videoBytes',
      ),
      muxingOverheadBytes: requireJsonNonNegativeFinite(
        map['muxingOverheadBytes'],
        '$path.muxingOverheadBytes',
      ),
      muxingOverheadMb: requireJsonNonNegativeFinite(
        map['muxingOverheadMb'],
        '$path.muxingOverheadMb',
      ),
      estimatedTotalSizeMb: requireJsonNonNegativeFinite(
        map['estimatedTotalSizeMb'],
        '$path.estimatedTotalSizeMb',
      ),
      rawBpp: requireJsonNonNegativeFinite(map['rawBpp'], '$path.rawBpp'),
      effectiveBpp: requireJsonNonNegativeFinite(
        map['effectiveBpp'],
        '$path.effectiveBpp',
      ),
      requiredEffectiveBpp: requireJsonPositiveFinite(
        map['requiredEffectiveBpp'],
        '$path.requiredEffectiveBpp',
      ),
      qualityScore: requireJsonFinite(
        map['qualityScore'],
        '$path.qualityScore',
      ),
      estimatedVmafLow: requireJsonFinite(
        map['estimatedVmafLow'],
        '$path.estimatedVmafLow',
      ),
      estimatedVmafHigh: requireJsonFinite(
        map['estimatedVmafHigh'],
        '$path.estimatedVmafHigh',
      ),
      recommendTwoPass: requireJsonBool(
        map['recommendTwoPass'],
        '$path.recommendTwoPass',
      ),
      twoPassReason: requireJsonString(
        map['twoPassReason'],
        '$path.twoPassReason',
      ),
      downscaledResolution: requireJsonBool(
        map['downscaledResolution'],
        '$path.downscaledResolution',
      ),
      reducedFrameRate: requireJsonBool(
        map['reducedFrameRate'],
        '$path.reducedFrameRate',
      ),
      tradeoffReason: map['tradeoffReason'] == null
          ? ''
          : (map['tradeoffReason'] is String
                ? (map['tradeoffReason'] as String)
                : throwInvalidJson(
                    '$path.tradeoffReason',
                    expected: 'expected a string',
                  )),
      isFeasible: requireJsonBool(map['isFeasible'], '$path.isFeasible'),
      meetsMinAcceptableBpp: requireJsonBool(
        map['meetsMinAcceptableBpp'],
        '$path.meetsMinAcceptableBpp',
      ),
      warnings: [
        for (final item in requireJsonList(map['warnings'], '$path.warnings'))
          requireJsonString(item, '$path.warnings[]'),
      ],
    );
  }

  Map<String, Object?> toJson() => toCanonicalJson();

  Map<String, Object?> toCanonicalJson() => orderedMap({
    'audioBitrateKbps': audioBitrateKbps,
    'audioBytes': audioBytes,
    'codec': codec.id,
    'container': container.id,
    'downscaledResolution': downscaledResolution,
    'effectiveBpp': effectiveBpp,
    'estimatedTotalSizeMb': estimatedTotalSizeMb,
    'estimatedVmafHigh': estimatedVmafHigh,
    'estimatedVmafLow': estimatedVmafLow,
    'isFeasible': isFeasible,
    'meetsMinAcceptableBpp': meetsMinAcceptableBpp,
    'muxingOverheadBytes': muxingOverheadBytes,
    'muxingOverheadMb': muxingOverheadMb,
    'outputFps': outputFps,
    'outputHeight': outputHeight,
    'outputWidth': outputWidth,
    'qualityScore': qualityScore,
    'rawBpp': rawBpp,
    'recommendTwoPass': recommendTwoPass,
    'reducedFrameRate': reducedFrameRate,
    'requiredEffectiveBpp': requiredEffectiveBpp,
    'tradeoffReason': tradeoffReason,
    'twoPassReason': twoPassReason,
    'videoBitrateKbps': videoBitrateKbps,
    'videoBytes': videoBytes,
    'warnings': warnings,
  });

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  @override
  bool operator ==(Object other) =>
      other is ExportBudgetPlan &&
      other.codec == codec &&
      other.container == container &&
      other.outputWidth == outputWidth &&
      other.outputHeight == outputHeight &&
      other.outputFps == outputFps &&
      other.videoBitrateKbps == videoBitrateKbps &&
      other.audioBitrateKbps == audioBitrateKbps &&
      other.audioBytes == audioBytes &&
      other.videoBytes == videoBytes &&
      other.muxingOverheadBytes == muxingOverheadBytes &&
      other.muxingOverheadMb == muxingOverheadMb &&
      other.estimatedTotalSizeMb == estimatedTotalSizeMb &&
      other.rawBpp == rawBpp &&
      other.effectiveBpp == effectiveBpp &&
      other.requiredEffectiveBpp == requiredEffectiveBpp &&
      other.qualityScore == qualityScore &&
      other.estimatedVmafLow == estimatedVmafLow &&
      other.estimatedVmafHigh == estimatedVmafHigh &&
      other.recommendTwoPass == recommendTwoPass &&
      other.twoPassReason == twoPassReason &&
      other.downscaledResolution == downscaledResolution &&
      other.reducedFrameRate == reducedFrameRate &&
      other.tradeoffReason == tradeoffReason &&
      other.isFeasible == isFeasible &&
      other.meetsMinAcceptableBpp == meetsMinAcceptableBpp &&
      listEquals(other.warnings, warnings);

  @override
  int get hashCode => Object.hash(
    codec,
    container,
    outputWidth,
    outputHeight,
    outputFps,
    videoBitrateKbps,
    audioBitrateKbps,
    audioBytes,
    videoBytes,
    muxingOverheadBytes,
    muxingOverheadMb,
    estimatedTotalSizeMb,
    rawBpp,
    effectiveBpp,
    requiredEffectiveBpp,
    qualityScore,
    estimatedVmafLow,
    Object.hash(
      estimatedVmafHigh,
      recommendTwoPass,
      twoPassReason,
      downscaledResolution,
      reducedFrameRate,
      tradeoffReason,
      isFeasible,
      meetsMinAcceptableBpp,
      Object.hashAll(warnings),
    ),
  );
}

double _requireUnitScore(double value, String name) {
  final normalized = canonicalizeFinite(value, name);
  if (normalized < 0.0 || normalized > 100.0) {
    throw ArgumentError.value(value, name, 'must be in the range 0.0..=100.0');
  }
  return normalized;
}
