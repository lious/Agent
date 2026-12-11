import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_interchange/studio_interchange.dart';

import '../product_shell_program_audio.dart';
import '../program_compositor_contract.dart';
import '../s1_program_compositor.dart';

/// Optional Web/wasm override registered by the product shell (no dart:io).
/// When null, Web keeps the honest [S1_OFFLINE_ENCODE_REQUIRES_IO] refusal.
typedef EncodeS1ProgramFrameSequenceFn = Future<Map<String, dynamic>> Function({
  required S1ProgramCompositor compositor,
  required NormalizedTimelineSnapshot snapshot,
  required int frameCount,
  required String outputPath,
  required int fpsNum,
  required int fpsDen,
  ProgramLimiterChoice limiterChoice,
  ProductShellProgramAudioPlan? programAudioPlan,
  String? programAudioPcmPath,
  int? programAudioSampleCount,
  ExportOutputSelection outputSelection,
  ExportPreset preset,
  bool includeProgramFramesForCompare,
  List<int> captureFrames,
});

EncodeS1ProgramFrameSequenceFn? encodeS1ProgramFrameSequenceOverride;

/// Web / non-IO stub: offline program-frame encode needs dart:io + ffmpeg,
/// unless [encodeS1ProgramFrameSequenceOverride] supplies a wasm path.
Future<Map<String, dynamic>> encodeS1ProgramFrameSequence({
  required S1ProgramCompositor compositor,
  required NormalizedTimelineSnapshot snapshot,
  required int frameCount,
  required String outputPath,
  required int fpsNum,
  required int fpsDen,
  ProgramLimiterChoice limiterChoice = const ProgramLimiterChoice(
    enabled: false,
  ),
  ProductShellProgramAudioPlan? programAudioPlan,
  String? programAudioPcmPath,
  int? programAudioSampleCount,
  ExportOutputSelection outputSelection = const ExportOutputSelection.raw(),
  ExportPreset preset = ExportPreset.h264,
  bool includeProgramFramesForCompare = false,
  List<int> captureFrames = const [],
}) async {
  final override = encodeS1ProgramFrameSequenceOverride;
  if (override != null) {
    return override(
      compositor: compositor,
      snapshot: snapshot,
      frameCount: frameCount,
      outputPath: outputPath,
      fpsNum: fpsNum,
      fpsDen: fpsDen,
      limiterChoice: limiterChoice,
      programAudioPlan: programAudioPlan,
      programAudioPcmPath: programAudioPcmPath,
      programAudioSampleCount: programAudioSampleCount,
      outputSelection: outputSelection,
      preset: preset,
      includeProgramFramesForCompare: includeProgramFramesForCompare,
      captureFrames: captureFrames,
    );
  }
  throw const StudioException('S1_OFFLINE_ENCODE_REQUIRES_IO');
}

/// Web / non-IO stub: audio-only program PCM encode needs dart:io + ffmpeg.
Future<Map<String, dynamic>> encodeProductShellProgramAudioOnly({
  required String outputPath,
  required String programAudioPcmPath,
  required int programAudioSampleCount,
  required ProductShellProgramAudioPlan programAudioPlan,
  ExportOutputSelection outputSelection = const ExportOutputSelection.raw(),
  ExportPreset preset = ExportPreset.audioOnly,
}) async {
  throw const StudioException('S1_OFFLINE_ENCODE_REQUIRES_IO');
}
