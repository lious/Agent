import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';

import '../product_shell_program_audio.dart';
import '../program_compositor_contract.dart';
import '../program_frame_pixels.dart';
import '../s1_program_compositor.dart';

/// Encode a delivery-frame sequence from [S1ProgramCompositor] via the
/// OfflineRenderOutlet role: each frame is one [composePixels] evaluation,
/// then those full buffers are encoded. Effects are not re-evaluated here.
///
/// Program audio: both monitor and this encode must use the same
/// [ProductShellProgramAudioPlan] / prepareAudio evaluation. Mux
/// [programAudioPcmPath] only when [plan.previewCanPlayProgramAudio] is true
/// (monitor can play that same PCM). Otherwise stay `-an`.
///
/// Honest note: pixel size is whatever the native frame source returns. After
/// design v6 §6.4 S1, `sm_preview` / program frames keep the composed canvas
/// size (source limited by native FRAME_SIZE_LIMIT 8192 after t552u). Monitor display
/// may still proportionally downscale after compose.
Future<Map<String, dynamic>> encodeS1ProgramFrameSequence({
  required S1ProgramCompositor compositor,
  required NormalizedTimelineSnapshot snapshot,
  required int frameCount,
  required String outputPath,
  required int fpsNum,
  required int fpsDen,
  ProgramLimiterChoice limiterChoice =
      const ProgramLimiterChoice(enabled: false),
  ProductShellProgramAudioPlan? programAudioPlan,
  String? programAudioPcmPath,
  int? programAudioSampleCount,
}) async {
  if (compositor.nativeFrameSource == null) {
    throw const StudioException('S1_NATIVE_COMPOSE_UNAVAILABLE');
  }
  if (frameCount < 1) {
    throw const StudioException('S1_FRAME_COUNT_INVALID');
  }
  if (fpsNum < 1 || fpsDen < 1) {
    throw const StudioException('S1_FRAME_RATE_INVALID');
  }

  final plan = programAudioPlan ??
      planProductShellProgramAudio(
        includeEmbeddedAudioInProgramAudio:
            snapshot.includeEmbeddedAudioInProgramAudio,
        limiterChoice: limiterChoice,
        previewCanPlayProgramAudio: false,
      );
  final wantsMux = programAudioPcmPath != null && programAudioPcmPath.isNotEmpty;
  admitProductShellProgramAudioMux(
    plan: plan,
    exportIncludesProgramAudio: wantsMux,
  );
  if (plan.includeEmbeddedAudioInProgramAudio !=
          snapshot.includeEmbeddedAudioInProgramAudio ||
      plan.limiterChoice.enabled != limiterChoice.enabled) {
    throw const StudioException('PRODUCT_SHELL_PROGRAM_AUDIO_PLAN_MISMATCH');
  }

  final outlet = OfflineRenderOutlet(compositor);
  ProgramFramePixels? first;
  final frames = <ProgramFramePixels>[];
  for (var i = 0; i < frameCount; i++) {
    final input = ProgramCompositorInput(
      snapshot: snapshot,
      deliveryFrameIndex: i,
      limiterChoice: plan.limiterChoice,
    );
    final pixels = await compositor.composePixels(input);
    try {
      outlet.encode(input);
    } on StudioException catch (e) {
      if (e.code != 'S1_USE_COMPOSE_ASYNC') rethrow;
      await compositor.composeAsync(input);
    }
    frames.add(pixels);
    first ??= pixels;
  }

  final width = first!.width;
  final height = first.height;
  for (final f in frames) {
    if (f.width != width || f.height != height) {
      throw const StudioException('S1_FRAME_SIZE_MISMATCH');
    }
  }

  final raw = File('$outputPath.s1rgba');
  final sink = raw.openWrite();
  try {
    for (final f in frames) {
      sink.add(f.rgba);
    }
  } finally {
    await sink.close();
  }

  final out = File(outputPath);
  final mux = wantsMux && plan.exportMayIncludeProgramAudio;
  final args = <String>[
    '-v',
    'error',
    '-f',
    'rawvideo',
    '-pix_fmt',
    'rgba',
    '-s',
    '${width}x$height',
    '-r',
    '$fpsNum/$fpsDen',
    '-i',
    raw.path,
  ];
  if (mux) {
    final samples = programAudioSampleCount;
    if (samples == null || samples < 1) {
      throw const StudioException('PROGRAM_AUDIO_SAMPLE_COUNT_REQUIRED');
    }
    args.addAll([
      '-f',
      'f32le',
      '-ar',
      '48000',
      '-ac',
      '2',
      '-i',
      programAudioPcmPath!,
      '-c:v',
      'libx264',
      '-pix_fmt',
      'yuv420p',
      '-color_primaries',
      'bt709',
      '-color_trc',
      'bt709',
      '-colorspace',
      'bt709',
      '-color_range',
      'tv',
      '-c:a',
      'aac',
      '-shortest',
      '-y',
      out.path,
    ]);
  } else {
    args.addAll([
      '-c:v',
      'libx264',
      '-pix_fmt',
      'yuv420p',
      '-color_primaries',
      'bt709',
      '-color_trc',
      'bt709',
      '-colorspace',
      'bt709',
      '-color_range',
      'tv',
      '-an',
      '-y',
      out.path,
    ]);
  }
  final encoded = await Process.run('ffmpeg', args);
  try {
    raw.deleteSync();
  } catch (_) {}
  if (encoded.exitCode != 0) {
    throw const StudioException('S1_PROGRAM_FRAME_ENCODE_FAILED');
  }
  return {
    'outputPath': out.path,
    'width': width,
    'height': height,
    'frameCount': frameCount,
    'fps': {'n': fpsNum, 'd': fpsDen},
    'encoderNote': mux
        ? 'OfflineRenderOutlet composePixels + shared prepareAudio PCM → ffmpeg'
        : 'OfflineRenderOutlet composePixels sequence → ffmpeg libx264 (S1)',
    'programAudioMuxed': mux,
    'includeEmbeddedAudioInProgramAudio':
        plan.includeEmbeddedAudioInProgramAudio,
    'limiterChoice': productShellPrepareAudioLimiterChoice(plan.limiterChoice),
    'previewCanPlayProgramAudio': plan.previewCanPlayProgramAudio,
    if (!mux)
      'programAudioGap':
          'Product shell monitor has no prepareAudio/mix48k playback sink; '
              'S1 encode stays -an so export does not add sound preview cannot play.',
  };
}
