/// Built-in dialogue cleanup / mastering presets. Web-safe: no dart:io.
library;

import 'dialogue_cleanup_preset_id.dart';
import 'dialogue_cleanup_units.dart';
import 'dialogue_clarity_eq_spec.dart';
import 'dialogue_de_esser_spec.dart';
import 'dialogue_de_plosive_spec.dart';
import 'dialogue_master_limiter_spec.dart';
import 'dialogue_noise_gate_spec.dart';

/// A complete, validated dialogue-repair starting point: de-plosive
/// high-pass, de-esser, noise gate (optional `afftdn`), clarity EQ,
/// and the compressor / true-peak limiter with a target LUFS.
final class DialogueCleanupPreset {
  DialogueCleanupPreset({
    required this.id,
    required this.dePlosive,
    required this.deEsser,
    required this.noiseGate,
    required this.clarityEq,
    required this.master,
  });

  static const jsonKeys = <String>[
    'id',
    'nameZh',
    'nameEn',
    'dePlosive',
    'deEsser',
    'noiseGate',
    'clarityEq',
    'master',
  ];

  final DialogueCleanupPresetId id;
  final DialogueDePlosiveSpec dePlosive;
  final DialogueDeEsserSpec deEsser;
  final DialogueNoiseGateSpec noiseGate;
  final DialogueClarityEqSpec clarityEq;
  final DialogueMasterLimiterSpec master;

  String get nameZh => id.nameZh;
  String get nameEn => id.nameEn;

  /// 播客近讲麦：抑制近讲喷麦 / 低频近讲效应，中等齿音抑制，清晰中高频，
  /// 目标 -16 LUFS / -1.0 dBTP。
  static final podcastCloseMic = DialogueCleanupPreset(
    id: DialogueCleanupPresetId.podcastCloseMic,
    dePlosive: DialogueDePlosiveSpec(cutoffHz: 80, poles: 2, cascadeCount: 1),
    deEsser: DialogueDeEsserSpec(
      centerFrequencyHz: 7000,
      intensity: 0.45,
      maxReductionDb: 6,
      q: 2.5,
    ),
    noiseGate: DialogueNoiseGateSpec(
      thresholdDb: -32,
      rangeDb: -24,
      attackMs: 5,
      releaseMs: 80,
      ratio: 10,
    ),
    clarityEq: DialogueClarityEqSpec(
      warmthFrequencyHz: 200,
      warmthGainDb: 1.5,
      warmthQ: 0.8,
      presenceFrequencyHz: 3500,
      presenceGainDb: 2.5,
      presenceQ: 1.2,
      mudFrequencyHz: 250,
      mudGainDb: -1.5,
      mudQ: 1.0,
    ),
    master: DialogueMasterLimiterSpec(
      targetLufs: -16,
      truePeakCeilingDbTp: -1.0,
      compressorThresholdDb: -18,
      compressorRatio: 3,
      compressorAttackMs: 10,
      compressorReleaseMs: 80,
      compressorMakeupDb: 3,
      compressorKneeDb: 6,
    ),
  );

  /// 访谈室内混响：较强门限 / 轻度 FFT 降噪控制房间回声与底噪，温和清晰度
  /// EQ，目标 -16 LUFS / -1.0 dBTP。
  static final interviewRoomReverb = DialogueCleanupPreset(
    id: DialogueCleanupPresetId.interviewRoomReverb,
    dePlosive: DialogueDePlosiveSpec(cutoffHz: 80, poles: 2, cascadeCount: 1),
    deEsser: DialogueDeEsserSpec(
      centerFrequencyHz: 6500,
      intensity: 0.35,
      maxReductionDb: 4.5,
      q: 2.0,
    ),
    noiseGate: DialogueNoiseGateSpec(
      thresholdDb: -30,
      rangeDb: -36,
      attackMs: 8,
      releaseMs: 120,
      ratio: 12,
      afftdnReductionDb: 10,
      afftdnNoiseFloorDb: -50,
    ),
    clarityEq: DialogueClarityEqSpec(
      warmthFrequencyHz: 180,
      warmthGainDb: 1.0,
      warmthQ: 0.8,
      presenceFrequencyHz: 4000,
      presenceGainDb: 1.5,
      presenceQ: 1.0,
      mudFrequencyHz: 250,
      mudGainDb: -2.0,
      mudQ: 1.0,
    ),
    master: DialogueMasterLimiterSpec(
      targetLufs: -16,
      truePeakCeilingDbTp: -1.0,
      compressorThresholdDb: -20,
      compressorRatio: 2.5,
      compressorAttackMs: 15,
      compressorReleaseMs: 100,
      compressorMakeupDb: 2,
      compressorKneeDb: 6,
    ),
  );

  /// 户外风噪隆隆声：110–130 Hz 高阶高通、积极底噪抑制与门限，目标
  /// -16 LUFS / -1.0 dBTP。
  static final outdoorWindRumble = DialogueCleanupPreset(
    id: DialogueCleanupPresetId.outdoorWindRumble,
    dePlosive: DialogueDePlosiveSpec(cutoffHz: 120, poles: 2, cascadeCount: 2),
    deEsser: DialogueDeEsserSpec(
      centerFrequencyHz: 7000,
      intensity: 0.4,
      maxReductionDb: 6,
      q: 2.5,
    ),
    noiseGate: DialogueNoiseGateSpec(
      thresholdDb: -28,
      rangeDb: -36,
      attackMs: 5,
      releaseMs: 100,
      ratio: 15,
      afftdnReductionDb: 12,
      afftdnNoiseFloorDb: -45,
    ),
    clarityEq: DialogueClarityEqSpec(
      warmthFrequencyHz: 250,
      warmthGainDb: 1.0,
      warmthQ: 0.8,
      presenceFrequencyHz: 3500,
      presenceGainDb: 2.0,
      presenceQ: 1.2,
      mudFrequencyHz: 250,
      mudGainDb: 0,
      mudQ: 1.0,
    ),
    master: DialogueMasterLimiterSpec(
      targetLufs: -16,
      truePeakCeilingDbTp: -1.0,
      compressorThresholdDb: -18,
      compressorRatio: 3,
      compressorAttackMs: 12,
      compressorReleaseMs: 80,
      compressorMakeupDb: 3,
      compressorKneeDb: 6,
    ),
  );

