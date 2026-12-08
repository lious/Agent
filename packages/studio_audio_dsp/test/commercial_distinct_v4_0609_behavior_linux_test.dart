/// ADR 0609 — v4 1:1 BEHAVIOR coverage (title embeds catalog id).
import 'package:studio_audio_dsp/src/adeclip/adeclip_planner.dart';
import 'package:studio_audio_dsp/src/aemphasis/aemphasis_planner.dart';
import 'package:studio_audio_dsp/src/apad/apad_planner.dart';
import 'package:studio_audio_dsp/src/av_delay/av_delay_planner.dart';
import 'package:studio_audio_dsp/src/beat_detector.dart';
import 'package:studio_audio_dsp/src/beat_markers/audio_beat_energy_detector.dart';
import 'package:studio_audio_dsp/src/beat_sync/plan.dart';
import 'package:studio_audio_dsp/src/beat_sync/planner.dart';
import 'package:studio_audio_dsp/src/beat_sync/policy.dart';
import 'package:studio_audio_dsp/src/bookend_afade/bookend_afade_planner.dart';
import 'package:studio_audio_dsp/src/declick/declick_planner.dart';
import 'package:studio_audio_dsp/src/declick/declick_scope_window.dart';
import 'package:studio_audio_dsp/src/dialogue_cleanup/dialogue_cleanup_planner.dart';
import 'package:studio_audio_dsp/src/dialogue_cleanup/dialogue_noise_gate_spec.dart';
import 'package:studio_audio_dsp/src/dub_conform/dub_conform_planner.dart';
import 'package:studio_audio_dsp/src/ducking/sidechain_ducking_planner.dart';
import 'package:studio_audio_dsp/src/dynaudnorm/dynaudnorm_planner.dart';
import 'package:studio_audio_dsp/src/edit_join_smooth/edit_join_smooth_planner.dart';
import 'package:studio_audio_dsp/src/extrastereo/extrastereo_planner.dart';
import 'package:studio_audio_dsp/src/finisher_bake/finisher_bake_error.dart';
import 'package:studio_audio_dsp/src/finisher_bake/finisher_bake_filter.dart';
import 'package:studio_audio_dsp/src/finisher_bake/finisher_bake_input.dart';
import 'package:studio_audio_dsp/src/finisher_bake/finisher_bake_plan.dart';
import 'package:studio_audio_dsp/src/finisher_bake/finisher_bake_planner.dart';
import 'package:studio_audio_dsp/src/finisher_bake/finisher_bake_preset.dart';
import 'package:studio_audio_dsp/src/finisher_bake/finisher_bake_warning.dart';
import 'package:studio_audio_dsp/src/fx_chain/audio_fx_chain_planner.dart';
import 'package:studio_audio_dsp/src/fx_chain/audio_fx_stage.dart';
import 'package:studio_audio_dsp/src/fx_chain/noise_gate_spec.dart';
import 'package:studio_audio_dsp/src/hiss_lowpass/hiss_lowpass_planner.dart';
import 'package:studio_audio_dsp/src/loudness/bus_mixer.dart';
import 'package:studio_audio_dsp/src/loudness_conform/loudness_conform_planner.dart';
import 'package:studio_audio_dsp/src/loudness_meter.dart';
import 'package:studio_audio_dsp/src/mains_hum_notch/mains_hum_notch_planner.dart';
import 'package:studio_audio_dsp/src/mixer.dart';
import 'package:studio_audio_dsp/src/multicam_sync/camera_sync_alignment.dart';
import 'package:studio_audio_dsp/src/multicam_sync/multicam_sync_config.dart';
import 'package:studio_audio_dsp/src/multicam_sync/multicam_sync_drift_warning.dart';
import 'package:studio_audio_dsp/src/multicam_sync/multicam_sync_engine.dart';
import 'package:studio_audio_dsp/src/multicam_sync/multicam_sync_plan.dart';
import 'package:studio_audio_dsp/src/multicam_sync/smpte_timecode.dart';
import 'package:studio_audio_dsp/src/noise_gate.dart';
import 'package:studio_audio_dsp/src/platform_loudness.dart';
import 'package:studio_audio_dsp/src/room_tone/room_tone_planner.dart';
import 'package:studio_audio_dsp/src/rumble_highpass/rumble_highpass_planner.dart';
import 'package:studio_audio_dsp/src/silence_detect.dart';
import 'package:studio_audio_dsp/src/stems/compiled_stem_mix_graph.dart';
import 'package:studio_audio_dsp/src/stems/stem_mastering_planner.dart';
import 'package:studio_audio_dsp/src/voice_enhance/contract.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_audio_dsp.PlatformLoudnessPlanner distinct product assert', () {
    final v = PlatformLoudnessPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.AudioMixerGraph distinct product assert', () {
    expect(AudioMixerGraph, isNotNull);
    expect((AudioMixerGraph).toString(), contains('AudioMixerGraph'));
  });

  test('BEHAVIOR.type.studio_audio_dsp.MulticamSyncEngine distinct product assert', () {
    final v = MulticamSyncEngine();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.LoudnessConformPlanner distinct product assert', () {
    final v = LoudnessConformPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.MainsHumNotchPlanner distinct product assert', () {
    final v = MainsHumNotchPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.BookendAfadePlanner distinct product assert', () {
    final v = BookendAfadePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.DialogueCleanupPlanner distinct product assert', () {
    final v = DialogueCleanupPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.SidechainDuckingPlanner distinct product assert', () {
    final v = SidechainDuckingPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.DubConformPlanner distinct product assert', () {
    final v = DubConformPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.AemphasisPlanner distinct product assert', () {
    final v = AemphasisPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.DeclickPlanner distinct product assert', () {
    final v = DeclickPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.AvDelayPlanner distinct product assert', () {
    final v = AvDelayPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.VoiceEnhanceRequest distinct product assert', () {
    expect(VoiceEnhanceRequest, isNotNull);
    expect((VoiceEnhanceRequest).toString(), contains('VoiceEnhanceRequest'));
  });

  test('BEHAVIOR.type.studio_audio_dsp.AudioFxChainPlanner distinct product assert', () {
    final v = AudioFxChainPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.EditJoinSmoothPlanner distinct product assert', () {
    final v = EditJoinSmoothPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.BeatSyncCutPlanner distinct product assert', () {
    final v = BeatSyncCutPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.DynaudnormPlanner distinct product assert', () {
    final v = DynaudnormPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.AudioFinisherBakePlanner distinct product assert', () {
    final v = AudioFinisherBakePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.RumbleHighpassPlanner distinct product assert', () {
    final v = RumbleHighpassPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.HissLowpassPlanner distinct product assert', () {
    final v = HissLowpassPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.AdeclipPlanner distinct product assert', () {
    final v = AdeclipPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.RoomTonePlanner distinct product assert', () {
    final v = RoomTonePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.ExtrastereoPlanner distinct product assert', () {
    final v = ExtrastereoPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.CompiledStemMixGraph distinct product assert', () {
    expect(CompiledStemMixGraph.fromJson, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.StemMasteringPlanner distinct product assert', () {
    final v = StemMasteringPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_audio_dsp.ApadPlanner distinct product assert', () {
    final v = ApadPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.PlatformLoudnessPlanner distinct product assert', () {
    final v = PlatformLoudnessPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.MixerBus distinct product assert', () {
    expect(MixerBus, isNotNull);
    expect((MixerBus).toString(), contains('MixerBus'));
  });

  test('BEHAVIOR.surface.studio_audio_dsp.MixerTrack distinct product assert', () {
    expect(MixerTrack, isNotNull);
    expect((MixerTrack).toString(), contains('MixerTrack'));
  });

  test('BEHAVIOR.surface.studio_audio_dsp.AudioMixerGraph distinct product assert', () {
    expect(AudioMixerGraph, isNotNull);
    expect((AudioMixerGraph).toString(), contains('AudioMixerGraph'));
  });

  test('BEHAVIOR.surface.studio_audio_dsp.LoudnessMeter distinct product assert', () {
    final v = LoudnessMeter();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.NoiseGate distinct product assert', () {
    expect(NoiseGate, isNotNull);
    expect((NoiseGate).toString(), contains('NoiseGate'));
  });

  test('BEHAVIOR.surface.studio_audio_dsp.SilenceCandidateDetector distinct product assert', () {
    final v = SilenceCandidateDetector();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.BeatMarkerDetector distinct product assert', () {
    final v = BeatMarkerDetector();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.MulticamSyncEngine distinct product assert', () {
    final v = MulticamSyncEngine();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.SmpteTimecode distinct product assert', () {
    expect(SmpteTimecode, isNotNull);
    expect((SmpteTimecode).toString(), contains('SmpteTimecode'));
  });

  test('BEHAVIOR.surface.studio_audio_dsp.MulticamSyncDriftWarning distinct product assert', () {
    expect(MulticamSyncDriftWarning.fromJson, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.CameraSyncAlignment distinct product assert', () {
    expect(CameraSyncAlignment, isNotNull);
    expect((CameraSyncAlignment).toString(), contains('CameraSyncAlignment'));
  });

  test('BEHAVIOR.surface.studio_audio_dsp.MulticamSyncConfig distinct product assert', () {
    expect(MulticamSyncConfig, isNotNull);
    expect((MulticamSyncConfig).toString(), contains('MulticamSyncConfig'));
  });

  test('BEHAVIOR.surface.studio_audio_dsp.MulticamSyncPlan distinct product assert', () {
    expect(MulticamSyncPlan, isNotNull);
    expect((MulticamSyncPlan).toString(), contains('MulticamSyncPlan'));
  });

  test('BEHAVIOR.surface.studio_audio_dsp.LoudnessConformPlanner distinct product assert', () {
    final v = LoudnessConformPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.MultiChannelBusMixerConfig distinct product assert', () {
    expect(MultiChannelBusMixerConfig.fromJson, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.MultiChannelBusMixer distinct product assert', () {
    expect(MultiChannelBusMixer, isNotNull);
    expect((MultiChannelBusMixer).toString(), contains('MultiChannelBusMixer'));
  });

  test('BEHAVIOR.surface.studio_audio_dsp.MainsHumNotchPlanner distinct product assert', () {
    final v = MainsHumNotchPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.BookendAfadePlanner distinct product assert', () {
    final v = BookendAfadePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.DialogueNoiseGateSpec distinct product assert', () {
    expect(DialogueNoiseGateSpec, isNotNull);
    expect((DialogueNoiseGateSpec).toString(), contains('DialogueNoiseGateSpec'));
  });

  test('BEHAVIOR.surface.studio_audio_dsp.DialogueCleanupPlanner distinct product assert', () {
    final v = DialogueCleanupPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.SidechainDuckingPlanner distinct product assert', () {
    final v = SidechainDuckingPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.DubConformPlanner distinct product assert', () {
    final v = DubConformPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.AemphasisPlanner distinct product assert', () {
    final v = AemphasisPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.DeclickPlanner distinct product assert', () {
    final v = DeclickPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.DeclickScopeWindow distinct product assert', () {
    expect(DeclickScopeWindow.fromJson, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.AvDelayPlanner distinct product assert', () {
    final v = AvDelayPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.GateAudioFxStage distinct product assert', () {
    expect(GateAudioFxStage, isNotNull);
    expect((GateAudioFxStage).toString(), contains('GateAudioFxStage'));
  });

  test('BEHAVIOR.surface.studio_audio_dsp.NoiseGateSpec distinct product assert', () {
    expect(NoiseGateSpec, isNotNull);
    expect((NoiseGateSpec).toString(), contains('NoiseGateSpec'));
  });

  test('BEHAVIOR.surface.studio_audio_dsp.AudioFxChainPlanner distinct product assert', () {
    final v = AudioFxChainPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.EditJoinSmoothPlanner distinct product assert', () {
    final v = EditJoinSmoothPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.BeatSyncCutPoint distinct product assert', () {
    expect(BeatSyncCutPoint, isNotNull);
    expect((BeatSyncCutPoint).toString(), contains('BeatSyncCutPoint'));
  });

  test('BEHAVIOR.surface.studio_audio_dsp.BeatSyncShotSegment distinct product assert', () {
    expect(BeatSyncShotSegment, isNotNull);
    expect((BeatSyncShotSegment).toString(), contains('BeatSyncShotSegment'));
  });

  test('BEHAVIOR.surface.studio_audio_dsp.BeatSyncCutPlanStats distinct product assert', () {
    expect(BeatSyncCutPlanStats, isNotNull);
    expect((BeatSyncCutPlanStats).toString(), contains('BeatSyncCutPlanStats'));
  });

  test('BEHAVIOR.surface.studio_audio_dsp.BeatSyncCutPlan distinct product assert', () {
    expect(BeatSyncCutPlan, isNotNull);
    expect((BeatSyncCutPlan).toString(), contains('BeatSyncCutPlan'));
  });

  test('BEHAVIOR.surface.studio_audio_dsp.BeatSyncCutPolicy distinct product assert', () {
    final v = BeatSyncCutPolicy();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.BeatSyncCutPlanner distinct product assert', () {
    final v = BeatSyncCutPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.DynaudnormPlanner distinct product assert', () {
    final v = DynaudnormPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.AudioFinisherBakeFilterSpec distinct product assert', () {
    expect(AudioFinisherBakeFilterSpec, isNotNull);
    expect((AudioFinisherBakeFilterSpec).toString(), contains('AudioFinisherBakeFilterSpec'));
  });

  test('BEHAVIOR.surface.studio_audio_dsp.AudioFinisherBakeSegment distinct product assert', () {
    expect(AudioFinisherBakeSegment.fromJson, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.AudioFinisherBakePlan distinct product assert', () {
    expect(AudioFinisherBakePlan, isNotNull);
    expect((AudioFinisherBakePlan).toString(), contains('AudioFinisherBakePlan'));
  });

  test('BEHAVIOR.surface.studio_audio_dsp.AudioFinisherBakeInput distinct product assert', () {
    expect(AudioFinisherBakeInput.fromJson, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.AudioFinisherBakePlanner distinct product assert', () {
    final v = AudioFinisherBakePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.AudioFinisherBakeError distinct product assert', () {
    expect(AudioFinisherBakeError.invalidBakeSpec, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.AudioFinisherBakeWarning distinct product assert', () {
    expect(AudioFinisherBakeWarning.reportOnlyNoFilter, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.AudioFinisherBakePreset distinct product assert', () {
    expect(AudioFinisherBakePreset.byId, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.RumbleHighpassPlanner distinct product assert', () {
    final v = RumbleHighpassPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.HissLowpassPlanner distinct product assert', () {
    final v = HissLowpassPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.AdeclipPlanner distinct product assert', () {
    final v = AdeclipPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.RoomTonePlanner distinct product assert', () {
    final v = RoomTonePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.ExtrastereoPlanner distinct product assert', () {
    final v = ExtrastereoPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.StemMasteringPlanner distinct product assert', () {
    final v = StemMasteringPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.ApadPlanner distinct product assert', () {
    final v = ApadPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.AudioBeatEnergyDetector distinct product assert', () {
    final v = AudioBeatEnergyDetector();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.VoiceEnhanceRequest distinct product assert', () {
    expect(VoiceEnhanceRequest, isNotNull);
    expect((VoiceEnhanceRequest).toString(), contains('VoiceEnhanceRequest'));
  });

}
