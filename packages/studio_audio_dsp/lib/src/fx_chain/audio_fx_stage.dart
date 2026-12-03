/// Ordered FX-chain stage wrappers. Web-safe: no dart:io.
library;

import 'audio_fx_limiter_spec.dart';
import 'deesser_spec.dart';
import 'dynamics_compressor_spec.dart';
import 'fx_units.dart';
import 'noise_gate_spec.dart';
import 'parametric_eq_band.dart';

/// Discriminator written into canonical JSON for [AudioFxStage].
enum AudioFxStageKind {
  eq('eq'),
  gate('gate'),
  compressor('compressor'),
  deesser('deesser'),
  limiter('limiter');

  const AudioFxStageKind(this.id);

  final String id;

  static AudioFxStageKind fromId(String id) {
    return AudioFxStageKind.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(id, 'kind', 'unknown FX stage kind'),
    );
  }
}

/// One ordered, independently bypassable stage in [AudioFxChainSpec].
sealed class AudioFxStage {
  const AudioFxStage();

  AudioFxStageKind get kind;
  bool get bypass;
  String? toFilterFragment();
  Map<String, Object?> toJson();
  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AudioFxStage fromJson(Map<String, Object?> json) {
    final kind = AudioFxStageKind.fromId(requireJsonStringArg(json, 'kind'));
    switch (kind) {
      case AudioFxStageKind.eq:
        return EqAudioFxStage(
          ParametricEqBand.fromJson(requireJsonMapArg(json, 'eq')),
        );
      case AudioFxStageKind.gate:
        return GateAudioFxStage(
          NoiseGateSpec.fromJson(requireJsonMapArg(json, 'gate')),
        );
      case AudioFxStageKind.compressor:
        return CompressorAudioFxStage(
          DynamicsCompressorSpec.fromJson(
            requireJsonMapArg(json, 'compressor'),
          ),
        );
      case AudioFxStageKind.deesser:
        return DeEsserAudioFxStage(
          DeEsserSpec.fromJson(requireJsonMapArg(json, 'deesser')),
        );
      case AudioFxStageKind.limiter:
        return LimiterAudioFxStage(
          AudioFxLimiterSpec.fromJson(requireJsonMapArg(json, 'limiter')),
        );
    }
  }
}

final class EqAudioFxStage extends AudioFxStage {
  const EqAudioFxStage(this.eq);

  final ParametricEqBand eq;

  @override
  AudioFxStageKind get kind => AudioFxStageKind.eq;

  @override
  bool get bypass => eq.bypass;

  @override
  String? toFilterFragment() => eq.toFilterFragment();

  @override
  Map<String, Object?> toJson() => {'kind': kind.id, 'eq': eq.toJson()};

  @override
  bool operator ==(Object other) => other is EqAudioFxStage && other.eq == eq;

  @override
  int get hashCode => Object.hash(kind, eq);
}

final class GateAudioFxStage extends AudioFxStage {
  const GateAudioFxStage(this.gate);

  final NoiseGateSpec gate;

  @override
  AudioFxStageKind get kind => AudioFxStageKind.gate;

  @override
  bool get bypass => gate.bypass;

  @override
  String? toFilterFragment() => gate.toFilterFragment();

  @override
  Map<String, Object?> toJson() => {'kind': kind.id, 'gate': gate.toJson()};

  @override
  bool operator ==(Object other) =>
      other is GateAudioFxStage && other.gate == gate;

  @override
  int get hashCode => Object.hash(kind, gate);
}

final class CompressorAudioFxStage extends AudioFxStage {
  const CompressorAudioFxStage(this.compressor);

  final DynamicsCompressorSpec compressor;

  @override
  AudioFxStageKind get kind => AudioFxStageKind.compressor;

  @override
  bool get bypass => compressor.bypass;

  @override
  String? toFilterFragment() => compressor.toFilterFragment();

  @override
  Map<String, Object?> toJson() => {
    'kind': kind.id,
    'compressor': compressor.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is CompressorAudioFxStage && other.compressor == compressor;

  @override
  int get hashCode => Object.hash(kind, compressor);
}

final class DeEsserAudioFxStage extends AudioFxStage {
  const DeEsserAudioFxStage(this.deesser);

  final DeEsserSpec deesser;

  @override
  AudioFxStageKind get kind => AudioFxStageKind.deesser;

  @override
  bool get bypass => deesser.bypass;

  @override
  String? toFilterFragment() => deesser.toFilterFragment();

  @override
  Map<String, Object?> toJson() => {
    'kind': kind.id,
    'deesser': deesser.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is DeEsserAudioFxStage && other.deesser == deesser;

  @override
  int get hashCode => Object.hash(kind, deesser);
}

final class LimiterAudioFxStage extends AudioFxStage {
  const LimiterAudioFxStage(this.limiter);

  final AudioFxLimiterSpec limiter;

  @override
  AudioFxStageKind get kind => AudioFxStageKind.limiter;

  @override
  bool get bypass => limiter.bypass;

  @override
  String? toFilterFragment() => limiter.toFilterFragment();

  @override
  Map<String, Object?> toJson() => {
    'kind': kind.id,
    'limiter': limiter.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is LimiterAudioFxStage && other.limiter == limiter;

  @override
  int get hashCode => Object.hash(kind, limiter);
}
