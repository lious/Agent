/// Planning request for an export bitrate / quality tradeoff.
/// Web-safe: this library does not import the dart IO library.
library;

import 'export_budget_json.dart';
import 'export_budget_preset.dart';
import 'export_budget_types.dart';
import 'export_budget_validate.dart';

/// Immutable, validated inputs to [ExportBudgetPlanner].
final class ExportBudgetRequest {
  factory ExportBudgetRequest({
    double? durationSeconds,
    int? durationMs,
    required int sourceWidth,
    required int sourceHeight,
    required double sourceFps,
    required ExportSceneComplexity sceneComplexity,
    required ExportBudgetPreset preset,
    double? targetFileSizeMb,
    int? audioBitrateKbps,
    List<ExportVideoCodec>? candidateCodecs,
  }) {
    final seconds = _resolveDurationSeconds(
      durationSeconds: durationSeconds,
      durationMs: durationMs,
    );
    final millis = _resolveDurationMs(
      durationSeconds: seconds,
      durationMs: durationMs,
    );
    final width = requireIntArg(sourceWidth, 'sourceWidth', min: 1);
    final height = requireIntArg(sourceHeight, 'sourceHeight', min: 1);
    final fps = requirePositiveFinite(sourceFps, 'sourceFps');
    final targetMb = requirePositiveFinite(
      targetFileSizeMb ?? preset.maxFileSizeMb,
      'targetFileSizeMb',
    );
    final audioKbps = requireIntArg(
      audioBitrateKbps ?? preset.audioBitrateKbps,
      'audioBitrateKbps',
      min: 1,
    );
    final codecs = _resolveCandidateCodecs(
      candidateCodecs,
      preset.compatibleCodecs,
    );
    return ExportBudgetRequest._(
      durationSeconds: seconds,
      durationMs: millis,
      sourceWidth: width,
      sourceHeight: height,
      sourceFps: fps,
      sceneComplexity: sceneComplexity,
      preset: preset,
      targetFileSizeMb: targetMb,
      audioBitrateKbps: audioKbps,
      candidateCodecs: codecs,
    );
  }

  const ExportBudgetRequest._({
    required this.durationSeconds,
    required this.durationMs,
    required this.sourceWidth,
    required this.sourceHeight,
    required this.sourceFps,
    required this.sceneComplexity,
    required this.preset,
    required this.targetFileSizeMb,
    required this.audioBitrateKbps,
    required this.candidateCodecs,
  });

  /// Canonical program duration in seconds (finite, > 0).
  final double durationSeconds;

  /// Integer millisecond snapshot of [durationSeconds].
  final int durationMs;
  final int sourceWidth;
  final int sourceHeight;
  final double sourceFps;
  final ExportSceneComplexity sceneComplexity;
  final ExportBudgetPreset preset;

  /// Resolved file-size cap in mebibytes, after any request override.
  final double targetFileSizeMb;

  /// Preferred audio bitrate in kbps, after any request override.
  final int audioBitrateKbps;

  /// Unique candidate codecs in canonical family order.
  final List<ExportVideoCodec> candidateCodecs;

  /// Scene-adjusted minimum effective bits-per-pixel.
  double get requiredEffectiveBpp => canonicalizeFinite(
    preset.minAcceptableBpp * sceneComplexity.bppDemandFactor,
    'requiredEffectiveBpp',
  );

