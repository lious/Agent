/// Ordered audio FX chain specification and voice presets.
/// Web-safe: no dart:io.
library;

import 'audio_fx_limiter_spec.dart';
import 'audio_fx_preset.dart';
import 'audio_fx_stage.dart';
import 'deesser_spec.dart';
import 'dynamics_compressor_spec.dart';
import 'fx_units.dart';
import 'noise_gate_spec.dart';
import 'parametric_eq_band.dart';

/// Ordered, validated multi-stage audio FX chain.
///
/// Stages are compiled in list order. Typical voice-chain order is
/// high-pass / EQ, gate, compressor, de-esser, optional safety limiter.
/// A missing or fully bypassed chain compiles to FFmpeg `anull`.
final class AudioFxChainSpec {
  AudioFxChainSpec({
    required List<AudioFxStage> stages,
    this.presetId,
    this.nameZh = '',
    this.nameEn = '',
  }) : stages = List<AudioFxStage>.unmodifiable(stages) {
    if (presetId != null && presetId!.isEmpty) {
      throw ArgumentError.value(presetId, 'presetId', 'must not be empty');
    }
  }

  /// Build one of the four catalogued voice / narration presets.
  factory AudioFxChainSpec.preset(AudioFxPreset preset) {
    return AudioFxChainSpec(
      presetId: preset.id,
      nameZh: preset.nameZh,
      nameEn: preset.nameEn,
      stages: _presetStages(preset),
    );
  }

  static const jsonKeys = <String>['presetId', 'nameZh', 'nameEn', 'stages'];

  final String? presetId;
  final String nameZh;
  final String nameEn;
  final List<AudioFxStage> stages;

  bool get isFullyBypassed => stages.every((stage) => stage.bypass);

