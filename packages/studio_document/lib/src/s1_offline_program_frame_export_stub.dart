import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_interchange/studio_interchange.dart';

import '../product_shell_program_audio.dart';
import '../program_compositor_contract.dart';
import '../s1_program_compositor.dart';

/// Web / non-IO stub: offline program-frame encode needs dart:io + ffmpeg.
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