  /// 广播配音：紧凑动态压缩、精准齿音控制、明亮存在感 EQ，目标
  /// -14 LUFS / -1.0 dBTP。
  static final broadcastVoiceover = DialogueCleanupPreset(
    id: DialogueCleanupPresetId.broadcastVoiceover,
    dePlosive: DialogueDePlosiveSpec(cutoffHz: 80, poles: 2, cascadeCount: 1),
    deEsser: DialogueDeEsserSpec(
      centerFrequencyHz: 7500,
      intensity: 0.65,
      maxReductionDb: 8,
      q: 3.0,
    ),
    noiseGate: DialogueNoiseGateSpec(
      thresholdDb: -34,
      rangeDb: -24,
      attackMs: 4,
      releaseMs: 60,
      ratio: 8,
    ),
    clarityEq: DialogueClarityEqSpec(
      warmthFrequencyHz: 200,
      warmthGainDb: 1.0,
      warmthQ: 0.8,
      presenceFrequencyHz: 4500,
      presenceGainDb: 3.5,
      presenceQ: 1.1,
      mudFrequencyHz: 250,
      mudGainDb: -1.0,
      mudQ: 1.0,
    ),
    master: DialogueMasterLimiterSpec(
      targetLufs: -14,
      truePeakCeilingDbTp: -1.0,
      compressorThresholdDb: -16,
      compressorRatio: 4,
      compressorAttackMs: 8,
      compressorReleaseMs: 60,
      compressorMakeupDb: 4,
      compressorKneeDb: 6,
    ),
  );

  static final List<DialogueCleanupPreset> catalog = <DialogueCleanupPreset>[
    podcastCloseMic,
    interviewRoomReverb,
    outdoorWindRumble,
    broadcastVoiceover,
  ];

  static DialogueCleanupPreset byId(DialogueCleanupPresetId id) {
    switch (id) {
      case DialogueCleanupPresetId.podcastCloseMic:
        return podcastCloseMic;
      case DialogueCleanupPresetId.interviewRoomReverb:
        return interviewRoomReverb;
      case DialogueCleanupPresetId.outdoorWindRumble:
        return outdoorWindRumble;
      case DialogueCleanupPresetId.broadcastVoiceover:
        return broadcastVoiceover;
    }
  }

  static DialogueCleanupPreset fromId(String id) =>
      byId(DialogueCleanupPresetId.fromId(id));

  Map<String, Object?> toJson() => {
    'id': id.id,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'dePlosive': dePlosive.toJson(),
    'deEsser': deEsser.toJson(),
    'noiseGate': noiseGate.toJson(),
    'clarityEq': clarityEq.toJson(),
    'master': master.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DialogueCleanupPreset fromJson(Map<String, Object?> json) {
    final id = DialogueCleanupPresetId.fromId(requireJsonStringArg(json, 'id'));
    final nameZh = requireJsonStringArg(json, 'nameZh');
    final nameEn = requireJsonStringArg(json, 'nameEn');
    if (nameZh != id.nameZh || nameEn != id.nameEn) {
      throw ArgumentError.value(
        {'nameZh': nameZh, 'nameEn': nameEn},
        'nameZh/nameEn',
        'must match preset id ${id.id}',
      );
    }
    return DialogueCleanupPreset(
      id: id,
      dePlosive: DialogueDePlosiveSpec.fromJson(
        requireJsonMapArg(json, 'dePlosive'),
      ),
      deEsser: DialogueDeEsserSpec.fromJson(requireJsonMapArg(json, 'deEsser')),
      noiseGate: DialogueNoiseGateSpec.fromJson(
        requireJsonMapArg(json, 'noiseGate'),
      ),
      clarityEq: DialogueClarityEqSpec.fromJson(
        requireJsonMapArg(json, 'clarityEq'),
      ),
      master: DialogueMasterLimiterSpec.fromJson(
        requireJsonMapArg(json, 'master'),
      ),
    );
  }

  DialogueCleanupPreset copyWith({
    DialogueCleanupPresetId? id,
    DialogueDePlosiveSpec? dePlosive,
    DialogueDeEsserSpec? deEsser,
    DialogueNoiseGateSpec? noiseGate,
    DialogueClarityEqSpec? clarityEq,
    DialogueMasterLimiterSpec? master,
  }) {
    return DialogueCleanupPreset(
      id: id ?? this.id,
      dePlosive: dePlosive ?? this.dePlosive,
      deEsser: deEsser ?? this.deEsser,
      noiseGate: noiseGate ?? this.noiseGate,
      clarityEq: clarityEq ?? this.clarityEq,
      master: master ?? this.master,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DialogueCleanupPreset &&
        other.id == id &&
        other.dePlosive == dePlosive &&
        other.deEsser == deEsser &&
        other.noiseGate == noiseGate &&
        other.clarityEq == clarityEq &&
        other.master == master;
  }

  @override
  int get hashCode =>
      Object.hash(id, dePlosive, deEsser, noiseGate, clarityEq, master);
}