  Map<String, Object?> toJson() => {
    'presetId': presetId,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'stages': [for (final stage in stages) stage.toJson()],
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AudioFxChainSpec fromJson(Map<String, Object?> json) {
    final rawId = json['presetId'];
    String? presetId;
    if (rawId != null) {
      if (rawId is! String) {
        throw ArgumentError.value(rawId, 'presetId', 'must be a string or null');
      }
      presetId = rawId;
    }
    final rawStages = requireJsonListArg(json, 'stages');
    final stages = <AudioFxStage>[];
    for (final item in rawStages) {
      if (item is Map<String, Object?>) {
        stages.add(AudioFxStage.fromJson(item));
        continue;
      }
      if (item is Map) {
        stages.add(
          AudioFxStage.fromJson({
            for (final entry in item.entries) entry.key.toString(): entry.value,
          }),
        );
        continue;
      }
      throw ArgumentError.value(item, 'stages', 'each stage must be an object');
    }
    return AudioFxChainSpec(
      presetId: presetId,
      nameZh: requireJsonStringArg(json, 'nameZh'),
      nameEn: requireJsonStringArg(json, 'nameEn'),
      stages: stages,
    );
  }

  AudioFxChainSpec copyWith({
    String? presetId,
    bool clearPresetId = false,
    String? nameZh,
    String? nameEn,
    List<AudioFxStage>? stages,
  }) {
    return AudioFxChainSpec(
      presetId: clearPresetId ? null : (presetId ?? this.presetId),
      nameZh: nameZh ?? this.nameZh,
      nameEn: nameEn ?? this.nameEn,
      stages: stages ?? this.stages,
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! AudioFxChainSpec) return false;
    if (other.presetId != presetId ||
        other.nameZh != nameZh ||
        other.nameEn != nameEn ||
        other.stages.length != stages.length) {
      return false;
    }
    for (var i = 0; i < stages.length; i++) {
      if (other.stages[i] != stages[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    presetId,
    nameZh,
    nameEn,
    Object.hashAll(stages),
  );
}

List<AudioFxStage> _presetStages(AudioFxPreset preset) {
  switch (preset) {
    case AudioFxPreset.podcastVoice:
      return [
        EqAudioFxStage(
          ParametricEqBand(
            type: ParametricEqBandType.highPass,
            frequencyHz: 80.0,
            q: 0.707,
          ),
        ),
        GateAudioFxStage(
          NoiseGateSpec(
            thresholdDb: -40.0,
            ratio: 10.0,
            rangeDb: -50.0,
            attackMs: 5.0,
            releaseMs: 120.0,
          ),
        ),
        EqAudioFxStage(
          ParametricEqBand(
            type: ParametricEqBandType.peak,
            frequencyHz: 350.0,
            gainDb: -2.5,
            q: 1.0,
          ),
        ),
        EqAudioFxStage(
          ParametricEqBand(
            type: ParametricEqBandType.peak,
            frequencyHz: 3500.0,
            gainDb: 2.0,
            q: 1.2,
          ),
        ),
        CompressorAudioFxStage(
          DynamicsCompressorSpec(
            thresholdDb: -18.0,
            ratio: 3.0,
            attackMs: 15.0,
            releaseMs: 120.0,
            makeupDb: 3.0,
            kneeDb: 6.0,
          ),
        ),
        DeEsserAudioFxStage(
          DeEsserSpec(
            centerFrequencyHz: 6500.0,
            intensity: 0.4,
            maxReductionDb: 8.0,
          ),
        ),
        LimiterAudioFxStage(
          AudioFxLimiterSpec(limitDb: -1.0),
        ),
      ];
    case AudioFxPreset.cinematicDialogue:
      return [
        EqAudioFxStage(
          ParametricEqBand(
            type: ParametricEqBandType.highPass,
            frequencyHz: 70.0,
            q: 0.707,
          ),
        ),
        EqAudioFxStage(
          ParametricEqBand(
            type: ParametricEqBandType.lowShelf,
            frequencyHz: 180.0,
            gainDb: 1.5,
            q: 0.7,
          ),
        ),
        GateAudioFxStage(
          NoiseGateSpec(
            thresholdDb: -46.0,
            ratio: 6.0,
            rangeDb: -36.0,
            attackMs: 8.0,
            releaseMs: 220.0,
          ),
        ),
        CompressorAudioFxStage(
          DynamicsCompressorSpec(
            thresholdDb: -16.0,
            ratio: 2.5,
            attackMs: 25.0,
            releaseMs: 220.0,
            makeupDb: 2.0,
            kneeDb: 9.0,
          ),
        ),
        DeEsserAudioFxStage(
          DeEsserSpec(
            centerFrequencyHz: 7000.0,
            intensity: 0.3,
            maxReductionDb: 6.0,
          ),
        ),
        LimiterAudioFxStage(
          AudioFxLimiterSpec(limitDb: -1.0, attackMs: 7.0, releaseMs: 80.0),
        ),
      ];
    case AudioFxPreset.cleanNarration:
      return [
        EqAudioFxStage(
          ParametricEqBand(
            type: ParametricEqBandType.highPass,
            frequencyHz: 100.0,
            q: 0.707,
          ),
        ),
        GateAudioFxStage(
          NoiseGateSpec(
            thresholdDb: -42.0,
            ratio: 12.0,
            rangeDb: -60.0,
            attackMs: 4.0,
            releaseMs: 90.0,
          ),
        ),
        EqAudioFxStage(
          ParametricEqBand(
            type: ParametricEqBandType.peak,
            frequencyHz: 280.0,
            gainDb: -2.0,
            q: 1.1,
          ),
        ),
        CompressorAudioFxStage(
          DynamicsCompressorSpec(
            thresholdDb: -20.0,
            ratio: 2.5,
            attackMs: 12.0,
            releaseMs: 150.0,
            makeupDb: 2.5,
            kneeDb: 6.0,
          ),
        ),
        DeEsserAudioFxStage(
          DeEsserSpec(
            centerFrequencyHz: 6000.0,
            intensity: 0.35,
            maxReductionDb: 6.0,
          ),
        ),
        LimiterAudioFxStage(
          AudioFxLimiterSpec(limitDb: -1.5, attackMs: 5.0, releaseMs: 40.0),
        ),
      ];
    case AudioFxPreset.brightVocal:
      return [
        EqAudioFxStage(
          ParametricEqBand(
            type: ParametricEqBandType.highPass,
            frequencyHz: 90.0,
            q: 0.707,
          ),
        ),
        GateAudioFxStage(
          NoiseGateSpec(
            thresholdDb: -38.0,
            ratio: 8.0,
            rangeDb: -48.0,
            attackMs: 5.0,
            releaseMs: 100.0,
          ),
        ),
        EqAudioFxStage(
          ParametricEqBand(
            type: ParametricEqBandType.peak,
            frequencyHz: 5000.0,
            gainDb: 3.0,
            q: 1.1,
          ),
        ),
        EqAudioFxStage(
          ParametricEqBand(
            type: ParametricEqBandType.highShelf,
            frequencyHz: 8000.0,
            gainDb: 3.0,
            q: 0.7,
          ),
        ),
        CompressorAudioFxStage(
          DynamicsCompressorSpec(
            thresholdDb: -16.0,
            ratio: 3.5,
            attackMs: 10.0,
            releaseMs: 80.0,
            makeupDb: 3.0,
            kneeDb: 4.0,
          ),
        ),
        DeEsserAudioFxStage(
          DeEsserSpec(
            centerFrequencyHz: 7500.0,
            intensity: 0.6,
            maxReductionDb: 12.0,
          ),
        ),
        LimiterAudioFxStage(
          AudioFxLimiterSpec(limitDb: -1.0, attackMs: 4.0, releaseMs: 40.0),
        ),
      ];
  }
}