  factory ExportBudgetRequest.fromJson(
    Object? json, {
    String path = 'request',
  }) {
    final map = asJsonMap(json, path);
    return ExportBudgetRequest(
      durationSeconds: requireJsonPositiveFinite(
        map['durationSeconds'],
        '$path.durationSeconds',
      ),
      durationMs: requireJsonInt(map['durationMs'], '$path.durationMs', min: 1),
      sourceWidth: requireJsonInt(
        map['sourceWidth'],
        '$path.sourceWidth',
        min: 1,
      ),
      sourceHeight: requireJsonInt(
        map['sourceHeight'],
        '$path.sourceHeight',
        min: 1,
      ),
      sourceFps: requireJsonPositiveFinite(map['sourceFps'], '$path.sourceFps'),
      sceneComplexity: ExportSceneComplexity.fromJson(
        map['sceneComplexity'],
        path: '$path.sceneComplexity',
      ),
      preset: ExportBudgetPreset.fromJson(map['preset'], path: '$path.preset'),
      targetFileSizeMb: requireJsonPositiveFinite(
        map['targetFileSizeMb'],
        '$path.targetFileSizeMb',
      ),
      audioBitrateKbps: requireJsonInt(
        map['audioBitrateKbps'],
        '$path.audioBitrateKbps',
        min: 1,
      ),
      candidateCodecs: [
        for (final item in requireJsonList(
          map['candidateCodecs'],
          '$path.candidateCodecs',
        ))
          ExportVideoCodec.fromJson(item, path: '$path.candidateCodecs[]'),
      ],
    );
  }

  Map<String, Object?> toJson() => toCanonicalJson();

  Map<String, Object?> toCanonicalJson() => orderedMap({
    'audioBitrateKbps': audioBitrateKbps,
    'candidateCodecs': [for (final codec in candidateCodecs) codec.id],
    'durationMs': durationMs,
    'durationSeconds': durationSeconds,
    'preset': preset.toCanonicalJson(),
    'sceneComplexity': sceneComplexity.id,
    'sourceFps': sourceFps,
    'sourceHeight': sourceHeight,
    'sourceWidth': sourceWidth,
    'targetFileSizeMb': targetFileSizeMb,
  });

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  @override
  bool operator ==(Object other) =>
      other is ExportBudgetRequest &&
      other.durationSeconds == durationSeconds &&
      other.durationMs == durationMs &&
      other.sourceWidth == sourceWidth &&
      other.sourceHeight == sourceHeight &&
      other.sourceFps == sourceFps &&
      other.sceneComplexity == sceneComplexity &&
      other.preset == preset &&
      other.targetFileSizeMb == targetFileSizeMb &&
      other.audioBitrateKbps == audioBitrateKbps &&
      listEquals(other.candidateCodecs, candidateCodecs);

  @override
  int get hashCode => Object.hash(
    durationSeconds,
    durationMs,
    sourceWidth,
    sourceHeight,
    sourceFps,
    sceneComplexity,
    preset,
    targetFileSizeMb,
    audioBitrateKbps,
    Object.hashAll(candidateCodecs),
  );
}

double _resolveDurationSeconds({double? durationSeconds, int? durationMs}) {
  if (durationSeconds == null && durationMs == null) {
    throw ArgumentError(
      'either durationSeconds or durationMs must be provided',
    );
  }
  if (durationSeconds != null) {
    final seconds = requirePositiveFinite(durationSeconds, 'durationSeconds');
    if (durationMs != null) {
      final millis = requireIntArg(durationMs, 'durationMs', min: 1);
      final expected = seconds * 1000.0;
      if ((expected - millis).abs() >= 0.5) {
        throw ArgumentError.value(
          durationMs,
          'durationMs',
          'must agree with durationSeconds ($seconds) within 0.5 ms',
        );
      }
    }
    return seconds;
  }
  final millis = requireIntArg(durationMs!, 'durationMs', min: 1);
  return requirePositiveFinite(millis / 1000.0, 'durationMs');
}

int _resolveDurationMs({required double durationSeconds, int? durationMs}) {
  if (durationMs != null) {
    return requireIntArg(durationMs, 'durationMs', min: 1);
  }
  final rounded = (durationSeconds * 1000.0).round();
  return requireIntArg(rounded, 'durationMs', min: 1);
}

List<ExportVideoCodec> _resolveCandidateCodecs(
  List<ExportVideoCodec>? requested,
  List<ExportVideoCodec> presetCodecs,
) {
  final source = requested ?? presetCodecs;
  if (source.isEmpty) {
    throw ArgumentError.value(source, 'candidateCodecs', 'must not be empty');
  }
  final unique = <ExportVideoCodec>[];
  for (final codec in ExportVideoCodec.canonicalOrder) {
    if (source.contains(codec) && !unique.contains(codec)) {
      unique.add(codec);
    }
  }
  return List.unmodifiable(unique);
}
