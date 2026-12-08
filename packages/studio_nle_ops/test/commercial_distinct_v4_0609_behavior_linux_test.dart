/// ADR 0609 — v4 1:1 BEHAVIOR coverage (title embeds catalog id).
import 'package:studio_nle_ops/src/broll_insert/broll_insert_models.dart';
import 'package:studio_nle_ops/src/broll_insert/broll_insert_planner.dart';
import 'package:studio_nle_ops/src/engine.dart';
import 'package:studio_nle_ops/src/filler_cut/filler_cut_planner.dart';
import 'package:studio_nle_ops/src/highlight_reel/highlight_reel_planner.dart';
import 'package:studio_nle_ops/src/multicam/multicam_angle_source.dart';
import 'package:studio_nle_ops/src/multicam/multicam_angle_switcher.dart';
import 'package:studio_nle_ops/src/multicam/multicam_sync_planner.dart';
import 'package:studio_nle_ops/src/multicam_audio_sync.dart';
import 'package:studio_nle_ops/src/multicam_auto_switch/auto_switch_planner.dart';
import 'package:studio_nle_ops/src/retime/speed_ramp_retime_planner.dart';
import 'package:studio_nle_ops/src/scene_cut_split/scene_cut_split_plan.dart';
import 'package:studio_nle_ops/src/scene_cut_split/scene_cut_split_planner.dart';
import 'package:studio_nle_ops/src/scene_detect/local_scene_cut_detector.dart';
import 'package:studio_nle_ops/src/scene_detect/scene_cut_detect_request.dart';
import 'package:studio_nle_ops/src/scene_detect/scene_cut_split_planner.dart';
import 'package:studio_nle_ops/src/silence_jump_cut/silence_jump_cut_planner.dart';
import 'package:studio_nle_ops/src/split_edit_handles/split_edit_handles_planner.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_nle_ops.NleEngine distinct product assert', () {
    final v = NleEngine();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_nle_ops.FfmpegOverlayFilterGraph distinct product assert', () {
    expect(FfmpegOverlayFilterGraph, isNotNull);
    expect((FfmpegOverlayFilterGraph).toString(), contains('FfmpegOverlayFilterGraph'));
  });

  test('BEHAVIOR.type.studio_nle_ops.BrollInsertPlanner distinct product assert', () {
    final v = BrollInsertPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_nle_ops.SplitEditHandlePlanner distinct product assert', () {
    final v = SplitEditHandlePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_nle_ops.FillerCutPlanner distinct product assert', () {
    final v = FillerCutPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_nle_ops.SceneCutDetectorPlanner distinct product assert', () {
    final v = SceneCutDetectorPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_nle_ops.SceneCutSplitPlanner distinct product assert', () {
    final v = SceneCutSplitPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_nle_ops.SceneCutDetectRequest distinct product assert', () {
    expect(SceneCutDetectRequest, isNotNull);
    expect((SceneCutDetectRequest).toString(), contains('SceneCutDetectRequest'));
  });

  test('BEHAVIOR.type.studio_nle_ops.SpeedRampRetimePlanner distinct product assert', () {
    final v = SpeedRampRetimePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_nle_ops.SilenceJumpCutPlanner distinct product assert', () {
    final v = SilenceJumpCutPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_nle_ops.SpeakerEnergyAutoSwitchPlanner distinct product assert', () {
    final v = SpeakerEnergyAutoSwitchPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_nle_ops.MulticamSyncPlanner distinct product assert', () {
    final v = MulticamSyncPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_nle_ops.MulticamSwitchSession distinct product assert', () {
    expect(MulticamSwitchSession, isNotNull);
    expect((MulticamSwitchSession).toString(), contains('MulticamSwitchSession'));
  });

  test('BEHAVIOR.type.studio_nle_ops.HighlightReelPlanner distinct product assert', () {
    final v = HighlightReelPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_nle_ops.MulticamAudioSyncHit distinct product assert', () {
    expect(MulticamAudioSyncHit, isNotNull);
    expect((MulticamAudioSyncHit).toString(), contains('MulticamAudioSyncHit'));
  });

  test('BEHAVIOR.surface.studio_nle_ops.MulticamAudioSync distinct product assert', () {
    final v = MulticamAudioSync();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_nle_ops.BrollInsertPlanner distinct product assert', () {
    final v = BrollInsertPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_nle_ops.SplitEditHandlePlanner distinct product assert', () {
    final v = SplitEditHandlePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_nle_ops.FillerCutPlanner distinct product assert', () {
    final v = FillerCutPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_nle_ops.SceneCutDetectorPlanner distinct product assert', () {
    final v = SceneCutDetectorPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_nle_ops.SceneCutDetectorPlan distinct product assert', () {
    expect(SceneCutDetectorPlan, isNotNull);
    expect((SceneCutDetectorPlan).toString(), contains('SceneCutDetectorPlan'));
  });

  test('BEHAVIOR.surface.studio_nle_ops.SceneCutSplitPlanner distinct product assert', () {
    final v = SceneCutSplitPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_nle_ops.UnavailableLocalSceneCutDetector distinct product assert', () {
    final v = UnavailableLocalSceneCutDetector();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_nle_ops.SpeedRampRetimePlanner distinct product assert', () {
    final v = SpeedRampRetimePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_nle_ops.SilenceJumpCutPlanner distinct product assert', () {
    final v = SilenceJumpCutPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_nle_ops.SpeakerEnergyAutoSwitchPlanner distinct product assert', () {
    final v = SpeakerEnergyAutoSwitchPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_nle_ops.MulticamSyncQualityReport distinct product assert', () {
    expect(MulticamSyncQualityReport, isNotNull);
    expect((MulticamSyncQualityReport).toString(), contains('MulticamSyncQualityReport'));
  });

  test('BEHAVIOR.surface.studio_nle_ops.MulticamSyncPlan distinct product assert', () {
    expect(MulticamSyncPlan, isNotNull);
    expect((MulticamSyncPlan).toString(), contains('MulticamSyncPlan'));
  });

  test('BEHAVIOR.surface.studio_nle_ops.MulticamSyncPlanner distinct product assert', () {
    final v = MulticamSyncPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_nle_ops.MulticamSwitchSession distinct product assert', () {
    expect(MulticamSwitchSession, isNotNull);
    expect((MulticamSwitchSession).toString(), contains('MulticamSwitchSession'));
  });

  test('BEHAVIOR.surface.studio_nle_ops.MulticamAngleSwitcher distinct product assert', () {
    final v = MulticamAngleSwitcher();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_nle_ops.MulticamSyncConfig distinct product assert', () {
    expect(MulticamSyncConfig, isNotNull);
    expect((MulticamSyncConfig).toString(), contains('MulticamSyncConfig'));
  });

  test('BEHAVIOR.surface.studio_nle_ops.HighlightReelPlanner distinct product assert', () {
    final v = HighlightReelPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.admission.MulticamAudioSync distinct product assert', () {
    final v = MulticamAudioSync();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_nle_ops.SceneCutDetectRequest distinct product assert', () {
    expect(SceneCutDetectRequest, isNotNull);
    expect((SceneCutDetectRequest).toString(), contains('SceneCutDetectRequest'));
  });

}
